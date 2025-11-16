#!/bin/bash

###############################################################################
# SynthoraAI VPN Tunnels - Client Configuration Generator
#
# Generates VPN client configurations for government officials
# Supports: OpenVPN, WireGuard, IPsec/IKEv2
###############################################################################

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
PKI_DIR="./pki"
CLIENT_DIR="./clients"
SERVER_IP="${VPN_SERVER_IP:-auto}"
OPENVPN_PORT="${OPENVPN_PORT:-1194}"
WIREGUARD_PORT="${WIREGUARD_PORT:-51820}"

# Check arguments
if [ $# -lt 1 ]; then
    echo -e "${RED}Usage: $0 <username> [protocol]${NC}"
    echo ""
    echo "Examples:"
    echo "  $0 gov-official-1              # Generate all protocols"
    echo "  $0 gov-official-1 openvpn      # Generate OpenVPN only"
    echo "  $0 gov-official-1 wireguard    # Generate WireGuard only"
    echo "  $0 gov-official-1 ipsec        # Generate IPsec only"
    exit 1
fi

USERNAME="$1"
PROTOCOL="${2:-all}"

# Auto-detect server IP if not set
if [ "$SERVER_IP" = "auto" ]; then
    SERVER_IP=$(curl -s ifconfig.me || echo "YOUR_SERVER_IP")
fi

echo -e "${GREEN}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║  SynthoraAI VPN - Client Configuration Generator          ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}Username:${NC}    $USERNAME"
echo -e "${BLUE}Server IP:${NC}   $SERVER_IP"
echo -e "${BLUE}Protocol:${NC}    $PROTOCOL"
echo ""

# Create client directory
mkdir -p "$CLIENT_DIR/$USERNAME"

# Function: Generate OpenVPN client config
generate_openvpn() {
    echo "Generating OpenVPN configuration..."

    # Generate client certificate
    if [ ! -f "$PKI_DIR/clients/$USERNAME.key" ]; then
        openssl genrsa -out "$PKI_DIR/clients/$USERNAME.key" 4096
        chmod 400 "$PKI_DIR/clients/$USERNAME.key"

        openssl req -config "$PKI_DIR/openssl.cnf" \
            -key "$PKI_DIR/clients/$USERNAME.key" \
            -new -sha512 -out "$PKI_DIR/clients/$USERNAME.csr" \
            -subj "/C=US/ST=DC/L=Washington/O=SynthoraAI/OU=Government Officials/CN=$USERNAME"

        openssl ca -config "$PKI_DIR/openssl.cnf" \
            -extensions client_cert -days 365 -notext -md sha512 \
            -in "$PKI_DIR/clients/$USERNAME.csr" \
            -out "$PKI_DIR/clients/$USERNAME.crt" \
            -batch
    fi

    # Create .ovpn file
    cat > "$CLIENT_DIR/$USERNAME/$USERNAME-synthoraai.ovpn" << EOF
# SynthoraAI VPN - OpenVPN Client Configuration
# User: $USERNAME
# Generated: $(date)

client
dev tun
proto udp
remote $SERVER_IP $OPENVPN_PORT
resolv-retry infinite
nobind
persist-key
persist-tun

# Security
remote-cert-tls server
cipher AES-256-GCM
auth SHA512
tls-version-min 1.3
tls-cipher TLS-ECDHE-ECDSA-WITH-AES-256-GCM-SHA384:TLS-ECDHE-RSA-WITH-AES-256-GCM-SHA384

# Compression
compress lz4-v2

# Logging
verb 3
mute 20

# Performance
sndbuf 393216
rcvbuf 393216
fast-io

# DNS
dhcp-option DNS 1.1.1.1
dhcp-option DNS 8.8.8.8

# Routes to SynthoraAI services
# All traffic will go through VPN for maximum security

# Embedded Certificates
<ca>
$(cat $PKI_DIR/ca/certs/ca.crt)
</ca>

<cert>
$(cat $PKI_DIR/clients/$USERNAME.crt)
</cert>

<key>
$(cat $PKI_DIR/clients/$USERNAME.key)
</key>

<tls-auth>
$(cat $PKI_DIR/server/ta.key)
</tls-auth>
key-direction 1
EOF

    echo -e "${GREEN}[✓]${NC} OpenVPN config: $CLIENT_DIR/$USERNAME/$USERNAME-synthoraai.ovpn"
}

# Function: Generate WireGuard client config
generate_wireguard() {
    echo "Generating WireGuard configuration..."

    # Generate client keys
    if [ ! -f "$PKI_DIR/wireguard/clients/$USERNAME-private.key" ]; then
        mkdir -p "$PKI_DIR/wireguard/clients"
        wg genkey | tee "$PKI_DIR/wireguard/clients/$USERNAME-private.key" | \
            wg pubkey > "$PKI_DIR/wireguard/clients/$USERNAME-public.key"
        chmod 600 "$PKI_DIR/wireguard/clients/$USERNAME-private.key"
    fi

    # Get next available IP
    LAST_IP=$(ls -1 "$PKI_DIR/wireguard/clients/" 2>/dev/null | grep -E ".*-ip$" | wc -l)
    CLIENT_IP="10.9.0.$((LAST_IP + 2))"
    echo "$CLIENT_IP" > "$PKI_DIR/wireguard/clients/$USERNAME-ip"

    CLIENT_PRIVATE_KEY=$(cat "$PKI_DIR/wireguard/clients/$USERNAME-private.key")
    CLIENT_PUBLIC_KEY=$(cat "$PKI_DIR/wireguard/clients/$USERNAME-public.key")
    SERVER_PUBLIC_KEY=$(cat "$PKI_DIR/wireguard/server_public.key")

    # Create WireGuard config
    cat > "$CLIENT_DIR/$USERNAME/$USERNAME-synthoraai-wg.conf" << EOF
# SynthoraAI VPN - WireGuard Client Configuration
# User: $USERNAME
# Generated: $(date)

[Interface]
PrivateKey = $CLIENT_PRIVATE_KEY
Address = $CLIENT_IP/24
DNS = 1.1.1.1, 8.8.8.8
MTU = 1420

[Peer]
PublicKey = $SERVER_PUBLIC_KEY
Endpoint = $SERVER_IP:$WIREGUARD_PORT
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
EOF

    # Generate QR code for mobile
    if command -v qrencode &> /dev/null; then
        qrencode -t ANSIUTF8 < "$CLIENT_DIR/$USERNAME/$USERNAME-synthoraai-wg.conf"
        qrencode -o "$CLIENT_DIR/$USERNAME/$USERNAME-synthoraai-wg-qr.png" < "$CLIENT_DIR/$USERNAME/$USERNAME-synthoraai-wg.conf"
        echo -e "${GREEN}[✓]${NC} WireGuard QR code: $CLIENT_DIR/$USERNAME/$USERNAME-synthoraai-wg-qr.png"
    fi

    echo -e "${GREEN}[✓]${NC} WireGuard config: $CLIENT_DIR/$USERNAME/$USERNAME-synthoraai-wg.conf"

    # Add peer to server config (manual step reminder)
    echo -e "${YELLOW}[!]${NC} Add this peer to WireGuard server config:"
    echo ""
    echo "# $USERNAME"
    echo "[Peer]"
    echo "PublicKey = $CLIENT_PUBLIC_KEY"
    echo "AllowedIPs = $CLIENT_IP/32"
    echo ""
}

# Function: Generate IPsec/IKEv2 client config
generate_ipsec() {
    echo "Generating IPsec/IKEv2 configuration..."

    # Generate client certificate
    if [ ! -f "$PKI_DIR/clients/$USERNAME-ipsec.key" ]; then
        openssl genrsa -out "$PKI_DIR/clients/$USERNAME-ipsec.key" 4096
        chmod 400 "$PKI_DIR/clients/$USERNAME-ipsec.key"

        openssl req -config "$PKI_DIR/openssl.cnf" \
            -key "$PKI_DIR/clients/$USERNAME-ipsec.key" \
            -new -sha512 -out "$PKI_DIR/clients/$USERNAME-ipsec.csr" \
            -subj "/C=US/ST=DC/L=Washington/O=SynthoraAI/OU=Government Officials/CN=$USERNAME"

        openssl ca -config "$PKI_DIR/openssl.cnf" \
            -extensions client_cert -days 365 -notext -md sha512 \
            -in "$PKI_DIR/clients/$USERNAME-ipsec.csr" \
            -out "$PKI_DIR/clients/$USERNAME-ipsec.crt" \
            -batch

        # Create P12 bundle
        openssl pkcs12 -export \
            -in "$PKI_DIR/clients/$USERNAME-ipsec.crt" \
            -inkey "$PKI_DIR/clients/$USERNAME-ipsec.key" \
            -certfile "$PKI_DIR/ca/certs/ca.crt" \
            -out "$CLIENT_DIR/$USERNAME/$USERNAME-synthoraai.p12" \
            -passout pass:synthoraai
    fi

    # Create setup instructions
    cat > "$CLIENT_DIR/$USERNAME/$USERNAME-ipsec-setup.txt" << EOF
SynthoraAI VPN - IPsec/IKEv2 Setup Instructions
User: $USERNAME
Generated: $(date)

=== Windows 10/11 ===
1. Import certificate: $USERNAME-synthoraai.p12 (password: synthoraai)
2. Open "Network & Internet Settings"
3. Click "VPN" → "Add a VPN connection"
4. Fill in:
   - VPN Provider: Windows (built-in)
   - Connection name: SynthoraAI VPN
   - Server: $SERVER_IP
   - VPN type: IKEv2
   - Type of sign-in: Certificate
   - Select your imported certificate
5. Connect!

=== macOS ===
1. Import certificate: $USERNAME-synthoraai.p12 (password: synthoraai)
2. Open "System Preferences" → "Network"
3. Click "+" → "VPN" → "IKEv2"
4. Fill in:
   - Server Address: $SERVER_IP
   - Remote ID: vpn.synthoraai.com
   - Local ID: $USERNAME
   - Authentication: Certificate
   - Select your certificate
5. Connect!

=== iOS ===
1. Email $USERNAME-synthoraai.mobileconfig to device
2. Open email and tap profile
3. Install profile
4. Open "Settings" → "VPN"
5. Toggle "SynthoraAI VPN" ON

=== Android ===
1. Install "strongSwan" app from Play Store
2. Import $USERNAME-synthoraai.p12
3. Add VPN Profile:
   - Server: $SERVER_IP
   - Type: IKEv2 Certificate
   - Select certificate
4. Connect!

=== Linux ===
1. Install strongSwan: apt-get install strongswan
2. Import certificate to /etc/ipsec.d/
3. Configure /etc/ipsec.conf and /etc/ipsec.secrets
4. Restart: systemctl restart strongswan

For support: support@synthoraai.com
EOF

    # Create iOS mobileconfig profile
    cat > "$CLIENT_DIR/$USERNAME/$USERNAME-synthoraai.mobileconfig" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>PayloadContent</key>
    <array>
        <dict>
            <key>IKEv2</key>
            <dict>
                <key>AuthenticationMethod</key>
                <string>Certificate</string>
                <key>ChildSecurityAssociationParameters</key>
                <dict>
                    <key>EncryptionAlgorithm</key>
                    <string>AES-256-GCM</string>
                    <key>IntegrityAlgorithm</key>
                    <string>SHA2-512</string>
                    <key>DiffieHellmanGroup</key>
                    <integer>14</integer>
                    <key>LifeTimeInMinutes</key>
                    <integer>1440</integer>
                </dict>
                <key>DeadPeerDetectionRate</key>
                <string>Medium</string>
                <key>DisableMOBIKE</key>
                <integer>0</integer>
                <key>DisableRedirect</key>
                <integer>0</integer>
                <key>EnableCertificateRevocationCheck</key>
                <integer>0</integer>
                <key>EnablePFS</key>
                <true/>
                <key>IKESecurityAssociationParameters</key>
                <dict>
                    <key>EncryptionAlgorithm</key>
                    <string>AES-256-GCM</string>
                    <key>IntegrityAlgorithm</key>
                    <string>SHA2-512</string>
                    <key>DiffieHellmanGroup</key>
                    <integer>14</integer>
                    <key>LifeTimeInMinutes</key>
                    <integer>1440</integer>
                </dict>
                <key>RemoteAddress</key>
                <string>$SERVER_IP</string>
                <key>RemoteIdentifier</key>
                <string>vpn.synthoraai.com</string>
                <key>UseConfigurationAttributeInternalIPSubnet</key>
                <integer>0</integer>
            </dict>
            <key>IPv4</key>
            <dict>
                <key>OverridePrimary</key>
                <integer>1</integer>
            </dict>
            <key>PayloadDisplayName</key>
            <string>SynthoraAI VPN</string>
            <key>PayloadIdentifier</key>
            <string>com.synthoraai.vpn.$USERNAME</string>
            <key>PayloadType</key>
            <string>com.apple.vpn.managed</string>
            <key>PayloadUUID</key>
            <string>$(uuidgen)</string>
            <key>PayloadVersion</key>
            <integer>1</integer>
            <key>Proxies</key>
            <dict/>
            <key>UserDefinedName</key>
            <string>SynthoraAI VPN</string>
            <key>VPNType</key>
            <string>IKEv2</string>
        </dict>
    </array>
    <key>PayloadDisplayName</key>
    <string>SynthoraAI VPN Configuration</string>
    <key>PayloadIdentifier</key>
    <string>com.synthoraai.vpn</string>
    <key>PayloadRemovalDisallowed</key>
    <false/>
    <key>PayloadType</key>
    <string>Configuration</string>
    <key>PayloadUUID</key>
    <string>$(uuidgen)</string>
    <key>PayloadVersion</key>
    <integer>1</integer>
</dict>
</plist>
EOF

    echo -e "${GREEN}[✓]${NC} IPsec P12 bundle: $CLIENT_DIR/$USERNAME/$USERNAME-synthoraai.p12"
    echo -e "${GREEN}[✓]${NC} IPsec setup guide: $CLIENT_DIR/$USERNAME/$USERNAME-ipsec-setup.txt"
    echo -e "${GREEN}[✓]${NC} iOS profile: $CLIENT_DIR/$USERNAME/$USERNAME-synthoraai.mobileconfig"
}

# Generate README
generate_readme() {
    cat > "$CLIENT_DIR/$USERNAME/README.md" << EOF
# SynthoraAI VPN Client Configuration

**User:** $USERNAME
**Generated:** $(date)
**Server:** $SERVER_IP

## 📦 Files Included

### OpenVPN
- \`$USERNAME-synthoraai.ovpn\` - OpenVPN configuration file

### WireGuard
- \`$USERNAME-synthoraai-wg.conf\` - WireGuard configuration file
- \`$USERNAME-synthoraai-wg-qr.png\` - QR code for mobile setup

### IPsec/IKEv2
- \`$USERNAME-synthoraai.p12\` - Certificate bundle (password: synthoraai)
- \`$USERNAME-ipsec-setup.txt\` - Setup instructions
- \`$USERNAME-synthoraai.mobileconfig\` - iOS configuration profile

## 🚀 Quick Start

### Windows
**Recommended: OpenVPN or IPsec**
- OpenVPN: Install [OpenVPN Connect](https://openvpn.net/client/), import .ovpn file
- IPsec: Follow instructions in \`$USERNAME-ipsec-setup.txt\`

### macOS
**Recommended: WireGuard or IPsec**
- WireGuard: Install [WireGuard](https://www.wireguard.com/install/), import .conf file
- IPsec: Follow instructions in \`$USERNAME-ipsec-setup.txt\`

### Linux
**Recommended: WireGuard or OpenVPN**
\`\`\`bash
# WireGuard
sudo apt install wireguard
sudo cp $USERNAME-synthoraai-wg.conf /etc/wireguard/synthoraai.conf
sudo wg-quick up synthoraai

# OpenVPN
sudo apt install openvpn
sudo openvpn --config $USERNAME-synthoraai.ovpn
\`\`\`

### iOS
**Recommended: WireGuard or IPsec**
- WireGuard: Install [WireGuard](https://apps.apple.com/app/wireguard/id1441195209), scan QR code
- IPsec: Email \`$USERNAME-synthoraai.mobileconfig\` to device and install

### Android
**Recommended: WireGuard or OpenVPN**
- WireGuard: Install [WireGuard](https://play.google.com/store/apps/details?id=com.wireguard.android), scan QR code
- OpenVPN: Install [OpenVPN Connect](https://play.google.com/store/apps/details?id=net.openvpn.openvpn), import .ovpn

## 🔒 Security Notes

1. **Keep these files secure** - They provide access to SynthoraAI systems
2. **Never share** your configuration files or certificates
3. **Report immediately** if files are lost or compromised
4. **Use strong device passwords** to protect configuration files
5. **Enable MFA** if available on your account

## ✅ Testing Connection

After connecting, verify access to SynthoraAI:

\`\`\`bash
# Check VPN connection
ping 10.8.0.1  # OpenVPN
ping 10.9.0.1  # WireGuard
ping 10.10.0.1 # IPsec

# Access SynthoraAI
curl https://ai-content-curator-backend.vercel.app/api/articles
\`\`\`

## 📊 Accessing SynthoraAI Services

Once connected to VPN:
- **Frontend:** https://synthoraai.vercel.app
- **Backend API:** https://ai-content-curator-backend.vercel.app
- **Articles:** https://synthoraai.vercel.app/articles

## 🆘 Support

- **Email:** support@synthoraai.com
- **Documentation:** https://docs.synthoraai.com/vpn
- **Emergency:** Call your IT department

---
**SynthoraAI - Synthesizing the world's news & information through AI**
EOF

    echo -e "${GREEN}[✓]${NC} README: $CLIENT_DIR/$USERNAME/README.md"
}

# Generate configurations based on protocol selection
case "$PROTOCOL" in
    openvpn)
        generate_openvpn
        ;;
    wireguard)
        generate_wireguard
        ;;
    ipsec)
        generate_ipsec
        ;;
    all)
        generate_openvpn
        generate_wireguard
        generate_ipsec
        ;;
    *)
        echo -e "${RED}Invalid protocol: $PROTOCOL${NC}"
        echo "Valid options: openvpn, wireguard, ipsec, all"
        exit 1
        ;;
esac

# Always generate README
generate_readme

# Create tarball
echo ""
echo "Creating distribution package..."
cd "$CLIENT_DIR"
tar -czf "$USERNAME-synthoraai-vpn.tar.gz" "$USERNAME/"
cd - > /dev/null

echo -e "${GREEN}[✓]${NC} Package: $CLIENT_DIR/$USERNAME-synthoraai-vpn.tar.gz"

# Summary
echo ""
echo -e "${GREEN}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║  Client Configuration Generated Successfully!             ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo "📂 Files created in: $CLIENT_DIR/$USERNAME/"
echo "📦 Distribution package: $CLIENT_DIR/$USERNAME-synthoraai-vpn.tar.gz"
echo ""
echo -e "${YELLOW}Next steps:${NC}"
echo "1. Securely deliver the package to $USERNAME"
echo "2. Ensure they follow setup instructions in README.md"
echo "3. Verify connection and access to SynthoraAI services"
echo "4. Enable MFA for enhanced security"
echo ""
echo -e "${BLUE}Distribution methods:${NC}"
echo "- Encrypted email (GPG/PGP)"
echo "- Secure file sharing (OneDrive, SharePoint with encryption)"
echo "- In-person USB transfer"
echo "- Password-protected ZIP (share password separately)"
echo ""
