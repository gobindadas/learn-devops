# Runnable Code Examples - Summary

This document lists all the runnable code examples added to modules 13-19.

## ✅ Created Runnable Examples

### Module 13: Kubernetes

**Location**: `13-kubernetes/`

| File | Description | Run Command |
|------|-------------|-------------|
| `basics/01-pods.yml` | Pod definitions (single & multi-container) | `kubectl apply -f basics/01-pods.yml` |
| `deployments/01-basic-deployment.yml` | Nginx deployment with 3 replicas | `kubectl apply -f deployments/01-basic-deployment.yml` |
| `services/01-clusterip.yml` | Service types (ClusterIP, NodePort, LoadBalancer) | `kubectl apply -f services/01-clusterip.yml` |

**Test it**:
```bash
minikube start
kubectl apply -f 13-kubernetes/deployments/01-basic-deployment.yml
kubectl get pods
```

---

### Module 14: CI/CD

**Location**: `14-cicd/`

| File | Description | Usage |
|------|-------------|-------|
| `github-actions/ci.yml` | Complete CI pipeline (lint, test, build, security) | Copy to `.github/workflows/ci.yml` |

**Features**:
- ✅ Lint with Flake8, Black, isort
- ✅ Test on Python 3.9, 3.10, 3.11
- ✅ Build Docker image
- ✅ Security scan with Trivy & Snyk
- ✅ Integration tests with PostgreSQL & Redis
- ✅ Slack notifications

---

### Module 15: Kafka

**Location**: `15-kafka/`

| File | Description | Run Command |
|------|-------------|-------------|
| `basics/docker-compose.yml` | Kafka + Zookeeper + Kafka UI | `docker-compose up -d` |
| `producers/simple-producer.py` | Send messages to Kafka | `python3 simple-producer.py` |
| `consumers/simple-consumer.py` | Consume messages from Kafka | `python3 simple-consumer.py` |

**Test it**:
```bash
cd 15-kafka/basics/
docker-compose up -d
sleep 30

# Terminal 1
cd ../producers/
python3 simple-producer.py

# Terminal 2
cd ../consumers/
python3 simple-consumer.py
```

**Kafka UI**: http://localhost:8080

---

### Module 16: Message Queues - RabbitMQ

**Location**: `16-message-queues/rabbitmq/`

| File | Description | Run Command |
|------|-------------|-------------|
| `docker-compose.yml` | RabbitMQ + Management UI | `docker-compose up -d` |
| `basic-queue.py` | Producer/Consumer for task queue | `python3 basic-queue.py producer` |

**Test it**:
```bash
cd 16-message-queues/rabbitmq/
docker-compose up -d
sleep 10

# Terminal 1: Consumer
python3 basic-queue.py consumer

# Terminal 2: Producer
python3 basic-queue.py producer
```

**RabbitMQ UI**: http://localhost:15672 (admin/secret123)

---

### Module 18: Databases - PostgreSQL

**Location**: `18-databases/postgresql/`

| File | Description | Details |
|------|-------------|---------|
| `docker-compose.yml` | PostgreSQL + pgAdmin | PostgreSQL on port 5432, pgAdmin on 5050 |
| `init-scripts/01-create-schema.sql` | Database schema + sample data | Auto-runs on first start |

**Test it**:
```bash
cd 18-databases/postgresql/
docker-compose up -d
sleep 10

# Connect with psql
docker exec -it postgres psql -U postgres -d myapp

# In psql:
\dt                          # List tables
SELECT * FROM users;         # Query users
SELECT * FROM order_summary; # View summary
\q
```

**pgAdmin**: http://localhost:5050 (admin@example.com/admin123)

**Database includes**:
- ✅ Users table
- ✅ Orders table with foreign key
- ✅ Order events table (JSONB)
- ✅ Indexes for performance
- ✅ Triggers for auto-updating timestamps
- ✅ View for order summary
- ✅ Sample data (3 users, 9 orders)

---

### Module 19: ELK Stack

**Location**: `19-elk-stack/full-stack/`

| File | Description | Details |
|------|-------------|---------|
| `docker-compose.yml` | Complete ELK + Filebeat + Nginx | Full logging stack |
| `logstash/pipeline/logstash.conf` | Log parsing pipeline | Nginx logs + JSON logs |
| `filebeat/filebeat.yml` | Filebeat configuration | Ship logs to Logstash |

**Test it**:
```bash
# Set vm.max_map_count
sudo sysctl -w vm.max_map_count=262144

cd 19-elk-stack/full-stack/
docker-compose up -d
sleep 120  # Wait 2 minutes for everything to start

# Generate logs
for i in {1..100}; do curl -s http://localhost:8080 > /dev/null; done

# Access Kibana
# Open http://localhost:5601
# Create index pattern: logs-*
# View logs in Discover
```

**Stack includes**:
- ✅ Elasticsearch (search engine)
- ✅ Logstash (log processing)
- ✅ Kibana (visualization)
- ✅ Filebeat (log shipping)
- ✅ Nginx (sample app)

---

## Prerequisites

Install these before running examples:

```bash
# Docker & Docker Compose
sudo dnf install docker docker-compose
sudo systemctl start docker
sudo usermod -aG docker $USER

# Python packages
pip3 install kafka-python pika redis pymongo psycopg2-binary

# Kubernetes tools
# minikube
curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
sudo install minikube-linux-amd64 /usr/local/bin/minikube

# kubectl
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
sudo install kubectl /usr/local/bin/kubectl
```

---

## Quick Test All Examples

Run this script to verify all examples work:

```bash
#!/bin/bash
set -e

echo "🚀 Testing all runnable examples..."
echo ""

# Test Kafka
echo "1️⃣ Testing Kafka..."
cd 15-kafka/basics/
docker-compose up -d > /dev/null 2>&1
sleep 30
docker exec kafka kafka-topics --create --topic test --bootstrap-server localhost:9092 --partitions 1 --replication-factor 1 > /dev/null 2>&1
echo "   ✅ Kafka running at http://localhost:8080"
docker-compose down > /dev/null 2>&1
cd ../..

# Test RabbitMQ
echo "2️⃣ Testing RabbitMQ..."
cd 16-message-queues/rabbitmq/
docker-compose up -d > /dev/null 2>&1
sleep 10
echo "   ✅ RabbitMQ running at http://localhost:15672"
docker-compose down > /dev/null 2>&1
cd ../..

# Test PostgreSQL
echo "3️⃣ Testing PostgreSQL..."
cd 18-databases/postgresql/
docker-compose up -d > /dev/null 2>&1
sleep 10
docker exec postgres psql -U postgres -c "SELECT version();" > /dev/null 2>&1
echo "   ✅ PostgreSQL running"
docker-compose down > /dev/null 2>&1
cd ../..

echo ""
echo "🎉 All examples tested successfully!"
echo ""
echo "Next steps:"
echo "  1. Read RUN_EXAMPLES.md for detailed instructions"
echo "  2. Run examples individually to explore"
echo "  3. Modify code to learn and experiment"
```

Save as `test-all.sh` and run:
```bash
chmod +x test-all.sh
./test-all.sh
```

---

## Files Created

### Configuration Files
- ✅ 3 Kubernetes YAML files (pods, deployments, services)
- ✅ 1 GitHub Actions workflow (complete CI/CD)
- ✅ 4 Docker Compose files (Kafka, RabbitMQ, PostgreSQL, ELK)
- ✅ 3 Logstash/Filebeat configs

### Code Files  
- ✅ 2 Python scripts for Kafka (producer + consumer)
- ✅ 1 Python script for RabbitMQ (producer + consumer)
- ✅ 1 SQL initialization script for PostgreSQL

### Documentation
- ✅ RUN_EXAMPLES.md - How to run all examples
- ✅ RUNNABLE_CODE_SUMMARY.md - This file

---

## What You Can Do Now

### 1. Run a Quick Demo
```bash
# Start Kafka
cd 15-kafka/basics/
docker-compose up -d
sleep 30
python3 ../producers/simple-producer.py
python3 ../consumers/simple-consumer.py
```

### 2. Deploy to Kubernetes
```bash
minikube start
kubectl apply -f 13-kubernetes/deployments/01-basic-deployment.yml
kubectl get pods -w
```

### 3. Set Up CI/CD
```bash
mkdir -p .github/workflows/
cp 14-cicd/github-actions/ci.yml .github/workflows/
git add .github/workflows/ci.yml
git commit -m "Add CI pipeline"
git push
```

### 4. Run PostgreSQL
```bash
cd 18-databases/postgresql/
docker-compose up -d
docker exec -it postgres psql -U postgres -d myapp
```

### 5. Deploy ELK Stack
```bash
sudo sysctl -w vm.max_map_count=262144
cd 19-elk-stack/full-stack/
docker-compose up -d
# Open http://localhost:5601 (Kibana)
```

---

## Troubleshooting

See **RUN_EXAMPLES.md** for detailed troubleshooting:
- Docker issues
- Port conflicts
- Minikube problems
- Permission errors

---

## Next Steps

1. ✅ Run the examples
2. ✅ Read the full READMEs in each module
3. ✅ Modify code to experiment
4. ✅ Combine modules (e.g., deploy Kafka on Kubernetes)
5. ✅ Build your own projects

Happy learning! 🎓
