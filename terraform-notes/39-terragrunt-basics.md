# Lesson 39: Terragrunt Basics

## Topic
Using Terragrunt to keep Terraform configurations DRY — shared backend configurations, dependency management between modules, generate blocks, and hierarchical variable inheritance.

---

## WHY THIS MATTERS

As Terraform projects grow, you start copying the same backend configuration, provider blocks, and variable definitions across dozens of directories. Each environment (dev, staging, prod) has nearly identical code with only values changed. Terragrunt solves this duplication problem. It is a thin wrapper around Terraform that provides features Terraform itself lacks: DRY backend configuration, cross-module dependency management, automatic code generation, and hierarchical variable inheritance. Most large-scale Terraform deployments in production use Terragrunt or a similar wrapper.

---

## Story: The Hotel Chain Manager

Imagine the Taj Hotels group manages 100+ properties across India. Each hotel needs the same systems: guest check-in, room service, housekeeping, billing. But each hotel has different configurations: room counts, restaurant menus, local tax rates, staff schedules.

Without a central management system, each hotel manager would independently set up these systems, copying procedures from other hotels and making local modifications. When corporate wants to change the check-in process globally, they have to update 100 hotels individually.

Terragrunt is the corporate hotel management system. The systems (Terraform modules) are defined once. Each hotel (environment/region) gets a small configuration file that says "use the standard check-in system, but with these local settings." When the standard changes, every hotel gets it automatically.

The hotel chain's structure looks like this:
- **Corporate HQ** defines the standard systems (Terraform modules)
- **Regional offices** configure regional defaults (Terragrunt regional config)
- **Individual hotels** specify local overrides (Terragrunt per-environment config)

This three-tier hierarchy maps directly to how Terragrunt organizes infrastructure code.

---

## Terragrunt Directory Structure

```mermaid
graph TB
    subgraph "Repository Structure"
        ROOT["terragrunt.hcl<br/>(root config)"]

        subgraph "modules/ (Terraform)"
            M_VPC[modules/vpc/]
            M_EKS[modules/eks/]
            M_RDS[modules/rds/]
            M_S3[modules/s3/]
        end

        subgraph "environments/"
            subgraph "dev/"
                DEV_ROOT["dev/env.hcl"]
                DEV_VPC["dev/vpc/<br/>terragrunt.hcl"]
                DEV_EKS["dev/eks/<br/>terragrunt.hcl"]
                DEV_RDS["dev/rds/<br/>terragrunt.hcl"]
            end
            subgraph "staging/"
                STG_ROOT["staging/env.hcl"]
                STG_VPC["staging/vpc/<br/>terragrunt.hcl"]
                STG_EKS["staging/eks/<br/>terragrunt.hcl"]
                STG_RDS["staging/rds/<br/>terragrunt.hcl"]
            end
            subgraph "prod/"
                PRD_ROOT["prod/env.hcl"]
                PRD_VPC["prod/vpc/<br/>terragrunt.hcl"]
                PRD_EKS["prod/eks/<br/>terragrunt.hcl"]
                PRD_RDS["prod/rds/<br/>terragrunt.hcl"]
            end
        end
    end

    ROOT --> DEV_ROOT
    ROOT --> STG_ROOT
    ROOT --> PRD_ROOT

    DEV_VPC --> M_VPC
    DEV_EKS --> M_EKS
    DEV_RDS --> M_RDS

    STG_VPC --> M_VPC
    STG_EKS --> M_EKS
    STG_RDS --> M_RDS

    PRD_VPC --> M_VPC
    PRD_EKS --> M_EKS
    PRD_RDS --> M_RDS

    style ROOT fill:#f96,stroke:#333
    style DEV_ROOT fill:#4CAF50,stroke:#333,color:#fff
    style STG_ROOT fill:#FFC107,stroke:#333
    style PRD_ROOT fill:#F44336,stroke:#333,color:#fff
```

## Dependency Graph

```mermaid
graph LR
    VPC[VPC Module] --> EKS[EKS Module]
    VPC --> RDS[RDS Module]
    VPC --> S3[S3 Module]
    EKS --> APP[App Deployment]
    RDS --> APP
    S3 --> APP

    style VPC fill:#4CAF50,stroke:#333,color:#fff
    style EKS fill:#2196F3,stroke:#333,color:#fff
    style RDS fill:#FF9800,stroke:#333
    style S3 fill:#9C27B0,stroke:#333,color:#fff
    style APP fill:#F44336,stroke:#333,color:#fff
```

---

## Installation

```bash
# macOS
brew install terragrunt

# Linux
curl -L -o terragrunt https://github.com/gruntwork-io/terragrunt/releases/latest/download/terragrunt_linux_amd64
chmod +x terragrunt && mv terragrunt /usr/local/bin/

# Verify
terragrunt --version

# Terragrunt requires Terraform
terraform --version
```

---

## Problem 1: DRY Backend Configuration

### Without Terragrunt (Repetitive)

Every environment directory has a nearly identical backend block:

```hcl
# environments/dev/vpc/backend.tf
terraform {
  backend "s3" {
    bucket         = "mycompany-terraform-state"
    key            = "dev/vpc/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "terraform-locks"
    encrypt        = true
  }
}

# environments/staging/vpc/backend.tf — Same except key = "staging/vpc/..."
# environments/prod/vpc/backend.tf — Same except key = "prod/vpc/..."
# environments/dev/eks/backend.tf — Same except key = "dev/eks/..."
# ... repeated for every module in every environment
```

### With Terragrunt (DRY)

Define the backend once at the root:

```hcl
# terragrunt.hcl (root)

remote_state {
  backend = "s3"

  config = {
    bucket         = "mycompany-terraform-state"
    key            = "${path_relative_to_include()}/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "terraform-locks"
    encrypt        = true

    # Auto-create bucket and DynamoDB table if they don't exist
    s3_bucket_tags = {
      ManagedBy = "terragrunt"
    }
    dynamodb_table_tags = {
      ManagedBy = "terragrunt"
    }
  }

  generate = {
    path      = "backend.tf"
    if_exists = "overwrite_terragrunt"
  }
}
```

The `${path_relative_to_include()}` function automatically generates unique state keys:
- `environments/dev/vpc/terragrunt.hcl` gets key `environments/dev/vpc/terraform.tfstate`
- `environments/prod/eks/terragrunt.hcl` gets key `environments/prod/eks/terraform.tfstate`

---

## Problem 2: DRY Provider Configuration

### Root Configuration with Provider Generation

```hcl
# terragrunt.hcl (root)

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"

  contents = <<EOF
provider "aws" {
  region = "${local.aws_region}"

  default_tags {
    tags = {
      Environment = "${local.environment}"
      ManagedBy   = "terraform"
      Project     = "${local.project_name}"
    }
  }
}
EOF
}

locals {
  # Parse the environment from the directory path
  environment = read_terragrunt_config(find_in_parent_folders("env.hcl")).locals.environment
  aws_region  = read_terragrunt_config(find_in_parent_folders("env.hcl")).locals.aws_region
  project_name = "hotel-management"
}
```

---

## Problem 3: Hierarchical Variable Inheritance

### Root Level — Common Variables

```hcl
# terragrunt.hcl (root)

locals {
  project_name = "taj-hotels"
  aws_account  = "123456789012"
}
```

### Environment Level — Environment Variables

```hcl
# environments/dev/env.hcl

locals {
  environment  = "dev"
  aws_region   = "ap-south-1"
  instance_size = "small"
}
```

```hcl
# environments/prod/env.hcl

locals {
  environment  = "prod"
  aws_region   = "ap-south-1"
  instance_size = "large"
}
```

### Module Level — Specific Configuration

```hcl
# environments/dev/vpc/terragrunt.hcl

include "root" {
  path = find_in_parent_folders()
}

locals {
  env_vars = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  environment = local.env_vars.locals.environment
}

terraform {
  source = "../../../modules/vpc"
}

inputs = {
  environment = local.environment
  vpc_cidr    = "10.0.0.0/16"

  public_subnets  = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnets = ["10.0.10.0/24", "10.0.11.0/24"]

  enable_nat_gateway = local.environment == "prod" ? true : false
}
```

---

## Problem 4: Dependency Management

### Declaring Dependencies

```hcl
# environments/dev/eks/terragrunt.hcl

include "root" {
  path = find_in_parent_folders()
}

terraform {
  source = "../../../modules/eks"
}

# EKS depends on VPC — Terragrunt ensures VPC is applied first
dependency "vpc" {
  config_path = "../vpc"

  # Mock outputs for `terragrunt plan` when VPC hasn't been applied yet
  mock_outputs = {
    vpc_id             = "vpc-mock-12345"
    private_subnet_ids = ["subnet-mock-1", "subnet-mock-2"]
  }
  mock_outputs_allowed_terraform_commands = ["plan", "validate"]
}

inputs = {
  cluster_name       = "dev-eks-cluster"
  vpc_id             = dependency.vpc.outputs.vpc_id
  subnet_ids         = dependency.vpc.outputs.private_subnet_ids
  kubernetes_version = "1.29"
  node_instance_type = "t3.medium"
  desired_capacity   = 2
}
```

### RDS Depends on VPC

```hcl
# environments/dev/rds/terragrunt.hcl

include "root" {
  path = find_in_parent_folders()
}

terraform {
  source = "../../../modules/rds"
}

dependency "vpc" {
  config_path = "../vpc"

  mock_outputs = {
    vpc_id             = "vpc-mock-12345"
    private_subnet_ids = ["subnet-mock-1", "subnet-mock-2"]
    database_sg_id     = "sg-mock-12345"
  }
  mock_outputs_allowed_terraform_commands = ["plan", "validate"]
}

inputs = {
  db_name            = "hoteldb"
  engine             = "postgres"
  engine_version     = "15.4"
  instance_class     = "db.t3.micro"
  allocated_storage  = 20
  vpc_id             = dependency.vpc.outputs.vpc_id
  subnet_ids         = dependency.vpc.outputs.private_subnet_ids
  security_group_id  = dependency.vpc.outputs.database_sg_id
}
```

---

## Generate Blocks

Generate blocks create Terraform files dynamically. This is useful for provider configuration, backend configuration, and boilerplate.

```hcl
# Generate a versions.tf file
generate "versions" {
  path      = "versions.tf"
  if_exists = "overwrite_terragrunt"

  contents = <<EOF
terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}
EOF
}

# Generate a locals.tf with common variables
generate "common_locals" {
  path      = "common_locals.tf"
  if_exists = "overwrite_terragrunt"

  contents = <<EOF
locals {
  common_tags = {
    Project     = "${local.project_name}"
    Environment = "${local.environment}"
    ManagedBy   = "terraform"
    Region      = "${local.aws_region}"
  }
}
EOF
}
```

---

## Terragrunt Commands

```bash
# Equivalent to terraform commands
terragrunt init
terragrunt plan
terragrunt apply
terragrunt destroy
terragrunt output

# Terragrunt-specific: Run across all modules in dependency order
terragrunt run-all init
terragrunt run-all plan
terragrunt run-all apply
terragrunt run-all destroy

# Show dependency graph
terragrunt graph-dependencies

# Run only specific modules
terragrunt run-all apply --terragrunt-include-dir "*/vpc" --terragrunt-include-dir "*/eks"

# Validate all configurations
terragrunt run-all validate

# Format all HCL files
terragrunt hclfmt
```

### run-all Behavior

```bash
# Apply all modules in dependency order
$ terragrunt run-all apply

# Terragrunt automatically determines the order:
# 1. vpc (no dependencies)
# 2. eks, rds, s3 (depend on vpc — applied in parallel)
# 3. app (depends on eks + rds — applied last)

# Destroy in reverse dependency order
$ terragrunt run-all destroy

# Terragrunt destroys in reverse:
# 1. app
# 2. eks, rds, s3 (in parallel)
# 3. vpc
```

---

## Complete Example: Full Project Layout

```
infrastructure/
  terragrunt.hcl                    # Root config (backend, provider generation)

  modules/                          # Terraform modules (pure Terraform, no Terragrunt)
    vpc/
      main.tf
      variables.tf
      outputs.tf
    eks/
      main.tf
      variables.tf
      outputs.tf
    rds/
      main.tf
      variables.tf
      outputs.tf
    s3/
      main.tf
      variables.tf
      outputs.tf

  environments/
    _common/
      common.hcl                    # Shared across all environments

    dev/
      env.hcl                       # Dev-specific variables
      vpc/
        terragrunt.hcl              # VPC config for dev
      eks/
        terragrunt.hcl              # EKS config for dev
      rds/
        terragrunt.hcl              # RDS config for dev

    staging/
      env.hcl
      vpc/
        terragrunt.hcl
      eks/
        terragrunt.hcl
      rds/
        terragrunt.hcl

    prod/
      env.hcl
      vpc/
        terragrunt.hcl
      eks/
        terragrunt.hcl
      rds/
        terragrunt.hcl
```

### Root terragrunt.hcl

```hcl
# infrastructure/terragrunt.hcl

locals {
  env_vars    = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  environment = local.env_vars.locals.environment
  aws_region  = local.env_vars.locals.aws_region
  project     = "taj-hotels"
}

# DRY backend
remote_state {
  backend = "s3"
  config = {
    bucket         = "${local.project}-terraform-state"
    key            = "${path_relative_to_include()}/terraform.tfstate"
    region         = local.aws_region
    dynamodb_table = "${local.project}-terraform-locks"
    encrypt        = true
  }
  generate = {
    path      = "backend.tf"
    if_exists = "overwrite_terragrunt"
  }
}

# DRY provider
generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "aws" {
  region = "${local.aws_region}"
  default_tags {
    tags = {
      Environment = "${local.environment}"
      Project     = "${local.project}"
      ManagedBy   = "terragrunt"
    }
  }
}
EOF
}

# Common Terraform settings
generate "versions" {
  path      = "versions.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}
EOF
}
```

### Environment-Level Config

```hcl
# environments/dev/env.hcl

locals {
  environment    = "dev"
  aws_region     = "ap-south-1"
  instance_class = "t3.micro"
  min_capacity   = 1
  max_capacity   = 2
}
```

```hcl
# environments/prod/env.hcl

locals {
  environment    = "prod"
  aws_region     = "ap-south-1"
  instance_class = "t3.large"
  min_capacity   = 3
  max_capacity   = 10
}
```

---

## Terragrunt vs Plain Terraform

| Aspect | Plain Terraform | Terragrunt |
|--------|----------------|------------|
| Backend config | Repeated per directory | Defined once at root |
| Provider config | Repeated per directory | Generated from root |
| Cross-module dependencies | `terraform_remote_state` data source | `dependency` block |
| Multi-module apply | Manual, one at a time | `terragrunt run-all apply` |
| Destroy order | Manual reverse order | Automatic reverse dependency |
| Variable inheritance | None (copy-paste) | Hierarchical `include` + `read_terragrunt_config` |
| Learning curve | Low | Medium |
| Community adoption | Universal | Large (especially enterprise) |
| Required tooling | Terraform only | Terraform + Terragrunt |

---

## Common Patterns

### Pattern 1: Before/After Hooks

```hcl
terraform {
  source = "../../../modules/vpc"

  before_hook "tflint" {
    commands = ["plan", "apply"]
    execute  = ["tflint", "--init"]
  }

  before_hook "checkov" {
    commands = ["plan", "apply"]
    execute  = ["checkov", "-d", ".", "--quiet"]
  }

  after_hook "notify" {
    commands     = ["apply"]
    execute      = ["bash", "-c", "echo 'VPC apply completed for ${local.environment}'"]
    run_on_error = true
  }
}
```

### Pattern 2: Conditionally Include Modules

```hcl
# Only create RDS in staging and prod, not in dev
# environments/dev/rds/terragrunt.hcl

locals {
  env_vars    = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  environment = local.env_vars.locals.environment
}

terraform {
  source = local.environment == "dev" ? null : "../../../modules/rds"
}

# Or use skip
skip = local.environment == "dev"
```

### Pattern 3: Multiple AWS Accounts

```hcl
# environments/prod/env.hcl
locals {
  environment = "prod"
  aws_region  = "ap-south-1"
  aws_account = "111111111111"  # Production account
}

# environments/dev/env.hcl
locals {
  environment = "dev"
  aws_region  = "ap-south-1"
  aws_account = "222222222222"  # Development account
}

# Root terragrunt.hcl — assume role into correct account
generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "aws" {
  region = "${local.aws_region}"
  assume_role {
    role_arn = "arn:aws:iam::${local.aws_account}:role/TerraformRole"
  }
}
EOF
}
```

---

## Troubleshooting

| Issue | Cause | Solution |
|-------|-------|----------|
| `Error finding root terragrunt.hcl` | Missing `include` or wrong path | Check `find_in_parent_folders()` chain |
| `Dependency cycle detected` | A depends on B which depends on A | Refactor to remove circular dependency |
| `Mock outputs type mismatch` | Mock type doesn't match module output type | Match mock output types exactly |
| `run-all hangs` | One module waiting for lock | Check for stale locks, use `-lock-timeout` |
| `Generated files conflict` | Manual files collide with generated | Use `if_exists = "overwrite_terragrunt"` |
| `Cannot find module source` | Relative path wrong | Use `../../../modules/` relative to the terragrunt.hcl |

---

## Key Takeaways

1. **Terragrunt eliminates copy-paste** — Backend configuration, provider blocks, and common variables are defined once and inherited everywhere, just like Taj Hotels' corporate standards.

2. **Dependencies are first-class citizens** — The `dependency` block lets you pass outputs from one module to another without `terraform_remote_state` data sources or hardcoded values.

3. **`run-all` respects dependency order** — `terragrunt run-all apply` applies VPC before EKS, and `run-all destroy` destroys EKS before VPC. No manual ordering needed.

4. **Generate blocks reduce boilerplate** — Provider configs, version constraints, and common locals are generated dynamically, not maintained manually in each directory.

5. **Mock outputs enable independent planning** — When the VPC hasn't been applied yet, EKS can still `terragrunt plan` using mock VPC outputs. This is essential for CI/CD.

6. **Hierarchical config matches organizational structure** — Root config for company-wide settings, environment config for per-environment values, module config for specific resources. Like corporate, regional, and hotel-level management.

7. **Terragrunt is an addition, not a replacement** — Terraform modules remain pure Terraform. Terragrunt only orchestrates them. You can always fall back to plain Terraform if needed.

---

*Lesson 39 Complete — You now understand how Terragrunt keeps large Terraform projects DRY and manageable.*
