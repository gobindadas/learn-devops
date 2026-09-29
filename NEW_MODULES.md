# New DevOps Modules Added

This document summarizes the new learning modules added to the learn-devops repository to address critical DevOps tools that were previously missing.

## Added Modules (13-19)

### 13. Kubernetes — Container Orchestration
**Why it's critical**: Kubernetes is the industry standard for container orchestration. Essential for running containers at scale in production.

**What's covered**:
- Pods, Deployments, StatefulSets, DaemonSets
- Services, Ingress, NetworkPolicies
- ConfigMaps and Secrets management
- Persistent storage (PV, PVC, StorageClasses)
- Helm package manager
- Kubernetes Operators and CRDs

**Key use cases**: 
- Automated container deployment and scaling
- Self-healing applications
- Zero-downtime rolling updates
- Multi-service orchestration

---

### 14. CI/CD — Continuous Integration & Deployment
**Why it's critical**: Automate the entire software delivery pipeline from code commit to production deployment.

**What's covered**:
- **Jenkins**: Declarative and scripted pipelines
- **GitHub Actions**: Workflows for GitHub repositories
- **GitLab CI**: Multi-stage pipelines
- **Argo Workflows**: Kubernetes-native workflows

**Key use cases**:
- Automated testing on every commit
- Docker image building and scanning
- Infrastructure deployment automation
- Canary and blue/green deployments

---

### 15. Kafka — Event Streaming Platform
**Why it's critical**: Apache Kafka is the backbone of event-driven architectures, handling billions of events per day at companies like Uber, Netflix, and LinkedIn.

**What's covered**:
- Kafka cluster setup (with and without Zookeeper)
- Producers: idempotent, batching, custom partitioning
- Consumers: consumer groups, exactly-once semantics
- Kafka Streams for real-time processing
- Kafka Connect for database/S3 integration
- Schema Registry for Avro schema management

**Key use cases**:
- Event sourcing and CQRS
- Log aggregation
- Real-time analytics
- Change data capture (CDC)
- Microservices communication

---

### 16. Message Queues — Asynchronous Communication
**Why it's critical**: Message queues decouple services, enable async processing, and provide guaranteed delivery.

**What's covered**:
- **RabbitMQ**: AMQP protocol, exchanges (direct, topic, fanout), RPC patterns
- **Redis**: Pub/sub, Redis Streams, caching, rate limiting
- **NATS**: Cloud-native messaging, request/reply, JetStream

**Key use cases**:
- Task queues (email sending, image processing)
- Request/reply (RPC between microservices)
- Pub/sub (real-time notifications)
- Load balancing across workers

---

### 17. Service Mesh — Traffic Management for Microservices
**Why it's critical**: Service meshes provide mTLS, traffic routing, observability, and resilience without changing application code.

**What's covered**:
- **Istio**: Advanced traffic management, canary deployments, circuit breakers
- **Linkerd**: Lightweight, automatic mTLS, simple setup
- Security: mTLS, authorization policies
- Observability: Prometheus, Jaeger, Kiali
- Resilience: Retries, timeouts, circuit breakers

**Key use cases**:
- Zero-trust networking (mTLS everywhere)
- Canary and blue/green deployments
- Chaos engineering (fault injection)
- Multi-cluster communication

---

### 18. Databases — Production Database Operations
**Why it's critical**: Running databases in production requires expertise in HA, backup, restore, and performance tuning.

**What's covered**:
- **PostgreSQL**: Streaming replication, PgBouncer connection pooling, backup/restore
- **MongoDB**: Replica sets, sharding, oplog-based PITR
- **MySQL**: Master-slave replication, Percona XtraBackup
- Monitoring with Prometheus exporters
- Backup strategies: 3-2-1 rule, automated retention

**Key use cases**:
- High availability with automatic failover
- Point-in-time recovery
- Performance tuning and connection pooling
- Disaster recovery planning

---

### 19. ELK Stack — Centralized Logging & Search
**Why it's critical**: When you have dozens of services generating logs, you need centralized search and analysis.

**What's covered**:
- **Elasticsearch**: Full-text search, aggregations, index lifecycle management
- **Logstash**: Log parsing with Grok, enrichment, multi-output
- **Kibana**: Dashboards, visualizations, alerting
- **Filebeat**: Lightweight log shipping from containers/K8s
- Hot-warm-cold architecture for cost optimization

**Key use cases**:
- Centralized log aggregation
- Full-text search across all services
- Real-time log analysis
- Compliance and audit logging
- Error tracking and alerting

---

## Integration with Existing Modules

These new modules integrate with existing modules:

| New Module | Integrates With | How |
|------------|----------------|-----|
| **13-Kubernetes** | 01-Docker | Deploy containers built in module 01 |
| | 02-Terraform | Provision K8s clusters (EKS, GKE, AKS) |
| | 04-Monitoring | Prometheus Operator on K8s |
| **14-CI/CD** | All modules | Automate deployments for all stacks |
| | 05-DevSecOps | Security scanning in pipelines |
| **15-Kafka** | 18-Databases | Change data capture (CDC) |
| | 13-Kubernetes | Deploy Kafka on K8s with Strimzi |
| **16-Message Queues** | 13-Kubernetes | Deploy RabbitMQ/Redis on K8s |
| | 14-CI/CD | Test message handling in pipelines |
| **17-Service Mesh** | 13-Kubernetes | Runs on top of Kubernetes |
| | 04-Monitoring | Export metrics to Prometheus |
| **18-Databases** | 13-Kubernetes | StatefulSets and Operators |
| | 15-Kafka | CDC from DB to Kafka |
| **19-ELK Stack** | 04-Monitoring | Alternative to Loki (module 04) |
| | 13-Kubernetes | Deploy ELK on K8s with ECK |

---

## Updated Learning Path

The learning path has been updated to include these modules:

**Weeks 1-5**: Foundation (Linux, Docker, Terraform, Ansible, Networking, Monitoring, Security, GitOps)

**Weeks 6-8**: Advanced Tools
- Week 6: **Kubernetes** (container orchestration)
- Week 7: **CI/CD** + **Service Mesh**
- Week 8: **Databases** + **Kafka** + **Message Queues** + **ELK Stack**

**Weeks 9-10**: Cloud Platforms (AWS, GCP, Azure) with new K8s knowledge

---

## Why These Tools Matter

### By Numbers
- **Kubernetes**: Used by 88% of enterprises (CNCF Survey 2023)
- **Kafka**: Processes 7+ trillion messages/day at LinkedIn
- **Jenkins**: 47% market share in CI/CD (JetBrains Survey)
- **Elasticsearch**: 50%+ of Fortune 500 use ELK for logging
- **Service Mesh**: 27% of K8s deployments use Istio/Linkerd (growing rapidly)

### By Use Case
- **Event-Driven Architecture**: Kafka + message queues
- **Microservices**: Kubernetes + service mesh + CI/CD
- **Observability**: ELK (logs) + Prometheus (metrics) + Jaeger (traces)
- **Data Tier**: Databases with HA, backup, monitoring

---

## What's Next?

After completing all 19 modules, you'll have hands-on experience with:

✅ Container orchestration (Kubernetes, Helm, Operators)  
✅ CI/CD automation (Jenkins, GitHub Actions, GitLab CI)  
✅ Event streaming (Kafka, Kafka Streams, Schema Registry)  
✅ Message queues (RabbitMQ, Redis, NATS)  
✅ Service mesh (Istio, Linkerd)  
✅ Database operations (PostgreSQL, MongoDB, MySQL)  
✅ Centralized logging (ELK Stack)  
✅ Plus all existing modules (Docker, Terraform, Ansible, Monitoring, Security, Cloud)

This comprehensive coverage prepares you for DevOps/SRE/Platform Engineering roles at any scale.

---

## Quick Start

Each new module has:
- Detailed README with architecture explanations
- Docker Compose setups for local development
- Kubernetes deployment examples
- Monitoring and security best practices
- Integration examples with other modules

Start with module 13 (Kubernetes) as it's foundational for many advanced patterns.

```bash
cd 13-kubernetes/
cat README.md  # Read the guide
cd basics/
# Follow the Quick Start instructions
```

Happy learning! 🚀
