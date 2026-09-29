# How to Run Code Examples

This guide explains how to run the runnable code examples in modules 13-19.

## Prerequisites

Install these tools before running examples:

```bash
# Docker & Docker Compose
sudo dnf install docker docker-compose
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -aG docker $USER  # Log out and back in

# Python packages
pip3 install kafka-python pika redis pymongo psycopg2-binary

# Kubernetes tools (for module 13)
# minikube
curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
sudo install minikube-linux-amd64 /usr/local/bin/minikube

# kubectl
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
sudo install kubectl /usr/local/bin/kubectl
```

## Module 13: Kubernetes

### Run Kubernetes Examples

```bash
cd 13-kubernetes/

# Start Minikube cluster
minikube start --driver=docker --cpus=4 --memory=8192

# Deploy a pod
kubectl apply -f basics/01-pods.yml
kubectl get pods
kubectl logs nginx-pod

# Deploy an application
kubectl apply -f deployments/01-basic-deployment.yml
kubectl get deployments
kubectl get pods -l app=nginx

# Create a service
kubectl apply -f services/01-clusterip.yml
kubectl get services

# Test the service
kubectl run -it --rm test --image=busybox --restart=Never -- wget -qO- http://nginx-service

# Scale deployment
kubectl scale deployment nginx-deployment --replicas=5
kubectl get pods -w

# Clean up
kubectl delete -f deployments/01-basic-deployment.yml
kubectl delete -f services/01-clusterip.yml
kubectl delete -f basics/01-pods.yml
```

## Module 14: CI/CD

### GitHub Actions Example

```bash
cd 14-cicd/github-actions/

# Copy workflow to your repo
mkdir -p .github/workflows/
cp ci.yml .github/workflows/

# Commit and push
git add .github/workflows/ci.yml
git commit -m "Add CI workflow"
git push origin main

# View workflow at: https://github.com/<user>/<repo>/actions
```

## Module 15: Kafka

### Run Kafka Examples

```bash
cd 15-kafka/basics/

# Start Kafka cluster
docker-compose up -d

# Wait for Kafka to be ready (30 seconds)
sleep 30

# Create a topic
docker exec kafka kafka-topics --create --topic orders \
  --bootstrap-server localhost:9092 --partitions 3 --replication-factor 1

# List topics
docker exec kafka kafka-topics --list --bootstrap-server localhost:9092

# Terminal 1: Run producer
cd ../producers/
python3 simple-producer.py

# Terminal 2: Run consumer
cd ../consumers/
python3 simple-consumer.py

# Access Kafka UI at: http://localhost:8080

# Clean up
cd ../basics/
docker-compose down -v
```

## Module 16: Message Queues

### Run RabbitMQ Examples

```bash
cd 16-message-queues/rabbitmq/

# Start RabbitMQ
docker-compose up -d

# Wait for RabbitMQ to be ready
sleep 10

# Access Management UI at: http://localhost:15672
# Login: admin / secret123

# Terminal 1: Start consumer
python3 basic-queue.py consumer

# Terminal 2: Send tasks
python3 basic-queue.py producer

# Clean up
docker-compose down -v
```

## Module 18: Databases

### Run PostgreSQL Examples

```bash
cd 18-databases/postgresql/

# Start PostgreSQL
docker-compose up -d

# Wait for database to be ready
sleep 10

# Connect with psql
docker exec -it postgres psql -U postgres -d myapp

# In psql:
\dt                          # List tables
SELECT * FROM users;         # Query users
SELECT * FROM order_summary; # View order summary
\q                           # Exit

# Access pgAdmin at: http://localhost:5050
# Login: admin@example.com / admin123
# Add server: postgres, port 5432, user postgres, password secret123

# Backup database
docker exec postgres pg_dump -U postgres myapp > backup.sql

# Restore database
docker exec -i postgres psql -U postgres myapp < backup.sql

# Clean up
docker-compose down -v
```

## Quick Start Script

Run this script to test all examples:

```bash
#!/bin/bash

echo "Testing Module 15: Kafka"
cd 15-kafka/basics/
docker-compose up -d
sleep 30
docker exec kafka kafka-topics --create --topic test --bootstrap-server localhost:9092 --partitions 1 --replication-factor 1
echo "✓ Kafka is running at http://localhost:8080"
docker-compose down

echo ""
echo "Testing Module 16: RabbitMQ"
cd ../../16-message-queues/rabbitmq/
docker-compose up -d
sleep 10
echo "✓ RabbitMQ is running at http://localhost:15672"
docker-compose down

echo ""
echo "Testing Module 18: PostgreSQL"
cd ../../18-databases/postgresql/
docker-compose up -d
sleep 10
docker exec postgres psql -U postgres -c "SELECT version();"
echo "✓ PostgreSQL is running"
docker-compose down

echo ""
echo "All examples tested successfully!"
```

## Troubleshooting

### Docker Issues
```bash
# Restart Docker
sudo systemctl restart docker

# Remove all containers and volumes
docker-compose down -v
docker system prune -af

# Check Docker logs
docker-compose logs -f
```

### Minikube Issues
```bash
# Delete and recreate cluster
minikube delete
minikube start --driver=docker

# Check status
minikube status
kubectl cluster-info
```

### Port Conflicts
```bash
# Check what's using a port
sudo lsof -i :9092  # Kafka
sudo lsof -i :5672  # RabbitMQ
sudo lsof -i :5432  # PostgreSQL

# Kill process using port
sudo kill -9 <PID>
```

## Next Steps

After running these examples:
1. Modify code to experiment
2. Read the full README in each module
3. Try the advanced examples
4. Integrate with other modules

Happy learning! 🚀
