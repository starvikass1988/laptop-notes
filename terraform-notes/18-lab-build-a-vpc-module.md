# Episode 18 — LAB: Build a VPC Module

## Topic
Build a production-quality VPC module from scratch with public and private subnets, NAT Gateway, Internet Gateway, and route tables. Deploy it for both dev and prod environments.

---

## WHY THIS MATTERS

The VPC is the foundation of every AWS deployment. Every EC2 instance, RDS database, Lambda function (in a VPC), and EKS cluster lives inside a VPC. Getting the VPC wrong means getting everything wrong — misconfigured route tables break connectivity, missing NAT Gateways prevent private instances from reaching the internet, and overlapping CIDR ranges prevent VPC peering.

Building a VPC module from scratch teaches you how all these networking components fit together. Once you have a tested VPC module, every project in your organization starts with a solid, consistent network foundation. This lab takes you from an empty directory to a fully functional, reusable module deployed in two environments.

---

## Story: The City Planner

Before a single building goes up in a new township, the city planner lays down the infrastructure — roads, water lines, electricity grids, zoning. Public zones (commercial markets) face the highway and are accessible to everyone. Private zones (residential areas) sit behind gates, accessible only through controlled entry points.

The planner does not redesign this layout for every city. They have a template — a master plan — that they customize with different parameters: the city's total area (VPC CIDR), the number of neighborhoods (subnets), which neighborhoods are public or private, and whether to build a toll road to the highway (NAT Gateway).

Your VPC module is this master plan.

---

## Prerequisites

1. **Terraform >= 1.5** installed
2. **AWS CLI configured** with permissions for VPC, Subnet, NAT Gateway, Internet Gateway, Route Table, EIP
3. **Lab directory**
   ```bash
   mkdir -p ~/terraform-labs/lab-18-vpc-module
   cd ~/terraform-labs/lab-18-vpc-module
   ```

---

## Mermaid: Target Architecture

```mermaid
flowchart TD
    subgraph VPC["VPC (10.0.0.0/16)"]
        subgraph Public["Public Subnets"]
            PUB1["public-1<br/>10.0.1.0/24<br/>AZ: ap-south-1a"]
            PUB2["public-2<br/>10.0.2.0/24<br/>AZ: ap-south-1b"]
        end

        subgraph Private["Private Subnets"]
            PRIV1["private-1<br/>10.0.11.0/24<br/>AZ: ap-south-1a"]
            PRIV2["private-2<br/>10.0.12.0/24<br/>AZ: ap-south-1b"]
        end

        IGW["Internet Gateway"]
        NAT["NAT Gateway<br/>(in public subnet)"]
        EIP["Elastic IP"]

        PUB_RT["Public Route Table<br/>0.0.0.0/0 -> IGW"]
        PRIV_RT["Private Route Table<br/>0.0.0.0/0 -> NAT"]
    end

    INTERNET["Internet"]

    IGW <--> INTERNET
    PUB1 & PUB2 --> PUB_RT
    PUB_RT --> IGW
    PRIV1 & PRIV2 --> PRIV_RT
    PRIV_RT --> NAT
    NAT --> IGW
    EIP --> NAT

    style VPC fill:#E8F5E9
    style Public fill:#E3F2FD
    style Private fill:#FFF3E0
```

### Mermaid: Module File Layout

```mermaid
flowchart TD
    subgraph Project["Project Structure"]
        direction LR
        subgraph Module["modules/vpc/"]
            M1["main.tf"]
            M2["variables.tf"]
            M3["outputs.tf"]
            M4["versions.tf"]
            M5["locals.tf"]
        end

        subgraph Envs["environments/"]
            subgraph Dev["dev/"]
                D1["main.tf"]
                D2["terraform.tfvars"]
            end
            subgraph Prod["prod/"]
                P1["main.tf"]
                P2["terraform.tfvars"]
            end
        end
    end

    Dev -->|"source = ../../modules/vpc"| Module
    Prod -->|"source = ../../modules/vpc"| Module

    style Module fill:#E8F5E9
    style Dev fill:#E3F2FD
    style Prod fill:#FFF3E0
```

---

## Exercise 1: Create the Module Structure

### Step 1: Set Up the Directory Layout

```bash
cd ~/terraform-labs/lab-18-vpc-module

# Create module directory
mkdir -p modules/vpc

# Create environment directories
mkdir -p environments/dev
mkdir -p environments/prod
```

### Step 2: Module — versions.tf

```hcl
# modules/vpc/versions.tf
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}
```

### Step 3: Module — variables.tf

```hcl
# modules/vpc/variables.tf

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid CIDR block."
  }
}

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string

  validation {
    condition     = length(var.environment) >= 2 && length(var.environment) <= 10
    error_message = "Environment name must be between 2 and 10 characters."
  }
}

variable "project_name" {
  description = "Project name used in resource naming"
  type        = string
  default     = "myapp"
}

variable "public_subnet_count" {
  description = "Number of public subnets to create"
  type        = number
  default     = 2

  validation {
    condition     = var.public_subnet_count >= 1 && var.public_subnet_count <= 3
    error_message = "Public subnet count must be between 1 and 3."
  }
}

variable "private_subnet_count" {
  description = "Number of private subnets to create"
  type        = number
  default     = 2

  validation {
    condition     = var.private_subnet_count >= 0 && var.private_subnet_count <= 3
    error_message = "Private subnet count must be between 0 and 3."
  }
}

variable "enable_nat_gateway" {
  description = "Whether to create a NAT Gateway for private subnets"
  type        = bool
  default     = false
}

variable "single_nat_gateway" {
  description = "Use a single NAT Gateway for all private subnets (cost saving)"
  type        = bool
  default     = true
}

variable "enable_dns_hostnames" {
  description = "Enable DNS hostnames in the VPC"
  type        = bool
  default     = true
}

variable "enable_dns_support" {
  description = "Enable DNS support in the VPC"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}
```

### Step 4: Module — locals.tf

```hcl
# modules/vpc/locals.tf

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  # Naming convention
  name_prefix = "${var.project_name}-${var.environment}"

  # Use available AZs (up to the max subnet count)
  azs = slice(
    data.aws_availability_zones.available.names,
    0,
    max(var.public_subnet_count, var.private_subnet_count)
  )

  # Calculate CIDR blocks for subnets
  # Public subnets:  x.x.1.0/24, x.x.2.0/24, x.x.3.0/24
  # Private subnets: x.x.11.0/24, x.x.12.0/24, x.x.13.0/24
  public_subnet_cidrs = [
    for i in range(var.public_subnet_count) :
    cidrsubnet(var.vpc_cidr, 8, i + 1)
  ]

  private_subnet_cidrs = [
    for i in range(var.private_subnet_count) :
    cidrsubnet(var.vpc_cidr, 8, i + 11)
  ]

  # Common tags applied to all resources
  common_tags = merge(var.tags, {
    Environment = var.environment
    Project     = var.project_name
    ManagedBy   = "terraform"
    Module      = "vpc"
  })

  # How many NAT gateways to create
  nat_gateway_count = var.enable_nat_gateway ? (
    var.single_nat_gateway ? 1 : var.private_subnet_count
  ) : 0
}
```

### Step 5: Module — main.tf

```hcl
# modules/vpc/main.tf

# ============================================================
# VPC
# ============================================================
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = var.enable_dns_hostnames
  enable_dns_support   = var.enable_dns_support

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-vpc"
  })
}

# ============================================================
# Internet Gateway
# ============================================================
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-igw"
  })
}

# ============================================================
# Public Subnets
# ============================================================
resource "aws_subnet" "public" {
  count = var.public_subnet_count

  vpc_id                  = aws_vpc.main.id
  cidr_block              = local.public_subnet_cidrs[count.index]
  availability_zone       = local.azs[count.index]
  map_public_ip_on_launch = true

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-public-${count.index + 1}"
    Tier = "public"
  })
}

# Public Route Table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-public-rt"
  })
}

# Public Route: Internet access via IGW
resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

# Associate public subnets with public route table
resource "aws_route_table_association" "public" {
  count = var.public_subnet_count

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# ============================================================
# Private Subnets
# ============================================================
resource "aws_subnet" "private" {
  count = var.private_subnet_count

  vpc_id            = aws_vpc.main.id
  cidr_block        = local.private_subnet_cidrs[count.index]
  availability_zone = local.azs[count.index]

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-private-${count.index + 1}"
    Tier = "private"
  })
}

# Private Route Table(s)
resource "aws_route_table" "private" {
  count = var.private_subnet_count > 0 ? (var.single_nat_gateway ? 1 : var.private_subnet_count) : 0

  vpc_id = aws_vpc.main.id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-private-rt-${count.index + 1}"
  })
}

# Associate private subnets with private route table(s)
resource "aws_route_table_association" "private" {
  count = var.private_subnet_count

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = var.single_nat_gateway ? aws_route_table.private[0].id : aws_route_table.private[count.index].id
}

# ============================================================
# NAT Gateway (optional)
# ============================================================
resource "aws_eip" "nat" {
  count  = local.nat_gateway_count
  domain = "vpc"

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-nat-eip-${count.index + 1}"
  })

  depends_on = [aws_internet_gateway.main]
}

resource "aws_nat_gateway" "main" {
  count = local.nat_gateway_count

  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-nat-${count.index + 1}"
  })

  depends_on = [aws_internet_gateway.main]
}

# Private route to internet via NAT Gateway
resource "aws_route" "private_nat" {
  count = var.enable_nat_gateway && var.private_subnet_count > 0 ? (var.single_nat_gateway ? 1 : var.private_subnet_count) : 0

  route_table_id         = aws_route_table.private[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = var.single_nat_gateway ? aws_nat_gateway.main[0].id : aws_nat_gateway.main[count.index].id
}
```

### Step 6: Module — outputs.tf

```hcl
# modules/vpc/outputs.tf

# VPC outputs
output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_arn" {
  description = "ARN of the VPC"
  value       = aws_vpc.main.arn
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

# Subnet outputs
output "public_subnet_ids" {
  description = "List of public subnet IDs"
  value       = aws_subnet.public[*].id
}

output "public_subnet_cidrs" {
  description = "List of public subnet CIDR blocks"
  value       = aws_subnet.public[*].cidr_block
}

output "private_subnet_ids" {
  description = "List of private subnet IDs"
  value       = aws_subnet.private[*].id
}

output "private_subnet_cidrs" {
  description = "List of private subnet CIDR blocks"
  value       = aws_subnet.private[*].cidr_block
}

# Gateway outputs
output "internet_gateway_id" {
  description = "ID of the Internet Gateway"
  value       = aws_internet_gateway.main.id
}

output "nat_gateway_ids" {
  description = "List of NAT Gateway IDs"
  value       = aws_nat_gateway.main[*].id
}

output "nat_gateway_public_ips" {
  description = "List of NAT Gateway public IPs"
  value       = aws_eip.nat[*].public_ip
}

# Route table outputs
output "public_route_table_id" {
  description = "ID of the public route table"
  value       = aws_route_table.public.id
}

output "private_route_table_ids" {
  description = "List of private route table IDs"
  value       = aws_route_table.private[*].id
}

# Availability zone outputs
output "availability_zones" {
  description = "List of availability zones used"
  value       = local.azs
}

# Summary output
output "summary" {
  description = "Human-readable summary of the VPC"
  value = {
    vpc_id              = aws_vpc.main.id
    vpc_cidr            = aws_vpc.main.cidr_block
    environment         = var.environment
    public_subnet_count = var.public_subnet_count
    private_subnet_count = var.private_subnet_count
    nat_gateway_enabled = var.enable_nat_gateway
    availability_zones  = local.azs
  }
}
```

---

## Exercise 2: Deploy for Dev Environment

### Step 1: Create Dev Configuration

```hcl
# environments/dev/main.tf
terraform {
  required_version = ">= 1.5.0"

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

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "ap-south-1"
}

module "vpc" {
  source = "../../modules/vpc"

  vpc_cidr             = "10.0.0.0/16"
  environment          = "dev"
  project_name         = "lab18"
  public_subnet_count  = 2
  private_subnet_count = 2
  enable_nat_gateway   = false  # Save cost in dev

  tags = {
    CostCenter = "development"
    Team       = "platform"
  }
}

# Outputs
output "vpc_summary" {
  value = module.vpc.summary
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "public_subnets" {
  value = module.vpc.public_subnet_ids
}

output "private_subnets" {
  value = module.vpc.private_subnet_ids
}
```

### Step 2: Deploy Dev

```bash
cd ~/terraform-labs/lab-18-vpc-module/environments/dev

terraform init
terraform plan
terraform apply -auto-approve

# View the summary output
terraform output vpc_summary
```

### Step 3: Verify Dev Resources

```bash
# Get the VPC ID
VPC_ID=$(terraform output -raw vpc_id)

# Verify VPC exists
aws ec2 describe-vpcs --vpc-ids $VPC_ID --query 'Vpcs[0].{VpcId:VpcId,CidrBlock:CidrBlock,State:State}'

# List subnets
aws ec2 describe-subnets --filters "Name=vpc-id,Values=$VPC_ID" \
  --query 'Subnets[].{SubnetId:SubnetId,CidrBlock:CidrBlock,AZ:AvailabilityZone,Public:MapPublicIpOnLaunch}'

# Verify no NAT Gateway (dev does not need one)
aws ec2 describe-nat-gateways --filter "Name=vpc-id,Values=$VPC_ID" \
  --query 'NatGateways[].{NatGatewayId:NatGatewayId,State:State}'
# Should be empty
```

---

## Exercise 3: Deploy for Prod Environment

### Step 1: Create Prod Configuration

```hcl
# environments/prod/main.tf
terraform {
  required_version = ">= 1.5.0"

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

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "ap-south-1"
}

module "vpc" {
  source = "../../modules/vpc"

  vpc_cidr              = "10.1.0.0/16"   # Different CIDR from dev!
  environment           = "prod"
  project_name          = "lab18"
  public_subnet_count   = 2
  private_subnet_count  = 2
  enable_nat_gateway    = true    # Prod needs NAT for private subnets
  single_nat_gateway    = true    # Cost optimization: one NAT for all

  tags = {
    CostCenter  = "production"
    Team        = "platform"
    Compliance  = "required"
  }
}

# Outputs
output "vpc_summary" {
  value = module.vpc.summary
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "public_subnets" {
  value = module.vpc.public_subnet_ids
}

output "private_subnets" {
  value = module.vpc.private_subnet_ids
}

output "nat_gateway_ip" {
  value = module.vpc.nat_gateway_public_ips
}
```

### Step 2: Deploy Prod

```bash
cd ~/terraform-labs/lab-18-vpc-module/environments/prod

terraform init
terraform plan

# Review the plan carefully — prod has NAT Gateway!
# NAT Gateway costs ~$0.045/hour ($32/month), so be aware.

terraform apply -auto-approve

terraform output vpc_summary
```

### Step 3: Verify Prod Resources

```bash
VPC_ID=$(terraform output -raw vpc_id)

# Verify NAT Gateway exists in prod
aws ec2 describe-nat-gateways --filter "Name=vpc-id,Values=$VPC_ID" \
  --query 'NatGateways[].{NatGatewayId:NatGatewayId,State:State,SubnetId:SubnetId}'

# Verify route tables
aws ec2 describe-route-tables --filters "Name=vpc-id,Values=$VPC_ID" \
  --query 'RouteTables[].{RouteTableId:RouteTableId,Routes:Routes[].{Dest:DestinationCidrBlock,Target:GatewayId||NatGatewayId}}'
```

### Step 4: Compare Dev and Prod

```bash
# Show both environment summaries side by side
echo "=== DEV ==="
cd ~/terraform-labs/lab-18-vpc-module/environments/dev
terraform output vpc_summary

echo ""
echo "=== PROD ==="
cd ~/terraform-labs/lab-18-vpc-module/environments/prod
terraform output vpc_summary
```

Expected comparison:

```
+---------------------------+---------------------+----------------------+
| Attribute                 | Dev                 | Prod                 |
+---------------------------+---------------------+----------------------+
| VPC CIDR                  | 10.0.0.0/16         | 10.1.0.0/16          |
| Public Subnets            | 2                   | 2                    |
| Private Subnets           | 2                   | 2                    |
| NAT Gateway               | No                  | Yes (1, shared)      |
| Tags: CostCenter          | development         | production           |
+---------------------------+---------------------+----------------------+
```

---

## Exercise 4: Test the Module with an EC2 Instance

**Goal**: Deploy an EC2 instance into the VPC to verify networking works.

```hcl
# Add to environments/dev/main.tf

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}

resource "aws_security_group" "test" {
  name_prefix = "lab18-test-"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "lab18-test-sg"
  }
}

resource "aws_instance" "test" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t2.micro"
  subnet_id              = module.vpc.public_subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.test.id]

  tags = {
    Name = "lab18-test-instance"
  }
}

output "test_instance_public_ip" {
  value = aws_instance.test.public_ip
}
```

```bash
cd ~/terraform-labs/lab-18-vpc-module/environments/dev

terraform apply -auto-approve

# Verify the instance got a public IP (because it is in a public subnet)
terraform output test_instance_public_ip
```

---

## Cleanup

**Important**: Destroy in reverse order and clean up both environments.

```bash
# Destroy dev environment
cd ~/terraform-labs/lab-18-vpc-module/environments/dev
terraform destroy -auto-approve

# Destroy prod environment
cd ~/terraform-labs/lab-18-vpc-module/environments/prod
terraform destroy -auto-approve

# Verify no VPCs remain (besides the default VPC)
aws ec2 describe-vpcs --query 'Vpcs[?Tags[?Key==`Project` && Value==`lab18`]].{VpcId:VpcId,CidrBlock:CidrBlock}'

# Clean up lab directory
cd ~
rm -rf ~/terraform-labs/lab-18-vpc-module

echo "Cleanup complete!"
```

---

## Key Takeaways

1. **A VPC module encapsulates networking complexity** — callers specify CIDR, subnet counts, and NAT preference; the module handles route tables, associations, and gateways.
2. **Same module, different parameters** — dev gets no NAT Gateway (cost saving), prod gets NAT Gateway (required for private subnet internet access). One codebase, two environments.
3. **Locals handle computed logic** — CIDR calculation with `cidrsubnet`, AZ selection with `slice`, and tag merging with `merge` keep `main.tf` clean.
4. **Conditional resources use count** — `count = var.enable_nat_gateway ? 1 : 0` creates resources only when needed.
5. **Generous outputs enable composition** — exposing VPC ID, subnet IDs, and route table IDs lets other modules (compute, database) build on top of the network.
6. **Validation catches errors early** — CIDR validation, subnet count limits, and environment name checks prevent misconfiguration before any API call.
7. **Separate state per environment** — dev and prod have independent state files, so a mistake in dev cannot affect prod.
8. **Test with a real resource** — deploying an EC2 instance into the VPC confirms that subnets, route tables, and security groups actually work together.
