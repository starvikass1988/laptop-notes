# =============================================================================
# Variables for the Compute Module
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

# --- Networking (from VPC module) ---

variable "vpc_id" {
  description = "VPC ID where resources will be created."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR block for security group rules."
  type        = string
}

variable "public_subnet_ids" {
  description = "List of public subnet IDs for the ALB."
  type        = list(string)
}

variable "private_subnet_ids" {
  description = "List of private subnet IDs for EC2 instances."
  type        = list(string)
}

# --- Instance Configuration ---

variable "instance_type" {
  description = "EC2 instance type."
  type        = string
  default     = "t3.micro"
}

variable "ami_id" {
  description = "Custom AMI ID. If empty, uses the latest Amazon Linux 2023."
  type        = string
  default     = ""
}

variable "app_port" {
  description = "Port the application listens on."
  type        = number
  default     = 8080
}

variable "ebs_volume_size" {
  description = "Root EBS volume size in GB."
  type        = number
  default     = 20
}

variable "user_data_base64" {
  description = "Base64-encoded user data script for EC2 instances."
  type        = string
  default     = null
}

variable "enable_detailed_monitoring" {
  description = "Enable detailed (1-minute) CloudWatch monitoring."
  type        = bool
  default     = true
}

# --- Auto Scaling ---

variable "desired_capacity" {
  description = "Desired number of instances."
  type        = number
  default     = 2
}

variable "min_size" {
  description = "Minimum number of instances."
  type        = number
  default     = 1
}

variable "max_size" {
  description = "Maximum number of instances."
  type        = number
  default     = 4
}

variable "cpu_target_value" {
  description = "Target CPU utilization percentage for scaling."
  type        = number
  default     = 70.0
}

variable "health_check_grace_period" {
  description = "Seconds to wait before checking health on new instances."
  type        = number
  default     = 300
}

variable "min_healthy_percentage" {
  description = "Minimum percentage of healthy instances during instance refresh."
  type        = number
  default     = 50
}

# --- Load Balancer ---

variable "health_check_path" {
  description = "HTTP path for ALB health checks."
  type        = string
  default     = "/health"
}

variable "deregistration_delay" {
  description = "Seconds to wait before deregistering a draining instance."
  type        = number
  default     = 30
}

variable "enable_deletion_protection" {
  description = "Enable ALB deletion protection (recommended for prod)."
  type        = bool
  default     = false
}
