# =============================================================
# Outputs -- Enterprise AWS Infrastructure
# =============================================================
# These outputs expose key resource attributes that other
# systems need: CI/CD pipelines, monitoring, DNS configuration,
# and downstream Terraform configurations (via remote state).
# =============================================================

# -------------------------------------------------------------
# VPC
# -------------------------------------------------------------
output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = aws_subnet.private[*].id
}

# -------------------------------------------------------------
# Security Groups
# -------------------------------------------------------------
output "alb_security_group_id" {
  description = "Security group ID for the ALB"
  value       = aws_security_group.alb.id
}

output "app_security_group_id" {
  description = "Security group ID for application instances"
  value       = aws_security_group.app.id
}

output "database_security_group_id" {
  description = "Security group ID for the database"
  value       = aws_security_group.database.id
}

# -------------------------------------------------------------
# Compute
# -------------------------------------------------------------
output "app_instance_ids" {
  description = "IDs of the application EC2 instances"
  value       = aws_instance.app[*].id
}

output "app_private_ips" {
  description = "Private IP addresses of application instances"
  value       = aws_instance.app[*].private_ip
}

# -------------------------------------------------------------
# Database
# -------------------------------------------------------------
output "rds_endpoint" {
  description = "RDS connection endpoint (hostname:port)"
  value       = aws_db_instance.main.endpoint
}

output "rds_database_name" {
  description = "Name of the database"
  value       = aws_db_instance.main.db_name
}

# Mark the ARN as sensitive since it can be used in IAM policies.
output "rds_arn" {
  description = "ARN of the RDS instance"
  value       = aws_db_instance.main.arn
  sensitive   = true
}

# -------------------------------------------------------------
# Storage
# -------------------------------------------------------------
output "s3_bucket_name" {
  description = "Name of the application data S3 bucket"
  value       = aws_s3_bucket.app_data.id
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket (for IAM policies)"
  value       = aws_s3_bucket.app_data.arn
}

# -------------------------------------------------------------
# Summary
# -------------------------------------------------------------
# A structured summary useful for dashboards and documentation.
output "infrastructure_summary" {
  description = "Summary of deployed infrastructure"
  value = {
    region          = var.aws_region
    environment     = var.environment
    vpc_id          = aws_vpc.main.id
    instance_count  = var.app_instance_count
    database        = aws_db_instance.main.endpoint
    storage_bucket  = aws_s3_bucket.app_data.id
  }
}
