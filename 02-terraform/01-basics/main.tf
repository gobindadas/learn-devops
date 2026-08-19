# =============================================================
# Terraform Basics -- Local Provider Example
# =============================================================
# This file is safe to run on your laptop. It uses the "local"
# provider, which creates real files on disk instead of cloud
# resources. The concepts (providers, resources, data sources,
# lifecycle) are identical to any cloud provider.
#
# Usage:
#   terraform init      # download the local provider
#   terraform plan      # see what will be created
#   terraform apply     # create the files
#   terraform destroy   # clean up
# =============================================================

# -------------------------------------------------------------
# Terraform settings block
# -------------------------------------------------------------
# "required_providers" pins provider versions so every team
# member and CI pipeline uses the same version.  In enterprise
# this prevents "works on my machine" drift.
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5" # pessimistic constraint: >= 2.5.0, < 3.0.0
    }
  }
}

# -------------------------------------------------------------
# Provider configuration
# -------------------------------------------------------------
# Every resource type belongs to a provider. The "local"
# provider needs no credentials -- cloud providers (aws, azurerm,
# google) require authentication here or via environment variables.
provider "local" {
  # No configuration needed for the local provider.
  # AWS example would look like:
  #   provider "aws" {
  #     region  = "us-east-1"
  #     profile = "dev"     # named profile from ~/.aws/credentials
  #   }
}

# -------------------------------------------------------------
# Local variables
# -------------------------------------------------------------
# locals let you compute values once and reference them
# everywhere.  Use them to DRY up repeated expressions.
locals {
  # Build a greeting string from input variables.
  greeting = "${var.greeting_prefix}, ${var.user_name}!"

  # Common tags -- in enterprise, every resource gets a
  # consistent set of tags for cost allocation, ownership,
  # and compliance.
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

# -------------------------------------------------------------
# Resources
# -------------------------------------------------------------
# A resource block declares a piece of infrastructure.
# Syntax:  resource "<provider>_<type>" "<local_name>" { ... }
#
# Terraform tracks each resource in its STATE file so it knows
# what exists and what needs to change on the next apply.

# Resource 1: a simple text file
resource "local_file" "greeting" {
  filename = "${path.module}/output/hello.txt"
  content  = local.greeting

  # file_permission sets Unix permissions (owner-group-other).
  # "0644" = owner read/write, everyone else read-only.
  file_permission = "0644"
}

# Resource 2: a JSON config file built from variables
# This pattern is common -- Terraform generates config files
# consumed by applications, scripts, or other tools.
resource "local_file" "app_config" {
  filename = "${path.module}/output/config.json"
  content = jsonencode({
    app_name    = var.project_name
    environment = var.environment
    version     = var.app_version
    features    = var.feature_flags
    metadata    = local.common_tags
  })
  file_permission = "0644"
}

# Resource 3: a sensitive file
# Marking content as "sensitive" prevents Terraform from
# showing the value in plan/apply output -- critical for
# secrets in CI logs.
resource "local_sensitive_file" "credentials" {
  filename = "${path.module}/output/credentials.txt"
  content  = "db_password=${var.db_password}"

  file_permission = "0600" # owner-only -- tighter permissions for secrets
}

# -------------------------------------------------------------
# Data sources
# -------------------------------------------------------------
# Data sources READ existing infrastructure (or computed values)
# without creating anything. Here we read back the file we just
# created to demonstrate the concept.
data "local_file" "read_greeting" {
  filename = local_file.greeting.filename

  # This "depends_on" is implicit (Terraform sees the reference
  # to local_file.greeting.filename), but you can be explicit:
  # depends_on = [local_file.greeting]
}
