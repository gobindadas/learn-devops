# =============================================================
# Enterprise AWS Infrastructure -- Reference Architecture
# =============================================================
# This file demonstrates production-grade AWS infrastructure.
# It is heavily commented for learning. In a real codebase you
# would split this into separate files per concern (network.tf,
# compute.tf, database.tf, storage.tf).
#
# DO NOT terraform apply this without understanding the cost
# implications. Even with free-tier eligible resources, RDS
# Multi-AZ and NAT Gateways incur charges.
#
# Architecture overview:
#   - VPC with public + private subnets across 2 AZs
#   - NAT Gateway for outbound internet from private subnets
#   - Security groups with least-privilege rules
#   - EC2 instances in private subnets (no public IP)
#   - RDS PostgreSQL with encryption and Multi-AZ
#   - S3 bucket with versioning, encryption, and access blocks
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

# -------------------------------------------------------------
# Provider
# -------------------------------------------------------------
# In enterprise, credentials come from:
#   - IAM instance profiles (on EC2 / ECS)
#   - OIDC federation (GitHub Actions, GitLab CI)
#   - Environment variables (AWS_ACCESS_KEY_ID, etc.)
# NEVER hardcode credentials in .tf files.
provider "aws" {
  region = var.aws_region

  # Default tags apply to EVERY resource created by this
  # provider. This guarantees consistent tagging even if a
  # developer forgets to add tags to a resource block.
  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
      Owner       = var.owner
      CostCenter  = var.cost_center
    }
  }
}

# -------------------------------------------------------------
# Data sources
# -------------------------------------------------------------
# Fetch the list of availability zones in the region.
# Using a data source makes the code region-agnostic.
data "aws_availability_zones" "available" {
  state = "available"
}

# Fetch the latest Amazon Linux 2023 AMI.
# Pinning AMIs by ID is fragile -- this always gets the latest
# patched image. Enterprise teams may use golden AMI pipelines
# instead (Packer + AMI sharing across accounts).
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# ============================================================
#  NETWORKING
# ============================================================

# -------------------------------------------------------------
# VPC
# -------------------------------------------------------------
# A VPC is your isolated network in AWS. Enterprise VPCs
# typically use /16 CIDR blocks to allow room for growth.
# enable_dns_hostnames is required for RDS and many other
# services that rely on DNS resolution within the VPC.
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# -------------------------------------------------------------
# Internet Gateway
# -------------------------------------------------------------
# Required for resources in public subnets to reach the internet.
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

# -------------------------------------------------------------
# Public Subnets (one per AZ)
# -------------------------------------------------------------
# Public subnets host load balancers, bastion hosts, and NAT
# Gateways. They have a route to the Internet Gateway.
# Using cidrsubnet() calculates non-overlapping CIDR blocks
# automatically from the VPC CIDR.
resource "aws_subnet" "public" {
  count = 2

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true # Instances here get public IPs

  tags = {
    Name = "${var.project_name}-public-${data.aws_availability_zones.available.names[count.index]}"
    Tier = "public"
  }
}

# -------------------------------------------------------------
# Private Subnets (one per AZ)
# -------------------------------------------------------------
# Private subnets host application servers, databases, and
# internal services. They have NO direct internet access --
# outbound traffic goes through the NAT Gateway.
resource "aws_subnet" "private" {
  count = 2

  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 10) # offset by 10 to avoid overlap
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = {
    Name = "${var.project_name}-private-${data.aws_availability_zones.available.names[count.index]}"
    Tier = "private"
  }
}

# -------------------------------------------------------------
# Elastic IP for NAT Gateway
# -------------------------------------------------------------
# NAT Gateways require a static Elastic IP. In enterprise you
# may need to register this IP with partners for whitelisting.
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "${var.project_name}-nat-eip"
  }

  # Ensure the IGW exists before creating the EIP.
  depends_on = [aws_internet_gateway.main]
}

# -------------------------------------------------------------
# NAT Gateway
# -------------------------------------------------------------
# Placed in a PUBLIC subnet, the NAT Gateway lets private
# subnet resources make outbound connections (e.g., pulling
# packages, calling APIs) without exposing them to inbound
# internet traffic.
#
# Cost note: NAT Gateways charge ~$0.045/hr + data processing.
# For dev/test, consider a NAT instance (cheaper) or no NAT.
resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id

  tags = {
    Name = "${var.project_name}-nat"
  }

  depends_on = [aws_internet_gateway.main]
}

# -------------------------------------------------------------
# Route Tables
# -------------------------------------------------------------
# Public route table: default route -> Internet Gateway
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

# Private route table: default route -> NAT Gateway
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-private-rt"
  }
}

# Associate public subnets with the public route table
resource "aws_route_table_association" "public" {
  count = 2

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# Associate private subnets with the private route table
resource "aws_route_table_association" "private" {
  count = 2

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# ============================================================
#  SECURITY GROUPS
# ============================================================
# Security groups are stateful firewalls. Enterprise best
# practice: start with deny-all, open only what is needed,
# reference other security groups instead of CIDR blocks
# wherever possible.

# -------------------------------------------------------------
# ALB Security Group
# -------------------------------------------------------------
resource "aws_security_group" "alb" {
  name_prefix = "${var.project_name}-alb-"
  description = "Security group for the Application Load Balancer"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTPS from anywhere"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP from anywhere (redirect to HTTPS)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-alb-sg"
  }

  # lifecycle.create_before_destroy prevents downtime when
  # Terraform needs to recreate a security group (e.g., name
  # change). The new SG is created and attached before the
  # old one is destroyed.
  lifecycle {
    create_before_destroy = true
  }
}

# -------------------------------------------------------------
# Application Security Group
# -------------------------------------------------------------
resource "aws_security_group" "app" {
  name_prefix = "${var.project_name}-app-"
  description = "Security group for application EC2 instances"
  vpc_id      = aws_vpc.main.id

  # Only allow traffic from the ALB security group -- not from
  # arbitrary IPs. This is a key enterprise pattern.
  ingress {
    description     = "HTTP from ALB only"
    from_port       = var.app_port
    to_port         = var.app_port
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    description = "Allow all outbound (for package updates, API calls)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-app-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# -------------------------------------------------------------
# Database Security Group
# -------------------------------------------------------------
resource "aws_security_group" "database" {
  name_prefix = "${var.project_name}-db-"
  description = "Security group for RDS instances"
  vpc_id      = aws_vpc.main.id

  # Only allow PostgreSQL connections from the app security group.
  # The database is never directly reachable from the internet.
  ingress {
    description     = "PostgreSQL from app servers only"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }

  # No egress rule = no outbound traffic from the DB.
  # RDS managed instances do need some egress for maintenance,
  # but AWS handles that on the management plane.

  tags = {
    Name = "${var.project_name}-db-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# ============================================================
#  COMPUTE -- EC2
# ============================================================

# -------------------------------------------------------------
# EC2 Instance
# -------------------------------------------------------------
# In production, you would use an Auto Scaling Group + Launch
# Template instead of standalone instances. This is simplified
# for learning.
resource "aws_instance" "app" {
  count = var.app_instance_count

  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.private[count.index % 2].id
  vpc_security_group_ids = [aws_security_group.app.id]

  # Root volume with encryption. Enterprise policy: all EBS
  # volumes must be encrypted. Use a KMS CMK in production
  # for key rotation and access control.
  root_block_device {
    volume_size           = 20
    volume_type           = "gp3"
    encrypted             = true       # ALWAYS encrypt
    delete_on_termination = true
  }

  # Metadata service v2 (IMDSv2) is required by most enterprise
  # security policies. It prevents SSRF attacks from reaching
  # the instance metadata endpoint.
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required" # Enforces IMDSv2
    http_put_response_hop_limit = 1
  }

  # User data runs on first boot. In enterprise, this typically
  # bootstraps configuration management (Ansible, Chef) or
  # registers the instance with a service mesh.
  user_data = base64encode(<<-EOF
    #!/bin/bash
    echo "Instance bootstrapped by Terraform" > /tmp/bootstrap.log
    echo "Environment: ${var.environment}" >> /tmp/bootstrap.log
    echo "Project: ${var.project_name}" >> /tmp/bootstrap.log
  EOF
  )

  tags = {
    Name = "${var.project_name}-app-${count.index + 1}"
    Role = "application"
  }
}

# ============================================================
#  DATABASE -- RDS
# ============================================================

# -------------------------------------------------------------
# DB Subnet Group
# -------------------------------------------------------------
# RDS requires a subnet group spanning at least 2 AZs.
resource "aws_db_subnet_group" "main" {
  name       = "${var.project_name}-db-subnet-group"
  subnet_ids = aws_subnet.private[*].id

  tags = {
    Name = "${var.project_name}-db-subnet-group"
  }
}

# -------------------------------------------------------------
# RDS PostgreSQL
# -------------------------------------------------------------
resource "aws_db_instance" "main" {
  identifier = "${var.project_name}-db"

  # Engine configuration
  engine               = "postgres"
  engine_version       = "15"
  instance_class       = var.db_instance_class
  allocated_storage    = 20
  max_allocated_storage = 100 # Auto-scaling storage up to 100 GB

  # Credentials
  # In production, use aws_secretsmanager_secret or
  # manage_master_user_password = true (RDS-managed secrets).
  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  # Networking
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.database.id]
  publicly_accessible    = false # NEVER expose databases to the internet

  # High availability
  multi_az = var.environment == "prod" ? true : false

  # Encryption at rest -- required by most compliance frameworks
  # (SOC2, HIPAA, PCI-DSS). Uses AWS-managed KMS key by default.
  # For tighter control, specify a customer-managed KMS key.
  storage_encrypted = true

  # Backup configuration
  backup_retention_period = var.environment == "prod" ? 30 : 7
  backup_window           = "03:00-04:00"          # UTC
  maintenance_window      = "Mon:04:00-Mon:05:00"  # UTC, after backup window

  # Performance Insights helps diagnose DB performance issues.
  performance_insights_enabled = true

  # Deletion protection prevents accidental `terraform destroy`
  # from wiping production databases.
  deletion_protection = var.environment == "prod" ? true : false

  # Skip final snapshot in non-prod to allow clean destroy.
  skip_final_snapshot       = var.environment != "prod"
  final_snapshot_identifier = var.environment == "prod" ? "${var.project_name}-db-final" : null

  tags = {
    Name = "${var.project_name}-db"
    Role = "database"
  }
}

# ============================================================
#  STORAGE -- S3
# ============================================================

# -------------------------------------------------------------
# S3 Bucket
# -------------------------------------------------------------
# S3 buckets in enterprise must have:
#   - Versioning (data protection / compliance)
#   - Encryption at rest (security)
#   - Public access blocked (prevent data leaks)
#   - Lifecycle rules (cost optimization)
resource "aws_s3_bucket" "app_data" {
  bucket = "${var.project_name}-${var.environment}-app-data"

  # Prevent accidental deletion of a bucket with data.
  # Remove this or set to false only when intentionally
  # decommissioning.
  force_destroy = var.environment != "prod"

  tags = {
    Name = "${var.project_name}-app-data"
    Role = "storage"
  }
}

# Enable versioning -- keeps previous versions of every object.
# Required for compliance and accidental deletion recovery.
resource "aws_s3_bucket_versioning" "app_data" {
  bucket = aws_s3_bucket.app_data.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption with AWS-managed keys (SSE-S3).
# For regulated workloads, use SSE-KMS with a customer-managed key.
resource "aws_s3_bucket_server_side_encryption_configuration" "app_data" {
  bucket = aws_s3_bucket.app_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS API costs
  }
}

# Block ALL public access. This is the single most important
# S3 security control. Data breaches from misconfigured S3
# buckets are depressingly common.
resource "aws_s3_bucket_public_access_block" "app_data" {
  bucket = aws_s3_bucket.app_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Lifecycle rules move old data to cheaper storage tiers
# and eventually expire it. This controls storage costs at
# scale.
resource "aws_s3_bucket_lifecycle_configuration" "app_data" {
  bucket = aws_s3_bucket.app_data.id

  rule {
    id     = "archive-old-objects"
    status = "Enabled"

    # Move to Infrequent Access after 30 days
    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    # Move to Glacier after 90 days
    transition {
      days          = 90
      storage_class = "GLACIER"
    }

    # Delete after 365 days (adjust per retention policy)
    expiration {
      days = 365
    }

    # Clean up old versions
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}
