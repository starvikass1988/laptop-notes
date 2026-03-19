# Lab 40: Production Pipeline — Remote State + CI/CD + Linting + Cost Estimation

## Topic
Building a complete, production-grade Terraform pipeline that combines remote state management, CI/CD automation, code quality checks, and cost estimation into a unified workflow.

---

## WHY THIS MATTERS

This lab brings together everything from Lessons 33-39 into a single, working pipeline. In the real world, these components are not used in isolation — they form an integrated system. A production Terraform pipeline must handle state safely, test code automatically, estimate costs transparently, enforce policies consistently, and deploy reliably. This lab is the capstone that proves you can build such a system end to end.

---

## Pipeline Architecture

```mermaid
graph TB
    subgraph "Developer Workflow"
        A[Create Branch] --> B[Write Terraform]
        B --> C[Push to GitHub]
        C --> D[Open Pull Request]
    end

    subgraph "PR Pipeline (Automated)"
        D --> E[Checkout Code]
        E --> F[terraform fmt -check]
        F --> G[terraform init<br/>Remote S3 Backend]
        G --> H[terraform validate]
        H --> I[tflint]
        I --> J[checkov]
        J --> K[terraform plan]
        K --> L[Infracost Estimate]
        L --> M[OPA Policy Check]
        M --> N[Post Results to PR]
    end

    subgraph "Merge Pipeline"
        N --> O{Review + Approve}
        O --> P[Merge to main]
        P --> Q[terraform apply]
        Q --> R[Notify Team]
    end

    subgraph "Scheduled"
        S[Daily Drift Check] --> T{Drift?}
        T -->|Yes| U[Create Issue]
        T -->|No| V[All Clear]
    end

    style F fill:#4CAF50,stroke:#333,color:#fff
    style J fill:#FF9800,stroke:#333
    style L fill:#FFC107,stroke:#333
    style M fill:#9C27B0,stroke:#333,color:#fff
    style Q fill:#F44336,stroke:#333,color:#fff
```

---

## Prerequisites

1. **GitHub account** with a repository
2. **AWS account** with the following:
   - S3 bucket for Terraform state
   - DynamoDB table for state locking
   - OIDC identity provider for GitHub Actions
   - IAM role for GitHub Actions
3. **Tools installed locally**: Terraform >= 1.6, tflint, checkov, infracost
4. **Infracost API key** (free at infracost.io)
5. Completion of (or familiarity with) Lessons 33-39

---

## Exercise 1: Bootstrap AWS Infrastructure

Before the pipeline can run, you need the state backend and OIDC role. This is the "bootstrap" — a one-time setup.

### bootstrap/main.tf

```hcl
terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Bootstrap uses local state (chicken-and-egg problem)
  backend "local" {
    path = "bootstrap.tfstate"
  }
}

provider "aws" {
  region = "ap-south-1"
}

variable "project_name" {
  default = "prod-pipeline-lab"
}

variable "github_org" {
  description = "GitHub organization or username"
  type        = string
}

variable "github_repo" {
  description = "GitHub repository name"
  type        = string
  default     = "terraform-prod-pipeline"
}

# ---- S3 State Bucket ----

resource "aws_s3_bucket" "state" {
  bucket = "${var.project_name}-terraform-state"

  tags = {
    Name      = "Terraform State"
    ManagedBy = "bootstrap"
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ---- DynamoDB Lock Table ----

resource "aws_dynamodb_table" "locks" {
  name         = "${var.project_name}-terraform-locks"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }

  tags = {
    Name      = "Terraform Lock Table"
    ManagedBy = "bootstrap"
  }
}

# ---- OIDC Provider for GitHub ----

resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
}

# ---- IAM Role for GitHub Actions ----

resource "aws_iam_role" "github_actions" {
  name = "${var.project_name}-github-actions"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            "token.actions.githubusercontent.com:sub" = "repo:${var.github_org}/${var.github_repo}:*"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "github_actions" {
  role       = aws_iam_role.github_actions.name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

# ---- Outputs ----

output "state_bucket" {
  value = aws_s3_bucket.state.id
}

output "lock_table" {
  value = aws_dynamodb_table.locks.name
}

output "github_actions_role_arn" {
  value = aws_iam_role.github_actions.arn
}
```

### Run Bootstrap

```bash
cd bootstrap
terraform init
terraform apply -var="github_org=your-github-username"

# Save the outputs — you'll need them
terraform output
```

---

## Exercise 2: Project Structure

```
terraform-prod-pipeline/
  .github/
    workflows/
      terraform-pr.yml
      terraform-apply.yml
      drift-detection.yml
  infrastructure/
    main.tf
    variables.tf
    outputs.tf
    backend.tf
  modules/
    web-app/
      main.tf
      variables.tf
      outputs.tf
  policies/
    mandatory_tags.rego
    cost_guardrails.rego
  tests/
    defaults.tftest.hcl
    validation.tftest.hcl
  .tflint.hcl
  .checkov.yml
  infracost.yml
```

---

## Exercise 3: Infrastructure Code

### infrastructure/backend.tf

```hcl
terraform {
  backend "s3" {
    bucket         = "prod-pipeline-lab-terraform-state"
    key            = "infrastructure/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "prod-pipeline-lab-terraform-locks"
    encrypt        = true
  }
}
```

### infrastructure/main.tf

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
      CostCenter  = var.cost_center
      Team        = var.team
    }
  }
}

module "web_app" {
  source = "../modules/web-app"

  project_name  = var.project_name
  environment   = var.environment
  instance_type = var.instance_type
  ami_id        = var.ami_id
}
```

### infrastructure/variables.tf

```hcl
variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "prod-pipeline-lab"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,28}[a-z0-9]$", var.project_name))
    error_message = "Project name: 4-30 chars, lowercase, hyphens allowed."
  }
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "ami_id" {
  description = "AMI ID for EC2"
  type        = string
  default     = "ami-0f58b397bc5c1f2e8"
}

variable "cost_center" {
  description = "Cost center code"
  type        = string
  default     = "CC-10001"

  validation {
    condition     = can(regex("^CC-[0-9]{5}$", var.cost_center))
    error_message = "Cost center must match CC-XXXXX."
  }
}

variable "team" {
  description = "Team name"
  type        = string
  default     = "platform"
}
```

### infrastructure/outputs.tf

```hcl
output "web_app" {
  description = "Web application details"
  value       = module.web_app
}
```

---

## Exercise 4: Web App Module

### modules/web-app/main.tf

```hcl
resource "aws_security_group" "web" {
  name        = "${var.project_name}-${var.environment}-web-sg"
  description = "Security group for web application"

  ingress {
    description = "HTTPS from anywhere"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP from anywhere"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-web-sg"
  }
}

resource "aws_instance" "web" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.web.id]

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"  # IMDSv2
    http_put_response_hop_limit = 1
  }

  user_data = <<-EOF
    #!/bin/bash
    yum update -y
    yum install -y httpd
    echo "<h1>${var.project_name} - ${var.environment}</h1>" > /var/www/html/index.html
    systemctl start httpd
    systemctl enable httpd
  EOF

  tags = {
    Name = "${var.project_name}-${var.environment}-web"
  }
}

resource "aws_s3_bucket" "assets" {
  bucket = "${var.project_name}-${var.environment}-assets-${random_id.suffix.hex}"

  tags = {
    Name = "${var.project_name}-${var.environment}-assets"
  }
}

resource "random_id" "suffix" {
  byte_length = 4
}

resource "aws_s3_bucket_versioning" "assets" {
  bucket = aws_s3_bucket.assets.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "assets" {
  bucket = aws_s3_bucket.assets.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "assets" {
  bucket                  = aws_s3_bucket.assets.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
```

### modules/web-app/variables.tf

```hcl
variable "project_name" {
  description = "Project name"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "ami_id" {
  description = "AMI ID"
  type        = string
}
```

### modules/web-app/outputs.tf

```hcl
output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.web.id
}

output "public_ip" {
  description = "EC2 public IP"
  value       = aws_instance.web.public_ip
}

output "security_group_id" {
  description = "Security group ID"
  value       = aws_security_group.web.id
}

output "s3_bucket_name" {
  description = "Assets bucket name"
  value       = aws_s3_bucket.assets.id
}

output "s3_bucket_arn" {
  description = "Assets bucket ARN"
  value       = aws_s3_bucket.assets.arn
}
```

---

## Exercise 5: Tests

### tests/defaults.tftest.hcl

```hcl
run "test_default_web_app" {
  command = plan

  assert {
    condition     = module.web_app.instance_id != ""
    error_message = "Web app instance should be planned"
  }
}

run "test_security_group_rules" {
  command = plan

  assert {
    condition     = module.web_app.security_group_id != ""
    error_message = "Security group should be planned"
  }
}
```

### tests/validation.tftest.hcl

```hcl
run "test_invalid_environment" {
  command = plan
  variables {
    environment = "invalid"
  }
  expect_failures = [var.environment]
}

run "test_invalid_cost_center" {
  command = plan
  variables {
    cost_center = "WRONG"
  }
  expect_failures = [var.cost_center]
}

run "test_invalid_project_name" {
  command = plan
  variables {
    project_name = "BAD NAME!"
  }
  expect_failures = [var.project_name]
}
```

---

## Exercise 6: Policy Files

### policies/mandatory_tags.rego

```rego
package terraform.tags

import rego.v1

mandatory_tags := ["Environment", "Team", "CostCenter", "ManagedBy"]

tagged_resources contains rc if {
    some rc in input.resource_changes
    rc.change.after.tags
    rc.change.actions[_] == "create"
}

deny contains msg if {
    some rc in tagged_resources
    some tag in mandatory_tags
    not rc.change.after.tags[tag]
    msg := sprintf("%s missing tag '%s'", [rc.address, tag])
}
```

### policies/cost_guardrails.rego

```rego
package terraform.cost

import rego.v1

blocked_instance_types := {"t3.2xlarge", "m5.4xlarge", "c5.4xlarge", "r5.4xlarge"}

new_instances contains rc if {
    some rc in input.resource_changes
    rc.type == "aws_instance"
    rc.change.actions[_] == "create"
}

deny contains msg if {
    some rc in new_instances
    rc.change.after.instance_type in blocked_instance_types
    msg := sprintf("%s uses blocked instance type '%s'", [rc.address, rc.change.after.instance_type])
}
```

---

## Exercise 7: Tool Configuration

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
```

### .checkov.yml

```yaml
framework:
  - terraform
compact: true
quiet: true
skip-check:
  - CKV_AWS_144  # Cross-region replication
  - CKV2_AWS_62  # Event notifications
  - CKV_AWS_18   # Access logging
```

### infracost.yml

```yaml
version: 0.1
projects:
  - path: infrastructure
    name: prod-pipeline-lab
```

---

## Exercise 8: CI/CD Workflows

### .github/workflows/terraform-pr.yml

```yaml
name: "Terraform PR Check"

on:
  pull_request:
    branches: [main]
    paths:
      - 'infrastructure/**'
      - 'modules/**'
      - 'policies/**'
      - 'tests/**'
      - '.tflint.hcl'
      - '.checkov.yml'

permissions:
  id-token: write
  contents: read
  pull-requests: write

env:
  TF_VERSION: "1.7.0"
  WORKING_DIR: "infrastructure"
  AWS_REGION: "ap-south-1"

jobs:
  quality-checks:
    name: "Code Quality"
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: ${{ env.WORKING_DIR }}
    steps:
      - uses: actions/checkout@v4

      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: ${{ env.TF_VERSION }}

      # Format
      - name: Format Check
        run: terraform fmt -check -recursive -diff

      # Init (no backend for validation)
      - name: Init
        run: terraform init -backend=false

      # Validate
      - name: Validate
        run: terraform validate -no-color

      # tflint
      - uses: terraform-linters/setup-tflint@v4
        with:
          tflint_version: "v0.50.0"

      - name: tflint Init
        run: tflint --init --config ../.tflint.hcl

      - name: tflint Run
        run: tflint --config ../.tflint.hcl --format compact --no-color

  security-scan:
    name: "Security Scan"
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Checkov
        uses: bridgecrewio/checkov-action@v12
        with:
          directory: .
          framework: terraform
          config_file: .checkov.yml
          quiet: true

  terraform-test:
    name: "Terraform Test"
    runs-on: ubuntu-latest
    needs: [quality-checks, security-scan]
    defaults:
      run:
        working-directory: ${{ env.WORKING_DIR }}
    steps:
      - uses: actions/checkout@v4

      - uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
          aws-region: ${{ env.AWS_REGION }}

      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: ${{ env.TF_VERSION }}
          terraform_wrapper: false

      - run: terraform init -backend=false
      - run: terraform test -no-color

  plan-and-cost:
    name: "Plan + Cost"
    runs-on: ubuntu-latest
    needs: terraform-test
    defaults:
      run:
        working-directory: ${{ env.WORKING_DIR }}
    steps:
      - uses: actions/checkout@v4

      - uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
          aws-region: ${{ env.AWS_REGION }}

      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: ${{ env.TF_VERSION }}

      - run: terraform init -no-color
      - name: Plan
        id: plan
        run: |
          terraform plan -no-color -out=tfplan.binary
          terraform show -json tfplan.binary > tfplan.json

      # Infracost
      - uses: infracost/actions/setup@v3
        with:
          api-key: ${{ secrets.INFRACOST_API_KEY }}

      - name: Cost Estimate
        run: |
          infracost breakdown --path tfplan.json --format json --out-file cost.json
          infracost output --path cost.json --format table > cost_table.txt

      # OPA Policy Check
      - name: Install OPA
        run: |
          curl -L -o opa https://openpolicyagent.org/downloads/latest/opa_linux_amd64_static
          chmod 755 opa

      - name: Policy Check
        id: policy
        run: |
          DENIALS=$(./opa eval --data ../policies/ --input tfplan.json \
            --format json "data.terraform.tags.deny" | jq '.result[0].expressions[0].value | length')
          COST_DENIALS=$(./opa eval --data ../policies/ --input tfplan.json \
            --format json "data.terraform.cost.deny" | jq '.result[0].expressions[0].value | length')
          echo "tag_violations=$DENIALS" >> $GITHUB_OUTPUT
          echo "cost_violations=$COST_DENIALS" >> $GITHUB_OUTPUT
          if [ "$DENIALS" -gt 0 ] || [ "$COST_DENIALS" -gt 0 ]; then
            echo "policy_passed=false" >> $GITHUB_OUTPUT
          else
            echo "policy_passed=true" >> $GITHUB_OUTPUT
          fi

      # Post combined PR comment
      - name: Post Results
        uses: actions/github-script@v7
        env:
          PLAN: "${{ steps.plan.outputs.stdout }}"
          POLICY_PASSED: "${{ steps.policy.outputs.policy_passed }}"
        with:
          script: |
            const fs = require('fs');
            const costTable = fs.readFileSync('infrastructure/cost_table.txt', 'utf8');

            const body = `### Terraform Pipeline Results

            | Check | Status |
            |-------|--------|
            | Format | Passed |
            | Validate | Passed |
            | tflint | Passed |
            | checkov | Passed |
            | terraform test | Passed |
            | Policy | ${process.env.POLICY_PASSED === 'true' ? 'Passed' : 'FAILED'} |

            <details><summary>Plan Output</summary>

            \`\`\`terraform
            ${process.env.PLAN}
            \`\`\`

            </details>

            <details><summary>Cost Estimate</summary>

            \`\`\`
            ${costTable}
            \`\`\`

            </details>
            `;

            github.rest.issues.createComment({
              issue_number: context.issue.number,
              owner: context.repo.owner,
              repo: context.repo.repo,
              body: body
            });

      - name: Fail on Policy Violation
        if: steps.policy.outputs.policy_passed == 'false'
        run: exit 1
```

### .github/workflows/terraform-apply.yml

```yaml
name: "Terraform Apply"

on:
  push:
    branches: [main]
    paths:
      - 'infrastructure/**'
      - 'modules/**'

permissions:
  id-token: write
  contents: read

env:
  TF_VERSION: "1.7.0"
  AWS_REGION: "ap-south-1"

jobs:
  apply:
    name: "Apply"
    runs-on: ubuntu-latest
    environment: production
    defaults:
      run:
        working-directory: infrastructure
    steps:
      - uses: actions/checkout@v4

      - uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
          aws-region: ${{ env.AWS_REGION }}

      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: ${{ env.TF_VERSION }}

      - run: terraform init -no-color
      - run: terraform plan -no-color -out=tfplan
      - run: terraform apply -auto-approve -no-color tfplan
```

### .github/workflows/drift-detection.yml

```yaml
name: "Drift Detection"

on:
  schedule:
    - cron: '0 6 * * *'
  workflow_dispatch:

permissions:
  id-token: write
  contents: read
  issues: write

jobs:
  drift:
    name: "Check Drift"
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: infrastructure
    steps:
      - uses: actions/checkout@v4

      - uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
          aws-region: ap-south-1

      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: "1.7.0"

      - run: terraform init -no-color

      - name: Detect Drift
        id: drift
        run: |
          set +e
          terraform plan -detailed-exitcode -no-color 2>&1 | tee plan.txt
          echo "exit_code=$?" >> $GITHUB_OUTPUT
        continue-on-error: true

      - name: Create Issue on Drift
        if: steps.drift.outputs.exit_code == '2'
        uses: actions/github-script@v7
        with:
          script: |
            const fs = require('fs');
            const plan = fs.readFileSync('infrastructure/plan.txt', 'utf8');
            github.rest.issues.create({
              owner: context.repo.owner,
              repo: context.repo.repo,
              title: `Drift Detected - ${new Date().toISOString().split('T')[0]}`,
              body: `## Infrastructure Drift\n\n<details><summary>Plan</summary>\n\n\`\`\`\n${plan.substring(0, 60000)}\n\`\`\`\n\n</details>`,
              labels: ['drift', 'infrastructure']
            });
```

---

## Exercise 9: GitHub Repository Setup

```bash
# Create repo
mkdir terraform-prod-pipeline && cd terraform-prod-pipeline
git init

# Create the full directory structure and files (from exercises above)
# ...

# Push to GitHub
gh repo create terraform-prod-pipeline --private --source=. --push

# Add secrets
gh secret set AWS_ROLE_ARN --body "arn:aws:iam::123456789012:role/prod-pipeline-lab-github-actions"
gh secret set INFRACOST_API_KEY --body "ico-your-api-key"

# Configure branch protection
gh api repos/{owner}/{repo}/branches/main/protection -X PUT -f \
  required_status_checks='{"strict":true,"contexts":["Code Quality","Security Scan","Terraform Test","Plan + Cost"]}' \
  enforce_admins=true \
  required_pull_request_reviews='{"required_approving_review_count":1}'
```

---

## Exercise 10: End-to-End Test

```bash
# Create feature branch
git checkout -b feature/update-instance

# Make a change
sed -i 's/t3.micro/t3.small/' infrastructure/variables.tf

# Commit and push
git add infrastructure/variables.tf
git commit -m "Upgrade instance type to t3.small"
git push -u origin feature/update-instance

# Create PR
gh pr create --title "Upgrade instance to t3.small" \
  --body "Upgrade for better performance."

# Watch the pipeline run
gh run watch

# After pipeline passes and approval, merge
gh pr merge --squash
```

---

## Cleanup

```bash
# 1. Destroy infrastructure
cd infrastructure
terraform destroy -auto-approve

# 2. Destroy bootstrap resources
cd ../bootstrap
terraform destroy -auto-approve -var="github_org=your-username"

# 3. Delete GitHub repo
gh repo delete terraform-prod-pipeline --yes

# 4. Clean local files
cd ../..
rm -rf terraform-prod-pipeline
```

---

## Pipeline Summary

| Stage | Tool | Purpose | Blocks Merge |
|-------|------|---------|:------------:|
| Format | `terraform fmt` | Code style | Yes |
| Validate | `terraform validate` | Syntax check | Yes |
| Lint | `tflint` | Best practices | Yes |
| Security | `checkov` | Vulnerabilities | Yes |
| Test | `terraform test` | Logic validation | Yes |
| Plan | `terraform plan` | Change preview | Yes (if error) |
| Cost | `infracost` | Cost visibility | Configurable |
| Policy | `OPA` | Tag/guardrail enforcement | Yes |
| Apply | `terraform apply` | Deployment | Post-merge |
| Drift | `terraform plan` | Change detection | Creates issue |

---

## Key Takeaways

1. **This is the real-world pattern** — Production Terraform pipelines combine remote state, CI/CD, testing, cost estimation, and policy enforcement. They are not used in isolation.

2. **Bootstrap is a prerequisite** — The state bucket, lock table, and OIDC role must exist before the pipeline can run. This is a one-time setup.

3. **Quality gates progress from cheap to expensive** — Format and validate first (seconds), then lint and security (seconds), then tests (minutes), then plan and cost (minutes). Fail fast on cheap checks.

4. **Every PR gets a complete report** — Plan output, cost estimate, and policy results posted as a single PR comment. Reviewers see everything without leaving GitHub.

5. **Drift detection runs on a schedule** — Daily checks catch manual changes before they accumulate. Issues are created automatically for the team to investigate.

6. **The pipeline is the only path to production** — Branch protection prevents direct pushes. Environment protection requires approval. There is no shortcut.

7. **Clean up after labs** — This lab creates real AWS resources that cost money. Destroy everything when finished.

---

*Lab 40 Complete — You have built a production-grade Terraform pipeline with every quality gate from this course.*
