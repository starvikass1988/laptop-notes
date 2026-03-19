# =============================================================================
# Remote Backend Configuration — Dev Environment
# =============================================================================
# Stores Terraform state in S3 with DynamoDB locking. This prevents:
# - State file corruption from concurrent applies
# - State loss if your laptop dies
# - Team members overwriting each other's changes
#
# IMPORTANT: Create the S3 bucket and DynamoDB table BEFORE running
# terraform init. See the README for setup instructions.
# =============================================================================

terraform {
  backend "s3" {
    bucket         = "myapp-terraform-state"      # Change to your bucket name
    key            = "environments/dev/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true                          # Encrypt state at rest
    dynamodb_table = "terraform-state-lock"        # DynamoDB table for locking
  }
}
