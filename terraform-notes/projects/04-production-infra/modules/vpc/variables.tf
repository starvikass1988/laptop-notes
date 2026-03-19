# =============================================================================
# Variables for the VPC Module
# =============================================================================

variable "name_prefix" {
  description = "Prefix for all resource names (e.g., 'prod' or 'dev')."
  type        = string
}

variable "environment" {
  description = "Environment name for tagging."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "Must be a valid IPv4 CIDR block."
  }
}

variable "az_count" {
  description = "Number of availability zones to use. Subnets are created in each AZ."
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 6
    error_message = "AZ count must be between 2 and 6."
  }
}

variable "subnet_newbits" {
  description = "Number of additional bits to add to the VPC CIDR for subnet calculation. 8 bits on a /16 VPC gives /24 subnets (256 IPs each)."
  type        = number
  default     = 8
}

variable "single_nat_gateway" {
  description = "Use a single NAT Gateway (saves cost in dev) vs. one per AZ (HA for prod)."
  type        = bool
  default     = true
}

variable "enable_flow_logs" {
  description = "Enable VPC Flow Logs for network traffic analysis. Recommended for prod."
  type        = bool
  default     = false
}

variable "flow_log_retention_days" {
  description = "Number of days to retain VPC flow logs in CloudWatch."
  type        = number
  default     = 30
}
