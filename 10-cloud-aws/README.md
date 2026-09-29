# AWS for DevOps Engineers

This module covers Amazon Web Services from a DevOps perspective. It assumes working knowledge of Kubernetes, CI/CD pipelines, and Linux systems administration. The focus is on services you will use daily, architectural patterns that scale, and operational practices that keep production reliable.

---

## Table of Contents

- [Core Services by Category](#core-services-by-category)
- [AWS Well-Architected Framework](#aws-well-architected-framework)
- [Cost Optimization](#cost-optimization)
- [Learning Path](#learning-path)
- [Module Structure](#module-structure)

---

## Core Services by Category

### Compute

| Service | What It Does | When to Use It |
|---------|-------------|----------------|
| **EC2** | Virtual machines with full OS control | Legacy apps, custom runtimes, GPU workloads |
| **Lambda** | Run code without managing servers, billed per invocation | Event-driven tasks, API backends under 15 min runtime |
| **ECS** | Run Docker containers on AWS-managed or self-managed infrastructure | Containerized apps when you want AWS-native orchestration |
| **EKS** | Managed Kubernetes control plane | When your team already uses Kubernetes (you do) |
| **Fargate** | Serverless compute engine for ECS and EKS | Containers without managing EC2 instances |
| **Elastic Beanstalk** | PaaS that deploys and manages apps automatically | Quick deployments when infrastructure control is not critical |
| **App Runner** | Fully managed container service from source or image | Simple web apps and APIs with minimal configuration |

**DevOps relevance:** EC2 is the foundation, but modern workloads increasingly run on EKS or ECS with Fargate. Lambda fills the gaps for glue code, scheduled tasks, and event processing.

### Storage

| Service | What It Does | When to Use It |
|---------|-------------|----------------|
| **S3** | Object storage with virtually unlimited capacity | Artifacts, backups, static assets, data lakes, Terraform state |
| **EBS** | Block storage volumes attached to EC2 instances | Databases, boot volumes, anything that needs a filesystem |
| **EFS** | Managed NFS file system | Shared storage across multiple EC2 instances or containers |
| **S3 Glacier** | Low-cost archival storage | Compliance archives, long-term backups (retrieval in minutes to hours) |
| **FSx** | Managed Windows (NTFS) or Lustre file systems | Windows workloads or high-performance computing |

**DevOps relevance:** S3 is the most-used service across all of AWS. You will use it for CI/CD artifacts, Terraform remote state, log archival, and static site hosting. Learn its permission model thoroughly.

### Networking

| Service | What It Does | When to Use It |
|---------|-------------|----------------|
| **VPC** | Isolated virtual network within AWS | Every deployment (it is the network foundation) |
| **Route 53** | DNS and domain registration | DNS management, health checks, routing policies |
| **CloudFront** | Global CDN | Accelerate static/dynamic content delivery |
| **ELB (ALB/NLB)** | Load balancing across targets | Distribute traffic to EC2, ECS, EKS, Lambda |
| **API Gateway** | Managed API front door | REST/WebSocket APIs, especially with Lambda backends |
| **Transit Gateway** | Hub-and-spoke network connectivity | Connect multiple VPCs and on-premises networks |
| **Direct Connect** | Dedicated network link to AWS | High-throughput, low-latency hybrid cloud connectivity |

**DevOps relevance:** VPC design is a day-one decision that is expensive to change later. See `networking/vpc-architecture.md` for enterprise patterns.

### Database

| Service | What It Does | When to Use It |
|---------|-------------|----------------|
| **RDS** | Managed relational databases (PostgreSQL, MySQL, MariaDB, Oracle, SQL Server) | Traditional RDBMS workloads with automated backups and patching |
| **Aurora** | AWS-built MySQL/PostgreSQL compatible engine | When you need RDS performance at scale with automatic failover |
| **DynamoDB** | Managed NoSQL key-value and document database | High-throughput, low-latency reads/writes at any scale |
| **ElastiCache** | Managed Redis or Memcached | Session stores, caching layers, real-time leaderboards |
| **DocumentDB** | MongoDB-compatible managed database | MongoDB workloads on managed infrastructure |
| **Redshift** | Data warehouse | Analytics and BI on petabyte-scale datasets |

**DevOps relevance:** RDS and DynamoDB cover most production needs. Automate snapshots, monitor replication lag, and always enable encryption at rest.

### Security and Identity

| Service | What It Does | When to Use It |
|---------|-------------|----------------|
| **IAM** | Users, roles, policies, and access control | Every AWS interaction (it is the security foundation) |
| **KMS** | Managed encryption keys | Encrypt EBS, S3, RDS, Secrets Manager, and application data |
| **Secrets Manager** | Store and rotate secrets automatically | Database credentials, API keys, certificates |
| **SSM Parameter Store** | Hierarchical configuration storage | Application configuration, non-secret parameters, feature flags |
| **Certificate Manager (ACM)** | Free TLS/SSL certificates | HTTPS on ALB, CloudFront, API Gateway |
| **WAF** | Web application firewall | Protect APIs and web apps from common exploits |
| **GuardDuty** | Threat detection using ML | Detect compromised instances, unusual API calls, crypto mining |
| **Security Hub** | Centralized security findings | Aggregate alerts from GuardDuty, Inspector, Macie, and third parties |

**DevOps relevance:** IAM is the single most important service to understand deeply. A misconfigured IAM policy is the most common source of AWS security incidents. See `iam/iam-best-practices.json` for policy examples.

### Monitoring and Observability

| Service | What It Does | When to Use It |
|---------|-------------|----------------|
| **CloudWatch** | Metrics, logs, alarms, and dashboards | Default monitoring for all AWS services |
| **CloudWatch Logs** | Centralized log aggregation | Application and infrastructure logs |
| **CloudTrail** | API call audit log | Security auditing, compliance, incident investigation |
| **X-Ray** | Distributed tracing | Debug latency issues across microservices |
| **EventBridge** | Serverless event bus | React to AWS events or build event-driven architectures |
| **AWS Config** | Resource configuration history and compliance | Track configuration drift, enforce compliance rules |

**DevOps relevance:** CloudWatch and CloudTrail are non-negotiable in production. CloudTrail answers "who did what and when." CloudWatch answers "is it working and how well."

### CI/CD (AWS-Native)

| Service | What It Does | When to Use It |
|---------|-------------|----------------|
| **CodeCommit** | Managed Git repositories | When you must keep source code within AWS (being deprecated) |
| **CodeBuild** | Managed build service | Build and test code, create container images |
| **CodeDeploy** | Automated deployment to EC2, ECS, Lambda | Blue/green and rolling deployments |
| **CodePipeline** | Orchestrate CI/CD workflows | Connect source, build, test, and deploy stages |
| **CodeArtifact** | Managed artifact repository | npm, Maven, PyPI, NuGet package hosting |

**DevOps relevance:** Most teams use GitHub Actions, GitLab CI, or Jenkins and only adopt CodeBuild/CodeDeploy for specific integration points. CodePipeline is useful when your entire stack is AWS-native.

### Containers and Orchestration

| Service | What It Does | When to Use It |
|---------|-------------|----------------|
| **ECR** | Managed Docker container registry | Store container images within AWS |
| **ECS** | AWS-native container orchestration | Run containers without Kubernetes complexity |
| **EKS** | Managed Kubernetes | When Kubernetes is your standard (it bridges your existing knowledge) |
| **Fargate** | Serverless container compute | Run containers without managing the underlying instances |
| **App Mesh** | Service mesh for microservices | Traffic management, observability across services |
| **Cloud Map** | Service discovery | Let services find each other by name |

**DevOps relevance:** Since you already know Kubernetes, EKS is your fastest path to running containers on AWS. Fargate removes node management. ECR is the natural image registry when deploying to ECS or EKS.

---

## AWS Well-Architected Framework

The Well-Architected Framework defines six pillars for building reliable, secure, and efficient cloud workloads. Every architecture decision should be evaluated against these pillars.

### 1. Operational Excellence

Design workloads so they can be understood, operated, and improved over time.

- **Infrastructure as Code:** Use CloudFormation, CDK, or Terraform for all resources. No console-click deployments in production.
- **Runbooks and playbooks:** Document operational procedures and automate them where possible.
- **Observability:** Instrument everything. Metrics, logs, and traces should answer "what happened" without SSH access.
- **Small, reversible changes:** Deploy frequently with automated rollback capabilities.

### 2. Security

Protect information, systems, and assets through risk assessment and mitigation.

- **Least privilege:** Every IAM policy should grant only what is needed, nothing more.
- **Defense in depth:** Security groups, NACLs, WAF, encryption, and monitoring all work together.
- **Automate security:** Use AWS Config rules, GuardDuty, and Security Hub to detect issues automatically.
- **Encrypt everything:** At rest (KMS) and in transit (TLS). There is no good reason not to.
- **Centralize identity:** Use AWS IAM Identity Center (SSO) for human access. Use IAM roles (not long-lived keys) for machine access.

### 3. Reliability

Ensure a workload performs its intended function correctly and consistently.

- **Multi-AZ deployment:** Spread across at least two Availability Zones in every region.
- **Auto-scaling:** Use Auto Scaling Groups, ECS service auto scaling, or Karpenter on EKS.
- **Health checks:** ALB health checks, Route 53 health checks, and container liveness/readiness probes.
- **Backup and recovery:** Automated snapshots for RDS and EBS. Cross-region replication for critical data.
- **Chaos engineering:** Test failure scenarios before they happen in production.

### 4. Performance Efficiency

Use computing resources efficiently to meet requirements and maintain efficiency as demand and technologies evolve.

- **Right-size instances:** Start small, measure, then scale. Use Compute Optimizer recommendations.
- **Caching:** ElastiCache, CloudFront, and API Gateway caching reduce backend load.
- **Purpose-built databases:** Use DynamoDB for key-value, RDS for relational, Redshift for analytics.
- **Serverless first:** Evaluate Lambda and Fargate before provisioning EC2 instances.

### 5. Cost Optimization

Avoid unnecessary costs and understand where money is spent.

- **Tagging strategy:** Tag every resource with environment, team, project, and cost center.
- **Reserved Instances and Savings Plans:** Commit to 1- or 3-year terms for predictable workloads.
- **Spot Instances:** Use for fault-tolerant workloads (batch processing, CI/CD runners, dev environments).
- **Lifecycle policies:** Move old S3 data to Glacier. Delete unused EBS snapshots and volumes.
- **Right-sizing:** Continuously review and downsize over-provisioned resources.

See `cost/cost-optimization.sh` for automated cost analysis.

### 6. Sustainability

Minimize the environmental impact of running cloud workloads.

- **Region selection:** Choose regions powered by renewable energy where latency allows.
- **Efficient resource use:** Higher utilization means less waste. Right-size and use managed services.
- **Data lifecycle:** Delete data you no longer need. Compress and tier what you keep.

---

## Cost Optimization

Cost management is a continuous practice, not a one-time task. These are the highest-impact actions:

### Quick Wins

1. **Delete unused resources** -- Unattached EBS volumes, old snapshots, unused Elastic IPs, and idle load balancers accumulate cost silently.
2. **Enable S3 Intelligent-Tiering** -- Automatically moves objects between access tiers based on usage patterns. No retrieval fees.
3. **Use Spot Instances for non-production** -- Dev, staging, and CI/CD workloads tolerate interruption. Spot pricing is 60-90% cheaper.
4. **Set billing alarms** -- CloudWatch billing alarms prevent surprise charges. Set them on day one.

### Medium-Term Savings

5. **Purchase Savings Plans** -- Compute Savings Plans offer up to 66% savings with flexibility across EC2, Fargate, and Lambda.
6. **Right-size EC2 instances** -- AWS Compute Optimizer analyzes utilization and recommends cheaper instance types.
7. **Use Graviton (ARM) instances** -- `t4g`, `m7g`, and `c7g` instances offer better price-performance than x86 equivalents.
8. **Schedule non-production environments** -- Shut down dev and staging environments outside business hours.

### Organizational Practices

9. **Enforce tagging** -- Use AWS Organizations SCPs or AWS Config rules to require cost-allocation tags.
10. **Set budgets per team** -- AWS Budgets can alert or even trigger Lambda functions when thresholds are crossed.
11. **Review monthly** -- The Cost Explorer monthly report should be a standing agenda item.

---

## Learning Path

A recommended sequence for DevOps engineers learning AWS, building on your existing Kubernetes and CI/CD knowledge.

### Phase 1: Foundations (Weeks 1-2)

1. **IAM** -- Understand users, groups, roles, and policies. This is the prerequisite for everything.
2. **VPC** -- Build a VPC from scratch with public and private subnets. Understand routing and security groups.
3. **EC2** -- Launch instances, connect via SSH, attach EBS volumes. Understand instance types and pricing.
4. **S3** -- Create buckets, configure permissions, enable versioning. Use the CLI extensively.
5. **AWS CLI** -- Install and configure. Learn to do everything from the command line.

### Phase 2: Production Readiness (Weeks 3-4)

6. **RDS** -- Deploy a managed database. Configure automated backups and Multi-AZ.
7. **ELB/ALB** -- Set up load balancing with health checks and TLS termination.
8. **CloudWatch** -- Create dashboards, set up alarms, centralize logs.
9. **CloudTrail** -- Enable across all regions. Understand how to investigate API activity.
10. **Route 53** -- Manage DNS. Understand routing policies (simple, weighted, failover).

### Phase 3: Containers on AWS (Weeks 5-6)

11. **ECR** -- Push container images. Set up lifecycle policies to manage image retention.
12. **EKS** -- Deploy a cluster. This maps directly to your Kubernetes knowledge.
13. **Fargate** -- Run pods on Fargate to eliminate node management.
14. **ECS** -- Understand the AWS-native alternative. Many shops use it instead of EKS.

### Phase 4: Automation and Advanced Patterns (Weeks 7-8)

15. **CloudFormation or CDK** -- Define infrastructure as code using AWS-native tools.
16. **Lambda** -- Build event-driven functions. Integrate with S3, SQS, and API Gateway.
17. **Secrets Manager and SSM** -- Manage secrets and configuration centrally.
18. **CodePipeline and CodeBuild** -- Build an AWS-native CI/CD pipeline.

### Phase 5: Enterprise and Certification (Ongoing)

19. **AWS Organizations** -- Multi-account strategy with SCPs for governance.
20. **Transit Gateway** -- Connect VPCs and hybrid networks at scale.
21. **Security Hub and GuardDuty** -- Centralized security posture management.
22. **AWS Solutions Architect Associate** -- Validate your knowledge with certification.

---

## Module Structure

```
10-cloud-aws/
|-- README.md                          # This file
|-- cli/
|   |-- aws-cli-essentials.sh          # Comprehensive CLI reference by service
|-- iam/
|   |-- iam-best-practices.json        # IAM policy examples with least-privilege patterns
|-- networking/
|   |-- vpc-architecture.md            # Enterprise VPC design with diagrams
|-- serverless/
|   |-- lambda-example/
|       |-- handler.py                 # Python Lambda function (S3 trigger, DynamoDB storage)
|       |-- template.yaml              # AWS SAM deployment template
|-- cost/
|   |-- cost-optimization.sh           # Automated cost analysis and reporting
|-- security/
    |-- security-audit.sh              # Security posture audit script
```

---

## Prerequisites

- AWS account (free tier is sufficient for learning)
- AWS CLI v2 installed and configured (`aws configure`)
- Basic understanding of Kubernetes (you have this)
- Basic understanding of CI/CD pipelines (you have this)
- Familiarity with JSON and YAML

## Useful References

- AWS CLI Command Reference: `aws help`, `aws <service> help`, `aws <service> <command> help`
- AWS Documentation: Each service has a User Guide, API Reference, and CLI Reference
- AWS Pricing Calculator: Estimate costs before deploying
- AWS Well-Architected Tool: Run self-assessments against the framework pillars
- AWS re:Post: Community Q&A (replaces the old forums)
