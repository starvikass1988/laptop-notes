# =============================================================================
# Database: RDS PostgreSQL Instance + DB Subnet Group
# =============================================================================
# The database tier runs in private subnets with no internet access.
# It only accepts connections from the EC2 security group on port 5432.
#
# Key design decisions:
# - Multi-AZ is optional (enabled for prod, disabled for dev to save cost)
# - Automated backups with configurable retention
# - Encryption at rest using AWS-managed keys
# - No public accessibility — only reachable from within the VPC
# =============================================================================

# -----------------------------------------------------------------------------
# DB Subnet Group — tells RDS which subnets to use
# RDS requires subnets in at least 2 AZs for Multi-AZ deployments.
# We use the same private subnets as EC2 for simplicity, but in a larger
# setup you might create dedicated database subnets.
# -----------------------------------------------------------------------------
resource "aws_db_subnet_group" "main" {
  name_prefix = "${var.environment}-db-"
  subnet_ids  = aws_subnet.private[*].id
  description = "Database subnet group spanning private subnets in 2 AZs"

  tags = {
    Name = "${var.environment}-db-subnet-group"
  }
}

# -----------------------------------------------------------------------------
# RDS PostgreSQL Instance
# This is the managed database service. AWS handles patching, backups,
# failover (if Multi-AZ), and monitoring.
# -----------------------------------------------------------------------------
resource "aws_db_instance" "main" {
  identifier_prefix = "${var.environment}-postgres-"

  # Engine configuration
  engine               = "postgres"
  engine_version       = var.db_engine_version
  instance_class       = var.db_instance_class
  allocated_storage    = var.db_allocated_storage
  max_allocated_storage = var.db_max_allocated_storage  # Enables storage autoscaling

  # Database configuration
  db_name  = var.db_name
  username = var.db_username
  password = var.db_password  # Sensitive — passed via tfvars or env var
  port     = 5432

  # Network configuration — private subnets, no public access
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false  # CRITICAL: never expose RDS to the internet

  # High availability — Multi-AZ creates a standby replica in another AZ.
  # Automatic failover if the primary fails. Doubles the cost.
  multi_az = var.db_multi_az

  # Backup configuration
  backup_retention_period = var.db_backup_retention_days
  backup_window           = "03:00-04:00"          # UTC, during low traffic
  maintenance_window      = "Mon:04:00-Mon:05:00"  # After backup window

  # Encryption at rest — always enable this. Uses AWS-managed key (free).
  storage_encrypted = true
  storage_type      = "gp3"

  # Performance Insights — free tier includes 7 days of retention.
  # Invaluable for diagnosing slow queries.
  performance_insights_enabled          = true
  performance_insights_retention_period = 7

  # Prevent accidental deletion. Must be disabled before terraform destroy.
  deletion_protection = var.environment == "prod" ? true : false

  # Skip the final snapshot in dev (faster cleanup). Always take one in prod.
  skip_final_snapshot       = var.environment != "prod"
  final_snapshot_identifier = var.environment == "prod" ? "${var.environment}-final-snapshot" : null

  # Apply changes immediately in dev, during maintenance window in prod
  apply_immediately = var.environment != "prod"

  tags = {
    Name = "${var.environment}-postgres"
  }
}
