# Learn DevOps — Enterprise-Grade Hands-On Tutorial

A comprehensive, hands-on DevOps learning project covering the tools, patterns, and practices used in enterprise environments. Each module contains working examples, configuration files, and detailed comments explaining not just *what* to do, but *why*.

## Prerequisites

| Tool | Minimum Version | Install Guide |
|------|----------------|---------------|
| Docker | 24.x+ | [docs.docker.com/engine/install](https://docs.docker.com/engine/install/) |
| Docker Compose | v2.x+ | Included with Docker Desktop / `docker compose` plugin |
| Python | 3.8+ | `sudo dnf install python3` (Fedora/RHEL) |
| Terraform | 1.5+ | [developer.hashicorp.com/terraform/install](https://developer.hashicorp.com/terraform/install) |
| Ansible | 2.14+ | `pip3 install ansible` |
| Git | 2.x+ | Pre-installed on most Linux distros |
| AWS CLI | 2.x+ | [docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html](https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html) |
| gcloud CLI | latest | [cloud.google.com/sdk/docs/install](https://cloud.google.com/sdk/docs/install) |
| Azure CLI | 2.x+ | [learn.microsoft.com/en-us/cli/azure/install-azure-cli](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) |

> **Note:** Not every tool is needed for every module. Each module's README lists its specific requirements.

## Project Structure

```
learn-devops/
├── README.md                    # You are here
├── Deployment.md                # Step-by-step deployment guide
├── run.sh                       # One-command start/stop script
│
├── 01-docker/                   # Containerization & Docker
│   ├── app/                     # Sample Flask REST API
│   ├── Dockerfile.basic         # Learning: single-stage build
│   ├── Dockerfile.multistage    # Production: multi-stage build
│   ├── Dockerfile.distroless    # Security: distroless image
│   └── docker-compose.yml       # Multi-service orchestration
│
├── 02-terraform/                # Infrastructure as Code
│   ├── 01-basics/               # Local provider (no cloud needed)
│   ├── 02-aws-enterprise/       # Enterprise AWS patterns
│   └── 03-modules/              # Reusable module pattern
│
├── 03-ansible/                  # Configuration Management
│   ├── playbooks/               # Webserver, monitoring, security
│   ├── roles/                   # Reusable role structure
│   └── inventory/               # Inventory management
│
├── 04-monitoring/               # Observability Stack
│   ├── prometheus/              # Metrics collection & alerting
│   ├── grafana/                 # Visualization & dashboards
│   ├── alertmanager/            # Alert routing & notification
│   ├── loki/                    # Log aggregation
│   └── promtail/                # Log shipping
│
├── 05-devsecops/                # Security in the Pipeline
│   ├── secret-scanning/         # Pre-commit hooks & gitleaks
│   ├── sast/                    # Static analysis (SonarQube)
│   ├── container-security/      # Image scanning (Trivy)
│   ├── policies/                # OPA/Rego policy-as-code
│   └── vault/                   # Secret management (Vault)
│
├── 06-networking/               # Networking for DevOps
│   ├── nginx/                   # Reverse proxy, TLS, rate limiting
│   ├── haproxy/                 # Load balancing algorithms
│   └── dns/                     # DNS troubleshooting
│
├── 07-gitops/                   # GitOps with ArgoCD
│   └── argocd/                  # Application, Project, ApplicationSet
│
├── 08-shell-scripting/          # Scripting for Automation
│   ├── 01-basics.sh             # Fundamentals
│   ├── 02-enterprise-patterns.sh # Production patterns
│   ├── 03-system-health-check.sh # System diagnostics
│   ├── 04-log-analyzer.sh       # Log analysis
│   └── 05-backup-script.sh      # Backup automation
│
├── 09-linux-admin/              # Linux Administration
│   ├── commands-cheatsheet.sh   # Essential commands reference
│   ├── systemd/                 # Service & timer management
│   └── performance/             # Troubleshooting methodology
│
├── 10-cloud-aws/                # Amazon Web Services
│   ├── cli/                     # AWS CLI comprehensive reference
│   ├── iam/                     # IAM policies & best practices
│   ├── networking/              # VPC architecture guide
│   ├── serverless/              # Lambda + SAM template
│   ├── cost/                    # Cost optimization scripts
│   └── security/                # Security audit automation
│
├── 11-cloud-gcp/                # Google Cloud Platform
│   ├── cli/                     # gcloud CLI comprehensive reference
│   ├── iam/                     # Service accounts & Workload Identity
│   ├── networking/              # GCP network architecture guide
│   ├── serverless/              # Cloud Run app + deployment
│   └── security/                # Security audit automation
│
├── 12-cloud-azure/              # Microsoft Azure
│   ├── cli/                     # az CLI comprehensive reference
│   ├── iam/                     # RBAC & Entra ID (Azure AD)
│   ├── networking/              # VNet & hub-spoke architecture
│   ├── serverless/              # Azure Functions examples
│   ├── security/                # Security audit automation
│   └── governance/              # Azure Policy examples
│
├── 13-kubernetes/               # Container Orchestration
│   ├── basics/                  # Pods, ReplicaSets, architecture
│   ├── deployments/             # Deployments, StatefulSets, DaemonSets
│   ├── services/                # Services, Ingress, NetworkPolicies
│   ├── configmaps/              # Configuration management
│   ├── secrets/                 # Secrets & sensitive data
│   ├── storage/                 # Persistent volumes & claims
│   ├── helm/                    # Kubernetes package manager
│   └── operators/               # Custom operators & CRDs
│
├── 14-cicd/                     # CI/CD Pipelines
│   ├── jenkins/                 # Jenkins declarative & scripted pipelines
│   ├── github-actions/          # GitHub Actions workflows
│   ├── gitlab-ci/               # GitLab CI/CD pipelines
│   └── argo-workflows/          # Argo Workflows for K8s
│
├── 15-kafka/                    # Apache Kafka Event Streaming
│   ├── basics/                  # Kafka cluster, topics, architecture
│   ├── producers/               # Producer patterns & configs
│   ├── consumers/               # Consumer groups & patterns
│   ├── streams/                 # Kafka Streams processing
│   ├── connect/                 # Kafka Connect integrations
│   └── schema-registry/         # Schema management with Avro
│
├── 16-message-queues/           # Message Brokers
│   ├── rabbitmq/                # RabbitMQ (AMQP protocol)
│   ├── redis/                   # Redis pub/sub & streams
│   └── nats/                    # NATS cloud-native messaging
│
├── 17-service-mesh/             # Service Mesh
│   ├── istio/                   # Istio traffic management, security
│   └── linkerd/                 # Linkerd lightweight service mesh
│
├── 18-databases/                # Database Operations
│   ├── postgresql/              # PostgreSQL HA, replication, backup
│   ├── mongodb/                 # MongoDB replica sets, sharding
│   ├── mysql/                   # MySQL replication & backup
│   └── backup-restore/          # Common backup strategies
│
└── 19-elk-stack/                # Elasticsearch, Logstash, Kibana
    ├── elasticsearch/           # Search & analytics engine
    ├── logstash/                # Data processing pipelines
    ├── kibana/                  # Visualization & dashboards
    ├── filebeat/                # Lightweight log shipper
    └── full-stack/              # Complete ELK stack setup
```

## Learning Path

The modules are numbered in a recommended learning order. Each builds on concepts from the previous ones, but they can also be studied independently.

```
                        ┌─────────────────┐
                        │  09-linux-admin  │  Foundation: know your OS
                        └────────┬────────┘
                                 │
                   ┌─────────────┼─────────────┐
                   ▼             ▼              ▼
          ┌────────────┐ ┌──────────────┐ ┌───────────────────┐
          │ 08-shell-  │ │  01-docker   │ │  06-networking    │
          │ scripting  │ │              │ │                   │
          └─────┬──────┘ └──────┬───────┘ └────────┬──────────┘
                │               │                  │
                └───────┬───────┘                  │
                        ▼                          │
               ┌────────────────┐                  │
               │  02-terraform  │  Provision infra │
               └────────┬───────┘                  │
                        │                          │
                        ▼                          │
               ┌────────────────┐                  │
               │   03-ansible   │  Configure hosts │
               └────────┬───────┘                  │
                        │                          │
                ┌───────┴──────────────────────────┘
                ▼
       ┌─────────────────┐
       │  04-monitoring   │  Observe (Prometheus, Grafana, Loki)
       └────────┬────────┘
                │
         ┌──────┴──────┬─────────────────┐
         ▼             ▼                  ▼
  ┌─────────────┐ ┌──────────┐  ┌────────────────┐
  │ 05-devsecops│ │ 07-gitops│  │ 19-elk-stack   │
  └─────────────┘ └──────────┘  │ (Alternative)  │
                │               └────────────────┘
                ▼
       ┌─────────────────┐
       │ 13-kubernetes   │  Container orchestration
       └────────┬────────┘
                │
         ┌──────┴──────┬──────────────────┐
         ▼             ▼                   ▼
  ┌─────────────┐ ┌──────────┐  ┌──────────────────┐
  │  14-cicd    │ │17-service│  │ 18-databases     │
  │             │ │  mesh    │  │                  │
  └──────┬──────┘ └──────────┘  └──────────────────┘
         │
         ├────────────┬────────────┐
         ▼            ▼            ▼
  ┌──────────┐ ┌──────────┐ ┌──────────┐
  │ 15-kafka │ │16-message│ │Cloud     │
  │          │ │  queues  │ │Platforms │
  └──────────┘ └──────────┘ └────┬─────┘
                                  │
                  ┌───────────────┼───────────────┐
                  ▼               ▼               ▼
            ┌─────────┐     ┌─────────┐    ┌──────────┐
            │ 10-AWS  │     │ 11-GCP  │    │ 12-Azure │
            └─────────┘     └─────────┘    └──────────┘
```

### Suggested Order for Beginners

| Week | Module | Focus |
|------|--------|-------|
| 1 | **09-linux-admin** | Master Linux commands, systemd, performance troubleshooting |
| 1 | **08-shell-scripting** | Write production-quality automation scripts |
| 2 | **01-docker** | Build, ship, and run containers securely |
| 2 | **06-networking** | Understand proxies, load balancing, DNS, TLS |
| 3 | **02-terraform** | Provision infrastructure with code |
| 3 | **03-ansible** | Configure and manage servers at scale |
| 4 | **04-monitoring** | Set up observability (Prometheus, Grafana, Loki) |
| 4 | **19-elk-stack** | Alternative logging (Elasticsearch, Kibana) |
| 5 | **05-devsecops** | Integrate security into every stage |
| 5 | **07-gitops** | Declarative deployments with ArgoCD |
| 6 | **13-kubernetes** | Container orchestration with K8s, Helm |
| 7 | **14-cicd** | CI/CD pipelines (Jenkins, GitHub Actions) |
| 7 | **17-service-mesh** | Istio or Linkerd for microservices |
| 8 | **18-databases** | PostgreSQL/MongoDB HA, backup, restore |
| 8 | **15-kafka** | Event streaming and message processing |
| 8 | **16-message-queues** | RabbitMQ, Redis, NATS |
| 9-10 | **10-cloud-aws** | AWS services, IAM, VPC, Lambda, EKS |
| 9-10 | **11-cloud-gcp** | GCP services, gcloud, GKE, Cloud Run |
| 9-10 | **12-cloud-azure** | Azure services, RBAC, AKS, Functions |

## Quick Start

```bash
# Clone the repository
git clone <repo-url> learn-devops
cd learn-devops

# Option 1: Run the Flask app locally (no Docker needed)
./run.sh

# Option 2: Run the full containerized stack
./run.sh --stack

# Option 3: Run everything including monitoring
./run.sh --all

# Check status
./run.sh --status

# Stop everything
./run.sh --stop
```

## Module Summaries

### 01 — Docker & Containerization
Build production-grade container images. Covers single-stage vs multi-stage vs distroless builds, Docker Compose for multi-service apps, image security scanning, and container networking.

### 02 — Terraform (Infrastructure as Code)
Write, plan, and apply infrastructure changes safely. Starts with local resources (no cloud account needed), progresses to enterprise AWS patterns with remote state, and teaches the module pattern for reusable infrastructure.

### 03 — Ansible (Configuration Management)
Automate server configuration at scale. Covers inventory management, playbook authoring (web servers, monitoring, security hardening), role-based organization, Ansible Vault for secrets, and idempotent design.

### 04 — Monitoring & Observability
Implement the full observability stack: Prometheus for metrics, Grafana for dashboards, Alertmanager for notifications, and Loki/Promtail for log aggregation. Covers the four golden signals and SLI/SLO concepts.

### 05 — DevSecOps
Shift security left into every pipeline stage. Covers secret scanning (gitleaks), static analysis (SonarQube), container scanning (Trivy), policy-as-code (OPA/Rego), and secret management (HashiCorp Vault).

### 06 — Networking
Master the networking layer that connects everything. Covers Nginx reverse proxy with TLS, HAProxy load balancing, DNS troubleshooting, and security headers.

### 07 — GitOps
Manage deployments declaratively through Git. Covers ArgoCD Application, AppProject with RBAC, and ApplicationSet for multi-cluster deployment patterns.

### 08 — Shell Scripting
Write robust automation scripts. Progresses from fundamentals to enterprise patterns (error handling, logging, retry logic), then applies them to real tasks: health checks, log analysis, and backup automation.

### 09 — Linux Administration
Build a solid foundation in Linux operations. Covers essential commands, systemd service and timer management, SELinux, and performance troubleshooting using the USE methodology.

### 10 — AWS (Amazon Web Services)
Master the most widely adopted cloud platform. Covers AWS CLI for 12+ services, IAM policies with least-privilege patterns, enterprise VPC architecture, Lambda serverless with SAM, cost optimization automation, and security auditing scripts.

### 11 — GCP (Google Cloud Platform)
Learn Google's cloud with its unique strengths. Covers gcloud CLI, service accounts with Workload Identity Federation (keyless auth), Cloud Run serverless deployment, GCP networking with Shared VPC, and security auditing with 11 automated checks.

### 12 — Azure (Microsoft Azure)
Navigate Microsoft's enterprise cloud. Covers az CLI, RBAC with Entra ID (Azure AD), hub-spoke VNet architecture, Azure Functions with multiple trigger types, Azure Policy for governance, and security auditing. Includes a 35-row AWS/Azure/GCP service comparison table.

### 13 — Kubernetes (Container Orchestration)
Master the industry-standard platform for deploying, scaling, and managing containerized applications. Covers pods, deployments, services, ingress, ConfigMaps, secrets, persistent storage, Helm charts, and Kubernetes operators. Essential for running containers at scale.

### 14 — CI/CD (Continuous Integration & Deployment)
Automate your software delivery pipeline. Covers Jenkins (declarative and scripted pipelines), GitHub Actions workflows, GitLab CI/CD, and Argo Workflows. Learn to build, test, scan, and deploy code automatically with industry-standard tools.

### 15 — Kafka (Event Streaming)
Build real-time data pipelines and streaming applications with Apache Kafka. Covers producers, consumers, consumer groups, Kafka Streams, Kafka Connect, schema registry, and operational best practices. Essential for event-driven architectures and high-throughput data processing.

### 16 — Message Queues (Asynchronous Communication)
Master RabbitMQ, Redis, and NATS for decoupled microservices communication. Covers task queues, pub/sub patterns, request/reply, and when to use queues vs streams. Learn the right tool for each messaging use case.

### 17 — Service Mesh (Microservices Traffic Management)
Implement Istio or Linkerd for managing, securing, and observing microservices. Covers mTLS, traffic routing (canary, blue/green), circuit breakers, observability (Prometheus, Jaeger, Kiali), and multi-cluster communication. Get advanced traffic control without code changes.

### 18 — Databases (Data Persistence & Operations)
Run databases in production with confidence. Covers PostgreSQL, MongoDB, and MySQL: high availability, replication, backup/restore, performance tuning, connection pooling, and monitoring. Learn operational best practices for stateful workloads.

### 19 — ELK Stack (Centralized Logging)
Implement Elasticsearch, Logstash, Kibana, and Filebeat for log aggregation at scale. Covers full-text search, log parsing, index lifecycle management, visualizations, alerting, and comparison with Loki. Essential for troubleshooting distributed systems.

## Enterprise Patterns Covered

This project emphasizes patterns you'll encounter in production environments:

| Pattern | Where It Appears |
|---------|-----------------|
| **Infrastructure as Code** | Terraform modules, Ansible playbooks |
| **Immutable Infrastructure** | Multi-stage Docker builds, distroless images |
| **Configuration as Code** | Ansible roles, Prometheus rules, Grafana provisioning |
| **Policy as Code** | OPA/Rego policies, pre-commit hooks |
| **Secrets Management** | Ansible Vault, HashiCorp Vault, gitleaks scanning |
| **Observability** | Prometheus metrics, Grafana dashboards, Loki logs, alerting |
| **Defense in Depth** | Container security, network policies, security hardening |
| **GitOps** | ArgoCD declarative deployments |
| **Least Privilege** | Non-root containers, Vault policies, security groups |
| **Idempotency** | Ansible playbooks, Terraform plans |
| **Multi-Cloud** | AWS, GCP, Azure with service mapping |
| **Cost Optimization** | AWS cost scripts, cloud right-sizing |
| **Cloud Governance** | Azure Policy, AWS IAM, GCP org policies |
| **Serverless** | AWS Lambda, GCP Cloud Run, Azure Functions |
| **Container Orchestration** | Kubernetes deployments, services, operators |
| **CI/CD Automation** | Jenkins, GitHub Actions, GitLab CI |
| **Event Streaming** | Kafka producers, consumers, streams |
| **Message Queues** | RabbitMQ, Redis, NATS patterns |
| **Service Mesh** | Istio traffic management, mTLS, observability |
| **Database Operations** | Replication, backup, restore, monitoring |
| **Centralized Logging** | ELK stack, log parsing, search, alerting |

## How to Use This Project

1. **Read the module README** — Each module has its own README explaining concepts and prerequisites.
2. **Study the examples** — Files are heavily commented to explain the "why" behind every decision.
3. **Run the examples** — Use `run.sh` or follow each module's instructions to see things in action.
4. **Modify and experiment** — Change configurations, break things, fix them. That's how you learn.
5. **Follow the Deployment Guide** — `Deployment.md` walks you through deploying the application end-to-end.

## Conventions

- All shell scripts use `set -euo pipefail` for safety
- YAML files follow consistent 2-space indentation
- Comments explain "why", not "what"
- Examples use realistic but safe defaults (no real credentials, no destructive defaults)
- Every secret value is clearly marked as a placeholder (e.g., `CHANGE_ME`, `your-api-key-here`)

## Contributing

This is a learning repository. If you find errors or want to add examples:

1. Fork the repo
2. Create a feature branch (`git checkout -b add-new-module`)
3. Make your changes
4. Submit a pull request

## License

This project is for educational purposes. Feel free to use, modify, and share.
