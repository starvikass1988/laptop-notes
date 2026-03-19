# =============================================================================
# AWS Module: VPC + EC2 + S3
# =============================================================================
# This module creates a minimal but functional AWS deployment:
# - A VPC with one public subnet (for the EC2 instance)
# - An EC2 instance running a simple web server
# - An S3 bucket for asset/object storage
#
# This mirrors the GCP module to demonstrate equivalent infrastructure
# across clouds.
# =============================================================================

# Fetch the latest Amazon Linux 2023 AMI for the current region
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

# Fetch available AZs so we don't hardcode zone names
data "aws_availability_zones" "available" {
  state = "available"
}

# -----------------------------------------------------------------------------
# VPC — isolated network for our AWS resources
# AWS equivalent of a GCP VPC network
# -----------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-${var.environment}-vpc"
  }
}

# Public subnet — the EC2 instance needs a public IP to be reachable.
# In a production setup, you'd use private subnets + a load balancer.
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 1)
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-${var.environment}-public"
  }
}

# Internet Gateway — required for the public subnet to reach the internet.
# GCP equivalent: default internet routing on VPC.
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-${var.environment}-igw"
  }
}

# Route table + association — direct internet traffic through the IGW
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# -----------------------------------------------------------------------------
# Security Group — firewall rules for the EC2 instance
# GCP equivalent: firewall rules on the VPC network
# -----------------------------------------------------------------------------
resource "aws_security_group" "instance" {
  name_prefix = "${var.project_name}-${var.environment}-"
  description = "Allow HTTP and SSH access to the EC2 instance"
  vpc_id      = aws_vpc.main.id

  # Allow HTTP from anywhere so we can test the web server
  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow SSH for administration. In production, restrict this to your IP
  # or use AWS Session Manager instead.
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow all outbound traffic for updates and external API calls
  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# -----------------------------------------------------------------------------
# EC2 Instance — runs the application
# GCP equivalent: Compute Engine instance
# -----------------------------------------------------------------------------
resource "aws_instance" "app" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.instance.id]

  # Simple user data script to start a web server for testing
  user_data = base64encode(<<-SCRIPT
    #!/bin/bash
    dnf install -y httpd
    echo "<h1>Hello from AWS (${var.environment})</h1><p>Region: $(curl -s http://169.254.169.254/latest/meta-data/placement/region)</p>" > /var/www/html/index.html
    systemctl enable httpd
    systemctl start httpd
  SCRIPT
  )

  # IMDSv2 for security (prevents SSRF-based credential theft)
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-instance"
  }
}

# -----------------------------------------------------------------------------
# S3 Bucket — object storage for application assets
# GCP equivalent: Cloud Storage (GCS) bucket
# -----------------------------------------------------------------------------
resource "aws_s3_bucket" "assets" {
  bucket_prefix = "${var.bucket_prefix}-"
  force_destroy = true

  tags = {
    Name = "${var.project_name}-${var.environment}-assets"
  }
}

# Enable versioning to protect against accidental deletions
resource "aws_s3_bucket_versioning" "assets" {
  bucket = aws_s3_bucket.assets.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Block all public access — assets are accessed by the application, not users
resource "aws_s3_bucket_public_access_block" "assets" {
  bucket = aws_s3_bucket.assets.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Encrypt all objects at rest
resource "aws_s3_bucket_server_side_encryption_configuration" "assets" {
  bucket = aws_s3_bucket.assets.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}
