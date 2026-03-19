# LAB: Deploy a Three-Tier AWS Application

## Topic: Complete VPC + ALB + EC2 + RDS architecture deployment with Terraform

---

## WHY THIS MATTERS

This is the lab where everything comes together. You have learned VPC networking, EC2 compute, RDS databases, S3 storage, IAM permissions, modules, and variables in isolation. Now you will wire them all together into a production-style three-tier architecture.

This is the architecture pattern used by thousands of companies worldwide: a load balancer in the public tier, application servers in the private tier, and a database in an isolated tier. Building it once from scratch in Terraform gives you the muscle memory to do it again, faster, on day one of a real project.

---

## Prerequisites

Before starting this lab, ensure you have:

- **Terraform >= 1.5** installed
- **AWS CLI** configured with credentials
- **An AWS account** with permissions for VPC, EC2, RDS, S3, IAM, ALB resources
- Completed lessons on VPC, EC2/ALB, RDS/S3/IAM
- Approximately **$2-5 in AWS budget** (RDS and NAT Gateway incur hourly charges)

### Verify Your Setup

```bash
terraform version
aws sts get-caller-identity

mkdir -p ~/terraform-labs/lab-three-tier && cd ~/terraform-labs/lab-three-tier
```

---

## Lab Overview

```mermaid
graph TD
    A["Exercise 1<br>Project Structure"] --> B["Exercise 2<br>VPC + Networking"]
    B --> C["Exercise 3<br>Security Groups"]
    C --> D["Exercise 4<br>RDS Database"]
    D --> E["Exercise 5<br>EC2 + ALB"]
    E --> F["Exercise 6<br>S3 + IAM"]
    F --> G["Exercise 7<br>Verification"]
    G --> H["Cleanup"]

    style A fill:#ff9900,stroke:#232f3e,color:#fff
    style B fill:#ff9900,stroke:#232f3e,color:#fff
    style C fill:#ff9900,stroke:#232f3e,color:#fff
    style D fill:#ff9900,stroke:#232f3e,color:#fff
    style E fill:#ff9900,stroke:#232f3e,color:#fff
    style F fill:#ff9900,stroke:#232f3e,color:#fff
    style G fill:#ff9900,stroke:#232f3e,color:#fff
    style H fill:#d13212,stroke:#232f3e,color:#fff
```

---

## Target Architecture

```mermaid
graph TB
    Internet["Internet / Users"]

    subgraph VPC["VPC 10.0.0.0/16"]
        subgraph Public["Public Subnets"]
            ALB["Application Load Balancer"]
            NAT["NAT Gateway"]
        end

        subgraph Private["Private App Subnets"]
            ASG["Auto Scaling Group"]
            EC2_1["EC2 App 1"]
            EC2_2["EC2 App 2"]
            ASG --> EC2_1
            ASG --> EC2_2
        end

        subgraph Database["Private DB Subnets"]
            RDS["RDS PostgreSQL<br>(Multi-AZ)"]
        end
    end

    S3["S3 Bucket<br>(static assets)"]
    IAM["IAM Role<br>(EC2 permissions)"]

    Internet --> ALB
    ALB --> EC2_1
    ALB --> EC2_2
    EC2_1 --> RDS
    EC2_2 --> RDS
    EC2_1 --> S3
    EC2_2 --> S3
    EC2_1 -.-> NAT
    EC2_2 -.-> NAT
    NAT --> Internet
    IAM -.-> EC2_1
    IAM -.-> EC2_2

    style VPC fill:#232f3e,stroke:#ff9900,color:#fff
    style Public fill:#1b660f,stroke:#fff,color:#fff
    style Private fill:#3b48cc,stroke:#fff,color:#fff
    style Database fill:#7b42bc,stroke:#fff,color:#fff
    style ALB fill:#ff9900,stroke:#232f3e,color:#fff
    style RDS fill:#3b48cc,stroke:#232f3e,color:#fff
    style S3 fill:#ff9900,stroke:#232f3e,color:#fff
```

---

## Exercise 1: Project Structure

### Step 1: Create Files

```bash
cd ~/terraform-labs/lab-three-tier

touch main.tf variables.tf outputs.tf \
      vpc.tf security_groups.tf \
      compute.tf database.tf \
      storage.tf iam.tf
```

### Step 2: Create main.tf

```hcl
terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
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
      Lab         = "three-tier-app"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_caller_identity" "current" {}

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  azs         = slice(data.aws_availability_zones.available.names, 0, 2)
}
```

### Step 3: Create variables.tf

```hcl
variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "threetier"
}

variable "environment" {
  description = "Environment (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "desired_capacity" {
  description = "Desired number of app instances"
  type        = number
  default     = 2
}

variable "min_size" {
  description = "Minimum number of app instances"
  type        = number
  default     = 1
}

variable "max_size" {
  description = "Maximum number of app instances"
  type        = number
  default     = 4
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.micro"
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = "appdb"
}

variable "db_username" {
  description = "Database master username"
  type        = string
  default     = "appadmin"
}
```

---

## Exercise 2: VPC and Networking

### Create vpc.tf

```hcl
# ============================================
# VPC
# ============================================
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = { Name = "${local.name_prefix}-vpc" }
}

# ============================================
# Subnets
# ============================================

# Public subnets (ALB + NAT Gateway)
resource "aws_subnet" "public" {
  count = length(local.azs)

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index + 1)
  availability_zone       = local.azs[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "${local.name_prefix}-public-${local.azs[count.index]}"
    Tier = "public"
  }
}

# Private app subnets (EC2 instances)
resource "aws_subnet" "private_app" {
  count = length(local.azs)

  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 11)
  availability_zone = local.azs[count.index]

  tags = {
    Name = "${local.name_prefix}-private-app-${local.azs[count.index]}"
    Tier = "private-app"
  }
}

# Private database subnets (RDS)
resource "aws_subnet" "private_db" {
  count = length(local.azs)

  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 21)
  availability_zone = local.azs[count.index]

  tags = {
    Name = "${local.name_prefix}-private-db-${local.azs[count.index]}"
    Tier = "private-db"
  }
}

# ============================================
# Internet Gateway
# ============================================
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${local.name_prefix}-igw" }
}

# ============================================
# NAT Gateway
# ============================================
resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "${local.name_prefix}-nat-eip" }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id
  tags          = { Name = "${local.name_prefix}-nat-gw" }
  depends_on    = [aws_internet_gateway.main]
}

# ============================================
# Route Tables
# ============================================

# Public route table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "${local.name_prefix}-public-rt" }
}

resource "aws_route_table_association" "public" {
  count          = length(local.azs)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# Private route table (shared by app and db subnets)
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = { Name = "${local.name_prefix}-private-rt" }
}

resource "aws_route_table_association" "private_app" {
  count          = length(local.azs)
  subnet_id      = aws_subnet.private_app[count.index].id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "private_db" {
  count          = length(local.azs)
  subnet_id      = aws_subnet.private_db[count.index].id
  route_table_id = aws_route_table.private.id
}
```

---

## Exercise 3: Security Groups

### Create security_groups.tf

```hcl
# ============================================
# ALB Security Group
# ============================================
resource "aws_security_group" "alb" {
  name        = "${local.name_prefix}-alb-sg"
  description = "Security group for Application Load Balancer"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${local.name_prefix}-alb-sg" }
}

# ============================================
# App Security Group
# ============================================
resource "aws_security_group" "app" {
  name        = "${local.name_prefix}-app-sg"
  description = "Security group for app instances"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "HTTP from ALB only"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${local.name_prefix}-app-sg" }
}

# ============================================
# Database Security Group
# ============================================
resource "aws_security_group" "database" {
  name        = "${local.name_prefix}-db-sg"
  description = "Security group for RDS"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "PostgreSQL from app tier only"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${local.name_prefix}-db-sg" }
}
```

### Security Group Chain

```mermaid
graph LR
    Internet["Internet<br>0.0.0.0/0"] -->|"Port 80/443"| ALB_SG["ALB SG"]
    ALB_SG -->|"Port 80<br>Source: ALB SG"| App_SG["App SG"]
    App_SG -->|"Port 5432<br>Source: App SG"| DB_SG["Database SG"]

    style ALB_SG fill:#ff9900,stroke:#232f3e,color:#fff
    style App_SG fill:#1b660f,stroke:#232f3e,color:#fff
    style DB_SG fill:#3b48cc,stroke:#232f3e,color:#fff
```

---

## Exercise 4: RDS Database

### Create database.tf

```hcl
# ============================================
# Random password for the database
# ============================================
resource "random_password" "db_password" {
  length           = 32
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

# ============================================
# DB Subnet Group
# ============================================
resource "aws_db_subnet_group" "main" {
  name       = "${local.name_prefix}-db-subnet-group"
  subnet_ids = aws_subnet.private_db[*].id

  tags = { Name = "${local.name_prefix}-db-subnet-group" }
}

# ============================================
# RDS Instance
# ============================================
resource "aws_db_instance" "main" {
  identifier = "${local.name_prefix}-postgres"

  engine               = "postgres"
  engine_version       = "15.4"
  instance_class       = var.db_instance_class

  allocated_storage     = 20
  max_allocated_storage = 50
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = var.db_name
  username = var.db_username
  password = random_password.db_password.result

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.database.id]
  publicly_accessible    = false

  multi_az = false  # Set to true for prod

  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  skip_final_snapshot = true  # Set to false for prod
  deletion_protection = false # Set to true for prod

  performance_insights_enabled = true

  tags = { Name = "${local.name_prefix}-postgres" }
}

# ============================================
# Store DB credentials in SSM
# ============================================
resource "aws_ssm_parameter" "db_endpoint" {
  name  = "/${var.environment}/${var.project_name}/db/endpoint"
  type  = "String"
  value = aws_db_instance.main.endpoint
}

resource "aws_ssm_parameter" "db_password" {
  name  = "/${var.environment}/${var.project_name}/db/password"
  type  = "SecureString"
  value = random_password.db_password.result
}
```

### Apply and Wait

```bash
terraform init
terraform plan

# First apply — this will take 10-15 minutes (RDS creation is slow)
terraform apply -auto-approve

# You can check RDS creation progress:
aws rds describe-db-instances \
  --db-instance-identifier "${TF_VAR_project_name:-threetier}-${TF_VAR_environment:-dev}-postgres" \
  --query 'DBInstances[0].DBInstanceStatus'
```

---

## Exercise 5: EC2 + ALB

### Create compute.tf

```hcl
# ============================================
# AMI Lookup
# ============================================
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

# ============================================
# Launch Template
# ============================================
resource "aws_launch_template" "app" {
  name_prefix   = "${local.name_prefix}-app-"
  image_id      = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type

  network_interfaces {
    associate_public_ip_address = false
    security_groups             = [aws_security_group.app.id]
  }

  iam_instance_profile {
    name = aws_iam_instance_profile.app.name
  }

  user_data = base64encode(<<-EOF
    #!/bin/bash
    set -euxo pipefail
    exec > >(tee /var/log/user-data.log) 2>&1

    # Install packages
    yum update -y
    yum install -y httpd jq

    # Get instance metadata
    TOKEN=$(curl -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
    INSTANCE_ID=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id)
    AZ=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/availability-zone)

    # Create health check endpoint
    mkdir -p /var/www/html
    echo "OK" > /var/www/html/health

    # Create main page
    cat > /var/www/html/index.html <<HTMLEOF
    <!DOCTYPE html>
    <html>
    <head><title>${local.name_prefix} App</title></head>
    <body style="font-family: sans-serif; max-width: 600px; margin: 50px auto;">
      <h1>Three-Tier App</h1>
      <table border="1" cellpadding="8">
        <tr><td><b>Environment</b></td><td>${var.environment}</td></tr>
        <tr><td><b>Instance ID</b></td><td>$INSTANCE_ID</td></tr>
        <tr><td><b>Availability Zone</b></td><td>$AZ</td></tr>
        <tr><td><b>Instance Type</b></td><td>${var.instance_type}</td></tr>
        <tr><td><b>DB Endpoint</b></td><td>${aws_db_instance.main.endpoint}</td></tr>
      </table>
    </body>
    </html>
    HTMLEOF

    # Start Apache
    systemctl enable httpd
    systemctl start httpd
    echo "Bootstrap complete"
  EOF
  )

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${local.name_prefix}-app"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# ============================================
# Auto Scaling Group
# ============================================
resource "aws_autoscaling_group" "app" {
  name                = "${local.name_prefix}-app-asg"
  desired_capacity    = var.desired_capacity
  min_size            = var.min_size
  max_size            = var.max_size
  vpc_zone_identifier = aws_subnet.private_app[*].id
  target_group_arns   = [aws_lb_target_group.app.arn]

  health_check_type         = "ELB"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.app.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${local.name_prefix}-app"
    propagate_at_launch = true
  }
}

# ============================================
# Application Load Balancer
# ============================================
resource "aws_lb" "app" {
  name               = "${local.name_prefix}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = aws_subnet.public[*].id

  tags = { Name = "${local.name_prefix}-alb" }
}

# Target Group
resource "aws_lb_target_group" "app" {
  name     = "${local.name_prefix}-app-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.main.id

  health_check {
    enabled             = true
    path                = "/health"
    port                = "traffic-port"
    healthy_threshold   = 3
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 30
    matcher             = "200"
  }

  tags = { Name = "${local.name_prefix}-app-tg" }
}

# Listener
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

# Scaling Policy
resource "aws_autoscaling_policy" "cpu" {
  name                   = "${local.name_prefix}-cpu-target"
  autoscaling_group_name = aws_autoscaling_group.app.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 70.0
  }
}
```

---

## Exercise 6: S3 + IAM

### Create iam.tf

```hcl
# ============================================
# IAM Role for EC2
# ============================================
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "app" {
  name               = "${local.name_prefix}-app-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

data "aws_iam_policy_document" "app_permissions" {
  statement {
    sid    = "S3Access"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:ListBucket"
    ]
    resources = [
      aws_s3_bucket.assets.arn,
      "${aws_s3_bucket.assets.arn}/*"
    ]
  }

  statement {
    sid    = "SSMAccess"
    effect = "Allow"
    actions = [
      "ssm:GetParameter",
      "ssm:GetParameters",
      "ssm:GetParametersByPath"
    ]
    resources = [
      "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter/${var.environment}/${var.project_name}/*"
    ]
  }

  statement {
    sid    = "CloudWatchLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:*"]
  }
}

resource "aws_iam_role_policy" "app" {
  name   = "${local.name_prefix}-app-policy"
  role   = aws_iam_role.app.id
  policy = data.aws_iam_policy_document.app_permissions.json
}

resource "aws_iam_instance_profile" "app" {
  name = "${local.name_prefix}-app-profile"
  role = aws_iam_role.app.name
}
```

### Create storage.tf

```hcl
# ============================================
# S3 Bucket for Application Assets
# ============================================
resource "aws_s3_bucket" "assets" {
  bucket = "${local.name_prefix}-assets-${data.aws_caller_identity.current.account_id}"

  tags = { Name = "${local.name_prefix}-assets" }
}

resource "aws_s3_bucket_versioning" "assets" {
  bucket = aws_s3_bucket.assets.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "assets" {
  bucket = aws_s3_bucket.assets.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "assets" {
  bucket = aws_s3_bucket.assets.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
```

---

## Exercise 7: Outputs and Verification

### Create outputs.tf

```hcl
# ============================================
# VPC Outputs
# ============================================
output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = aws_subnet.public[*].id
}

output "private_app_subnet_ids" {
  description = "Private app subnet IDs"
  value       = aws_subnet.private_app[*].id
}

# ============================================
# ALB Outputs
# ============================================
output "alb_dns_name" {
  description = "ALB DNS name — access the app here"
  value       = aws_lb.app.dns_name
}

output "app_url" {
  description = "Application URL"
  value       = "http://${aws_lb.app.dns_name}"
}

# ============================================
# Database Outputs
# ============================================
output "db_endpoint" {
  description = "RDS endpoint"
  value       = aws_db_instance.main.endpoint
}

output "db_name" {
  description = "Database name"
  value       = aws_db_instance.main.db_name
}

# ============================================
# S3 Outputs
# ============================================
output "s3_bucket_name" {
  description = "S3 bucket name"
  value       = aws_s3_bucket.assets.id
}

# ============================================
# Summary
# ============================================
output "deployment_summary" {
  description = "Summary of the deployment"
  value = <<-EOT

    ========================================
     THREE-TIER APP DEPLOYMENT SUMMARY
    ========================================
     Environment:    ${var.environment}
     VPC CIDR:       ${var.vpc_cidr}
     App URL:        http://${aws_lb.app.dns_name}
     Instance Type:  ${var.instance_type}
     Desired Count:  ${var.desired_capacity}
     DB Endpoint:    ${aws_db_instance.main.endpoint}
     S3 Bucket:      ${aws_s3_bucket.assets.id}
    ========================================
  EOT
}
```

### Apply Everything

```bash
terraform plan

# Apply (10-15 minutes for RDS)
terraform apply -auto-approve

# Get the app URL
terraform output app_url
```

### Verify the Application

```bash
# Wait for instances to become healthy (2-3 minutes after apply)
ALB_URL=$(terraform output -raw alb_dns_name)

# Test the health endpoint
curl http://$ALB_URL/health

# Test the main page
curl http://$ALB_URL/

# Hit it multiple times to see different instance IDs (load balancing)
for i in {1..5}; do
  curl -s http://$ALB_URL/ | grep "Instance ID"
done
```

### Verify in AWS Console

```bash
# Check target group health
aws elbv2 describe-target-health \
  --target-group-arn $(aws elbv2 describe-target-groups \
    --names "${TF_VAR_project_name:-threetier}-${TF_VAR_environment:-dev}-app-tg" \
    --query 'TargetGroups[0].TargetGroupArn' --output text) \
  --query 'TargetHealthDescriptions[].{ID:Target.Id,Health:TargetHealth.State}' \
  --output table

# Check ASG
aws autoscaling describe-auto-scaling-groups \
  --auto-scaling-group-names "${TF_VAR_project_name:-threetier}-${TF_VAR_environment:-dev}-app-asg" \
  --query 'AutoScalingGroups[0].{Desired:DesiredCapacity,Min:MinSize,Max:MaxSize,Instances:Instances[*].{ID:InstanceId,Health:HealthStatus}}' \
  --output yaml
```

---

## Cleanup

**CRITICAL**: This lab creates resources that incur hourly charges (RDS, NAT Gateway, ALB, EC2).

```bash
# Destroy everything
terraform destroy -auto-approve

# This takes 5-10 minutes (RDS deletion is slow)

# Verify no resources remain
terraform state list
# Should return nothing

# Verify in AWS
aws rds describe-db-instances \
  --query 'DBInstances[?DBInstanceIdentifier==`threetier-dev-postgres`].DBInstanceStatus' \
  --output text
# Should return nothing or "deleting"

# Clean up local files
cd ~ && rm -rf ~/terraform-labs/lab-three-tier
```

### If Destroy Gets Stuck

```bash
# If RDS has deletion_protection enabled:
# 1. Disable it in the config
# 2. Apply
# 3. Then destroy

# If the VPC cannot be deleted (dependencies):
# Check for lingering ENIs, security groups, or endpoints
aws ec2 describe-network-interfaces \
  --filters "Name=vpc-id,Values=$(terraform output -raw vpc_id)" \
  --query 'NetworkInterfaces[].{ID:NetworkInterfaceId,Description:Description}'
```

---

## Troubleshooting

| Problem | Cause | Solution |
|---------|-------|----------|
| ALB returns 502 | Instances not healthy yet | Wait 3-5 minutes, check target group health |
| RDS creation timeout | RDS takes 10-15 min | Wait; check AWS console for progress |
| Instances stuck in "unhealthy" | user_data script failed | Check `/var/log/user-data.log` on the instance |
| Cannot connect to RDS from app | SG chain broken | Verify app SG → DB SG rule |
| S3 access denied | IAM policy not applied | Check instance profile attachment |
| terraform destroy fails | Dependencies | Try targeted destroy: `terraform destroy -target=aws_autoscaling_group.app` first |

---

## Key Takeaways

1. **Three-tier architecture is the industry standard** — Public tier (ALB), private app tier (EC2/ASG), and private data tier (RDS) provides defense in depth and clear separation of concerns.

2. **Security groups chain together** — Internet can reach ALB only. ALB can reach App only. App can reach DB only. No shortcuts.

3. **RDS belongs in private subnets** — `publicly_accessible = false` is non-negotiable for production. Applications reach the database through the VPC, not the internet.

4. **IAM roles replace hardcoded credentials** — EC2 instances assume roles via instance profiles. No access keys stored on disk.

5. **user_data bootstraps, ASG maintains** — The launch template defines what an instance looks like. The ASG ensures the right number are always running.

6. **Always clean up lab resources** — RDS (~$15/mo), NAT Gateway (~$32/mo), ALB (~$16/mo), and EC2 instances all incur ongoing charges.

---

## What Comes Next

In the next lesson, we explore **GCP Infrastructure with Terraform** — deploying the same types of resources (VPC, compute, database, storage, IAM) on Google Cloud Platform, and mapping AWS concepts to their GCP equivalents.
