# =============================================================================
# Variables for the GCP Module
# =============================================================================

variable "project_name" {
  description = "Project name for resource naming and labeling."
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
}

variable "gcp_project" {
  description = "GCP project ID where resources will be created."
  type        = string
}

variable "region" {
  description = "GCP region for regional resources (subnets, GCS bucket)."
  type        = string
}

variable "zone" {
  description = "GCP zone for zonal resources (Compute Engine instances)."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the GCP VPC subnet."
  type        = string
}

variable "machine_type" {
  description = "GCP Compute Engine machine type (e.g., e2-micro, e2-small)."
  type        = string
}

variable "bucket_prefix" {
  description = "Prefix for the GCS bucket name."
  type        = string
}
