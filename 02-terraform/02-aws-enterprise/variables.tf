# =============================================================
# Variables -- Enterprise AWS Infrastructure
# =============================================================
# Variables are organized by concern: general, networking,
# compute, database, and application. This grouping makes
# large configurations easier to navigate.
# =============================================================

# -------------------------------------------------------------
# General
# -------------------------------------------------------------
variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name used in resource naming and tags"
  type        = string
  default     = "learn-devops"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name may only contain lowercase letters, numbers, and hyphens."
  }
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "owner" {
  description = "Team or person responsible for these resources"
  type        = string
  default     = "devops-team"
}

variable "cost_center" {
  description = "Cost center for billing allocation"
  type        = string
  default     = "engineering"
}

# -------------------------------------------------------------
# Networking
# -------------------------------------------------------------
variable "vpc_cidr" {
  description = "CIDR block for the VPC (e.g., 10.0.0.0/16 gives 65,536 IPs)"
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid CIDR block."
  }
}

# -------------------------------------------------------------
# Compute
# -------------------------------------------------------------
variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"

  validation {
    condition = contains([
      "t3.micro", "t3.small", "t3.medium",
      "t3.large", "t3.xlarge",
      "m5.large", "m5.xlarge",
    ], var.instance_type)
    error_message = "instance_type must be an approved instance type."
  }
}

variable "app_instance_count" {
  description = "Number of application EC2 instances"
  type        = number
  default     = 2

  validation {
    condition     = var.app_instance_count >= 1 && var.app_instance_count <= 10
    error_message = "app_instance_count must be between 1 and 10."
  }
}

variable "app_port" {
  description = "Port the application listens on"
  type        = number
  default     = 8080
}

# -------------------------------------------------------------
# Database
# -------------------------------------------------------------
variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.micro"
}

variable "db_name" {
  description = "Name of the PostgreSQL database"
  type        = string
  default     = "appdb"

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9_]{0,62}$", var.db_name))
    error_message = "db_name must start with a letter and contain only alphanumerics and underscores (max 63 chars)."
  }
}

variable "db_username" {
  description = "Master username for the database"
  type        = string
  default     = "dbadmin"
  sensitive   = true
}

variable "db_password" {
  description = "Master password for the database (use Secrets Manager in production)"
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.db_password) >= 16
    error_message = "db_password must be at least 16 characters for security."
  }
}
