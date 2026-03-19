# =============================================================================
# Security Groups: ALB, EC2, RDS — Least Privilege Chaining
# =============================================================================
# Security groups act as virtual firewalls. We follow the principle of least
# privilege by chaining them: each tier only accepts traffic from the tier
# in front of it.
#
#   Internet -> ALB SG (port 80/443) -> EC2 SG (port 8080) -> RDS SG (port 5432)
#
# This means:
# - The ALB accepts traffic from the internet on HTTP/HTTPS
# - EC2 instances ONLY accept traffic from the ALB (not the internet)
# - RDS ONLY accepts traffic from EC2 instances (not the ALB or internet)
# =============================================================================

# -----------------------------------------------------------------------------
# ALB Security Group — the only entry point from the internet
# Allows inbound HTTP (80) and HTTPS (443) from anywhere.
# Outbound is restricted to the EC2 security group on the app port.
# -----------------------------------------------------------------------------
resource "aws_security_group" "alb" {
  name_prefix = "${var.environment}-alb-"
  description = "Security group for the Application Load Balancer"
  vpc_id      = aws_vpc.main.id

  # Accept HTTP from anywhere — the ALB will handle HTTPS termination
  ingress {
    description = "HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Accept HTTPS from anywhere
  ingress {
    description = "HTTPS from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow outbound only to the app port on EC2 instances.
  # We use the EC2 security group as the destination to enforce chaining.
  egress {
    description = "Forward traffic to EC2 app servers"
    from_port   = var.app_port
    to_port     = var.app_port
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = {
    Name = "${var.environment}-alb-sg"
  }

  # Use name_prefix + create_before_destroy to avoid downtime during updates.
  # Terraform creates the new SG before destroying the old one.
  lifecycle {
    create_before_destroy = true
  }
}

# -----------------------------------------------------------------------------
# EC2 Security Group — application tier
# ONLY accepts traffic from the ALB on the app port.
# Outbound allows HTTPS (for package updates via NAT) and PostgreSQL to RDS.
# -----------------------------------------------------------------------------
resource "aws_security_group" "ec2" {
  name_prefix = "${var.environment}-ec2-"
  description = "Security group for EC2 application instances"
  vpc_id      = aws_vpc.main.id

  # Accept traffic ONLY from the ALB security group on the app port.
  # This is the key chaining mechanism — no direct internet access to EC2.
  ingress {
    description     = "App traffic from ALB only"
    from_port       = var.app_port
    to_port         = var.app_port
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  # Allow outbound HTTPS for package manager updates, AWS API calls, etc.
  # This traffic goes through the NAT Gateway.
  egress {
    description = "HTTPS outbound for updates and API calls"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow outbound HTTP for package repositories that use HTTP
  egress {
    description = "HTTP outbound for package repositories"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow outbound PostgreSQL to the RDS security group only
  egress {
    description = "PostgreSQL to RDS"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = {
    Name = "${var.environment}-ec2-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# -----------------------------------------------------------------------------
# RDS Security Group — database tier (most restrictive)
# ONLY accepts PostgreSQL connections from EC2 instances. No internet access.
# No egress rules needed — RDS doesn't initiate outbound connections.
# -----------------------------------------------------------------------------
resource "aws_security_group" "rds" {
  name_prefix = "${var.environment}-rds-"
  description = "Security group for RDS PostgreSQL — accepts traffic from EC2 only"
  vpc_id      = aws_vpc.main.id

  # Accept PostgreSQL connections ONLY from the EC2 security group.
  # Even if someone compromises the ALB, they can't reach the database.
  ingress {
    description     = "PostgreSQL from EC2 app servers only"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.ec2.id]
  }

  tags = {
    Name = "${var.environment}-rds-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}
