#!/usr/bin/env bash
# =============================================================================
# GCP Service Account Management — Comprehensive Guide
# =============================================================================
# Service accounts are non-human identities used by applications, VMs, and
# CI/CD pipelines to authenticate with GCP APIs. They are the backbone of
# machine-to-machine authentication in Google Cloud.
#
# KEY CONCEPT: Every GCP project gets default service accounts (Compute Engine
# default, App Engine default). These have overly broad permissions and should
# be replaced with purpose-built service accounts following least privilege.
#
# All commands are commented out for safety. Uncomment as needed.
# =============================================================================
set -euo pipefail

PROJECT_ID="${GCP_PROJECT_ID:-my-project-id}"
ORG_ID="${GCP_ORG_ID:-123456789012}"
REGION="us-central1"

# =============================================================================
# 1. CREATING SERVICE ACCOUNTS
# =============================================================================
# Service accounts live at the project level. Each has:
#   - A unique email: SA_NAME@PROJECT_ID.iam.gserviceaccount.com
#   - A display name (human-readable label, shown in Console)
#   - A description (documents purpose — future you will thank present you)
#
# Naming convention tip: use a pattern like PURPOSE-ENVIRONMENT, e.g.,
# "deploy-prod", "monitoring-staging", "backup-runner"

# Create a service account for a CI/CD pipeline
# gcloud iam service-accounts create cicd-deployer \
#     --project="${PROJECT_ID}" \
#     --display-name="CI/CD Pipeline Deployer" \
#     --description="Used by GitHub Actions to deploy containers to Cloud Run"

# Create a service account for an application workload
# gcloud iam service-accounts create api-backend \
#     --project="${PROJECT_ID}" \
#     --display-name="API Backend Service" \
#     --description="Identity for the API backend running on GKE"

# Create a service account for monitoring and alerting
# gcloud iam service-accounts create monitoring-agent \
#     --project="${PROJECT_ID}" \
#     --display-name="Monitoring Agent" \
#     --description="Reads metrics and writes to Cloud Monitoring dashboards"

# List all service accounts in the project
# gcloud iam service-accounts list --project="${PROJECT_ID}"

# Describe a specific service account (see email, status, etc.)
# gcloud iam service-accounts describe \
#     "cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --project="${PROJECT_ID}"

# Disable a service account (immediately revokes all access, reversible)
# This is safer than deleting — use when investigating a breach
# gcloud iam service-accounts disable \
#     "cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com"

# Re-enable a disabled service account
# gcloud iam service-accounts enable \
#     "cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com"

# Delete a service account (30-day recovery window, then permanent)
# gcloud iam service-accounts delete \
#     "old-unused-sa@${PROJECT_ID}.iam.gserviceaccount.com"


# =============================================================================
# 2. GRANTING ROLES (IAM BINDINGS)
# =============================================================================
# GCP IAM follows a "who (member) has what access (role) on which resource"
# model. Roles are collections of permissions.
#
# There are THREE categories of roles:
#
# BASIC ROLES (formerly "primitive") — Avoid in production!
#   roles/viewer   — Read-only access to ALL resources
#   roles/editor   — Read-write access to ALL resources (dangerously broad)
#   roles/owner    — Full control including IAM management
#   These are legacy, too broad, and violate least privilege. They grant
#   thousands of permissions across every GCP service at once.
#
# PREDEFINED ROLES — Use these. Google maintains them per service.
#   roles/storage.objectViewer   — Read objects in Cloud Storage
#   roles/run.developer          — Deploy to Cloud Run
#   roles/container.developer    — Push to GKE, manage workloads
#   roles/cloudsql.client        — Connect to Cloud SQL
#   Each maps to a specific service and access level.
#   Full list: https://cloud.google.com/iam/docs/understanding-roles
#
# CUSTOM ROLES — When predefined roles are still too broad.
#   You cherry-pick individual permissions. Use when compliance requires
#   exact permission boundaries. More maintenance burden.

# Grant a predefined role at the project level
# gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
#     --member="serviceAccount:cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --role="roles/run.developer" \
#     --condition=None

# Grant multiple roles (a deployer might need several)
# for role in "roles/run.developer" "roles/storage.objectViewer" "roles/artifactregistry.writer"; do
#     gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
#         --member="serviceAccount:cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com" \
#         --role="${role}"
# done

# Grant a role on a specific resource (not the whole project)
# This is more restrictive and preferred for least privilege
# gcloud storage buckets add-iam-policy-binding gs://my-app-bucket \
#     --member="serviceAccount:api-backend@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --role="roles/storage.objectViewer"

# IAM CONDITIONS: Grant roles with conditions (time-based, resource-based)
# Example: Grant access only during business hours
# gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
#     --member="serviceAccount:cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --role="roles/run.developer" \
#     --condition="expression=request.time.getHours('America/New_York') >= 9 && request.time.getHours('America/New_York') <= 17,title=business-hours-only,description=Only allow deployments during business hours"

# --- Custom Roles ---
# Create a custom role when predefined ones grant too many permissions
# gcloud iam roles create customStorageReader \
#     --project="${PROJECT_ID}" \
#     --title="Custom Storage Reader" \
#     --description="Read storage objects and list buckets only" \
#     --permissions="storage.objects.get,storage.objects.list,storage.buckets.list" \
#     --stage="GA"

# Use the custom role
# gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
#     --member="serviceAccount:api-backend@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --role="projects/${PROJECT_ID}/roles/customStorageReader"

# View current IAM policy (see who has what)
# gcloud projects get-iam-policy "${PROJECT_ID}" --format=json

# Remove a role binding
# gcloud projects remove-iam-policy-binding "${PROJECT_ID}" \
#     --member="serviceAccount:cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --role="roles/editor"


# =============================================================================
# 3. SERVICE ACCOUNT KEYS
# =============================================================================
# !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
# WARNING: Service account keys are a SECURITY RISK. They are:
#   - Long-lived credentials (no automatic expiry)
#   - Hard to track and rotate
#   - The #1 cause of GCP credential leaks
#   - Easily committed to git repos by accident
#
# PREFER Workload Identity Federation (Section 4) whenever possible.
# Keys should be a LAST RESORT for environments where federation isn't viable.
# !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

# Create a key (downloads a JSON file — treat this like a password)
# gcloud iam service-accounts keys create ./sa-key.json \
#     --iam-account="cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --key-file-type=json

# List existing keys for a service account
# gcloud iam service-accounts keys list \
#     --iam-account="cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --managed-by=user

# Delete/rotate a specific key
# gcloud iam service-accounts keys delete KEY_ID \
#     --iam-account="cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com"

# Authenticate using a key file (for local development or legacy systems)
# gcloud auth activate-service-account \
#     --key-file=./sa-key.json

# If you MUST use keys, follow these rules:
#   1. Store keys in a secret manager (GCP Secret Manager, HashiCorp Vault)
#   2. Rotate keys every 90 days (automate this)
#   3. NEVER commit keys to version control (add *.json to .gitignore)
#   4. Use separate keys per environment (dev/staging/prod)
#   5. Monitor key usage with Cloud Audit Logs
#   6. Set organization policies to restrict key creation (see Section 6)

# Set key expiry via organization policy (forces rotation)
# gcloud resource-manager org-policies set-policy \
#     --organization="${ORG_ID}" \
#     policy-sa-key-expiry.yaml
# (where the policy YAML sets constraints/iam.serviceAccountKeyExpiryHours)


# =============================================================================
# 4. WORKLOAD IDENTITY FEDERATION (THE MODERN, KEYLESS APPROACH)
# =============================================================================
# Workload Identity Federation lets external identities (GitHub Actions, AWS
# IAM, Azure AD, Kubernetes clusters) authenticate to GCP WITHOUT downloading
# JSON key files. Instead, it exchanges external tokens for short-lived GCP
# access tokens.
#
# HOW IT WORKS:
#   1. Create a Workload Identity Pool (a trust boundary)
#   2. Add a Provider (maps external identity claims to GCP)
#   3. Grant the external identity permission to impersonate a service account
#   4. External workload exchanges its token for a GCP access token
#
# WHY THIS IS BETTER:
#   - No long-lived credentials to leak
#   - Tokens are short-lived (1 hour by default)
#   - Attribute conditions let you scope access (e.g., only main branch)
#   - Audit trail shows which external identity was used

# --- Step 1: Create a Workload Identity Pool ---
# A pool groups related identity providers. One pool per trust boundary.
# gcloud iam workload-identity-pools create "github-pool" \
#     --project="${PROJECT_ID}" \
#     --location="global" \
#     --display-name="GitHub Actions Pool" \
#     --description="Pool for GitHub Actions CI/CD workflows"

# --- Step 2a: GitHub Actions Provider ---
# GitHub's OIDC token includes claims like repository, ref, workflow, etc.
# gcloud iam workload-identity-pools providers create-oidc "github-provider" \
#     --project="${PROJECT_ID}" \
#     --location="global" \
#     --workload-identity-pool="github-pool" \
#     --display-name="GitHub Actions" \
#     --issuer-uri="https://token.actions.githubusercontent.com" \
#     --attribute-mapping="google.subject=assertion.sub,attribute.actor=assertion.actor,attribute.repository=assertion.repository,attribute.ref=assertion.ref" \
#     --attribute-condition="assertion.repository_owner == 'my-github-org'"
# The attribute-condition is critical: it restricts which GitHub repos can
# authenticate. Without it, ANY GitHub repo could request a token.

# --- Step 2b: AWS Provider (for cross-cloud workloads) ---
# gcloud iam workload-identity-pools providers create-aws "aws-provider" \
#     --project="${PROJECT_ID}" \
#     --location="global" \
#     --workload-identity-pool="github-pool" \
#     --account-id="123456789012" \
#     --display-name="AWS Provider"

# --- Step 2c: Azure AD / Generic OIDC Provider ---
# gcloud iam workload-identity-pools providers create-oidc "azure-provider" \
#     --project="${PROJECT_ID}" \
#     --location="global" \
#     --workload-identity-pool="github-pool" \
#     --display-name="Azure AD" \
#     --issuer-uri="https://login.microsoftonline.com/TENANT_ID/v2.0" \
#     --attribute-mapping="google.subject=assertion.sub" \
#     --allowed-audiences="api://my-app-client-id"

# --- Step 3: Allow the external identity to impersonate a service account ---
# This is where you connect the external identity to a GCP service account.

# For GitHub Actions — scope to a specific repo AND branch
# POOL_ID=$(gcloud iam workload-identity-pools describe "github-pool" \
#     --project="${PROJECT_ID}" \
#     --location="global" \
#     --format="value(name)")
#
# gcloud iam service-accounts add-iam-policy-binding \
#     "cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --project="${PROJECT_ID}" \
#     --role="roles/iam.workloadIdentityUser" \
#     --member="principalSet://iam.googleapis.com/${POOL_ID}/attribute.repository/my-github-org/my-repo"

# For even tighter control, scope to the main branch only:
# --member="principalSet://iam.googleapis.com/${POOL_ID}/subject/repo:my-github-org/my-repo:ref:refs/heads/main"

# --- Step 4: Use in GitHub Actions workflow ---
# In your .github/workflows/deploy.yml:
#
#   permissions:
#     id-token: write    # Required for OIDC token
#     contents: read
#
#   steps:
#     - uses: google-github-actions/auth@v2
#       with:
#         workload_identity_provider: "projects/PROJECT_NUMBER/locations/global/workloadIdentityPools/github-pool/providers/github-provider"
#         service_account: "cicd-deployer@PROJECT_ID.iam.gserviceaccount.com"


# =============================================================================
# 5. SERVICE ACCOUNT IMPERSONATION
# =============================================================================
# Impersonation lets a user or service account act AS another service account
# without downloading keys. It creates a short-lived access token.
#
# USE CASES:
#   - Developers testing with production-like permissions locally
#   - One service account delegating to another (chained impersonation)
#   - Centralizing permissions on a "deployer" SA that multiple humans use
#   - Avoiding key files entirely for human developers

# Grant impersonation permission (the user/SA gets "token creator" role)
# gcloud iam service-accounts add-iam-policy-binding \
#     "cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --member="user:developer@example.com" \
#     --role="roles/iam.serviceAccountTokenCreator"

# Use impersonation in gcloud commands (--impersonate-service-account flag)
# gcloud run services list \
#     --project="${PROJECT_ID}" \
#     --impersonate-service-account="cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com"

# Set impersonation as default (applies to all gcloud commands in this config)
# gcloud config set auth/impersonate_service_account \
#     "cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com"

# Generate an access token via impersonation (for use with REST APIs)
# gcloud auth print-access-token \
#     --impersonate-service-account="cicd-deployer@${PROJECT_ID}.iam.gserviceaccount.com"

# Clear impersonation setting
# gcloud config unset auth/impersonate_service_account

# Chained impersonation: SA-A impersonates SA-B
# (SA-A needs roles/iam.serviceAccountTokenCreator on SA-B)
# gcloud auth print-access-token \
#     --impersonate-service-account="sa-b@${PROJECT_ID}.iam.gserviceaccount.com" \
#     --delegates="sa-a@${PROJECT_ID}.iam.gserviceaccount.com"


# =============================================================================
# 6. ORGANIZATION POLICY CONSTRAINTS
# =============================================================================
# Organization policies enforce guardrails across all projects. They override
# individual project IAM settings — even project owners can't bypass them.
#
# These are set at the Organization or Folder level and inherited by projects.

# Disable service account key creation entirely (the gold standard)
# gcloud resource-manager org-policies enable-enforce \
#     constraints/iam.disableServiceAccountKeyCreation \
#     --organization="${ORG_ID}"

# Disable service account key upload (prevents bringing external keys)
# gcloud resource-manager org-policies enable-enforce \
#     constraints/iam.disableServiceAccountKeyUpload \
#     --organization="${ORG_ID}"

# Restrict which external identity providers can federate
# gcloud resource-manager org-policies set-policy policy-wif-providers.yaml \
#     --organization="${ORG_ID}"
# (YAML restricts constraints/iam.workloadIdentityPoolProviders to specific issuers)

# Disable automatic role grants to default service accounts
# By default, Compute Engine and App Engine SAs get roles/editor — disable this
# gcloud resource-manager org-policies enable-enforce \
#     constraints/iam.automaticIamGrantsForDefaultServiceAccounts \
#     --organization="${ORG_ID}"

# Require OS Login for all VMs (prevents SSH key-based access)
# gcloud resource-manager org-policies enable-enforce \
#     constraints/compute.requireOsLogin \
#     --organization="${ORG_ID}"

# List all organization policies in effect
# gcloud resource-manager org-policies list --organization="${ORG_ID}"

# View effective policy for a specific constraint on a project
# gcloud resource-manager org-policies describe \
#     constraints/iam.disableServiceAccountKeyCreation \
#     --effective \
#     --project="${PROJECT_ID}"

# Grant an exception for a specific project (when a team legitimately needs keys)
# This overrides the org-level constraint for one project only
# gcloud resource-manager org-policies set-policy \
#     --project="legacy-integration-project" \
#     policy-allow-keys-exception.yaml


# =============================================================================
# 7. BEST PRACTICES
# =============================================================================
#
# PRINCIPLE OF LEAST PRIVILEGE:
#   - One service account per application/workload — never share between apps
#   - Use predefined roles scoped to the narrowest resource possible
#   - Bind roles on specific resources (bucket, topic) not the entire project
#   - Review IAM Recommender suggestions: gcloud recommender recommendations list
#
# KEY MANAGEMENT:
#   - Use Workload Identity Federation instead of keys (always first choice)
#   - Use impersonation for developer access (second choice)
#   - If keys are unavoidable, store in Secret Manager and rotate every 90 days
#   - Set org policies to disable key creation wherever possible
#   - Monitor for leaked keys using Security Command Center
#
# MONITORING AND AUDITING:
#   - Enable Data Access Audit Logs for IAM actions
#   - Use Cloud Asset Inventory to track all service accounts and bindings
#   - Set up alerts for: key creation, role grants to allUsers, SA creation
#   - Regularly run: gcloud asset search-all-iam-policies (see security module)
#
# GKE WORKLOAD IDENTITY:
#   - Map Kubernetes service accounts to GCP service accounts
#   - Pods authenticate as the GCP SA without mounting key files
#   - This is different from Workload Identity Federation (external systems)
#   - Setup:
#     # gcloud container clusters update CLUSTER \
#     #     --workload-pool="${PROJECT_ID}.svc.id.goog"
#     # gcloud iam service-accounts add-iam-policy-binding \
#     #     "api-backend@${PROJECT_ID}.iam.gserviceaccount.com" \
#     #     --role="roles/iam.workloadIdentityUser" \
#     #     --member="serviceAccount:${PROJECT_ID}.svc.id.goog[NAMESPACE/KSA_NAME]"
#     # kubectl annotate serviceaccount KSA_NAME \
#     #     --namespace=NAMESPACE \
#     #     iam.gke.io/gcp-service-account="api-backend@${PROJECT_ID}.iam.gserviceaccount.com"
#
# LIFECYCLE:
#   - Tag service accounts with team ownership labels
#   - Disable before deleting (30-day recovery window on delete)
#   - Use IAM Recommender to find unused service accounts
#   - Automate SA provisioning with Terraform, not manual gcloud commands
#
# DECISION TREE — HOW TO AUTHENTICATE:
#   1. Workload on GCP (GKE, Cloud Run, GCE)?
#      -> Use attached service account (no keys, no federation needed)
#   2. CI/CD from GitHub/GitLab/external?
#      -> Use Workload Identity Federation (keyless OIDC exchange)
#   3. Developer needs to test with SA permissions?
#      -> Use impersonation (--impersonate-service-account)
#   4. Legacy system that can't do OIDC?
#      -> Use SA key as last resort, with rotation and Secret Manager

echo "Service account setup script loaded. Review and uncomment commands as needed."
