# SynthoraAI VPN Tunnels - Architecture Documentation

## Table of Contents
- [Overview](#overview)
- [System Components](#system-components)
- [Network Architecture](#network-architecture)
- [Security Architecture](#security-architecture)
- [Data Flow](#data-flow)
- [High Availability](#high-availability)
- [Scalability](#scalability)

## Overview

The SynthoraAI VPN Tunnels infrastructure provides secure, encrypted access to the SynthoraAI content curation platform for government officials. The system employs a defense-in-depth approach with multiple layers of security.

## System Components

### 1. VPN Servers

#### OpenVPN Server
- **Technology**: OpenVPN 3.0
- **Encryption**: AES-256-GCM with SHA512 HMAC
- **Port**: 1194 UDP/TCP
- **Network**: 10.8.0.0/24
- **Max Clients**: 100 concurrent connections
- **Features**:
  - TLS 1.3
  - Certificate-based authentication
  - Perfect Forward Secrecy (PFS)
  - Compression (LZ4-v2)
  - TLS-Auth for additional security

#### WireGuard Server
- **Technology**: WireGuard (kernel module)
- **Encryption**: ChaCha20-Poly1305
- **Port**: 51820 UDP
- **Network**: 10.9.0.0/24
- **Max Clients**: 100 concurrent connections
- **Features**:
  - Lightweight and fast
  - Modern cryptography
  - Minimal attack surface
  - Roaming support

#### IPsec/IKEv2 Server
- **Technology**: strongSwan
- **Encryption**: AES-256-GCM with SHA512
- **Ports**: 500/UDP (IKE), 4500/UDP (NAT-T)
- **Network**: 10.10.0.0/24
- **Features**:
  - Native client support on all platforms
  - Certificate or EAP-MSCHAPv2 authentication
  - MOBIKE for seamless roaming
  - Perfect Forward Secrecy

### 2. API Gateway

**Purpose**: Central management and integration point

**Components**:
- Express.js application
- JWT-based authentication
- Rate limiting (1000 req/min default)
- Request/response caching (Redis)
- Prometheus metrics export
- Health check endpoints

**Endpoints**:
```
/api/v1/auth          - Authentication
/api/v1/users         - User management
/api/v1/connections   - VPN connection management
/api/v1/synthoraai    - SynthoraAI service integration
/api/v1/stats         - Usage statistics
/health               - Health checks
/metrics              - Prometheus metrics
```

### 3. Database Layer

#### MongoDB
**Purpose**: User management, audit logging, session storage

**Collections**:
- `users` - User accounts and credentials
- `sessions` - Active VPN sessions
- `audit_logs` - Security and access logs
- `certificates` - Certificate metadata

#### Redis
**Purpose**: Caching and session management

**Use Cases**:
- API response caching
- Session tokens
- Rate limiting counters
- Real-time metrics

### 4. Monitoring Stack

#### Prometheus
- Metrics collection from all services
- Alert rule evaluation
- 30-day data retention

#### Grafana
- Visual dashboards
- Real-time monitoring
- Alert visualization

#### ELK Stack
- **Elasticsearch**: Log storage and indexing
- **Logstash**: Log aggregation and processing
- **Kibana**: Log visualization and search
- **Filebeat**: Log shipping from all containers

## Network Architecture

```
Internet
    │
    ├── Government Official (Desktop/Mobile)
    │   │
    │   └── VPN Client (OpenVPN/WireGuard/IPsec)
    │       │
    │       └── Encrypted Tunnel
    │           │
    ▼           ▼
┌─────────────────────────────────────┐
│     VPN Server Infrastructure       │
│                                     │
│  ┌──────────┐  ┌──────────┐  ┌────┐│
│  │ OpenVPN  │  │WireGuard │  │IPsec││
│  │10.8.0.0/24│  │10.9.0.0/24│  │10.10.0.0/24││
│  └─────┬────┘  └─────┬────┘  └──┬─┘│
│        │              │          │  │
│        └──────┬───────┴──────────┘  │
│               │                      │
│        ┌──────▼──────┐              │
│        │  Firewall   │              │
│        │  & NAT      │              │
│        └──────┬──────┘              │
└───────────────┼──────────────────────┘
                │
         ┌──────▼──────┐
         │ API Gateway │
         │Load Balancer│
         └──────┬──────┘
                │
      ┌─────────┼─────────┐
      │         │         │
┌─────▼────┐ ┌─▼──┐ ┌────▼────┐
│SynthoraAI│ │Logs│ │Monitoring│
│ Backend  │ │DB  │ │ Stack   │
└──────────┘ └────┘ └─────────┘
```

### Network Segmentation

1. **External Zone**: Internet-facing VPN servers
2. **DMZ**: API Gateway and load balancers
3. **Internal Zone**: SynthoraAI services
4. **Management Zone**: Monitoring and logging

## Security Architecture

### Defense in Depth

**Layer 1: Network Security**
- Firewall rules (iptables/nftables)
- DDoS protection
- Port knocking (optional)
- GeoIP filtering (optional)

**Layer 2: Authentication**
- Certificate-based authentication
- Multi-factor authentication (TOTP)
- Username/password with bcrypt hashing
- JWT tokens for API access

**Layer 3: Encryption**
- AES-256-GCM or ChaCha20-Poly1305
- TLS 1.3 for control channel
- Perfect Forward Secrecy (PFS)
- HMAC integrity verification

**Layer 4: Access Control**
- Role-based access control (RBAC)
- Certificate revocation lists (CRL)
- IP whitelisting (optional)
- Session timeout enforcement

**Layer 5: Monitoring & Auditing**
- Real-time intrusion detection
- Comprehensive audit logging
- Alert system for anomalies
- Regular security scans

### Certificate Hierarchy

```
Root CA (Self-signed, 10 years)
  │
  ├── Server Certificate (1 year)
  │   ├── OpenVPN Server
  │   ├── WireGuard Server
  │   └── IPsec Server
  │
  └── Client Certificates (1 year each)
      ├── gov-official-1
      ├── gov-official-2
      └── ...
```

### Compliance

- **FIPS 140-2**: Compliant cryptographic algorithms
- **HIPAA**: Audit logging and access controls
- **GDPR**: Privacy-preserving logs, data retention policies
- **FedRAMP**: Government-grade security controls

## Data Flow

### 1. Client Connection Flow

```
1. Client initiates VPN connection
2. VPN server verifies certificate
3. (Optional) MFA token verification
4. Server assigns IP address
5. Client routes traffic through tunnel
6. Firewall rules applied
7. NAT to internal networks
8. Access to SynthoraAI services
```

### 2. API Request Flow

```
1. VPN client makes API request
2. Request passes through VPN tunnel
3. API Gateway receives request
4. JWT token verification
5. Rate limiting check
6. Cache lookup (Redis)
7. If cache miss:
   a. Forward to SynthoraAI backend
   b. Receive response
   c. Cache response
8. Return response to client
9. Log request metrics
```

### 3. Monitoring Flow

```
1. All services export metrics
2. Prometheus scrapes metrics (15s interval)
3. Alert rules evaluated
4. Logs shipped to ELK stack
5. Grafana visualizes real-time data
6. Alerts sent via email/Slack/PagerDuty
```

## High Availability

### Load Balancing

- **DNS Round Robin**: Multiple A records for redundancy
- **Nginx**: Application-level load balancing
- **Health Checks**: Automatic failover on failure

### Redundancy

- **Multiple VPN Servers**: Geographic distribution
- **Database Replication**: MongoDB replica sets
- **Redis Sentinel**: Automatic failover
- **Backup Connectivity**: Multiple ISPs

### Disaster Recovery

- **Automated Backups**: Daily PKI and config backups
- **Off-site Storage**: AWS S3/Azure Blob/GCP Cloud Storage
- **Recovery Time Objective (RTO)**: < 1 hour
- **Recovery Point Objective (RPO)**: < 24 hours

## Scalability

### Horizontal Scaling

- **VPN Servers**: Add more instances behind load balancer
- **API Gateway**: Stateless, easily replicated
- **Databases**: Sharding and replication
- **Cache**: Redis cluster

### Performance Optimization

- **Connection Pooling**: Reuse connections
- **Caching**: Redis for frequent queries
- **Compression**: LZ4 for VPN traffic
- **CDN**: Static content delivery

### Capacity Planning

Current capacity:
- **Concurrent Connections**: 300 (100 per protocol)
- **Throughput**: 3 Gbps aggregate
- **API Requests**: 180,000/hour (50/sec)

Scaling triggers:
- > 80% connection capacity
- > 70% bandwidth utilization
- > 500ms average API latency

---

**Last Updated**: 2025-01-16
**Version**: 1.0
**Maintained By**: SynthoraAI Infrastructure Team
