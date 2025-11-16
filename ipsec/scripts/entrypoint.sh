#!/bin/bash
set -e

echo "Starting SynthoraAI IPsec/IKEv2 Server..."

# Enable IP forwarding
echo "Enabling IP forwarding..."
echo 1 > /proc/sys/net/ipv4/ip_forward

# Setup iptables NAT
echo "Configuring firewall..."
iptables -t nat -A POSTROUTING -s ${VPN_NETWORK_IPSEC:-10.10.0.0/24} -o eth0 -j MASQUERADE
iptables -A FORWARD -s ${VPN_NETWORK_IPSEC:-10.10.0.0/24} -j ACCEPT
iptables -A FORWARD -m state --state RELATED,ESTABLISHED -j ACCEPT

# Verify certificates exist
if [ ! -f "/etc/ipsec.d/pki/server.crt" ]; then
    echo "WARNING: Server certificate not found!"
    echo "IPsec will start but connections may fail without proper certificates."
fi

# Load IPsec kernel modules
modprobe af_key || true
modprobe ah4 || true
modprobe esp4 || true
modprobe ipcomp || true
modprobe xfrm4_tunnel || true
modprobe xfrm_user || true

# Create log directory
mkdir -p /var/log/ipsec

echo "IPsec/IKEv2 server starting..."
echo "Listening on ports 500/UDP and 4500/UDP"
echo "VPN network: ${VPN_NETWORK_IPSEC:-10.10.0.0/24}"
echo ""

# Execute command
exec "$@"
