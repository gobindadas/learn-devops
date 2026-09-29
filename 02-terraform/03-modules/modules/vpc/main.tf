# =============================================================
# Reusable VPC Module
# =============================================================
# This module creates a production-ready VPC with:
#   - Public and private subnets across multiple AZs
#   - Internet Gateway for public subnets
#   - NAT Gateway for private subnet outbound access
#   - Properly configured route tables
#
# WHY MODULES?
# -------------------------------------------
# Modules are Terraform's unit of code reuse. Without them,
# every team copies and pastes VPC code, leading to:
#   - Inconsistent networking across environments
#   - Security misconfigurations when someone forgets a setting
#   - Duplicated effort when a pattern needs updating
#
# With a shared module, you define the VPC pattern once and
# every team calls it with their specific parameters. A fix
# to the module propagates everywhere on the next apply.
#
# MODULE DESIGN PRINCIPLES (enterprise)
# -------------------------------------------
# 1. Single responsibility: one module = one concern (VPC,
#    not VPC + EC2 + RDS).
# 2. Sensible defaults: work out of the box for the common
#    case, but allow overrides.
# 3. Expose only what consumers need via outputs.
# 4. Version your modules (git tags or Terraform Registry).
# 5. Document inputs and outputs (terraform-docs can auto-
#    generate docs from variable/output descriptions).
#
# USAGE:
#   module "vpc" {
#     source       = "./modules/vpc"
#     project_name = "my-app"
#     environment  = "prod"
#     vpc_cidr     = "10.0.0.0/16"
#     az_count     = 3
#   }
# =============================================================

# -------------------------------------------------------------
# Data: available AZs in the current region
# -------------------------------------------------------------
data "aws_availability_zones" "available" {
  state = "available"
}

# -------------------------------------------------------------
# VPC
# -------------------------------------------------------------
resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.extra_tags, {
    Name = "${var.project_name}-${var.environment}-vpc"
  })
}

# -------------------------------------------------------------
# Internet Gateway
# -------------------------------------------------------------
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.extra_tags, {
    Name = "${var.project_name}-${var.environment}-igw"
  })
}

# -------------------------------------------------------------
# Public Subnets
# -------------------------------------------------------------
resource "aws_subnet" "public" {
  count = var.az_count

  vpc_id                  = aws_vpc.this.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = merge(var.extra_tags, {
    Name = "${var.project_name}-${var.environment}-public-${data.aws_availability_zones.available.names[count.index]}"
    Tier = "public"
  })
}

# -------------------------------------------------------------
# Private Subnets
# -------------------------------------------------------------
resource "aws_subnet" "private" {
  count = var.az_count

  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 100)
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = merge(var.extra_tags, {
    Name = "${var.project_name}-${var.environment}-private-${data.aws_availability_zones.available.names[count.index]}"
    Tier = "private"
  })
}

# -------------------------------------------------------------
# Elastic IP for NAT Gateway
# -------------------------------------------------------------
# Conditionally create the NAT Gateway. In dev/test you might
# skip it to save ~$32/month.
resource "aws_eip" "nat" {
  count  = var.enable_nat_gateway ? 1 : 0
  domain = "vpc"

  tags = merge(var.extra_tags, {
    Name = "${var.project_name}-${var.environment}-nat-eip"
  })

  depends_on = [aws_internet_gateway.this]
}

# -------------------------------------------------------------
# NAT Gateway
# -------------------------------------------------------------
resource "aws_nat_gateway" "this" {
  count = var.enable_nat_gateway ? 1 : 0

  allocation_id = aws_eip.nat[0].id
  subnet_id     = aws_subnet.public[0].id

  tags = merge(var.extra_tags, {
    Name = "${var.project_name}-${var.environment}-nat"
  })

  depends_on = [aws_internet_gateway.this]
}

# -------------------------------------------------------------
# Route Tables
# -------------------------------------------------------------

# Public route table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = merge(var.extra_tags, {
    Name = "${var.project_name}-${var.environment}-public-rt"
  })
}

# Private route table (routes through NAT if enabled)
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id

  # Only add the NAT route if a NAT Gateway exists.
  dynamic "route" {
    for_each = var.enable_nat_gateway ? [1] : []
    content {
      cidr_block     = "0.0.0.0/0"
      nat_gateway_id = aws_nat_gateway.this[0].id
    }
  }

  tags = merge(var.extra_tags, {
    Name = "${var.project_name}-${var.environment}-private-rt"
  })
}

# Route table associations
resource "aws_route_table_association" "public" {
  count = var.az_count

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  count = var.az_count

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}
