# =============================================================================
# Variables for Three-Tier Application Infrastructure
# =============================================================================

# --- General ---

variable "aws_region" {
  description = "AWS region for all resources."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name (dev, staging, prod). Affects resource sizing, Multi-AZ, deletion protection."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

# --- Networking ---

variable "vpc_cidr" {
  description = "CIDR block for the VPC. /16 gives 65,536 IPs which is plenty for most workloads."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "VPC CIDR must be a valid IPv4 CIDR block."
  }
}

# --- Compute ---

variable "instance_type" {
  description = "EC2 instance type for app servers. t3.micro is free-tier eligible."
  type        = string
  default     = "t3.micro"
}

variable "app_port" {
  description = "Port the application listens on. The ALB forwards traffic to this port."
  type        = number
  default     = 8080
}

variable "health_check_path" {
  description = "HTTP path the ALB uses for health checks. Must return 200 when healthy."
  type        = string
  default     = "/health"
}

variable "asg_desired_capacity" {
  description = "Desired number of EC2 instances in the Auto Scaling Group."
  type        = number
  default     = 2
}

variable "asg_min_size" {
  description = "Minimum number of instances. ASG never scales below this."
  type        = number
  default     = 1
}

variable "asg_max_size" {
  description = "Maximum number of instances. ASG never scales above this."
  type        = number
  default     = 4
}

variable "cpu_target_value" {
  description = "Target average CPU utilization (%) for auto-scaling. AWS adds/removes instances to maintain this."
  type        = number
  default     = 70.0
}

variable "ebs_volume_size" {
  description = "Size of the root EBS volume in GB."
  type        = number
  default     = 20
}

# --- Database ---

variable "db_name" {
  description = "Name of the PostgreSQL database to create."
  type        = string
  default     = "appdb"

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9_]*$", var.db_name))
    error_message = "Database name must start with a letter and contain only letters, numbers, and underscores."
  }
}

variable "db_username" {
  description = "Master username for the RDS instance. Avoid 'admin' or 'postgres' for security."
  type        = string
  default     = "app_admin"
}

variable "db_password" {
  description = "Master password for the RDS instance. Must be at least 8 characters. Pass via TF_VAR_db_password env var to avoid storing in files."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.db_password) >= 8
    error_message = "Database password must be at least 8 characters."
  }
}

variable "db_instance_class" {
  description = "RDS instance class. db.t3.micro is free-tier eligible."
  type        = string
  default     = "db.t3.micro"
}

variable "db_engine_version" {
  description = "PostgreSQL engine version."
  type        = string
  default     = "15.4"
}

variable "db_allocated_storage" {
  description = "Initial storage allocation in GB. 20 GB is the free-tier limit."
  type        = number
  default     = 20
}

variable "db_max_allocated_storage" {
  description = "Maximum storage for autoscaling in GB. Set higher than allocated_storage to enable autoscaling."
  type        = number
  default     = 100
}

variable "db_multi_az" {
  description = "Enable Multi-AZ deployment for high availability. Doubles RDS cost. Recommended for prod."
  type        = bool
  default     = false
}

variable "db_backup_retention_days" {
  description = "Number of days to retain automated backups. 0 disables backups (not recommended)."
  type        = number
  default     = 7
}
