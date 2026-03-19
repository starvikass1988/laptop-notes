# =============================================================================
# Reusable Database Module
# =============================================================================
# Creates a production-ready RDS PostgreSQL deployment with:
# - DB subnet group spanning private subnets
# - Security group accepting traffic only from compute instances
# - Configurable Multi-AZ, backups, encryption, and performance insights
#
# The module enforces security best practices:
# - Never publicly accessible
# - Always encrypted at rest
# - Password marked as sensitive
# =============================================================================

# -----------------------------------------------------------------------------
# Security Group — restricts database access to compute instances only
# The source security group ID comes from the compute module, enforcing
# the principle of least privilege through SG chaining.
# -----------------------------------------------------------------------------
resource "aws_security_group" "database" {
  name_prefix = "${var.name_prefix}-db-"
  description = "RDS security group — accepts PostgreSQL from compute instances only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from compute instances"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.compute_security_group_id]
  }

  # No egress rules — RDS doesn't initiate outbound connections

  tags = {
    Name        = "${var.name_prefix}-db-sg"
    Environment = var.environment
  }

  lifecycle {
    create_before_destroy = true
  }
}

# -----------------------------------------------------------------------------
# DB Subnet Group — tells RDS which subnets to deploy in
# Must span at least 2 AZs for Multi-AZ support.
# -----------------------------------------------------------------------------
resource "aws_db_subnet_group" "this" {
  name_prefix = "${var.name_prefix}-"
  subnet_ids  = var.private_subnet_ids
  description = "Database subnet group for ${var.name_prefix}"

  tags = {
    Name        = "${var.name_prefix}-db-subnet-group"
    Environment = var.environment
  }
}

# -----------------------------------------------------------------------------
# RDS Parameter Group — allows customizing PostgreSQL settings
# Using a custom parameter group means we can tune the database without
# recreating the instance.
# -----------------------------------------------------------------------------
resource "aws_db_parameter_group" "this" {
  name_prefix = "${var.name_prefix}-pg15-"
  family      = "postgres15"
  description = "Custom PostgreSQL 15 parameter group for ${var.name_prefix}"

  # Log slow queries for performance analysis
  parameter {
    name  = "log_min_duration_statement"
    value = var.slow_query_log_ms
  }

  # Log connections and disconnections for audit
  parameter {
    name  = "log_connections"
    value = "1"
  }

  parameter {
    name  = "log_disconnections"
    value = "1"
  }

  tags = {
    Name        = "${var.name_prefix}-db-params"
    Environment = var.environment
  }

  lifecycle {
    create_before_destroy = true
  }
}

# -----------------------------------------------------------------------------
# RDS PostgreSQL Instance
# AWS manages patching, backups, failover, and monitoring.
# -----------------------------------------------------------------------------
resource "aws_db_instance" "this" {
  identifier_prefix = "${var.name_prefix}-pg-"

  # Engine
  engine               = "postgres"
  engine_version       = var.engine_version
  instance_class       = var.instance_class
  parameter_group_name = aws_db_parameter_group.this.name

  # Storage
  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true  # Always encrypt at rest

  # Database
  db_name  = var.db_name
  username = var.db_username
  password = var.db_password
  port     = 5432

  # Network — private subnets, no public access
  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.database.id]
  publicly_accessible    = false

  # High availability
  multi_az = var.multi_az

  # Backups
  backup_retention_period = var.backup_retention_period
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  # Monitoring
  performance_insights_enabled          = true
  performance_insights_retention_period = 7

  # Lifecycle
  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = !var.deletion_protection
  final_snapshot_identifier = var.deletion_protection ? "${var.name_prefix}-final-snapshot" : null
  apply_immediately         = !var.deletion_protection

  tags = {
    Name        = "${var.name_prefix}-postgres"
    Environment = var.environment
  }
}
