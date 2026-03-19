# =============================================================================
# Variables for the AWS Module
# =============================================================================

variable "project_name" {
  description = "Project name for resource naming and tagging."
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the AWS VPC."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type (e.g., t3.micro, t3.small)."
  type        = string
}

variable "bucket_prefix" {
  description = "Prefix for the S3 bucket name. AWS appends a random suffix."
  type        = string
}
