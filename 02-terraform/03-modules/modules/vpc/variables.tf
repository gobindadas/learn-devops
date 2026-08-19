# =============================================================
# VPC Module -- Input Variables
# =============================================================
# Module variables define the module's "API". Consumers only
# interact with inputs (variables) and outputs -- they never
# see the internal resources. This encapsulation is what makes
# modules powerful.
# =============================================================

variable "project_name" {
  description = "Project name used in resource naming"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name may only contain lowercase letters, numbers, and hyphens."
  }
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid CIDR block."
  }
}

variable "az_count" {
  description = "Number of Availability Zones to use (subnets will be created in each)"
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 4
    error_message = "az_count must be between 2 and 4."
  }
}

variable "enable_nat_gateway" {
  description = "Whether to create a NAT Gateway (costs ~$32/month). Disable in dev to save money."
  type        = bool
  default     = true
}

variable "extra_tags" {
  description = "Additional tags to apply to all resources in this module"
  type        = map(string)
  default     = {}
}
