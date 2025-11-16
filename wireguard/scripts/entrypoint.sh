#!/bin/bash
set -e

echo "Starting SynthoraAI WireGuard Server..."

# Enable IP forwarding
echo "Enabling IP forwarding..."
sysctl -w net.ipv4.ip_forward=1
sysctl -w net.ipv4.conf.all.src_valid_mark=1

# Check if WireGuard configuration exists
if [ ! -f "/etc/wireguard/wg0.conf" ]; then
    echo "WireGuard configuration not found. Generating..."

    # Generate server keys
    wg genkey | tee /etc/wireguard/server_private.key | wg pubkey > /etc/wireguard/server_public.key
    chmod 600 /etc/wireguard/server_private.key

    SERVER_PRIVATE_KEY=$(cat /etc/wireguard/server_private.key)

    # Create server configuration
    cat > /etc/wireguard/wg0.conf <<EOF
[Interface]
Address = ${VPN_GATEWAY_WIREGUARD:-10.9.0.1}/24
ListenPort = ${WIREGUARD_PORT:-51820}
PrivateKey = $SERVER_PRIVATE_KEY
MTU = ${WIREGUARD_MTU:-1420}

# Firewall rules
PostUp = iptables -A FORWARD -i wg0 -j ACCEPT; iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
PostDown = iptables -D FORWARD -i wg0 -j ACCEPT; iptables -t nat -D POSTROUTING -o eth0 -j MASQUERADE

# DNS
DNS = ${DNS_PRIMARY:-1.1.1.1}, ${DNS_SECONDARY:-8.8.8.8}
EOF

    echo "Server public key: $(cat /etc/wireguard/server_public.key)"
fi

# Setup iptables
echo "Configuring firewall..."
iptables -t nat -A POSTROUTING -s ${VPN_NETWORK_WIREGUARD:-10.9.0.0/24} -o eth0 -j MASQUERADE
iptables -A FORWARD -i wg0 -o eth0 -j ACCEPT
iptables -A FORWARD -i eth0 -o wg0 -m state --state RELATED,ESTABLISHED -j ACCEPT

# Start WireGuard
echo "Starting WireGuard interface wg0..."
wg-quick up wg0

echo "WireGuard server is running!"
echo "Listening on port ${WIREGUARD_PORT:-51820} UDP"
echo "VPN network: ${VPN_NETWORK_WIREGUARD:-10.9.0.0/24}"
echo ""

# Show status
wg show wg0

# Keep container running
tail -f /dev/null
