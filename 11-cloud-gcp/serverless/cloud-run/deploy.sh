#!/usr/bin/env bash
# =============================================================================
# Cloud Run Deployment Script
# =============================================================================
# Covers the full lifecycle: build, push, deploy, traffic management, rollback.
#
# Usage:
#   export PROJECT_ID="my-project"
#   export REGION="us-central1"
#   bash deploy.sh
#
# All commands are commented out for safety. Uncomment as needed.
# =============================================================================
set -euo pipefail

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
PROJECT_ID="${PROJECT_ID:?Set PROJECT_ID}"
REGION="${REGION:-us-central1}"
SERVICE_NAME="learn-devops-app"
REPO_NAME="cloud-run-images"
IMAGE_NAME="${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPO_NAME}/${SERVICE_NAME}"
TAG="${TAG:-$(date +%Y%m%d-%H%M%S)}"

echo "=== Cloud Run Deployment ==="
echo "Project:  ${PROJECT_ID}"
echo "Region:   ${REGION}"
echo "Service:  ${SERVICE_NAME}"
echo "Image:    ${IMAGE_NAME}:${TAG}"
echo ""

# ---------------------------------------------------------------------------
# 1. Create Artifact Registry repository (one-time setup)
# ---------------------------------------------------------------------------
# Artifact Registry replaces Container Registry (gcr.io is deprecated).
# Use docker format for container images.

# gcloud artifacts repositories create "${REPO_NAME}" \
#     --repository-format=docker \
#     --location="${REGION}" \
#     --description="Cloud Run container images" \
#     --project="${PROJECT_ID}"

# Configure Docker to authenticate with Artifact Registry
# gcloud auth configure-docker "${REGION}-docker.pkg.dev" --quiet

# ---------------------------------------------------------------------------
# 2. Build with Cloud Build
# ---------------------------------------------------------------------------
# Cloud Build runs the Dockerfile remotely -- no local Docker needed.
# The build runs in GCP, so it has fast network to push to Artifact Registry.
#
# Alternatives:
#   - docker build + docker push (local build)
#   - gcloud run deploy --source . (source-based deploy, builds via Buildpacks)

# Option A: Cloud Build (recommended for CI/CD)
# gcloud builds submit \
#     --tag "${IMAGE_NAME}:${TAG}" \
#     --project="${PROJECT_ID}" \
#     --timeout=600s

# Option B: Local Docker build and push
# docker build -t "${IMAGE_NAME}:${TAG}" .
# docker push "${IMAGE_NAME}:${TAG}"

# Option C: Source-based deploy (no Dockerfile needed -- uses Buildpacks)
# gcloud run deploy "${SERVICE_NAME}" \
#     --source . \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}"

# ---------------------------------------------------------------------------
# 3. Deploy to Cloud Run
# ---------------------------------------------------------------------------
# Key flags:
#   --concurrency     Max concurrent requests per instance (default 80, max 1000)
#   --min-instances   Keep instances warm to reduce cold starts (costs more)
#   --max-instances   Cap scaling to control costs and downstream pressure
#   --memory          RAM per instance (128Mi to 32Gi)
#   --cpu             vCPUs per instance (1, 2, 4, 8)
#   --timeout         Request timeout in seconds (max 3600)
#   --no-traffic      Deploy without routing traffic (for canary/blue-green)
#   --port            Override the PORT env var (default 8080)

# gcloud run deploy "${SERVICE_NAME}" \
#     --image="${IMAGE_NAME}:${TAG}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --platform=managed \
#     --port=8080 \
#     --concurrency=80 \
#     --min-instances=0 \
#     --max-instances=10 \
#     --memory=512Mi \
#     --cpu=1 \
#     --timeout=300 \
#     --set-env-vars="ENV=production" \
#     --service-account="${SERVICE_NAME}-sa@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --no-traffic

# ---------------------------------------------------------------------------
# 4. Traffic Management (Canary / Blue-Green)
# ---------------------------------------------------------------------------
# Cloud Run supports splitting traffic across revisions. This enables
# gradual rollouts without external load balancers or service mesh.

# Tag the new revision for easy reference
# gcloud run services update-traffic "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --set-tags="canary=LATEST"

# Canary: send 10% of traffic to the new revision
# gcloud run services update-traffic "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --to-tags="canary=10"

# Promote: send 100% of traffic to the canary revision
# gcloud run services update-traffic "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --to-tags="canary=100"

# Blue-Green: deploy with --no-traffic, test via tag URL, then switch all traffic
# The tag URL is: https://canary---SERVICE_NAME-HASH-REGION.a.run.app
# When satisfied:
# gcloud run services update-traffic "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --to-latest

# Split traffic between specific revisions (e.g., 70/30)
# gcloud run services update-traffic "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --to-revisions="${SERVICE_NAME}-v1=70,${SERVICE_NAME}-v2=30"

# ---------------------------------------------------------------------------
# 5. Rollback
# ---------------------------------------------------------------------------
# Rollback by routing all traffic to the previous stable revision.

# List revisions to find the previous one
# gcloud run revisions list \
#     --service="${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --sort-by="~metadata.creationTimestamp" \
#     --limit=5

# Route 100% traffic to a specific (previous) revision
# PREVIOUS_REVISION="learn-devops-app-00042-abc"
# gcloud run services update-traffic "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --to-revisions="${PREVIOUS_REVISION}=100"

# ---------------------------------------------------------------------------
# 6. IAM: Public vs Private Access
# ---------------------------------------------------------------------------
# By default Cloud Run services require authentication.

# Make the service publicly accessible (unauthenticated)
# gcloud run services add-iam-policy-binding "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --member="allUsers" \
#     --role="roles/run.invoker"

# Restrict access to authenticated users only (remove public access)
# gcloud run services remove-iam-policy-binding "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --member="allUsers" \
#     --role="roles/run.invoker"

# Grant invoke permission to a specific service account (service-to-service)
# gcloud run services add-iam-policy-binding "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --member="serviceAccount:caller-sa@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --role="roles/run.invoker"

# Grant invoke permission to a specific user
# gcloud run services add-iam-policy-binding "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --member="user:developer@example.com" \
#     --role="roles/run.invoker"

# ---------------------------------------------------------------------------
# 7. Custom Domain Mapping
# ---------------------------------------------------------------------------
# Map a custom domain to the Cloud Run service.
# Prerequisite: verify domain ownership in Google Search Console.

# Map the domain
# gcloud run domain-mappings create \
#     --service="${SERVICE_NAME}" \
#     --domain="api.example.com" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}"

# Check mapping status (will show DNS records to configure)
# gcloud run domain-mappings describe \
#     --domain="api.example.com" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}"

# Alternative: use a Global External HTTP(S) Load Balancer with a
# serverless NEG for Cloud Run. This gives you Cloud CDN, Cloud Armor,
# and custom SSL certificates.

# ---------------------------------------------------------------------------
# 8. Secrets Integration
# ---------------------------------------------------------------------------
# Mount secrets from Secret Manager as env vars or volumes.

# As environment variable
# gcloud run deploy "${SERVICE_NAME}" \
#     --image="${IMAGE_NAME}:${TAG}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --set-secrets="DB_PASSWORD=db-password:latest"

# As mounted file
# gcloud run deploy "${SERVICE_NAME}" \
#     --image="${IMAGE_NAME}:${TAG}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --set-secrets="/secrets/db-password=db-password:latest"

# ---------------------------------------------------------------------------
# 9. Monitoring and Debugging
# ---------------------------------------------------------------------------

# View logs for the service
# gcloud logging read "resource.type=cloud_run_revision AND resource.labels.service_name=${SERVICE_NAME}" \
#     --project="${PROJECT_ID}" \
#     --limit=50 \
#     --format="table(timestamp,severity,textPayload)"

# Stream logs in real time
# gcloud run services logs tail "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}"

# Describe the service (URL, revision, traffic split, etc.)
# gcloud run services describe "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --format="yaml"

# ---------------------------------------------------------------------------
# 10. Cleanup
# ---------------------------------------------------------------------------

# Delete old revisions (Cloud Run keeps all revisions by default)
# for rev in $(gcloud run revisions list \
#     --service="${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --filter="status.conditions.status=False" \
#     --format="value(metadata.name)"); do
#   gcloud run revisions delete "${rev}" \
#       --region="${REGION}" \
#       --project="${PROJECT_ID}" \
#       --quiet
# done

# Delete the entire service
# gcloud run services delete "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --quiet

echo "=== Deployment script complete ==="
echo "Service URL:"
# gcloud run services describe "${SERVICE_NAME}" \
#     --region="${REGION}" \
#     --project="${PROJECT_ID}" \
#     --format="value(status.url)"
