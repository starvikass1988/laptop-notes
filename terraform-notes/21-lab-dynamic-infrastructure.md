# LAB: Dynamic Infrastructure with Terraform

## Topic: count, for_each, dynamic blocks, and conditional resources

---

## WHY THIS MATTERS

In real production environments, you never manage just one subnet, one security group rule, or one instance. You manage dozens — sometimes hundreds. Writing each resource block by hand is not just tedious; it is a maintenance nightmare. When a change is needed, you must update every single block, and the chance of missing one grows with every copy-paste.

Terraform provides powerful meta-arguments — `count`, `for_each`, and `dynamic` blocks — that let you generate infrastructure programmatically. Combined with conditional expressions, you can build configurations that adapt to different environments without separate codebases.

This lab takes you from manual repetition to dynamic, DRY (Don't Repeat Yourself) infrastructure code.

---

## Prerequisites

Before starting this lab, ensure you have:

- **Terraform >= 1.5** installed and on your PATH
- **AWS CLI** configured with credentials (`aws configure`)
- **An AWS account** with permissions for VPC, Subnet, Security Group, NAT Gateway, and EIP resources
- Completed lessons on variables, locals, and basic resource creation
- A text editor (VS Code with the HashiCorp Terraform extension is recommended)

### Verify Your Setup

```bash
# Check Terraform version
terraform version

# Check AWS credentials
aws sts get-caller-identity

# Create a working directory
mkdir -p ~/terraform-labs/lab-dynamic && cd ~/terraform-labs/lab-dynamic
```

---

## Lab Overview

```mermaid
graph TD
    A[Exercise 1<br>count Subnets] --> B[Exercise 2<br>for_each Refactor]
    B --> C[Exercise 3<br>dynamic SG Rules]
    C --> D[Exercise 4<br>Conditional NAT Gateway]
    D --> E[Cleanup]

    style A fill:#ff9900,stroke:#232f3e,color:#fff
    style B fill:#ff9900,stroke:#232f3e,color:#fff
    style C fill:#ff9900,stroke:#232f3e,color:#fff
    style D fill:#ff9900,stroke:#232f3e,color:#fff
    style E fill:#d13212,stroke:#232f3e,color:#fff
```

---

## Exercise 1: Creating Subnets with `count`

### The Problem

You need three public subnets across three availability zones. The naive approach looks like this:

```hcl
resource "aws_subnet" "public_1" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a"
  tags = { Name = "public-1" }
}

resource "aws_subnet" "public_2" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "us-east-1b"
  tags = { Name = "public-2" }
}

resource "aws_subnet" "public_3" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.3.0/24"
  availability_zone = "us-east-1c"
  tags = { Name = "public-3" }
}
```

Three blocks that are nearly identical. Now imagine you need 6 subnets, or 12. This does not scale.

### Step 1: Create the Base Configuration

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
}
```

Create `variables.tf`:

```hcl
variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "public_subnet_count" {
  description = "Number of public subnets to create"
  type        = number
  default     = 3
}
```

### Step 2: Create VPC and Subnets with count

Create `vpc.tf`:

```hcl
# Fetch available AZs dynamically
data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "${var.environment}-vpc"
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

# --- THIS IS THE KEY PART ---
resource "aws_subnet" "public" {
  count = var.public_subnet_count

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index + 1)
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name        = "${var.environment}-public-${count.index + 1}"
    Environment = var.environment
    Tier        = "public"
  }
}
```

### Understanding the Magic

```mermaid
graph LR
    subgraph "count = 3"
        I0["count.index = 0"] --> S0["public-1<br>10.0.1.0/24<br>us-east-1a"]
        I1["count.index = 1"] --> S1["public-2<br>10.0.2.0/24<br>us-east-1b"]
        I2["count.index = 2"] --> S2["public-3<br>10.0.3.0/24<br>us-east-1c"]
    end

    style I0 fill:#3b48cc,stroke:#232f3e,color:#fff
    style I1 fill:#3b48cc,stroke:#232f3e,color:#fff
    style I2 fill:#3b48cc,stroke:#232f3e,color:#fff
    style S0 fill:#1b660f,stroke:#232f3e,color:#fff
    style S1 fill:#1b660f,stroke:#232f3e,color:#fff
    style S2 fill:#1b660f,stroke:#232f3e,color:#fff
```

### Key Functions Used

| Function | Purpose | Example |
|----------|---------|---------|
| `cidrsubnet(prefix, newbits, netnum)` | Calculates subnet CIDR from a VPC CIDR | `cidrsubnet("10.0.0.0/16", 8, 1)` = `"10.0.1.0/24"` |
| `count.index` | The current iteration index (0-based) | 0, 1, 2 for `count = 3` |
| `data.aws_availability_zones` | Fetches available AZs at plan time | Returns `["us-east-1a", "us-east-1b", ...]` |

### Step 3: Create Outputs

Create `outputs.tf`:

```hcl
output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs of all public subnets"
  value       = aws_subnet.public[*].id
}

output "public_subnet_cidrs" {
  description = "CIDR blocks of all public subnets"
  value       = aws_subnet.public[*].cidr_block
}
```

### Step 4: Apply and Verify

```bash
terraform init
terraform plan

# You should see:
# Plan: 4 to add (1 VPC + 3 subnets)

terraform apply -auto-approve

# Verify the outputs
terraform output public_subnet_ids
terraform output public_subnet_cidrs
```

### The count Pitfall: Index Sensitivity

```mermaid
graph TD
    subgraph "Before: count = 3"
        B0["[0] subnet-a"]
        B1["[1] subnet-b"]
        B2["[2] subnet-c"]
    end

    subgraph "After removing subnet-b"
        A0["[0] subnet-a"]
        A1["[1] subnet-c ← RECREATED!"]
    end

    B2 -->|"index shifted!"| A1

    style B1 fill:#d13212,stroke:#232f3e,color:#fff
    style A1 fill:#ff9900,stroke:#232f3e,color:#fff
```

When you remove an item from the middle of a `count` list, every resource after it gets a new index. Terraform sees new indices and wants to destroy and recreate. This is why `for_each` exists.

---

## Exercise 2: Refactoring to `for_each`

### Step 1: Define Subnets as a Map

Update `variables.tf` — add a new variable:

```hcl
variable "public_subnets" {
  description = "Map of public subnet configurations"
  type = map(object({
    cidr_block        = string
    availability_zone = string
  }))
  default = {
    "public-1" = {
      cidr_block        = "10.0.1.0/24"
      availability_zone = "us-east-1a"
    }
    "public-2" = {
      cidr_block        = "10.0.2.0/24"
      availability_zone = "us-east-1b"
    }
    "public-3" = {
      cidr_block        = "10.0.3.0/24"
      availability_zone = "us-east-1c"
    }
  }
}
```

### Step 2: Refactor the Subnet Resource

Update `vpc.tf` — replace the `count`-based subnet:

```hcl
resource "aws_subnet" "public" {
  for_each = var.public_subnets

  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = true

  tags = {
    Name        = "${var.environment}-${each.key}"
    Environment = var.environment
    Tier        = "public"
  }
}
```

### How for_each Addresses the Map

```mermaid
graph LR
    subgraph "for_each = var.public_subnets"
        K1["each.key = 'public-1'"] --> V1["each.value.cidr_block = '10.0.1.0/24'<br>each.value.availability_zone = 'us-east-1a'"]
        K2["each.key = 'public-2'"] --> V2["each.value.cidr_block = '10.0.2.0/24'<br>each.value.availability_zone = 'us-east-1b'"]
        K3["each.key = 'public-3'"] --> V3["each.value.cidr_block = '10.0.3.0/24'<br>each.value.availability_zone = 'us-east-1c'"]
    end

    style K1 fill:#3b48cc,stroke:#232f3e,color:#fff
    style K2 fill:#3b48cc,stroke:#232f3e,color:#fff
    style K3 fill:#3b48cc,stroke:#232f3e,color:#fff
```

### Step 3: Handle State Migration

Since you are changing from `count` to `for_each`, Terraform will want to destroy the old resources and create new ones. You can use `terraform state mv` to migrate:

```bash
# First, check current state
terraform state list

# You will see:
# aws_subnet.public[0]
# aws_subnet.public[1]
# aws_subnet.public[2]

# Move each resource to the new for_each key
terraform state mv 'aws_subnet.public[0]' 'aws_subnet.public["public-1"]'
terraform state mv 'aws_subnet.public[1]' 'aws_subnet.public["public-2"]'
terraform state mv 'aws_subnet.public[2]' 'aws_subnet.public["public-3"]'

# Now plan should show no changes (or only tag changes)
terraform plan
```

### Step 4: Update Outputs

```hcl
output "public_subnet_ids" {
  description = "IDs of all public subnets"
  value       = { for k, v in aws_subnet.public : k => v.id }
}

output "public_subnet_cidrs" {
  description = "CIDR blocks of all public subnets"
  value       = { for k, v in aws_subnet.public : k => v.cidr_block }
}
```

### Step 5: Verify the Refactor

```bash
terraform plan
terraform apply -auto-approve
terraform output public_subnet_ids
```

### Comparing count vs for_each

| Feature | `count` | `for_each` |
|---------|---------|------------|
| Input | Number | Map or Set |
| Reference | `resource[0]`, `resource[1]` | `resource["key"]` |
| Removal behavior | Shifts indices, causes recreation | Only the removed key is destroyed |
| When to use | Identical resources, simple toggles | Distinct resources with unique configs |
| Access current item | `count.index` | `each.key`, `each.value` |

---

## Exercise 3: Dynamic Security Group Rules

### The Problem

Security groups often have many ingress and egress rules. Writing each as a separate block is verbose:

```hcl
# This is what we want to AVOID
resource "aws_security_group" "web" {
  # ...
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  }
  # ... more rules ...
}
```

### Step 1: Define Rules as a Variable

Add to `variables.tf`:

```hcl
variable "web_ingress_rules" {
  description = "List of ingress rules for the web security group"
  type = list(object({
    description = string
    from_port   = number
    to_port     = number
    protocol    = string
    cidr_blocks = list(string)
  }))
  default = [
    {
      description = "HTTP from anywhere"
      from_port   = 80
      to_port     = 80
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    },
    {
      description = "HTTPS from anywhere"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    },
    {
      description = "SSH from VPC only"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = ["10.0.0.0/16"]
    }
  ]
}
```

### Step 2: Create the Security Group with dynamic Block

Create `security_groups.tf`:

```hcl
resource "aws_security_group" "web" {
  name        = "${var.environment}-web-sg"
  description = "Security group for web tier"
  vpc_id      = aws_vpc.main.id

  # --- DYNAMIC BLOCK ---
  dynamic "ingress" {
    for_each = var.web_ingress_rules

    content {
      description = ingress.value.description
      from_port   = ingress.value.from_port
      to_port     = ingress.value.to_port
      protocol    = ingress.value.protocol
      cidr_blocks = ingress.value.cidr_blocks
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = {
    Name        = "${var.environment}-web-sg"
    Environment = var.environment
  }
}
```

### How the dynamic Block Works

```mermaid
graph TD
    A["dynamic 'ingress'"] --> B["for_each = var.web_ingress_rules"]
    B --> C["Iteration 0"]
    B --> D["Iteration 1"]
    B --> E["Iteration 2"]

    C --> F["ingress block<br>port 80 HTTP<br>0.0.0.0/0"]
    D --> G["ingress block<br>port 443 HTTPS<br>0.0.0.0/0"]
    E --> H["ingress block<br>port 22 SSH<br>10.0.0.0/16"]

    style A fill:#7b42bc,stroke:#232f3e,color:#fff
    style F fill:#1b660f,stroke:#232f3e,color:#fff
    style G fill:#1b660f,stroke:#232f3e,color:#fff
    style H fill:#1b660f,stroke:#232f3e,color:#fff
```

### The dynamic Block Anatomy

```hcl
dynamic "<BLOCK_LABEL>" {
  for_each = <COLLECTION>          # What to iterate over
  iterator = <OPTIONAL_NAME>       # Custom name (defaults to block label)

  content {
    # Access values with <BLOCK_LABEL>.value or <ITERATOR>.value
    attribute = <BLOCK_LABEL>.value.<FIELD>
  }
}
```

### Step 3: Apply and Verify

```bash
terraform plan

# You should see the security group with 3 ingress rules

terraform apply -auto-approve

# Check the security group in AWS
aws ec2 describe-security-groups \
  --filters "Name=tag:Name,Values=${TF_VAR_environment:-dev}-web-sg" \
  --query 'SecurityGroups[0].IpPermissions' \
  --output table
```

### Step 4: Add a New Rule Without Touching the Resource Block

Add a new rule to your `terraform.tfvars`:

```hcl
web_ingress_rules = [
  {
    description = "HTTP from anywhere"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  },
  {
    description = "HTTPS from anywhere"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  },
  {
    description = "SSH from VPC only"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  },
  {
    description = "Custom app port"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  }
]
```

```bash
terraform plan
# Shows: 1 to change (adding the new ingress rule)

terraform apply -auto-approve
```

The resource block itself never changed. Only data changed. That is the power of dynamic blocks.

---

## Exercise 4: Conditional NAT Gateway

### The Scenario

NAT Gateways cost money (~$32/month + data transfer). In `dev`, you might not need one. In `prod`, it is essential. You want a single configuration that handles both.

### Step 1: Add the Conditional Variable

Add to `variables.tf`:

```hcl
variable "enable_nat_gateway" {
  description = "Whether to create a NAT Gateway (usually true for prod, false for dev)"
  type        = bool
  default     = false
}
```

### Step 2: Create Private Subnets

Add to `variables.tf`:

```hcl
variable "private_subnets" {
  description = "Map of private subnet configurations"
  type = map(object({
    cidr_block        = string
    availability_zone = string
  }))
  default = {
    "private-1" = {
      cidr_block        = "10.0.101.0/24"
      availability_zone = "us-east-1a"
    }
    "private-2" = {
      cidr_block        = "10.0.102.0/24"
      availability_zone = "us-east-1b"
    }
  }
}
```

### Step 3: Create Conditional Resources

Create `nat.tf`:

```hcl
# Internet Gateway (always needed for public subnets)
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "${var.environment}-igw"
    Environment = var.environment
  }
}

# Elastic IP for NAT Gateway — CONDITIONAL
resource "aws_eip" "nat" {
  count  = var.enable_nat_gateway ? 1 : 0
  domain = "vpc"

  tags = {
    Name        = "${var.environment}-nat-eip"
    Environment = var.environment
  }
}

# NAT Gateway — CONDITIONAL
resource "aws_nat_gateway" "main" {
  count         = var.enable_nat_gateway ? 1 : 0
  allocation_id = aws_eip.nat[0].id
  subnet_id     = values(aws_subnet.public)[0].id

  tags = {
    Name        = "${var.environment}-nat-gw"
    Environment = var.environment
  }

  depends_on = [aws_internet_gateway.main]
}

# Private subnets (always created)
resource "aws_subnet" "private" {
  for_each = var.private_subnets

  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value.cidr_block
  availability_zone = each.value.availability_zone

  tags = {
    Name        = "${var.environment}-${each.key}"
    Environment = var.environment
    Tier        = "private"
  }
}

# Public route table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name        = "${var.environment}-public-rt"
    Environment = var.environment
  }
}

# Associate public subnets with public route table
resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# Private route table — route depends on NAT gateway existence
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "${var.environment}-private-rt"
    Environment = var.environment
  }
}

# NAT route — CONDITIONAL
resource "aws_route" "private_nat" {
  count                  = var.enable_nat_gateway ? 1 : 0
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main[0].id
}

# Associate private subnets with private route table
resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}
```

### The Conditional Pattern

```mermaid
graph TD
    A{enable_nat_gateway?}
    A -->|true: count = 1| B[EIP Created]
    A -->|false: count = 0| C[EIP Skipped]
    B --> D[NAT Gateway Created]
    C --> E[NAT Gateway Skipped]
    D --> F[Private Route → NAT GW]
    E --> G[Private Route → None]

    style A fill:#ff9900,stroke:#232f3e,color:#fff
    style B fill:#1b660f,stroke:#232f3e,color:#fff
    style D fill:#1b660f,stroke:#232f3e,color:#fff
    style F fill:#1b660f,stroke:#232f3e,color:#fff
    style C fill:#d13212,stroke:#232f3e,color:#fff
    style E fill:#d13212,stroke:#232f3e,color:#fff
    style G fill:#d13212,stroke:#232f3e,color:#fff
```

### Step 4: Test Without NAT Gateway (dev)

```bash
terraform plan -var="enable_nat_gateway=false"

# You should see NO EIP, NO NAT Gateway, NO NAT route
# But private subnets and route tables are still created

terraform apply -var="enable_nat_gateway=false" -auto-approve
```

### Step 5: Test With NAT Gateway (prod)

```bash
terraform plan -var="enable_nat_gateway=true" -var="environment=prod"

# Now you should see: EIP + NAT Gateway + NAT route added

# NOTE: Do not apply this unless you want to pay for a NAT Gateway.
# For learning purposes, the plan output is sufficient.
```

### Step 6: Add Conditional Outputs

Update `outputs.tf`:

```hcl
output "nat_gateway_id" {
  description = "ID of the NAT Gateway (if created)"
  value       = var.enable_nat_gateway ? aws_nat_gateway.main[0].id : "N/A - NAT Gateway not enabled"
}

output "private_subnet_ids" {
  description = "IDs of all private subnets"
  value       = { for k, v in aws_subnet.private : k => v.id }
}
```

---

## Advanced Patterns: Combining Techniques

### Pattern 1: Conditional for_each

```hcl
# Create monitoring resources only in prod
resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  for_each = var.environment == "prod" ? var.public_subnets : {}

  alarm_name  = "high-cpu-${each.key}"
  # ... alarm configuration ...
}
```

### Pattern 2: for_each with Transformed Data

```hcl
locals {
  # Flatten nested structures for for_each
  subnet_nacl_rules = flatten([
    for subnet_key, subnet in var.public_subnets : [
      for rule in var.nacl_rules : {
        subnet_key = subnet_key
        rule_key   = rule.name
        cidr       = subnet.cidr_block
        from_port  = rule.from_port
        to_port    = rule.to_port
      }
    ]
  ])

  # Convert to a map for for_each
  subnet_nacl_rules_map = {
    for rule in local.subnet_nacl_rules :
    "${rule.subnet_key}-${rule.rule_key}" => rule
  }
}
```

### Pattern 3: Nested dynamic Blocks

```hcl
resource "aws_lb_listener" "main" {
  # ...

  dynamic "default_action" {
    for_each = var.listener_actions

    content {
      type             = default_action.value.type
      target_group_arn = default_action.value.target_group_arn

      dynamic "fixed_response" {
        for_each = default_action.value.type == "fixed-response" ? [1] : []

        content {
          content_type = default_action.value.content_type
          message_body = default_action.value.message_body
          status_code  = default_action.value.status_code
        }
      }
    }
  }
}
```

---

## Full Architecture Diagram

```mermaid
graph TB
    subgraph VPC["VPC 10.0.0.0/16"]
        subgraph Public["Public Subnets (for_each)"]
            PS1["public-1<br>10.0.1.0/24<br>us-east-1a"]
            PS2["public-2<br>10.0.2.0/24<br>us-east-1b"]
            PS3["public-3<br>10.0.3.0/24<br>us-east-1c"]
        end

        subgraph Private["Private Subnets (for_each)"]
            PR1["private-1<br>10.0.101.0/24<br>us-east-1a"]
            PR2["private-2<br>10.0.102.0/24<br>us-east-1b"]
        end

        SG["Web Security Group<br>(dynamic ingress rules)"]
        NAT{"NAT Gateway<br>(conditional)"}
    end

    IGW["Internet Gateway"]
    Internet["Internet"]

    Internet --> IGW --> Public
    Public --> NAT --> Private

    style VPC fill:#232f3e,stroke:#ff9900,color:#fff
    style Public fill:#1b660f,stroke:#fff,color:#fff
    style Private fill:#3b48cc,stroke:#fff,color:#fff
    style NAT fill:#ff9900,stroke:#232f3e,color:#fff
    style SG fill:#7b42bc,stroke:#232f3e,color:#fff
```

---

## Cleanup

**IMPORTANT**: Always clean up lab resources to avoid charges.

```bash
# Review what will be destroyed
terraform plan -destroy

# Destroy all resources
terraform destroy -auto-approve

# Verify nothing remains
terraform state list
# Should output nothing

# Optionally clean up the working directory
cd ~ && rm -rf ~/terraform-labs/lab-dynamic
```

### Verify in AWS Console

After `terraform destroy`, verify in the AWS Console:
- VPC section: Your lab VPC should be gone
- No orphaned EIPs (check EC2 > Elastic IPs)
- No orphaned NAT Gateways (check VPC > NAT Gateways)

---

## Troubleshooting Common Issues

| Problem | Cause | Solution |
|---------|-------|----------|
| `Invalid count argument` | count value not known at plan time | Use a concrete number or a variable with a default |
| `for_each value depends on resource attributes` | Computed values in for_each | Use static values or data sources |
| `state mv` errors | Mismatched resource addresses | Use `terraform state list` to verify exact current names |
| `Invalid for_each argument` | Passing a list instead of set/map | Wrap with `toset()` for lists of strings |
| NAT Gateway stuck deleting | EIP still associated | Wait or manually disassociate in console |

---

## Key Takeaways

1. **`count` is simple but fragile** — Use it for on/off toggles (`count = var.enabled ? 1 : 0`) or truly identical resources. Avoid it when items can be added or removed from the middle of a list.

2. **`for_each` is the standard for distinct resources** — It uses map keys as identifiers, so removing one resource does not affect others. Always prefer `for_each` over `count` when resources have any unique attributes.

3. **`dynamic` blocks eliminate repetition inside resources** — They generate repeated nested blocks (like `ingress` rules) from collections. Do not overuse them; if you only have 2-3 rules, inline blocks are clearer.

4. **Conditional resources use the ternary pattern** — `count = condition ? 1 : 0` is the standard idiom for optional resources. This lets one configuration serve multiple environments.

5. **State migrations are necessary when refactoring** — Moving from `count` to `for_each` requires `terraform state mv` commands to avoid unnecessary resource destruction.

6. **Always clean up lab resources** — NAT Gateways, EIPs, and other resources incur costs even when idle. Run `terraform destroy` when done experimenting.

---

## What Comes Next

In the next lesson, we explore **Provisioners and Escape Hatches** — the tools Terraform provides for running scripts and commands, and why you should almost always avoid them in favor of better alternatives.
