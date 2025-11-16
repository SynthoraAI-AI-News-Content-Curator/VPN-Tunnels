FROM alpine:3.19

LABEL maintainer="SynthoraAI Team"
LABEL description="IPsec/IKEv2 server for SynthoraAI secure access"

# Install strongSwan and dependencies
RUN apk add --no-cache \
    strongswan \
    iptables \
    bash \
    curl \
    openssl

# Create necessary directories
RUN mkdir -p /etc/ipsec.d/pki \
    /var/log/ipsec

# Copy configuration
COPY config/ipsec.conf /etc/ipsec.conf
COPY config/ipsec.secrets /etc/ipsec.secrets
COPY scripts/entrypoint.sh /usr/local/bin/entrypoint.sh

# Make scripts executable
RUN chmod +x /usr/local/bin/entrypoint.sh
RUN chmod 600 /etc/ipsec.secrets

# Expose IPsec ports
EXPOSE 500/udp 4500/udp

# Set working directory
WORKDIR /etc/ipsec.d

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD ipsec status || exit 1

# Run entrypoint script
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["ipsec", "start", "--nofork"]
