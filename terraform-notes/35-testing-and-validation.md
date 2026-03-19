# Lesson 35: Testing and Validation in Terraform

## Topic
Comprehensive testing strategies for Terraform — from built-in validation (`validate`, `fmt`) through linting (`tflint`), security scanning (`checkov`), to the native `terraform test` framework introduced in Terraform 1.6.

---

## WHY THIS MATTERS

Infrastructure code is still code. A typo in a Terraform variable can delete a production database. An overly permissive security group can expose your application to the internet. A missing tag can make your cloud bill unauditable. Testing catches these problems before they reach production. Yet many teams skip infrastructure testing entirely, treating Terraform like a "write and pray" workflow. This lesson arms you with a layered testing strategy that catches bugs at every level — from syntax errors to security violations to behavioral correctness.

---

## Story: The FSSAI Food Safety Inspector

India's Food Safety and Standards Authority of India (FSSAI) inspects restaurants, food factories, and street vendors to ensure food safety. Their inspection process is layered:

1. **Visual inspection** (Are labels present? Is the kitchen clean?) — This is `terraform fmt` and `terraform validate`. Quick, surface-level checks.
2. **Documentation check** (Are licenses current? Are hygiene logs maintained?) — This is `tflint`. It checks for best practices and catches common mistakes that are technically valid but practically wrong.
3. **Lab testing** (Are bacteria levels within limits? Are chemicals within safe ranges?) — This is `checkov` and security scanning. Deep analysis that catches hidden dangers.
4. **Taste test / Consumer trial** (Does the food actually taste right?) — This is `terraform test`. It deploys real resources and verifies they behave correctly.

An FSSAI inspector does not skip the lab test just because the kitchen looked clean. Similarly, you should not skip security scanning just because `terraform validate` passed. Each layer catches different categories of problems.

---

## The Testing Pyramid

```mermaid
graph TB
    subgraph "Testing Pyramid for Terraform"
        A["terraform test<br/>(Integration Tests)<br/>Slow, Expensive, High Confidence"]
        B["checkov / tfsec<br/>(Security & Compliance)<br/>Medium Speed"]
        C["tflint<br/>(Linting & Best Practices)<br/>Fast"]
        D["terraform validate<br/>(Syntax & Type Checking)<br/>Very Fast"]
        E["terraform fmt<br/>(Formatting)<br/>Instant"]
    end

    E --> D --> C --> B --> A

    style E fill:#4CAF50,stroke:#333
    style D fill:#8BC34A,stroke:#333
    style C fill:#FFC107,stroke:#333
    style B fill:#FF9800,stroke:#333
    style A fill:#F44336,stroke:#333,color:#fff
```

## Testing Flow in CI/CD

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant GH as GitHub Actions
    participant FMT as terraform fmt
    participant VAL as terraform validate
    participant LINT as tflint
    participant SEC as checkov
    participant TEST as terraform test
    participant PLAN as terraform plan

    Dev->>GH: Push code / Open PR
    GH->>FMT: Format check
    FMT-->>GH: Pass/Fail

    GH->>VAL: Validate syntax
    VAL-->>GH: Pass/Fail

    GH->>LINT: Lint for best practices
    LINT-->>GH: Pass/Fail (with warnings)

    GH->>SEC: Security scan
    SEC-->>GH: Pass/Fail (with findings)

    GH->>TEST: Run terraform test
    TEST-->>GH: Pass/Fail

    GH->>PLAN: Generate plan
    PLAN-->>GH: Plan output

    GH-->>Dev: PR comment with all results
```

---

## Layer 1: terraform fmt

The simplest check — ensures consistent code formatting.

```bash
# Check formatting (CI mode — fails if files need formatting)
terraform fmt -check -recursive -diff

# Auto-fix formatting (local development)
terraform fmt -recursive
```

### What fmt Checks

- Consistent indentation (2 spaces)
- Alignment of `=` signs in blocks
- Proper spacing around operators
- Trailing newlines

### Example

```hcl
# BEFORE fmt
resource "aws_instance" "web" {
ami           = "ami-12345"
    instance_type="t3.micro"
  tags={
Name = "web"
  }
}

# AFTER fmt
resource "aws_instance" "web" {
  ami           = "ami-12345"
  instance_type = "t3.micro"
  tags = {
    Name = "web"
  }
}
```

---

## Layer 2: terraform validate

Checks syntax, type correctness, and internal consistency without accessing any remote APIs.

```bash
# Must init first (downloads provider schemas)
terraform init -backend=false
terraform validate
```

### What validate Catches

| Catches | Does NOT Catch |
|---------|----------------|
| Missing required arguments | Invalid AMI IDs |
| Wrong argument types (string vs number) | Permissions errors |
| Unknown resource types | Resource name conflicts in cloud |
| Duplicate resource names | Security misconfigurations |
| Invalid references (unknown variables) | Cost implications |
| Cycle detection in dependencies | Best practice violations |

### Example Errors

```hcl
# ERROR: Missing required argument
resource "aws_instance" "web" {
  # ami is required but missing
  instance_type = "t3.micro"
}
# validate output: "ami": required field is not set

# ERROR: Wrong type
variable "count" {
  type    = number
  default = "not-a-number"  # String assigned to number
}
# validate output: Invalid default value: a number is required
```

---

## Layer 3: tflint

A pluggable linting framework that catches errors `validate` misses — invalid instance types, deprecated features, naming violations.

### Installation

```bash
# macOS
brew install tflint

# Linux
curl -s https://raw.githubusercontent.com/terraform-linters/tflint/master/install_linux.sh | bash

# Verify
tflint --version
```

### Configuration

```hcl
# .tflint.hcl

config {
  # Module inspection (set to true to check modules)
  module = false

  # Enable force mode to return error on warnings
  force = false
}

# AWS plugin
plugin "aws" {
  enabled = true
  version = "0.31.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

# Terraform plugin (built-in rules)
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

# Custom rules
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
```

### Running tflint

```bash
# Initialize plugins
tflint --init

# Run linter
tflint

# Run with specific config
tflint --config .tflint.hcl

# Run in recursive mode (all subdirectories)
tflint --recursive

# Output as JSON (for CI parsing)
tflint --format json
```

### What tflint Catches

```hcl
# WARNING: Invalid instance type
resource "aws_instance" "web" {
  ami           = "ami-12345"
  instance_type = "t3.superlarge"  # Does not exist!
}
# tflint: "t3.superlarge" is an invalid value as instance_type

# WARNING: Missing description on variable
variable "environment" {
  type    = string
  default = "dev"
  # No description — tflint warns about undocumented variable
}

# WARNING: Unused variable
variable "legacy_flag" {
  type    = bool
  default = false
  # Never referenced anywhere — tflint warns
}
```

---

## Layer 4: checkov (Security Scanning)

Checkov scans Terraform code for security misconfigurations and compliance violations.

### Installation

```bash
# pip
pip install checkov

# brew
brew install checkov

# Docker
docker pull bridgecrew/checkov

# Verify
checkov --version
```

### Running checkov

```bash
# Scan current directory
checkov -d .

# Scan specific file
checkov -f main.tf

# Output as JSON
checkov -d . -o json

# Scan with specific framework
checkov -d . --framework terraform

# Skip specific checks
checkov -d . --skip-check CKV_AWS_18,CKV_AWS_21

# Run only specific checks
checkov -d . --check CKV_AWS_18
```

### What checkov Catches

```hcl
# FAIL: CKV_AWS_18 — S3 bucket without access logging
resource "aws_s3_bucket" "data" {
  bucket = "my-data-bucket"
  # No logging configuration!
}

# FAIL: CKV_AWS_23 — Security group allows ingress from 0.0.0.0/0
resource "aws_security_group" "web" {
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # SSH open to the world!
  }
}

# FAIL: CKV_AWS_145 — S3 bucket not encrypted with KMS
resource "aws_s3_bucket" "sensitive" {
  bucket = "sensitive-data"
  # No SSE-KMS encryption!
}

# FAIL: CKV2_AWS_6 — S3 bucket without public access block
resource "aws_s3_bucket" "public" {
  bucket = "possibly-public"
  # No aws_s3_bucket_public_access_block resource!
}
```

### Suppressing False Positives

```hcl
# Method 1: Inline suppression
resource "aws_s3_bucket" "public_assets" {
  #checkov:skip=CKV_AWS_18:Access logging not needed for public assets
  bucket = "public-assets"
}

# Method 2: .checkov.yml
skip-check:
  - CKV_AWS_18  # S3 access logging — handled by CloudTrail
  - CKV_AWS_144 # S3 cross-region replication — single region deployment
```

### checkov Output Example

```
Passed checks: 12, Failed checks: 3, Skipped checks: 1

Check: CKV_AWS_18: "Ensure the S3 bucket has access logging enabled"
  FAILED for resource: aws_s3_bucket.data
  File: /main.tf:15-18
  Guide: https://docs.prismacloud.io/en/enterprise-edition/policy-reference/aws-policies/s3-policies/s3-13-enable-logging

Check: CKV_AWS_23: "Ensure every security group rule has a description"
  FAILED for resource: aws_security_group.web
  File: /main.tf:20-30
```

---

## Layer 5: terraform test (Native Testing Framework)

Introduced in Terraform 1.6, `terraform test` allows you to write HCL-based tests that validate your infrastructure code by actually running plans or applies.

### Test File Structure

```
my-module/
  main.tf
  variables.tf
  outputs.tf
  tests/
    basic.tftest.hcl
    validation.tftest.hcl
    security.tftest.hcl
```

### Basic Test Example

```hcl
# tests/basic.tftest.hcl

# Test default values produce valid plan
run "test_defaults" {
  command = plan  # Just plan, don't apply

  assert {
    condition     = aws_instance.web.instance_type == "t3.micro"
    error_message = "Default instance type should be t3.micro"
  }

  assert {
    condition     = aws_instance.web.tags["Environment"] == "dev"
    error_message = "Default environment tag should be dev"
  }
}

# Test with custom variables
run "test_production_config" {
  command = plan

  variables {
    environment   = "prod"
    instance_type = "t3.large"
  }

  assert {
    condition     = aws_instance.web.instance_type == "t3.large"
    error_message = "Production should use t3.large"
  }

  assert {
    condition     = aws_instance.web.tags["Environment"] == "prod"
    error_message = "Environment tag should be prod"
  }
}
```

### Validation Tests

```hcl
# tests/validation.tftest.hcl

# Test that invalid environment is rejected
run "test_invalid_environment" {
  command = plan

  variables {
    environment = "invalid"
  }

  expect_failures = [
    var.environment  # Expect validation to fail on this variable
  ]
}

# Test that empty project name is rejected
run "test_empty_project_name" {
  command = plan

  variables {
    project_name = ""
  }

  expect_failures = [
    var.project_name
  ]
}
```

### Integration Tests (with Apply)

```hcl
# tests/integration.tftest.hcl

# This test actually creates resources!
run "test_s3_bucket_creation" {
  command = apply  # Actually create resources

  variables {
    environment = "test"
    project     = "integration-test"
  }

  assert {
    condition     = aws_s3_bucket.main.versioning[0].enabled == true
    error_message = "S3 bucket should have versioning enabled"
  }

  assert {
    condition     = output.bucket_arn != ""
    error_message = "Bucket ARN output should not be empty"
  }
}

# Resources created in "test_s3_bucket_creation" are automatically destroyed
# after all tests complete.
```

### Module Testing with Mocks

```hcl
# tests/with_mocks.tftest.hcl

# Override providers for testing
provider "aws" {
  region = "us-east-1"

  # Use localstack or mock for testing
  endpoints {
    s3  = "http://localhost:4566"
    ec2 = "http://localhost:4566"
  }
}

run "test_with_mock_provider" {
  command = plan

  providers = {
    aws = aws
  }

  assert {
    condition     = length(aws_s3_bucket.main.bucket) > 0
    error_message = "Bucket name should not be empty"
  }
}
```

### Running Tests

```bash
# Run all tests
terraform test

# Run specific test file
terraform test -filter=tests/basic.tftest.hcl

# Verbose output
terraform test -verbose

# JSON output (for CI)
terraform test -json
```

### Test Output

```
tests/basic.tftest.hcl... in progress
  run "test_defaults"... pass
  run "test_production_config"... pass
tests/basic.tftest.hcl... tearing down
tests/basic.tftest.hcl... pass

tests/validation.tftest.hcl... in progress
  run "test_invalid_environment"... pass
  run "test_empty_project_name"... pass
tests/validation.tftest.hcl... tearing down
tests/validation.tftest.hcl... pass

Success! 4 passed, 0 failed.
```

---

## Variable Validation Rules

Built-in validation catches bad input before plan even runs:

```hcl
variable "environment" {
  description = "Deployment environment"
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string

  validation {
    condition     = can(regex("^t3\\.", var.instance_type))
    error_message = "Only t3 family instances are allowed."
  }
}

variable "cidr_block" {
  description = "VPC CIDR block"
  type        = string

  validation {
    condition     = can(cidrhost(var.cidr_block, 0))
    error_message = "Must be a valid CIDR block (e.g., 10.0.0.0/16)."
  }
}

variable "project_name" {
  description = "Project name (lowercase, hyphens only)"
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,28}[a-z0-9]$", var.project_name))
    error_message = "Project name must be 4-30 chars, lowercase alphanumeric with hyphens."
  }
}
```

---

## Preconditions and Postconditions

```hcl
# Precondition: Check BEFORE creating resource
resource "aws_instance" "web" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.instance_type

  lifecycle {
    precondition {
      condition     = data.aws_ami.ubuntu.architecture == "x86_64"
      error_message = "AMI must be x86_64 architecture for this instance type."
    }
  }
}

# Postcondition: Check AFTER creating resource
resource "aws_db_instance" "main" {
  allocated_storage = 20
  engine            = "postgres"
  instance_class    = "db.t3.micro"

  lifecycle {
    postcondition {
      condition     = self.status == "available"
      error_message = "RDS instance did not reach available status."
    }
  }
}

# Check block: Standalone assertion
check "health_check" {
  data "http" "api" {
    url = "https://${aws_lb.main.dns_name}/health"
  }

  assert {
    condition     = data.http.api.status_code == 200
    error_message = "Application health check failed after deployment."
  }
}
```

---

## Testing Tools Comparison

| Tool | What It Tests | Speed | Needs Cloud? | Language |
|------|--------------|-------|:------------:|----------|
| `terraform fmt` | Code formatting | Instant | No | N/A |
| `terraform validate` | Syntax, types, references | Fast | No* | N/A |
| `tflint` | Best practices, valid values | Fast | No | HCL config |
| `checkov` | Security & compliance | Medium | No | Python/YAML |
| `tfsec` | Security (alternative to checkov) | Medium | No | Go |
| `terraform test` (plan) | Logic, variable validation | Medium | No** | HCL |
| `terraform test` (apply) | Real infrastructure behavior | Slow | Yes | HCL |
| `terratest` | Full integration testing | Slow | Yes | Go |

\* Requires `terraform init` for provider schemas
\** Plan-mode tests don't create resources but need provider credentials

---

## Putting It All Together: Test Script

```bash
#!/bin/bash
# test-all.sh — Run all Terraform tests locally

set -e

echo "===== Layer 1: Format Check ====="
terraform fmt -check -recursive -diff
echo "PASSED"

echo ""
echo "===== Layer 2: Validate ====="
terraform init -backend=false -input=false
terraform validate
echo "PASSED"

echo ""
echo "===== Layer 3: Lint ====="
tflint --init
tflint --recursive
echo "PASSED"

echo ""
echo "===== Layer 4: Security Scan ====="
checkov -d . --quiet --compact
echo "PASSED"

echo ""
echo "===== Layer 5: Terraform Tests ====="
terraform test
echo "PASSED"

echo ""
echo "===== ALL TESTS PASSED ====="
```

---

## Common Issues and Solutions

| Issue | Layer | Solution |
|-------|-------|----------|
| `terraform fmt` changes files in CI | fmt | Run `terraform fmt -check` (exits non-zero instead of modifying) |
| `validate` fails on module references | validate | Use `terraform init -backend=false` first |
| tflint doesn't find AWS rules | tflint | Run `tflint --init` to download plugin |
| checkov reports too many findings | checkov | Start with `--check` for critical only, gradually enable more |
| `terraform test` needs credentials | test | Use plan mode for unit tests; apply mode only in CI with proper auth |
| Tests pass locally, fail in CI | all | Ensure CI has same tool versions; pin versions in pipeline |

---

## Key Takeaways

1. **Use all five layers** — Each testing layer catches different problems. `fmt` catches formatting, `validate` catches syntax, `tflint` catches bad values, `checkov` catches security holes, `terraform test` catches logic errors.

2. **Fast tests first** — Run `fmt` and `validate` before `tflint` and `checkov`. Fail fast on cheap checks before running expensive ones, just like FSSAI inspects the kitchen before sending samples to the lab.

3. **terraform test is a game-changer** — Native HCL tests (Terraform 1.6+) mean you can test your modules without writing Go code. Use `command = plan` for fast unit tests and `command = apply` for thorough integration tests.

4. **Variable validation is free defense** — Adding `validation` blocks to variables catches bad input before any API calls. It costs nothing and prevents entire categories of errors.

5. **Preconditions and postconditions guard resources** — Use `precondition` to verify assumptions before creation and `postcondition` to verify results after creation.

6. **checkov findings are not all equal** — Prioritize CRITICAL and HIGH findings. Use skip annotations with justification for false positives, not to silence inconvenient truths.

7. **Automate everything** — Every test in this lesson should run automatically in your CI/CD pipeline. Manual testing is forgotten testing.

---

*Lesson 35 Complete — You now have a comprehensive testing strategy for Terraform, from instant format checks to full integration tests.*
