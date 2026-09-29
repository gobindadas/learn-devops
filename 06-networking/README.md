# 06 - Networking Fundamentals for DevOps

Networking is the backbone of every distributed system. As a DevOps engineer, you
need to understand how traffic flows between services, how DNS resolves names to
addresses, how load balancers distribute requests, and how TLS secures
communication. This section covers the core networking concepts you will encounter
daily and provides production-ready configurations for the most common tools.

---

## Table of Contents

1. [The OSI Model](#the-osi-model)
2. [TCP/IP in Practice](#tcpip-in-practice)
3. [DNS -- The Internet's Phone Book](#dns----the-internets-phone-book)
4. [HTTP and HTTPS](#http-and-https)
5. [Load Balancing](#load-balancing)
6. [Reverse Proxies](#reverse-proxies)
7. [SSL/TLS](#ssltls)
8. [Common Ports Reference](#common-ports-reference)
9. [Network Troubleshooting Methodology](#network-troubleshooting-methodology)
10. [Directory Layout](#directory-layout)

---

## The OSI Model

The OSI (Open Systems Interconnection) model is a conceptual framework that
describes how data moves across a network in seven layers. You do not need to
memorize every detail, but understanding which layer a problem occurs at will
dramatically speed up your troubleshooting.

| Layer | Name         | What It Does                            | DevOps Examples                    |
|-------|--------------|-----------------------------------------|------------------------------------|
| 7     | Application  | End-user protocols (HTTP, DNS, SMTP)    | Nginx configs, API gateways        |
| 6     | Presentation | Data encoding, encryption, compression  | TLS/SSL, gzip compression          |
| 5     | Session      | Manages connections and sessions        | TCP sessions, WebSocket keepalives |
| 4     | Transport    | Reliable delivery (TCP) or fast (UDP)   | Port numbers, firewall rules       |
| 3     | Network      | Routing and IP addressing               | IP tables, VPC routing, subnets    |
| 2     | Data Link    | MAC addresses, switches, VLANs          | Network interface configs          |
| 1     | Physical     | Cables, wireless signals, hardware      | Data center cabling                |

**Why it matters:** When a service is unreachable, you need to isolate the layer.
Can you ping the host (Layer 3)? Can you connect to the port (Layer 4)? Does the
HTTP request succeed (Layer 7)? Each layer narrows the problem.

---

## TCP/IP in Practice

TCP/IP is the actual protocol suite that powers the internet. While OSI is a
teaching model, TCP/IP is what runs in production.

### The TCP Three-Way Handshake

Every TCP connection starts with three packets:

```
Client -> Server:  SYN        (I want to connect)
Server -> Client:  SYN-ACK    (OK, I acknowledge)
Client -> Server:  ACK        (Connection established)
```

This is relevant when you see connection timeouts -- if the SYN never gets a
SYN-ACK back, the connection hangs. Common causes: firewall blocking the port,
the service is not listening, or a security group rule is missing.

### TCP vs UDP

| Feature        | TCP                          | UDP                        |
|----------------|------------------------------|----------------------------|
| Reliability    | Guaranteed delivery          | Best-effort delivery       |
| Ordering       | Packets arrive in order      | No ordering guarantee      |
| Speed          | Slower (overhead)            | Faster (no overhead)       |
| Use cases      | HTTP, SSH, databases         | DNS queries, video, VoIP   |

---

## DNS -- The Internet's Phone Book

DNS (Domain Name System) translates human-readable names like `app.example.com`
into IP addresses like `10.0.1.42`. Understanding DNS is critical because
virtually every network request begins with a DNS lookup.

### Key Record Types

| Record | Purpose                                           | Example                         |
|--------|---------------------------------------------------|---------------------------------|
| A      | Maps a name to an IPv4 address                    | `app.example.com -> 10.0.1.42`  |
| AAAA   | Maps a name to an IPv6 address                    | `app.example.com -> 2001:db8::1`|
| CNAME  | Alias pointing to another name                    | `www -> app.example.com`        |
| MX     | Mail server for a domain                          | `example.com -> mail.example.com`|
| NS     | Authoritative name server for a zone              | `example.com -> ns1.example.com`|
| TXT    | Arbitrary text (SPF, DKIM, domain verification)   | `v=spf1 include:...`           |
| SRV    | Service discovery (port + host for a service)     | `_http._tcp.example.com`       |
| SOA    | Start of Authority (zone metadata, TTLs)          | Zone serial, refresh intervals  |
| PTR    | Reverse lookup (IP to name)                       | `42.1.0.10 -> app.example.com` |

### DNS Resolution Flow

```
Application -> Local Resolver Cache -> Recursive Resolver -> Root Server
    -> TLD Server (.com) -> Authoritative Server -> IP Address returned
```

### Common DNS Issues

- **High TTL after migration:** Old IPs cached for hours. Lower TTL before
  migrations, then restore it afterward.
- **NXDOMAIN:** The name does not exist. Check for typos in the record or zone.
- **SERVFAIL:** The authoritative server failed to respond. Check nameserver health.
- **Split-horizon DNS:** Internal and external resolvers return different IPs.
  This is intentional but confusing if you are unaware of it.

See `dns/dns-troubleshooting.sh` for hands-on commands.

---

## HTTP and HTTPS

HTTP (Hypertext Transfer Protocol) is the foundation of web communication. HTTPS
is HTTP encrypted with TLS.

### HTTP Request Flow

```
Client                          Server
  |--- GET /api/users HTTP/1.1 --->|
  |    Host: api.example.com       |
  |    Authorization: Bearer ...   |
  |                                |
  |<-- HTTP/1.1 200 OK -----------|
  |    Content-Type: application/json
  |    {"users": [...]}            |
```

### Key HTTP Status Codes for DevOps

| Code | Meaning               | What to Check                                 |
|------|-----------------------|-----------------------------------------------|
| 200  | OK                    | Everything is fine                             |
| 301  | Moved Permanently     | Check redirect rules in your proxy config     |
| 400  | Bad Request           | Client sent malformed request                 |
| 401  | Unauthorized          | Missing or invalid authentication             |
| 403  | Forbidden             | Valid auth but insufficient permissions        |
| 404  | Not Found             | Check routing rules and upstream paths         |
| 429  | Too Many Requests     | Rate limiting is active                        |
| 500  | Internal Server Error | Application crash -- check application logs    |
| 502  | Bad Gateway           | Proxy cannot reach the upstream/backend        |
| 503  | Service Unavailable   | Backend is overloaded or down                  |
| 504  | Gateway Timeout       | Backend took too long to respond               |

### HTTP/1.1 vs HTTP/2 vs HTTP/3

- **HTTP/1.1:** One request per TCP connection (or pipelined, rarely used).
- **HTTP/2:** Multiplexed streams over a single TCP connection. Binary framing.
  Supported by all modern reverse proxies.
- **HTTP/3:** Uses QUIC (UDP-based) instead of TCP. Faster connection setup.
  Still gaining adoption in enterprise environments.

---

## Load Balancing

Load balancing distributes incoming traffic across multiple backend servers to
improve availability, reliability, and performance.

### Load Balancing Algorithms

| Algorithm       | How It Works                                    | Best For                        |
|-----------------|-------------------------------------------------|---------------------------------|
| Round Robin     | Requests go to each server in turn              | Equal-capacity servers          |
| Weighted        | Servers get traffic proportional to weight       | Mixed-capacity servers          |
| Least Connections | Sends to the server with fewest active conns  | Variable request durations      |
| IP Hash         | Same client IP always goes to same server       | Session persistence (sticky)    |
| Random          | Random server selection                         | Simple, good at scale           |

### Layer 4 vs Layer 7 Load Balancing

- **Layer 4 (Transport):** Routes based on IP and port. Faster, less flexible.
  Cannot inspect HTTP headers or URLs. Example: HAProxy in TCP mode.
- **Layer 7 (Application):** Routes based on HTTP headers, URLs, cookies. More
  flexible, slightly more overhead. Example: Nginx, HAProxy in HTTP mode.

### Health Checks

Load balancers must know which backends are healthy. Two common types:

- **TCP health check:** Can I open a TCP connection to this port? Fast but only
  confirms the port is open.
- **HTTP health check:** Does GET /healthz return 200? More reliable -- confirms
  the application is actually serving.

See `nginx/nginx.conf` and `haproxy/haproxy.cfg` for working configurations.

---

## Reverse Proxies

A reverse proxy sits in front of your application servers and handles incoming
client requests. It is "reverse" because it acts on behalf of the servers, not
the clients.

### What a Reverse Proxy Does

- **TLS termination:** Handles SSL/TLS so your app does not have to.
- **Load balancing:** Distributes requests across backend servers.
- **Caching:** Stores responses to serve repeated requests faster.
- **Compression:** Compresses responses to reduce bandwidth.
- **Security:** Adds headers, rate limiting, and hides backend topology.
- **Routing:** Sends requests to different backends based on the URL path.

### Common Reverse Proxies

| Tool     | Strengths                                   |
|----------|---------------------------------------------|
| Nginx    | Fast, widely used, great for static content |
| HAProxy  | High performance, advanced health checks    |
| Envoy    | Modern, gRPC support, service mesh ready    |
| Traefik  | Auto-discovery, native Docker/K8s support   |
| Caddy    | Automatic HTTPS, simple configuration       |

---

## SSL/TLS

TLS (Transport Layer Security) encrypts communication between clients and
servers. SSL is the predecessor to TLS and is now deprecated, but the term "SSL"
is still commonly used to refer to TLS.

### TLS Handshake (Simplified)

```
Client -> Server:  ClientHello (supported cipher suites, TLS version)
Server -> Client:  ServerHello (chosen cipher, certificate)
Client:            Verifies certificate against trusted CAs
Both:              Derive session keys
Both:              Encrypted communication begins
```

### Certificate Types

| Type           | Validation                     | Use Case                  |
|----------------|--------------------------------|---------------------------|
| Self-signed    | None (you sign it yourself)    | Development and testing   |
| DV (Domain)    | Prove you own the domain       | Most websites, APIs       |
| OV (Org)       | Verify organization identity   | Business applications     |
| EV (Extended)  | Extensive organization checks  | Financial, healthcare     |

### Certificate Chain

```
Root CA (pre-installed in browsers/OS)
  -> Intermediate CA (signs your cert)
    -> Your Server Certificate (leaf cert)
```

Your server must send both its certificate and any intermediate certificates.
Missing intermediates are the number one cause of "works in Chrome but fails in
curl" issues.

See `nginx/ssl-setup.sh` for generating certificates.

---

## Common Ports Reference

| Port  | Protocol | Service                       |
|-------|----------|-------------------------------|
| 22    | TCP      | SSH                           |
| 53    | TCP/UDP  | DNS                           |
| 80    | TCP      | HTTP                          |
| 443   | TCP      | HTTPS                         |
| 3306  | TCP      | MySQL                         |
| 5432  | TCP      | PostgreSQL                    |
| 6379  | TCP      | Redis                         |
| 8080  | TCP      | HTTP alternate (dev servers)  |
| 8443  | TCP      | HTTPS alternate               |
| 9090  | TCP      | Prometheus                    |
| 2379  | TCP      | etcd (Kubernetes)             |
| 6443  | TCP      | Kubernetes API server         |
| 10250 | TCP      | Kubelet API                   |
| 30000-32767 | TCP | Kubernetes NodePort range   |

---

## Network Troubleshooting Methodology

When a service is unreachable, work your way up the stack:

### Step 1: Is the host reachable? (Layer 3)

```bash
ping <hostname>
traceroute <hostname>    # or tracepath on some Linux distros
mtr <hostname>           # combines ping + traceroute
```

### Step 2: Is the port open? (Layer 4)

```bash
nc -zv <hostname> <port>         # netcat connection test
ss -tlnp                         # list listening ports on the local host
nmap -p <port> <hostname>        # port scan (use only on hosts you own)
curl -v telnet://<hostname>:<port>
```

### Step 3: Does the service respond? (Layer 7)

```bash
curl -vvv https://<hostname>/healthz
wget --spider https://<hostname>/
```

### Step 4: Is DNS resolving correctly?

```bash
dig <hostname>
nslookup <hostname>
host <hostname>
```

### Step 5: Check firewall and security groups

```bash
iptables -L -n -v                # Linux firewall rules
firewall-cmd --list-all          # firewalld (RHEL/CentOS/Fedora)
# Cloud: check security groups, NACLs, and route tables in your console
```

### Step 6: Check the application logs

```bash
journalctl -u <service-name> -f  # systemd service logs
kubectl logs <pod-name> -f       # Kubernetes pod logs
docker logs <container-name> -f  # Docker container logs
```

---

## Directory Layout

```
06-networking/
|-- README.md                        # This file
|-- nginx/
|   |-- nginx.conf                   # Production Nginx configuration
|   |-- ssl-setup.sh                 # SSL certificate generation script
|-- haproxy/
|   |-- haproxy.cfg                  # HAProxy load balancer configuration
|-- dns/
    |-- dns-troubleshooting.sh       # DNS diagnostic commands and explanations
```

---

## Further Reading

- **Nginx documentation:** https://nginx.org/en/docs/
- **HAProxy documentation:** https://docs.haproxy.org/
- **DNS RFC 1035:** The original DNS specification
- **Mozilla SSL Configuration Generator:** https://ssl-config.mozilla.org/
- **Cloudflare Learning Center:** Excellent free networking tutorials
