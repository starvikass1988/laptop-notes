# =============================================================================
# Remote Backend Configuration — Prod Environment
# =============================================================================
# Uses a SEPARATE state file path from dev to ensure complete isolation.
# The same S3 bucket and DynamoDB table can be shared, but the key (path)
# must be different per environment.
# =============================================================================

terraform {
  backend "s3" {
    bucket         = "myapp-terraform-state"      # Same bucket as dev (shared infra)
    key            = "environments/prod/terraform.tfstate"  # Different path from dev
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "terraform-state-lock"
  }
}
