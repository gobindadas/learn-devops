# Deployment Guide — From Scratch to Production

This guide walks you through deploying the sample application from a bare machine to a fully monitored, production-grade setup. Each phase builds on the previous one.

---

## Table of Contents

- [Phase 1: Local Machine Setup](#phase-1-local-machine-setup)
- [Phase 2: Build the Application](#phase-2-build-the-application)
- [Phase 3: Containerize the Application](#phase-3-containerize-the-application)
- [Phase 4: Multi-Service Deployment with Docker Compose](#phase-4-multi-service-deployment-with-docker-compose)
- [Phase 5: Set Up Monitoring and Observability](#phase-5-set-up-monitoring-and-observability)
- [Phase 6: Configure Reverse Proxy and TLS](#phase-6-configure-reverse-proxy-and-tls)
- [Phase 7: Infrastructure Provisioning with Terraform](#phase-7-infrastructure-provisioning-with-terraform)
- [Phase 8: Server Configuration with Ansible](#phase-8-server-configuration-with-ansible)
- [Phase 9: Security Hardening](#phase-9-security-hardening)
- [Phase 10: GitOps Deployment](#phase-10-gitops-deployment)
- [Phase 11: Deploy to AWS](#phase-11-deploy-to-aws)
- [Phase 12: Deploy to GCP](#phase-12-deploy-to-gcp)
- [Phase 13: Deploy to Azure](#phase-13-deploy-to-azure)
- [Phase 14: Production Checklist](#phase-14-production-checklist)
- [Troubleshooting](#troubleshooting)

---

## Phase 1: Local Machine Setup

### 1.1 Install Required Tools

```bash
# ---- Fedora / RHEL / CentOS ----

# Python 3 and pip
sudo dnf install -y python3 python3-pip

# Docker (using official repo)
sudo dnf install -y dnf-plugins-core
sudo dnf config-manager --add-repo https://download.docker.com/linux/fedora/docker-ce.repo
sudo dnf install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

# Start and enable Docker
sudo systemctl start docker
sudo systemctl enable docker

# Add your user to the docker group (log out and back in after this)
sudo usermod -aG docker $USER

# Terraform
sudo dnf install -y dnf-plugins-core
sudo dnf config-manager --add-repo https://rpm.releases.hashicorp.com/fedora/hashicorp.repo
sudo dnf install -y terraform

# Ansible
pip3 install --user ansible

# Trivy (container scanner)
sudo rpm -ivh https://github.com/aquasecurity/trivy/releases/latest/download/trivy_*_Linux-64bit.rpm
# Or: sudo dnf install -y trivy  (if available in your repos)
```

```bash
# ---- Ubuntu / Debian ----

# Python 3 and pip
sudo apt update
sudo apt install -y python3 python3-pip python3-venv

# Docker
sudo apt install -y ca-certificates curl gnupg
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
  https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo $VERSION_CODENAME) stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -aG docker $USER

# Terraform
sudo apt install -y gnupg software-properties-common
wget -O- https://apt.releases.hashicorp.com/gpg | \
  gpg --dearmor | sudo tee /usr/share/keyrings/hashicorp-archive-keyring.gpg > /dev/null
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
  https://apt.releases.hashicorp.com $(lsb_release -cs) main" | \
  sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update
sudo apt install -y terraform

# Ansible
pip3 install --user ansible

# Trivy
sudo apt install -y wget apt-transport-https
wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | sudo apt-key add -
echo "deb https://aquasecurity.github.io/trivy-repo/deb $(lsb_release -sc) main" | \
  sudo tee /etc/apt/sources.list.d/trivy.list
sudo apt update
sudo apt install -y trivy
```

### 1.2 Verify Installations

```bash
docker --version          # Docker version 24.x+
docker compose version    # Docker Compose version v2.x+
python3 --version         # Python 3.8+
terraform --version       # Terraform v1.5+
ansible --version         # ansible [core 2.14+]
trivy --version           # Trivy 0.50+
```

### 1.3 Clone the Project

```bash
git clone <repo-url> learn-devops
cd learn-devops
```

---

## Phase 2: Build the Application

### 2.1 Understand the Application

The sample application is a Flask REST API that manages tasks. It exposes these endpoints:

| Method | Endpoint | Description |
|--------|----------|-------------|
| `GET` | `/health` | Health check |
| `GET` | `/tasks` | List all tasks |
| `POST` | `/tasks` | Create a new task |
| `GET` | `/tasks/<id>` | Get a specific task |
| `PUT` | `/tasks/<id>` | Update a task |
| `DELETE` | `/tasks/<id>` | Delete a task |

### 2.2 Run Locally (Without Docker)

```bash
# Install Python dependencies
cd 01-docker/app
pip3 install -r requirements.txt

# Start the application
export FLASK_APP=server.py
export FLASK_ENV=development
python3 -m flask run --host=0.0.0.0 --port=5000

# Or use the run script from the project root:
cd ../..
./run.sh
```

### 2.3 Test the API

```bash
# Health check
curl http://localhost:5000/health

# Create a task
curl -X POST http://localhost:5000/tasks \
  -H "Content-Type: application/json" \
  -d '{"title": "Learn Docker", "description": "Complete module 01"}'

# List tasks
curl http://localhost:5000/tasks

# Get a specific task
curl http://localhost:5000/tasks/1

# Update a task
curl -X PUT http://localhost:5000/tasks/1 \
  -H "Content-Type: application/json" \
  -d '{"status": "completed"}'

# Delete a task
curl -X DELETE http://localhost:5000/tasks/1
```

---

## Phase 3: Containerize the Application

### 3.1 Build with the Basic Dockerfile

```bash
cd 01-docker

# Build the image
docker build -f Dockerfile.basic -t taskapi:basic .

# Run the container
docker run -d --name taskapi-basic -p 5000:5000 taskapi:basic

# Verify it's running
curl http://localhost:5000/health

# Check the image size
docker images taskapi:basic

# Stop and remove
docker stop taskapi-basic && docker rm taskapi-basic
```

### 3.2 Build with the Multi-Stage Dockerfile

```bash
# Build the production image
docker build -f Dockerfile.multistage -t taskapi:prod .

# Compare image sizes
docker images | grep taskapi

# Run with resource limits
docker run -d \
  --name taskapi-prod \
  -p 5000:5000 \
  --memory=256m \
  --cpus=0.5 \
  --restart=unless-stopped \
  taskapi:prod

# Verify health check
docker inspect --format='{{.State.Health.Status}}' taskapi-prod

# View logs
docker logs -f taskapi-prod

# Stop and remove
docker stop taskapi-prod && docker rm taskapi-prod
```

### 3.3 Build with the Distroless Dockerfile

```bash
# Build the most secure image
docker build -f Dockerfile.distroless -t taskapi:secure .

# Compare all three image sizes
docker images | grep taskapi
# You'll see: basic > prod > secure

# Run it
docker run -d --name taskapi-secure -p 5000:5000 taskapi:secure

# Stop and remove
docker stop taskapi-secure && docker rm taskapi-secure
```

### 3.4 Scan the Image for Vulnerabilities

```bash
# Scan with Trivy
trivy image taskapi:prod

# Scan with severity filter
trivy image --severity HIGH,CRITICAL taskapi:prod

# Compare vulnerability counts across image types
echo "=== Basic ===" && trivy image --severity HIGH,CRITICAL --quiet taskapi:basic
echo "=== Prod ===" && trivy image --severity HIGH,CRITICAL --quiet taskapi:prod
echo "=== Secure ===" && trivy image --severity HIGH,CRITICAL --quiet taskapi:secure
```

---

## Phase 4: Multi-Service Deployment with Docker Compose

### 4.1 Configure Environment

```bash
cd 01-docker

# Create environment file from template
cp .env.example .env

# Edit .env to set your values (use a text editor)
# At minimum, change POSTGRES_PASSWORD and SECRET_KEY
```

### 4.2 Start the Full Stack

```bash
# Start all services (Flask + PostgreSQL + Redis)
docker compose up -d --build

# Or from the project root:
cd ..
./run.sh --stack
```

### 4.3 Verify All Services

```bash
# Check container status
docker compose ps

# Check application health
curl http://localhost:5000/health

# View application logs
docker compose logs -f app

# View all service logs
docker compose logs

# Check resource usage
docker stats --no-stream
```

### 4.4 Stop the Stack

```bash
# Stop and remove containers (keep volumes)
docker compose down

# Stop and remove everything including volumes
docker compose down -v

# Or from the project root:
./run.sh --stop
```

---

## Phase 5: Set Up Monitoring and Observability

### 5.1 Start the Monitoring Stack

```bash
cd 04-monitoring

# Start the full monitoring stack
docker compose up -d

# Or from the project root:
./run.sh --monitoring
```

### 5.2 Access the Dashboards

| Service | URL | Default Credentials |
|---------|-----|-------------------|
| Prometheus | http://localhost:9090 | (none) |
| Grafana | http://localhost:3000 | admin / admin |
| Alertmanager | http://localhost:9093 | (none) |

### 5.3 Configure Grafana

1. Open http://localhost:3000 in your browser
2. Log in with `admin` / `admin` (change password when prompted)
3. The Prometheus datasource is auto-provisioned
4. Import the app dashboard:
   - Go to Dashboards > Import
   - Upload `grafana/dashboards/app-dashboard.json`
   - Select the Prometheus datasource
   - Click Import

### 5.4 Explore Prometheus

1. Open http://localhost:9090
2. Try these queries in the query box:
   ```promql
   # CPU usage per instance
   rate(node_cpu_seconds_total{mode="idle"}[5m])

   # Memory usage percentage
   (1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) * 100

   # Up/down status of all targets
   up
   ```
3. Go to Status > Targets to see which scrape targets are healthy

### 5.5 Test Alerting

```bash
# Check alert rules
curl -s http://localhost:9090/api/v1/rules | python3 -m json.tool

# Check Alertmanager status
curl -s http://localhost:9093/api/v2/status | python3 -m json.tool
```

### 5.6 View Logs with Loki

1. In Grafana, go to Explore
2. Select the Loki datasource
3. Use LogQL to query:
   ```logql
   {job="varlogs"}
   {container="taskapi"} |= "error"
   ```

---

## Phase 6: Configure Reverse Proxy and TLS

### 6.1 Generate Development TLS Certificates

```bash
cd 06-networking/nginx

# Generate self-signed certificates for development
bash ssl-setup.sh

# This creates:
#   /etc/nginx/ssl/self-signed.crt
#   /etc/nginx/ssl/self-signed.key
#   /etc/nginx/ssl/dhparam.pem
```

### 6.2 Start Nginx as Reverse Proxy

```bash
# Option 1: Run Nginx in a container
docker run -d \
  --name nginx-proxy \
  -p 80:80 \
  -p 443:443 \
  -v $(pwd)/nginx.conf:/etc/nginx/nginx.conf:ro \
  -v $(pwd)/ssl:/etc/nginx/ssl:ro \
  --network host \
  nginx:alpine

# Option 2: Install Nginx on the host
sudo dnf install -y nginx       # Fedora/RHEL
sudo cp nginx.conf /etc/nginx/nginx.conf
sudo nginx -t                    # Test configuration
sudo systemctl start nginx
sudo systemctl enable nginx
```

### 6.3 Verify the Proxy

```bash
# HTTP should redirect to HTTPS
curl -I http://localhost

# HTTPS (skip cert verification for self-signed)
curl -k https://localhost/health

# Check security headers
curl -kI https://localhost | grep -E "X-|Strict|Content-Security"
```

### 6.4 Production TLS with Let's Encrypt

```bash
# Install certbot
sudo dnf install -y certbot python3-certbot-nginx

# Obtain a certificate (replace with your domain)
sudo certbot --nginx -d yourdomain.com -d www.yourdomain.com

# Auto-renewal is configured automatically via systemd timer
sudo systemctl status certbot-renew.timer
```

---

## Phase 7: Infrastructure Provisioning with Terraform

### 7.1 Start with Local Resources (No Cloud Account Needed)

```bash
cd 02-terraform/01-basics

# Initialize Terraform
terraform init

# Preview what will be created
terraform plan

# Apply the configuration
terraform apply
# Type 'yes' when prompted

# View outputs
terraform output

# View the state
terraform show

# Clean up
terraform destroy
# Type 'yes' when prompted
```

### 7.2 Enterprise AWS Infrastructure (Reference)

> **Note:** This step requires an AWS account. It is provided as a reference for learning. Do NOT run `terraform apply` without understanding the cost implications.

```bash
cd 02-terraform/02-aws-enterprise

# Configure AWS credentials
export AWS_ACCESS_KEY_ID="your-access-key"
export AWS_SECRET_ACCESS_KEY="your-secret-key"
export AWS_DEFAULT_REGION="us-east-1"

# Or use AWS CLI
aws configure

# Initialize (will configure remote backend)
terraform init

# Use workspaces to separate environments
terraform workspace new staging
terraform workspace new production
terraform workspace select staging

# Plan with a variable file
terraform plan -var-file="environments/staging.tfvars" -out=tfplan

# Review the plan carefully
terraform show tfplan

# Apply (in production, this should go through a PR review process)
terraform apply tfplan
```

### 7.3 Using Terraform Modules

```bash
cd 02-terraform/03-modules

terraform init
terraform plan
terraform apply
```

---

## Phase 8: Server Configuration with Ansible

### 8.1 Set Up Inventory

```bash
cd 03-ansible

# Edit the inventory to match your servers
# For local testing, you can use localhost
vi inventory/hosts.yml
```

### 8.2 Test Connectivity

```bash
# Ping all hosts
ansible all -i inventory/hosts.yml -m ping

# For localhost testing
ansible localhost -m ping
```

### 8.3 Run Playbooks

```bash
# Set up web server
ansible-playbook -i inventory/hosts.yml playbooks/setup-webserver.yml

# Set up monitoring agents
ansible-playbook -i inventory/hosts.yml playbooks/setup-monitoring.yml

# Run security hardening
ansible-playbook -i inventory/hosts.yml playbooks/security-hardening.yml

# Run with specific tags
ansible-playbook -i inventory/hosts.yml playbooks/setup-webserver.yml --tags "nginx,ssl"

# Dry run (check mode)
ansible-playbook -i inventory/hosts.yml playbooks/setup-webserver.yml --check --diff
```

### 8.4 Using Ansible Vault for Secrets

```bash
# Create a vault password file (do NOT commit this)
echo "your-vault-password" > .vault-pass
chmod 600 .vault-pass

# Encrypt a variable file
ansible-vault encrypt group_vars/webservers.yml --vault-password-file .vault-pass

# Edit an encrypted file
ansible-vault edit group_vars/webservers.yml --vault-password-file .vault-pass

# Run a playbook with vault
ansible-playbook -i inventory/hosts.yml playbooks/setup-webserver.yml \
  --vault-password-file .vault-pass
```

---

## Phase 9: Security Hardening

### 9.1 Set Up Pre-Commit Hooks

```bash
cd 05-devsecops

# Install pre-commit
pip3 install pre-commit

# Install the hooks from the config
cd secret-scanning
pre-commit install

# Run against all files
pre-commit run --all-files
```

### 9.2 Scan for Secrets

```bash
# Install gitleaks
# Download from: https://github.com/gitleaks/gitleaks/releases
# Or: brew install gitleaks (macOS)

# Scan the repository
gitleaks detect --source=../../ --config=gitleaks.toml -v
```

### 9.3 Scan Containers

```bash
cd container-security

# Scan a Docker image
bash trivy-scan.sh taskapi:prod

# Scan the filesystem for misconfigurations
trivy fs --security-checks config ../../01-docker/
```

### 9.4 Set Up HashiCorp Vault (Development Mode)

```bash
cd vault

# Start Vault in development mode (NOT for production)
bash vault-setup.sh

# Vault will be available at http://127.0.0.1:8200
# The root token is printed in the output
```

### 9.5 Policy Validation with OPA

```bash
# Install OPA
# Download from: https://www.openpolicyagent.org/docs/latest/#running-opa

# Test policies against a Kubernetes manifest
opa eval --data policies/opa-policies/ --input test-pod.json "data.kubernetes.deny"
```

---

## Phase 10: GitOps Deployment

> **Prerequisites:** A running Kubernetes cluster with ArgoCD installed.

### 10.1 Install ArgoCD

```bash
# Create the namespace
kubectl create namespace argocd

# Install ArgoCD
kubectl apply -n argocd \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Wait for pods to be ready
kubectl wait --for=condition=Ready pods --all -n argocd --timeout=300s

# Get the admin password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d

# Port-forward to access the UI
kubectl port-forward svc/argocd-server -n argocd 8080:443
# Open https://localhost:8080 (username: admin)
```

### 10.2 Deploy the Application with ArgoCD

```bash
cd 07-gitops/argocd

# Create the AppProject (defines permissions and allowed sources)
kubectl apply -f project.yml

# Create the Application (tells ArgoCD what to deploy and where)
kubectl apply -f application.yml

# Check sync status
argocd app get taskapi

# Sync manually (if auto-sync is disabled)
argocd app sync taskapi
```

### 10.3 Multi-Cluster with ApplicationSet

```bash
# Apply the ApplicationSet (deploys to multiple clusters/environments)
kubectl apply -f applicationset.yml

# This automatically creates Application resources for each target
argocd app list
```

---

## Phase 11: Deploy to AWS

### 11.1 Set Up AWS CLI

```bash
# Install AWS CLI v2
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install

# Configure credentials
aws configure
# Enter: Access Key ID, Secret Access Key, Region (us-east-1), Output (json)

# Verify
aws sts get-caller-identity
```

### 11.2 Run Security Audit First

```bash
cd 10-cloud-aws/security
bash security-audit.sh
# Review the report and fix any findings before deploying
```

### 11.3 Deploy with ECR + ECS

```bash
# Create ECR repository
aws ecr create-repository --repository-name taskapi

# Authenticate Docker to ECR
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin <account-id>.dkr.ecr.us-east-1.amazonaws.com

# Build and push the production image
cd 01-docker
docker build -f Dockerfile.multistage -t taskapi:prod .
docker tag taskapi:prod <account-id>.dkr.ecr.us-east-1.amazonaws.com/taskapi:latest
docker push <account-id>.dkr.ecr.us-east-1.amazonaws.com/taskapi:latest
```

### 11.4 Deploy Lambda (Serverless Option)

```bash
cd 10-cloud-aws/serverless/lambda-example

# Install AWS SAM CLI
pip3 install aws-sam-cli

# Build the Lambda function
sam build

# Deploy (guided for first time)
sam deploy --guided
# Follow the prompts to configure stack name, region, and permissions

# Test the deployment
aws lambda invoke --function-name FileProcessor output.json
```

### 11.5 Cost Optimization Check

```bash
cd 10-cloud-aws/cost
bash cost-optimization.sh
# Review recommendations for unused resources
```

---

## Phase 12: Deploy to GCP

### 12.1 Set Up gcloud CLI

```bash
# Install gcloud SDK
curl https://sdk.cloud.google.com | bash
exec -l $SHELL

# Initialize and authenticate
gcloud init
gcloud auth login

# Set project
gcloud config set project YOUR_PROJECT_ID

# Verify
gcloud config list
```

### 12.2 Deploy to Cloud Run

```bash
cd 11-cloud-gcp/serverless/cloud-run

# Run the deployment script
bash deploy.sh

# Or step by step:

# Enable required APIs
gcloud services enable run.googleapis.com artifactregistry.googleapis.com cloudbuild.googleapis.com

# Create Artifact Registry repository
gcloud artifacts repositories create taskapi \
  --repository-format=docker \
  --location=us-central1

# Build with Cloud Build (no local Docker needed)
gcloud builds submit --tag us-central1-docker.pkg.dev/YOUR_PROJECT/taskapi/taskapi:latest

# Deploy to Cloud Run
gcloud run deploy taskapi \
  --image us-central1-docker.pkg.dev/YOUR_PROJECT/taskapi/taskapi:latest \
  --platform managed \
  --region us-central1 \
  --allow-unauthenticated \
  --memory 256Mi \
  --min-instances 0 \
  --max-instances 10

# Get the service URL
gcloud run services describe taskapi --region us-central1 --format='value(status.url)'
```

### 12.3 Run GCP Security Audit

```bash
cd 11-cloud-gcp/security
bash security-audit.sh
```

---

## Phase 13: Deploy to Azure

### 13.1 Set Up Azure CLI

```bash
# Install Azure CLI
curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash    # Ubuntu/Debian
# Or: sudo dnf install azure-cli                            # Fedora/RHEL

# Login
az login

# Set subscription
az account set --subscription "Your Subscription Name"

# Verify
az account show
```

### 13.2 Deploy to Azure Container Apps

```bash
# Create resource group
az group create --name taskapi-rg --location eastus

# Create Azure Container Registry
az acr create --resource-group taskapi-rg --name taskapiregistry --sku Basic

# Build and push image using ACR Tasks (no local Docker needed)
cd 01-docker
az acr build --registry taskapiregistry --image taskapi:latest -f Dockerfile.multistage .

# Create Container Apps environment
az containerapp env create \
  --name taskapi-env \
  --resource-group taskapi-rg \
  --location eastus

# Deploy the container app
az containerapp create \
  --name taskapi \
  --resource-group taskapi-rg \
  --environment taskapi-env \
  --image taskapiregistry.azurecr.io/taskapi:latest \
  --registry-server taskapiregistry.azurecr.io \
  --target-port 5000 \
  --ingress external \
  --min-replicas 0 \
  --max-replicas 5 \
  --cpu 0.25 \
  --memory 0.5Gi

# Get the app URL
az containerapp show --name taskapi --resource-group taskapi-rg \
  --query properties.configuration.ingress.fqdn -o tsv
```

### 13.3 Deploy Azure Functions (Serverless Option)

```bash
cd 12-cloud-azure/serverless/azure-functions
bash deploy.sh
```

### 13.4 Run Azure Security Audit

```bash
cd 12-cloud-azure/security
bash security-audit.sh
```

---

## Phase 14: Production Checklist

Before going to production, verify each item:

### Application

- [ ] Multi-stage or distroless Docker image (not basic)
- [ ] No hardcoded secrets in code or Docker image
- [ ] Health check endpoint (`/health`) responds correctly
- [ ] Graceful shutdown handling (SIGTERM)
- [ ] Resource limits set (CPU, memory)
- [ ] Application logs go to stdout/stderr (12-factor)
- [ ] Non-root user in container

### Infrastructure

- [ ] Terraform state stored remotely with locking
- [ ] All infrastructure changes go through code review
- [ ] Separate environments (dev, staging, production)
- [ ] Network segmentation (public/private subnets)
- [ ] Encryption at rest (disks, databases, S3)
- [ ] Encryption in transit (TLS everywhere)

### Security

- [ ] Pre-commit hooks for secret scanning
- [ ] Container images scanned for vulnerabilities
- [ ] No HIGH or CRITICAL CVEs in production images
- [ ] Secrets stored in Vault (not env vars or config files)
- [ ] SSH hardened (key-only auth, no root login)
- [ ] Firewall rules follow least-privilege
- [ ] OPA policies enforced in admission controller

### Monitoring

- [ ] Prometheus scraping all services
- [ ] Grafana dashboards for key metrics
- [ ] Alert rules for the four golden signals:
  - [ ] Latency (response time)
  - [ ] Traffic (request rate)
  - [ ] Errors (error rate)
  - [ ] Saturation (resource usage)
- [ ] Alert routing configured (PagerDuty for critical, Slack for warning)
- [ ] Log aggregation operational (Loki/ELK)
- [ ] Runbooks linked in alert annotations

### Deployment

- [ ] GitOps workflow (ArgoCD or Flux)
- [ ] Automated rollback on failure
- [ ] Canary or blue-green deployment strategy
- [ ] Database migration strategy defined
- [ ] Backup and restore tested
- [ ] Disaster recovery plan documented

### Cloud

- [ ] Cloud CLI configured and credentials secured
- [ ] IAM follows least-privilege (no wildcard `*` actions)
- [ ] MFA enabled for all human accounts
- [ ] Service accounts use workload identity / managed identity where possible
- [ ] Cloud security audit script passes with no critical findings
- [ ] Cost alerts configured (budget thresholds)
- [ ] Unused resources identified and cleaned up
- [ ] Multi-region or multi-AZ for high availability
- [ ] Cloud-native logging and monitoring enabled

### Operations

- [ ] On-call rotation established
- [ ] Incident response process defined
- [ ] SLIs and SLOs defined
- [ ] Error budget tracking in place
- [ ] Post-mortem process for incidents
- [ ] Capacity planning reviewed quarterly

---

## Troubleshooting

### Docker Issues

```bash
# Container won't start
docker logs <container-name>

# Port already in use
sudo lsof -i :5000
# Kill the process or use a different port

# Permission denied
# Add your user to docker group:
sudo usermod -aG docker $USER
# Then log out and back in

# Out of disk space
docker system prune -a         # Remove unused images, containers, volumes
docker volume prune            # Remove unused volumes

# Network issues between containers
docker network ls
docker network inspect <network-name>
```

### Terraform Issues

```bash
# State lock
# If terraform is stuck on a lock:
terraform force-unlock <lock-id>

# Provider version conflicts
terraform init -upgrade

# Import existing resources
terraform import <resource-type>.<name> <resource-id>

# Debug
TF_LOG=DEBUG terraform plan
```

### Ansible Issues

```bash
# SSH connection fails
ansible all -m ping -vvvv      # Verbose output

# Sudo password required
ansible-playbook playbook.yml --ask-become-pass

# Vault password error
ansible-vault decrypt file.yml --vault-password-file .vault-pass

# Dry run to see what would change
ansible-playbook playbook.yml --check --diff
```

### Monitoring Issues

```bash
# Prometheus target down
# Check: http://localhost:9090/targets
# Common causes:
#   - Target not reachable (firewall/network)
#   - Wrong port in scrape config
#   - Metrics endpoint not exposed

# Grafana datasource error
# Check: Settings > Data Sources > Prometheus > Test
# The URL should be http://prometheus:9090 (docker network name)

# Alert not firing
# Check: http://localhost:9090/alerts
# Verify the expression in the Prometheus UI first
```

### General Debugging

```bash
# Check system resources
free -h                        # Memory
df -h                          # Disk
top -bn1 | head -20            # CPU/processes

# Check running services
systemctl list-units --type=service --state=running

# Check ports in use
ss -tlnp

# Check DNS resolution
dig example.com
nslookup example.com

# Check network connectivity
curl -v http://localhost:5000/health
nc -zv hostname 5000           # TCP connectivity test
```

---

## Architecture Overview

```
                           ┌──────────────────┐
                           │   Users/Clients   │
                           └────────┬─────────┘
                                    │
                                    ▼
                         ┌────────────────────┐
                         │   Nginx (TLS/LB)   │  Port 443
                         │   Rate Limiting     │
                         │   Security Headers  │
                         └────────┬───────────┘
                                  │
                    ┌─────────────┼─────────────┐
                    ▼             ▼              ▼
             ┌──────────┐ ┌──────────┐ ┌──────────┐
             │  App #1  │ │  App #2  │ │  App #3  │
             │ (Flask)  │ │ (Flask)  │ │ (Flask)  │
             └────┬─────┘ └────┬─────┘ └────┬─────┘
                  │            │             │
         ┌───────┴────────────┴─────────────┘
         │
    ┌────┴────┐     ┌──────────┐
    │  Redis  │     │ PostgreSQL│
    │ (Cache) │     │   (DB)   │
    └─────────┘     └──────────┘

    ┌─────────────── Monitoring ───────────────┐
    │                                          │
    │  Prometheus ──► Alertmanager ──► Slack   │
    │       │                         PagerDuty│
    │       ▼                                  │
    │   Grafana (Dashboards)                   │
    │                                          │
    │  Promtail ──► Loki (Logs)                │
    └──────────────────────────────────────────┘
```

---

*This guide is part of the [learn-devops](README.md) project. For module-specific details, see each module's README.*
