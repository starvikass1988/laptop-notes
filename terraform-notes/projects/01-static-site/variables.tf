# =============================================================================
# Variables for Static Site Infrastructure
# =============================================================================
# All infrastructure parameters are exposed as variables so nothing is
# hardcoded. Defaults are provided where sensible, but every value can be
# overridden via terraform.tfvars or CLI flags.
# =============================================================================

variable "aws_region" {
  description = "AWS region where the S3 bucket will be created. CloudFront is global but the bucket lives in one region."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Globally unique name for the S3 bucket. Must comply with S3 naming rules (lowercase, no underscores, 3-63 chars)."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "Bucket name must be 3-63 characters, lowercase letters, numbers, hyphens, and periods only."
  }
}

variable "environment" {
  description = "Deployment environment name. Used for tagging and resource identification."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

variable "default_root_object" {
  description = "The object CloudFront returns when the root URL is requested (e.g., index.html)."
  type        = string
  default     = "index.html"
}

variable "error_document" {
  description = "The S3 object returned for 4xx errors. For SPAs, this is often index.html; for static sites, a custom error page."
  type        = string
  default     = "error.html"
}

variable "cloudfront_price_class" {
  description = "CloudFront price class. PriceClass_100 = US/EU only (cheapest). PriceClass_All = global (most expensive)."
  type        = string
  default     = "PriceClass_100"

  validation {
    condition     = contains(["PriceClass_100", "PriceClass_200", "PriceClass_All"], var.cloudfront_price_class)
    error_message = "Price class must be PriceClass_100, PriceClass_200, or PriceClass_All."
  }
}

variable "default_ttl" {
  description = "Default time-to-live for cached objects in seconds. 86400 = 1 day."
  type        = number
  default     = 86400
}

variable "max_ttl" {
  description = "Maximum time-to-live for cached objects in seconds. 31536000 = 1 year."
  type        = number
  default     = 31536000
}

variable "force_destroy" {
  description = "Whether to allow Terraform to destroy the S3 bucket even if it contains objects. Set to true for dev, false for prod."
  type        = bool
  default     = false
}

variable "wait_for_deployment" {
  description = "Whether Terraform should wait for the CloudFront distribution to fully deploy. Set to false for faster applies."
  type        = bool
  default     = true
}
