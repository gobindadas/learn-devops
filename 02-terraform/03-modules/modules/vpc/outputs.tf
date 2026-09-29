# =============================================================
# VPC Module -- Outputs
# =============================================================
# Outputs are the module's "return values". The calling (root)
# module uses these to wire the VPC into other resources
# (EC2 instances, RDS, ECS clusters, etc.).
#
# Design rule: output everything a consumer might reasonably
# need. It is much easier to add an output than to fork a
# module because it does not expose what you need.
# =============================================================

output "vpc_id" {
  description = "ID of the created VPC"
  value       = aws_vpc.this.id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  description = "List of public subnet IDs"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "List of private subnet IDs"
  value       = aws_subnet.private[*].id
}

output "public_subnet_cidrs" {
  description = "List of public subnet CIDR blocks"
  value       = aws_subnet.public[*].cidr_block
}

output "private_subnet_cidrs" {
  description = "List of private subnet CIDR blocks"
  value       = aws_subnet.private[*].cidr_block
}

output "internet_gateway_id" {
  description = "ID of the Internet Gateway"
  value       = aws_internet_gateway.this.id
}

output "nat_gateway_id" {
  description = "ID of the NAT Gateway (empty string if disabled)"
  value       = var.enable_nat_gateway ? aws_nat_gateway.this[0].id : ""
}

output "public_route_table_id" {
  description = "ID of the public route table"
  value       = aws_route_table.public.id
}

output "private_route_table_id" {
  description = "ID of the private route table"
  value       = aws_route_table.private.id
}

output "availability_zones" {
  description = "List of AZs the subnets are deployed in"
  value       = slice(data.aws_availability_zones.available.names, 0, var.az_count)
}
