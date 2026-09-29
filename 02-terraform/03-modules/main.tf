# =============================================================
# Root Module -- Calling the Reusable VPC Module
# =============================================================
# This is the "root" module -- the entry point that Terraform
# runs. It calls child modules (like ./modules/vpc) to compose
# infrastructure from reusable building blocks.
#
# MODULE SOURCES
# -------------------------------------------
# Modules can come from:
#   - Local paths:           source = "./modules/vpc"
#   - Git repos:             source = "git::https://github.com/org/modules.git//vpc?ref=v1.2.0"
#   - Terraform Registry:   source = "terraform-aws-modules/vpc/aws"
#   - S3/GCS buckets:       source = "s3::https://bucket.s3.amazonaws.com/vpc.zip"
#
# In enterprise, modules are typically stored in a private git
# repo or a private Terraform Registry, versioned with git tags.
# The "ref=v1.2.0" pin ensures a module update does not
# silently change production infrastructure.
#
# MODULE COMPOSITION PATTERN
# -------------------------------------------
# Real infrastructure looks like this:
#
#   root module
#     |-- module "vpc"        (networking)
#     |-- module "security"   (security groups, IAM)
#     |-- module "compute"    (EC2, ASG, ECS)
#     |-- module "database"   (RDS, ElastiCache)
#     |-- module "monitoring" (CloudWatch, SNS)
#
# Each module is independently testable and reusable across
# projects. The root module wires them together by passing
# outputs from one module as inputs to another.
# =============================================================

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

# -------------------------------------------------------------
# Variables for the root module
# -------------------------------------------------------------
variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "learn-devops"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

# -------------------------------------------------------------
# Call the VPC module
# -------------------------------------------------------------
# This is how you consume a module. You pass input variables
# and receive outputs. The module's internal resources are
# hidden from this scope.
module "vpc" {
  source = "./modules/vpc"

  project_name       = var.project_name
  environment        = var.environment
  vpc_cidr           = "10.0.0.0/16"
  az_count           = 2
  enable_nat_gateway = var.environment == "prod" # save money in non-prod

  extra_tags = {
    Team = "platform"
  }
}

# -------------------------------------------------------------
# Example: using module outputs
# -------------------------------------------------------------
# Module outputs are accessed as module.<name>.<output_name>.
# Here we show how the VPC module outputs would feed into
# other resources.

# Example: an EC2 instance in a private subnet from the module
# (commented out -- uncomment if you have AWS credentials)
#
# resource "aws_instance" "app" {
#   ami           = "ami-0abcdef1234567890"
#   instance_type = "t3.micro"
#   subnet_id     = module.vpc.private_subnet_ids[0]
#
#   tags = {
#     Name = "${var.project_name}-app"
#   }
# }

# Example: calling a second module instance for a separate VPC
# (e.g., a management/tools VPC). This shows how the SAME
# module code creates independent infrastructure with different
# parameters.
#
# module "management_vpc" {
#   source = "./modules/vpc"
#
#   project_name       = "${var.project_name}-mgmt"
#   environment        = var.environment
#   vpc_cidr           = "10.1.0.0/16"    # different CIDR
#   az_count           = 2
#   enable_nat_gateway = false             # no NAT for mgmt
#
#   extra_tags = {
#     Team = "sre"
#   }
# }

# -------------------------------------------------------------
# Outputs -- expose module outputs to the caller
# -------------------------------------------------------------
output "vpc_id" {
  description = "VPC ID from the VPC module"
  value       = module.vpc.vpc_id
}

output "public_subnets" {
  description = "Public subnet IDs from the VPC module"
  value       = module.vpc.public_subnet_ids
}

output "private_subnets" {
  description = "Private subnet IDs from the VPC module"
  value       = module.vpc.private_subnet_ids
}

output "nat_gateway_id" {
  description = "NAT Gateway ID (empty if disabled)"
  value       = module.vpc.nat_gateway_id
}

output "availability_zones_used" {
  description = "AZs the VPC spans"
  value       = module.vpc.availability_zones
}
