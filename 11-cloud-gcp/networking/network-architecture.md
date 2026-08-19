# GCP Networking for DevOps Engineers

A comprehensive guide to Google Cloud Platform networking concepts, services,
and architecture patterns. Designed for engineers who already know Kubernetes
networking and want to understand how GCP networking wraps around it.

---

## Table of Contents

1. [VPC Networks](#1-vpc-networks)
2. [Shared VPC](#2-shared-vpc)
3. [Cloud NAT and Cloud Router](#3-cloud-nat-and-cloud-router)
4. [Cloud Load Balancing](#4-cloud-load-balancing)
5. [Cloud CDN](#5-cloud-cdn)
6. [Cloud Armor (WAF)](#6-cloud-armor-waf)
7. [Cloud DNS](#7-cloud-dns)
8. [Private Google Access](#8-private-google-access)
9. [VPC Service Controls](#9-vpc-service-controls)
10. [Firewall Rules vs Firewall Policies](#10-firewall-rules-vs-firewall-policies)

---

## 1. VPC Networks

A VPC (Virtual Private Cloud) in GCP is a **global resource**. Unlike AWS where
a VPC is regional, a single GCP VPC spans all regions. Subnets are regional.

### Auto-Mode vs Custom-Mode

| Feature | Auto-Mode VPC | Custom-Mode VPC |
|---------|---------------|-----------------|
| Subnet creation | One subnet per region, auto-created | You define every subnet manually |
| CIDR ranges | Predetermined (`10.128.0.0/20`, etc.) | You choose all CIDR ranges |
| New regions | Subnets added automatically | You add subnets as needed |
| Use case | Dev/test, quick experiments | Production, enterprise |
| Recommendation | Avoid for production | **Always use for production** |

### Auto-Mode VPC

```
┌─────────────────────────────────────────────────────────────────────┐
│                        VPC: "default" (auto-mode)                   │
│                        Global resource                              │
│                                                                     │
│  ┌──────────────────────┐      ┌──────────────────────┐            │
│  │  us-central1         │      │  europe-west1        │            │
│  │  10.128.0.0/20       │      │  10.132.0.0/20       │            │
│  │                      │      │                      │            │
│  │  ┌──────────────┐   │      │  ┌──────────────┐   │            │
│  │  │  VM instance  │   │      │  │  VM instance  │   │  ... more  │
│  │  │  10.128.0.2   │   │      │  │  10.132.0.2   │   │    regions │
│  │  └──────────────┘   │      │  └──────────────┘   │            │
│  └──────────────────────┘      └──────────────────────┘            │
│                                                                     │
│  All subnets auto-created with predetermined CIDRs                  │
└─────────────────────────────────────────────────────────────────────┘
```

### Custom-Mode VPC (Recommended for Production)

```
┌─────────────────────────────────────────────────────────────────────┐
│                    VPC: "prod-network" (custom-mode)                 │
│                    Global resource                                   │
│                                                                     │
│  ┌──────────────────────┐      ┌──────────────────────┐            │
│  │  us-central1         │      │  europe-west1        │            │
│  │                      │      │                      │            │
│  │  ┌────────────────┐ │      │  ┌────────────────┐ │            │
│  │  │ web-subnet     │ │      │  │ web-subnet-eu  │ │            │
│  │  │ 10.0.1.0/24    │ │      │  │ 10.1.1.0/24    │ │            │
│  │  └────────────────┘ │      │  └────────────────┘ │            │
│  │  ┌────────────────┐ │      │  ┌────────────────┐ │            │
│  │  │ app-subnet     │ │      │  │ app-subnet-eu  │ │            │
│  │  │ 10.0.2.0/24    │ │      │  │ 10.1.2.0/24    │ │            │
│  │  └────────────────┘ │      │  └────────────────┘ │            │
│  │  ┌────────────────┐ │      │  ┌────────────────┐ │            │
│  │  │ db-subnet      │ │      │  │ db-subnet-eu   │ │            │
│  │  │ 10.0.3.0/24    │ │      │  │ 10.1.3.0/24    │ │            │
│  │  └────────────────┘ │      │  └────────────────┘ │            │
│  └──────────────────────┘      └──────────────────────┘            │
│                                                                     │
│  You control every CIDR — no surprises, no overlaps                 │
└─────────────────────────────────────────────────────────────────────┘
```

### Key VPC Concepts

- **Global routing**: VMs in different regions within the same VPC can
  communicate via internal IPs without any peering or VPN.
- **Subnets are regional**: A subnet lives in one region but is accessible
  from any zone in that region.
- **Secondary ranges**: Subnets can have secondary IP ranges, commonly used
  for GKE Pod and Service CIDRs.
- **Internal DNS**: GCP provides automatic internal DNS
  (`VM_NAME.ZONE.c.PROJECT_ID.internal`).

### Converting Auto-Mode to Custom-Mode

You can convert an auto-mode VPC to custom-mode (one-way, irreversible):

```bash
gcloud compute networks update default --switch-to-custom-subnet-mode
```

---

## 2. Shared VPC

Shared VPC lets you designate a **host project** that owns the VPC, then
**service projects** attach to it. This centralizes network management while
letting teams manage their own compute resources.

### When to Use Shared VPC

- Multi-team organizations needing centralized network control
- Compliance requirements for network segmentation
- Separation of duties: network admins vs application developers
- When you need resources across projects to communicate via internal IPs

### Architecture

```
┌──────────────────────────────────────────────────────────────────────────┐
│                          GCP Organization                                │
│                                                                          │
│  ┌─────────────────────────────────────────────────────────┐            │
│  │              Host Project: "network-hub"                 │            │
│  │                                                         │            │
│  │  ┌───────────────────────────────────────────────────┐ │            │
│  │  │            Shared VPC: "corp-network"              │ │            │
│  │  │                                                   │ │            │
│  │  │  ┌─────────────────┐  ┌─────────────────┐       │ │            │
│  │  │  │  web-subnet     │  │  data-subnet    │       │ │            │
│  │  │  │  10.0.1.0/24    │  │  10.0.3.0/24    │       │ │            │
│  │  │  └────────┬────────┘  └────────┬────────┘       │ │            │
│  │  │  ┌────────┴────────┐           │                 │ │            │
│  │  │  │  app-subnet     │           │                 │ │            │
│  │  │  │  10.0.2.0/24    │           │                 │ │            │
│  │  │  └────────┬────────┘           │                 │ │            │
│  │  └───────────┼────────────────────┼─────────────────┘ │            │
│  └──────────────┼────────────────────┼───────────────────┘            │
│                 │                    │                                  │
│        ┌────────┴────────┐  ┌───────┴─────────┐                       │
│        │                 │  │                  │                       │
│  ┌─────┴───────────┐ ┌──┴──┴──────────┐ ┌────┴───────────┐          │
│  │ Service Project  │ │ Service Project │ │ Service Project│          │
│  │ "team-frontend"  │ │ "team-backend"  │ │ "team-data"   │          │
│  │                  │ │                 │ │                │          │
│  │ VMs use          │ │ VMs use         │ │ VMs use        │          │
│  │ web-subnet       │ │ app-subnet      │ │ data-subnet    │          │
│  │ (10.0.1.0/24)    │ │ (10.0.2.0/24)   │ │ (10.0.3.0/24)  │          │
│  └──────────────────┘ └─────────────────┘ └────────────────┘          │
│                                                                          │
│  Network team manages VPC in host project                                │
│  App teams deploy resources in service projects using shared subnets     │
└──────────────────────────────────────────────────────────────────────────┘
```

### IAM Roles for Shared VPC

| Role | Granted To | Purpose |
|------|-----------|---------|
| `roles/compute.xpnAdmin` | Network admins | Enable Shared VPC, attach service projects |
| `roles/compute.networkUser` | Service project users | Use subnets from the host project |
| `roles/compute.networkViewer` | Auditors | View network config (read-only) |

### Key Constraints

- A project can be a host project **or** a service project, not both.
- A service project can only attach to one host project.
- Resources in different service projects on the same Shared VPC can
  communicate via internal IPs (subject to firewall rules).

---

## 3. Cloud NAT and Cloud Router

### Cloud NAT

Cloud NAT provides outbound internet access for VMs without external IPs.
Unlike a traditional NAT gateway VM, Cloud NAT is a **managed, distributed,
software-defined** service — no single point of failure.

### Cloud Router

Cloud Router is a fully distributed, managed Google Cloud service that
provides dynamic routing using BGP. Cloud NAT depends on Cloud Router for
regional awareness, though no BGP session is required for NAT alone.

### How They Work Together

```
                        Internet
                           │
                           ▼
                  ┌────────────────┐
                  │   Cloud NAT    │
                  │   (managed)    │
                  │                │
                  │  NAT IPs:     │
                  │  35.x.x.1     │
                  │  35.x.x.2     │
                  └───────┬────────┘
                          │
                  ┌───────┴────────┐
                  │  Cloud Router  │
                  │  (regional)    │
                  │                │
                  │  ASN: 64514    │
                  └───────┬────────┘
                          │
            ┌─────────────┼─────────────┐
            │             │             │
     ┌──────┴─────┐ ┌────┴──────┐ ┌───┴────────┐
     │ Subnet A   │ │ Subnet B  │ │ Subnet C   │
     │ 10.0.1.0/24│ │ 10.0.2.0/24│ │ 10.0.3.0/24│
     │            │ │           │ │            │
     │ ┌────┐    │ │ ┌────┐   │ │ ┌────────┐ │
     │ │ VM │    │ │ │ VM │   │ │ │GKE Node│ │
     │ │(no │    │ │ │(no │   │ │ │(no ext │ │
     │ │ext │    │ │ │ext │   │ │ │  IP)   │ │
     │ │ IP)│    │ │ │ IP)│   │ │ └────────┘ │
     │ └────┘    │ │ └────┘   │ │            │
     └───────────┘ └──────────┘ └────────────┘

     All outbound traffic → Cloud NAT → Internet
     No external IPs needed on any instance
```

### Cloud NAT Configuration Options

| Option | Description |
|--------|-------------|
| NAT IP allocation | Auto or manual (static IPs) |
| Source subnet ranges | All subnets or specific ones |
| Min ports per VM | Minimum NAT ports allocated per VM (default: 64) |
| Enable logging | Log NAT translations for debugging |
| Endpoint-independent mapping | Required for some protocols (e.g., WebRTC) |

### Cloud Router Additional Uses

Cloud Router is not only for Cloud NAT. It also powers:

- **Cloud VPN**: Dynamic routes via BGP with on-prem or other clouds
- **Cloud Interconnect**: Dedicated or partner interconnect to on-prem
- **Custom route advertisements**: Advertise custom IP ranges to peers

---

## 4. Cloud Load Balancing

GCP load balancing is fully distributed and software-defined — no physical
load balancer instances to manage. GCP offers several load balancer types
depending on your traffic.

### Architecture Overview

```
                         Users
                           │
                           ▼
              ┌────────────────────────┐
              │  Google Front End (GFE) │
              │  Global Anycast IP     │
              └───────────┬────────────┘
                          │
            ┌─────────────┼─────────────┐
            ▼             ▼             ▼
     ┌────────────┐ ┌───────────┐ ┌───────────┐
     │ us-central1│ │ europe-w1 │ │ asia-east1│
     │            │ │           │ │           │
     │ Backend    │ │ Backend   │ │ Backend   │
     │ Service    │ │ Service   │ │ Service   │
     │ (MIG/NEG)  │ │ (MIG/NEG)  │ │ (MIG/NEG)  │
     └────────────┘ └───────────┘ └───────────┘

     GFE routes to the nearest healthy backend
     Single global anycast IP — no DNS-based geo-routing needed
```

### Load Balancer Types Comparison

| Type | Scope | Layer | Protocols | Proxy | Use Case |
|------|-------|-------|-----------|-------|----------|
| **External HTTP(S) LB** | Global | L7 | HTTP/HTTPS/HTTP2/gRPC | Yes | Web apps, APIs, microservices |
| **External SSL Proxy LB** | Global | L4 | SSL/TLS | Yes | Non-HTTP SSL traffic |
| **External TCP Proxy LB** | Global | L4 | TCP | Yes | Non-HTTP TCP traffic |
| **External Network LB** | Regional | L4 | TCP/UDP | No (passthrough) | High-performance, IP preservation |
| **Internal HTTP(S) LB** | Regional | L7 | HTTP/HTTPS/HTTP2/gRPC | Yes (Envoy) | Internal microservices |
| **Internal TCP/UDP LB** | Regional | L4 | TCP/UDP | No (passthrough) | Internal non-HTTP services |
| **Internal Cross-Region LB** | Global | L7 | HTTP/HTTPS/HTTP2/gRPC | Yes | Multi-region internal services |

### Components of an HTTP(S) Load Balancer

```
┌──────────────────────────────────────────────────────────┐
│                External HTTP(S) Load Balancer             │
│                                                          │
│  ┌──────────────┐                                       │
│  │ Forwarding   │  Global IP: 34.120.x.x               │
│  │ Rule         │  Port: 443                            │
│  └──────┬───────┘                                       │
│         ▼                                                │
│  ┌──────────────┐                                       │
│  │ Target       │  SSL certificates (Google-managed)    │
│  │ HTTPS Proxy  │  SSL policies                         │
│  └──────┬───────┘                                       │
│         ▼                                                │
│  ┌──────────────┐                                       │
│  │ URL Map      │  /api/*  → backend-api                │
│  │ (routing)    │  /app/*  → backend-app                │
│  │              │  /*      → backend-default            │
│  └──────┬───────┘                                       │
│         ▼                                                │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │ Backend Svc  │  │ Backend Svc  │  │ Backend Svc  │  │
│  │ "api"        │  │ "app"        │  │ "default"    │  │
│  │              │  │              │  │              │  │
│  │ Health check │  │ Health check │  │ Health check │  │
│  │ CDN: off     │  │ CDN: off     │  │ CDN: on      │  │
│  │ Armor: on    │  │ Armor: on    │  │ Armor: on    │  │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘  │
│         ▼                 ▼                 ▼           │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │ NEG (GKE)    │  │ MIG          │  │ Cloud        │  │
│  │ or MIG       │  │ (VM group)   │  │ Storage      │  │
│  │              │  │              │  │ Bucket       │  │
│  └──────────────┘  └──────────────┘  └──────────────┘  │
└──────────────────────────────────────────────────────────┘
```

### Backend Types

| Backend | Description | Use Case |
|---------|-------------|----------|
| **Instance Group** (MIG) | Group of Compute Engine VMs | Traditional VM workloads |
| **Network Endpoint Group** (NEG) | GKE Pods, Cloud Run, serverless | Container-native LB |
| **Cloud Storage Bucket** | Static content backend | Static websites, assets |
| **External Backend** | Internet-reachable endpoint | Hybrid/multi-cloud |

### GKE Integration

When using GKE with Ingress, you get a native HTTP(S) load balancer:

```yaml
# GKE Ingress creates a global HTTP(S) LB automatically
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-ingress
  annotations:
    kubernetes.io/ingress.global-static-ip-name: "my-ip"
    networking.gke.io/managed-certificates: "my-cert"
spec:
  defaultBackend:
    service:
      name: my-service
      port:
        number: 80
```

---

## 5. Cloud CDN

Cloud CDN caches content at Google's edge points of presence (PoPs) worldwide.
It integrates directly with the HTTP(S) load balancer — you enable it on a
backend service.

### How Cloud CDN Fits In

```
     User (Tokyo)                     User (New York)
          │                                │
          ▼                                ▼
   ┌──────────────┐                ┌──────────────┐
   │  Edge PoP    │                │  Edge PoP    │
   │  Tokyo       │                │  New York    │
   │              │                │              │
   │  CDN Cache   │                │  CDN Cache   │
   │  HIT? ──yes──┼──→ Response   │  HIT? ──yes──┼──→ Response
   │   │          │                │   │          │
   │   no         │                │   no         │
   └───┼──────────┘                └───┼──────────┘
       │                               │
       └───────────┬───────────────────┘
                   ▼
          ┌────────────────┐
          │  HTTP(S) LB    │
          │  (Origin)      │
          └────────┬───────┘
                   ▼
          ┌────────────────┐
          │  Backend       │
          │  Service       │
          └────────────────┘
```

### Cache Modes

| Mode | Behavior |
|------|----------|
| `USE_ORIGIN_HEADERS` | Respects `Cache-Control` from origin (default) |
| `CACHE_ALL_STATIC` | Auto-caches static content types (images, CSS, JS) |
| `FORCE_CACHE_ALL` | Caches everything — use with caution |

### Cache Key Configuration

By default, the cache key includes: protocol, host, and path. You can
customize to include/exclude query strings, headers, and cookies for more
granular cache control.

### Signed URLs and Signed Cookies

Cloud CDN supports signed URLs and signed cookies for restricting access
to cached content — useful for premium content or time-limited downloads.

---

## 6. Cloud Armor (WAF)

Cloud Armor is GCP's web application firewall (WAF) and DDoS protection
service. It attaches to HTTP(S) load balancer backend services.

### Architecture

```
     Attacker                 Legitimate User
        │                          │
        ▼                          ▼
┌──────────────────────────────────────────┐
│            Cloud Armor                    │
│                                          │
│  Security Policy: "web-policy"           │
│                                          │
│  Rule 1 (priority 100):                  │
│    DENY if src IP in blocklist           │
│                                          │
│  Rule 2 (priority 200):                  │
│    DENY if matches SQLi/XSS pattern     │
│                                          │
│  Rule 3 (priority 300):                  │
│    THROTTLE if > 100 req/min per IP      │
│                                          │
│  Rule 4 (priority 500):                  │
│    DENY if country NOT IN [US, CA, EU]    │
│                                          │
│  Default rule (priority 2147483647):      │
│    ALLOW                                 │
│                                          │
│  ┌─────────┐         ┌─────────┐        │
│  │ BLOCKED │         │ ALLOWED │        │
│  └─────────┘         └────┬────┘        │
└───────────────────────────┼──────────────┘
                            ▼
                   ┌────────────────┐
                   │  HTTP(S) LB    │
                   │  Backend       │
                   └────────────────┘
```

### Security Policy Rule Types

| Rule Type | Description | Example |
|-----------|-------------|---------|
| IP allowlist/denylist | Block or allow specific IPs/ranges | Block known bad actors |
| Geo-based | Filter by source country | Restrict to specific countries |
| Pre-configured WAF rules | OWASP Top 10 detections | SQLi, XSS, RCE, LFI |
| Custom rules (CEL) | Write expressions in CEL | Complex multi-condition rules |
| Rate limiting | Throttle by IP, header, or path | Protect against brute force |
| Bot management | reCAPTCHA Enterprise integration | Distinguish bots from humans |

### Adaptive Protection

Cloud Armor Adaptive Protection uses ML to detect and suggest mitigations
for L7 DDoS attacks automatically. It analyzes baseline traffic patterns and
alerts you when anomalies occur.

---

## 7. Cloud DNS

Cloud DNS is a managed, authoritative DNS service running on the same
infrastructure as Google.

### Zone Types

| Zone Type | Description | Use Case |
|-----------|-------------|----------|
| **Public zone** | Resolvable from the internet | Public-facing domains |
| **Private zone** | Resolvable only within specified VPCs | Internal service discovery |
| **Forwarding zone** | Forwards queries to on-prem DNS | Hybrid cloud DNS resolution |
| **Peering zone** | Resolves via another VPC's DNS | Cross-VPC name resolution |

### DNS Architecture for Hybrid Cloud

```
┌──────────────────────────────────────────────────────────────┐
│                          GCP                                  │
│                                                              │
│  ┌────────────────────────────────────────┐                 │
│  │            Cloud DNS                    │                 │
│  │                                        │                 │
│  │  Public Zone: example.com              │                 │
│  │    api.example.com → 34.120.x.x        │                 │
│  │    www.example.com → 34.120.x.y        │                 │
│  │                                        │                 │
│  │  Private Zone: internal.example.com    │                 │
│  │    db.internal.example.com → 10.0.3.5  │                 │
│  │    cache.internal.example.com → 10.0.3.6│                 │
│  │                                        │                 │
│  │  Forwarding Zone: corp.local           │                 │
│  │    → forward to 10.100.0.53 (on-prem)  │                 │
│  └──────────────┬─────────────────────────┘                 │
│                 │                                            │
│           Cloud VPN / Interconnect                           │
│                 │                                            │
└─────────────────┼────────────────────────────────────────────┘
                  │
         ┌────────┴────────┐
         │   On-Premises   │
         │                 │
         │  DNS: 10.100.0.53│
         │  corp.local      │
         └─────────────────┘
```

### DNSSEC

Cloud DNS supports DNSSEC for public zones to protect against DNS spoofing:

```bash
gcloud dns managed-zones update my-zone --dnssec-state on
```

### Response Policies

Response Policies let you override DNS responses at the VPC level — useful for:
- Blocking known malicious domains (sinkholing)
- Redirecting internal traffic
- Implementing split-horizon DNS

---

## 8. Private Google Access

Private Google Access (PGA) allows VMs without external IPs to reach Google
APIs and services (Cloud Storage, BigQuery, Container Registry, etc.) using
internal IP addresses.

### Why It Matters for GKE

GKE private clusters have nodes with no external IPs. Without PGA, those
nodes cannot pull container images from `gcr.io` or interact with Google APIs.

```
Without Private Google Access:

  ┌──────────┐      ╳      ┌──────────────────┐
  │ GKE Node │──────╳──────│ Google APIs       │
  │ (no ext  │      ╳      │ (storage, gcr.io) │
  │   IP)    │   BLOCKED   │                  │
  └──────────┘             └──────────────────┘


With Private Google Access:

  ┌──────────┐             ┌──────────────────┐
  │ GKE Node │─────────────│ Google APIs       │
  │ (no ext  │  Internal   │ (storage, gcr.io) │
  │   IP)    │  routing    │                  │
  └──────────┘  via PGA    └──────────────────┘
```

### Access Levels

| Type | DNS Endpoint | Description |
|------|-------------|-------------|
| **Private Google Access** | `*.googleapis.com` | Standard — routes via Google's network |
| **Private Service Connect** | Custom endpoint | VPC endpoint for Google APIs, gets internal IP |
| **Restricted VIP** | `restricted.googleapis.com` (199.36.153.4/30) | Only allows VPC-SC supported services |
| **Private VIP** | `private.googleapis.com` (199.36.153.8/30) | Allows all services, routes internally |

### Enabling Private Google Access

```bash
# Enable PGA on a subnet
gcloud compute networks subnets update my-subnet \
    --region=us-central1 \
    --enable-private-ip-google-access
```

For GKE private clusters, PGA is automatically enabled on the node subnet.

---

## 9. VPC Service Controls

VPC Service Controls (VPC-SC) create a **security perimeter** around Google
Cloud resources to prevent data exfiltration. Even if IAM allows access, the
request is denied if it crosses the perimeter boundary without authorization.

### The Problem VPC-SC Solves

```
Without VPC-SC:

  ┌──────────────┐     IAM allows     ┌─────────────────┐
  │  Compromised │────────────────────│ BigQuery         │
  │  Service     │   "Read data and   │ (sensitive data) │
  │  Account     │    copy to         │                  │
  │              │    external bucket" └────────┬────────┘
  └──────────────┘                             │
                                               ▼
                                     ┌─────────────────┐
                                     │ Attacker's      │
                                     │ GCS Bucket      │
                                     │ (external proj) │
                                     └─────────────────┘
                                     DATA EXFILTRATED!


With VPC-SC:

  ┌───────────────────────────────────────────────────┐
  │              Service Perimeter                     │
  │                                                   │
  │  ┌──────────────┐          ┌─────────────────┐   │
  │  │  Service     │──────────│ BigQuery         │   │
  │  │  Account     │  OK      │ (sensitive data) │   │
  │  └──────────────┘          └─────────────────┘   │
  │                                                   │
  └───────────────────────────────────────────────────┘
         │
         │  Copy to external bucket?
         ╳  DENIED — crosses perimeter boundary
         │
  ┌──────┴──────────┐
  │ Attacker's      │
  │ GCS Bucket      │
  └─────────────────┘
```

### Key Concepts

| Concept | Description |
|---------|-------------|
| **Access Policy** | Organization-level container for perimeters |
| **Service Perimeter** | Boundary around projects and services |
| **Access Level** | Conditions under which access is allowed (IP range, device trust, identity) |
| **Ingress Rule** | Allow specific external access INTO the perimeter |
| **Egress Rule** | Allow specific access OUT of the perimeter |
| **Perimeter Bridge** | Allow two perimeters to exchange data |

### Protected Services

VPC-SC can protect services including:
- Cloud Storage
- BigQuery
- Cloud SQL
- Cloud Spanner
- Pub/Sub
- Cloud KMS
- Container Registry / Artifact Registry
- And many more (check the docs for the current list)

### Dry-Run Mode

Always start with dry-run mode to identify violations before enforcing:

```bash
# Create perimeter in dry-run mode
gcloud access-context-manager perimeters dry-run create my-perimeter \
    --title="Production Perimeter" \
    --resources="projects/12345" \
    --restricted-services="storage.googleapis.com,bigquery.googleapis.com"

# Check violations in logs before enforcing
# Log filter: protoPayload.metadata.@type="type.googleapis.com/google.cloud.audit.VpcServiceControlAuditMetadata"
```

---

## 10. Firewall Rules vs Firewall Policies

GCP offers two mechanisms for controlling network traffic: traditional
**VPC firewall rules** and hierarchical **firewall policies**.

### VPC Firewall Rules

VPC firewall rules are applied at the VPC network level. Each rule is
independent with a priority number.

```
┌──────────────────────────────────────────────────┐
│                  VPC Network                      │
│                                                  │
│  Firewall Rules (evaluated by priority):         │
│                                                  │
│  Priority 100: ALLOW tcp:22 from 10.0.0.0/8     │
│       ↓                                          │
│  Priority 200: ALLOW tcp:443 from 0.0.0.0/0     │
│       ↓                                          │
│  Priority 500: DENY tcp:22 from 0.0.0.0/0       │
│       ↓                                          │
│  Priority 65534: ALLOW internal (default)         │
│       ↓                                          │
│  Priority 65535: DENY all (implied)               │
│                                                  │
│  Target: by tag, service account, or all instances│
└──────────────────────────────────────────────────┘
```

### Hierarchical Firewall Policies

Firewall policies can be applied at the **organization** or **folder** level,
enforcing rules across multiple projects and VPCs. They are evaluated before
VPC firewall rules.

```
┌──────────────────────────────────────────────────────────────┐
│  Organization                                                 │
│  ┌──────────────────────────────────────────────────────┐    │
│  │  Org-level Firewall Policy                            │    │
│  │  "Deny all ingress from known-bad IPs (DENY)"        │    │
│  │  "Allow SSH from corp range (ALLOW)"                  │    │
│  │  "Allow health checks from GCP ranges (ALLOW)"       │    │
│  │  "Everything else: GOTO_NEXT"                         │    │
│  └──────────────────────────┬───────────────────────────┘    │
│                             ▼                                 │
│  ┌──────────────────────────────────────────────────────┐    │
│  │  Folder: "Production"                                 │    │
│  │  ┌──────────────────────────────────────────────┐    │    │
│  │  │  Folder-level Firewall Policy                 │    │    │
│  │  │  "Deny all egress to internet (DENY)"         │    │    │
│  │  │  "Allow egress to Google APIs (ALLOW)"        │    │    │
│  │  │  "Everything else: GOTO_NEXT"                 │    │    │
│  │  └──────────────────────┬───────────────────────┘    │    │
│  │                         ▼                             │    │
│  │  ┌──────────────────────────────────────────────┐    │    │
│  │  │  Project: "my-prod-project"                   │    │    │
│  │  │  ┌──────────────────────────────────────┐    │    │    │
│  │  │  │  VPC Firewall Rules                   │    │    │    │
│  │  │  │  (Standard per-network rules)         │    │    │    │
│  │  │  └──────────────────────────────────────┘    │    │    │
│  │  └──────────────────────────────────────────────┘    │    │
│  └──────────────────────────────────────────────────────┘    │
└──────────────────────────────────────────────────────────────┘

Evaluation order:
  Org Policy → Folder Policy → VPC Firewall Rules
  (GOTO_NEXT passes to the next level)
```

### Comparison

| Feature | VPC Firewall Rules | Firewall Policies |
|---------|-------------------|-------------------|
| Scope | Single VPC network | Organization, folder, or VPC |
| Inheritance | None | Hierarchical (org → folder → project) |
| Target | Tags, service accounts, all | Tags, service accounts, all |
| Actions | ALLOW, DENY | ALLOW, DENY, GOTO_NEXT |
| Logging | Per-rule opt-in | Per-rule opt-in |
| Use case | Project-level rules | Organization-wide security baseline |
| Limit | 500 rules per network (can increase) | 2000 rules per policy |

### GOTO_NEXT Action

The `GOTO_NEXT` action is unique to firewall policies. It delegates the
decision to the next level in the hierarchy:

1. Organization firewall policy evaluates the packet
2. If `GOTO_NEXT`, the folder firewall policy evaluates
3. If `GOTO_NEXT`, the VPC firewall rules evaluate
4. If no match, the implied deny-all rule applies

### Best Practice: Defense in Depth

```
Organization Policy:
  - DENY known-bad IPs (blocklist)
  - ALLOW health check source ranges
  - GOTO_NEXT for everything else

Folder Policy (per environment):
  - Production: restrictive egress rules
  - Development: more permissive
  - GOTO_NEXT for project-specific rules

VPC Firewall Rules:
  - Application-specific allow rules
  - Use service account targets (not network tags) for GKE
  - Implied deny-all catches everything else
```

### Network Tags vs Service Accounts for Targeting

| Targeting Method | Pros | Cons |
|-----------------|------|------|
| **Network Tags** | Simple, visible in console | Any project editor can add tags — less secure |
| **Service Accounts** | IAM-controlled, more secure | Requires SA management |

**Recommendation**: Use service accounts for firewall rule targets in production.
Network tags are fine for development/testing.

---

## Quick Reference: GCP vs AWS Networking Terminology

| GCP Term | AWS Equivalent | Notes |
|----------|---------------|-------|
| VPC (global) | VPC (regional) | GCP VPCs span all regions |
| Subnet (regional) | Subnet (AZ-scoped) | GCP subnets span all zones in a region |
| Firewall rules | Security Groups + NACLs | GCP rules are stateful, network-wide |
| Cloud NAT | NAT Gateway | GCP: managed, distributed, no single point |
| Cloud Router | Transit Gateway (partial) | BGP-based dynamic routing |
| Cloud Load Balancing | ALB / NLB / GLB | GCP LBs are global by default |
| Cloud Armor | AWS WAF + Shield | Integrated with HTTP(S) LB |
| Cloud CDN | CloudFront | Enabled per backend service |
| Cloud DNS | Route 53 | Supports private zones and DNSSEC |
| Shared VPC | RAM + Transit Gateway | Simpler model for multi-project |
| VPC Peering | VPC Peering | Similar concept, non-transitive |
| Private Google Access | VPC Endpoints (gateway) | Reach Google APIs without external IP |
| VPC Service Controls | No direct equivalent | Data exfiltration prevention perimeter |
| Cloud Interconnect | Direct Connect | Dedicated connection to on-prem |
| Cloud VPN | Site-to-Site VPN | IPsec tunnels over internet |

---

## Further Reading

- [VPC Documentation](https://cloud.google.com/vpc/docs)
- [Cloud Load Balancing](https://cloud.google.com/load-balancing/docs)
- [Cloud Armor](https://cloud.google.com/armor/docs)
- [VPC Service Controls](https://cloud.google.com/vpc-service-controls/docs)
- [Network Architecture Best Practices](https://cloud.google.com/architecture/best-practices-vpc-design)
