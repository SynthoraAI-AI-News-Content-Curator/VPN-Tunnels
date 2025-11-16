#!/bin/bash
set -e

echo "Starting SynthoraAI OpenVPN Server..."

# Enable IP forwarding
echo "Enabling IP forwarding..."
echo 1 > /proc/sys/net/ipv4/ip_forward

# Setup iptables NAT
echo "Configuring iptables..."
iptables -t nat -A POSTROUTING -s 10.8.0.0/24 -o eth0 -j MASQUERADE
iptables -A FORWARD -i tun0 -o eth0 -j ACCEPT
iptables -A FORWARD -i eth0 -o tun0 -m state --state RELATED,ESTABLISHED -j ACCEPT

# Add routes for SynthoraAI services (optional, for split-tunnel scenarios)
# iptables -t nat -A PREROUTING -d <synthoraai-backend-ip> -j ACCEPT

# Verify certificates exist
if [ ! -f "/etc/openvpn/pki/server.crt" ]; then
    echo "ERROR: Server certificate not found!"
    echo "Please run setup-pki.sh script to generate certificates."
    exit 1
fi

# Create log directory if it doesn't exist
mkdir -p /var/log/openvpn

# Create TUN device if it doesn't exist
if [ ! -c /dev/net/tun ]; then
    mkdir -p /dev/net
    mknod /dev/net/tun c 10 200
    chmod 600 /dev/net/tun
fi

echo "OpenVPN server starting..."
echo "Listening on port ${OPENVPN_PORT:-1194} ${OPENVPN_PROTOCOL:-udp}"
echo "VPN network: ${VPN_NETWORK:-10.8.0.0/24}"
echo ""

# Execute command
exec "$@"
