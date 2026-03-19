# =============================================================================
# Networking: VPC, Subnets, Internet Gateway, NAT Gateway, Route Tables
# =============================================================================
# This file creates the entire network foundation for the three-tier app.
# The design uses 2 AZs for high availability, with public subnets for the
# ALB and NAT Gateway, and private subnets for EC2 instances and RDS.
#
# Traffic flow:
#   Internet -> IGW -> Public Subnets (ALB) -> Private Subnets (EC2) -> RDS
#   EC2 outbound -> NAT Gateway -> Internet (for updates, API calls, etc.)
# =============================================================================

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
      Project     = "three-tier-app"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

# Fetch the available AZs in the selected region so we don't hardcode them.
# This makes the config portable across regions.
data "aws_availability_zones" "available" {
  state = "available"
}

# Fetch the latest Amazon Linux 2023 AMI so we always deploy on a patched image.
# Using a data source instead of hardcoding an AMI ID means this works across
# regions and stays current.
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

# -----------------------------------------------------------------------------
# VPC — the isolated network boundary for all resources
# -----------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true   # Required for RDS DNS resolution
  enable_dns_hostnames = true   # Required for public DNS names on EC2 instances

  tags = {
    Name = "${var.environment}-vpc"
  }
}

# -----------------------------------------------------------------------------
# Public Subnets — host the ALB and NAT Gateway
# These have direct internet access via the Internet Gateway.
# -----------------------------------------------------------------------------
resource "aws_subnet" "public" {
  count = 2

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.environment}-public-${data.aws_availability_zones.available.names[count.index]}"
    Tier = "public"
  }
}

# -----------------------------------------------------------------------------
# Private Subnets — host EC2 instances (app tier) and RDS (data tier)
# These have NO direct internet access. Outbound traffic goes through NAT.
# This is a security best practice: app servers are not directly reachable.
# -----------------------------------------------------------------------------
resource "aws_subnet" "private" {
  count = 2

  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 10)
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = {
    Name = "${var.environment}-private-${data.aws_availability_zones.available.names[count.index]}"
    Tier = "private"
  }
}

# -----------------------------------------------------------------------------
# Internet Gateway — allows resources in public subnets to reach the internet
# and allows internet users to reach the ALB.
# -----------------------------------------------------------------------------
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.environment}-igw"
  }
}

# -----------------------------------------------------------------------------
# Elastic IP for NAT Gateway — a static public IP so outbound traffic from
# private subnets always comes from the same IP. Useful for allowlisting.
# -----------------------------------------------------------------------------
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "${var.environment}-nat-eip"
  }

  # The IGW must exist before we can allocate a VPC EIP
  depends_on = [aws_internet_gateway.main]
}

# -----------------------------------------------------------------------------
# NAT Gateway — allows EC2 instances in private subnets to reach the internet
# (for package updates, API calls) without being directly reachable from the
# internet. Placed in a public subnet so it can route through the IGW.
#
# NOTE: NAT Gateway costs ~$32/month + data transfer. For dev environments,
# consider using a NAT instance (t3.micro) to save money.
# -----------------------------------------------------------------------------
resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id

  tags = {
    Name = "${var.environment}-nat-gw"
  }

  depends_on = [aws_internet_gateway.main]
}

# -----------------------------------------------------------------------------
# Route Tables — control where network traffic is directed
# -----------------------------------------------------------------------------

# Public route table: routes internet-bound traffic through the IGW
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.environment}-public-rt"
  }
}

# Associate each public subnet with the public route table
resource "aws_route_table_association" "public" {
  count = 2

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# Private route table: routes internet-bound traffic through the NAT Gateway
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name = "${var.environment}-private-rt"
  }
}

# Associate each private subnet with the private route table
resource "aws_route_table_association" "private" {
  count = 2

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}
