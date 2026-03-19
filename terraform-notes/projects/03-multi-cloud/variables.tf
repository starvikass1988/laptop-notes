# =============================================================================
# Root Variables for Multi-Cloud Deployment
# =============================================================================
# These variables are passed down to the AWS and GCP child modules.
# Cloud-specific variables are prefixed with aws_ or gcp_.
# =============================================================================

# --- Shared ---

variable "project_name" {
  description = "Project name used for resource naming and tagging across both clouds."
  type        = string
  default     = "multi-cloud-app"
}

variable "environment" {
  description = "Deployment environment. Affects resource naming and sizing."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

# --- AWS-Specific ---

variable "aws_region" {
  description = "AWS region for all AWS resources."
  type        = string
  default     = "us-east-1"
}

variable "aws_vpc_cidr" {
  description = "CIDR block for the AWS VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "aws_instance_type" {
  description = "EC2 instance type. Maps roughly to GCP machine types (t3.micro ~ e2-micro)."
  type        = string
  default     = "t3.micro"
}

variable "aws_bucket_prefix" {
  description = "Prefix for the S3 bucket name. A random suffix is appended for uniqueness."
  type        = string
  default     = "multi-cloud-assets"
}

# --- GCP-Specific ---

variable "gcp_project_id" {
  description = "GCP project ID (not project name). Find it in the GCP Console dashboard."
  type        = string
}

variable "gcp_region" {
  description = "GCP region for all GCP resources."
  type        = string
  default     = "us-central1"
}

variable "gcp_zone" {
  description = "GCP zone within the region. Compute instances require a specific zone."
  type        = string
  default     = "us-central1-a"
}

variable "gcp_vpc_cidr" {
  description = "CIDR block for the GCP VPC subnet."
  type        = string
  default     = "10.1.0.0/16"
}

variable "gcp_machine_type" {
  description = "GCP Compute Engine machine type. e2-micro is the GCP equivalent of AWS t3.micro."
  type        = string
  default     = "e2-micro"
}

variable "gcp_bucket_prefix" {
  description = "Prefix for the GCS bucket name. A random suffix is appended for uniqueness."
  type        = string
  default     = "multi-cloud-assets"
}
