# =============================================================================
# Variables for Prod Environment
# =============================================================================

variable "aws_region" {
  description = "AWS region."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name for resource naming."
  type        = string
  default     = "myapp"
}

variable "vpc_cidr" {
  description = "VPC CIDR block."
  type        = string
  default     = "10.1.0.0/16"
}

variable "az_count" {
  description = "Number of availability zones."
  type        = number
  default     = 3
}

variable "instance_type" {
  description = "EC2 instance type."
  type        = string
  default     = "t3.small"
}

variable "app_port" {
  description = "Application port."
  type        = number
  default     = 8080
}

variable "asg_desired_capacity" {
  description = "Desired ASG instance count."
  type        = number
  default     = 3
}

variable "asg_min_size" {
  description = "Minimum ASG instance count."
  type        = number
  default     = 2
}

variable "asg_max_size" {
  description = "Maximum ASG instance count."
  type        = number
  default     = 10
}

variable "db_name" {
  description = "Database name."
  type        = string
  default     = "appdb"
}

variable "db_username" {
  description = "Database master username."
  type        = string
  default     = "app_admin"
}

variable "db_password" {
  description = "Database master password."
  type        = string
  sensitive   = true
}

variable "db_instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.r6g.large"
}
