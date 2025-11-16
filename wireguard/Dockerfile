FROM alpine:3.19

LABEL maintainer="SynthoraAI Team"
LABEL description="WireGuard server for SynthoraAI secure access"

# Install WireGuard and dependencies
RUN apk add --no-cache \
    wireguard-tools \
    iptables \
    ip6tables \
    bash \
    curl \
    openresolv \
    qrencode

# Create necessary directories
RUN mkdir -p /etc/wireguard \
    /var/log/wireguard

# Copy configuration
COPY scripts/entrypoint.sh /usr/local/bin/entrypoint.sh

# Make scripts executable
RUN chmod +x /usr/local/bin/entrypoint.sh

# Expose WireGuard port
EXPOSE 51820/udp

# Set working directory
WORKDIR /etc/wireguard

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wg show wg0 || exit 1

# Run entrypoint script
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
