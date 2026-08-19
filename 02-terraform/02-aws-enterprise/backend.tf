# =============================================================
# Remote State Backend -- S3 + DynamoDB
# =============================================================
#
# WHY REMOTE STATE IS CRITICAL IN ENTERPRISE
# -------------------------------------------
# Terraform stores the mapping between your .tf code and real
# infrastructure in a "state file" (terraform.tfstate). By
# default this is a local JSON file. That is fine for learning
# but dangerous in teams because:
#
#   1. Collaboration: If two engineers run `terraform apply` at
#      the same time with separate local state copies, they will
#      overwrite each other's changes -- or worse, create
#      duplicate resources.
#
#   2. Secrets: The state file contains sensitive data (database
#      passwords, private IPs, resource ARNs). A local file on a
#      laptop can be lost, stolen, or accidentally committed to
#      git.
#
#   3. CI/CD: Automated pipelines need a single source of truth
#      for state. Each pipeline run must see the latest state,
#      not a stale copy baked into a container image.
#
#   4. Disaster recovery: If someone's laptop dies and the only
#      state copy was local, you lose the ability to manage that
#      infrastructure with Terraform (you would have to import
#      every resource manually).
#
# THE SOLUTION: REMOTE BACKEND
# -------------------------------------------
# Store state in a durable, shared location with:
#   - Encryption at rest (S3 server-side encryption)
#   - Encryption in transit (HTTPS)
#   - Access control (IAM policies on the S3 bucket)
#   - Versioning (S3 versioning for state history / rollback)
#   - Locking (DynamoDB prevents concurrent applies)
#
# BOOTSTRAP PROBLEM
# -------------------------------------------
# You need the S3 bucket and DynamoDB table to EXIST before
# Terraform can use them as a backend. This is a chicken-and-egg
# problem. Solutions:
#
#   Option A: Create them manually (Console / CLI) once.
#   Option B: Use a separate "bootstrap" Terraform config with
#             local state to create just these resources.
#   Option C: Use Terraform Cloud / HCP Terraform (managed).
#
# WORKSPACES
# -------------------------------------------
# Terraform workspaces let you use the SAME code with DIFFERENT
# state files. Combined with a remote backend, each workspace
# (dev, staging, prod) gets its own state file in S3:
#
#   terraform workspace new staging
#   terraform workspace select staging
#   terraform apply -var-file="staging.tfvars"
#
# The key_prefix in the backend config determines the S3 path:
#   s3://my-bucket/terraform/dev/terraform.tfstate
#   s3://my-bucket/terraform/staging/terraform.tfstate
#   s3://my-bucket/terraform/prod/terraform.tfstate
#
# Some enterprises prefer separate AWS accounts per environment
# instead of workspaces. Both approaches are valid.
# =============================================================

terraform {
  # -------------------------------------------------------
  # Backend configuration
  # -------------------------------------------------------
  # NOTE: Backend blocks do NOT support variables or
  # interpolation. All values must be hardcoded here or
  # provided via -backend-config flags / files at init time.
  #
  # Common pattern for multi-environment:
  #   terraform init -backend-config="environments/dev.backend.hcl"
  #
  # Where dev.backend.hcl contains:
  #   bucket         = "mycompany-terraform-state-dev"
  #   key            = "learn-devops/terraform.tfstate"
  #   region         = "us-east-1"
  #   dynamodb_table = "terraform-state-lock-dev"
  # -------------------------------------------------------
  backend "s3" {
    # S3 bucket to store the state file.
    # Must exist before running terraform init.
    bucket = "mycompany-terraform-state"

    # Path within the bucket. Use a prefix that identifies
    # the project to avoid collisions when multiple projects
    # share a bucket.
    key = "learn-devops/terraform.tfstate"

    # Region where the S3 bucket lives.
    region = "us-east-1"

    # DynamoDB table for state locking.
    # The table needs a primary key named "LockID" (String).
    # When one engineer runs `terraform apply`, a lock record
    # is written to this table. If another engineer tries to
    # apply simultaneously, Terraform sees the lock and refuses
    # to proceed -- preventing corruption.
    dynamodb_table = "terraform-state-lock"

    # Encrypt state at rest using S3 server-side encryption.
    encrypt = true

    # Optional: use a KMS key for tighter access control.
    # kms_key_id = "alias/terraform-state-key"
  }
}

# =============================================================
# ALTERNATIVE BACKENDS (for reference)
# =============================================================
#
# --- Terraform Cloud / HCP Terraform (fully managed) ---
# terraform {
#   cloud {
#     organization = "my-company"
#     workspaces {
#       name = "learn-devops-dev"
#     }
#   }
# }
#
# --- Azure (azurerm) ---
# terraform {
#   backend "azurerm" {
#     resource_group_name  = "terraform-state-rg"
#     storage_account_name = "mycompanytfstate"
#     container_name       = "tfstate"
#     key                  = "learn-devops.tfstate"
#   }
# }
#
# --- Google Cloud (gcs) ---
# terraform {
#   backend "gcs" {
#     bucket = "mycompany-terraform-state"
#     prefix = "learn-devops"
#   }
# }
# =============================================================
