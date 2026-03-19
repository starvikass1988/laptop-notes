# =============================================================================
# Dev Environment — calls shared modules with dev-appropriate settings
# =============================================================================
# This environment uses:
# - Single NAT Gateway (saves ~$32/month per extra NAT)
# - Smaller instance types (t3.micro)
# - Single-AZ RDS (no Multi-AZ, saves ~$13/month)
# - No deletion protection (easy cleanup)
# - No VPC flow logs (saves cost)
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
      Environment = "dev"
      ManagedBy   = "terraform"
    }
  }
}

# -----------------------------------------------------------------------------
# VPC Module — single NAT gateway to minimize dev costs
# -----------------------------------------------------------------------------
module "vpc" {
  source = "../../modules/vpc"

  name_prefix        = "${var.project_name}-dev"
  environment        = "dev"
  vpc_cidr           = var.vpc_cidr
  az_count           = var.az_count
  single_nat_gateway = true   # Single NAT saves ~$64/month vs. one-per-AZ
  enable_flow_logs   = false  # Not needed in dev
}

# -----------------------------------------------------------------------------
# Compute Module — small instances, minimal replicas
# -----------------------------------------------------------------------------
module "compute" {
  source = "../../modules/compute"

  name_prefix        = "${var.project_name}-dev"
  environment        = "dev"
  vpc_id             = module.vpc.vpc_id
  vpc_cidr           = module.vpc.vpc_cidr
  public_subnet_ids  = module.vpc.public_subnet_ids
  private_subnet_ids = module.vpc.private_subnet_ids

  instance_type    = var.instance_type
  desired_capacity = var.asg_desired_capacity
  min_size         = var.asg_min_size
  max_size         = var.asg_max_size
  app_port         = var.app_port

  enable_deletion_protection = false
  enable_detailed_monitoring = false  # Basic (5-min) monitoring is free
}

# -----------------------------------------------------------------------------
# Database Module — single-AZ, no deletion protection for easy teardown
# -----------------------------------------------------------------------------
module "database" {
  source = "../../modules/database"

  name_prefix               = "${var.project_name}-dev"
  environment               = "dev"
  vpc_id                    = module.vpc.vpc_id
  private_subnet_ids        = module.vpc.private_subnet_ids
  compute_security_group_id = module.compute.instance_security_group_id

  db_name         = var.db_name
  db_username     = var.db_username
  db_password     = var.db_password
  instance_class  = var.db_instance_class

  multi_az            = false  # Single-AZ saves ~50% on RDS cost
  deletion_protection = false  # Allow easy cleanup in dev
}
