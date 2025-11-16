#!/bin/bash

###############################################################################
# SynthoraAI VPN Tunnels - PKI Setup Script
#
# This script generates all necessary certificates and keys for:
# - OpenVPN (CA, server, clients)
# - WireGuard (server, clients)
# - IPsec (CA, server, clients)
###############################################################################

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
PKI_DIR="./pki"
CERT_VALIDITY_DAYS="${CERT_VALIDITY_DAYS:-365}"
KEY_SIZE=4096
COUNTRY="US"
STATE="District of Columbia"
CITY="Washington"
ORG="SynthoraAI"
OU="VPN Infrastructure"
CN="vpn.synthoraai.com"

echo -e "${GREEN}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║  SynthoraAI VPN Tunnels - PKI Setup                       ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Function to print status
print_status() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[!]${NC} $1"
}

# Check if running with proper permissions
if [ "$EUID" -eq 0 ]; then
    print_warning "Running as root. Consider running as regular user."
fi

# Check for required tools
for cmd in openssl wg; do
    if ! command -v $cmd &> /dev/null; then
        print_error "$cmd is not installed. Please install it first."
        exit 1
    fi
done

print_status "All required tools are available"

# Create PKI directory structure
echo ""
echo "Creating PKI directory structure..."
mkdir -p "$PKI_DIR"/{ca,server,clients,wireguard,ipsec}
mkdir -p "$PKI_DIR"/ca/{certs,private,newcerts,crl}
touch "$PKI_DIR"/ca/index.txt
echo 1000 > "$PKI_DIR"/ca/serial

print_status "Directory structure created"

# Generate OpenSSL configuration
echo ""
echo "Generating OpenSSL configuration..."
cat > "$PKI_DIR"/openssl.cnf << EOF
[ ca ]
default_ca = CA_default

[ CA_default ]
dir               = $PKI_DIR/ca
certs             = \$dir/certs
crl_dir           = \$dir/crl
new_certs_dir     = \$dir/newcerts
database          = \$dir/index.txt
serial            = \$dir/serial
RANDFILE          = \$dir/private/.rand
private_key       = \$dir/private/ca.key
certificate       = \$dir/certs/ca.crt
crlnumber         = \$dir/crlnumber
crl               = \$dir/crl/ca.crl
crl_extensions    = crl_ext
default_crl_days  = 30
default_md        = sha512
name_opt          = ca_default
cert_opt          = ca_default
default_days      = $CERT_VALIDITY_DAYS
preserve          = no
policy            = policy_loose

[ policy_loose ]
countryName             = optional
stateOrProvinceName     = optional
localityName            = optional
organizationName        = optional
organizationalUnitName  = optional
commonName              = supplied
emailAddress            = optional

[ req ]
default_bits        = $KEY_SIZE
distinguished_name  = req_distinguished_name
string_mask         = utf8only
default_md          = sha512
x509_extensions     = v3_ca

[ req_distinguished_name ]
countryName                     = Country Name (2 letter code)
stateOrProvinceName             = State or Province Name
localityName                    = Locality Name
0.organizationName              = Organization Name
organizationalUnitName          = Organizational Unit Name
commonName                      = Common Name
emailAddress                    = Email Address

countryName_default             = $COUNTRY
stateOrProvinceName_default     = $STATE
localityName_default            = $CITY
0.organizationName_default      = $ORG
organizationalUnitName_default  = $OU
commonName_default              = $CN

[ v3_ca ]
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid:always,issuer
basicConstraints = critical, CA:true
keyUsage = critical, digitalSignature, cRLSign, keyCertSign

[ v3_intermediate_ca ]
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid:always,issuer
basicConstraints = critical, CA:true, pathlen:0
keyUsage = critical, digitalSignature, cRLSign, keyCertSign

[ server_cert ]
basicConstraints = CA:FALSE
nsCertType = server
nsComment = "SynthoraAI VPN Server Certificate"
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid,issuer:always
keyUsage = critical, digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth

[ client_cert ]
basicConstraints = CA:FALSE
nsCertType = client, email
nsComment = "SynthoraAI VPN Client Certificate"
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid,issuer
keyUsage = critical, nonRepudiation, digitalSignature, keyEncipherment
extendedKeyUsage = clientAuth, emailProtection

[ crl_ext ]
authorityKeyIdentifier=keyid:always
EOF

print_status "OpenSSL configuration generated"

# Generate CA certificate
echo ""
echo "Generating Certificate Authority (CA)..."
openssl genrsa -out "$PKI_DIR"/ca/private/ca.key $KEY_SIZE
chmod 400 "$PKI_DIR"/ca/private/ca.key

openssl req -config "$PKI_DIR"/openssl.cnf \
    -key "$PKI_DIR"/ca/private/ca.key \
    -new -x509 -days $((CERT_VALIDITY_DAYS * 10)) -sha512 -extensions v3_ca \
    -out "$PKI_DIR"/ca/certs/ca.crt \
    -subj "/C=$COUNTRY/ST=$STATE/L=$CITY/O=$ORG/OU=$OU/CN=SynthoraAI VPN CA"

print_status "CA certificate generated"

# Generate server certificate
echo ""
echo "Generating server certificate..."
openssl genrsa -out "$PKI_DIR"/server/server.key $KEY_SIZE
chmod 400 "$PKI_DIR"/server/server.key

openssl req -config "$PKI_DIR"/openssl.cnf \
    -key "$PKI_DIR"/server/server.key \
    -new -sha512 -out "$PKI_DIR"/server/server.csr \
    -subj "/C=$COUNTRY/ST=$STATE/L=$CITY/O=$ORG/OU=$OU/CN=$CN"

openssl ca -config "$PKI_DIR"/openssl.cnf \
    -extensions server_cert -days $CERT_VALIDITY_DAYS -notext -md sha512 \
    -in "$PKI_DIR"/server/server.csr \
    -out "$PKI_DIR"/server/server.crt \
    -batch

print_status "Server certificate generated"

# Generate DH parameters
echo ""
echo "Generating Diffie-Hellman parameters (this may take a while)..."
openssl dhparam -out "$PKI_DIR"/server/dh.pem 2048

print_status "DH parameters generated"

# Generate TLS-Auth key (OpenVPN)
echo ""
echo "Generating TLS-Auth key for OpenVPN..."
openvpn --genkey secret "$PKI_DIR"/server/ta.key

print_status "TLS-Auth key generated"

# Generate WireGuard keys
echo ""
echo "Generating WireGuard server keys..."
wg genkey | tee "$PKI_DIR"/wireguard/server_private.key | wg pubkey > "$PKI_DIR"/wireguard/server_public.key
chmod 600 "$PKI_DIR"/wireguard/server_private.key

print_status "WireGuard keys generated"

# Copy certificates to appropriate locations
echo ""
echo "Copying certificates to service directories..."

# OpenVPN
cp "$PKI_DIR"/ca/certs/ca.crt ./openvpn/config/ca.crt
cp "$PKI_DIR"/server/server.crt ./openvpn/config/server.crt
cp "$PKI_DIR"/server/server.key ./openvpn/config/server.key
cp "$PKI_DIR"/server/dh.pem ./openvpn/config/dh.pem
cp "$PKI_DIR"/server/ta.key ./openvpn/config/ta.key

# IPsec
cp "$PKI_DIR"/ca/certs/ca.crt ./ipsec/pki/ca.crt
cp "$PKI_DIR"/server/server.crt ./ipsec/pki/server.crt
cp "$PKI_DIR"/server/server.key ./ipsec/pki/server.key

print_status "Certificates copied to service directories"

# Generate initial CRL (Certificate Revocation List)
echo ""
echo "Generating Certificate Revocation List (CRL)..."
echo 1000 > "$PKI_DIR"/ca/crlnumber
openssl ca -config "$PKI_DIR"/openssl.cnf -gencrl -out "$PKI_DIR"/ca/crl/crl.pem
cp "$PKI_DIR"/ca/crl/crl.pem ./openvpn/config/crl.pem

print_status "CRL generated"

# Set proper permissions
echo ""
echo "Setting proper file permissions..."
chmod -R 600 "$PKI_DIR"/*/private/*.key
chmod -R 644 "$PKI_DIR"/*/certs/*.crt
chmod 600 ./openvpn/config/*.key
chmod 600 ./ipsec/pki/*.key

print_status "Permissions set correctly"

# Summary
echo ""
echo -e "${GREEN}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║  PKI Setup Complete!                                       ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo "Certificate Authority: $PKI_DIR/ca/certs/ca.crt"
echo "Server Certificate:    $PKI_DIR/server/server.crt"
echo "Server Key:            $PKI_DIR/server/server.key"
echo "DH Parameters:         $PKI_DIR/server/dh.pem"
echo "TLS-Auth Key:          $PKI_DIR/server/ta.key"
echo "WireGuard Public Key:  $(cat $PKI_DIR/wireguard/server_public.key)"
echo ""
echo -e "${YELLOW}Important:${NC}"
echo "1. Keep all private keys secure and never share them"
echo "2. Backup the PKI directory in a secure location"
echo "3. Use './scripts/generate-client-config.sh <username>' to create client configs"
echo "4. Certificates will expire in $CERT_VALIDITY_DAYS days"
echo ""
echo -e "${GREEN}Next steps:${NC}"
echo "1. Generate client configurations: ./scripts/generate-client-config.sh username"
echo "2. Start VPN servers: docker-compose up -d"
echo "3. Distribute client configs securely to government officials"
echo ""
