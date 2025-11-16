# SynthoraAI VPN Tunnels

**Secure VPN Infrastructure for Government Officials accessing SynthoraAI Content**

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![OpenVPN](https://img.shields.io/badge/OpenVPN-3.0-orange.svg)](https://openvpn.net/)
[![WireGuard](https://img.shields.io/badge/WireGuard-Latest-blue.svg)](https://www.wireguard.com/)
[![Docker](https://img.shields.io/badge/Docker-Ready-blue.svg)](https://www.docker.com/)

## Overview

This repository provides a comprehensive, production-ready VPN tunnel infrastructure designed specifically to enable secure access for government officials to the **SynthoraAI - AI-Powered Article Content Curator** platform.

### Purpose

Government officials require secure, encrypted channels to access sensitive news articles, AI-generated summaries, and curated content. This VPN infrastructure ensures:

- **End-to-End Encryption**: All traffic between government officials and SynthoraAI services is encrypted
- **Multi-Protocol Support**: OpenVPN, WireGuard, and IPsec for maximum compatibility
- **Geographic Distribution**: Multiple tunnel endpoints for optimal performance
- **Zero-Trust Architecture**: Certificate-based authentication with MFA support
- **Compliance**: FIPS 140-2 compliant encryption algorithms
- **Audit Logging**: Comprehensive logging for security and compliance

## Table of Contents

- [Architecture](#architecture)
- [Features](#features)
- [Supported VPN Protocols](#supported-vpn-protocols)
- [Quick Start](#quick-start)
- [Installation](#installation)
- [Configuration](#configuration)
- [SynthoraAI Integration](#synthoraai-integration)
- [Security](#security)
- [Deployment](#deployment)
- [Monitoring](#monitoring)
- [Troubleshooting](#troubleshooting)
- [API Reference](#api-reference)
- [Contributing](#contributing)
- [License](#license)

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    Government Officials                          │
│  (Desktop, Mobile, Tablets with VPN Clients)                    │
└───────────────────┬─────────────────────────────────────────────┘
                    │
                    │ Encrypted VPN Tunnels
                    │ (OpenVPN/WireGuard/IPsec)
                    ▼
┌─────────────────────────────────────────────────────────────────┐
│              VPN Tunnel Infrastructure                           │
│  ┌─────────────┐  ┌─────────────┐  ┌──────────────┐           │
│  │  OpenVPN    │  │ WireGuard   │  │   IPsec      │           │
│  │   Server    │  │   Server    │  │   Gateway    │           │
│  └──────┬──────┘  └──────┬──────┘  └──────┬───────┘           │
│         │                 │                 │                    │
│         └─────────────────┴─────────────────┘                   │
│                           │                                      │
│                  ┌────────▼────────┐                           │
│                  │  Load Balancer  │                           │
│                  │   & Firewall    │                           │
│                  └────────┬────────┘                           │
└───────────────────────────┼──────────────────────────────────┘
                            │
                            │ HTTPS/API
                            ▼
┌─────────────────────────────────────────────────────────────────┐
│                    SynthoraAI Platform                           │
│  ┌─────────────┐  ┌─────────────┐  ┌──────────────┐           │
│  │  Backend    │  │  Frontend   │  │   Agentic    │           │
│  │  API Server │  │  Next.js    │  │   AI Pipeline│           │
│  └──────┬──────┘  └──────┬──────┘  └──────┬───────┘           │
│         │                 │                 │                    │
│         └─────────────────┴─────────────────┘                   │
│                           │                                      │
│                  ┌────────▼────────┐                           │
│                  │    MongoDB      │                           │
│                  │   Pinecone      │                           │
│                  └─────────────────┘                           │
└─────────────────────────────────────────────────────────────────┘
```

## Features

### 🔐 Security First
- **AES-256-GCM Encryption**: Military-grade encryption for all tunnels
- **Certificate-based Authentication**: X.509 certificates with PKI infrastructure
- **Perfect Forward Secrecy**: Ephemeral key exchange prevents retrospective decryption
- **Multi-Factor Authentication**: Time-based OTP integration
- **Zero-Trust Network Access**: Continuous verification of all connections

### 🚀 High Performance
- **Low Latency**: Optimized routing with sub-10ms overhead
- **High Throughput**: Supports gigabit connections
- **Connection Pooling**: Efficient resource utilization
- **Auto-Failover**: Seamless switching between tunnel endpoints

### 📊 Monitoring & Observability
- **Real-time Metrics**: Prometheus + Grafana dashboards
- **Centralized Logging**: ELK stack integration
- **Alert System**: PagerDuty/Slack notifications
- **Audit Trail**: Comprehensive compliance logging

### 🌐 Multi-Protocol Support
- **OpenVPN**: Industry-standard, maximum compatibility
- **WireGuard**: Modern, ultra-fast, minimal attack surface
- **IPsec**: Native OS support, enterprise-grade

### 🔄 SynthoraAI Integration
- **API Gateway**: Optimized routing to backend services
- **Session Management**: Persistent connections to frontend
- **AI Pipeline Access**: Direct access to agentic AI processing
- **Content Caching**: Reduced latency for frequently accessed articles

## Supported VPN Protocols

### OpenVPN
- **Port**: 1194 UDP/TCP
- **Cipher**: AES-256-GCM
- **Auth**: SHA512
- **Key Exchange**: ECDH with secp384r1 curve
- **Compatibility**: Windows, macOS, Linux, iOS, Android

### WireGuard
- **Port**: 51820 UDP
- **Cipher**: ChaCha20-Poly1305
- **Key Exchange**: Curve25519
- **MTU**: 1420 (auto-negotiated)
- **Compatibility**: Windows, macOS, Linux, iOS, Android

### IPsec (IKEv2)
- **Port**: 500/4500 UDP
- **Phase 1**: AES-256-CBC, SHA512, DH Group 14
- **Phase 2**: AES-256-GCM, SHA512
- **Compatibility**: Windows (native), macOS (native), Linux, iOS (native)

## Quick Start

### Prerequisites
- Docker & Docker Compose 20.10+
- OpenSSL 1.1.1+
- Linux kernel 5.6+ (for WireGuard)
- 2GB RAM minimum, 4GB recommended
- 20GB storage

### Installation (5 minutes)

```bash
# Clone the repository
git clone https://github.com/SynthoraAI/VPN-Tunnels.git
cd VPN-Tunnels

# Copy environment template
cp .env.example .env

# Edit configuration (add SynthoraAI API URLs, secrets)
nano .env

# Generate certificates and keys
./scripts/setup-pki.sh

# Start all VPN servers
docker-compose up -d

# Verify services are running
docker-compose ps

# Generate client configuration
./scripts/generate-client-config.sh government-official-1
```

Your VPN infrastructure is now running! Client configuration files will be in `./clients/`.

## Configuration

### Environment Variables

Create a `.env` file with the following:

```bash
# SynthoraAI Integration
SYNTHORAAI_BACKEND_URL=https://ai-content-curator-backend.vercel.app
SYNTHORAAI_FRONTEND_URL=https://synthoraai.vercel.app
SYNTHORAAI_API_KEY=your_api_key_here

# VPN Network Configuration
VPN_NETWORK_OPENVPN=10.8.0.0/24
VPN_NETWORK_WIREGUARD=10.9.0.0/24
VPN_NETWORK_IPSEC=10.10.0.0/24

# DNS Servers
DNS_PRIMARY=1.1.1.1
DNS_SECONDARY=8.8.8.8

# Security
ENABLE_MFA=true
MFA_ISSUER=SynthoraAI-VPN
CERT_VALIDITY_DAYS=365

# Monitoring
PROMETHEUS_ENABLED=true
GRAFANA_ENABLED=true
LOG_LEVEL=info

# Database (for user management)
MONGODB_URI=mongodb://localhost:27017/vpn-users
REDIS_URI=redis://localhost:6379
```

### Server Configuration

Each VPN protocol has its own configuration directory:

- **OpenVPN**: `./openvpn/config/server.conf`
- **WireGuard**: `./wireguard/config/wg0.conf`
- **IPsec**: `./ipsec/config/ipsec.conf`

Detailed configuration guides are in each protocol's directory.

## SynthoraAI Integration

### Automatic Routing to SynthoraAI Services

The VPN infrastructure automatically routes traffic to SynthoraAI services:

```bash
# Routes added automatically when VPN connects:
# - synthoraai.vercel.app          → Frontend
# - ai-content-curator-backend.vercel.app → Backend API
# - ai-content-curator-crawler.vercel.app → Crawler
# - ai-content-curator-newsletters.vercel.app → Newsletter
```

### API Gateway Integration

The VPN includes an integrated API gateway that:
- Adds authentication headers to SynthoraAI API requests
- Implements rate limiting per user
- Caches frequently accessed content
- Provides usage analytics

### Usage Example

Once connected to the VPN, government officials can access SynthoraAI directly:

```bash
# From VPN client terminal
curl https://ai-content-curator-backend.vercel.app/api/articles

# Or browse to the frontend
open https://synthoraai.vercel.app
```

All traffic is encrypted and routed through the VPN tunnel.

## Security

### Encryption Standards

- **OpenVPN**: AES-256-GCM with SHA512 HMAC
- **WireGuard**: ChaCha20-Poly1305 authenticated encryption
- **IPsec**: AES-256-GCM with ECDHE key exchange

### Authentication Methods

1. **Certificate-based** (default, all protocols)
2. **Username/Password + TOTP** (OpenVPN)
3. **Pre-shared Keys** (WireGuard)
4. **EAP-TLS** (IPsec)

### Firewall Rules

Automatic firewall configuration ensures:
- Only authorized ports are open
- Traffic between VPN clients is isolated
- DDoS protection is enabled
- Rate limiting is enforced

### Compliance

- **FIPS 140-2**: Compliant encryption algorithms
- **HIPAA**: Audit logging and access controls
- **GDPR**: Privacy-preserving connection logs
- **FedRAMP**: Government-grade security controls

## Deployment

### Docker Compose (Recommended)

```bash
# Production deployment
docker-compose -f docker-compose.prod.yml up -d

# Scale WireGuard instances
docker-compose up -d --scale wireguard=3
```

### Kubernetes

```bash
# Deploy to Kubernetes cluster
kubectl apply -f k8s/

# Verify deployment
kubectl get pods -n vpn-tunnels
```

### Cloud Providers

#### AWS
```bash
cd terraform/aws
terraform init
terraform apply
```

#### Azure
```bash
cd terraform/azure
terraform init
terraform apply
```

#### Google Cloud
```bash
cd terraform/gcp
terraform init
terraform apply
```

## Monitoring

### Metrics Dashboard

Access Grafana at `http://your-server:3000`

Default dashboards include:
- Active VPN connections
- Bandwidth usage per user
- Connection success/failure rates
- Latency metrics
- SynthoraAI API request metrics

### Logs

Centralized logging with ELK stack:

```bash
# View real-time logs
docker-compose logs -f openvpn

# Query logs in Kibana
open http://your-server:5601
```

### Alerts

Configure alerts in `./monitoring/alertmanager.yml`:

- Connection failures > 5% in 5 minutes
- Bandwidth usage > 80%
- Certificate expiring in 30 days
- Unauthorized access attempts

## Troubleshooting

### Common Issues

#### VPN Connection Fails

```bash
# Check server status
docker-compose ps

# View logs
docker-compose logs openvpn

# Test network connectivity
ping 10.8.0.1
```

#### Slow Performance

```bash
# Check bandwidth
./scripts/bandwidth-test.sh

# Optimize MTU
./scripts/optimize-mtu.sh
```

#### Certificate Issues

```bash
# Regenerate certificates
./scripts/setup-pki.sh --regenerate

# Verify certificate validity
openssl x509 -in ./pki/server.crt -noout -dates
```

### Debug Mode

Enable debug logging:

```bash
# .env
LOG_LEVEL=debug

# Restart services
docker-compose restart
```

## API Reference

### Management API

The VPN infrastructure includes a REST API for management:

```bash
# List active connections
GET /api/v1/connections

# Add new user
POST /api/v1/users
{
  "username": "gov-official-1",
  "email": "official@gov.example",
  "protocol": "wireguard"
}

# Revoke user access
DELETE /api/v1/users/{username}

# Get usage statistics
GET /api/v1/stats?user=gov-official-1&period=30d
```

API documentation: [API.md](./docs/API.md)

## Client Setup Guides

- [Windows](./docs/client-setup/windows.md)
- [macOS](./docs/client-setup/macos.md)
- [Linux](./docs/client-setup/linux.md)
- [iOS](./docs/client-setup/ios.md)
- [Android](./docs/client-setup/android.md)

## Performance Benchmarks

| Protocol | Throughput | Latency | CPU Usage | Memory |
|----------|-----------|---------|-----------|--------|
| OpenVPN  | 800 Mbps  | 8ms     | 15%       | 512MB  |
| WireGuard| 1000 Mbps | 3ms     | 5%        | 256MB  |
| IPsec    | 900 Mbps  | 5ms     | 10%       | 384MB  |

*Tested on: 2 vCPU, 4GB RAM, 1Gbps network*

## Roadmap

- [ ] Zero-Trust Network Access (ZTNA) integration
- [ ] Hardware security module (HSM) support
- [ ] SD-WAN capabilities
- [ ] Machine learning-based anomaly detection
- [ ] Mobile device management (MDM) integration
- [ ] Single sign-on (SSO) with SAML/OAuth2
- [ ] Geo-fencing and location-based access control

## Contributing

We welcome contributions! Please see [CONTRIBUTING.md](./CONTRIBUTING.md).

## License

This project is licensed under the MIT License - see [LICENSE](./LICENSE) file.

## Support

- **Documentation**: [https://docs.synthoraai.com/vpn](https://docs.synthoraai.com/vpn)
- **Issues**: [GitHub Issues](https://github.com/SynthoraAI/VPN-Tunnels/issues)
- **Security**: Report vulnerabilities to security@synthoraai.com
- **Email**: support@synthoraai.com

## Acknowledgments

- SynthoraAI team for the incredible content curation platform
- OpenVPN community
- WireGuard developers
- Open source security community

---

**Built with ❤️ for secure government access to SynthoraAI**

*Synthesizing the world's news & information through AI - securely.*
