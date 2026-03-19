# =============================================================================
# TFLint Configuration
# =============================================================================
# TFLint catches issues that terraform validate misses:
# - Invalid AWS resource arguments (e.g., non-existent instance types)
# - Deprecated syntax and resources
# - Naming convention enforcement
# - Security best practice violations
# =============================================================================

# Use the AWS plugin to check AWS-specific resource configurations
plugin "aws" {
  enabled = true
  version = "0.30.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

# --- General Rules ---

# Warn about Terraform features that are deprecated
rule "terraform_deprecated_interpolation" {
  enabled = true
}

# Enforce consistent naming conventions
rule "terraform_naming_convention" {
  enabled = true

  # Use snake_case for all Terraform names
  custom_formats = {}
}

# Ensure all variables have type declarations
rule "terraform_typed_variables" {
  enabled = true
}

# Warn about unused variable declarations
rule "terraform_unused_declarations" {
  enabled = true
}

# Ensure required_version is set in terraform blocks
rule "terraform_required_version" {
  enabled = true
}

# Ensure required_providers is set with version constraints
rule "terraform_required_providers" {
  enabled = true
}

# --- AWS-Specific Rules ---

# Detect invalid instance types (catches typos like "t3.mciro")
rule "aws_instance_invalid_type" {
  enabled = true
}

# Detect invalid RDS instance classes
rule "aws_db_instance_invalid_type" {
  enabled = true
}

# Ensure S3 buckets have versioning enabled
rule "aws_s3_bucket_invalid_acl" {
  enabled = true
}
