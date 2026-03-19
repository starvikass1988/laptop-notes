# Episode 11 — LAB: Variables and Data Sources

## Topic
Parameterize an EC2 deployment using Terraform variables, perform dynamic AMI lookups with data sources, and implement variable validation rules.

---

## WHY THIS MATTERS

Hardcoding values in Terraform configurations is like writing a recipe that only works in one kitchen. In production environments, teams deploy the same infrastructure across dev, staging, and production — each with different instance sizes, AMI IDs, and network settings. Variables and data sources are the mechanisms that transform rigid, single-use configurations into flexible, reusable blueprints.

Without variables, every environment change requires editing `.tf` files directly — a guaranteed path to human error and configuration drift. Without data sources, you are forced to manually look up values like the latest AMI ID every time Amazon publishes an update, which is multiple times per week.

This lab teaches you to build infrastructure that adapts automatically.

---

## Story: The Tailoring Shop

Ravi runs a tailoring shop in Jaipur. Early on, he stitched every outfit from scratch — measuring, cutting, adjusting — for each customer individually. It worked, but it was slow and error-prone. One day, his mentor showed him how to use adjustable patterns: standard templates with clearly marked adjustment points for chest, waist, sleeve length, and inseam.

Now Ravi keeps a catalog of base patterns. When a customer walks in, he does not redesign the entire outfit. He simply adjusts the marked variables — 38 chest becomes 42, sleeve length goes from 24 to 26 inches. The pattern stays the same; only the parameters change.

Terraform variables work exactly like Ravi's adjustment points. The infrastructure pattern stays constant; only the values plugged into it change between environments.

But Ravi also learned something else: instead of asking every customer their exact fabric preference, he started keeping a live inventory board that showed what fabrics were currently in stock. Customers could simply say "give me the latest blue cotton" and Ravi would check the board. That live inventory board is a **data source** — it queries real-time information so you never hardcode stale values.

---

## Concepts Covered

### Variable Types in Terraform

```
+------------------+----------------------------------------+
| Type             | Description                            |
+------------------+----------------------------------------+
| string           | Single text value                      |
| number           | Numeric value (int or float)           |
| bool             | true or false                          |
| list(type)       | Ordered collection of same type        |
| set(type)        | Unordered unique collection            |
| map(type)        | Key-value pairs of same value type     |
| object({...})    | Structured type with named attributes  |
| tuple([...])     | Ordered collection of mixed types      |
+------------------+----------------------------------------+
```

### Variable Definition Syntax

```hcl
# Simple string variable
variable "instance_type" {
  description = "EC2 instance type for the web server"
  type        = string
  default     = "t2.micro"
}

# Number with validation
variable "instance_count" {
  description = "Number of EC2 instances to launch"
  type        = number
  default     = 1

  validation {
    condition     = var.instance_count >= 1 && var.instance_count <= 10
    error_message = "Instance count must be between 1 and 10."
  }
}

# Complex object variable
variable "server_config" {
  description = "Server configuration object"
  type = object({
    instance_type = string
    volume_size   = number
    enable_monitoring = bool
    tags          = map(string)
  })

  default = {
    instance_type     = "t2.micro"
    volume_size       = 20
    enable_monitoring = false
    tags = {
      Environment = "dev"
      ManagedBy   = "terraform"
    }
  }
}
```

### Variable Precedence (Lowest to Highest)

```
+-------------------------------------------------+
|  1. default value in variable block (lowest)    |
+-------------------------------------------------+
|  2. terraform.tfvars file                       |
+-------------------------------------------------+
|  3. terraform.tfvars.json file                  |
+-------------------------------------------------+
|  4. *.auto.tfvars or *.auto.tfvars.json         |
+-------------------------------------------------+
|  5. -var-file=FILE on command line              |
+-------------------------------------------------+
|  6. -var='NAME=VALUE' on command line           |
+-------------------------------------------------+
|  7. TF_VAR_NAME environment variable (highest)  |
+-------------------------------------------------+
```

### Data Source Syntax

```hcl
# Look up the latest Amazon Linux 2 AMI
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

# Use it in a resource
resource "aws_instance" "web" {
  ami           = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type

  tags = {
    Name = "WebServer-${var.environment}"
  }
}
```

---

## Mermaid Diagrams

### Variable Flow: From Definition to Resource

```mermaid
flowchart LR
    A["variable block\n(definition)"] --> B{"Value Source?"}
    B --> C["default value"]
    B --> D["terraform.tfvars"]
    B --> E["-var flag"]
    B --> F["TF_VAR_ env var"]
    B --> G["*.auto.tfvars"]

    C --> H["var.name\n(reference)"]
    D --> H
    E --> H
    F --> H
    G --> H

    H --> I["resource block\n(consumption)"]
```

### Data Source Lifecycle

```mermaid
sequenceDiagram
    participant TF as Terraform
    participant AWS as AWS API
    participant State as State File

    TF->>AWS: Query: "Find latest Amazon Linux 2 AMI"
    AWS-->>TF: Response: ami-0abcdef1234567890
    TF->>State: Store data source result
    TF->>TF: Use ami ID in resource configuration
    TF->>AWS: Create EC2 with ami-0abcdef1234567890
    AWS-->>TF: Instance i-0xyz created
```

### Variable Validation Flow

```mermaid
flowchart TD
    A["User provides variable value"] --> B{"Type check passed?"}
    B -->|No| C["Error: Invalid type"]
    B -->|Yes| D{"Validation rules passed?"}
    D -->|No| E["Error: Custom error_message"]
    D -->|Yes| F["Value accepted"]
    F --> G["Used in configuration"]
```

---

## Prerequisites

Before starting this lab, ensure you have:

1. **Terraform >= 1.5** installed
   ```bash
   terraform version
   ```

2. **AWS CLI configured** with valid credentials
   ```bash
   aws sts get-caller-identity
   ```

3. **A working directory** for the lab
   ```bash
   mkdir -p ~/terraform-labs/lab-11-variables
   cd ~/terraform-labs/lab-11-variables
   ```

4. **Permissions**: Your IAM user/role needs `ec2:*` and `iam:PassRole` at minimum.

---

## Lab Exercises

### Exercise 1: Basic Variable Parameterization

**Goal**: Convert a hardcoded EC2 configuration into a fully parameterized one.

**Step 1**: Create `main.tf` with a hardcoded configuration.

```hcl
# main.tf — START (hardcoded version)
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "ap-south-1"
}

resource "aws_instance" "web" {
  ami           = "ami-0abcdef1234567890"  # hardcoded!
  instance_type = "t2.micro"               # hardcoded!

  tags = {
    Name        = "MyWebServer"            # hardcoded!
    Environment = "dev"                    # hardcoded!
  }
}
```

**Step 2**: Create `variables.tf` to extract every hardcoded value.

```hcl
# variables.tf
variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "ap-south-1"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t2.micro"
}

variable "instance_name" {
  description = "Name tag for the EC2 instance"
  type        = string
  default     = "MyWebServer"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}
```

**Step 3**: Update `main.tf` to reference variables.

```hcl
# main.tf — UPDATED (parameterized version)
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  region = var.aws_region
}

resource "aws_instance" "web" {
  ami           = "ami-0abcdef1234567890"  # we will fix this in Exercise 2
  instance_type = var.instance_type

  tags = {
    Name        = var.instance_name
    Environment = var.environment
  }
}
```

**Step 4**: Create `outputs.tf`.

```hcl
# outputs.tf
output "instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.web.id
}

output "instance_public_ip" {
  description = "Public IP of the EC2 instance"
  value       = aws_instance.web.public_ip
}

output "instance_type_used" {
  description = "Instance type that was deployed"
  value       = aws_instance.web.instance_type
}
```

**Step 5**: Create environment-specific tfvars files.

```hcl
# dev.tfvars
instance_type = "t2.micro"
instance_name = "WebServer-Dev"
environment   = "dev"
```

```hcl
# prod.tfvars
instance_type = "t3.medium"
instance_name = "WebServer-Prod"
environment   = "prod"
```

**Step 6**: Validate and plan with different environments.

```bash
# Initialize
terraform init

# Plan for dev
terraform plan -var-file="dev.tfvars"

# Plan for prod
terraform plan -var-file="prod.tfvars"

# Override a single variable on CLI
terraform plan -var-file="dev.tfvars" -var="instance_type=t3.small"
```

---

### Exercise 2: Dynamic AMI Lookup with Data Sources

**Goal**: Replace the hardcoded AMI ID with a dynamic data source lookup.

**Step 1**: Add a data source to `main.tf`.

```hcl
# Add this BEFORE the aws_instance resource in main.tf

data "aws_ami" "amazon_linux_2" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]  # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}
```

**Step 2**: Add a variable to select the OS.

```hcl
# Add to variables.tf
variable "os_type" {
  description = "Operating system: amazon_linux or ubuntu"
  type        = string
  default     = "amazon_linux"

  validation {
    condition     = contains(["amazon_linux", "ubuntu"], var.os_type)
    error_message = "os_type must be either 'amazon_linux' or 'ubuntu'."
  }
}
```

**Step 3**: Use a local to select the correct AMI.

```hcl
# Add to main.tf
locals {
  ami_id = var.os_type == "amazon_linux" ? data.aws_ami.amazon_linux_2.id : data.aws_ami.ubuntu.id
}
```

**Step 4**: Update the EC2 resource to use the local.

```hcl
resource "aws_instance" "web" {
  ami           = local.ami_id
  instance_type = var.instance_type

  tags = {
    Name        = var.instance_name
    Environment = var.environment
    OS          = var.os_type
    AMI_ID      = local.ami_id
  }
}
```

**Step 5**: Add AMI output.

```hcl
# Add to outputs.tf
output "ami_id_used" {
  description = "AMI ID that was selected"
  value       = local.ami_id
}

output "amazon_linux_ami" {
  description = "Latest Amazon Linux 2 AMI found"
  value       = data.aws_ami.amazon_linux_2.id
}

output "ubuntu_ami" {
  description = "Latest Ubuntu 22.04 AMI found"
  value       = data.aws_ami.ubuntu.id
}
```

**Step 6**: Test the dynamic lookup.

```bash
# See both AMIs discovered
terraform plan -var="os_type=amazon_linux"
terraform plan -var="os_type=ubuntu"

# Try an invalid value to see validation
terraform plan -var="os_type=windows"
# Expected error: os_type must be either 'amazon_linux' or 'ubuntu'.
```

---

### Exercise 3: Variable Validation Rules

**Goal**: Add comprehensive validation to prevent misconfigurations before they reach AWS.

**Step 1**: Add validated variables.

```hcl
# Add to variables.tf

variable "volume_size" {
  description = "Root volume size in GB"
  type        = number
  default     = 20

  validation {
    condition     = var.volume_size >= 8 && var.volume_size <= 500
    error_message = "Volume size must be between 8 and 500 GB."
  }
}

variable "allowed_ssh_cidr" {
  description = "CIDR block allowed for SSH access"
  type        = string
  default     = "0.0.0.0/0"

  validation {
    condition     = can(cidrhost(var.allowed_ssh_cidr, 0))
    error_message = "allowed_ssh_cidr must be a valid CIDR block (e.g., 10.0.0.0/8)."
  }
}

variable "project_name" {
  description = "Project name used in resource naming"
  type        = string

  validation {
    condition     = length(var.project_name) >= 3 && length(var.project_name) <= 20
    error_message = "Project name must be between 3 and 20 characters."
  }

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]+$", var.project_name))
    error_message = "Project name must start with a lowercase letter and contain only lowercase letters, numbers, and hyphens."
  }
}

variable "tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
  default = {
    ManagedBy = "terraform"
    Project   = "lab-11"
  }

  validation {
    condition     = length(var.tags) > 0
    error_message = "At least one tag must be provided."
  }
}
```

**Step 2**: Test each validation rule.

```bash
# Test volume size validation
terraform plan -var="project_name=myapp" -var="volume_size=4"
# Error: Volume size must be between 8 and 500 GB.

# Test CIDR validation
terraform plan -var="project_name=myapp" -var="allowed_ssh_cidr=not-a-cidr"
# Error: allowed_ssh_cidr must be a valid CIDR block.

# Test project name validation
terraform plan -var="project_name=AB"
# Error: Project name must be between 3 and 20 characters.

terraform plan -var="project_name=123bad"
# Error: Project name must start with a lowercase letter...

# Test valid values
terraform plan -var="project_name=my-web-app" -var="volume_size=50"
# Should succeed
```

---

### Exercise 4: Using Multiple Data Sources Together

**Goal**: Combine several data sources to build a well-informed deployment.

```hcl
# data.tf — Create a dedicated file for data sources

# Current AWS region
data "aws_region" "current" {}

# Current AWS account
data "aws_caller_identity" "current" {}

# Available AZs in the region
data "aws_availability_zones" "available" {
  state = "available"
}

# Latest AMI (from Exercise 2)
data "aws_ami" "amazon_linux_2" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Default VPC
data "aws_vpc" "default" {
  default = true
}

# Subnets in the default VPC
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}
```

```hcl
# Add to outputs.tf

output "account_id" {
  value = data.aws_caller_identity.current.account_id
}

output "current_region" {
  value = data.aws_region.current.name
}

output "available_azs" {
  value = data.aws_availability_zones.available.names
}

output "default_vpc_id" {
  value = data.aws_vpc.default.id
}

output "default_subnet_ids" {
  value = data.aws_subnets.default.ids
}
```

```bash
# Apply and check all data source outputs
terraform apply -var="project_name=lab-eleven" -auto-approve
terraform output
```

---

## Cleanup

```bash
# Destroy all resources created in this lab
terraform destroy -var="project_name=lab-eleven" -auto-approve

# Verify no resources remain
terraform state list
# Should return empty

# Optionally remove the lab directory
cd ~
rm -rf ~/terraform-labs/lab-11-variables
```

---

## Key Takeaways

1. **Variables make configurations reusable** — extract every environment-specific value into a variable with a sensible default.
2. **Variable precedence matters** — CLI flags and environment variables override file-based defaults; understand the order to avoid surprises.
3. **Data sources query live infrastructure** — use them for AMI IDs, VPC IDs, AZ lists, and anything that changes outside Terraform's control.
4. **Validation blocks catch errors early** — they run before any API call, saving time and preventing partial deployments.
5. **Locals simplify complex expressions** — when you need conditional logic or computed values, `locals` keep your resource blocks clean.
6. **Separate files by concern** — `variables.tf`, `outputs.tf`, `data.tf`, and `main.tf` each have a clear role, making the configuration navigable.
7. **Never hardcode AMI IDs** — AMIs are region-specific and updated frequently; always use a data source with filters.
8. **Use tfvars files for environments** — `dev.tfvars`, `staging.tfvars`, `prod.tfvars` let you deploy the same code everywhere with different parameters.
