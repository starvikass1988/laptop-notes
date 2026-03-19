# =============================================================================
# Root Outputs — surfaces key information from both cloud modules
# =============================================================================
# These outputs make it easy to compare what was deployed on each cloud
# and access the resources.
# =============================================================================

# --- AWS Outputs ---

output "aws_vpc_id" {
  description = "AWS VPC ID"
  value       = module.aws.vpc_id
}

output "aws_instance_public_ip" {
  description = "Public IP of the AWS EC2 instance"
  value       = module.aws.instance_public_ip
}

output "aws_s3_bucket_name" {
  description = "Name of the AWS S3 bucket"
  value       = module.aws.s3_bucket_name
}

# --- GCP Outputs ---

output "gcp_network_name" {
  description = "GCP VPC network name"
  value       = module.gcp.network_name
}

output "gcp_instance_external_ip" {
  description = "External IP of the GCP Compute Engine instance"
  value       = module.gcp.instance_external_ip
}

output "gcp_gcs_bucket_name" {
  description = "Name of the GCP Cloud Storage bucket"
  value       = module.gcp.gcs_bucket_name
}

# --- Comparison Output ---

output "summary" {
  description = "Side-by-side comparison of deployed resources"
  value = {
    aws = {
      cloud         = "Amazon Web Services"
      region        = var.aws_region
      vpc_id        = module.aws.vpc_id
      instance_ip   = module.aws.instance_public_ip
      storage       = module.aws.s3_bucket_name
    }
    gcp = {
      cloud         = "Google Cloud Platform"
      region        = var.gcp_region
      network       = module.gcp.network_name
      instance_ip   = module.gcp.instance_external_ip
      storage       = module.gcp.gcs_bucket_name
    }
  }
}
