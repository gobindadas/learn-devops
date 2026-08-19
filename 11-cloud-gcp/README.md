# Google Cloud Platform (GCP) for DevOps Engineers

A comprehensive guide to GCP services, architecture, and tooling for DevOps practitioners
who already understand Kubernetes and CI/CD fundamentals.

## Table of Contents

- [Why GCP](#why-gcp)
- [Core Services by Category](#core-services-by-category)
- [GCP vs AWS Service Mapping](#gcp-vs-aws-service-mapping)
- [Resource Hierarchy](#resource-hierarchy)
- [Billing and Cost Management](#billing-and-cost-management)
- [Module Contents](#module-contents)
- [Learning Path](#learning-path)
- [Key Concepts for DevOps](#key-concepts-for-devops)

---

## Why GCP

GCP differentiates itself from other cloud providers in several areas relevant to DevOps:

- **Kubernetes-native**: GCP is the birthplace of Kubernetes. Google Kubernetes Engine (GKE)
  is considered the most mature managed Kubernetes offering, with features like Autopilot,
  multi-cluster ingress, and deep integration with the platform.
- **Networking**: GCP uses a software-defined global network. VPCs are global (not regional),
  load balancers are global by default, and the backbone is Google's private fiber network.
- **Data and ML**: BigQuery, Dataflow, Vertex AI, and Pub/Sub provide a strong foundation
  for data-intensive workloads that DevOps teams increasingly support.
- **Identity-first security**: Workload Identity Federation, VPC Service Controls, and
  Binary Authorization are built into the platform, favoring keyless authentication.
- **Opinionated defaults**: GCP tends toward fewer, more opinionated options compared to
  AWS. This reduces decision fatigue but can feel restrictive for edge cases.

---

## Core Services by Category

### Compute

| Service | Description | Use Case |
|---------|-------------|----------|
| Compute Engine | Virtual machines (IaaS) | Lift-and-shift, custom workloads |
| GKE (Google Kubernetes Engine) | Managed Kubernetes | Container orchestration |
| GKE Autopilot | Fully managed GKE (no node management) | Hands-off Kubernetes |
| Cloud Run | Serverless containers | Stateless HTTP services, APIs |
| Cloud Functions | Serverless functions (FaaS) | Event-driven processing |
| App Engine | Managed PaaS | Web apps with minimal ops |
| Batch | Managed batch processing | HPC, rendering, data pipelines |
| Sole-Tenant Nodes | Dedicated physical servers | Compliance, licensing |

### Storage

| Service | Description | Use Case |
|---------|-------------|----------|
| Cloud Storage | Object storage (S3 equivalent) | Backups, static assets, data lakes |
| Persistent Disk | Block storage for VMs | VM boot/data disks |
| Filestore | Managed NFS | Shared filesystem for VMs/GKE |
| Cloud Storage for Firebase | Client-accessible object storage | Mobile/web uploads |

**Cloud Storage classes**: Standard, Nearline (30-day min), Coldline (90-day min),
Archive (365-day min). Use lifecycle policies to auto-transition between classes.

### Networking

| Service | Description | Use Case |
|---------|-------------|----------|
| VPC | Virtual Private Cloud (global) | Network isolation |
| Cloud Load Balancing | Global/regional load balancing | Traffic distribution |
| Cloud CDN | Content delivery network | Static content caching |
| Cloud DNS | Managed DNS | Domain resolution |
| Cloud NAT | Network address translation | Outbound internet for private VMs |
| Cloud Router | Dynamic BGP routing | Hybrid connectivity |
| Cloud Interconnect | Dedicated/partner connection | On-prem to GCP |
| Cloud VPN | IPsec VPN tunnels | Encrypted on-prem connectivity |
| Cloud Armor | WAF and DDoS protection | Application security |
| VPC Service Controls | API-level security perimeter | Data exfiltration prevention |

### Database

| Service | Description | Use Case |
|---------|-------------|----------|
| Cloud SQL | Managed MySQL/PostgreSQL/SQL Server | Relational workloads |
| Cloud Spanner | Globally distributed relational DB | Global-scale ACID transactions |
| Firestore | Serverless NoSQL document DB | Mobile/web backends |
| Bigtable | Wide-column NoSQL (HBase-compatible) | Time-series, analytics |
| Memorystore | Managed Redis/Memcached | Caching, session storage |
| AlloyDB | PostgreSQL-compatible managed DB | High-performance PostgreSQL |

### Security and Identity

| Service | Description | Use Case |
|---------|-------------|----------|
| Cloud IAM | Identity and Access Management | Access control |
| Workload Identity Federation | Keyless auth for external workloads | CI/CD from GitHub/GitLab |
| Secret Manager | Secrets storage and rotation | API keys, passwords, certificates |
| Certificate Manager | Managed TLS certificates | HTTPS termination |
| Binary Authorization | Container image verification | Supply chain security |
| Security Command Center | Security posture management | Vulnerability scanning |
| Cloud KMS | Key Management Service | Encryption key management |
| Organization Policy Service | Org-wide constraints | Governance and compliance |

### Monitoring and Operations

| Service | Description | Use Case |
|---------|-------------|----------|
| Cloud Monitoring | Metrics, dashboards, alerting | Infrastructure and app monitoring |
| Cloud Logging | Centralized log management | Log aggregation and analysis |
| Cloud Trace | Distributed tracing | Latency debugging |
| Cloud Profiler | Continuous CPU/memory profiling | Performance optimization |
| Error Reporting | Application error tracking | Exception aggregation |

### CI/CD and DevOps

| Service | Description | Use Case |
|---------|-------------|----------|
| Cloud Build | Managed CI/CD | Build, test, deploy pipelines |
| Artifact Registry | Container and package registry | Docker, Maven, npm, Python |
| Cloud Deploy | Managed continuous delivery | GKE/Cloud Run deployments |
| Source Repositories | Git hosting (being deprecated) | Prefer GitHub/GitLab instead |

### Messaging and Integration

| Service | Description | Use Case |
|---------|-------------|----------|
| Pub/Sub | Managed message queue | Event-driven architectures |
| Cloud Tasks | Managed task queue | Async processing with retries |
| Cloud Scheduler | Managed cron | Scheduled jobs |
| Eventarc | Event routing | Connect events to Cloud Run/Functions |
| Workflows | Serverless orchestration | Multi-step service orchestration |

---

## GCP vs AWS Service Mapping

This table maps commonly used AWS services to their GCP equivalents. Service
capabilities are similar but not identical -- always check GCP documentation
for specific feature parity.

| Category | AWS | GCP |
|----------|-----|-----|
| **Compute** | EC2 | Compute Engine |
| | ECS/EKS | GKE |
| | Fargate | Cloud Run / GKE Autopilot |
| | Lambda | Cloud Functions |
| | Elastic Beanstalk | App Engine |
| | Batch | Cloud Batch |
| **Containers** | ECR | Artifact Registry |
| | ECS | Cloud Run |
| | EKS | GKE |
| **Storage** | S3 | Cloud Storage |
| | EBS | Persistent Disk |
| | EFS | Filestore |
| | S3 Glacier | Cloud Storage Archive class |
| **Database** | RDS | Cloud SQL |
| | Aurora | AlloyDB |
| | DynamoDB | Firestore / Bigtable |
| | ElastiCache | Memorystore |
| | Redshift | BigQuery |
| | Aurora Global | Cloud Spanner |
| **Networking** | VPC | VPC (global by default) |
| | ALB/NLB | Cloud Load Balancing |
| | CloudFront | Cloud CDN |
| | Route 53 | Cloud DNS |
| | NAT Gateway | Cloud NAT |
| | Direct Connect | Cloud Interconnect |
| | AWS VPN | Cloud VPN |
| | WAF | Cloud Armor |
| | Transit Gateway | VPC Peering / Shared VPC |
| | PrivateLink | Private Service Connect |
| **Security** | IAM | Cloud IAM |
| | Secrets Manager | Secret Manager |
| | KMS | Cloud KMS |
| | GuardDuty | Security Command Center |
| | Config | Cloud Asset Inventory |
| | Certificate Manager | Certificate Manager |
| | Organizations SCPs | Organization Policy Constraints |
| | Macie | DLP API |
| **Monitoring** | CloudWatch Metrics | Cloud Monitoring |
| | CloudWatch Logs | Cloud Logging |
| | X-Ray | Cloud Trace |
| | CloudWatch Alarms | Alerting Policies |
| **CI/CD** | CodeBuild | Cloud Build |
| | CodePipeline | Cloud Build / Cloud Deploy |
| | CodeDeploy | Cloud Deploy |
| | CodeArtifact | Artifact Registry |
| **Messaging** | SQS | Pub/Sub (pull) |
| | SNS | Pub/Sub (push) |
| | EventBridge | Eventarc |
| | Step Functions | Workflows |
| | SQS (delayed) | Cloud Tasks |
| **Data/ML** | Athena | BigQuery |
| | Kinesis | Dataflow |
| | SageMaker | Vertex AI |
| | Glue | Dataflow / Dataproc |
| | EMR | Dataproc |
| **Management** | CloudFormation | Deployment Manager / Terraform |
| | Systems Manager | OS Config |
| | CloudTrail | Audit Logs |
| | AWS Organizations | Cloud Identity / Resource Manager |

**Key differences to note:**

- GCP VPCs are **global**; AWS VPCs are regional. This changes how you design
  multi-region architectures.
- GCP IAM binds policies to resources (additive only); AWS IAM attaches policies
  to principals and supports explicit deny.
- GCP projects are the primary isolation boundary; AWS uses accounts. A GCP project
  is roughly equivalent to an AWS account in practice.
- GCP billing is always at the billing account level, linked to projects; AWS billing
  is per-account with consolidated billing through Organizations.

---

## Resource Hierarchy

GCP organizes resources in a strict hierarchy that controls IAM policy inheritance,
billing, and organizational governance.

```
Organization (example.com)
|
+-- Folder: Engineering
|   |
|   +-- Folder: Production
|   |   |
|   |   +-- Project: prod-web-app
|   |   |   +-- GKE Cluster
|   |   |   +-- Cloud SQL Instance
|   |   |   +-- Cloud Storage Buckets
|   |   |
|   |   +-- Project: prod-data-pipeline
|   |       +-- Dataflow Jobs
|   |       +-- BigQuery Datasets
|   |
|   +-- Folder: Staging
|   |   |
|   |   +-- Project: staging-web-app
|   |   +-- Project: staging-data-pipeline
|   |
|   +-- Folder: Development
|       |
|       +-- Project: dev-team-alpha
|       +-- Project: dev-team-beta
|
+-- Folder: Shared Services
|   |
|   +-- Project: shared-networking (Shared VPC Host)
|   +-- Project: shared-monitoring
|   +-- Project: shared-security
|
+-- Folder: Sandbox
    |
    +-- Project: sandbox-engineer-1
    +-- Project: sandbox-engineer-2
```

### Hierarchy rules

| Level | Purpose | IAM Inheritance |
|-------|---------|-----------------|
| Organization | Root node, tied to a Cloud Identity / Workspace domain | Policies apply to everything below |
| Folder | Group projects by environment, team, or application | Inherits from parent folder/org |
| Project | Primary boundary for resources, billing, and APIs | Inherits from parent folder/org |
| Resource | Individual services (VMs, buckets, clusters) | Inherits from project |

**IAM policy inheritance is additive.** A role granted at the organization level
applies to every project and resource underneath. You cannot override an inherited
allow with a deny at a lower level (though deny policies exist as a separate mechanism
for exceptions).

### Best practices for hierarchy design

- **One project per application per environment** (e.g., `prod-web-app`, `staging-web-app`).
- **Use folders for environments** (Production, Staging, Development, Sandbox).
- **Shared services in dedicated projects** (networking, monitoring, CI/CD, security).
- **Sandbox folders with budget alerts** for experimentation without risk.
- **Apply Organization Policy Constraints** at the folder level to enforce guardrails
  (e.g., restrict allowed regions, disable external IP on VMs).

---

## Billing and Cost Management

### Core concepts

- **Billing Account**: Pays for GCP usage. One billing account can be linked to many projects.
- **Budgets and Alerts**: Set budget thresholds (50%, 90%, 100%) with email or Pub/Sub notifications.
- **Billing Export**: Export detailed billing data to BigQuery for analysis.
- **Committed Use Discounts (CUDs)**: 1-year or 3-year commitments for Compute Engine and Cloud SQL
  (up to 57% discount).
- **Sustained Use Discounts (SUDs)**: Automatic discounts for VMs running more than 25% of a month.
- **Preemptible / Spot VMs**: Up to 91% discount for fault-tolerant workloads.

### Cost management checklist

1. **Enable billing export to BigQuery** on day one -- retroactive export is not available.
2. **Set budget alerts** on every project (especially sandbox and development).
3. **Use labels consistently** (`env`, `team`, `service`, `cost-center`) for cost attribution.
4. **Right-size VMs** using the Recommender API suggestions in the console.
5. **Schedule non-production resources** to shut down outside business hours.
6. **Use Committed Use Discounts** for stable production workloads.
7. **Clean up unused resources** -- unattached disks, idle VMs, old snapshots, unused IPs.
8. **Use Cloud Storage lifecycle policies** to transition data to cheaper storage classes.
9. **Set quotas** to prevent runaway resource creation.
10. **Review the Billing Reports dashboard** monthly, filtered by label and service.

### Cost estimation

Use the [GCP Pricing Calculator](https://cloud.google.com/products/calculator) before
deploying new services. Factor in:

- Compute (vCPU hours, memory, GPU)
- Network egress (inter-region, internet -- ingress is free)
- Storage (capacity + operations)
- Licensing (Windows VMs, SQL Server, marketplace images)

---

## Module Contents

This module contains hands-on guides and scripts organized by topic:

```
11-cloud-gcp/
|-- README.md                              # This file
|-- cli/
|   +-- gcloud-essentials.sh               # Comprehensive gcloud CLI reference
|-- iam/
|   +-- service-account-setup.sh           # Service account and Workload Identity
|-- networking/
|   +-- network-architecture.md            # VPC, load balancing, Cloud Armor
|-- serverless/
|   +-- cloud-run/
|       |-- app.py                         # Sample Flask app for Cloud Run
|       |-- Dockerfile                     # Production container image
|       +-- deploy.sh                      # Deployment automation
|-- security/
    +-- security-audit.sh                  # Security posture audit script
```

---

## Learning Path

A recommended progression for DevOps engineers new to GCP. Each stage builds on the
previous one.

### Stage 1: Foundations (Week 1-2)

| Topic | What to Learn | Resource in This Module |
|-------|---------------|------------------------|
| gcloud CLI | Install, authenticate, configure multi-project | `cli/gcloud-essentials.sh` |
| Resource hierarchy | Projects, folders, organization | This README |
| IAM basics | Roles, service accounts, policy bindings | `iam/service-account-setup.sh` |
| Cloud Storage | Buckets, objects, gsutil, lifecycle | `cli/gcloud-essentials.sh` |

**Milestone**: You can create a project, assign IAM roles, deploy a VM, and manage
Cloud Storage buckets entirely from the CLI.

### Stage 2: Networking and Security (Week 3-4)

| Topic | What to Learn | Resource in This Module |
|-------|---------------|------------------------|
| VPC design | Custom-mode VPC, subnets, firewall rules | `networking/network-architecture.md` |
| Load balancing | HTTP(S), TCP, internal LB | `networking/network-architecture.md` |
| Private connectivity | Cloud NAT, Private Google Access, VPN | `networking/network-architecture.md` |
| Security posture | Audit scripts, Organization Policies | `security/security-audit.sh` |
| Secret management | Secret Manager, rotation | `cli/gcloud-essentials.sh` |

**Milestone**: You can design a VPC with public and private subnets, configure a load
balancer, set up Cloud NAT for private instances, and run a security audit.

### Stage 3: Containers and Serverless (Week 5-6)

| Topic | What to Learn | Resource in This Module |
|-------|---------------|------------------------|
| GKE | Cluster creation, node pools, Autopilot, Workload Identity | `cli/gcloud-essentials.sh` |
| Cloud Run | Deploy containers, traffic splitting, custom domains | `serverless/cloud-run/` |
| Cloud Build | CI/CD pipelines, triggers, build configs | `cli/gcloud-essentials.sh` |
| Artifact Registry | Docker image management | `cli/gcloud-essentials.sh` |

**Milestone**: You can deploy a containerized application to both GKE and Cloud Run,
with a CI/CD pipeline that builds, pushes, and deploys on every commit.

### Stage 4: Production Readiness (Week 7-8)

| Topic | What to Learn | Resource in This Module |
|-------|---------------|------------------------|
| Monitoring and alerting | Cloud Monitoring, dashboards, alerting policies | `cli/gcloud-essentials.sh` |
| Logging | Cloud Logging, log sinks, structured logging | `cli/gcloud-essentials.sh` |
| Workload Identity Federation | Keyless auth from GitHub Actions, GitLab | `iam/service-account-setup.sh` |
| Cost management | Budgets, labels, committed use discounts | This README |
| Disaster recovery | Snapshots, backups, multi-region strategies | `cli/gcloud-essentials.sh` |

**Milestone**: You have production monitoring, alerting, centralized logging, keyless
CI/CD authentication, and a cost management strategy in place.

---

## Key Concepts for DevOps

### Projects are the unit of everything

In GCP, a **project** is the fundamental organizing entity. Every resource belongs to
exactly one project. Projects provide:

- **Isolation**: Resources in different projects are isolated by default.
- **Billing**: Each project is linked to a billing account.
- **API enablement**: APIs must be enabled per project.
- **IAM boundary**: Most IAM policies are scoped to a project.

When designing your GCP architecture, think in projects the way you think in
Kubernetes namespaces -- but with stronger isolation guarantees.

### Labels and tags

- **Labels**: Key-value metadata for organizing and filtering resources (e.g.,
  `env:production`, `team:platform`). Used in billing reports, log filters, and
  monitoring dashboards.
- **Tags**: Used specifically for firewall rules and network policies. Tags in GCP
  networking are different from labels -- they control network behavior.

### APIs must be enabled

Unlike AWS, GCP requires you to explicitly enable each API before you can use it.
This is a common source of "permission denied" errors for newcomers.

```bash
# Enable common APIs for a DevOps project
gcloud services enable \
    compute.googleapis.com \
    container.googleapis.com \
    run.googleapis.com \
    cloudbuild.googleapis.com \
    artifactregistry.googleapis.com \
    secretmanager.googleapis.com \
    monitoring.googleapis.com \
    logging.googleapis.com
```

### Default service accounts

Every project has default service accounts (Compute Engine default, App Engine default).
These have overly broad permissions (Editor role). Best practice:

1. **Never use default service accounts in production.**
2. Create dedicated service accounts with minimal permissions.
3. Use Workload Identity (on GKE) or Workload Identity Federation (for external CI/CD)
   instead of service account keys.

### Regions and zones

GCP resources are deployed to specific **regions** (e.g., `us-central1`) and **zones**
(e.g., `us-central1-a`). Key points:

- VPCs are **global**, subnets are **regional**.
- Compute instances are **zonal**.
- Cloud Storage buckets can be regional, dual-region, or multi-region.
- Managed instance groups can be zonal or regional (multi-zone).
- GKE clusters can be zonal (single control plane) or regional (HA control plane).

For production workloads, prefer **regional** resources for high availability.

---

## Prerequisites

Before starting with this module, ensure you have:

1. **A GCP account** with a project and billing enabled.
2. **gcloud CLI** installed: https://cloud.google.com/sdk/docs/install
3. **Authenticated**: `gcloud auth login` and `gcloud auth application-default login`.
4. **A default project set**: `gcloud config set project YOUR_PROJECT_ID`.
5. **Familiarity with Kubernetes** (kubectl, deployments, services, ingress).
6. **Familiarity with CI/CD** (pipelines, build stages, deployment strategies).

---

## Further Reading

- [GCP Architecture Framework](https://cloud.google.com/architecture/framework)
- [GCP Best Practices for Enterprise Organizations](https://cloud.google.com/docs/enterprise/best-practices-for-enterprise-organizations)
- [Google Cloud Skills Boost](https://www.cloudskillsboost.google/)
- [GCP Decision Trees](https://cloud.google.com/docs/decision-trees)
- [SRE Books by Google](https://sre.google/books/)
