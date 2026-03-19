# Episode 17 — Writing Reusable Modules

## Topic
How to design, structure, and publish production-quality Terraform modules: file organization, design principles, composition patterns, testing, documentation, and publishing to the Terraform Registry.

---

## WHY THIS MATTERS

Anyone can write a Terraform module that works once for one project. The challenge is writing a module that works for ten teams across three environments for two years. Poorly designed modules become maintenance nightmares — rigid interfaces that require forking, hidden assumptions that break in different regions, missing outputs that force callers to use workarounds.

Well-designed modules, on the other hand, become force multipliers. A good VPC module saves every team in your organization 2-3 days of work and eliminates an entire class of networking misconfiguration bugs. This episode teaches you the principles and patterns that separate throwaway modules from production-grade reusable infrastructure components.

---

## Story: The Lego Set Designer

Nidhi works at Lego as a set designer. Her job is not to build one castle — it is to design a castle kit that millions of children can build at home, with no prior experience, using only the instructions in the box.

This requires a different kind of thinking than building for yourself:

**Clear interface**: Every kit has a numbered bag system. Bag 1 contains the foundation pieces. Bag 2 contains the walls. You do not need to understand the entire castle to start. Each bag is a self-contained step with clear inputs (the pieces in the bag) and clear outputs (the completed section).

**Sensible defaults**: The instructions show the standard castle. But Lego also publishes "alternate builds" — the same pieces can make a dragon, a bridge, or a tower. The kit is flexible, but the default path produces the intended result.

**Composable parts**: Lego bricks all share the same stud-and-tube connection system. A 2x4 brick from a 1978 set fits perfectly with a 2x4 brick from 2024. This is why Lego has endured — radical interoperability through a simple, stable interface.

**Documentation**: Every kit includes illustrated, step-by-step instructions. No text is needed because the visual system is universal. A child in Tokyo and a child in Toronto follow the same booklet.

Terraform modules should follow the same principles:
- **Clear interface**: Well-typed variables with descriptions and sensible defaults
- **Sensible defaults**: Works out of the box for the common case; customizable for special cases
- **Composable parts**: Outputs that can plug into any other module's inputs
- **Documentation**: README, examples, and inline comments

---

## Standard Module Structure

### Mermaid: Module File Structure

```mermaid
flowchart TD
    subgraph Root["Module Root Directory"]
        MAIN["main.tf<br/>(primary resources)"]
        VARS["variables.tf<br/>(all input variables)"]
        OUTS["outputs.tf<br/>(all output values)"]
        VERS["versions.tf<br/>(required providers)"]
        README["README.md<br/>(documentation)"]
    end

    subgraph Optional["Optional Files"]
        DATA["data.tf<br/>(data sources)"]
        LOCALS["locals.tf<br/>(computed values)"]
        SG["security-groups.tf<br/>(logical grouping)"]
        IAM["iam.tf<br/>(IAM resources)"]
    end

    subgraph Meta["Meta"]
        EXAMPLES["examples/<br/>  simple/<br/>  complete/"]
        TESTS["tests/<br/>  main.tftest.hcl"]
        LICENSE["LICENSE"]
        GITIGNORE[".gitignore"]
    end

    Root --- Optional
    Root --- Meta

    style Root fill:#E8F5E9
    style Optional fill:#E3F2FD
    style Meta fill:#FFF3E0
```

### Directory Layout

```
terraform-aws-vpc/
  main.tf              # Primary resources: VPC, subnets, route tables
  variables.tf         # All input variables with types, defaults, validation
  outputs.tf           # All output values
  versions.tf          # Required provider versions and Terraform version
  locals.tf            # Computed values, naming conventions, tag merging
  data.tf              # Data sources (AZs, AMIs, caller identity)
  README.md            # Usage documentation, inputs table, outputs table
  LICENSE              # Module license (Apache 2.0 is standard)
  .gitignore           # Ignore .terraform/, *.tfstate, etc.

  examples/
    simple/            # Minimal usage example
      main.tf
      outputs.tf
    complete/          # Full-featured usage example
      main.tf
      variables.tf
      outputs.tf

  tests/
    main.tftest.hcl    # Terraform native tests (>= 1.6)

  modules/             # Sub-modules (optional, for complex modules)
    public-subnets/
      main.tf
      variables.tf
      outputs.tf
    private-subnets/
      main.tf
      variables.tf
      outputs.tf
```

---

## Design Principles

### Principle 1: Opinionated Defaults, Flexible Overrides

```hcl
# BAD: No defaults, forces caller to specify everything
variable "enable_dns_support" {
  type = bool
  # No default — every caller must specify this
}

# GOOD: Sensible default, can be overridden
variable "enable_dns_support" {
  description = "Enable DNS support in the VPC"
  type        = bool
  default     = true
  # Works for 95% of cases; override for the 5%
}
```

### Principle 2: Minimal Required Inputs

```hcl
# BAD: 15 required variables — painful to use
module "vpc" {
  source               = "./modules/vpc"
  vpc_cidr             = "10.0.0.0/16"
  environment          = "dev"
  region               = "ap-south-1"
  enable_dns_support   = true        # could be defaulted
  enable_dns_hostnames = true        # could be defaulted
  instance_tenancy     = "default"   # could be defaulted
  # ... 9 more required variables
}

# GOOD: Only truly unique values are required
module "vpc" {
  source      = "./modules/vpc"
  vpc_cidr    = "10.0.0.0/16"
  environment = "dev"
  # Everything else has sensible defaults
}
```

### Principle 3: Expose Sufficient Outputs

```hcl
# BAD: Only exposes vpc_id
output "vpc_id" {
  value = aws_vpc.main.id
}

# GOOD: Exposes everything callers might need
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

output "public_subnet_ids" {
  description = "List of public subnet IDs"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "List of private subnet IDs"
  value       = aws_subnet.private[*].id
}

output "nat_gateway_public_ips" {
  description = "Public IPs of NAT Gateways"
  value       = aws_eip.nat[*].public_ip
}

output "default_security_group_id" {
  description = "ID of the default security group"
  value       = aws_vpc.main.default_security_group_id
}
```

### Principle 4: Validate Inputs Early

```hcl
variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid CIDR block."
  }

  validation {
    condition     = tonumber(split("/", var.vpc_cidr)[1]) >= 16 && tonumber(split("/", var.vpc_cidr)[1]) <= 24
    error_message = "VPC CIDR prefix must be between /16 and /24."
  }
}

variable "environment" {
  description = "Environment name"
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}
```

### Principle 5: Use Locals for Computed Values

```hcl
# locals.tf
locals {
  # Naming convention
  name_prefix = "${var.project}-${var.environment}"

  # Merge caller tags with mandatory tags
  common_tags = merge(var.tags, {
    Environment = var.environment
    Project     = var.project
    ManagedBy   = "terraform"
    Module      = "vpc"
  })

  # Calculate subnet CIDRs from VPC CIDR
  public_subnet_cidrs = [
    cidrsubnet(var.vpc_cidr, 8, 1),
    cidrsubnet(var.vpc_cidr, 8, 2),
    cidrsubnet(var.vpc_cidr, 8, 3),
  ]

  private_subnet_cidrs = [
    cidrsubnet(var.vpc_cidr, 8, 11),
    cidrsubnet(var.vpc_cidr, 8, 12),
    cidrsubnet(var.vpc_cidr, 8, 13),
  ]
}
```

### Principle 6: Never Hardcode Provider Configuration

```hcl
# BAD: Module hardcodes the provider
provider "aws" {
  region = "ap-south-1"    # What if caller needs us-east-1?
}

# GOOD: Module inherits provider from caller
# Do NOT include a provider block in child modules
# The caller configures the provider in the root module
```

---

## Composition Patterns

### Mermaid: Module Composition

```mermaid
flowchart TD
    subgraph Root["Root Module"]
        R["main.tf"]
    end

    subgraph L1["Layer 1: Foundation"]
        NET["module.network<br/>(VPC, Subnets)"]
        DNS["module.dns<br/>(Route53 Zone)"]
    end

    subgraph L2["Layer 2: Compute"]
        EKS["module.eks<br/>(Kubernetes Cluster)"]
        EC2["module.bastion<br/>(Bastion Host)"]
    end

    subgraph L3["Layer 3: Data"]
        RDS["module.database<br/>(RDS PostgreSQL)"]
        REDIS["module.cache<br/>(ElastiCache Redis)"]
    end

    subgraph L4["Layer 4: Application"]
        APP["module.app<br/>(Helm Release)"]
    end

    R --> L1
    L1 --> L2
    L1 --> L3
    L2 --> L4
    L3 --> L4

    NET -->|"vpc_id, subnet_ids"| EKS
    NET -->|"vpc_id, subnet_ids"| RDS
    NET -->|"vpc_id, public_subnet_id"| EC2
    NET -->|"vpc_id"| REDIS
    EKS -->|"cluster_endpoint"| APP
    RDS -->|"db_endpoint"| APP
    REDIS -->|"redis_endpoint"| APP
```

### Pattern: Flat Composition (Recommended for Most Teams)

```hcl
# main.tf (root module)
# All modules called from root, connected via outputs

module "network" {
  source      = "./modules/network"
  vpc_cidr    = var.vpc_cidr
  environment = var.environment
}

module "compute" {
  source        = "./modules/compute"
  vpc_id        = module.network.vpc_id
  subnet_ids    = module.network.public_subnet_ids
  instance_type = var.instance_type
}

module "database" {
  source     = "./modules/database"
  vpc_id     = module.network.vpc_id
  subnet_ids = module.network.private_subnet_ids
  db_name    = var.db_name
}
```

### Pattern: Nested Composition (For Complex Modules)

```hcl
# modules/environment/main.tf
# An "environment" module that composes other modules

module "network" {
  source = "../network"
  # ...
}

module "compute" {
  source     = "../compute"
  vpc_id     = module.network.vpc_id
  # ...
}

# Caller just says:
module "dev" {
  source      = "./modules/environment"
  environment = "dev"
  vpc_cidr    = "10.0.0.0/16"
}

module "prod" {
  source      = "./modules/environment"
  environment = "prod"
  vpc_cidr    = "10.1.0.0/16"
}
```

---

## Complete Module Example: S3 Static Website

```hcl
# modules/s3-static-site/versions.tf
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

```hcl
# modules/s3-static-site/variables.tf
variable "bucket_name" {
  description = "Name of the S3 bucket for the static website"
  type        = string

  validation {
    condition     = length(var.bucket_name) >= 3 && length(var.bucket_name) <= 63
    error_message = "Bucket name must be between 3 and 63 characters."
  }
}

variable "index_document" {
  description = "Name of the index document"
  type        = string
  default     = "index.html"
}

variable "error_document" {
  description = "Name of the error document"
  type        = string
  default     = "error.html"
}

variable "force_destroy" {
  description = "Allow bucket deletion even if it contains objects"
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
```

```hcl
# modules/s3-static-site/locals.tf
locals {
  common_tags = merge(var.tags, {
    Module    = "s3-static-site"
    ManagedBy = "terraform"
  })
}
```

```hcl
# modules/s3-static-site/main.tf
resource "aws_s3_bucket" "website" {
  bucket        = var.bucket_name
  force_destroy = var.force_destroy
  tags          = local.common_tags
}

resource "aws_s3_bucket_website_configuration" "website" {
  bucket = aws_s3_bucket.website.id

  index_document {
    suffix = var.index_document
  }

  error_document {
    key = var.error_document
  }
}

resource "aws_s3_bucket_public_access_block" "website" {
  bucket = aws_s3_bucket.website.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_policy" "website" {
  bucket = aws_s3_bucket.website.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "PublicReadGetObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:GetObject"
        Resource  = "${aws_s3_bucket.website.arn}/*"
      }
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.website]
}
```

```hcl
# modules/s3-static-site/outputs.tf
output "bucket_name" {
  description = "Name of the S3 bucket"
  value       = aws_s3_bucket.website.bucket
}

output "bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.website.arn
}

output "website_endpoint" {
  description = "Website endpoint URL"
  value       = aws_s3_bucket_website_configuration.website.website_endpoint
}

output "website_url" {
  description = "Full website URL"
  value       = "http://${aws_s3_bucket_website_configuration.website.website_endpoint}"
}

output "bucket_regional_domain_name" {
  description = "Regional domain name of the bucket"
  value       = aws_s3_bucket.website.bucket_regional_domain_name
}
```

### Calling the Module

```hcl
# main.tf (root module)
module "marketing_site" {
  source = "./modules/s3-static-site"

  bucket_name   = "acme-marketing-site"
  force_destroy = true  # for dev only

  tags = {
    Team    = "marketing"
    Project = "website-v2"
  }
}

module "docs_site" {
  source = "./modules/s3-static-site"

  bucket_name    = "acme-docs"
  index_document = "index.html"
  error_document = "404.html"

  tags = {
    Team    = "engineering"
    Project = "documentation"
  }
}

output "marketing_url" {
  value = module.marketing_site.website_url
}

output "docs_url" {
  value = module.docs_site.website_url
}
```

---

## Testing Modules (Terraform >= 1.6)

```hcl
# tests/main.tftest.hcl

variables {
  bucket_name = "test-static-site-${random_integer.suffix.result}"
  tags = {
    Test = "true"
  }
}

run "setup" {
  module {
    source = "./tests/setup"
  }
}

run "create_website" {
  command = apply

  assert {
    condition     = output.website_endpoint != ""
    error_message = "Website endpoint should not be empty"
  }

  assert {
    condition     = output.bucket_name == var.bucket_name
    error_message = "Bucket name should match input variable"
  }
}

run "verify_public_access" {
  command = plan

  assert {
    condition     = aws_s3_bucket_public_access_block.website.block_public_acls == false
    error_message = "Public access should be allowed for static website"
  }
}
```

```bash
# Run tests
terraform test

# Run tests with verbose output
terraform test -verbose
```

---

## Publishing to Terraform Registry

### Requirements

1. **GitHub repository** named `terraform-<PROVIDER>-<NAME>` (e.g., `terraform-aws-vpc`)
2. **Semantic versioning** via git tags (e.g., `v1.0.0`)
3. **Standard module structure** (main.tf, variables.tf, outputs.tf, README.md)

### Publishing Steps

```bash
# 1. Create and push to GitHub
git init
git add .
git commit -m "Initial module release"
git remote add origin git@github.com:myorg/terraform-aws-s3-static-site.git
git push -u origin main

# 2. Tag a release
git tag v1.0.0
git push origin v1.0.0

# 3. Sign in to registry.terraform.io with GitHub
# 4. Click "Publish" > "Module"
# 5. Select the repository
# 6. The registry auto-discovers tags as versions
```

### After Publishing

```hcl
# Anyone can now use your module:
module "static_site" {
  source  = "myorg/s3-static-site/aws"
  version = "~> 1.0"

  bucket_name = "my-website"
}
```

---

## Module Documentation Checklist

```
+----------------------------+-----------------------------------------------+
| Section                    | Content                                       |
+----------------------------+-----------------------------------------------+
| Title and description      | What the module creates and why               |
| Usage example              | Minimal working example (copy-paste ready)    |
| Requirements               | Terraform version, provider versions          |
| Input variables table      | Name, type, default, description, required?   |
| Output values table        | Name, description                             |
| Examples                   | examples/simple/ and examples/complete/        |
| Known limitations          | What the module does NOT support               |
| Changelog                  | What changed in each version                  |
+----------------------------+-----------------------------------------------+
```

### Auto-Generate Documentation

```bash
# Install terraform-docs
brew install terraform-docs

# Generate markdown table of inputs/outputs
terraform-docs markdown table . > README.md

# Generate with custom template
terraform-docs markdown table --output-file README.md --output-mode inject .
```

---

## Key Takeaways

1. **Design for the caller, not for yourself** — a reusable module should be easy to consume with minimal required inputs and sensible defaults.
2. **Follow the standard structure** — `main.tf`, `variables.tf`, `outputs.tf`, `versions.tf`, `README.md`, and `examples/` are the minimum viable module.
3. **Validate inputs aggressively** — catch misconfigurations before they reach the cloud provider API.
4. **Expose generous outputs** — you cannot predict what callers will need; expose every useful attribute.
5. **Use locals for computation** — tag merging, naming conventions, and CIDR calculations belong in `locals.tf`, not scattered across resource blocks.
6. **Never hardcode provider configuration in modules** — child modules inherit providers from their callers.
7. **Compose small, focused modules** — a VPC module, a compute module, and a database module are better than one monolith that does everything.
8. **Document with examples** — a working `examples/simple/main.tf` is worth more than a page of README text.
