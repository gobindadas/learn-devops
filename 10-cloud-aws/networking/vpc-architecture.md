# Enterprise VPC Architecture on AWS

A Virtual Private Cloud (VPC) is your isolated network within AWS. Think of it as your own
private data center in the cloud — you control the IP ranges, subnets, route tables, and
gateways. Every resource you launch (EC2 instances, RDS databases, EKS clusters) lives
inside a VPC.

If you already run Kubernetes, you know about network policies, namespaces, and pod CIDRs.
A VPC is the infrastructure layer underneath all of that — the network your cluster nodes
actually sit on.

---

## Table of Contents

1. [VPC Fundamentals](#vpc-fundamentals)
2. [Multi-AZ Architecture](#multi-az-architecture)
3. [Subnet Tiers](#subnet-tiers-public-private-isolated)
4. [NAT Gateway vs NAT Instance](#nat-gateway-vs-nat-instance)
5. [VPC Peering vs Transit Gateway](#vpc-peering-vs-transit-gateway)
6. [Hybrid Connectivity: VPN and Direct Connect](#hybrid-connectivity-vpn-and-direct-connect)
7. [Security Groups vs NACLs](#security-groups-vs-nacls)
8. [VPC Flow Logs](#vpc-flow-logs)
9. [VPC Endpoints](#vpc-endpoints-gateway-vs-interface)
10. [Putting It All Together](#putting-it-all-together)

---

## VPC Fundamentals

A VPC spans an entire AWS Region (e.g., us-east-1). Within that region, you divide your VPC
into **subnets**, each mapped to a specific **Availability Zone** (AZ). AZs are physically
separate data centers within a region, connected by low-latency links.

Key concepts:

- **CIDR Block**: The IP address range for your VPC (e.g., `10.0.0.0/16` gives you 65,536 IPs).
- **Subnet**: A subdivision of the VPC CIDR, placed in one AZ (e.g., `10.0.1.0/24` = 256 IPs).
- **Route Table**: Rules that determine where network traffic is directed.
- **Internet Gateway (IGW)**: Allows resources with public IPs to communicate with the internet.
- **NAT Gateway**: Allows private resources to reach the internet (outbound only).

### CIDR Planning Guidelines

| Environment    | CIDR Block    | Usable IPs | Notes                              |
|----------------|---------------|------------|------------------------------------|
| Production     | /16           | ~65,000    | Room for growth, multi-AZ subnets  |
| Staging        | /18           | ~16,000    | Mirrors prod topology at smaller scale |
| Development    | /20           | ~4,000     | Sufficient for dev workloads       |

**Important**: Plan your CIDRs so they do not overlap. Overlapping CIDRs prevent VPC peering
and complicate hybrid connectivity to on-premises networks.

---

## Multi-AZ Architecture

Enterprise workloads must survive the failure of an entire Availability Zone. You achieve this
by distributing resources across at least two (preferably three) AZs.

### Three-AZ VPC Layout

```
                          Region: us-east-1
                     VPC CIDR: 10.0.0.0/16
 ┌──────────────────────────────────────────────────────────────────┐
 │                                                                  │
 │  ┌──────────────────┐ ┌──────────────────┐ ┌──────────────────┐  │
 │  │   AZ: us-east-1a │ │   AZ: us-east-1b │ │   AZ: us-east-1c │  │
 │  │                  │ │                  │ │                  │  │
 │  │ ┌──────────────┐ │ │ ┌──────────────┐ │ │ ┌──────────────┐ │  │
 │  │ │   Public     │ │ │ │   Public     │ │ │ │   Public     │ │  │
 │  │ │ 10.0.1.0/24  │ │ │ │ 10.0.2.0/24  │ │ │ │ 10.0.3.0/24  │ │  │
 │  │ │  (ALB, NAT)  │ │ │ │  (ALB, NAT)  │ │ │ │  (ALB, NAT)  │ │  │
 │  │ └──────────────┘ │ │ └──────────────┘ │ │ └──────────────┘ │  │
 │  │                  │ │                  │ │                  │  │
 │  │ ┌──────────────┐ │ │ ┌──────────────┐ │ │ ┌──────────────┐ │  │
 │  │ │   Private    │ │ │ │   Private    │ │ │ │   Private    │ │  │
 │  │ │ 10.0.11.0/24 │ │ │ │ 10.0.12.0/24 │ │ │ │ 10.0.13.0/24 │ │  │
 │  │ │ (App, EKS)   │ │ │ │ (App, EKS)   │ │ │ │ (App, EKS)   │ │  │
 │  │ └──────────────┘ │ │ └──────────────┘ │ │ └──────────────┘ │  │
 │  │                  │ │                  │ │                  │  │
 │  │ ┌──────────────┐ │ │ ┌──────────────┐ │ │ ┌──────────────┐ │  │
 │  │ │   Isolated   │ │ │ │   Isolated   │ │ │ │   Isolated   │ │  │
 │  │ │ 10.0.21.0/24 │ │ │ │ 10.0.22.0/24 │ │ │ │ 10.0.23.0/24 │ │  │
 │  │ │  (RDS, ElC)  │ │ │ │  (RDS, ElC)  │ │ │ │  (RDS, ElC)  │ │  │
 │  │ └──────────────┘ │ │ └──────────────┘ │ │ └──────────────┘ │  │
 │  │                  │ │                  │ │                  │  │
 │  └──────────────────┘ └──────────────────┘ └──────────────────┘  │
 │                                                                  │
 └──────────────────────────────────────────────────────────────────┘
```

**Why three AZs?** With two AZs, losing one means 50% of capacity is gone. With three AZs,
you lose only ~33%, and AWS services like EKS and RDS Multi-AZ operate better with three.

---

## Subnet Tiers: Public, Private, Isolated

The three-tier subnet model is the standard enterprise pattern. Each tier has different
internet access and security characteristics.

### Public Subnets

- **Route table** has a route to the Internet Gateway (`0.0.0.0/0 -> igw-xxx`).
- Resources here get public IP addresses.
- **What goes here**: Application Load Balancers, NAT Gateways, bastion hosts (if you must —
  prefer SSM Session Manager instead).
- **What does NOT go here**: Application servers, databases, anything with sensitive data.

### Private Subnets

- **Route table** has a route to a NAT Gateway (`0.0.0.0/0 -> nat-xxx`).
- Resources can reach the internet (for pulling packages, calling APIs) but cannot be reached
  from the internet.
- **What goes here**: Application servers, EKS worker nodes, ECS tasks, Lambda functions
  that need VPC access.

### Isolated Subnets

- **Route table** has NO route to the internet — no IGW, no NAT.
- Completely air-gapped from the internet.
- **What goes here**: RDS databases, ElastiCache clusters, internal-only services.
- Access to AWS services (S3, DynamoDB, Secrets Manager) is provided through VPC Endpoints.

### Traffic Flow

```
  Internet
     │
     ▼
 ┌────────┐
 │  IGW   │  Internet Gateway
 └───┬────┘
     │
     ▼
 ┌──────────────────────────┐
 │     Public Subnet        │
 │  ┌─────┐    ┌─────────┐  │
 │  │ ALB │    │ NAT GW  │  │
 │  └──┬──┘    └────┬────┘  │
 └─────┼────────────┼───────┘
       │            │
       ▼            ▼
 ┌──────────────────────────┐
 │     Private Subnet       │
 │  ┌──────────────────┐    │
 │  │  App / EKS Nodes │────┼──── outbound via NAT
 │  └────────┬─────────┘    │
 └───────────┼──────────────┘
             │
             ▼
 ┌──────────────────────────┐
 │     Isolated Subnet      │
 │  ┌───────┐  ┌──────────┐ │
 │  │  RDS  │  │ ElastiC. │ │    No internet access
 │  └───────┘  └──────────┘ │
 └──────────────────────────┘
```

---

## NAT Gateway vs NAT Instance

Private subnet resources need outbound internet access for tasks like pulling container images,
downloading OS patches, or calling external APIs. Two options exist:

| Feature              | NAT Gateway (Managed)           | NAT Instance (Self-Managed)     |
|----------------------|---------------------------------|---------------------------------|
| **Availability**     | Highly available within an AZ   | Single instance, you manage HA  |
| **Bandwidth**        | Up to 100 Gbps                  | Depends on instance type        |
| **Maintenance**      | None — fully managed by AWS     | You patch, monitor, and scale   |
| **Cost**             | ~$0.045/hr + data processing    | Instance cost (can be cheaper)  |
| **Security Groups**  | Cannot be associated            | Can use security groups         |
| **Port Forwarding**  | Not supported                   | Supported                       |
| **Bastion Use**      | Not possible                    | Can double as bastion host      |

### Recommendation

Use **NAT Gateway** for production. The operational overhead of managing NAT instances is
rarely worth the cost savings. Deploy one NAT Gateway per AZ for high availability:

```
 AZ-a                      AZ-b                      AZ-c
 ┌──────────────────┐     ┌──────────────────┐     ┌──────────────────┐
 │ Public Subnet    │     │ Public Subnet    │     │ Public Subnet    │
 │  ┌────────────┐  │     │  ┌────────────┐  │     │  ┌────────────┐  │
 │  │ NAT GW (a) │  │     │  │ NAT GW (b) │  │     │  │ NAT GW (c) │  │
 │  └─────┬──────┘  │     │  └─────┬──────┘  │     │  └─────┬──────┘  │
 └────────┼─────────┘     └────────┼─────────┘     └────────┼─────────┘
          │                        │                        │
          ▼                        ▼                        ▼
 ┌──────────────────┐     ┌──────────────────┐     ┌──────────────────┐
 │ Private Subnet   │     │ Private Subnet   │     │ Private Subnet   │
 │ Route: 0.0.0.0/0 │     │ Route: 0.0.0.0/0 │     │ Route: 0.0.0.0/0 │
 │  -> NAT GW (a)   │     │  -> NAT GW (b)   │     │  -> NAT GW (c)   │
 └──────────────────┘     └──────────────────┘     └──────────────────┘
```

If one AZ fails, only the private subnets in that AZ lose outbound access. The other AZs
continue to operate independently.

For development or non-production environments where cost matters more than availability,
you can use a single NAT Gateway or a small NAT instance (t3.nano).

---

## VPC Peering vs Transit Gateway

As your AWS footprint grows, you will need to connect multiple VPCs (e.g., production,
staging, shared services, security). Two options exist:

### VPC Peering

A direct, one-to-one connection between two VPCs.

```
  ┌──────────┐         ┌──────────┐
  │  VPC A   │◄───────►│  VPC B   │    Peering connection
  │ 10.0.0/16│         │ 10.1.0/16│
  └──────────┘         └──────────┘
```

- No transitive routing: if A peers with B and B peers with C, A cannot reach C through B.
- Free for same-region traffic; small charge for cross-region.
- Works cross-account and cross-region.
- Simple to set up for a few VPCs.

With N VPCs, you need N*(N-1)/2 peering connections. For 5 VPCs, that is 10 connections.
For 10 VPCs, that is 45. This does not scale.

### Transit Gateway

A regional network hub that connects multiple VPCs, VPNs, and Direct Connect gateways.

```
                    ┌─────────────────────┐
                    │   Transit Gateway   │
                    │                     │
                    └──┬──┬──┬──┬──┬──┬──┘
                       │  │  │  │  │  │
            ┌──────────┘  │  │  │  │  └──────────┐
            │     ┌───────┘  │  │  └───────┐     │
            │     │     ┌────┘  └────┐     │     │
            ▼     ▼     ▼            ▼     ▼     ▼
         ┌─────┐┌─────┐┌─────┐  ┌─────┐┌─────┐┌─────┐
         │VPC A││VPC B││VPC C│  │VPC D││VPC E││ VPN │
         └─────┘└─────┘└─────┘  └─────┘└─────┘└─────┘
```

- Hub-and-spoke model: each VPC only needs one attachment.
- Supports transitive routing.
- Route tables on the TGW control which VPCs can talk to each other.
- Scales to thousands of VPCs.
- Costs: $0.05/hr per attachment + data processing fees.

### Comparison

| Feature                | VPC Peering            | Transit Gateway              |
|------------------------|------------------------|------------------------------|
| **Topology**           | Point-to-point         | Hub-and-spoke                |
| **Transitive Routing** | No                     | Yes                          |
| **Max Connections**    | 125 per VPC            | 5,000 attachments            |
| **Bandwidth**          | No limit               | Up to 50 Gbps per attachment |
| **Cost**               | Free (same region)     | Hourly + data processing     |
| **Complexity at Scale**| Grows exponentially    | Linear                       |
| **VPN/DX Support**     | No                     | Yes                          |
| **Cross-Region**       | Yes                    | Yes (peering TGWs)           |

### When to Use What

- **2-3 VPCs, same region, simple connectivity**: VPC Peering.
- **4+ VPCs, hybrid connectivity, or complex routing**: Transit Gateway.
- **Kubernetes context**: If your EKS clusters span multiple VPCs, Transit Gateway is
  almost always the right choice for pod-to-pod communication across VPCs.

---

## Hybrid Connectivity: VPN and Direct Connect

Most enterprises need to connect AWS to their on-premises data centers.

### Site-to-Site VPN

An encrypted IPsec tunnel over the public internet.

```
  On-Premises DC              AWS
  ┌──────────────┐           ┌──────────────────────┐
  │              │           │        VPC            │
  │  ┌────────┐  │  IPsec   │  ┌──────────────────┐ │
  │  │Customer│──┼───tunnel──┼──│ Virtual Private  │ │
  │  │Gateway │  │           │  │ Gateway (VGW)    │ │
  │  └────────┘  │           │  └──────────────────┘ │
  │              │           │                       │
  └──────────────┘           └───────────────────────┘
```

- Quick to set up (minutes to hours).
- Bandwidth up to 1.25 Gbps per tunnel (two tunnels for redundancy).
- Encrypted by default.
- Costs: ~$0.05/hr per connection + data transfer.
- Latency and throughput depend on the public internet.

### AWS Direct Connect

A dedicated, private physical connection from your data center to AWS.

```
  On-Premises DC          DX Location          AWS
  ┌──────────────┐     ┌─────────────┐     ┌──────────────┐
  │              │     │             │     │              │
  │  ┌────────┐  │     │  ┌───────┐  │     │  ┌────────┐  │
  │  │ Router │──┼─────┼──│ DX    │──┼─────┼──│  VGW / │  │
  │  │        │  │fiber│  │ Port  │  │     │  │  TGW   │  │
  │  └────────┘  │     │  └───────┘  │     │  └────────┘  │
  │              │     │             │     │              │
  └──────────────┘     └─────────────┘     └──────────────┘
```

- Dedicated 1 Gbps, 10 Gbps, or 100 Gbps connections.
- Consistent latency (does not traverse the public internet).
- Provisioning takes weeks to months (physical cross-connect required).
- Not encrypted by default — layer MACsec or VPN over DX for encryption.
- Costs: port-hour fee + data transfer out.

### Recommendation

| Requirement                     | Solution                          |
|---------------------------------|-----------------------------------|
| Quick proof-of-concept          | Site-to-Site VPN                  |
| Production with < 1 Gbps need   | Site-to-Site VPN                  |
| Production with > 1 Gbps need   | Direct Connect                   |
| Maximum reliability             | Direct Connect + VPN as backup   |
| Encryption required             | VPN, or DX with MACsec/VPN overlay|

For enterprise production, the gold standard is **dual Direct Connect connections** (to
different DX locations for redundancy) with **Site-to-Site VPN as a failover path**.

---

## Security Groups vs NACLs

AWS provides two layers of network filtering. Understanding how they differ is essential
for building defense-in-depth.

### Security Groups

Attached to individual resources (EC2 instances, RDS, EKS nodes, ALBs). They act as a
virtual firewall at the resource level.

- **Stateful**: If you allow inbound traffic, the response is automatically allowed out.
- **Allow rules only**: You cannot create deny rules. Traffic not matching any rule is denied
  by default.
- **Evaluated together**: All rules are evaluated before deciding whether to allow traffic.
- **Applied to**: ENIs (Elastic Network Interfaces) on specific resources.

### Network ACLs (NACLs)

Attached to subnets. They act as a firewall at the subnet boundary.

- **Stateless**: You must explicitly allow both inbound and outbound traffic.
- **Allow AND deny rules**: You can create both types.
- **Evaluated in order**: Rules are processed in numerical order; first match wins.
- **Applied to**: All traffic entering or leaving the subnet.

### Comparison Table

| Feature               | Security Group               | NACL                          |
|-----------------------|------------------------------|-------------------------------|
| **Scope**             | Resource (ENI) level         | Subnet level                  |
| **Statefulness**      | Stateful                     | Stateless                     |
| **Rule Types**        | Allow only                   | Allow and Deny                |
| **Rule Evaluation**   | All rules evaluated together | Rules processed in order      |
| **Default Behavior**  | Denies all inbound,          | Default NACL allows all;      |
|                       | allows all outbound          | custom NACLs deny all         |
| **Rule Limit**        | 60 inbound + 60 outbound     | 20 inbound + 20 outbound      |
| **Return Traffic**    | Automatically allowed        | Must be explicitly allowed    |
| **Typical Use**       | Primary access control       | Subnet-level guardrails,      |
|                       |                              | blocking known bad IPs        |

### How They Work Together

```
  Incoming traffic
        │
        ▼
  ┌───────────┐     First check: Is the traffic allowed
  │   NACL    │     into this subnet?
  │ (Subnet)  │
  └─────┬─────┘
        │ Allowed
        ▼
  ┌───────────┐     Second check: Is the traffic allowed
  │ Security  │     to reach this specific resource?
  │  Group    │
  └─────┬─────┘
        │ Allowed
        ▼
     Resource
```

### Best Practices

1. **Do most of your filtering with Security Groups.** They are stateful, easier to manage,
   and can reference other security groups (e.g., "allow traffic from the ALB security group").

2. **Use NACLs as a coarse safety net.** Block known malicious IP ranges, enforce subnet
   boundaries, or add an extra deny layer that individual security group changes cannot
   accidentally remove.

3. **In Kubernetes terms**: Security Groups are like NetworkPolicies applied to individual
   pods. NACLs are like firewall rules at the node/subnet level that apply regardless of
   what the pods allow.

4. **Name your security groups descriptively**:
   - `prod-alb-sg` — allows 443 from the internet
   - `prod-app-sg` — allows 8080 from `prod-alb-sg`
   - `prod-db-sg` — allows 5432 from `prod-app-sg`

---

## VPC Flow Logs

VPC Flow Logs capture information about the IP traffic going to and from network interfaces
in your VPC. They are essential for security monitoring, troubleshooting connectivity issues,
and compliance.

### What Gets Logged

Each flow log record captures:
- Source and destination IP addresses
- Source and destination ports
- Protocol
- Number of packets and bytes
- Start and end time
- Action (ACCEPT or REJECT)
- Log status

### Where to Send Flow Logs

| Destination         | Use Case                                        | Cost          |
|---------------------|-------------------------------------------------|---------------|
| CloudWatch Logs     | Real-time monitoring, metric filters, alarms    | Higher        |
| S3                  | Long-term storage, batch analysis with Athena   | Lower         |
| Kinesis Data Firehose | Streaming to third-party SIEM (Splunk, Datadog) | Variable     |

### Granularity Levels

Flow logs can be enabled at three levels:

```
  ┌──────────────────────────────────────────────┐
  │ VPC Flow Log                                 │  Captures ALL traffic in the VPC
  │  ┌────────────────────────────────────────┐  │
  │  │ Subnet Flow Log                        │  │  Captures traffic in one subnet
  │  │  ┌──────────────────────────────────┐  │  │
  │  │  │ ENI Flow Log                     │  │  │  Captures traffic for one interface
  │  │  └──────────────────────────────────┘  │  │
  │  └────────────────────────────────────────┘  │
  └──────────────────────────────────────────────┘
```

### Best Practices

- Enable VPC-level flow logs in all VPCs for security baseline.
- Send to S3 for cost-effective long-term retention (use Parquet format for cheaper Athena queries).
- Set up CloudWatch metric filters for REJECT actions to detect scanning or misconfigurations.
- Use custom log formats to include additional fields like `vpc-id`, `subnet-id`, `tcp-flags`,
  and `traffic-path` for richer analysis.
- Retention: keep at least 90 days for incident investigation; many compliance frameworks
  require 1 year.
- Flow logs do NOT capture: DNS traffic to the Amazon DNS server, DHCP traffic, traffic to
  the instance metadata service (169.254.169.254), or traffic to the VPC router.

---

## VPC Endpoints: Gateway vs Interface

VPC Endpoints let resources in your private subnets access AWS services without going through
the internet, a NAT Gateway, or a VPN. This improves security and can reduce NAT Gateway
data processing costs significantly.

### Gateway Endpoints

- Available for **S3** and **DynamoDB** only.
- Free to use (no hourly charge, no data processing charge).
- Added as a route in your route table — traffic to S3/DynamoDB is routed through the endpoint.
- Cannot be accessed from on-premises or from another VPC.

```
  Private Subnet                       AWS Services
  ┌──────────────┐                    ┌───────────┐
  │              │   Route Table      │           │
  │  EC2 / EKS  │──── entry ────────►│    S3     │
  │              │  (prefix list)     │           │
  └──────────────┘                    └───────────┘
         Does NOT go through NAT or IGW
```

### Interface Endpoints (AWS PrivateLink)

- Available for 100+ AWS services (ECR, Secrets Manager, SQS, CloudWatch, SSM, KMS, etc.).
- Creates an Elastic Network Interface (ENI) in your subnet with a private IP.
- Costs: ~$0.01/hr per AZ + data processing.
- Can be accessed from on-premises (via VPN/Direct Connect) and from peered VPCs.
- Supports security groups for access control.

```
  Private Subnet                       AWS Services
  ┌──────────────────────┐            ┌──────────────┐
  │  ┌──────┐  ┌──────┐ │            │              │
  │  │ EKS  │  │ ENI  │─┼───────────►│  ECR / SSM   │
  │  │ Node │─►│(VPCe)│ │PrivateLink │  / Secrets   │
  │  └──────┘  └──────┘ │            │  Manager     │
  └──────────────────────┘            └──────────────┘
         Does NOT go through NAT or IGW
```

### Comparison

| Feature              | Gateway Endpoint             | Interface Endpoint            |
|----------------------|------------------------------|-------------------------------|
| **Services**         | S3, DynamoDB                 | 100+ services                 |
| **Cost**             | Free                         | Hourly + data processing      |
| **Implementation**   | Route table entry            | ENI in subnet                 |
| **On-Prem Access**   | No                           | Yes (via VPN/DX)              |
| **Cross-VPC Access** | No                           | Yes (via peering/TGW)         |
| **Security Groups**  | No (use endpoint policies)   | Yes                           |
| **DNS**              | Uses public DNS              | Private DNS (optional)        |

### Which Endpoints Should You Create?

For a typical EKS-based production environment, these endpoints eliminate NAT Gateway
dependency and improve security:

| Endpoint                         | Why                                          |
|----------------------------------|----------------------------------------------|
| `com.amazonaws.REGION.s3` (GW)   | Container image layers, logs, artifacts      |
| `com.amazonaws.REGION.ecr.api`   | ECR API calls (image manifest lookups)       |
| `com.amazonaws.REGION.ecr.dkr`   | Docker registry (image pulls)                |
| `com.amazonaws.REGION.logs`      | CloudWatch Logs (container/application logs) |
| `com.amazonaws.REGION.sts`       | IAM Roles for Service Accounts (IRSA)        |
| `com.amazonaws.REGION.ssm`       | Systems Manager for node management          |
| `com.amazonaws.REGION.secretsmanager` | Application secrets                    |
| `com.amazonaws.REGION.dynamodb` (GW) | If your app uses DynamoDB                |

---

## Putting It All Together

Here is a complete enterprise VPC architecture combining all the concepts:

```
                              Internet
                                 │
                          ┌──────┴──────┐
                          │     IGW     │
                          └──────┬──────┘
                                 │
      ┌──────────────────────────┼──────────────────────────┐
      │                    VPC: 10.0.0.0/16                 │
      │                                                     │
      │  ┌─────────────────────────────────────────────┐    │
      │  │          Public Subnets (3 AZs)             │    │
      │  │                                             │    │
      │  │  ┌─────────┐  ┌─────────┐  ┌─────────┐     │    │
      │  │  │  ALB    │  │ NAT-GW  │  │ NAT-GW  │     │    │
      │  │  │         │  │  (a)    │  │  (b,c)  │     │    │
      │  │  └────┬────┘  └────┬────┘  └────┬────┘     │    │
      │  └───────┼────────────┼────────────┼───────────┘    │
      │          │            │            │                 │
      │  ┌───────┼────────────┼────────────┼───────────┐    │
      │  │       │  Private Subnets (3 AZs)│           │    │
      │  │       ▼            │            │           │    │
      │  │  ┌─────────┐  ┌───┴─────┐  ┌───┴─────┐     │    │
      │  │  │EKS Nodes│  │EKS Nodes│  │EKS Nodes│     │    │
      │  │  │  (a)    │  │  (b)    │  │  (c)    │     │    │
      │  │  └────┬────┘  └────┬────┘  └────┬────┘     │    │
      │  └───────┼────────────┼────────────┼───────────┘    │
      │          │            │            │                 │
      │  ┌───────┼────────────┼────────────┼───────────┐    │
      │  │       │  Isolated Subnets (3 AZs)           │    │
      │  │       ▼            ▼            ▼           │    │
      │  │  ┌─────────┐  ┌─────────┐  ┌─────────┐     │    │
      │  │  │RDS Prim.│  │RDS Stdby│  │ElastiC. │     │    │
      │  │  └─────────┘  └─────────┘  └─────────┘     │    │
      │  └─────────────────────────────────────────────┘    │
      │                                                     │
      │  ┌──────────────────────────┐                       │
      │  │     VPC Endpoints        │                       │
      │  │  S3 (GW), DynamoDB (GW)  │                       │
      │  │  ECR, Logs, SSM, STS,    │                       │
      │  │  Secrets Manager (IF)    │                       │
      │  └──────────────────────────┘                       │
      │                                                     │
      │  ┌──────────────────────────┐    ┌────────────────┐ │
      │  │    Transit Gateway       │◄──►│   Other VPCs   │ │
      │  │    Attachment            │    │  (Staging, SS) │ │
      │  └───────────┬─────────────┘    └────────────────┘ │
      │              │                                      │
      └──────────────┼──────────────────────────────────────┘
                     │
              ┌──────┴──────┐
              │Direct Connect│
              │  + VPN BKP   │
              └──────┬──────┘
                     │
              ┌──────┴──────┐
              │ On-Premises  │
              │ Data Center  │
              └─────────────┘
```

### Design Checklist

- [ ] CIDR ranges planned and documented (no overlaps across VPCs or on-prem)
- [ ] Three AZs used for production workloads
- [ ] Three subnet tiers: public, private, isolated
- [ ] NAT Gateway per AZ for private subnet outbound access
- [ ] VPC Endpoints for S3, ECR, CloudWatch Logs, and other frequently used services
- [ ] Security Groups following least-privilege (reference other SGs, not CIDRs, where possible)
- [ ] NACLs as a safety net on each subnet tier
- [ ] VPC Flow Logs enabled and shipping to S3
- [ ] Transit Gateway if connecting 4+ VPCs or hybrid connectivity
- [ ] Direct Connect + VPN backup for on-premises connectivity
- [ ] DNS resolution configured (Route 53 Private Hosted Zones if needed)
- [ ] Tagging standard applied to all VPC resources

---

## Further Reading

- [AWS VPC Documentation](https://docs.aws.amazon.com/vpc/)
- [AWS Well-Architected — Reliability Pillar](https://docs.aws.amazon.com/wellarchitected/latest/reliability-pillar/)
- [EKS Networking Best Practices](https://docs.aws.amazon.com/eks/latest/best-practices/networking.html)
- [VPC Endpoint Services (PrivateLink)](https://docs.aws.amazon.com/vpc/latest/privatelink/)
- [Transit Gateway Documentation](https://docs.aws.amazon.com/vpc/latest/tgw/)
