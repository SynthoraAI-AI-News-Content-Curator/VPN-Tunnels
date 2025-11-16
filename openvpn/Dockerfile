FROM alpine:3.19

LABEL maintainer="SynthoraAI Team"
LABEL description="OpenVPN server for SynthoraAI secure access"

# Install OpenVPN and dependencies
RUN apk add --no-cache \
    openvpn \
    easy-rsa \
    iptables \
    bash \
    curl \
    openssl \
    tzdata

# Create necessary directories
RUN mkdir -p /etc/openvpn/pki \
    /var/log/openvpn \
    /dev/net

# Create TUN device
RUN mknod /dev/net/tun c 10 200 && chmod 600 /dev/net/tun

# Copy server configuration
COPY config/server.conf /etc/openvpn/server.conf
COPY scripts/entrypoint.sh /usr/local/bin/entrypoint.sh

# Make scripts executable
RUN chmod +x /usr/local/bin/entrypoint.sh

# Expose OpenVPN port
EXPOSE 1194/udp 1194/tcp

# Set working directory
WORKDIR /etc/openvpn

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD pidof openvpn || exit 1

# Run entrypoint script
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["openvpn", "--config", "/etc/openvpn/server.conf"]
