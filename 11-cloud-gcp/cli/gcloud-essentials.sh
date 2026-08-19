#!/usr/bin/env bash
# =============================================================================
# gcloud CLI Essentials — Comprehensive Reference for DevOps Engineers
# =============================================================================
# All commands are commented out for safety. Uncomment and modify as needed.
# Prerequisites: Install the Google Cloud SDK (https://cloud.google.com/sdk/install)
# =============================================================================
set -euo pipefail

# Variables used throughout — set these to match your environment
PROJECT_ID="my-project-id"
REGION="us-central1"
ZONE="us-central1-a"
SERVICE_ACCOUNT_NAME="my-service-account"
SERVICE_ACCOUNT_EMAIL="${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"

# =============================================================================
# 1. CONFIGURATION — gcloud init, config, and named configurations
# =============================================================================
# GCP CLI state is driven by "configurations" — named sets of properties
# (project, region, account). You can switch between them for multi-project work.

# Interactive first-time setup — walks you through login, project, and region
# gcloud init

# Re-authenticate (opens a browser)
# gcloud auth login

# Authenticate for application-default credentials (used by client libraries)
# gcloud auth application-default login

# Show the active account
# gcloud auth list

# Revoke credentials for an account
# gcloud auth revoke user@example.com

# --- Core config properties ---

# Set the default project (all commands inherit this unless overridden with --project)
# gcloud config set project "${PROJECT_ID}"

# Set default compute region and zone
# gcloud config set compute/region "${REGION}"
# gcloud config set compute/zone "${ZONE}"

# Disable usage reporting prompts
# gcloud config set disable_usage_reporting true

# View all current config values
# gcloud config list

# View a single property
# gcloud config get-value project

# Unset a property
# gcloud config unset compute/zone

# --- Named configurations (multi-project management) ---
# Each configuration stores its own project, account, region, etc.
# Extremely useful when you work across dev / staging / production projects.

# List all configurations
# gcloud config configurations list

# Create a new configuration
# gcloud config configurations create staging

# Activate a configuration (makes it the default for all commands)
# gcloud config configurations activate staging

# Set properties inside the active configuration
# gcloud config set project my-staging-project
# gcloud config set compute/region us-east1

# Switch back to default
# gcloud config configurations activate default

# Override configuration per-command using --configuration flag
# gcloud compute instances list --configuration=staging

# Override project per-command (works with any gcloud command)
# gcloud compute instances list --project=my-other-project

# --- General CLI tips ---

# Get help on any command
# gcloud help compute instances create

# List available components
# gcloud components list

# Update all installed components
# gcloud components update

# Install a specific component (e.g., kubectl, beta, alpha)
# gcloud components install kubectl
# gcloud components install beta

# Enable an API in the current project (required before using a service)
# gcloud services enable compute.googleapis.com
# gcloud services enable container.googleapis.com
# gcloud services enable run.googleapis.com
# gcloud services enable cloudfunctions.googleapis.com
# gcloud services enable sqladmin.googleapis.com
# gcloud services enable secretmanager.googleapis.com
# gcloud services enable artifactregistry.googleapis.com
# gcloud services enable monitoring.googleapis.com
# gcloud services enable logging.googleapis.com
# gcloud services enable pubsub.googleapis.com
# gcloud services enable cloudbuild.googleapis.com

# List enabled APIs
# gcloud services list --enabled

# Format output as JSON (useful for scripting)
# gcloud compute instances list --format=json

# Format output as a table with specific columns
# gcloud compute instances list --format="table(name, zone, status, networkInterfaces[0].accessConfigs[0].natIP)"

# Filter results (server-side filtering)
# gcloud compute instances list --filter="status=RUNNING AND zone:us-central1-a"

# Quiet mode — suppress prompts
# gcloud compute instances delete my-vm --quiet


# =============================================================================
# 2. IAM — Roles, Service Accounts, Policy Bindings, Workload Identity
# =============================================================================
# GCP IAM uses a "who (member) has what access (role) on which resource" model.
# Members: user:, serviceAccount:, group:, domain:
# Roles: roles/editor, roles/viewer, roles/owner (basic); roles/compute.admin (predefined); custom

# --- Viewing IAM policies ---

# Get the IAM policy for a project (shows all bindings)
# gcloud projects get-iam-policy "${PROJECT_ID}"

# Get IAM policy in a readable format
# gcloud projects get-iam-policy "${PROJECT_ID}" --format="table(bindings.role, bindings.members)"

# --- Granting and revoking roles ---

# Grant a predefined role to a user
# gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
#   --member="user:dev@example.com" \
#   --role="roles/compute.admin"

# Grant a role to a group (preferred over individual users)
# gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
#   --member="group:devops-team@example.com" \
#   --role="roles/container.admin"

# Revoke a role
# gcloud projects remove-iam-policy-binding "${PROJECT_ID}" \
#   --member="user:dev@example.com" \
#   --role="roles/compute.admin"

# Grant a role with a condition (e.g., time-based access)
# gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
#   --member="user:contractor@example.com" \
#   --role="roles/editor" \
#   --condition="expression=request.time < timestamp('2026-12-31T00:00:00Z'),title=temporary-access"

# --- Listing and describing roles ---

# List all predefined roles
# gcloud iam roles list

# List roles filtered by service
# gcloud iam roles list --filter="name:roles/compute"

# Describe a role (see its permissions)
# gcloud iam roles describe roles/compute.admin

# List permissions available in the project
# gcloud iam list-testable-permissions //cloudresourcemanager.googleapis.com/projects/"${PROJECT_ID}"

# --- Custom roles ---

# Create a custom role from a YAML file
# gcloud iam roles create myCustomRole \
#   --project="${PROJECT_ID}" \
#   --file=custom-role.yaml

# Create a custom role inline
# gcloud iam roles create deployBot \
#   --project="${PROJECT_ID}" \
#   --title="Deploy Bot" \
#   --description="Minimal permissions for CI/CD deployments" \
#   --permissions="run.services.get,run.services.update,artifactregistry.repositories.downloadArtifacts" \
#   --stage=GA

# Update a custom role (add permissions)
# gcloud iam roles update deployBot \
#   --project="${PROJECT_ID}" \
#   --add-permissions="run.services.create"

# --- Service accounts ---

# List service accounts in the project
# gcloud iam service-accounts list

# Create a service account
# gcloud iam service-accounts create "${SERVICE_ACCOUNT_NAME}" \
#   --display-name="My Service Account" \
#   --description="Used for CI/CD pipeline deployments"

# Grant a role to a service account
# gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
#   --member="serviceAccount:${SERVICE_ACCOUNT_EMAIL}" \
#   --role="roles/run.admin"

# Grant a user permission to impersonate a service account
# gcloud iam service-accounts add-iam-policy-binding "${SERVICE_ACCOUNT_EMAIL}" \
#   --member="user:dev@example.com" \
#   --role="roles/iam.serviceAccountTokenCreator"

# Impersonate a service account for a single command
# gcloud compute instances list --impersonate-service-account="${SERVICE_ACCOUNT_EMAIL}"

# --- Service account keys (use sparingly — prefer Workload Identity) ---

# Create a key (downloaded as JSON — treat like a password!)
# gcloud iam service-accounts keys create key.json \
#   --iam-account="${SERVICE_ACCOUNT_EMAIL}"

# List keys for a service account
# gcloud iam service-accounts keys list \
#   --iam-account="${SERVICE_ACCOUNT_EMAIL}"

# Delete a key
# gcloud iam service-accounts keys delete KEY_ID \
#   --iam-account="${SERVICE_ACCOUNT_EMAIL}"

# Activate a service account using a key file (for CI environments)
# gcloud auth activate-service-account --key-file=key.json

# --- Workload Identity Federation (keyless authentication — the modern approach) ---
# Allows external identities (GitHub Actions, GitLab CI, AWS) to impersonate
# GCP service accounts without downloading keys.

# Create a Workload Identity Pool
# gcloud iam workload-identity-pools create "github-pool" \
#   --project="${PROJECT_ID}" \
#   --location="global" \
#   --display-name="GitHub Actions Pool"

# Create a provider for GitHub Actions
# gcloud iam workload-identity-pools providers create-oidc "github-provider" \
#   --project="${PROJECT_ID}" \
#   --location="global" \
#   --workload-identity-pool="github-pool" \
#   --display-name="GitHub Provider" \
#   --attribute-mapping="google.subject=assertion.sub,attribute.repository=assertion.repository" \
#   --issuer-uri="https://token.actions.githubusercontent.com"

# Bind the external identity to a service account
# gcloud iam service-accounts add-iam-policy-binding "${SERVICE_ACCOUNT_EMAIL}" \
#   --project="${PROJECT_ID}" \
#   --role="roles/iam.workloadIdentityUser" \
#   --member="principalSet://iam.googleapis.com/projects/PROJECT_NUMBER/locations/global/workloadIdentityPools/github-pool/attribute.repository/my-org/my-repo"


# =============================================================================
# 3. COMPUTE ENGINE — VMs, Disks, Images, Instance Groups, Load Balancers
# =============================================================================
# Compute Engine provides IaaS virtual machines. Use it when you need full
# OS-level control. For containers, prefer GKE or Cloud Run.

# --- Instance management ---

# List all instances in the project
# gcloud compute instances list

# Create a basic instance
# gcloud compute instances create my-vm \
#   --zone="${ZONE}" \
#   --machine-type=e2-medium \
#   --image-family=debian-12 \
#   --image-project=debian-cloud \
#   --boot-disk-size=20GB \
#   --boot-disk-type=pd-balanced \
#   --tags=http-server,https-server

# Create with a startup script
# gcloud compute instances create web-server \
#   --zone="${ZONE}" \
#   --machine-type=e2-small \
#   --image-family=debian-12 \
#   --image-project=debian-cloud \
#   --metadata-from-file=startup-script=startup.sh \
#   --scopes=cloud-platform

# Create a preemptible/spot instance (up to 91% cheaper, can be terminated anytime)
# gcloud compute instances create batch-worker \
#   --zone="${ZONE}" \
#   --machine-type=n2-standard-4 \
#   --provisioning-model=SPOT \
#   --instance-termination-action=STOP \
#   --image-family=debian-12 \
#   --image-project=debian-cloud

# SSH into an instance (uses OS Login or metadata SSH keys)
# gcloud compute ssh my-vm --zone="${ZONE}"

# SSH with port forwarding (useful for accessing internal services)
# gcloud compute ssh my-vm --zone="${ZONE}" -- -L 8080:localhost:8080

# Copy files to/from an instance
# gcloud compute scp local-file.txt my-vm:~/remote-file.txt --zone="${ZONE}"
# gcloud compute scp my-vm:~/remote-file.txt local-file.txt --zone="${ZONE}"

# Stop / start / delete an instance
# gcloud compute instances stop my-vm --zone="${ZONE}"
# gcloud compute instances start my-vm --zone="${ZONE}"
# gcloud compute instances delete my-vm --zone="${ZONE}"

# Resize (change machine type — requires stopping first)
# gcloud compute instances stop my-vm --zone="${ZONE}"
# gcloud compute instances set-machine-type my-vm \
#   --zone="${ZONE}" \
#   --machine-type=e2-standard-4
# gcloud compute instances start my-vm --zone="${ZONE}"

# Add metadata to a running instance
# gcloud compute instances add-metadata my-vm \
#   --zone="${ZONE}" \
#   --metadata=environment=production

# --- Disks and snapshots ---

# Create a persistent disk
# gcloud compute disks create data-disk \
#   --zone="${ZONE}" \
#   --size=100GB \
#   --type=pd-ssd

# Attach a disk to an instance
# gcloud compute instances attach-disk my-vm \
#   --zone="${ZONE}" \
#   --disk=data-disk

# Create a snapshot (for backups)
# gcloud compute disks snapshot data-disk \
#   --zone="${ZONE}" \
#   --snapshot-names=data-disk-snap-$(date +%Y%m%d)

# List snapshots
# gcloud compute snapshots list

# Create a disk from a snapshot (restore)
# gcloud compute disks create restored-disk \
#   --zone="${ZONE}" \
#   --source-snapshot=data-disk-snap-20260101

# --- Images ---

# Create a custom image from a disk (useful for golden images)
# gcloud compute images create my-golden-image \
#   --source-disk=my-vm \
#   --source-disk-zone="${ZONE}" \
#   --family=my-app \
#   --description="Golden image with app v2.1"

# List images in a family (latest first)
# gcloud compute images list --filter="family=my-app"

# List available public images
# gcloud compute images list --project=debian-cloud
# gcloud compute images list --project=ubuntu-os-cloud

# --- Instance templates and managed instance groups (MIGs) ---
# MIGs provide autoscaling, auto-healing, and rolling updates.

# Create an instance template
# gcloud compute instance-templates create web-template \
#   --machine-type=e2-medium \
#   --image-family=my-app \
#   --tags=http-server \
#   --metadata-from-file=startup-script=startup.sh \
#   --scopes=cloud-platform

# Create a managed instance group
# gcloud compute instance-groups managed create web-group \
#   --zone="${ZONE}" \
#   --template=web-template \
#   --size=3

# Set autoscaling on a MIG
# gcloud compute instance-groups managed set-autoscaling web-group \
#   --zone="${ZONE}" \
#   --min-num-replicas=2 \
#   --max-num-replicas=10 \
#   --target-cpu-utilization=0.7 \
#   --cool-down-period=90

# Rolling update to a new template
# gcloud compute instance-groups managed rolling-action start-update web-group \
#   --zone="${ZONE}" \
#   --version=template=web-template-v2 \
#   --max-surge=3 \
#   --max-unavailable=0

# Set named ports (required for HTTP(S) load balancer backends)
# gcloud compute instance-groups managed set-named-ports web-group \
#   --zone="${ZONE}" \
#   --named-ports=http:8080

# --- Load balancing (external HTTP(S) LB example) ---

# Create a health check
# gcloud compute health-checks create http web-health-check \
#   --port=8080 \
#   --request-path=/health \
#   --check-interval=10s \
#   --healthy-threshold=2 \
#   --unhealthy-threshold=3

# Create a backend service
# gcloud compute backend-services create web-backend \
#   --protocol=HTTP \
#   --port-name=http \
#   --health-checks=web-health-check \
#   --global

# Add the instance group as a backend
# gcloud compute backend-services add-backend web-backend \
#   --instance-group=web-group \
#   --instance-group-zone="${ZONE}" \
#   --global

# Create a URL map (routes requests to backends)
# gcloud compute url-maps create web-url-map \
#   --default-service=web-backend

# Create an HTTP(S) proxy
# gcloud compute target-http-proxies create web-proxy \
#   --url-map=web-url-map

# Create a global forwarding rule (the external IP)
# gcloud compute forwarding-rules create web-forwarding-rule \
#   --global \
#   --target-http-proxy=web-proxy \
#   --ports=80


# =============================================================================
# 4. CLOUD STORAGE — gsutil for buckets, objects, lifecycle, versioning
# =============================================================================
# Cloud Storage is GCP's object storage (equivalent to S3).
# gsutil is the dedicated CLI; gcloud storage is the newer alternative.

# --- Bucket operations ---

# Create a bucket (names are globally unique)
# gsutil mb -p "${PROJECT_ID}" -l "${REGION}" -c STANDARD gs://my-unique-bucket-name/

# Create with uniform bucket-level access (recommended over ACLs)
# gsutil mb -p "${PROJECT_ID}" -l "${REGION}" -b on gs://my-uniform-bucket/

# List buckets
# gsutil ls

# Get bucket metadata
# gsutil ls -L -b gs://my-unique-bucket-name/

# Delete a bucket (must be empty, or use -r to delete contents)
# gsutil rb gs://my-unique-bucket-name/

# --- Object operations ---

# Upload a file
# gsutil cp local-file.txt gs://my-bucket/path/to/file.txt

# Upload a directory recursively
# gsutil -m cp -r ./my-dir gs://my-bucket/my-dir/

# The -m flag enables multi-threaded uploads (much faster for many files)

# Download a file
# gsutil cp gs://my-bucket/path/to/file.txt ./local-file.txt

# List objects in a bucket
# gsutil ls gs://my-bucket/
# gsutil ls -l gs://my-bucket/path/    # with sizes and timestamps

# Move / rename an object
# gsutil mv gs://my-bucket/old-name.txt gs://my-bucket/new-name.txt

# Delete an object
# gsutil rm gs://my-bucket/path/to/file.txt

# Delete all objects matching a pattern
# gsutil rm gs://my-bucket/logs/**

# Sync a local directory to a bucket (like rsync)
# gsutil -m rsync -r -d ./local-dir gs://my-bucket/remote-dir/
# -d flag deletes remote files not present locally — be careful!

# --- Versioning ---

# Enable versioning (keeps all versions of every object)
# gsutil versioning set on gs://my-bucket/

# Check versioning status
# gsutil versioning get gs://my-bucket/

# List object versions
# gsutil ls -a gs://my-bucket/path/to/file.txt

# --- Lifecycle management ---
# Automatically delete, archive, or transition objects based on rules.

# Set a lifecycle policy from a JSON file
# gsutil lifecycle set lifecycle.json gs://my-bucket/
#
# Example lifecycle.json:
# {
#   "rule": [
#     {
#       "action": {"type": "SetStorageClass", "storageClass": "NEARLINE"},
#       "condition": {"age": 30}
#     },
#     {
#       "action": {"type": "Delete"},
#       "condition": {"age": 365}
#     },
#     {
#       "action": {"type": "Delete"},
#       "condition": {"isLive": false, "numNewerVersions": 3}
#     }
#   ]
# }

# Get current lifecycle policy
# gsutil lifecycle get gs://my-bucket/

# --- Access control ---

# Make a bucket publicly readable (use with caution!)
# gsutil iam ch allUsers:objectViewer gs://my-bucket/

# Grant a user read access
# gsutil iam ch user:reader@example.com:objectViewer gs://my-bucket/

# Remove public access
# gsutil iam ch -d allUsers:objectViewer gs://my-bucket/

# Get IAM policy for a bucket
# gsutil iam get gs://my-bucket/

# --- Signed URLs (temporary access without authentication) ---

# Generate a signed URL valid for 1 hour (requires a service account key)
# gsutil signurl -d 1h key.json gs://my-bucket/path/to/file.txt

# Using gcloud (no key file needed, uses your credentials)
# gcloud storage sign-url gs://my-bucket/path/to/file.txt --duration=1h

# --- CORS configuration ---

# Set CORS (for web apps that need direct browser uploads)
# gsutil cors set cors.json gs://my-bucket/

# --- Storage classes ---
# STANDARD     — frequent access, no minimum storage duration
# NEARLINE     — ~once/month access, 30-day minimum
# COLDLINE     — ~once/quarter access, 90-day minimum
# ARCHIVE      — ~once/year access, 365-day minimum


# =============================================================================
# 5. VPC NETWORKING — Networks, Subnets, Firewalls, NAT, Router, Peering
# =============================================================================
# GCP VPCs are global (subnets are regional). This differs from AWS where VPCs
# are regional. A single VPC can span all regions.

# --- VPC networks ---

# List networks
# gcloud compute networks list

# Create a custom-mode VPC (you define subnets manually — recommended)
# gcloud compute networks create my-vpc \
#   --subnet-mode=custom \
#   --bgp-routing-mode=regional

# Create an auto-mode VPC (one subnet per region, auto-created — fine for dev)
# gcloud compute networks create auto-vpc \
#   --subnet-mode=auto

# Delete a network
# gcloud compute networks delete my-vpc

# --- Subnets ---

# Create a subnet
# gcloud compute networks subnets create my-subnet \
#   --network=my-vpc \
#   --region="${REGION}" \
#   --range=10.0.1.0/24

# Create with secondary ranges (for GKE pods and services)
# gcloud compute networks subnets create gke-subnet \
#   --network=my-vpc \
#   --region="${REGION}" \
#   --range=10.0.0.0/24 \
#   --secondary-range=pods=10.1.0.0/16,services=10.2.0.0/20

# Enable Private Google Access (VMs without external IPs can reach Google APIs)
# gcloud compute networks subnets update my-subnet \
#   --region="${REGION}" \
#   --enable-private-ip-google-access

# Enable VPC flow logs (for network monitoring / forensics)
# gcloud compute networks subnets update my-subnet \
#   --region="${REGION}" \
#   --enable-flow-logs \
#   --logging-flow-sampling=0.5 \
#   --logging-aggregation-interval=interval-5-sec

# List subnets
# gcloud compute networks subnets list --network=my-vpc

# --- Firewall rules ---
# GCP firewalls are stateful and applied per-VPC.
# They use "target tags" or "target service accounts" to specify which VMs they apply to.

# List firewall rules
# gcloud compute firewall-rules list

# Allow HTTP traffic to instances tagged "http-server"
# gcloud compute firewall-rules create allow-http \
#   --network=my-vpc \
#   --allow=tcp:80 \
#   --target-tags=http-server \
#   --source-ranges=0.0.0.0/0 \
#   --description="Allow HTTP from anywhere"

# Allow HTTPS
# gcloud compute firewall-rules create allow-https \
#   --network=my-vpc \
#   --allow=tcp:443 \
#   --target-tags=https-server \
#   --source-ranges=0.0.0.0/0

# Allow internal communication within the VPC
# gcloud compute firewall-rules create allow-internal \
#   --network=my-vpc \
#   --allow=tcp:0-65535,udp:0-65535,icmp \
#   --source-ranges=10.0.0.0/8

# Allow SSH from a specific IP (more secure than 0.0.0.0/0)
# gcloud compute firewall-rules create allow-ssh-office \
#   --network=my-vpc \
#   --allow=tcp:22 \
#   --source-ranges=203.0.113.0/24 \
#   --target-tags=ssh-allowed

# Deny all egress to a specific range (deny rules need higher priority numbers)
# gcloud compute firewall-rules create deny-egress-example \
#   --network=my-vpc \
#   --direction=EGRESS \
#   --action=DENY \
#   --rules=all \
#   --destination-ranges=198.51.100.0/24 \
#   --priority=900

# Delete a firewall rule
# gcloud compute firewall-rules delete allow-http

# --- Static external IPs ---

# Reserve a static external IP
# gcloud compute addresses create my-static-ip \
#   --region="${REGION}"

# Reserve a global static IP (for global load balancers)
# gcloud compute addresses create my-global-ip --global

# List reserved addresses
# gcloud compute addresses list

# --- Cloud NAT (allows private VMs to reach the internet) ---

# Create a Cloud Router (required for Cloud NAT)
# gcloud compute routers create my-router \
#   --network=my-vpc \
#   --region="${REGION}"

# Create a Cloud NAT gateway
# gcloud compute routers nats create my-nat \
#   --router=my-router \
#   --region="${REGION}" \
#   --auto-allocate-nat-external-ips \
#   --nat-all-subnet-ip-ranges

# --- VPC peering ---
# Connects two VPCs so they can communicate using private IPs.
# Both sides must create a peering connection.

# Create VPC peering (from vpc-a to vpc-b)
# gcloud compute networks peerings create peer-a-to-b \
#   --network=vpc-a \
#   --peer-network=vpc-b \
#   --peer-project=other-project-id

# List peerings
# gcloud compute networks peerings list --network=my-vpc


# =============================================================================
# 6. CLOUD SQL — Managed relational databases (MySQL, PostgreSQL, SQL Server)
# =============================================================================

# --- Instance management ---

# Create a PostgreSQL instance
# gcloud sql instances create my-pg-instance \
#   --database-version=POSTGRES_15 \
#   --tier=db-custom-2-8192 \
#   --region="${REGION}" \
#   --availability-type=REGIONAL \
#   --storage-size=50GB \
#   --storage-type=SSD \
#   --storage-auto-increase \
#   --backup-start-time=02:00 \
#   --enable-point-in-time-recovery \
#   --database-flags=log_connections=on,log_disconnections=on \
#   --root-password=CHANGE_ME

# Create a MySQL instance
# gcloud sql instances create my-mysql-instance \
#   --database-version=MYSQL_8_0 \
#   --tier=db-n1-standard-2 \
#   --region="${REGION}"

# List instances
# gcloud sql instances list

# Describe an instance (detailed config)
# gcloud sql instances describe my-pg-instance

# Restart an instance
# gcloud sql instances restart my-pg-instance

# Delete an instance
# gcloud sql instances delete my-pg-instance

# --- Databases and users ---

# Create a database
# gcloud sql databases create mydb --instance=my-pg-instance

# List databases
# gcloud sql databases list --instance=my-pg-instance

# Create a user
# gcloud sql users create appuser \
#   --instance=my-pg-instance \
#   --password=SECRET_PASSWORD

# --- Backups ---

# Create an on-demand backup
# gcloud sql backups create --instance=my-pg-instance

# List backups
# gcloud sql backups list --instance=my-pg-instance

# Restore from a backup
# gcloud sql backups restore BACKUP_ID --restore-instance=my-pg-instance

# --- Read replicas ---

# Create a read replica
# gcloud sql instances create my-pg-replica \
#   --master-instance-name=my-pg-instance \
#   --region="${REGION}" \
#   --tier=db-custom-2-8192

# Promote a replica to standalone (during failover or migration)
# gcloud sql instances promote-replica my-pg-replica

# --- Connecting ---

# Connect using Cloud SQL Auth Proxy (recommended for production)
# First, download the proxy: https://cloud.google.com/sql/docs/postgres/connect-auth-proxy
# cloud-sql-proxy "${PROJECT_ID}:${REGION}:my-pg-instance"

# Connect directly using gcloud (for quick admin tasks)
# gcloud sql connect my-pg-instance --user=postgres

# Authorize a network to connect (for external access — use Auth Proxy instead if possible)
# gcloud sql instances patch my-pg-instance \
#   --authorized-networks=203.0.113.0/24

# --- Maintenance and flags ---

# Set a maintenance window
# gcloud sql instances patch my-pg-instance \
#   --maintenance-window-day=SUN \
#   --maintenance-window-hour=3

# Set database flags
# gcloud sql instances patch my-pg-instance \
#   --database-flags=max_connections=200,shared_buffers=512MB


# =============================================================================
# 7. GKE — Google Kubernetes Engine
# =============================================================================
# GKE is managed Kubernetes. If you already know k8s, GKE adds:
# - Autopilot mode (Google manages nodes, you only define workloads)
# - Workload Identity (pod-level GCP IAM without service account keys)
# - Managed control plane, node auto-repair, auto-upgrade

# --- Cluster creation ---

# Create a standard cluster (you manage node pools)
# gcloud container clusters create my-cluster \
#   --zone="${ZONE}" \
#   --num-nodes=3 \
#   --machine-type=e2-standard-4 \
#   --disk-size=50GB \
#   --enable-ip-alias \
#   --network=my-vpc \
#   --subnetwork=gke-subnet \
#   --cluster-secondary-range-name=pods \
#   --services-secondary-range-name=services \
#   --enable-autorepair \
#   --enable-autoupgrade \
#   --workload-pool="${PROJECT_ID}.svc.id.goog" \
#   --release-channel=regular

# Create an Autopilot cluster (Google manages nodes — simpler, pay per pod)
# gcloud container clusters create-auto my-autopilot-cluster \
#   --region="${REGION}" \
#   --network=my-vpc \
#   --subnetwork=gke-subnet

# Create a private cluster (nodes have no public IPs)
# gcloud container clusters create private-cluster \
#   --zone="${ZONE}" \
#   --enable-private-nodes \
#   --enable-private-endpoint \
#   --master-ipv4-cidr=172.16.0.0/28 \
#   --enable-ip-alias \
#   --num-nodes=3

# List clusters
# gcloud container clusters list

# Get credentials (configures kubectl context)
# gcloud container clusters get-credentials my-cluster --zone="${ZONE}"

# Describe a cluster
# gcloud container clusters describe my-cluster --zone="${ZONE}"

# Delete a cluster
# gcloud container clusters delete my-cluster --zone="${ZONE}"

# --- Node pools ---

# Add a node pool (e.g., for GPU workloads or different machine types)
# gcloud container node-pools create gpu-pool \
#   --cluster=my-cluster \
#   --zone="${ZONE}" \
#   --machine-type=n1-standard-4 \
#   --accelerator=type=nvidia-tesla-t4,count=1 \
#   --num-nodes=1 \
#   --enable-autoscaling \
#   --min-nodes=0 \
#   --max-nodes=5

# List node pools
# gcloud container node-pools list --cluster=my-cluster --zone="${ZONE}"

# Resize a node pool
# gcloud container clusters resize my-cluster \
#   --zone="${ZONE}" \
#   --node-pool=default-pool \
#   --num-nodes=5

# Enable autoscaling on an existing pool
# gcloud container clusters update my-cluster \
#   --zone="${ZONE}" \
#   --enable-autoscaling \
#   --node-pool=default-pool \
#   --min-nodes=1 \
#   --max-nodes=10

# --- Workload Identity (the secure way for pods to access GCP services) ---
# Binds a Kubernetes service account to a GCP service account.
# Pods using the k8s SA automatically get the GCP SA's permissions — no keys needed.

# 1. Create a GCP service account
# gcloud iam service-accounts create gke-app-sa \
#   --display-name="GKE App Service Account"

# 2. Grant it the roles it needs
# gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
#   --member="serviceAccount:gke-app-sa@${PROJECT_ID}.iam.gserviceaccount.com" \
#   --role="roles/storage.objectViewer"

# 3. Bind the k8s SA to the GCP SA
# gcloud iam service-accounts add-iam-policy-binding \
#   gke-app-sa@${PROJECT_ID}.iam.gserviceaccount.com \
#   --role="roles/iam.workloadIdentityUser" \
#   --member="serviceAccount:${PROJECT_ID}.svc.id.goog[my-namespace/my-k8s-sa]"

# 4. Annotate the Kubernetes service account (via kubectl)
# kubectl annotate serviceaccount my-k8s-sa \
#   --namespace=my-namespace \
#   iam.gke.io/gcp-service-account=gke-app-sa@${PROJECT_ID}.iam.gserviceaccount.com

# --- Cluster maintenance ---

# Upgrade the control plane
# gcloud container clusters upgrade my-cluster \
#   --zone="${ZONE}" \
#   --master

# Upgrade node pools
# gcloud container clusters upgrade my-cluster \
#   --zone="${ZONE}" \
#   --node-pool=default-pool


# =============================================================================
# 8. CLOUD RUN — Serverless containers
# =============================================================================
# Cloud Run runs stateless containers on demand. No cluster management.
# Scales to zero (you pay nothing when idle). Scales up automatically.

# Deploy from a container image
# gcloud run deploy my-service \
#   --image="${REGION}-docker.pkg.dev/${PROJECT_ID}/my-repo/my-app:latest" \
#   --region="${REGION}" \
#   --platform=managed \
#   --port=8080 \
#   --memory=512Mi \
#   --cpu=1 \
#   --min-instances=0 \
#   --max-instances=100 \
#   --concurrency=80 \
#   --timeout=300 \
#   --set-env-vars="ENV=production,LOG_LEVEL=info" \
#   --service-account="${SERVICE_ACCOUNT_EMAIL}" \
#   --allow-unauthenticated

# Deploy from source code (Cloud Build builds the container for you)
# gcloud run deploy my-service \
#   --source=. \
#   --region="${REGION}"

# List services
# gcloud run services list --region="${REGION}"

# Describe a service
# gcloud run services describe my-service --region="${REGION}"

# Get the service URL
# gcloud run services describe my-service --region="${REGION}" --format="value(status.url)"

# --- Revisions and traffic splitting ---
# Every deployment creates a new revision. You can split traffic between revisions
# for canary deployments or gradual rollouts.

# List revisions
# gcloud run revisions list --service=my-service --region="${REGION}"

# Send 90% to current, 10% to new (canary)
# gcloud run services update-traffic my-service \
#   --region="${REGION}" \
#   --to-revisions=my-service-00001-abc=90,my-service-00002-def=10

# Route all traffic to the latest revision
# gcloud run services update-traffic my-service \
#   --region="${REGION}" \
#   --to-latest

# Tag a revision for testing (gets its own URL without affecting production traffic)
# gcloud run services update-traffic my-service \
#   --region="${REGION}" \
#   --to-tags=canary=my-service-00002-def

# --- Custom domains ---

# Map a custom domain
# gcloud run domain-mappings create \
#   --service=my-service \
#   --domain=app.example.com \
#   --region="${REGION}"

# List domain mappings
# gcloud run domain-mappings list --region="${REGION}"

# --- IAM (public vs private access) ---

# Make a service publicly accessible (no authentication required)
# gcloud run services add-iam-policy-binding my-service \
#   --region="${REGION}" \
#   --member="allUsers" \
#   --role="roles/run.invoker"

# Restrict to authenticated users only
# gcloud run services remove-iam-policy-binding my-service \
#   --region="${REGION}" \
#   --member="allUsers" \
#   --role="roles/run.invoker"

# Allow a specific service account to invoke
# gcloud run services add-iam-policy-binding my-service \
#   --region="${REGION}" \
#   --member="serviceAccount:caller@${PROJECT_ID}.iam.gserviceaccount.com" \
#   --role="roles/run.invoker"

# View logs
# gcloud run services logs read my-service --region="${REGION}" --limit=50


# =============================================================================
# 9. CLOUD FUNCTIONS — Event-driven serverless functions
# =============================================================================
# Cloud Functions run single-purpose code in response to events.
# Use for lightweight event handlers; use Cloud Run for full apps.

# Deploy an HTTP-triggered function (2nd gen — recommended)
# gcloud functions deploy my-function \
#   --gen2 \
#   --runtime=python312 \
#   --region="${REGION}" \
#   --source=. \
#   --entry-point=hello_http \
#   --trigger-http \
#   --allow-unauthenticated \
#   --memory=256Mi \
#   --timeout=60s

# Deploy a Pub/Sub-triggered function
# gcloud functions deploy process-message \
#   --gen2 \
#   --runtime=python312 \
#   --region="${REGION}" \
#   --source=. \
#   --entry-point=process_pubsub \
#   --trigger-topic=my-topic \
#   --memory=512Mi

# Deploy a Cloud Storage-triggered function
# gcloud functions deploy process-upload \
#   --gen2 \
#   --runtime=nodejs20 \
#   --region="${REGION}" \
#   --source=. \
#   --entry-point=processUpload \
#   --trigger-event-filters="type=google.cloud.storage.object.v1.finalized" \
#   --trigger-event-filters="bucket=my-bucket"

# Deploy with environment variables and secrets
# gcloud functions deploy my-function \
#   --gen2 \
#   --runtime=python312 \
#   --region="${REGION}" \
#   --source=. \
#   --entry-point=main \
#   --trigger-http \
#   --set-env-vars="ENV=prod" \
#   --set-secrets="API_KEY=my-secret:latest"

# List functions
# gcloud functions list --region="${REGION}"

# Describe a function
# gcloud functions describe my-function --region="${REGION}" --gen2

# Call a function directly (for testing)
# gcloud functions call my-function \
#   --region="${REGION}" \
#   --gen2 \
#   --data='{"message": "hello"}'

# View function logs
# gcloud functions logs read my-function --region="${REGION}" --gen2 --limit=50

# Delete a function
# gcloud functions delete my-function --region="${REGION}" --gen2


# =============================================================================
# 10. PUB/SUB — Asynchronous messaging
# =============================================================================
# Pub/Sub is a fully managed messaging service for event-driven architectures.
# Publishers send messages to topics; subscribers receive from subscriptions.

# --- Topics ---

# Create a topic
# gcloud pubsub topics create my-topic

# Create a topic with a schema (enforces message format)
# gcloud pubsub topics create my-typed-topic \
#   --schema=my-schema \
#   --message-encoding=JSON

# List topics
# gcloud pubsub topics list

# Delete a topic
# gcloud pubsub topics delete my-topic

# Publish a message
# gcloud pubsub topics publish my-topic --message="Hello, Pub/Sub!"

# Publish with attributes (metadata key-value pairs)
# gcloud pubsub topics publish my-topic \
#   --message='{"event": "user_signup"}' \
#   --attribute=source=web,priority=high

# --- Subscriptions ---

# Create a pull subscription (your app polls for messages)
# gcloud pubsub subscriptions create my-sub \
#   --topic=my-topic \
#   --ack-deadline=60 \
#   --message-retention-duration=7d

# Create a push subscription (Pub/Sub POSTs messages to your endpoint)
# gcloud pubsub subscriptions create my-push-sub \
#   --topic=my-topic \
#   --push-endpoint=https://my-service-xyz.run.app/pubsub \
#   --push-auth-service-account="${SERVICE_ACCOUNT_EMAIL}"

# Create a dead-letter subscription (for failed messages)
# gcloud pubsub subscriptions create my-sub \
#   --topic=my-topic \
#   --dead-letter-topic=dead-letter-topic \
#   --max-delivery-attempts=5

# List subscriptions
# gcloud pubsub subscriptions list

# Pull messages (for testing — your app should use client libraries)
# gcloud pubsub subscriptions pull my-sub --limit=10 --auto-ack

# Seek to a timestamp (replay messages from a point in time)
# gcloud pubsub subscriptions seek my-sub --time="2026-01-01T00:00:00Z"

# Delete a subscription
# gcloud pubsub subscriptions delete my-sub


# =============================================================================
# 11. CLOUD MONITORING — Metrics, Alerting, Uptime Checks
# =============================================================================
# Cloud Monitoring (formerly Stackdriver) collects metrics, creates dashboards,
# and sends alerts. Most GCP services emit metrics automatically.

# --- Metrics ---

# List available metric types for a resource
# gcloud monitoring metrics list --filter="metric.type:compute.googleapis.com"

# Query time series data (last 10 minutes of CPU utilization)
# gcloud monitoring time-series list \
#   --filter='metric.type="compute.googleapis.com/instance/cpu/utilization"' \
#   --interval-start-time="$(date -u -d '10 minutes ago' +%Y-%m-%dT%H:%M:%SZ)" \
#   --format=json

# --- Alerting policies ---

# List alerting policies
# gcloud monitoring policies list

# Create an alerting policy from a JSON file
# gcloud monitoring policies create --policy-from-file=alert-policy.json
#
# Example alert-policy.json for high CPU:
# {
#   "displayName": "High CPU Utilization",
#   "conditions": [{
#     "displayName": "CPU > 80%",
#     "conditionThreshold": {
#       "filter": "resource.type = \"gce_instance\" AND metric.type = \"compute.googleapis.com/instance/cpu/utilization\"",
#       "comparison": "COMPARISON_GT",
#       "thresholdValue": 0.8,
#       "duration": "300s",
#       "aggregations": [{
#         "alignmentPeriod": "60s",
#         "perSeriesAligner": "ALIGN_MEAN"
#       }]
#     }
#   }],
#   "notificationChannels": ["projects/PROJECT_ID/notificationChannels/CHANNEL_ID"],
#   "combiner": "OR"
# }

# Describe a policy
# gcloud monitoring policies describe POLICY_ID

# Delete a policy
# gcloud monitoring policies delete POLICY_ID

# --- Notification channels ---

# List notification channels (email, Slack, PagerDuty, etc.)
# gcloud monitoring channels list

# Create an email notification channel
# gcloud monitoring channels create \
#   --type=email \
#   --display-name="DevOps Team Email" \
#   --channel-labels=email_address=devops@example.com

# --- Uptime checks ---

# List uptime checks
# gcloud monitoring uptime list-configs

# Create an uptime check
# gcloud monitoring uptime create my-uptime-check \
#   --display-name="My Service Health Check" \
#   --resource-type=uptime-url \
#   --hostname=my-service.example.com \
#   --path=/health \
#   --protocol=HTTPS \
#   --period=300 \
#   --timeout=10

# Delete an uptime check
# gcloud monitoring uptime delete my-uptime-check


# =============================================================================
# 12. CLOUD LOGGING — Read logs, Sinks, Exclusions
# =============================================================================
# Cloud Logging (formerly Stackdriver Logging) ingests logs from all GCP services.
# Logs can be filtered, exported, and used for alerting.

# --- Reading logs ---

# Read recent logs for a project
# gcloud logging read "resource.type=gce_instance" --limit=20 --format=json

# Read Cloud Run logs
# gcloud logging read 'resource.type="cloud_run_revision" AND resource.labels.service_name="my-service"' \
#   --limit=50

# Read GKE container logs
# gcloud logging read 'resource.type="k8s_container" AND resource.labels.cluster_name="my-cluster"' \
#   --limit=50

# Read logs with a time range
# gcloud logging read 'severity>=ERROR' \
#   --freshness=1h \
#   --limit=100

# Read logs and format as a table
# gcloud logging read 'severity>=WARNING' \
#   --limit=20 \
#   --format="table(timestamp, severity, textPayload)"

# --- Log sinks (export logs to external destinations) ---
# Sinks route log entries to Cloud Storage, BigQuery, or Pub/Sub.

# Create a sink to Cloud Storage (for long-term archival)
# gcloud logging sinks create storage-sink \
#   storage.googleapis.com/my-log-bucket \
#   --log-filter='resource.type="gce_instance" AND severity>=WARNING'

# Create a sink to BigQuery (for analytics)
# gcloud logging sinks create bq-sink \
#   bigquery.googleapis.com/projects/${PROJECT_ID}/datasets/logs \
#   --log-filter='resource.type="cloud_run_revision"'

# Create a sink to Pub/Sub (for real-time processing)
# gcloud logging sinks create pubsub-sink \
#   pubsub.googleapis.com/projects/${PROJECT_ID}/topics/log-events \
#   --log-filter='severity>=ERROR'

# List sinks
# gcloud logging sinks list

# After creating a sink, grant the sink's service account write access to the destination.
# The sink's writer identity is shown in the output of the create command.

# --- Log exclusions (reduce log ingestion costs) ---

# Exclude verbose debug logs
# gcloud logging sinks update _Default \
#   --add-exclusion=name=exclude-debug,filter='severity=DEBUG'

# Exclude health check noise
# gcloud logging sinks update _Default \
#   --add-exclusion=name=exclude-health-checks,filter='httpRequest.requestUrl="/health"'

# List exclusions
# gcloud logging sinks describe _Default

# --- Log-based metrics ---

# Create a metric that counts error occurrences
# gcloud logging metrics create error-count \
#   --description="Count of error log entries" \
#   --log-filter='severity>=ERROR'

# List log-based metrics
# gcloud logging metrics list


# =============================================================================
# 13. SECRET MANAGER — Manage application secrets
# =============================================================================
# Secret Manager stores API keys, passwords, certificates, and other sensitive data.
# Much better than environment variables or config files for secrets.

# --- Creating and managing secrets ---

# Create a secret
# echo -n "my-super-secret-value" | gcloud secrets create my-secret \
#   --data-file=- \
#   --replication-policy=automatic

# Create from a file
# gcloud secrets create tls-cert \
#   --data-file=./cert.pem \
#   --replication-policy=automatic

# Create with user-managed replication (specific regions)
# gcloud secrets create regional-secret \
#   --data-file=- \
#   --replication-policy=user-managed \
#   --locations="${REGION},us-east1" <<< "my-secret-value"

# List secrets
# gcloud secrets list

# --- Versions ---
# Secrets are versioned. Adding a new value creates a new version.

# Add a new version (rotate the secret)
# echo -n "new-secret-value" | gcloud secrets versions add my-secret --data-file=-

# Access the latest version
# gcloud secrets versions access latest --secret=my-secret

# Access a specific version
# gcloud secrets versions access 2 --secret=my-secret

# List versions
# gcloud secrets versions list my-secret

# Disable a version (can be re-enabled)
# gcloud secrets versions disable 1 --secret=my-secret

# Destroy a version (irreversible!)
# gcloud secrets versions destroy 1 --secret=my-secret

# --- IAM for secrets ---

# Grant a service account access to read a secret
# gcloud secrets add-iam-policy-binding my-secret \
#   --member="serviceAccount:${SERVICE_ACCOUNT_EMAIL}" \
#   --role="roles/secretmanager.secretAccessor"

# View who can access a secret
# gcloud secrets get-iam-policy my-secret

# --- Using secrets in Cloud Run / Cloud Functions ---
# Mount as environment variable: --set-secrets="ENV_VAR=secret-name:version"
# Mount as file: --set-secrets="/mount/path=secret-name:version"

# Delete a secret (all versions)
# gcloud secrets delete my-secret


# =============================================================================
# 14. ARTIFACT REGISTRY — Container and package repository
# =============================================================================
# Artifact Registry replaces Container Registry (gcr.io).
# Supports Docker images, npm, Maven, Python, Go, and more.

# --- Repository management ---

# Create a Docker repository
# gcloud artifacts repositories create my-repo \
#   --repository-format=docker \
#   --location="${REGION}" \
#   --description="Production container images"

# Create a Python repository
# gcloud artifacts repositories create python-packages \
#   --repository-format=python \
#   --location="${REGION}"

# Create an npm repository
# gcloud artifacts repositories create npm-packages \
#   --repository-format=npm \
#   --location="${REGION}"

# List repositories
# gcloud artifacts repositories list --location="${REGION}"

# Delete a repository
# gcloud artifacts repositories delete my-repo --location="${REGION}"

# --- Docker operations ---

# Configure Docker to authenticate with Artifact Registry
# gcloud auth configure-docker "${REGION}-docker.pkg.dev"

# Tag a local image for Artifact Registry
# docker tag my-app:latest "${REGION}-docker.pkg.dev/${PROJECT_ID}/my-repo/my-app:v1.0"

# Push an image
# docker push "${REGION}-docker.pkg.dev/${PROJECT_ID}/my-repo/my-app:v1.0"

# Pull an image
# docker pull "${REGION}-docker.pkg.dev/${PROJECT_ID}/my-repo/my-app:v1.0"

# List images in a repository
# gcloud artifacts docker images list "${REGION}-docker.pkg.dev/${PROJECT_ID}/my-repo"

# List tags for an image
# gcloud artifacts docker tags list "${REGION}-docker.pkg.dev/${PROJECT_ID}/my-repo/my-app"

# Delete an image
# gcloud artifacts docker images delete \
#   "${REGION}-docker.pkg.dev/${PROJECT_ID}/my-repo/my-app:v1.0"

# --- Cleanup policies ---

# Delete images older than 30 days (keep storage costs down)
# gcloud artifacts repositories set-cleanup-policies my-repo \
#   --location="${REGION}" \
#   --policy=cleanup-policy.json
#
# Example cleanup-policy.json:
# {
#   "cleanupPolicies": {
#     "delete-old-images": {
#       "action": "DELETE",
#       "condition": {
#         "olderThan": "2592000s"
#       }
#     },
#     "keep-minimum-versions": {
#       "action": "KEEP",
#       "mostRecentVersions": {
#         "keepCount": 5
#       }
#     }
#   }
# }

# --- Vulnerability scanning ---

# Artifact Registry can automatically scan images for vulnerabilities
# when Container Analysis API is enabled.

# Enable vulnerability scanning
# gcloud services enable containeranalysis.googleapis.com
# gcloud services enable containerscanning.googleapis.com

# List vulnerabilities found in an image
# gcloud artifacts docker images list "${REGION}-docker.pkg.dev/${PROJECT_ID}/my-repo" \
#   --show-occurrences \
#   --occurrence-filter="kind=VULNERABILITY"


# =============================================================================
# Quick reference: Common patterns
# =============================================================================

# --- Get the current project number (needed for some APIs) ---
# gcloud projects describe "${PROJECT_ID}" --format="value(projectNumber)"

# --- Enable common APIs in one go ---
# gcloud services enable \
#   compute.googleapis.com \
#   container.googleapis.com \
#   run.googleapis.com \
#   cloudfunctions.googleapis.com \
#   sqladmin.googleapis.com \
#   secretmanager.googleapis.com \
#   artifactregistry.googleapis.com \
#   monitoring.googleapis.com \
#   logging.googleapis.com \
#   pubsub.googleapis.com \
#   cloudbuild.googleapis.com \
#   cloudresourcemanager.googleapis.com

# --- Export all IAM bindings for auditing ---
# gcloud projects get-iam-policy "${PROJECT_ID}" --format=json > iam-policy.json

# --- List all resources in a project (requires Cloud Asset API) ---
# gcloud asset search-all-resources --scope="projects/${PROJECT_ID}"

# --- Estimate costs with billing export ---
# gcloud billing accounts list
# gcloud billing projects describe "${PROJECT_ID}"
