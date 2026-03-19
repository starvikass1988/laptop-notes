# Project 4: Production Infrastructure with Modules, Environments, CI/CD, and Tests

## What It Builds

This project implements a **production-grade Terraform codebase** that demonstrates how real companies structure their infrastructure as code. It goes beyond single-file configurations to show:

- **Reusable modules** for VPC, Compute, and Database that encapsulate best practices
- **Environment separation** (dev vs. prod) with different sizing, HA, and cost profiles
- **Remote state** in S3 with DynamoDB locking for team collaboration
- **CI/CD pipeline** with format checks, validation, linting, plan-on-PR, and apply-on-merge
- **Native Terraform tests** for module validation

**Key design decisions:**
- Dev uses single NAT Gateway, small instances, single-AZ RDS (~$85/month)
- Prod uses NAT-per-AZ, larger instances, Multi-AZ RDS, flow logs (~$500+/month)
- Modules enforce security: IMDSv2, encrypted EBS, private subnets, SG chaining
- CI/CD requires PR approval before any production changes are applied

## Architecture Diagram

```mermaid
graph TB
    subgraph Modules["Reusable Modules"]
        direction LR
        VPC_Mod["modules/vpc/<br/>VPC, Subnets, NAT,<br/>Route Tables, Flow Logs"]
        Compute_Mod["modules/compute/<br/>ALB, ASG, Launch Template,<br/>Security Groups"]
        DB_Mod["modules/database/<br/>RDS PostgreSQL,<br/>Subnet Group, SG"]
    end

    subgraph DevEnv["environments/dev/"]
        Dev_Main["main.tf<br/>single NAT, t3.micro,<br/>single-AZ RDS"]
        Dev_Backend["backend.tf<br/>S3 state: .../dev/"]
    end

    subgraph ProdEnv["environments/prod/"]
        Prod_Main["main.tf<br/>NAT per AZ, t3.small,<br/>Multi-AZ RDS, flow logs"]
        Prod_Backend["backend.tf<br/>S3 state: .../prod/"]
    end

    Dev_Main -->|"module calls"| VPC_Mod
    Dev_Main -->|"module calls"| Compute_Mod
    Dev_Main -->|"module calls"| DB_Mod

    Prod_Main -->|"module calls"| VPC_Mod
    Prod_Main -->|"module calls"| Compute_Mod
    Prod_Main -->|"module calls"| DB_Mod

    style Modules fill:#e8f5e9,stroke:#2e7d32
    style DevEnv fill:#e3f2fd,stroke:#1976d2
    style ProdEnv fill:#fce4ec,stroke:#c62828
```

**Infrastructure per environment:**

```mermaid
graph TB
    Internet["Internet"]

    subgraph VPC["VPC Module"]
        IGW["Internet<br/>Gateway"]
        subgraph Public["Public Subnets (2-3 AZs)"]
            ALB["ALB"]
            NAT["NAT GW<br/>(1 in dev,<br/>per-AZ in prod)"]
        end
        subgraph Private["Private Subnets (2-3 AZs)"]
            subgraph ComputeMod["Compute Module"]
                ASG["Auto Scaling<br/>Group"]
            end
            subgraph DBMod["Database Module"]
                RDS["RDS PostgreSQL<br/>(Single-AZ in dev,<br/>Multi-AZ in prod)"]
            end
        end
    end

    Internet --> IGW --> ALB --> ASG --> RDS
    ASG --> NAT --> IGW

    style Internet fill:#e1f5fe,stroke:#0288d1
    style ALB fill:#fff3e0,stroke:#f57c00
    style ASG fill:#e8f5e9,stroke:#2e7d32
    style RDS fill:#fce4ec,stroke:#c62828
    style NAT fill:#f3e5f5,stroke:#7b1fa2
```

**CI/CD Pipeline:**

```mermaid
graph LR
    PR["Pull Request<br/>Created"]
    Fmt["Format<br/>Check"]
    Val["Validate"]
    Lint["TFLint"]
    Plan["Plan<br/>(posted to PR)"]
    Review["Human<br/>Review"]
    Merge["Merge to<br/>Main"]
    Apply["Apply<br/>(auto-deploy)"]

    PR --> Fmt --> Val --> Plan
    Fmt --> Lint --> Plan
    Plan --> Review --> Merge --> Apply

    style PR fill:#e1f5fe,stroke:#0288d1
    style Fmt fill:#e8f5e9,stroke:#2e7d32
    style Val fill:#e8f5e9,stroke:#2e7d32
    style Lint fill:#e8f5e9,stroke:#2e7d32
    style Plan fill:#fff3e0,stroke:#f57c00
    style Review fill:#f3e5f5,stroke:#7b1fa2
    style Merge fill:#fff3e0,stroke:#f57c00
    style Apply fill:#fce4ec,stroke:#c62828
```

## Directory Structure

```
04-production-infra/
├── modules/
│   ├── vpc/              # Reusable VPC with configurable NAT and flow logs
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── compute/          # ALB + ASG + Launch Template with security hardening
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── database/         # RDS PostgreSQL with SG chaining
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
├── environments/
│   ├── dev/              # Cost-optimized dev settings
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   ├── backend.tf
│   │   └── terraform.tfvars
│   └── prod/             # HA production settings
│       ├── main.tf
│       ├── variables.tf
│       ├── outputs.tf
│       ├── backend.tf
│       └── terraform.tfvars
├── tests/
│   └── vpc_test.tftest.hcl   # Native Terraform tests for the VPC module
├── .github/
│   └── workflows/
│       └── terraform.yml     # CI/CD pipeline
├── .tflint.hcl               # Linting configuration
└── README.md
```

## Prerequisites

- **AWS Account** with programmatic access
- **Terraform** >= 1.6.0 (for native testing support)
- **TFLint** (for CI/CD linting)
- **AWS CLI** configured
- **S3 bucket** for remote state (create manually first):
  ```bash
  # Create state bucket
  aws s3api create-bucket \
    --bucket myapp-terraform-state \
    --region us-east-1

  # Enable versioning on the state bucket
  aws s3api put-bucket-versioning \
    --bucket myapp-terraform-state \
    --versioning-configuration Status=Enabled

  # Create DynamoDB table for state locking
  aws dynamodb create-table \
    --table-name terraform-state-lock \
    --attribute-definitions AttributeName=LockID,AttributeType=S \
    --key-schema AttributeName=LockID,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST \
    --region us-east-1
  ```

## Step-by-Step Deployment

### 1. Set Up Remote State Backend

Follow the S3 bucket and DynamoDB table creation commands in Prerequisites above. Update the bucket names in `environments/dev/backend.tf` and `environments/prod/backend.tf`.

### 2. Deploy Dev Environment

```bash
cd environments/dev

# Set the database password
export TF_VAR_db_password="your-dev-password"

# Initialize (downloads providers, configures backend)
terraform init

# Preview changes
terraform plan

# Deploy
terraform apply
```

### 3. Deploy Prod Environment

```bash
cd environments/prod

export TF_VAR_db_password="your-secure-prod-password"

terraform init
terraform plan
terraform apply
```

### 4. Run Tests

```bash
cd tests
terraform test
```

### 5. Set Up CI/CD

Add these secrets to your GitHub repository (Settings > Secrets):
- `AWS_ACCESS_KEY_ID`
- `AWS_SECRET_ACCESS_KEY`
- `DB_PASSWORD`

Create a GitHub environment called `production` with required reviewers for the apply step.

### 6. CI/CD Workflow

1. Create a feature branch and make changes
2. Open a Pull Request -- CI runs format, validate, lint, and plan
3. Review the plan output posted as a PR comment
4. Merge the PR -- CI automatically applies the changes

## Cost Estimate

### Dev Environment

| Resource | Monthly Cost |
|----------|-------------|
| NAT Gateway (1x) | $32 |
| ALB | $16 |
| EC2 t3.micro (1x) | $7.50 |
| RDS db.t3.micro (Single-AZ) | $13 |
| EBS, EIP, data transfer | $10 |
| **Total** | **~$80/month** |

### Prod Environment

| Resource | Monthly Cost |
|----------|-------------|
| NAT Gateways (3x) | $96 |
| ALB | $16 |
| EC2 t3.small (3x) | $45 |
| RDS db.r6g.large (Multi-AZ) | $380 |
| VPC Flow Logs (CloudWatch) | $15 |
| EBS, EIP, data transfer | $25 |
| **Total** | **~$580/month** |

**Cost optimization:** Reserved Instances and Savings Plans can reduce EC2 and RDS costs by 30-60%.

## Cleanup

### Dev Environment

```bash
cd environments/dev
terraform destroy
```

### Prod Environment

```bash
cd environments/prod

# Disable deletion protection first (required for ALB and RDS)
# Option 1: Temporarily modify the module calls to set deletion_protection = false
# Option 2: Use AWS CLI to disable protection, then destroy

terraform destroy
```

### Remove State Backend

```bash
# Only after all environments are destroyed
aws s3 rb s3://myapp-terraform-state --force
aws dynamodb delete-table --table-name terraform-state-lock
```

> **Warning:** Destroying the state bucket while infrastructure still exists will orphan those resources. Always destroy environments first, then the state backend.
