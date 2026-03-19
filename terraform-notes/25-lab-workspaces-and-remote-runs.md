# LAB: Workspaces and Remote Runs

## Topic: Creating dev/staging/prod workspaces and deploying different-sized infrastructure to each

---

## WHY THIS MATTERS

Understanding workspaces conceptually is one thing. Actually creating multiple environments, deploying to them, and seeing how they coexist with independent state — that is what builds real confidence.

In this lab, you will create three workspaces (dev, staging, prod), deploy infrastructure to each with environment-appropriate sizing, verify that changes in one workspace do not affect another, and learn the workflow that teams use daily in production.

This is the workflow you will use on day one of a real infrastructure engineering job.

---

## Prerequisites

Before starting this lab, ensure you have:

- **Terraform >= 1.5** installed
- **AWS CLI** configured with credentials
- **An AWS account** with permissions for VPC, EC2, and related resources
- (Optional) A **Terraform Cloud** account at [app.terraform.io](https://app.terraform.io) — free tier is sufficient
- Completed lessons on workspaces, modules, and variables

### Verify Your Setup

```bash
# Check Terraform version
terraform version

# Check AWS credentials
aws sts get-caller-identity

# Create the lab directory
mkdir -p ~/terraform-labs/lab-workspaces && cd ~/terraform-labs/lab-workspaces
```

---

## Lab Overview

```mermaid
graph TD
    A["Exercise 1<br>Project Setup"] --> B["Exercise 2<br>Local Workspaces"]
    B --> C["Exercise 3<br>Deploy to All Envs"]
    C --> D["Exercise 4<br>Terraform Cloud<br>(Optional)"]
    D --> E["Exercise 5<br>Verify Isolation"]
    E --> F["Cleanup"]

    style A fill:#ff9900,stroke:#232f3e,color:#fff
    style B fill:#ff9900,stroke:#232f3e,color:#fff
    style C fill:#ff9900,stroke:#232f3e,color:#fff
    style D fill:#7b42bc,stroke:#232f3e,color:#fff
    style E fill:#ff9900,stroke:#232f3e,color:#fff
    style F fill:#d13212,stroke:#232f3e,color:#fff
```

---

## Exercise 1: Project Setup

### Step 1: Create the Configuration Files

Create `main.tf`:

```hcl
terraform {
  required_version = ">= 1.5"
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
      Environment = terraform.workspace
      Project     = "workspace-lab"
      ManagedBy   = "terraform"
    }
  }
}
```

Create `variables.tf`:

```hcl
variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name used in resource naming"
  type        = string
  default     = "wslab"
}

# Environment-specific configuration map
locals {
  env_config = {
    default = {
      vpc_cidr       = "10.0.0.0/16"
      instance_type  = "t3.micro"
      instance_count = 1
      subnet_count   = 1
      enable_nat     = false
      db_class       = "db.t3.micro"
      multi_az       = false
    }
    dev = {
      vpc_cidr       = "10.10.0.0/16"
      instance_type  = "t3.micro"
      instance_count = 1
      subnet_count   = 2
      enable_nat     = false
      db_class       = "db.t3.micro"
      multi_az       = false
    }
    staging = {
      vpc_cidr       = "10.20.0.0/16"
      instance_type  = "t3.small"
      instance_count = 2
      subnet_count   = 2
      enable_nat     = true
      db_class       = "db.t3.small"
      multi_az       = false
    }
    prod = {
      vpc_cidr       = "10.30.0.0/16"
      instance_type  = "t3.medium"
      instance_count = 3
      subnet_count   = 3
      enable_nat     = true
      db_class       = "db.t3.medium"
      multi_az       = true
    }
  }

  # Current environment configuration
  config = lookup(local.env_config, terraform.workspace, local.env_config["default"])

  # Name prefix for all resources
  name_prefix = "${var.project_name}-${terraform.workspace}"
}
```

### Step 2: Create the VPC Configuration

Create `vpc.tf`:

```hcl
data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "main" {
  cidr_block           = local.config.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${local.name_prefix}-vpc"
  }
}

resource "aws_subnet" "public" {
  count = local.config.subnet_count

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(local.config.vpc_cidr, 8, count.index + 1)
  availability_zone       = data.aws_availability_zones.available.names[count.index % length(data.aws_availability_zones.available.names)]
  map_public_ip_on_launch = true

  tags = {
    Name = "${local.name_prefix}-public-${count.index + 1}"
    Tier = "public"
  }
}

resource "aws_subnet" "private" {
  count = local.config.subnet_count

  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(local.config.vpc_cidr, 8, count.index + 101)
  availability_zone = data.aws_availability_zones.available.names[count.index % length(data.aws_availability_zones.available.names)]

  tags = {
    Name = "${local.name_prefix}-private-${count.index + 1}"
    Tier = "private"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-igw"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${local.name_prefix}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  count = local.config.subnet_count

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# Conditional NAT Gateway
resource "aws_eip" "nat" {
  count  = local.config.enable_nat ? 1 : 0
  domain = "vpc"

  tags = {
    Name = "${local.name_prefix}-nat-eip"
  }
}

resource "aws_nat_gateway" "main" {
  count         = local.config.enable_nat ? 1 : 0
  allocation_id = aws_eip.nat[0].id
  subnet_id     = aws_subnet.public[0].id

  tags = {
    Name = "${local.name_prefix}-nat-gw"
  }

  depends_on = [aws_internet_gateway.main]
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-private-rt"
  }
}

resource "aws_route" "private_nat" {
  count                  = local.config.enable_nat ? 1 : 0
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main[0].id
}

resource "aws_route_table_association" "private" {
  count = local.config.subnet_count

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}
```

### Step 3: Create Compute Configuration

Create `compute.tf`:

```hcl
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_security_group" "app" {
  name        = "${local.name_prefix}-app-sg"
  description = "Security group for app instances"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH from VPC"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [local.config.vpc_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${local.name_prefix}-app-sg"
  }
}

resource "aws_instance" "app" {
  count = local.config.instance_count

  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = local.config.instance_type
  subnet_id              = aws_subnet.public[count.index % local.config.subnet_count].id
  vpc_security_group_ids = [aws_security_group.app.id]

  user_data = <<-EOF
    #!/bin/bash
    yum install -y httpd
    echo "<h1>${local.name_prefix} - Instance ${count.index + 1}</h1>" > /var/www/html/index.html
    echo "<p>Instance Type: ${local.config.instance_type}</p>" >> /var/www/html/index.html
    echo "<p>Environment: ${terraform.workspace}</p>" >> /var/www/html/index.html
    systemctl enable httpd
    systemctl start httpd
  EOF

  tags = {
    Name = "${local.name_prefix}-app-${count.index + 1}"
  }
}
```

### Step 4: Create Outputs

Create `outputs.tf`:

```hcl
output "workspace" {
  description = "Current workspace name"
  value       = terraform.workspace
}

output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}

output "vpc_cidr" {
  description = "VPC CIDR block"
  value       = aws_vpc.main.cidr_block
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = aws_subnet.private[*].id
}

output "instance_ids" {
  description = "EC2 instance IDs"
  value       = aws_instance.app[*].id
}

output "instance_public_ips" {
  description = "EC2 instance public IPs"
  value       = aws_instance.app[*].public_ip
}

output "instance_type" {
  description = "Instance type used"
  value       = local.config.instance_type
}

output "instance_count" {
  description = "Number of instances"
  value       = local.config.instance_count
}

output "nat_gateway_enabled" {
  description = "Whether NAT Gateway is enabled"
  value       = local.config.enable_nat
}

output "environment_summary" {
  description = "Summary of the environment configuration"
  value = <<-EOT
    Environment:    ${terraform.workspace}
    VPC CIDR:       ${local.config.vpc_cidr}
    Instance Type:  ${local.config.instance_type}
    Instance Count: ${local.config.instance_count}
    Subnet Count:   ${local.config.subnet_count}
    NAT Gateway:    ${local.config.enable_nat}
  EOT
}
```

---

## Exercise 2: Creating Local Workspaces

### Step 1: Initialize Terraform

```bash
cd ~/terraform-labs/lab-workspaces
terraform init
```

### Step 2: Create Workspaces

```bash
# Check current workspace
terraform workspace show
# Output: default

# Create the three environment workspaces
terraform workspace new dev
terraform workspace new staging
terraform workspace new prod

# List all workspaces
terraform workspace list
# Output:
#   default
#   dev
# * prod
#   staging
```

### Step 3: Understand the State File Structure

```bash
# Look at the directory structure
ls -la terraform.tfstate.d/
# Output:
# dev/
# staging/
# prod/
```

```mermaid
graph TB
    subgraph "Local State Structure"
        Root["lab-workspaces/"]
        Default["terraform.tfstate<br>(default workspace)"]
        Dir["terraform.tfstate.d/"]
        DevDir["dev/<br>terraform.tfstate"]
        StagDir["staging/<br>terraform.tfstate"]
        ProdDir["prod/<br>terraform.tfstate"]
    end

    Root --> Default
    Root --> Dir
    Dir --> DevDir
    Dir --> StagDir
    Dir --> ProdDir

    style Root fill:#232f3e,stroke:#ff9900,color:#fff
    style DevDir fill:#3b48cc,stroke:#232f3e,color:#fff
    style StagDir fill:#1b660f,stroke:#232f3e,color:#fff
    style ProdDir fill:#d13212,stroke:#232f3e,color:#fff
```

---

## Exercise 3: Deploy to All Environments

### Step 1: Deploy to Dev

```bash
# Switch to dev workspace
terraform workspace select dev

# Verify
terraform workspace show
# Output: dev

# Plan — note the resource names and sizes
terraform plan

# You should see:
# - VPC with CIDR 10.10.0.0/16
# - 2 public subnets, 2 private subnets
# - 1 EC2 instance (t3.micro)
# - NO NAT Gateway
# Plan: ~10 to add

# Apply
terraform apply -auto-approve

# Check the outputs
terraform output environment_summary
```

### Step 2: Deploy to Staging

```bash
# Switch to staging workspace
terraform workspace select staging

# Plan — compare with dev
terraform plan

# You should see:
# - VPC with CIDR 10.20.0.0/16
# - 2 public subnets, 2 private subnets
# - 2 EC2 instances (t3.small)
# - NAT Gateway (EIP + NAT GW)
# Plan: ~14 to add

# Apply
terraform apply -auto-approve

terraform output environment_summary
```

### Step 3: Deploy to Prod

```bash
# Switch to prod workspace
terraform workspace select prod

# Plan — largest environment
terraform plan

# You should see:
# - VPC with CIDR 10.30.0.0/16
# - 3 public subnets, 3 private subnets
# - 3 EC2 instances (t3.medium)
# - NAT Gateway
# Plan: ~18 to add

# Apply
terraform apply -auto-approve

terraform output environment_summary
```

### Comparison of Deployed Environments

```mermaid
graph LR
    subgraph Dev["dev workspace"]
        DV["VPC 10.10.0.0/16"]
        DS["2 subnets"]
        DI["1x t3.micro"]
        DN["No NAT"]
    end

    subgraph Staging["staging workspace"]
        SV["VPC 10.20.0.0/16"]
        SS["2 subnets"]
        SI["2x t3.small"]
        SN["NAT Gateway"]
    end

    subgraph Prod["prod workspace"]
        PV["VPC 10.30.0.0/16"]
        PS["3 subnets"]
        PI["3x t3.medium"]
        PN["NAT Gateway"]
    end

    style Dev fill:#3b48cc,stroke:#232f3e,color:#fff
    style Staging fill:#1b660f,stroke:#232f3e,color:#fff
    style Prod fill:#d13212,stroke:#232f3e,color:#fff
```

### Step 4: Verify Isolation

```bash
# Switch between workspaces and check outputs
terraform workspace select dev
terraform output instance_count
# Output: 1

terraform workspace select staging
terraform output instance_count
# Output: 2

terraform workspace select prod
terraform output instance_count
# Output: 3
```

---

## Exercise 4: Terraform Cloud (Optional)

If you have a Terraform Cloud account, try migrating to remote state.

### Step 1: Login to Terraform Cloud

```bash
terraform login
# This opens a browser to get an API token
# Paste the token when prompted
```

### Step 2: Update the Backend Configuration

Modify `main.tf`:

```hcl
terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  cloud {
    organization = "YOUR_ORG_NAME"  # Replace with your org

    workspaces {
      tags = ["workspace-lab"]
    }
  }
}
```

### Step 3: Set Up Terraform Cloud Workspaces

In Terraform Cloud UI (or via CLI):

1. Create three workspaces:
   - `wslab-dev`
   - `wslab-staging`
   - `wslab-prod`

2. Add the `workspace-lab` tag to each

3. Set AWS credentials as Variable Sets:
   - `AWS_ACCESS_KEY_ID` (environment variable, sensitive)
   - `AWS_SECRET_ACCESS_KEY` (environment variable, sensitive)
   - `AWS_DEFAULT_REGION` (environment variable, value: `us-east-1`)

### Step 4: Migrate State

```bash
# Re-initialize with the new backend
terraform init

# Select the workspace
terraform workspace select wslab-dev

# Run plan to verify
terraform plan
# Should show "No changes" if state migrated correctly
```

### Step 5: Trigger a Remote Run

```bash
# Make a small change (e.g., add a tag)
# Then run:
terraform plan
# The plan runs REMOTELY on Terraform Cloud
# Output is streamed to your terminal

terraform apply
# The apply also runs remotely
```

### Terraform Cloud Dashboard

After migration, you can see in the Terraform Cloud UI:

- All three workspaces with their state
- Run history for each workspace
- Current resource count per workspace
- Outputs and variables

---

## Exercise 5: Cross-Environment Verification

### Verify Resources in AWS

```bash
# List VPCs across all environments
aws ec2 describe-vpcs \
  --filters "Name=tag:Project,Values=workspace-lab" \
  --query 'Vpcs[].{ID:VpcId,CIDR:CidrBlock,Env:Tags[?Key==`Environment`].Value|[0]}' \
  --output table

# Expected output:
# +-----------------------+-----------------+----------+
# |         ID            |     CIDR        |   Env    |
# +-----------------------+-----------------+----------+
# | vpc-dev123...         | 10.10.0.0/16    | dev      |
# | vpc-stag456...        | 10.20.0.0/16    | staging  |
# | vpc-prod789...        | 10.30.0.0/16    | prod     |
# +-----------------------+-----------------+----------+
```

### Verify Instances

```bash
# Count instances per environment
for env in dev staging prod; do
  count=$(aws ec2 describe-instances \
    --filters "Name=tag:Environment,Values=$env" "Name=tag:Project,Values=workspace-lab" "Name=instance-state-name,Values=running" \
    --query 'Reservations[*].Instances[*].InstanceId' \
    --output text | wc -w)
  echo "$env: $count instances"
done

# Expected:
# dev: 1 instances
# staging: 2 instances
# prod: 3 instances
```

### Verify State Isolation

```bash
# Each workspace has independent state
terraform workspace select dev
terraform state list | wc -l
# Fewer resources

terraform workspace select prod
terraform state list | wc -l
# More resources

# Destroying dev does NOT affect prod
terraform workspace select dev
terraform plan -destroy
# Only dev resources shown for destruction
```

---

## Cleanup

**CRITICAL**: Destroy resources in ALL workspaces.

```bash
# Destroy prod first (most resources, most expensive)
terraform workspace select prod
terraform destroy -auto-approve

# Destroy staging
terraform workspace select staging
terraform destroy -auto-approve

# Destroy dev
terraform workspace select dev
terraform destroy -auto-approve

# Switch to default and delete workspaces
terraform workspace select default

terraform workspace delete dev
terraform workspace delete staging
terraform workspace delete prod

# Verify all workspaces are gone
terraform workspace list
# Output:
# * default

# Verify no resources remain
aws ec2 describe-vpcs \
  --filters "Name=tag:Project,Values=workspace-lab" \
  --query 'Vpcs[].VpcId' \
  --output text
# Should return nothing
```

### If Using Terraform Cloud

```bash
# Also delete the workspaces in Terraform Cloud:
# Via UI: Settings > Destruction and Deletion > Delete Workspace
# Or via CLI:
# terraform workspace delete wslab-dev (etc.)
```

### Clean Up Local Files

```bash
cd ~ && rm -rf ~/terraform-labs/lab-workspaces
```

---

## Troubleshooting

| Problem | Cause | Solution |
|---------|-------|----------|
| `workspace already exists` | Workspace was previously created | Use `terraform workspace select` instead |
| Resources from wrong environment | Wrong workspace was active | Always run `terraform workspace show` before apply |
| `Error: No configuration files` | Not in the right directory | `cd` to your project directory |
| Terraform Cloud auth error | Token expired or invalid | Run `terraform login` again |
| State migration issues | Backend changed | Use `terraform init -migrate-state` |
| NAT Gateway takes long to delete | AWS needs time | Wait 2-3 minutes; it will eventually delete |
| `Error releasing lock` | Previous run interrupted | Run `terraform force-unlock <LOCK_ID>` |

---

## Cost Awareness

| Resource | Approximate Cost | Dev | Staging | Prod |
|----------|-----------------|-----|---------|------|
| t3.micro instance | ~$7.59/mo | 1 = $7.59 | - | - |
| t3.small instance | ~$15.18/mo | - | 2 = $30.36 | - |
| t3.medium instance | ~$30.37/mo | - | - | 3 = $91.11 |
| NAT Gateway | ~$32.40/mo + data | No | Yes = $32.40 | Yes = $32.40 |
| EIP (attached) | Free | - | - | - |
| VPC, Subnets, IGW | Free | Free | Free | Free |
| **Total estimate** | | **~$7.59/mo** | **~$62.76/mo** | **~$123.51/mo** |

**Destroy resources when not in use!** Even a few hours of NAT Gateway usage adds up.

---

## Key Takeaways

1. **One codebase, many environments** — The same Terraform configuration deployed three completely different environments by using `terraform.workspace` to select environment-specific values.

2. **Workspace state isolation is real** — Each workspace has its own independent state. Destroying dev does not even consider prod resources.

3. **Configuration maps are powerful** — Using `locals { env_config = { ... } }` with workspace-based lookup keeps all environment differences in one place, easy to review and compare.

4. **The workflow is simple** — `workspace select` then `plan` then `apply`. This is what teams do every day.

5. **Terraform Cloud adds team collaboration** — Remote state, remote runs, and a UI for visibility. The workflow stays the same, but execution moves to the cloud.

6. **Always destroy all workspaces** — Forgetting to destroy one workspace means resources keep running (and billing) until someone notices.

---

## What Comes Next

In the next lesson, we dive into **AWS Networking: VPC and Subnets** — the foundational AWS networking concepts that underpin everything we have been deploying in these labs.
