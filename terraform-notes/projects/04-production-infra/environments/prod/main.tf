# =============================================================================
# Prod Environment — calls shared modules with production-grade settings
# =============================================================================
# This environment uses:
# - NAT Gateway per AZ (high availability — if one AZ fails, others still work)
# - Larger instance types with more replicas
# - Multi-AZ RDS (automatic failover)
# - Deletion protection everywhere (prevents accidental destruction)
# - VPC flow logs enabled (security compliance)
# - Detailed monitoring (1-minute CloudWatch metrics)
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
      Project     = var.project_name
      Environment = "prod"
      ManagedBy   = "terraform"
    }
  }
}

# -----------------------------------------------------------------------------
# VPC Module — HA NAT gateways + flow logs for security compliance
# -----------------------------------------------------------------------------
module "vpc" {
  source = "../../modules/vpc"

  name_prefix        = "${var.project_name}-prod"
  environment        = "prod"
  vpc_cidr           = var.vpc_cidr
  az_count           = var.az_count
  single_nat_gateway = false  # One NAT per AZ for HA — if AZ-a fails, AZ-b still has outbound

  enable_flow_logs        = true  # Required for security compliance (PCI-DSS, HIPAA, SOC2)
  flow_log_retention_days = 90    # 90 days for audit trails
}

# -----------------------------------------------------------------------------
# Compute Module — bigger instances, more replicas, deletion protection
# -----------------------------------------------------------------------------
module "compute" {
  source = "../../modules/compute"

  name_prefix        = "${var.project_name}-prod"
  environment        = "prod"
  vpc_id             = module.vpc.vpc_id
  vpc_cidr           = module.vpc.vpc_cidr
  public_subnet_ids  = module.vpc.public_subnet_ids
  private_subnet_ids = module.vpc.private_subnet_ids

  instance_type    = var.instance_type
  desired_capacity = var.asg_desired_capacity
  min_size         = var.asg_min_size
  max_size         = var.asg_max_size
  app_port         = var.app_port

  enable_deletion_protection = true   # Prevent accidental ALB deletion
  enable_detailed_monitoring = true   # 1-minute CloudWatch metrics for alerting
  health_check_grace_period  = 600    # Give prod instances more time to warm up
  min_healthy_percentage     = 75     # Keep 75% healthy during rolling updates
}

# -----------------------------------------------------------------------------
# Database Module — Multi-AZ, deletion protection, longer backup retention
# -----------------------------------------------------------------------------
module "database" {
  source = "../../modules/database"

  name_prefix               = "${var.project_name}-prod"
  environment               = "prod"
  vpc_id                    = module.vpc.vpc_id
  private_subnet_ids        = module.vpc.private_subnet_ids
  compute_security_group_id = module.compute.instance_security_group_id

  db_name         = var.db_name
  db_username     = var.db_username
  db_password     = var.db_password
  instance_class  = var.db_instance_class

  multi_az                = true   # Automatic failover if primary fails
  deletion_protection     = true   # Prevent accidental database deletion
  backup_retention_period = 35     # Maximum retention (35 days)
  allocated_storage       = 50     # More initial storage for prod
  max_allocated_storage   = 500    # Allow autoscaling up to 500 GB
}
