# Lab 36: CI/CD and Testing Pipeline

## Topic
Building a complete GitHub Actions pipeline that runs tflint, checkov, terraform test, and terraform plan on every pull request.

---

## WHY THIS MATTERS

Knowing about testing tools (Lesson 35) is only half the battle. The other half is wiring them into an automated pipeline so that every code change is tested before it reaches production. A testing strategy that depends on developers remembering to run checks locally is a testing strategy that will fail. This lab builds a real, working pipeline that enforces quality gates automatically.

---

## Architecture

```mermaid
graph TB
    subgraph "Pull Request Pipeline"
        A[Push to Branch] --> B[GitHub Actions Triggered]
        B --> C[Checkout Code]
        C --> D[Setup Tools]

        D --> E[terraform fmt -check]
        D --> F[terraform init]

        F --> G[terraform validate]
        G --> H[tflint]
        H --> I[checkov]
        I --> J[terraform test]
        J --> K[terraform plan]

        K --> L[Post Results to PR]
    end

    subgraph "Quality Gates"
        E -->|Fail| M[Block Merge]
        G -->|Fail| M
        H -->|Fail| M
        I -->|Fail| M
        J -->|Fail| M
        K -->|Fail| M
    end

    style M fill:#f44,stroke:#333,color:#fff
    style L fill:#4f4,stroke:#333
```

---

## Prerequisites

1. A GitHub account with a repository
2. Basic familiarity with GitHub Actions (Lesson 34)
3. Understanding of tflint and checkov (Lesson 35)
4. Terraform >= 1.6 (for `terraform test` support)
5. AWS credentials (for plan step — can use OIDC or static keys for lab)

---

## Exercise 1: Create Project Structure

```bash
mkdir -p terraform-cicd-lab/{modules/s3-bucket,tests,.github/workflows}
cd terraform-cicd-lab
git init
```

Create the following file structure:

```
terraform-cicd-lab/
  .github/
    workflows/
      terraform-ci.yml
  modules/
    s3-bucket/
      main.tf
      variables.tf
      outputs.tf
  main.tf
  variables.tf
  outputs.tf
  backend.tf
  .tflint.hcl
  .checkov.yml
  tests/
    defaults.tftest.hcl
    validation.tftest.hcl
```

---

## Exercise 2: Write the S3 Module

### modules/s3-bucket/main.tf

```hcl
resource "aws_s3_bucket" "this" {
  bucket = var.bucket_name

  tags = merge(var.tags, {
    ManagedBy = "terraform"
  })
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = var.versioning_enabled ? "Enabled" : "Suspended"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = var.kms_key_arn != null ? "aws:kms" : "AES256"
      kms_master_key_id = var.kms_key_arn
    }
    bucket_key_enabled = var.kms_key_arn != null
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  count  = var.lifecycle_days > 0 ? 1 : 0
  bucket = aws_s3_bucket.this.id

  rule {
    id     = "expire-old-objects"
    status = "Enabled"

    expiration {
      days = var.lifecycle_days
    }

    noncurrent_version_expiration {
      noncurrent_days = var.lifecycle_days
    }
  }
}
```

### modules/s3-bucket/variables.tf

```hcl
variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "Bucket name must be 3-63 characters, lowercase, numbers, hyphens, and dots."
  }
}

variable "versioning_enabled" {
  description = "Enable versioning on the bucket"
  type        = bool
  default     = true
}

variable "kms_key_arn" {
  description = "ARN of KMS key for encryption (null for AES256)"
  type        = string
  default     = null
}

variable "lifecycle_days" {
  description = "Number of days before objects expire (0 to disable)"
  type        = number
  default     = 0

  validation {
    condition     = var.lifecycle_days >= 0 && var.lifecycle_days <= 3650
    error_message = "Lifecycle days must be between 0 and 3650 (10 years)."
  }
}

variable "tags" {
  description = "Tags to apply to the bucket"
  type        = map(string)
  default     = {}
}
```

### modules/s3-bucket/outputs.tf

```hcl
output "bucket_id" {
  description = "The name of the bucket"
  value       = aws_s3_bucket.this.id
}

output "bucket_arn" {
  description = "The ARN of the bucket"
  value       = aws_s3_bucket.this.arn
}

output "bucket_region" {
  description = "The region of the bucket"
  value       = aws_s3_bucket.this.region
}

output "bucket_domain_name" {
  description = "The domain name of the bucket"
  value       = aws_s3_bucket.this.bucket_domain_name
}
```

---

## Exercise 3: Write the Root Configuration

### main.tf

```hcl
terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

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

module "app_data" {
  source = "./modules/s3-bucket"

  bucket_name        = "${var.project_name}-${var.environment}-app-data"
  versioning_enabled = true
  lifecycle_days     = var.environment == "dev" ? 30 : 0

  tags = {
    Purpose = "application-data"
  }
}

module "logs" {
  source = "./modules/s3-bucket"

  bucket_name        = "${var.project_name}-${var.environment}-logs"
  versioning_enabled = false
  lifecycle_days     = var.environment == "prod" ? 365 : 30

  tags = {
    Purpose = "logging"
  }
}
```

### variables.tf

```hcl
variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Project name used in resource naming"
  type        = string
  default     = "cicd-lab"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.project_name))
    error_message = "Project name must be 3-21 chars, start with letter, lowercase alphanumeric with hyphens."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}
```

### outputs.tf

```hcl
output "app_data_bucket" {
  description = "Application data bucket details"
  value = {
    id  = module.app_data.bucket_id
    arn = module.app_data.bucket_arn
  }
}

output "logs_bucket" {
  description = "Logs bucket details"
  value = {
    id  = module.logs.bucket_id
    arn = module.logs.bucket_arn
  }
}
```

### backend.tf

```hcl
# For this lab, use local backend
# In production, use S3 backend with DynamoDB locking (Lesson 33)
terraform {
  backend "local" {
    path = "terraform.tfstate"
  }
}
```

---

## Exercise 4: Write Tests

### tests/defaults.tftest.hcl

```hcl
# Test that default values produce a valid plan

run "test_default_configuration" {
  command = plan

  assert {
    condition     = module.app_data.bucket_id == "cicd-lab-dev-app-data"
    error_message = "App data bucket name should follow naming convention"
  }

  assert {
    condition     = module.logs.bucket_id == "cicd-lab-dev-logs"
    error_message = "Logs bucket name should follow naming convention"
  }
}

run "test_production_configuration" {
  command = plan

  variables {
    environment = "prod"
  }

  assert {
    condition     = module.app_data.bucket_id == "cicd-lab-prod-app-data"
    error_message = "Prod app data bucket should use prod prefix"
  }

  assert {
    condition     = module.logs.bucket_id == "cicd-lab-prod-logs"
    error_message = "Prod logs bucket should use prod prefix"
  }
}
```

### tests/validation.tftest.hcl

```hcl
# Test that input validation works correctly

run "test_invalid_environment_rejected" {
  command = plan

  variables {
    environment = "invalid-env"
  }

  expect_failures = [
    var.environment,
  ]
}

run "test_invalid_project_name_rejected" {
  command = plan

  variables {
    project_name = "UPPERCASE-NOT-ALLOWED"
  }

  expect_failures = [
    var.project_name,
  ]
}

run "test_empty_project_name_rejected" {
  command = plan

  variables {
    project_name = "ab"  # Too short (minimum 3 chars)
  }

  expect_failures = [
    var.project_name,
  ]
}
```

---

## Exercise 5: Configure Linting and Security

### .tflint.hcl

```hcl
config {
  module = true
}

plugin "aws" {
  enabled = true
  version = "0.31.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

rule "terraform_naming_convention" {
  enabled = true
  format  = "snake_case"
}

rule "terraform_documented_variables" {
  enabled = true
}

rule "terraform_documented_outputs" {
  enabled = true
}

rule "terraform_unused_declarations" {
  enabled = true
}

rule "terraform_standard_module_structure" {
  enabled = true
}
```

### .checkov.yml

```yaml
# Checkov configuration
framework:
  - terraform

compact: true
quiet: true

# Skip checks that don't apply to this lab
skip-check:
  - CKV_AWS_144  # S3 cross-region replication (not needed for lab)
  - CKV2_AWS_62  # S3 event notifications (not needed for lab)
  - CKV_AWS_18   # S3 access logging (would create circular dependency)
```

---

## Exercise 6: Write the GitHub Actions Workflow

### .github/workflows/terraform-ci.yml

```yaml
name: "Terraform CI"

on:
  pull_request:
    branches:
      - main
    paths:
      - '**.tf'
      - '**.tftest.hcl'
      - '.tflint.hcl'
      - '.checkov.yml'
      - '.github/workflows/terraform-ci.yml'
  push:
    branches:
      - main
    paths:
      - '**.tf'
      - '**.tftest.hcl'

permissions:
  id-token: write
  contents: read
  pull-requests: write

env:
  TF_VERSION: "1.7.0"
  TFLINT_VERSION: "v0.50.0"
  AWS_REGION: "ap-south-1"

jobs:
  # ========================================
  # Job 1: Format and Validate
  # ========================================
  format-validate:
    name: "Format & Validate"
    runs-on: ubuntu-latest

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: ${{ env.TF_VERSION }}

      - name: Terraform Format Check
        id: fmt
        run: terraform fmt -check -recursive -diff
        continue-on-error: true

      - name: Terraform Init
        id: init
        run: terraform init -backend=false

      - name: Terraform Validate
        id: validate
        run: terraform validate -no-color

      - name: Post Format Results
        if: github.event_name == 'pull_request' && steps.fmt.outcome == 'failure'
        uses: actions/github-script@v7
        with:
          script: |
            github.rest.issues.createComment({
              issue_number: context.issue.number,
              owner: context.repo.owner,
              repo: context.repo.repo,
              body: '### Formatting Check Failed\n\nPlease run `terraform fmt -recursive` and commit the changes.'
            });

  # ========================================
  # Job 2: Lint with tflint
  # ========================================
  lint:
    name: "Lint (tflint)"
    runs-on: ubuntu-latest
    needs: format-validate

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: ${{ env.TF_VERSION }}

      - name: Terraform Init (for module schemas)
        run: terraform init -backend=false

      - name: Setup tflint
        uses: terraform-linters/setup-tflint@v4
        with:
          tflint_version: ${{ env.TFLINT_VERSION }}

      - name: Init tflint
        run: tflint --init

      - name: Run tflint (root module)
        id: tflint_root
        run: tflint --format compact --no-color
        continue-on-error: true

      - name: Run tflint (S3 module)
        id: tflint_s3
        run: tflint --format compact --no-color --chdir modules/s3-bucket
        continue-on-error: true

      - name: Check tflint results
        if: steps.tflint_root.outcome == 'failure' || steps.tflint_s3.outcome == 'failure'
        run: |
          echo "tflint found issues. See above for details."
          exit 1

  # ========================================
  # Job 3: Security scan with checkov
  # ========================================
  security:
    name: "Security (checkov)"
    runs-on: ubuntu-latest
    needs: format-validate

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Run checkov
        id: checkov
        uses: bridgecrewio/checkov-action@v12
        with:
          directory: .
          framework: terraform
          output_format: cli
          quiet: true
          soft_fail: false
          config_file: .checkov.yml

  # ========================================
  # Job 4: Terraform Test
  # ========================================
  test:
    name: "Terraform Test"
    runs-on: ubuntu-latest
    needs: [lint, security]

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Configure AWS Credentials (OIDC)
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
          aws-region: ${{ env.AWS_REGION }}

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: ${{ env.TF_VERSION }}
          terraform_wrapper: false  # Required for terraform test

      - name: Terraform Init
        run: terraform init -backend=false

      - name: Terraform Test
        run: terraform test -no-color

  # ========================================
  # Job 5: Terraform Plan
  # ========================================
  plan:
    name: "Terraform Plan"
    runs-on: ubuntu-latest
    needs: test
    if: github.event_name == 'pull_request'

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Configure AWS Credentials (OIDC)
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
          aws-region: ${{ env.AWS_REGION }}

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: ${{ env.TF_VERSION }}

      - name: Terraform Init
        run: terraform init

      - name: Terraform Plan
        id: plan
        run: terraform plan -no-color -out=tfplan
        continue-on-error: true

      - name: Post Plan to PR
        uses: actions/github-script@v7
        env:
          PLAN: "${{ steps.plan.outputs.stdout }}"
        with:
          script: |
            const output = `### Terraform Plan

            <details><summary>Show Plan</summary>

            \`\`\`terraform
            ${process.env.PLAN}
            \`\`\`

            </details>

            *Plan generated by GitHub Actions*`;

            github.rest.issues.createComment({
              issue_number: context.issue.number,
              owner: context.repo.owner,
              repo: context.repo.repo,
              body: output
            });

      - name: Plan Status
        if: steps.plan.outcome == 'failure'
        run: exit 1

  # ========================================
  # Job 6: Apply (only on push to main)
  # ========================================
  apply:
    name: "Terraform Apply"
    runs-on: ubuntu-latest
    needs: test
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    environment: production

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Configure AWS Credentials (OIDC)
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
          aws-region: ${{ env.AWS_REGION }}

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: ${{ env.TF_VERSION }}

      - name: Terraform Init
        run: terraform init

      - name: Terraform Apply
        run: |
          terraform plan -no-color -out=tfplan
          terraform apply -auto-approve -no-color tfplan
```

---

## Exercise 7: Pipeline Execution Order

```mermaid
graph LR
    A[format-validate] --> B[lint]
    A --> C[security]
    B --> D[test]
    C --> D
    D --> E{Event Type?}
    E -->|pull_request| F[plan]
    E -->|push to main| G[apply]

    style A fill:#4CAF50,stroke:#333
    style B fill:#FFC107,stroke:#333
    style C fill:#FF9800,stroke:#333
    style D fill:#2196F3,stroke:#333,color:#fff
    style F fill:#9C27B0,stroke:#333,color:#fff
    style G fill:#F44336,stroke:#333,color:#fff
```

---

## Exercise 8: Test Locally Before Pushing

Run each step locally to verify before pushing to GitHub:

```bash
cd terraform-cicd-lab

# Step 1: Format
echo "=== Format Check ==="
terraform fmt -check -recursive -diff
echo ""

# Step 2: Init and Validate
echo "=== Init and Validate ==="
terraform init -backend=false
terraform validate
echo ""

# Step 3: tflint
echo "=== tflint ==="
tflint --init
tflint --format compact
tflint --format compact --chdir modules/s3-bucket
echo ""

# Step 4: checkov
echo "=== checkov ==="
checkov -d . --config-file .checkov.yml
echo ""

# Step 5: terraform test
echo "=== Terraform Test ==="
terraform test
echo ""

echo "=== All local checks passed ==="
```

---

## Exercise 9: Push and Create PR

```bash
# Initialize git repo (if not done)
git init
git add -A
git commit -m "Initial Terraform CI/CD lab setup"

# Create GitHub repo (using gh CLI)
gh repo create terraform-cicd-lab --private --source=. --push

# Create a feature branch
git checkout -b feature/add-logging-bucket

# Make a change (e.g., add a new bucket)
cat >> main.tf << 'EOF'

module "audit_logs" {
  source = "./modules/s3-bucket"

  bucket_name        = "${var.project_name}-${var.environment}-audit"
  versioning_enabled = true
  lifecycle_days     = 730  # 2 years for audit logs

  tags = {
    Purpose    = "audit-logging"
    Compliance = "required"
  }
}
EOF

# Commit and push
git add main.tf
git commit -m "Add audit logging bucket"
git push -u origin feature/add-logging-bucket

# Create PR
gh pr create --title "Add audit logging bucket" \
  --body "Adds a new S3 bucket for audit logs with 2-year retention."
```

Watch the GitHub Actions pipeline run on the PR. Review the plan comment posted automatically.

---

## Exercise 10: Intentionally Break Something

Test that the pipeline catches errors:

```bash
# Create a branch with intentional issues
git checkout -b feature/broken-config

# Add bad formatting
cat >> main.tf << 'EOF'

module "bad_bucket" {
source="./modules/s3-bucket"
    bucket_name="${var.project_name}-bad"
versioning_enabled=true
tags = {
Purpose = "testing"
}
}
EOF

# Commit and push without formatting
git add main.tf
git commit -m "Add badly formatted bucket"
git push -u origin feature/broken-config

# Create PR — watch the pipeline fail at the format check step
gh pr create --title "Test: broken formatting" \
  --body "This PR intentionally has formatting issues."
```

---

## Cleanup

```bash
# Delete the GitHub repository (if this was just for the lab)
gh repo delete terraform-cicd-lab --yes

# Or just delete the branches
git checkout main
git branch -d feature/add-logging-bucket
git branch -d feature/broken-config

# Clean up local directory
cd ..
rm -rf terraform-cicd-lab
```

---

## Pipeline Stages Summary

| Stage | Tool | What It Catches | Blocks Merge? |
|-------|------|-----------------|:-------------:|
| Format | `terraform fmt` | Inconsistent style | Yes |
| Validate | `terraform validate` | Syntax errors, type mismatches | Yes |
| Lint | `tflint` | Invalid values, missing docs | Yes |
| Security | `checkov` | Security misconfigs, compliance | Yes |
| Test | `terraform test` | Logic errors, validation rules | Yes |
| Plan | `terraform plan` | Infrastructure change preview | Yes (if error) |
| Apply | `terraform apply` | Actual deployment | N/A (post-merge) |

---

## Key Takeaways

1. **Automate all quality gates** — Every check from Lesson 35 is now automated in a pipeline. Developers cannot skip checks.

2. **Parallel where possible** — Lint and security scan run in parallel (both depend on format-validate, not on each other) to minimize pipeline time.

3. **Gate progression** — Tests only run after lint and security pass. Plan only runs after tests pass. This prevents wasting time on expensive steps when cheap steps fail.

4. **PR comments are documentation** — The plan posted as a PR comment becomes an audit trail of what was reviewed and approved.

5. **Environment protection is the last gate** — The `apply` job requires the `production` environment, which can have approval requirements configured in GitHub.

6. **Test locally first** — Running the checks locally before pushing saves CI minutes and gives faster feedback.

7. **Break it on purpose** — Test your pipeline by intentionally introducing errors. A pipeline you have never seen fail is a pipeline you cannot trust.

---

*Lab 36 Complete — You have built a production-quality CI/CD pipeline with automated formatting, linting, security scanning, testing, and plan review.*
