# Episode 16 — Modules Fundamentals

## Topic
Understanding Terraform modules: root vs child modules, module sources, versioning, inputs (variables), outputs, and the module lifecycle.

---

## WHY THIS MATTERS

As Terraform projects grow, flat configurations become unmanageable. A single directory with 2,000 lines of HCL spread across a dozen files is difficult to read, dangerous to modify, and impossible to reuse. Modules are Terraform's answer to this problem — they let you package related resources into self-contained, reusable units.

In production, modules are everywhere. Your VPC is a module. Your EKS cluster is a module. Your RDS database is a module. The Terraform Registry has thousands of community-maintained modules. Learning to use, create, and compose modules is what separates a Terraform beginner from a Terraform practitioner who can manage infrastructure at scale.

---

## Story: Haldiram's Franchise Model

Haldiram's started as a single sweet shop in Bikaner, Rajasthan. The founder, Ganga Bhishan Agarwal, had a set of recipes for bhujia, rasgulla, and samosa that were perfected over decades. When the family decided to expand, they faced a choice:

**Option A**: Send a master chef to each new city to reinvent the recipes from scratch. Every location would develop its own process, its own proportions, its own equipment setup.

**Option B**: Document the recipes into standardized operating manuals. Each new franchise gets the manual, follows the documented process, and adjusts only the permitted variables — portion size for the local market, spice level for regional taste, packaging for local regulations.

Haldiram's chose Option B. Today, whether you eat Haldiram's bhujia in Delhi, Mumbai, London, or New Jersey, the core recipe is identical. Only the pre-approved variables change.

This is exactly what Terraform modules do:

- The **recipe manual** is the module — a package of related Terraform resources with a documented interface.
- The **permitted adjustments** are module input variables — parameters like `instance_type`, `environment`, `vpc_cidr`.
- The **franchise location** is the module call — each call creates an independent set of resources with its own parameter values.
- The **finished dish** is the deployed infrastructure — consistent, reproducible, and auditable.

Without modules, every team writes VPC code from scratch. Some forget NAT gateways. Some misconfigure route tables. Some use inconsistent CIDR ranges. With a vetted VPC module, every team gets a correctly configured VPC, and the only variables they control are the ones you designed to be controllable.

---

## Root Module vs Child Module

### Mermaid: Module Hierarchy

```mermaid
flowchart TD
    subgraph Root["Root Module (your working directory)"]
        MAIN["main.tf"]
        VARS["variables.tf"]
        OUTS["outputs.tf"]

        MOD_NET["module \"network\" {\n  source = \"./modules/network\"\n  vpc_cidr = var.vpc_cidr\n}"]
        MOD_COMPUTE["module \"compute\" {\n  source = \"./modules/compute\"\n  instance_type = var.instance_type\n}"]
    end

    subgraph Network["Child Module: network"]
        N_MAIN["main.tf\n(VPC, Subnets, IGW)"]
        N_VARS["variables.tf\n(vpc_cidr, az_count)"]
        N_OUTS["outputs.tf\n(vpc_id, subnet_ids)"]
    end

    subgraph Compute["Child Module: compute"]
        C_MAIN["main.tf\n(EC2, SG, EIP)"]
        C_VARS["variables.tf\n(instance_type, ami_id)"]
        C_OUTS["outputs.tf\n(instance_id, public_ip)"]
    end

    MOD_NET --> Network
    MOD_COMPUTE --> Compute

    style Root fill:#E8F5E9
    style Network fill:#E3F2FD
    style Compute fill:#FFF3E0
```

### Definitions

```
+------------------+--------------------------------------------------------------+
| Term             | Definition                                                   |
+------------------+--------------------------------------------------------------+
| Root Module      | The top-level directory where you run terraform commands.    |
|                  | Every Terraform configuration has exactly one root module.   |
+------------------+--------------------------------------------------------------+
| Child Module     | Any module called by the root module (or by another child).  |
|                  | Defined using a `module` block.                              |
+------------------+--------------------------------------------------------------+
| Module Call      | The `module "name" { source = "..." }` block that            |
|                  | instantiates a child module.                                 |
+------------------+--------------------------------------------------------------+
| Module Source    | Where the module code lives (local path, registry, git, S3). |
+------------------+--------------------------------------------------------------+
```

### How Terraform Processes Modules

```mermaid
sequenceDiagram
    participant User
    participant TF as Terraform CLI
    participant Root as Root Module
    participant Child as Child Module

    User->>TF: terraform init
    TF->>Root: Parse root .tf files
    TF->>TF: Discover module blocks
    TF->>Child: Download/copy module source
    TF-->>User: Initialization complete

    User->>TF: terraform plan
    TF->>Root: Evaluate root variables
    TF->>Child: Pass input variables to child
    Child->>Child: Evaluate child resources
    Child-->>Root: Return output values
    Root->>Root: Use child outputs in root resources
    TF-->>User: Execution plan
```

---

## Module Sources

Terraform supports multiple module sources:

### Local Path

```hcl
module "network" {
  source = "./modules/network"
  # Relative path from root module
}

module "shared_lib" {
  source = "../shared/modules/vpc"
  # Can reference parent directories
}
```

### Terraform Registry

```hcl
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "5.4.0"
  # From the public Terraform Registry
}

module "private_module" {
  source  = "app.terraform.io/myorg/vpc/aws"
  version = "2.1.0"
  # From a private Terraform Cloud registry
}
```

### GitHub / Git

```hcl
module "network" {
  source = "github.com/myorg/terraform-modules//modules/vpc"
  # HTTPS clone

  # Specific branch or tag
  source = "github.com/myorg/terraform-modules//modules/vpc?ref=v1.2.0"
}

module "network_ssh" {
  source = "git::ssh://git@github.com/myorg/terraform-modules.git//modules/vpc?ref=v1.2.0"
  # SSH clone (requires SSH key)
}
```

### S3 Bucket

```hcl
module "network" {
  source = "s3::https://s3-ap-south-1.amazonaws.com/my-tf-modules/vpc/v1.2.0.zip"
}
```

### Source Comparison Table

```
+--------------------+------------------+-------------------+------------------+
| Source             | Versioning       | Best For          | Init Required    |
+--------------------+------------------+-------------------+------------------+
| Local path         | N/A (always      | Development,      | No download      |
|   ./modules/x      |  current)        | monorepo          |                  |
+--------------------+------------------+-------------------+------------------+
| Terraform Registry | version = "x.y"  | Public/shared     | Downloads to     |
|   org/name/prov    |                  | modules           | .terraform/      |
+--------------------+------------------+-------------------+------------------+
| GitHub             | ?ref=tag/branch  | Private org       | Git clone to     |
|   github.com/...   |                  | modules           | .terraform/      |
+--------------------+------------------+-------------------+------------------+
| S3/GCS             | Path-based       | Air-gapped        | Downloads to     |
|   s3::https://...  | versioning       | environments      | .terraform/      |
+--------------------+------------------+-------------------+------------------+
```

---

## Module Inputs (Variables)

Child modules receive parameters through input variables, just like function arguments:

### Defining Inputs (in the child module)

```hcl
# modules/network/variables.tf
variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  # No default = required input
}

variable "public_subnet_cidrs" {
  description = "List of CIDR blocks for public subnets"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "enable_nat_gateway" {
  description = "Whether to create a NAT Gateway"
  type        = bool
  default     = false
}

variable "tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {}
}
```

### Passing Inputs (from the root module)

```hcl
# main.tf (root module)
module "network" {
  source = "./modules/network"

  vpc_cidr             = "10.0.0.0/16"
  environment          = "dev"
  public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
  enable_nat_gateway   = false

  tags = {
    Project   = "my-app"
    ManagedBy = "terraform"
  }
}
```

### Mermaid: Input Flow

```mermaid
flowchart LR
    subgraph Root["Root Module"]
        RC["module \"network\" {\n  vpc_cidr = \"10.0.0.0/16\"\n  environment = \"dev\"\n}"]
    end

    subgraph Child["Child Module: network"]
        CV["variable \"vpc_cidr\" {}\nvariable \"environment\" {}"]
        CR["resource \"aws_vpc\" \"main\" {\n  cidr_block = var.vpc_cidr\n  tags = { Env = var.environment }\n}"]
    end

    RC -->|"vpc_cidr = 10.0.0.0/16"| CV
    RC -->|"environment = dev"| CV
    CV --> CR

    style Root fill:#E8F5E9
    style Child fill:#E3F2FD
```

---

## Module Outputs

Child modules expose values through output blocks, allowing the root module (or other modules) to use them:

### Defining Outputs (in the child module)

```hcl
# modules/network/outputs.tf
output "vpc_id" {
  description = "ID of the created VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "List of public subnet IDs"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "List of private subnet IDs"
  value       = aws_subnet.private[*].id
}

output "nat_gateway_ip" {
  description = "Elastic IP of the NAT Gateway"
  value       = var.enable_nat_gateway ? aws_eip.nat[0].public_ip : null
}
```

### Using Outputs (in the root module)

```hcl
# main.tf (root module)
module "network" {
  source      = "./modules/network"
  vpc_cidr    = "10.0.0.0/16"
  environment = "dev"
}

module "compute" {
  source = "./modules/compute"

  # Use network module's outputs as compute module's inputs
  vpc_id    = module.network.vpc_id
  subnet_id = module.network.public_subnet_ids[0]
}

# Expose child outputs at root level
output "vpc_id" {
  value = module.network.vpc_id
}
```

### Mermaid: Data Flow Between Modules

```mermaid
flowchart LR
    subgraph Root["Root Module"]
        MOD_NET["module.network"]
        MOD_COMP["module.compute"]
        ROOT_OUT["output \"vpc_id\""]
    end

    subgraph Network["network module"]
        VPC["aws_vpc.main"]
        N_OUT["output vpc_id\noutput subnet_ids"]
    end

    subgraph Compute["compute module"]
        C_VAR["variable vpc_id\nvariable subnet_id"]
        EC2["aws_instance.web"]
    end

    MOD_NET --> VPC
    VPC --> N_OUT
    N_OUT -->|"module.network.vpc_id"| C_VAR
    N_OUT -->|"module.network.vpc_id"| ROOT_OUT
    C_VAR --> EC2
    MOD_COMP --> C_VAR

    style Root fill:#E8F5E9
    style Network fill:#E3F2FD
    style Compute fill:#FFF3E0
```

---

## Module Versioning

### Why Version Modules

Modules evolve over time. A change to a module's internal resources could break all callers. Versioning lets you:
- Pin to a known-working version
- Upgrade deliberately and test before deploying
- Roll back if a new version causes issues

### Version Constraints

```hcl
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"

  # Exact version
  version = "5.4.0"

  # Pessimistic constraint (>= 5.4.0 and < 5.5.0)
  version = "~> 5.4"

  # Range
  version = ">= 5.0, < 6.0"
}
```

### Version Constraint Syntax

```
+-------------------+------------------------------------------+
| Constraint        | Meaning                                  |
+-------------------+------------------------------------------+
| "= 5.4.0"        | Exactly 5.4.0                            |
| ">= 5.4.0"       | 5.4.0 or newer                           |
| "~> 5.4"          | >= 5.4.0 and < 5.5.0 (minor locked)     |
| "~> 5.4.0"        | >= 5.4.0 and < 5.5.0 (patch locked)     |
| ">= 5.0, < 6.0"  | Any 5.x version                          |
+-------------------+------------------------------------------+
```

### Lock File

After `terraform init`, a `.terraform.lock.hcl` file records the exact versions used:

```hcl
# .terraform.lock.hcl (auto-generated, commit this to git)
provider "registry.terraform.io/hashicorp/aws" {
  version     = "5.31.0"
  constraints = "~> 5.0"
  hashes = [
    "h1:abc123...",
  ]
}
```

---

## Module Lifecycle

### Mermaid: Module Lifecycle

```mermaid
flowchart TD
    A["Write module code"] --> B["terraform init\n(download modules)"]
    B --> C["terraform plan\n(evaluate module resources)"]
    C --> D["terraform apply\n(create module resources)"]
    D --> E{"Need to update\nmodule version?"}
    E -->|"Yes"| F["Update version constraint"]
    F --> G["terraform init -upgrade\n(download new version)"]
    G --> C
    E -->|"No"| H{"Need to remove\nmodule?"}
    H -->|"Yes"| I["Remove module block\nfrom .tf files"]
    I --> J["terraform plan\n(shows destroy for module resources)"]
    J --> K["terraform apply\n(destroys module resources)"]
    H -->|"No"| L["Continue operating"]
```

### Key Commands

```bash
# Download module sources
terraform init

# Update to latest allowed version
terraform init -upgrade

# See which modules are installed
ls .terraform/modules/

# View module details
terraform providers
```

---

## Calling a Module Multiple Times

One of the most powerful features: instantiate the same module with different parameters.

```hcl
# Deploy the same VPC module for dev and prod
module "dev_network" {
  source = "./modules/network"

  vpc_cidr    = "10.0.0.0/16"
  environment = "dev"
  enable_nat_gateway = false
}

module "prod_network" {
  source = "./modules/network"

  vpc_cidr    = "10.1.0.0/16"
  environment = "prod"
  enable_nat_gateway = true
}

# Each call creates an independent set of resources:
# module.dev_network.aws_vpc.main
# module.prod_network.aws_vpc.main
```

### Mermaid: Multiple Instantiations

```mermaid
flowchart TD
    subgraph Code["Module Source (one copy)"]
        SRC["./modules/network/<br/>main.tf<br/>variables.tf<br/>outputs.tf"]
    end

    subgraph DevInfra["Dev Infrastructure"]
        DEV_VPC["VPC 10.0.0.0/16"]
        DEV_SUB["Subnets"]
    end

    subgraph ProdInfra["Prod Infrastructure"]
        PROD_VPC["VPC 10.1.0.0/16"]
        PROD_SUB["Subnets"]
        PROD_NAT["NAT Gateway"]
    end

    SRC -->|"module.dev_network"| DevInfra
    SRC -->|"module.prod_network"| ProdInfra

    style Code fill:#E8F5E9
    style DevInfra fill:#E3F2FD
    style ProdInfra fill:#FFF3E0
```

---

## Module Dependency and Resource Addressing

When modules are involved, resource addresses use dot notation:

```
# Root-level resource
aws_instance.web

# Resource inside a module
module.network.aws_vpc.main

# Resource inside a nested module
module.network.module.subnets.aws_subnet.public

# Specific instance of a counted resource in a module
module.compute.aws_instance.web[0]
module.compute.aws_instance.web["app-server"]
```

### State Commands with Modules

```bash
# List resources in a specific module
terraform state list module.network

# Show a specific resource in a module
terraform state show module.network.aws_vpc.main

# Move a resource into a module (during refactoring)
terraform state mv aws_vpc.main module.network.aws_vpc.main

# Remove an entire module from state
terraform state rm module.old_network
```

---

## Common Patterns

### Pattern 1: Wrapper Module

A thin module that calls a community module with your organization's defaults:

```hcl
# modules/our-vpc/main.tf
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "5.4.0"

  name = var.name
  cidr = var.cidr

  # Our org's standard settings
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(var.tags, {
    ManagedBy = "terraform"
    Module    = "our-vpc"
  })
}
```

### Pattern 2: Composition Module

A module that calls multiple child modules to create a complete environment:

```hcl
# modules/environment/main.tf
module "network" {
  source      = "../network"
  vpc_cidr    = var.vpc_cidr
  environment = var.environment
}

module "compute" {
  source        = "../compute"
  vpc_id        = module.network.vpc_id
  subnet_ids    = module.network.public_subnet_ids
  instance_type = var.instance_type
}

module "database" {
  source     = "../database"
  vpc_id     = module.network.vpc_id
  subnet_ids = module.network.private_subnet_ids
  db_name    = var.db_name
}
```

---

## Anti-Patterns to Avoid

```
+-----------------------------------+--------------------------------------------+
| Anti-Pattern                      | Why It Is Bad                              |
+-----------------------------------+--------------------------------------------+
| Deeply nested modules (>3 levels) | Hard to debug, slow to plan                |
| Monolith modules (does everything)| Cannot reuse parts independently            |
| Modules with no inputs            | Not reusable, just reorganization          |
| Modules with no outputs           | Callers cannot use created resources       |
| Unpinned module versions          | Surprise breakages on init                 |
| Passing provider blocks in modules| Deprecated pattern, causes confusion       |
+-----------------------------------+--------------------------------------------+
```

---

## Key Takeaways

1. **Every Terraform config is a module** — the directory where you run `terraform` commands is the root module; everything it calls is a child module.
2. **Modules are packages of related resources** — they have a defined interface (inputs/outputs) and encapsulate implementation details.
3. **Module sources are flexible** — local paths for development, Terraform Registry for shared modules, Git for private organization modules.
4. **Always pin module versions** — use `version = "~> 5.4"` to avoid surprise breakages while allowing patch updates.
5. **Inputs are the module API** — design them carefully with types, defaults, descriptions, and validation rules.
6. **Outputs connect modules** — one module's output becomes another module's input, enabling composition.
7. **Modules can be called multiple times** — each call creates an independent copy of resources with different parameters, like franchises from the same manual.
8. **Keep modules focused** — a module should do one thing well (VPC, compute cluster, database) rather than trying to be an entire infrastructure stack.
