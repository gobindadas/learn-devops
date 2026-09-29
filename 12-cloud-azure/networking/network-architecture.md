# Azure Networking Architecture Guide

A practical guide to Azure networking for DevOps engineers. If you understand Kubernetes
networking (Services, Ingress, NetworkPolicies, CNI), you already have the mental model --
Azure networking maps cleanly onto those concepts at the infrastructure layer.

---

## Table of Contents

1. [VNet Design Principles](#vnet-design-principles)
2. [Hub-Spoke Topology](#hub-spoke-topology)
3. [Azure Virtual WAN](#azure-virtual-wan)
4. [Network Security: NSG vs Azure Firewall vs WAF](#network-security-comparison)
5. [Load Balancing Options](#load-balancing-options)
6. [Private Endpoints and Private Link](#private-endpoints-and-private-link)
7. [VNet Peering](#vnet-peering)
8. [Azure DNS](#azure-dns)
9. [ExpressRoute vs VPN Gateway](#expressroute-vs-vpn-gateway)
10. [Network Watcher and NSG Flow Logs](#network-watcher-and-nsg-flow-logs)

---

## VNet Design Principles

An Azure Virtual Network (VNet) is a logically isolated network in Azure -- analogous to a
VPC in AWS. Think of it as the flat network your Kubernetes nodes sit on, but one level down
in the stack.

**Key principles:**

- **Plan address space carefully.** VNets use RFC 1918 CIDR blocks. Overlapping ranges
  between VNets prevent peering. A `/16` gives 65,536 addresses -- generous enough for
  growth without wasting the private address space.
- **Segment with subnets.** Subnets partition the VNet by workload tier or function.
  Each subnet can have its own NSG (Network Security Group) and route table.
- **Use NSGs as your first line of defense.** They function like Kubernetes NetworkPolicies
  but at the VM/NIC level -- stateful L3/L4 rules applied per-subnet or per-NIC.
- **Reserve subnets for Azure services.** Some services (Application Gateway, Azure Firewall,
  Azure Bastion, VPN Gateway) require dedicated subnets with specific names.

### Three-Tier Architecture Example

```
                        ┌─────────────────────────────────────────────┐
                        │         VNet: 10.1.0.0/16                  │
                        │                                             │
  Internet ─────────────┤  ┌───────────────────────────────────────┐  │
         │              │  │  Subnet: web-tier  10.1.1.0/24        │  │
         │              │  │  NSG: allow HTTP/HTTPS from Internet  │  │
         ▼              │  │                                       │  │
  ┌─────────────┐       │  │  ┌─────────┐  ┌─────────┐            │  │
  │  Azure LB   │───────┼──┤  │ Web VM1 │  │ Web VM2 │            │  │
  │  (Public)   │       │  │  └─────────┘  └─────────┘            │  │
  └─────────────┘       │  └───────────────────────────────────────┘  │
                        │                    │                        │
                        │                    ▼                        │
                        │  ┌───────────────────────────────────────┐  │
                        │  │  Subnet: app-tier  10.1.2.0/24        │  │
                        │  │  NSG: allow from web-tier only        │  │
                        │  │                                       │  │
                        │  │  ┌─────────┐  ┌─────────┐            │  │
                        │  │  │ App VM1 │  │ App VM2 │            │  │
                        │  │  └─────────┘  └─────────┘            │  │
                        │  └───────────────────────────────────────┘  │
                        │                    │                        │
                        │                    ▼                        │
                        │  ┌───────────────────────────────────────┐  │
                        │  │  Subnet: data-tier  10.1.3.0/24       │  │
                        │  │  NSG: allow from app-tier only        │  │
                        │  │                                       │  │
                        │  │  ┌───────────┐  ┌──────────────────┐  │  │
                        │  │  │  SQL DB   │  │  Redis Cache     │  │  │
                        │  │  └───────────┘  └──────────────────┘  │  │
                        │  └───────────────────────────────────────┘  │
                        │                                             │
                        │  ┌───────────────────────────────────────┐  │
                        │  │  Subnet: mgmt  10.1.0.0/24            │  │
                        │  │  NSG: allow SSH from corporate IP     │  │
                        │  │                                       │  │
                        │  │  ┌──────────────┐                     │  │
                        │  │  │ Azure Bastion│  (replaces jump box)│  │
                        │  │  └──────────────┘                     │  │
                        │  └───────────────────────────────────────┘  │
                        └─────────────────────────────────────────────┘
```

**Azure Bastion** replaces the traditional jump box/bastion host. It provides browser-based
SSH/RDP access to VMs without exposing public IPs -- no SSH keys to manage on a jump host,
no port 22 open to the Internet.

### Creating this VNet with az CLI

```bash
# Create the VNet
az network vnet create \
  --resource-group myapp-rg \
  --name myapp-vnet \
  --address-prefix 10.1.0.0/16 \
  --location eastus

# Create subnets
az network vnet subnet create --resource-group myapp-rg --vnet-name myapp-vnet \
  --name web-tier --address-prefix 10.1.1.0/24

az network vnet subnet create --resource-group myapp-rg --vnet-name myapp-vnet \
  --name app-tier --address-prefix 10.1.2.0/24

az network vnet subnet create --resource-group myapp-rg --vnet-name myapp-vnet \
  --name data-tier --address-prefix 10.1.3.0/24

# Create an NSG that only allows HTTP/HTTPS from the Internet
az network nsg create --resource-group myapp-rg --name web-tier-nsg

az network nsg rule create --resource-group myapp-rg --nsg-name web-tier-nsg \
  --name AllowHTTP --priority 100 --direction Inbound \
  --access Allow --protocol Tcp --destination-port-ranges 80 443 \
  --source-address-prefixes Internet

# Associate NSG with subnet
az network vnet subnet update --resource-group myapp-rg --vnet-name myapp-vnet \
  --name web-tier --network-security-group web-tier-nsg
```

---

## Hub-Spoke Topology

The hub-spoke model is the standard enterprise network architecture in Azure. If you have
run multi-cluster Kubernetes with a shared ingress or service mesh control plane, the
concept is identical: centralize shared infrastructure, isolate workloads.

**Why enterprises use hub-spoke:**

- **Cost efficiency.** Shared services (firewall, VPN gateway, DNS) are deployed once in
  the hub instead of duplicated per workload.
- **Separation of concerns.** Network teams manage the hub; application teams manage their
  spokes. Maps cleanly to Azure RBAC scopes.
- **Security posture.** All traffic flows through a central firewall for inspection,
  logging, and policy enforcement.
- **Scalability.** Adding a new workload means adding a new spoke VNet and peering it to
  the hub -- no changes to existing spokes.

### Hub-Spoke Architecture

```
                                    On-Premises
                                    Data Center
                                        │
                                        │ ExpressRoute / VPN
                                        │
         ┌──────────────────────────────┼──────────────────────────────┐
         │                    Hub VNet: 10.0.0.0/16                    │
         │                              │                              │
         │  ┌──────────────┐  ┌────────┴────────┐  ┌──────────────┐  │
         │  │ VPN Gateway  │  │  Azure Firewall  │  │   Bastion    │  │
         │  │ 10.0.1.0/24  │  │  10.0.2.0/24     │  │ 10.0.3.0/24 │  │
         │  └──────────────┘  └────────┬────────┘  └──────────────┘  │
         │                             │                              │
         │  ┌──────────────────────────┼──────────────────────────┐  │
         │  │       Shared Services Subnet  10.0.4.0/24           │  │
         │  │  ┌──────────┐  ┌───────────┐  ┌──────────────────┐  │  │
         │  │  │   DNS    │  │ Jump/Mgmt │  │  Log Analytics   │  │  │
         │  │  └──────────┘  └───────────┘  └──────────────────┘  │  │
         │  └─────────────────────────────────────────────────────┘  │
         └───────────────┬──────────────────────┬───────────────────┘
                         │    VNet Peering       │
              ┌──────────┴──────────┐ ┌─────────┴───────────┐
              │                     │ │                      │
    ┌─────────┴──────────┐  ┌──────┴─┴───────────┐  ┌──────┴──────────┐
    │ Spoke 1: Prod      │  │ Spoke 2: Staging    │  │ Spoke 3: Dev    │
    │ 10.1.0.0/16        │  │ 10.2.0.0/16         │  │ 10.3.0.0/16    │
    │                    │  │                      │  │                 │
    │ ┌────────────────┐ │  │ ┌──────────────────┐ │  │ ┌─────────────┐│
    │ │ AKS Cluster    │ │  │ │ AKS Cluster      │ │  │ │ AKS Cluster ││
    │ │ App Services   │ │  │ │ App Services     │ │  │ │ VMs         ││
    │ │ SQL Databases  │ │  │ │ SQL Databases    │ │  │ │ Test DBs    ││
    │ └────────────────┘ │  │ └──────────────────┘ │  │ └─────────────┘│
    └────────────────────┘  └──────────────────────┘  └───────────────┘
```

### Routing in Hub-Spoke

By default, spokes can reach the hub but **not each other** (VNet peering is non-transitive).
To enable spoke-to-spoke communication, you must route through the hub firewall using
User Defined Routes (UDRs):

```bash
# Create a route table that sends all traffic through the hub firewall
az network route-table create \
  --resource-group spoke1-rg \
  --name spoke1-to-hub-rt

az network route-table route create \
  --resource-group spoke1-rg \
  --route-table-name spoke1-to-hub-rt \
  --name to-spoke2 \
  --address-prefix 10.2.0.0/16 \
  --next-hop-type VirtualAppliance \
  --next-hop-ip-address 10.0.2.4  # Azure Firewall private IP
```

---

## Azure Virtual WAN

Azure Virtual WAN is a managed networking service that replaces the hub-spoke topology you
would otherwise build and maintain yourself. Think of it as "hub-spoke as a service."

**When to use Virtual WAN vs manual hub-spoke:**

| Factor | Manual Hub-Spoke | Azure Virtual WAN |
|--------|-----------------|-------------------|
| Scale | < 30 VNets, few branches | Large-scale (hundreds of VNets/branches) |
| Management | You manage hub NVAs, routing, peering | Azure manages hub routing and transit |
| Branch connectivity | Manual VPN/ER config per branch | Automated branch-to-branch via SD-WAN |
| Cost | Pay for individual resources | Premium for the managed service |
| Flexibility | Full control over NVAs and routing | Limited to supported NVAs and configs |
| Transitive routing | Requires UDRs through NVA | Built-in any-to-any transit |
| Best for | Customized security requirements | Global enterprises with many branches |

**Rule of thumb:** If you have fewer than ~30 VNets and manage your own firewalls, manual
hub-spoke gives you more control at lower cost. If you are connecting dozens of branch
offices across regions with SD-WAN, Virtual WAN earns its premium.

---

## Network Security Comparison

Azure provides three layers of network security. They complement each other rather than
compete -- most production deployments use all three.

| Feature | NSG | Azure Firewall | App Gateway WAF |
|---------|-----|----------------|-----------------|
| **Layer** | L3/L4 (Network) | L3-L7 (Network + Application) | L7 (Application) |
| **Scope** | Subnet or NIC | VNet (centralized) | Per-application endpoint |
| **Use Case** | Micro-segmentation between subnets | Centralized egress/ingress filtering, FQDN filtering | OWASP protection for web apps |
| **Cost** | Free | ~$900/month (Standard) | ~$250/month (v2 WAF) |
| **Stateful** | Yes | Yes | N/A (reverse proxy) |
| **FQDN Filtering** | No (IP/port only) | Yes | N/A |
| **TLS Inspection** | No | Yes (Premium) | Yes (terminates TLS) |
| **Threat Intel** | No | Yes (Premium) | Yes (OWASP CRS rules) |
| **Logging** | NSG Flow Logs | Azure Firewall Logs | WAF Logs |

### How they work together

```
Internet
    │
    ▼
┌──────────────────┐
│  Azure Firewall   │  ← Centralized L3-L7 filtering, FQDN rules, threat intel
│  (Hub VNet)       │
└────────┬─────────┘
         │
         ▼
┌──────────────────┐
│ Application      │  ← L7 WAF (OWASP rules), SSL offload, path-based routing
│ Gateway + WAF    │
└────────┬─────────┘
         │
         ▼
┌──────────────────┐
│  NSG (Subnet)    │  ← L3/L4 micro-segmentation: only allow App GW source IPs
│  Web Tier VMs    │
└──────────────────┘
```

**K8s parallel:** NSGs are like NetworkPolicies. Azure Firewall is like an egress gateway.
Application Gateway WAF is like an Ingress controller with ModSecurity.

---

## Load Balancing Options

Azure has four load balancing services. Choosing the right one depends on whether your
traffic is HTTP or TCP/UDP, and whether you need global or regional distribution.

| Feature | Azure Load Balancer | Application Gateway | Front Door | Traffic Manager |
|---------|-------------------|--------------------|-----------|--------------------|
| **Layer** | L4 (TCP/UDP) | L7 (HTTP/HTTPS) | L7 (HTTP/HTTPS) | DNS-based |
| **Protocol** | Any TCP/UDP | HTTP, HTTPS, WebSocket | HTTP, HTTPS, WebSocket | Any (DNS only) |
| **Global/Regional** | Regional | Regional | Global | Global |
| **SSL Termination** | No | Yes | Yes | No (DNS only) |
| **WAF** | No | Yes (optional) | Yes (optional) | No |
| **Path-based routing** | No | Yes | Yes | No |
| **Session affinity** | 5-tuple hash | Cookie-based | Cookie-based | No |
| **Health probes** | TCP, HTTP | HTTP, HTTPS | HTTP, HTTPS | HTTP, HTTPS, TCP |
| **Use Case** | Non-HTTP workloads, HA Ports, internal LB | Regional web apps, SSL offload | Global web apps, CDN, acceleration | DNS failover, geographic routing |
| **Caching** | No | No | Yes (built-in CDN) | No |
| **Price** | Low (~$25/month) | Medium (~$175/month) | Medium-High (per request) | Low (~$0.75/million queries) |

### Decision Tree

```
Is it HTTP/HTTPS traffic?
├── Yes
│   ├── Need global distribution / CDN / edge acceleration?
│   │   ├── Yes → Azure Front Door
│   │   └── No → Application Gateway
│   └── Just DNS-level failover between regions?
│       └── Traffic Manager + regional Application Gateways
└── No (TCP/UDP)
    ├── Regional HA for VMs, VMSS, or internal services?
    │   └── Azure Load Balancer
    └── Global TCP/UDP? → combine Traffic Manager + Azure Load Balancer
```

**K8s parallel:** Azure Load Balancer is what backs a `Service type: LoadBalancer`. Application
Gateway maps to an Ingress controller. Front Door is like a global Ingress with CDN.
Traffic Manager is external-dns with weighted/geo records.

---

## Private Endpoints and Private Link

Private Endpoints allow you to access Azure PaaS services (Storage, SQL, Key Vault, etc.)
over a **private IP address inside your VNet** instead of traversing the public Internet.
The data never leaves the Azure backbone.

**Why this matters:** Without Private Endpoints, your app in a VNet talks to
`mydb.database.windows.net` over a public IP, even though both your app and the database
are in Azure. With Private Endpoints, the same FQDN resolves to `10.1.5.4` -- a private
IP in your VNet.

### Architecture

```
  ┌──────────────────────────────────────────────────────────────┐
  │                  Your VNet: 10.1.0.0/16                      │
  │                                                              │
  │  ┌─────────────────────┐    ┌─────────────────────────────┐  │
  │  │  App Subnet          │    │  Private Endpoint Subnet     │  │
  │  │  10.1.1.0/24         │    │  10.1.5.0/24                 │  │
  │  │                      │    │                               │  │
  │  │  ┌──────────────┐   │    │  ┌────────────────────────┐  │  │
  │  │  │  App VM       │──┼────┼──│ PE: 10.1.5.4           │  │  │
  │  │  │  or AKS Pod   │  │    │  │ (maps to Azure SQL)    │──┼──┼──► Azure SQL
  │  │  └──────────────┘   │    │  └────────────────────────┘  │  │    (public endpoint
  │  │                      │    │                               │  │     disabled)
  │  │  ┌──────────────┐   │    │  ┌────────────────────────┐  │  │
  │  │  │  App VM 2     │──┼────┼──│ PE: 10.1.5.5           │  │  │
  │  │  └──────────────┘   │    │  │ (maps to Storage Acct) │──┼──┼──► Storage Account
  │  │                      │    │  └────────────────────────┘  │  │    (public endpoint
  │  └─────────────────────┘    │                               │  │     disabled)
  │                              │  ┌────────────────────────┐  │  │
  │                              │  │ PE: 10.1.5.6           │  │  │
  │                              │  │ (maps to Key Vault)    │──┼──┼──► Key Vault
  │                              │  └────────────────────────┘  │  │
  │                              └─────────────────────────────┘  │
  │                                                              │
  │  Private DNS Zone: privatelink.database.windows.net          │
  │    mydb → 10.1.5.4                                           │
  └──────────────────────────────────────────────────────────────┘

  DNS resolution (from inside the VNet):
    mydb.database.windows.net
      → CNAME mydb.privatelink.database.windows.net
      → A record 10.1.5.4  (private IP, not the public IP)
```

### Supported Services (commonly used)

- Azure SQL Database / Managed Instance
- Azure Storage (blob, file, queue, table, dfs)
- Azure Cosmos DB
- Azure Key Vault
- Azure Container Registry
- Azure Kubernetes Service (API server)
- Azure App Service / Functions
- Azure Event Hubs / Service Bus
- Azure Monitor (Log Analytics)

### Creating a Private Endpoint

```bash
# Get the resource ID of the target service
SQL_ID=$(az sql server show --resource-group myapp-rg --name mydb-server --query id -o tsv)

# Create the Private Endpoint
az network private-endpoint create \
  --resource-group myapp-rg \
  --name mydb-pe \
  --vnet-name myapp-vnet \
  --subnet pe-subnet \
  --private-connection-resource-id "$SQL_ID" \
  --group-id sqlServer \
  --connection-name mydb-pe-connection

# Create Private DNS Zone and link it to the VNet
az network private-dns zone create \
  --resource-group myapp-rg \
  --name privatelink.database.windows.net

az network private-dns link vnet create \
  --resource-group myapp-rg \
  --zone-name privatelink.database.windows.net \
  --name myapp-dns-link \
  --virtual-network myapp-vnet \
  --registration-enabled false

# Create DNS record for the private endpoint
PE_IP=$(az network private-endpoint show \
  --resource-group myapp-rg --name mydb-pe \
  --query 'customDnsConfigs[0].ipAddresses[0]' -o tsv)

az network private-dns record-set a add-record \
  --resource-group myapp-rg \
  --zone-name privatelink.database.windows.net \
  --record-set-name mydb-server \
  --ipv4-address "$PE_IP"
```

---

## VNet Peering

VNet Peering connects two VNets so resources in either can communicate using private IPs,
as if they were in the same network. Traffic stays on the Azure backbone (never hits the
public Internet).

### Regional vs Global Peering

| Property | Regional Peering | Global Peering |
|----------|-----------------|----------------|
| VNet location | Same Azure region | Different Azure regions |
| Latency | Sub-millisecond | Cross-region latency (varies) |
| Bandwidth | No cap (same as intra-VNet) | No cap, but cross-region egress charges |
| Gateway transit | Supported | Supported |
| Cost | Ingress + egress per GB | Higher per-GB rate (cross-region) |

### Key Properties

- **Non-transitive.** If VNet A peers with B, and B peers with C, A cannot reach C
  through B unless you configure UDRs through an NVA or Azure Firewall in B. This is
  intentional -- it enforces the hub-spoke security model.
- **Bi-directional but independent.** You create a peering link from A to B **and** from
  B to A. Each direction can independently allow/deny forwarded traffic and gateway transit.
- **Non-overlapping address spaces required.** Peering fails if the VNet CIDR blocks overlap.
- **Gateway transit.** The hub VNet can share its VPN/ExpressRoute gateway with spoke VNets
  via the `--allow-gateway-transit` flag (hub side) and `--use-remote-gateways` (spoke side).

```bash
# Peer hub to spoke (from hub side)
az network vnet peering create \
  --resource-group hub-rg \
  --name hub-to-spoke1 \
  --vnet-name hub-vnet \
  --remote-vnet /subscriptions/$SUB_ID/resourceGroups/spoke1-rg/providers/Microsoft.Network/virtualNetworks/spoke1-vnet \
  --allow-vnet-access \
  --allow-forwarded-traffic \
  --allow-gateway-transit

# Peer spoke to hub (from spoke side)
az network vnet peering create \
  --resource-group spoke1-rg \
  --name spoke1-to-hub \
  --vnet-name spoke1-vnet \
  --remote-vnet /subscriptions/$SUB_ID/resourceGroups/hub-rg/providers/Microsoft.Network/virtualNetworks/hub-vnet \
  --allow-vnet-access \
  --allow-forwarded-traffic \
  --use-remote-gateways
```

---

## Azure DNS

Azure DNS hosts DNS zones on Azure's global anycast network. It supports both
**public zones** (Internet-facing) and **private zones** (VNet-internal resolution).

### Public DNS Zones

Standard authoritative DNS hosting. You delegate your domain's NS records to Azure's
name servers.

```bash
# Create a public DNS zone
az network dns zone create \
  --resource-group dns-rg \
  --name example.com

# Add an A record
az network dns record-set a add-record \
  --resource-group dns-rg \
  --zone-name example.com \
  --record-set-name www \
  --ipv4-address 203.0.113.10

# Add a CNAME record
az network dns record-set cname set-record \
  --resource-group dns-rg \
  --zone-name example.com \
  --record-set-name api \
  --cname myapp.azurewebsites.net
```

### Alias Records

Alias records point directly to an Azure resource (Load Balancer, Front Door, Traffic
Manager, CDN, Public IP) instead of an IP or CNAME. They auto-update when the target
resource's IP changes and support zone-apex records (unlike CNAMEs).

```bash
# Create an alias record at the zone apex pointing to a public IP
az network dns record-set a create \
  --resource-group dns-rg \
  --zone-name example.com \
  --name "@" \
  --target-resource /subscriptions/$SUB_ID/resourceGroups/myapp-rg/providers/Microsoft.Network/publicIPAddresses/myapp-pip
```

### Private DNS Zones

Resolve custom domain names inside your VNets. This is what makes Private Endpoints work
-- the `privatelink.*` zones are Private DNS Zones linked to your VNet.

```bash
# Create a private DNS zone
az network private-dns zone create \
  --resource-group dns-rg \
  --name internal.example.com

# Link it to a VNet (auto-registration creates A records for VMs automatically)
az network private-dns link vnet create \
  --resource-group dns-rg \
  --zone-name internal.example.com \
  --name myapp-link \
  --virtual-network myapp-vnet \
  --registration-enabled true

# With auto-registration, a VM named "webserver1" in the linked VNet
# automatically gets: webserver1.internal.example.com → 10.1.1.4
```

### Split-Horizon DNS

Split-horizon serves different DNS answers for the same domain depending on whether the
query comes from inside or outside your network. In Azure, this means:

1. **Public zone** for `example.com` resolves `db.example.com` to a public IP (or is absent).
2. **Private zone** for `example.com` linked to your VNet resolves `db.example.com` to a
   private IP (the Private Endpoint).

VNet-internal clients hit the private zone first. External clients hit the public zone.
No conditional forwarder configuration needed -- Azure handles the split automatically.

---

## ExpressRoute vs VPN Gateway

Both connect your on-premises network to Azure. The right choice depends on your
bandwidth, latency, and compliance requirements.

| Feature | VPN Gateway | ExpressRoute |
|---------|------------|--------------|
| **Connection** | Encrypted tunnel over public Internet | Private dedicated connection via provider |
| **Bandwidth** | Up to 10 Gbps (VpnGw5) | 50 Mbps to 100 Gbps |
| **Latency** | Variable (Internet-dependent) | Predictable, low latency |
| **Encryption** | IPsec/IKE (always encrypted) | Not encrypted by default (add MACsec or VPN over ER) |
| **Redundancy** | Active-active with 2 tunnels | Dual circuits with 2 peering locations recommended |
| **SLA** | 99.95% (active-active) | 99.95% (single circuit), 99.99% (dual) |
| **Cost** | Low (~$150-2000/month by SKU) | High ($200-15,000+/month + provider fees) |
| **Setup time** | Minutes | Weeks to months (provider provisioning) |
| **Use Case** | Dev/test, small workloads, backup link | Production, latency-sensitive, large data transfer, compliance |
| **Global Reach** | No | Yes (connect on-prem sites through Azure backbone) |

### When to use each

- **VPN Gateway alone:** Dev/test environments, small offices, budget-constrained.
- **ExpressRoute alone:** Production workloads requiring guaranteed bandwidth and latency,
  regulated industries, large data transfers.
- **Both (ExpressRoute + VPN failover):** Mission-critical workloads. ExpressRoute for
  primary connectivity, VPN Gateway as a failover path.

```bash
# Create a VPN Gateway (takes 30-45 minutes to provision)
az network vnet-gateway create \
  --resource-group hub-rg \
  --name hub-vpn-gw \
  --vnet hub-vnet \
  --gateway-type Vpn \
  --vpn-type RouteBased \
  --sku VpnGw2 \
  --generation Generation2 \
  --public-ip-addresses hub-vpn-gw-pip

# Create a Local Network Gateway (represents your on-prem device)
az network local-gateway create \
  --resource-group hub-rg \
  --name onprem-lng \
  --gateway-ip-address 203.0.113.1 \
  --local-address-prefixes 192.168.0.0/16

# Create the VPN connection
az network vpn-connection create \
  --resource-group hub-rg \
  --name azure-to-onprem \
  --vnet-gateway1 hub-vpn-gw \
  --local-gateway2 onprem-lng \
  --shared-key "YourPreSharedKey123!"
```

---

## Network Watcher and NSG Flow Logs

Network Watcher is Azure's network monitoring and diagnostics toolkit. It is automatically
enabled per-region when you create VNet resources.

### Key Capabilities

| Tool | Purpose | K8s Equivalent |
|------|---------|---------------|
| **IP Flow Verify** | Test if a packet is allowed/denied by NSG rules | `kubectl exec` + `nc -zv` to test connectivity |
| **Next Hop** | Show the next hop for a given destination | `ip route get` inside a pod |
| **Connection Troubleshoot** | End-to-end connectivity test between two resources | `kubectl exec` + `curl` |
| **Packet Capture** | Capture packets on a VM's NIC | `tcpdump` on a node |
| **NSG Flow Logs** | Log all traffic evaluated by NSG rules | Cilium Hubble / Calico flow logs |
| **Connection Monitor** | Continuous monitoring of connectivity | Blackbox exporter / synthetic monitoring |
| **Topology** | Visual map of network resources | N/A |

### NSG Flow Logs

NSG Flow Logs record all IP traffic flowing through an NSG. They are essential for security
auditing, traffic analysis, and troubleshooting. Logs are stored in a Storage Account and
can be analyzed with Traffic Analytics (Log Analytics workspace).

```bash
# Enable NSG Flow Logs (v2 for richer metadata)
az network watcher flow-log create \
  --resource-group myapp-rg \
  --name web-tier-flow-log \
  --nsg web-tier-nsg \
  --storage-account flowlogsstorage \
  --enabled true \
  --format JSON \
  --log-version 2 \
  --retention 90 \
  --traffic-analytics true \
  --workspace myapp-log-analytics

# Check flow log status
az network watcher flow-log show \
  --resource-group myapp-rg \
  --name web-tier-flow-log

# Test connectivity between two VMs
az network watcher test-connectivity \
  --resource-group myapp-rg \
  --source-resource web-vm1 \
  --dest-resource app-vm1 \
  --dest-port 8080

# Verify if an NSG rule allows/denies specific traffic
az network watcher test-ip-flow \
  --resource-group myapp-rg \
  --vm web-vm1 \
  --direction Inbound \
  --protocol TCP \
  --local 10.1.1.4:80 \
  --remote 203.0.113.50:12345
```

### Flow Log Entry Example

A flow log entry shows the 5-tuple, action, and byte/packet counts:

```
{
  "time": "2026-08-19T10:30:00.000Z",
  "macAddress": "00224820A1B2",
  "rule": "DefaultRule_AllowInternetOutBound",
  "flows": [{
    "sourceAddress": "10.1.1.4",
    "destinationAddress": "203.0.113.10",
    "sourcePort": "44356",
    "destinationPort": "443",
    "protocol": "T",
    "trafficFlow": "O",
    "flowState": "B",
    "packetsSourceToDest": 12,
    "bytesSentSourceToDest": 1450,
    "packetsDestToSource": 10,
    "bytesSentDestToSource": 8200
  }]
}
```

---

## Quick Reference: Azure Networking for K8s Engineers

| K8s Concept | Azure Equivalent |
|-------------|-----------------|
| Cluster network (pod CIDR) | VNet + Subnets |
| NetworkPolicy | NSG |
| Ingress Controller | Application Gateway |
| Service type: LoadBalancer | Azure Load Balancer |
| Service type: ClusterIP | Internal Load Balancer |
| ExternalDNS | Azure DNS (public zones) |
| CoreDNS | Azure Private DNS Zones |
| Service Mesh (Istio/Linkerd) | Azure Firewall + NSGs (not 1:1, but similar role) |
| Container Network Interface | Azure CNI (assigns VNet IPs to pods) |
| Calico/Cilium flow logs | NSG Flow Logs + Traffic Analytics |
