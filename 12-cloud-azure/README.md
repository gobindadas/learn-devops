# Module 12: Azure for DevOps Engineers

A practical guide to Microsoft Azure for DevOps engineers who already understand
Kubernetes, CI/CD, and infrastructure-as-code concepts. This module focuses on
Azure-specific services, tooling, and architectural patterns used in enterprise
environments.

---

## Table of Contents

- [Core Services by Category](#core-services-by-category)
- [Cloud Provider Service Comparison](#cloud-provider-service-comparison)
- [Azure Resource Hierarchy](#azure-resource-hierarchy)
- [Regions and Availability Zones](#regions-and-availability-zones)
- [Cost Management](#cost-management)
- [Learning Path](#learning-path)

---

## Core Services by Category

### Compute

| Service | Description |
|---------|-------------|
| Virtual Machines | IaaS VMs running Linux or Windows with full OS control |
| Virtual Machine Scale Sets (VMSS) | Auto-scaling groups of identical VMs behind a load balancer |
| App Service | Fully managed PaaS for web apps, REST APIs, and mobile backends |
| Azure Functions | Serverless compute triggered by events (HTTP, queues, timers, blobs) |
| Azure Container Instances (ACI) | Run containers without managing servers; good for burst workloads |
| Azure Batch | Large-scale parallel and HPC batch processing |
| Azure Spring Apps | Managed platform for Spring Boot microservices |

### Containers and Orchestration

| Service | Description |
|---------|-------------|
| Azure Kubernetes Service (AKS) | Managed Kubernetes with integrated Azure AD, networking, and monitoring |
| Azure Container Registry (ACR) | Private Docker registry with geo-replication and image scanning |
| Azure Container Instances (ACI) | Serverless containers for short-lived or burstable workloads |
| Azure Red Hat OpenShift (ARO) | Jointly managed OpenShift clusters by Microsoft and Red Hat |
| Azure Container Apps | Managed environment for microservices built on Dapr and KEDA |

### Storage

| Service | Description |
|---------|-------------|
| Blob Storage | Object storage for unstructured data (hot, cool, cold, archive tiers) |
| Azure Files | Managed SMB and NFS file shares mountable by VMs and containers |
| Azure Disk Storage | Managed block storage (Ultra, Premium SSD, Standard SSD, Standard HDD) |
| Queue Storage | Simple message queuing for decoupling components |
| Table Storage | NoSQL key-value store for semi-structured data |
| Azure Data Lake Storage Gen2 | Hierarchical namespace on Blob Storage for big data analytics |
| Azure NetApp Files | Enterprise-grade NFS/SMB file shares powered by NetApp |

### Networking

| Service | Description |
|---------|-------------|
| Virtual Network (VNet) | Isolated network for Azure resources with custom IP ranges |
| Azure Load Balancer | Layer 4 (TCP/UDP) load balancing across VMs and VMSS |
| Application Gateway | Layer 7 load balancer with WAF, SSL termination, and URL-based routing |
| Azure Front Door | Global CDN and Layer 7 load balancer with WAF and SSL offloading |
| Azure Traffic Manager | DNS-based traffic routing across regions |
| Azure Firewall | Managed stateful firewall with threat intelligence and FQDN filtering |
| Azure DNS | Hosting for DNS domains with alias records and private zones |
| VPN Gateway | Encrypted cross-premises connectivity (site-to-site and point-to-site) |
| ExpressRoute | Dedicated private connection from on-premises to Azure |
| Azure Private Link | Private access to Azure PaaS services over a private endpoint in your VNet |
| Azure Bastion | Managed jump host for secure RDP/SSH access without public IPs |
| Network Watcher | Network monitoring, diagnostics, and NSG flow log analysis |

### Database

| Service | Description |
|---------|-------------|
| Azure SQL Database | Managed SQL Server as a service (single database or elastic pool) |
| Azure SQL Managed Instance | Near 100% SQL Server compatibility with VNet integration |
| Azure Database for PostgreSQL | Managed PostgreSQL (single server and Flexible Server) |
| Azure Database for MySQL | Managed MySQL with high availability and read replicas |
| Azure Cosmos DB | Globally distributed, multi-model NoSQL database |
| Azure Cache for Redis | In-memory data store for caching and session management |
| Azure Database for MariaDB | Managed MariaDB based on community edition |

### Security and Identity

| Service | Description |
|---------|-------------|
| Microsoft Entra ID (Azure AD) | Cloud identity and access management; RBAC, SSO, MFA, Conditional Access |
| Azure Key Vault | Centralized secrets, keys, and certificate management with HSM backing |
| Microsoft Defender for Cloud | Cloud security posture management and workload protection |
| Azure DDoS Protection | Adaptive DDoS mitigation for Azure resources |
| Azure Sentinel (Microsoft Sentinel) | Cloud-native SIEM and SOAR built on Log Analytics |
| Azure Policy | Enforce organizational standards and assess compliance at scale |
| Managed Identities | Automatic credential management for Azure-to-Azure authentication |

### Monitoring and Observability

| Service | Description |
|---------|-------------|
| Azure Monitor | Platform metrics, logs, and alerting for all Azure resources |
| Log Analytics Workspace | Central store for log data queried with Kusto Query Language (KQL) |
| Application Insights | APM for web applications with distributed tracing and live metrics |
| Azure Monitor Alerts | Metric, log, and activity log alert rules with action groups |
| Azure Workbooks | Interactive data visualization and reporting dashboards |
| Azure Service Health | Personalized view of Azure service incidents and planned maintenance |

### DevOps and CI/CD

| Service | Description |
|---------|-------------|
| Azure DevOps | Suite of dev tools: Repos, Pipelines, Boards, Artifacts, Test Plans |
| Azure Pipelines | CI/CD service supporting any language, platform, and cloud |
| GitHub Actions (Azure-hosted) | Workflow automation with Azure-integrated actions and runners |
| Azure Artifacts | Package management for NuGet, npm, Maven, Python, and universal packages |
| Azure Resource Manager (ARM) | Declarative infrastructure-as-code with JSON templates |
| Bicep | Domain-specific language that compiles to ARM templates |
| Terraform on Azure | HashiCorp Terraform with the AzureRM provider |

---

## Cloud Provider Service Comparison

Use this table when translating concepts between cloud providers. Services in the
same row serve similar purposes but differ in implementation details.

| Category | AWS | Azure | GCP |
|----------|-----|-------|-----|
| Virtual Machines | EC2 | Virtual Machines | Compute Engine |
| Auto-scaling VMs | Auto Scaling Groups | VM Scale Sets (VMSS) | Managed Instance Groups |
| Managed Kubernetes | EKS | AKS | GKE |
| Serverless Containers | Fargate | Container Instances (ACI) | Cloud Run |
| Container Registry | ECR | Container Registry (ACR) | Artifact Registry |
| Serverless Functions | Lambda | Azure Functions | Cloud Functions |
| PaaS Web Apps | Elastic Beanstalk | App Service | App Engine |
| Object Storage | S3 | Blob Storage | Cloud Storage |
| Block Storage | EBS | Managed Disks | Persistent Disk |
| File Storage | EFS | Azure Files | Filestore |
| Relational DB (managed) | RDS | Azure SQL Database | Cloud SQL |
| Managed PostgreSQL | RDS for PostgreSQL | Azure Database for PostgreSQL | Cloud SQL for PostgreSQL |
| NoSQL (document/multi-model) | DynamoDB | Cosmos DB | Firestore / Bigtable |
| In-memory Cache | ElastiCache | Azure Cache for Redis | Memorystore |
| Virtual Network | VPC | VNet | VPC |
| Load Balancer (L4) | NLB | Azure Load Balancer | Network Load Balancer |
| Load Balancer (L7) | ALB | Application Gateway | Application Load Balancer |
| Global Load Balancer | CloudFront + Global Accelerator | Front Door | Cloud CDN + Global LB |
| DNS | Route 53 | Azure DNS | Cloud DNS |
| CDN | CloudFront | Azure CDN / Front Door | Cloud CDN |
| Firewall | Network Firewall | Azure Firewall | Cloud Firewall |
| Private Connectivity | Direct Connect | ExpressRoute | Cloud Interconnect |
| VPN | Site-to-Site VPN | VPN Gateway | Cloud VPN |
| Private Endpoints | PrivateLink | Private Link | Private Service Connect |
| IAM | IAM | Microsoft Entra ID + Azure RBAC | Cloud IAM |
| Secrets Management | Secrets Manager | Key Vault | Secret Manager |
| Certificate Management | ACM | Key Vault Certificates | Certificate Manager |
| Monitoring | CloudWatch | Azure Monitor | Cloud Monitoring |
| Log Aggregation | CloudWatch Logs | Log Analytics | Cloud Logging |
| APM / Tracing | X-Ray | Application Insights | Cloud Trace |
| SIEM | Security Hub + GuardDuty | Microsoft Sentinel | Chronicle |
| Security Posture | Security Hub | Defender for Cloud | Security Command Center |
| Policy / Governance | AWS Organizations SCPs | Azure Policy | Organization Policies |
| CI/CD | CodePipeline / CodeBuild | Azure Pipelines | Cloud Build |
| IaC (native) | CloudFormation | ARM Templates / Bicep | Deployment Manager |
| Message Queue | SQS | Queue Storage / Service Bus | Pub/Sub |
| Event Streaming | Kinesis / MSK | Event Hubs | Pub/Sub / Dataflow |
| Serverless Orchestration | Step Functions | Durable Functions / Logic Apps | Workflows |
| API Gateway | API Gateway | API Management | API Gateway |

---

## Azure Resource Hierarchy

Azure organizes resources in a strict hierarchy that maps directly to billing,
access control, and policy enforcement. Understanding this hierarchy is critical
for designing multi-team and multi-environment architectures.

```
Tenant (Microsoft Entra ID)
|
+-- Root Management Group
    |
    +-- Management Group: "Production"
    |   |
    |   +-- Subscription: "Prod-App-Team-A"    ($)
    |   |   |
    |   |   +-- Resource Group: "rg-app-a-eastus"
    |   |   |   +-- Resource: VM, Storage Account, SQL DB ...
    |   |   |
    |   |   +-- Resource Group: "rg-app-a-westus"
    |   |       +-- Resource: VM, Storage Account, SQL DB ...
    |   |
    |   +-- Subscription: "Prod-Shared-Services"  ($)
    |       |
    |       +-- Resource Group: "rg-hub-networking"
    |       |   +-- Resource: VNet, Firewall, VPN Gateway ...
    |       |
    |       +-- Resource Group: "rg-monitoring"
    |           +-- Resource: Log Analytics, Action Groups ...
    |
    +-- Management Group: "Non-Production"
    |   |
    |   +-- Subscription: "Dev-Team-A"   ($)
    |   |   +-- Resource Group: "rg-dev-app-a"
    |   |       +-- Resource: VM, Storage Account ...
    |   |
    |   +-- Subscription: "Staging"      ($)
    |       +-- Resource Group: "rg-staging-app-a"
    |           +-- Resource: VM, Storage Account ...
    |
    +-- Management Group: "Sandbox"
        |
        +-- Subscription: "Sandbox-Experiments"  ($)
            +-- Resource Group: "rg-sandbox-jdoe"
                +-- Resource: VM, Container Instance ...
```

### Hierarchy Levels Explained

| Level | Purpose | Key Properties |
|-------|---------|----------------|
| **Tenant** | Top-level identity boundary; one Entra ID directory | Global unique; contains all users, groups, apps |
| **Management Group** | Organize subscriptions for policy and access inheritance | Up to 6 levels deep; policies cascade down |
| **Subscription** | Billing boundary and scale unit | Each has separate billing; resource limits (quotas) apply per subscription |
| **Resource Group** | Logical container for related resources | All resources in a group share the same lifecycle; deleting the group deletes everything inside |
| **Resource** | Individual Azure service instance | VMs, databases, storage accounts, etc. |

### Design Guidelines

- **One subscription per environment per workload** for production isolation.
- **Shared services subscription** for hub networking, monitoring, and security tooling.
- **Management groups** enforce policy inheritance: deny public IPs in production,
  allow them in sandbox.
- **Resource groups** should align with deployment lifecycle, not organizational
  charts. If resources are deployed and deleted together, they belong in the same group.
- **Naming convention**: use a consistent scheme like `rg-<app>-<env>-<region>`.
  Azure Cloud Adoption Framework provides recommended abbreviations.
- **Tags** supplement the hierarchy for cost tracking, ownership, and automation
  (e.g., `CostCenter`, `Owner`, `Environment`).

---

## Regions and Availability Zones

### Regions

Azure operates in 60+ regions worldwide. A **region** is a set of datacenters
deployed within a latency-defined perimeter and connected through a dedicated
low-latency network.

```
Region: East US
+-----------------------------------------------+
|  +-------------+  +-------------+  +---------+ |
|  |    Zone 1    |  |    Zone 2    |  | Zone 3  | |
|  | (Datacenter  |  | (Datacenter  |  | (DC     | |
|  |  cluster A)  |  |  cluster B)  |  | clstr C)| |
|  +-------------+  +-------------+  +---------+ |
+-----------------------------------------------+

Region Pair: East US <------> West US
             (automatic geo-replication for some services)
```

### Availability Zones

**Availability Zones** are physically separated locations within a region, each
with independent power, cooling, and networking.

| Concept | Description |
|---------|-------------|
| **Zonal service** | Resource pinned to a specific zone (e.g., a VM in Zone 1) |
| **Zone-redundant service** | Platform replicates automatically across zones (e.g., ZRS storage, zone-redundant AKS) |
| **Region pair** | Two regions in the same geography paired for disaster recovery; some services replicate automatically |
| **Sovereign regions** | Isolated instances for government (Azure Government) and China (Azure China 21Vianet) |

### Choosing a Region

Consider these factors when selecting a region:

1. **Data residency and compliance** -- regulatory requirements may mandate specific geographies.
2. **Service availability** -- not all services are available in every region.
3. **Latency** -- proximity to end users and on-premises infrastructure.
4. **Cost** -- pricing varies between regions (e.g., East US is often cheaper than West Europe).
5. **Paired region** -- for DR, prefer the Microsoft-designated pair for automatic failover.

```bash
# List all regions available to your subscription
az account list-locations --output table

# List availability zones for a region
az vm list-skus --location eastus --zone --output table
```

---

## Cost Management

Azure provides several tools for tracking and controlling cloud spend. Cost
surprises are the most common pain point for teams new to Azure.

### Azure Cost Analysis

Access via the Azure Portal: **Cost Management + Billing > Cost Analysis**.

```bash
# View current month spending for a resource group
az consumption usage list \
  --start-date "2026-08-01" \
  --end-date "2026-08-19" \
  --output table

# Show cost by resource group
az cost management query \
  --type ActualCost \
  --timeframe MonthToDate \
  --dataset-aggregation '{"totalCost": {"name": "Cost", "function": "Sum"}}' \
  --dataset-grouping name="ResourceGroup" type="Dimension"
```

### Budgets and Alerts

```bash
# Create a monthly budget with alert at 80% and 100%
az consumption budget create \
  --budget-name "team-a-monthly" \
  --amount 5000 \
  --time-grain Monthly \
  --start-date "2026-08-01" \
  --end-date "2027-07-31" \
  --resource-group "rg-app-a-eastus" \
  --notifications '{
    "80pct": {
      "enabled": true,
      "operator": "GreaterThanOrEqualTo",
      "threshold": 80,
      "contactEmails": ["devops@example.com"]
    },
    "100pct": {
      "enabled": true,
      "operator": "GreaterThanOrEqualTo",
      "threshold": 100,
      "contactEmails": ["devops@example.com", "finance@example.com"]
    }
  }'
```

### Cost Optimization Strategies

| Strategy | Description | Savings |
|----------|-------------|---------|
| **Reserved Instances** | Commit to 1 or 3 year terms for VMs, SQL, Cosmos DB | Up to 72% |
| **Azure Savings Plans** | Flexible compute commitment across VM families and regions | Up to 65% |
| **Spot VMs** | Use evictable VMs for fault-tolerant workloads (batch, CI runners) | Up to 90% |
| **Right-sizing** | Azure Advisor recommends downsizing underutilized VMs | Varies |
| **Auto-shutdown** | Schedule dev/test VMs to stop outside business hours | ~65% (14/24 hrs) |
| **Storage tiering** | Move infrequently accessed data to cool/archive tiers | Up to 80% on storage |
| **Azure Hybrid Benefit** | Apply existing Windows Server or SQL Server licenses | Up to 85% |
| **Dev/Test pricing** | Reduced rates for non-production subscriptions linked to Visual Studio | Up to 55% |

### Azure Advisor Recommendations

```bash
# Get cost recommendations from Azure Advisor
az advisor recommendation list --category Cost --output table
```

Azure Advisor continuously analyzes your deployments and provides actionable
recommendations across cost, security, reliability, operational excellence, and
performance.

---

## Learning Path

Work through the files in this module in order. Each builds on the previous.

| Order | File | Topics |
|-------|------|--------|
| 1 | `README.md` (this file) | Azure overview, service map, resource hierarchy, cost management |
| 2 | [`cli/az-cli-essentials.sh`](cli/az-cli-essentials.sh) | Hands-on az CLI commands for all major services |
| 3 | [`iam/rbac-setup.sh`](iam/rbac-setup.sh) | Azure RBAC, Entra ID, managed identities, service principals |
| 4 | [`networking/network-architecture.md`](networking/network-architecture.md) | VNet design, hub-spoke, load balancing, private endpoints |
| 5 | [`serverless/azure-functions/function_app.py`](serverless/azure-functions/function_app.py) | Python Azure Functions with multiple trigger types |
| 6 | [`serverless/azure-functions/host.json`](serverless/azure-functions/host.json) | Functions host configuration and runtime settings |
| 7 | [`serverless/azure-functions/deploy.sh`](serverless/azure-functions/deploy.sh) | End-to-end Functions deployment with Application Insights |
| 8 | [`security/security-audit.sh`](security/security-audit.sh) | Automated security checks and compliance auditing |
| 9 | [`governance/azure-policy-examples.json`](governance/azure-policy-examples.json) | Azure Policy definitions for organizational standards |

### Prerequisites

- An Azure account (free tier works for most exercises)
- Azure CLI installed (`az --version` should return 2.50+)
- Familiarity with Kubernetes concepts (AKS sections assume this)
- Basic understanding of CI/CD pipelines

### Additional Resources

- [Azure Cloud Adoption Framework](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/) -- enterprise landing zone design
- [Azure Well-Architected Framework](https://learn.microsoft.com/en-us/azure/well-architected/) -- reliability, security, cost, operations, performance
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/) -- reference architectures and design patterns
- [Azure CLI Reference](https://learn.microsoft.com/en-us/cli/azure/) -- complete command documentation
- [Azure Pricing Calculator](https://azure.microsoft.com/en-us/pricing/calculator/) -- estimate costs before provisioning
