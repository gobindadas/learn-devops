# =============================================================
# Variables -- Inputs to the Terraform configuration
# =============================================================
# Variables make your code reusable across environments.
# Values come from (in order of precedence, highest first):
#   1. Command line:       -var="key=value"
#   2. *.auto.tfvars files (alphabetical order)
#   3. terraform.tfvars
#   4. Environment vars:   TF_VAR_key=value
#   5. Default value in this file
#
# If no value is found and there is no default, Terraform
# prompts interactively (which breaks CI -- always provide
# defaults or tfvars in automation).
# =============================================================

# -------------------------------------------------------------
# String variable with validation
# -------------------------------------------------------------
variable "user_name" {
  description = "Name to include in the greeting file"
  type        = string
  default     = "DevOps Engineer"

  # Validation blocks enforce constraints at plan time,
  # before any resources are created. Enterprise teams use
  # these to catch misconfigurations early.
  validation {
    condition     = length(var.user_name) > 0 && length(var.user_name) <= 64
    error_message = "user_name must be between 1 and 64 characters."
  }
}

variable "greeting_prefix" {
  description = "Greeting prefix (e.g., Hello, Welcome)"
  type        = string
  default     = "Hello"
}

# -------------------------------------------------------------
# Constrained string (environment)
# -------------------------------------------------------------
variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

# -------------------------------------------------------------
# String variable with a regex validation
# -------------------------------------------------------------
variable "project_name" {
  description = "Project name used in tags and file naming"
  type        = string
  default     = "learn-terraform"

  validation {
    # Only lowercase letters, numbers, and hyphens.
    # This mirrors AWS/GCP naming restrictions for many resources.
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name may only contain lowercase letters, numbers, and hyphens."
  }
}

# -------------------------------------------------------------
# Number variable
# -------------------------------------------------------------
variable "app_version" {
  description = "Application version number"
  type        = number
  default     = 1

  validation {
    condition     = var.app_version > 0
    error_message = "app_version must be a positive number."
  }
}

# -------------------------------------------------------------
# Map variable (feature flags)
# -------------------------------------------------------------
# Maps are useful for passing structured config. In enterprise,
# feature flags often come from a CI/CD variable or a tfvars
# file per environment.
variable "feature_flags" {
  description = "Map of feature flags for the application config"
  type        = map(bool)
  default = {
    dark_mode       = true
    beta_features   = false
    audit_logging   = true
  }
}

# -------------------------------------------------------------
# Sensitive variable
# -------------------------------------------------------------
# "sensitive = true" redacts the value from CLI output and logs.
# In enterprise, sensitive values come from:
#   - HashiCorp Vault (via the vault provider)
#   - AWS Secrets Manager / SSM Parameter Store
#   - CI/CD secret variables (e.g., GitHub Actions secrets)
# NEVER put real secrets in terraform.tfvars committed to git.
variable "db_password" {
  description = "Database password (sensitive -- will not appear in plan output)"
  type        = string
  default     = "changeme-in-real-environments"
  sensitive   = true
}

# -------------------------------------------------------------
# List variable
# -------------------------------------------------------------
variable "allowed_environments" {
  description = "List of environments this project can deploy to"
  type        = list(string)
  default     = ["dev", "staging", "prod"]
}

# -------------------------------------------------------------
# Object variable (complex type)
# -------------------------------------------------------------
# Objects let you group related settings. This is how enterprise
# modules accept structured input (e.g., a "database_config"
# object with engine, size, backup settings, etc.).
variable "notification_config" {
  description = "Notification settings for the project"
  type = object({
    enabled    = bool
    channel    = string
    on_failure = bool
    on_success = bool
  })
  default = {
    enabled    = true
    channel    = "#devops-alerts"
    on_failure = true
    on_success = false
  }
}
