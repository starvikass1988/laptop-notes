# Workspaces and Environments

## Topic: Terraform workspace commands, environment separation strategies, workspaces vs directory-based approaches

---

## WHY THIS MATTERS

Every real-world application runs in multiple environments: development, staging, and production at minimum. These environments share the same infrastructure blueprints but differ in scale, configuration, and access controls.

The question is not whether you need multiple environments — you do. The question is how to manage them. Do you copy-paste your Terraform code into separate directories? Do you use Terraform workspaces? Do you use a combination?

Getting this wrong means drift between environments, forgotten changes in dev that never make it to prod, or — worst case — accidentally running a destructive command against production because you forgot which environment was active.

Getting this right means confidence. You know that what you tested in staging is exactly what you are deploying to prod, scaled appropriately.

---

## The Story: The Multiplex Cinema

Imagine you own a multiplex cinema — a building with multiple screens. Screen 1, Screen 2, Screen 3. Each screen shows a different movie, has different seating capacity, maybe different sound systems. But they all share the same building, the same ticketing system, the same popcorn counter.

**Terraform workspaces** are like screens in a multiplex. Same building (same Terraform code), but each screen (workspace) has its own state — its own "what is currently playing" (what is currently deployed). You switch between screens using the intercom. "Screen 2, what is playing?" "Screen 2, play the new movie."

Now imagine you also own a completely separate cinema across town. Different building, different management, different concession stands. That is a **directory-based** separation. The code might be similar, but the operations are fully independent.

The multiplex approach (workspaces) is efficient when screens are truly similar. The separate-buildings approach (directories) is safer when environments have fundamentally different requirements, compliance needs, or operational teams.

Most production setups end up using **directory-based separation for environments** and **workspaces for lightweight variants** (like feature branches or testing).

---

## Terraform Workspace Commands

### Essential Commands

```bash
# List all workspaces (* marks the current one)
terraform workspace list

# Show the current workspace
terraform workspace show

# Create a new workspace
terraform workspace new dev

# Switch to an existing workspace
terraform workspace select prod

# Delete a workspace (must switch away first)
terraform workspace select default
terraform workspace delete dev
```

### What Happens When You Create a Workspace

```mermaid
sequenceDiagram
    participant User
    participant TF as Terraform
    participant FS as File System
    participant State as State Storage

    User->>TF: terraform workspace new staging
    TF->>FS: Create terraform.tfstate.d/staging/
    TF->>State: Initialize empty state for "staging"
    TF-->>User: Created and switched to workspace "staging"

    Note over State: Each workspace has its<br>own independent state file

    User->>TF: terraform workspace select default
    TF->>State: Switch to default state
    TF-->>User: Switched to workspace "default"
```

### Workspace State Isolation

```mermaid
graph TB
    subgraph "Same Terraform Code"
        Code["main.tf<br>variables.tf<br>outputs.tf"]
    end

    subgraph "Workspace: default"
        DS["terraform.tfstate<br>(default state)"]
        DR["Resources:<br>- vpc-default<br>- subnet-default"]
    end

    subgraph "Workspace: dev"
        DevS["terraform.tfstate.d/dev/<br>terraform.tfstate"]
        DevR["Resources:<br>- vpc-dev<br>- subnet-dev"]
    end

    subgraph "Workspace: staging"
        StagS["terraform.tfstate.d/staging/<br>terraform.tfstate"]
        StagR["Resources:<br>- vpc-staging<br>- subnet-staging"]
    end

    subgraph "Workspace: prod"
        ProdS["terraform.tfstate.d/prod/<br>terraform.tfstate"]
        ProdR["Resources:<br>- vpc-prod<br>- subnet-prod"]
    end

    Code --> DS
    Code --> DevS
    Code --> StagS
    Code --> ProdS

    DS --> DR
    DevS --> DevR
    StagS --> StagR
    ProdS --> ProdR

    style Code fill:#7b42bc,stroke:#232f3e,color:#fff
    style DS fill:#ff9900,stroke:#232f3e,color:#fff
    style DevS fill:#3b48cc,stroke:#232f3e,color:#fff
    style StagS fill:#1b660f,stroke:#232f3e,color:#fff
    style ProdS fill:#d13212,stroke:#232f3e,color:#fff
```

---

## Using terraform.workspace in Code

The `terraform.workspace` variable returns the name of the current workspace as a string. You can use it to customize resources per environment.

### Basic Usage

```hcl
variable "instance_type_map" {
  description = "Instance types per environment"
  type        = map(string)
  default = {
    default = "t3.micro"
    dev     = "t3.micro"
    staging = "t3.small"
    prod    = "t3.large"
  }
}

resource "aws_instance" "app" {
  ami           = var.ami_id
  instance_type = lookup(var.instance_type_map, terraform.workspace, "t3.micro")

  tags = {
    Name        = "${terraform.workspace}-app-server"
    Environment = terraform.workspace
  }
}
```

### Scaling Per Environment

```hcl
locals {
  env_config = {
    dev = {
      instance_type    = "t3.micro"
      instance_count   = 1
      enable_monitoring = false
      multi_az         = false
    }
    staging = {
      instance_type    = "t3.small"
      instance_count   = 2
      enable_monitoring = true
      multi_az         = false
    }
    prod = {
      instance_type    = "t3.large"
      instance_count   = 3
      enable_monitoring = true
      multi_az         = true
    }
  }

  # Current environment config (falls back to dev)
  config = lookup(local.env_config, terraform.workspace, local.env_config["dev"])
}

resource "aws_instance" "app" {
  count         = local.config.instance_count
  ami           = var.ami_id
  instance_type = local.config.instance_type

  monitoring = local.config.enable_monitoring

  tags = {
    Name        = "${terraform.workspace}-app-${count.index + 1}"
    Environment = terraform.workspace
  }
}

resource "aws_db_instance" "main" {
  identifier     = "${terraform.workspace}-database"
  engine         = "postgres"
  engine_version = "15"
  instance_class = terraform.workspace == "prod" ? "db.r6g.large" : "db.t3.micro"
  multi_az       = local.config.multi_az

  # Prevent accidental deletion of prod database
  deletion_protection = terraform.workspace == "prod" ? true : false

  tags = {
    Environment = terraform.workspace
  }
}
```

### Remote State with Workspaces

When using S3 backend, workspaces create separate state paths:

```hcl
terraform {
  backend "s3" {
    bucket         = "my-terraform-state"
    key            = "infrastructure/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "terraform-locks"
    encrypt        = true
  }
}

# State file paths per workspace:
# default:  s3://my-terraform-state/infrastructure/terraform.tfstate
# dev:      s3://my-terraform-state/env:/dev/infrastructure/terraform.tfstate
# staging:  s3://my-terraform-state/env:/staging/infrastructure/terraform.tfstate
# prod:     s3://my-terraform-state/env:/prod/infrastructure/terraform.tfstate
```

---

## Directory-Based Environment Separation

### Structure

```
infrastructure/
  modules/
    vpc/
      main.tf
      variables.tf
      outputs.tf
    compute/
      main.tf
      variables.tf
      outputs.tf
    database/
      main.tf
      variables.tf
      outputs.tf

  environments/
    dev/
      main.tf           # Calls modules with dev-specific values
      variables.tf
      terraform.tfvars
      backend.tf        # Points to dev state bucket/path
    staging/
      main.tf           # Same modules, different values
      variables.tf
      terraform.tfvars
      backend.tf        # Points to staging state bucket/path
    prod/
      main.tf           # Same modules, different values
      variables.tf
      terraform.tfvars
      backend.tf        # Points to prod state bucket/path
```

### How It Works

```mermaid
graph TB
    subgraph "Shared Modules"
        VPC["modules/vpc/"]
        Compute["modules/compute/"]
        DB["modules/database/"]
    end

    subgraph "environments/dev/"
        DevMain["main.tf"]
        DevVars["terraform.tfvars<br>instance_type = t3.micro<br>count = 1"]
        DevBackend["backend.tf<br>key = dev/terraform.tfstate"]
        DevState["State: dev resources"]
    end

    subgraph "environments/staging/"
        StagMain["main.tf"]
        StagVars["terraform.tfvars<br>instance_type = t3.small<br>count = 2"]
        StagBackend["backend.tf<br>key = staging/terraform.tfstate"]
        StagState["State: staging resources"]
    end

    subgraph "environments/prod/"
        ProdMain["main.tf"]
        ProdVars["terraform.tfvars<br>instance_type = t3.large<br>count = 3"]
        ProdBackend["backend.tf<br>key = prod/terraform.tfstate"]
        ProdState["State: prod resources"]
    end

    DevMain --> VPC
    DevMain --> Compute
    DevMain --> DB
    StagMain --> VPC
    StagMain --> Compute
    StagMain --> DB
    ProdMain --> VPC
    ProdMain --> Compute
    ProdMain --> DB

    style VPC fill:#7b42bc,stroke:#232f3e,color:#fff
    style Compute fill:#7b42bc,stroke:#232f3e,color:#fff
    style DB fill:#7b42bc,stroke:#232f3e,color:#fff
    style DevState fill:#3b48cc,stroke:#232f3e,color:#fff
    style StagState fill:#1b660f,stroke:#232f3e,color:#fff
    style ProdState fill:#d13212,stroke:#232f3e,color:#fff
```

### Example: environments/dev/main.tf

```hcl
terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  backend "s3" {
    bucket         = "mycompany-terraform-state"
    key            = "dev/infrastructure/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "terraform-locks"
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Environment = "dev"
      ManagedBy   = "terraform"
      Project     = var.project_name
    }
  }
}

module "vpc" {
  source = "../../modules/vpc"

  environment     = "dev"
  vpc_cidr        = var.vpc_cidr
  public_subnets  = var.public_subnets
  private_subnets = var.private_subnets
  enable_nat      = false  # Save money in dev
}

module "compute" {
  source = "../../modules/compute"

  environment   = "dev"
  instance_type = var.instance_type
  instance_count = var.instance_count
  vpc_id        = module.vpc.vpc_id
  subnet_ids    = module.vpc.private_subnet_ids
}

module "database" {
  source = "../../modules/database"

  environment         = "dev"
  instance_class      = "db.t3.micro"
  multi_az            = false
  deletion_protection = false
  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnet_ids
}
```

### Example: environments/dev/terraform.tfvars

```hcl
aws_region   = "us-east-1"
project_name = "myapp"
vpc_cidr     = "10.0.0.0/16"

public_subnets = {
  "public-1" = { cidr = "10.0.1.0/24", az = "us-east-1a" }
}

private_subnets = {
  "private-1" = { cidr = "10.0.101.0/24", az = "us-east-1a" }
}

instance_type  = "t3.micro"
instance_count = 1
```

### Example: environments/prod/terraform.tfvars

```hcl
aws_region   = "us-east-1"
project_name = "myapp"
vpc_cidr     = "10.1.0.0/16"  # Different CIDR for prod

public_subnets = {
  "public-1" = { cidr = "10.1.1.0/24", az = "us-east-1a" }
  "public-2" = { cidr = "10.1.2.0/24", az = "us-east-1b" }
  "public-3" = { cidr = "10.1.3.0/24", az = "us-east-1c" }
}

private_subnets = {
  "private-1" = { cidr = "10.1.101.0/24", az = "us-east-1a" }
  "private-2" = { cidr = "10.1.102.0/24", az = "us-east-1b" }
  "private-3" = { cidr = "10.1.103.0/24", az = "us-east-1c" }
}

instance_type  = "t3.large"
instance_count = 3
```

---

## Workspaces vs Directory-Based: Comparison

| Aspect | Workspaces | Directory-Based |
|--------|-----------|-----------------|
| **Code duplication** | None — single codebase | Minimal — shared modules, per-env config |
| **State isolation** | Same backend, different paths | Completely separate backends possible |
| **Drift risk** | Low (same code) | Medium (env-specific code can diverge) |
| **Flexibility** | Limited (must use same providers, same structure) | High (each env can be fully customized) |
| **Accidental cross-env changes** | Risk: wrong workspace selected | Low: must `cd` to wrong directory |
| **CI/CD complexity** | Must manage workspace selection | Simpler: just `cd` and `apply` |
| **Team access control** | Hard to restrict per workspace | Easy: separate repos or directory permissions |
| **Provider configuration** | Same for all workspaces | Can differ per environment |
| **Best for** | Small teams, similar environments | Large teams, regulated environments |

### When to Use Workspaces

- **Feature branch environments**: Spin up temporary infrastructure for testing
- **Regional deployments**: Same config, different AWS regions
- **Small teams** where everyone can access all environments
- **Simple infrastructure** that does not vary much between environments

### When to Use Directory-Based

- **Production environments** that need strict access controls
- **Environments with different providers** (e.g., prod uses a different AWS account)
- **Regulated industries** where prod and non-prod must be isolated
- **Large teams** where different teams own different environments
- **Complex infrastructure** where prod has resources that dev does not

---

## The Hybrid Approach (Recommended)

Most mature organizations use a combination:

```
infrastructure/
  modules/                    # Shared modules
    vpc/
    compute/
    database/

  live/
    dev/                      # Directory per major environment
      us-east-1/              # Workspaces for regional variants
        main.tf
        backend.tf
    staging/
      us-east-1/
        main.tf
        backend.tf
    prod/
      us-east-1/              # Separate directory for prod safety
        main.tf
        backend.tf
      eu-west-1/              # Workspace for multi-region
        main.tf
        backend.tf
```

```mermaid
graph TB
    subgraph "Level 1: Directory Separation (Environments)"
        Dev["dev/"]
        Staging["staging/"]
        Prod["prod/"]
    end

    subgraph "Level 2: Workspaces (Variants)"
        DevWS["dev workspace: feature-x"]
        StagWS["staging workspace: default"]
        ProdWS1["prod workspace: us-east-1"]
        ProdWS2["prod workspace: eu-west-1"]
    end

    Dev --> DevWS
    Staging --> StagWS
    Prod --> ProdWS1
    Prod --> ProdWS2

    style Dev fill:#3b48cc,stroke:#232f3e,color:#fff
    style Staging fill:#1b660f,stroke:#232f3e,color:#fff
    style Prod fill:#d13212,stroke:#232f3e,color:#fff
```

---

## Safety Practices for Multi-Environment Terraform

### 1. Always Know Your Current Workspace

```bash
# Add to your shell prompt (bash)
export PS1='[\$(terraform workspace show 2>/dev/null || echo "no-tf")] \w $ '

# Or check before every apply
terraform workspace show
```

### 2. Use Workspace-Aware Resource Naming

```hcl
locals {
  name_prefix = "${var.project}-${terraform.workspace}"
}

resource "aws_instance" "app" {
  tags = {
    Name = "${local.name_prefix}-app"
  }
}
```

### 3. Protect Production

```hcl
# Prevent accidental destruction of prod resources
resource "aws_db_instance" "main" {
  deletion_protection = terraform.workspace == "prod"

  lifecycle {
    prevent_destroy = true  # Extra safety in prod configs
  }
}
```

### 4. Use Different AWS Accounts Per Environment

```hcl
# In directory-based setup, each environment assumes a different role
provider "aws" {
  region = var.aws_region

  assume_role {
    role_arn = "arn:aws:iam::${var.aws_account_id}:role/TerraformDeployRole"
  }
}
```

### 5. Require Approval for Production Changes

```bash
# In CI/CD pipeline:
# dev and staging: auto-approve
terraform apply -auto-approve

# prod: manual approval required
terraform plan -out=plan.tfplan
# Wait for human approval...
terraform apply plan.tfplan
```

---

## Common Workspace Patterns

### Pattern 1: Feature Branch Environments

```bash
# Developer creates a feature branch environment
git checkout -b feature/new-api
terraform workspace new feature-new-api

terraform apply -var="instance_count=1"

# Test the feature...

# Clean up when done
terraform destroy -auto-approve
terraform workspace select default
terraform workspace delete feature-new-api
```

### Pattern 2: Workspace-Based Variable Files

```bash
# Use workspace name to select the right tfvars file
terraform apply -var-file="environments/${terraform.workspace}.tfvars"

# Or in a Makefile:
# make apply ENV=staging
# → terraform workspace select staging && terraform apply -var-file=staging.tfvars
```

### Pattern 3: Data Source Cross-Workspace References

```hcl
# In the "app" workspace, read networking state from the "network" workspace
data "terraform_remote_state" "network" {
  backend = "s3"

  config = {
    bucket = "my-terraform-state"
    key    = "env:/${terraform.workspace}/network/terraform.tfstate"
    region = "us-east-1"
  }
}

resource "aws_instance" "app" {
  subnet_id = data.terraform_remote_state.network.outputs.private_subnet_id
}
```

---

## Troubleshooting

| Problem | Cause | Solution |
|---------|-------|----------|
| `terraform workspace select` fails | Workspace does not exist | Run `terraform workspace new <name>` first |
| Resources created in wrong environment | Wrong workspace was active | Always run `terraform workspace show` before apply |
| State files mixed up | Backend misconfiguration | Verify backend key includes workspace path |
| Cannot delete workspace | Resources still exist in that workspace | Switch to the workspace, run `terraform destroy`, then delete |
| `terraform.workspace` returns "default" | Not using workspaces or forgot to switch | Run `terraform workspace select <name>` |

---

## Quick Reference: Workspace Commands

| Command | Description |
|---------|-------------|
| `terraform workspace list` | List all workspaces |
| `terraform workspace show` | Show current workspace name |
| `terraform workspace new <name>` | Create and switch to new workspace |
| `terraform workspace select <name>` | Switch to existing workspace |
| `terraform workspace delete <name>` | Delete a workspace (must be empty) |
| `terraform workspace delete -force <name>` | Delete workspace even if it has state |

---

## Key Takeaways

1. **Workspaces provide state isolation, not code isolation** — All workspaces share the same Terraform code. Only the state differs. This is great for identical-but-scaled environments, but limiting when environments need fundamentally different configurations.

2. **Directory-based separation is safer for production** — When prod and non-prod are in separate directories (or repos), the risk of accidentally applying to the wrong environment drops to near zero. This is the preferred approach for regulated or critical workloads.

3. **The hybrid approach is the industry standard** — Use directories for major environment boundaries (dev/staging/prod) and workspaces for lightweight variants within those boundaries (regional deployments, feature branches).

4. **`terraform.workspace` is a simple string** — Use it in `lookup()` calls, conditional expressions, and resource naming to customize behavior per workspace.

5. **Always know which workspace is active** — Add workspace awareness to your shell prompt, CI/CD pipeline, and team workflows. A `terraform apply` in the wrong workspace can be catastrophic.

6. **Use shared modules to reduce duplication** — Whether using workspaces or directories, the actual infrastructure logic should live in modules. Environments only provide configuration values.

7. **Protect production with multiple layers** — `deletion_protection`, `prevent_destroy`, separate AWS accounts, manual approval gates, and restricted IAM permissions. No single safeguard is enough.

---

## What Comes Next

In the next lesson, we explore **Terraform Cloud and HCP** — HashiCorp's managed platform that provides remote state, remote runs, policy enforcement, and team collaboration features that solve many of the multi-environment challenges we discussed here.
