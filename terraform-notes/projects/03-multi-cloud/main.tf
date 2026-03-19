# =============================================================================
# Multi-Cloud Root Module: AWS + GCP
# =============================================================================
# This root module orchestrates the deployment of the same application on both
# AWS and GCP using local child modules. This demonstrates:
#
# 1. How Terraform can manage multiple clouds in a single state
# 2. How to abstract cloud-specific details behind module interfaces
# 3. A multi-cloud strategy for redundancy or migration
#
# Each module creates:  VPC/Network + Compute Instance + Object Storage
# =============================================================================

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}

# --- Provider Configuration ---

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

provider "google" {
  project = var.gcp_project_id
  region  = var.gcp_region
  zone    = var.gcp_zone
}

# -----------------------------------------------------------------------------
# AWS Module — deploys VPC + EC2 + S3 on Amazon Web Services
# The module is self-contained: it creates its own network, compute, and
# storage resources. Outputs are surfaced for use by other resources or
# for display to the operator.
# -----------------------------------------------------------------------------
module "aws" {
  source = "./aws"

  project_name  = var.project_name
  environment   = var.environment
  vpc_cidr      = var.aws_vpc_cidr
  instance_type = var.aws_instance_type
  bucket_prefix = var.aws_bucket_prefix
}

# -----------------------------------------------------------------------------
# GCP Module — deploys VPC + Compute Engine + GCS on Google Cloud Platform
# Mirrors the AWS module's functionality to provide a comparable deployment.
# The module interface is intentionally similar to make cross-cloud comparison
# easy to reason about.
# -----------------------------------------------------------------------------
module "gcp" {
  source = "./gcp"

  project_name  = var.project_name
  environment   = var.environment
  gcp_project   = var.gcp_project_id
  region        = var.gcp_region
  zone          = var.gcp_zone
  vpc_cidr      = var.gcp_vpc_cidr
  machine_type  = var.gcp_machine_type
  bucket_prefix = var.gcp_bucket_prefix
}
