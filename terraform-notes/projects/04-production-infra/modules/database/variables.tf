# =============================================================================
# Variables for the Database Module
# =============================================================================

# --- Naming and Environment ---

variable "name_prefix" {
  description = "Prefix for all resource names."
  type        = string
}

variable "environment" {
  description = "Environment name for tagging."
  type        = string
}

# --- Networking ---

variable "vpc_id" {
  description = "VPC ID for the security group."
  type        = string
}

variable "private_subnet_ids" {
  description = "List of private subnet IDs for the DB subnet group."
  type        = list(string)
}

variable "compute_security_group_id" {
  description = "Security group ID of the compute instances. RDS only accepts connections from this SG."
  type        = string
}

# --- Database Configuration ---

variable "db_name" {
  description = "Name of the PostgreSQL database to create."
  type        = string
  default     = "appdb"
}

variable "db_username" {
  description = "Master username for the database."
  type        = string
  default     = "app_admin"
}

variable "db_password" {
  description = "Master password for the database. Use TF_VAR_db_password environment variable."
  type        = string
  sensitive   = true
}

variable "instance_class" {
  description = "RDS instance class (e.g., db.t3.micro for dev, db.r6g.large for prod)."
  type        = string
  default     = "db.t3.micro"
}

variable "engine_version" {
  description = "PostgreSQL engine version."
  type        = string
  default     = "15.4"
}

variable "allocated_storage" {
  description = "Initial storage allocation in GB."
  type        = number
  default     = 20
}

variable "max_allocated_storage" {
  description = "Maximum storage for autoscaling in GB."
  type        = number
  default     = 100
}

# --- High Availability and Durability ---

variable "multi_az" {
  description = "Enable Multi-AZ for automatic failover. Doubles cost."
  type        = bool
  default     = false
}

variable "backup_retention_period" {
  description = "Days to retain automated backups (1-35). 0 disables backups."
  type        = number
  default     = 7
}

variable "deletion_protection" {
  description = "Prevent accidental deletion. Must disable before terraform destroy."
  type        = bool
  default     = false
}

# --- Performance ---

variable "slow_query_log_ms" {
  description = "Log queries slower than this (milliseconds). -1 disables. 1000 = 1 second."
  type        = string
  default     = "1000"
}
