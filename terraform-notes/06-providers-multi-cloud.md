# File 06: Providers and Multi-Cloud

**Topic:** Provider Blocks, Version Constraints, Aliases, Multi-Cloud Authentication (AWS, GCP, Azure)

**WHY THIS MATTERS:** Providers are how Terraform talks to the outside world. Every cloud platform, every SaaS tool, every API that Terraform can manage requires a provider plugin. Understanding how to configure providers, pin versions, use aliases for multi-region deployments, and authenticate with different clouds is non-negotiable. Misconfigured providers lead to resources being created in the wrong region, wrong account, or with wrong permissions. In multi-cloud organizations, you will configure AWS, GCP, and Azure providers in the same Terraform configuration.

---

## Story: The Universal Passport

Consider how Indian citizens travel internationally. For each country, you need specific documentation: a passport (your identity), a visa (permission to enter), and sometimes additional documents. You do not use one universal document — you carry your Indian passport plus country-specific visas. When you arrive at Japan, you show your Japan visa. When you arrive at Germany, you show your Schengen visa. The passport is constant (your identity), but the visa changes per destination.

Now imagine a diplomat who represents India in multiple countries simultaneously. They might have a diplomatic passport with multiple visas — each stamped for a different nation. They can conduct business in Tokyo in the morning and Berlin in the evening (metaphorically). A single person, multiple countries, different credentials for each.

This is precisely how Terraform providers work. Your Terraform configuration is the diplomat. Each provider is a visa for a specific cloud or service. The AWS provider lets you "enter" AWS and create resources. The GCP provider lets you "enter" Google Cloud. You configure authentication (credentials) separately for each provider, just as each visa has its own approval process. And with provider aliases, you can even have multiple visas for the same country — like deploying to both `us-east-1` and `eu-west-1` in AWS simultaneously.

---

## What is a Provider?

A provider is a plugin that Terraform Core uses to interact with a specific API. Providers are:

- **Separate binaries** — downloaded during `terraform init`
- **Versioned independently** — each has its own release cycle
- **Published on the Terraform Registry** — registry.terraform.io
- **Written in Go** — following the Terraform Plugin SDK

### Provider Plugin Architecture

```mermaid
graph LR
    subgraph "Terraform Core"
        A["HCL Parser"] --> B["Graph Builder"]
        B --> C["Execution Engine"]
    end

    subgraph "Provider Plugin (separate process)"
        D["gRPC Server"]
        D --> E["Resource Schema"]
        D --> F["CRUD Operations"]
        D --> G["Data Source Queries"]
        D --> H["Authentication"]
    end

    subgraph "Cloud API"
        I["REST/gRPC API"]
        I --> J["Resources"]
    end

    C <-->|"gRPC over<br/>local socket"| D
    F <-->|"HTTPS"| I

    style A fill:#4169E1,color:#fff
    style B fill:#4169E1,color:#fff
    style C fill:#4169E1,color:#fff
    style D fill:#FF8C00,color:#fff
    style E fill:#FF8C00,color:#fff
    style F fill:#FF8C00,color:#fff
    style G fill:#FF8C00,color:#fff
    style H fill:#FF8C00,color:#fff
    style I fill:#228B22,color:#fff
    style J fill:#228B22,color:#fff
```

Key insight: Terraform Core and the Provider communicate via **gRPC** over a local socket. The provider then communicates with the cloud API over HTTPS. This separation is what makes Terraform extensible — anyone can write a provider for any API.

---

## Provider Configuration Basics

### The `required_providers` Block

Every Terraform configuration should declare which providers it needs:

```hcl
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    # Format: local_name = { source = "namespace/type", version = "constraint" }

    aws = {
      source  = "hashicorp/aws"        # registry.terraform.io/hashicorp/aws
      version = "~> 5.0"               # >= 5.0.0, < 6.0.0
    }

    google = {
      source  = "hashicorp/google"
      version = ">= 5.10.0, < 6.0.0"  # multiple constraints
    }

    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.85"
    }

    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.25"
    }

    # Third-party provider example
    datadog = {
      source  = "DataDog/datadog"      # not hashicorp/ namespace
      version = "~> 3.30"
    }
  }
}
```

### Version Constraint Reference

| Syntax | Meaning | Example | Matches |
|--------|---------|---------|---------|
| `= 5.31.0` | Exact match | Only 5.31.0 | `5.31.0` |
| `!= 5.30.0` | Exclusion | Anything except 5.30.0 | `5.29.0`, `5.31.0` |
| `> 5.0` | Greater than | Above 5.0 | `5.0.1`, `5.1.0`, `6.0.0` |
| `>= 5.0` | Greater than or equal | 5.0 and above | `5.0.0`, `5.1.0`, `6.0.0` |
| `< 6.0` | Less than | Below 6.0 | `5.31.0`, `5.99.0` |
| `<= 5.31.0` | Less than or equal | 5.31.0 and below | `5.0.0`, `5.31.0` |
| `~> 5.31` | Pessimistic (patch) | >= 5.31.0, < 5.32.0 | `5.31.0`, `5.31.5` |
| `~> 5.0` | Pessimistic (minor) | >= 5.0.0, < 6.0.0 | `5.0.0`, `5.99.0` |
| `>= 5.0, < 6.0` | Combined | Both must be true | `5.0.0` to `5.99.99` |

**Best Practice:** Use `~> MAJOR.MINOR` (e.g., `~> 5.0`) for most providers. This allows patch and minor updates but prevents breaking major version changes.

### Provider Download and Cache Flow

```mermaid
flowchart TD
    A["terraform init"] --> B{"Check .terraform.lock.hcl"}
    B -->|"Lock file exists"| C{"Provider cached locally?"}
    B -->|"No lock file"| D["Query Terraform Registry"]
    C -->|"Yes, version matches"| E["Use cached provider"]
    C -->|"No or version mismatch"| D
    D --> F["Resolve version constraints"]
    F --> G["Download provider binary"]
    G --> H["Verify SHA256 checksum"]
    H --> I["Verify GPG signature"]
    I --> J["Cache in .terraform/providers/"]
    J --> K["Update .terraform.lock.hcl"]
    E --> L["Provider ready"]
    K --> L

    style A fill:#4169E1,color:#fff
    style H fill:#DC143C,color:#fff
    style I fill:#DC143C,color:#fff
    style L fill:#228B22,color:#fff
```

---

## AWS Provider — Complete Configuration

### Basic Configuration

```hcl
provider "aws" {
  region = "us-east-1"
}
```

### Full Configuration with All Common Options

```hcl
provider "aws" {
  region     = "us-east-1"
  profile    = "production"              # AWS CLI profile name
  access_key = var.aws_access_key        # NOT recommended — use env vars or profiles
  secret_key = var.aws_secret_key        # NOT recommended

  # Apply default tags to ALL resources
  default_tags {
    tags = {
      ManagedBy   = "Terraform"
      Environment = var.environment
      Project     = var.project_name
    }
  }

  # Assume an IAM role
  assume_role {
    role_arn     = "arn:aws:iam::123456789012:role/TerraformRole"
    session_name = "terraform-session"
    external_id  = "my-external-id"       # optional
  }

  # Custom endpoints (useful for LocalStack testing)
  endpoints {
    s3       = "http://localhost:4566"
    dynamodb = "http://localhost:4566"
  }
}
```

### AWS Authentication Methods (in order of precedence)

```hcl
# Method 1: Provider block (LEAST recommended — credentials in code)
provider "aws" {
  region     = "us-east-1"
  access_key = "AKIAIOSFODNN7EXAMPLE"      # NEVER do this
  secret_key = "wJalrXUtnFEMI/K7MDENG..."  # NEVER do this
}

# Method 2: Environment variables (recommended for CI/CD)
# export AWS_ACCESS_KEY_ID="AKIAIOSFODNN7EXAMPLE"
# export AWS_SECRET_ACCESS_KEY="wJalrXUtnFEMI/K7MDENG..."
# export AWS_REGION="us-east-1"

provider "aws" {
  # Automatically picks up env vars
}

# Method 3: AWS CLI profile (recommended for local development)
# ~/.aws/credentials contains the profiles
provider "aws" {
  region  = "us-east-1"
  profile = "my-profile"
}

# Method 4: IAM Role (recommended for EC2/ECS/Lambda)
# Instance profile or task role — no credentials needed
provider "aws" {
  region = "us-east-1"
  # Automatically uses instance metadata
}

# Method 5: Assume Role (recommended for cross-account access)
provider "aws" {
  region = "us-east-1"
  assume_role {
    role_arn = "arn:aws:iam::987654321098:role/CrossAccountRole"
  }
}
```

---

## GCP Provider — Complete Configuration

### Basic Configuration

```hcl
provider "google" {
  project = "my-gcp-project-id"
  region  = "us-central1"
}
```

### Full Configuration

```hcl
provider "google" {
  project     = "my-gcp-project-id"
  region      = "us-central1"
  zone        = "us-central1-a"
  credentials = file("~/.gcp/service-account-key.json")  # or use env var

  # For beta features
  # Use google-beta provider instead
}

# Some GCP resources require the beta provider
provider "google-beta" {
  project = "my-gcp-project-id"
  region  = "us-central1"
}
```

### GCP Authentication Methods

```bash
# Method 1: Application Default Credentials (recommended for local dev)
# SYNTAX
gcloud auth application-default login

# EXPECTED OUTPUT
Your browser has been opened to visit:
    https://accounts.google.com/o/oauth2/auth?...
Credentials saved to file: [/Users/you/.config/gcloud/application_default_credentials.json]
```

```bash
# Method 2: Service Account Key (recommended for CI/CD)
# SYNTAX — set the environment variable
export GOOGLE_APPLICATION_CREDENTIALS="/path/to/service-account-key.json"
```

```hcl
# Method 3: In provider block (NOT recommended)
provider "google" {
  credentials = file("service-account-key.json")
  project     = "my-project"
  region      = "us-central1"
}

# Method 4: Workload Identity (recommended for GKE)
# No credentials needed — uses Kubernetes service account
provider "google" {
  project = "my-project"
  region  = "us-central1"
}
```

---

## Azure Provider — Complete Configuration

### Basic Configuration

```hcl
provider "azurerm" {
  features {}    # Required, even if empty
}
```

### Full Configuration

```hcl
provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
    virtual_machine {
      delete_os_disk_on_deletion     = true
      graceful_shutdown               = false
      skip_shutdown_and_force_delete  = false
    }
    key_vault {
      purge_soft_delete_on_destroy = true
    }
  }

  subscription_id = "00000000-0000-0000-0000-000000000000"
  tenant_id       = "11111111-1111-1111-1111-111111111111"
  client_id       = var.azure_client_id
  client_secret   = var.azure_client_secret
}
```

### Azure Authentication Methods

```bash
# Method 1: Azure CLI (recommended for local dev)
# SYNTAX
az login

# EXPECTED OUTPUT
A web browser has been opened at https://login.microsoftonline.com/...
[
  {
    "cloudName": "AzureCloud",
    "id": "00000000-0000-0000-0000-000000000000",
    "isDefault": true,
    "name": "My Subscription",
    "state": "Enabled",
    "tenantId": "11111111-1111-1111-1111-111111111111"
  }
]
```

```bash
# Method 2: Service Principal (recommended for CI/CD)
# SYNTAX — set environment variables
export ARM_CLIENT_ID="22222222-2222-2222-2222-222222222222"
export ARM_CLIENT_SECRET="your-client-secret"
export ARM_SUBSCRIPTION_ID="00000000-0000-0000-0000-000000000000"
export ARM_TENANT_ID="11111111-1111-1111-1111-111111111111"
```

```hcl
# Method 3: Managed Identity (recommended for Azure VMs)
provider "azurerm" {
  features {}
  use_msi = true
}
```

---

## Provider Aliases — Multi-Region Deployments

Provider aliases let you configure the same provider multiple times with different settings.

### Use Case: AWS Multi-Region

```hcl
# Default AWS provider (us-east-1)
provider "aws" {
  region = "us-east-1"
}

# Aliased provider for EU region
provider "aws" {
  alias  = "eu"
  region = "eu-west-1"
}

# Aliased provider for Asia region
provider "aws" {
  alias  = "asia"
  region = "ap-south-1"     # Mumbai
}

# Resources use the default provider unless specified
resource "aws_s3_bucket" "us_bucket" {
  bucket = "my-app-us-data"
  # Uses default provider (us-east-1)
}

resource "aws_s3_bucket" "eu_bucket" {
  provider = aws.eu          # Explicitly use the EU provider
  bucket   = "my-app-eu-data"
}

resource "aws_s3_bucket" "asia_bucket" {
  provider = aws.asia        # Explicitly use the Asia provider
  bucket   = "my-app-asia-data"
}
```

### Use Case: Multi-Account (AWS Organizations)

```hcl
# Production account
provider "aws" {
  alias  = "prod"
  region = "us-east-1"
  assume_role {
    role_arn = "arn:aws:iam::111111111111:role/TerraformRole"
  }
}

# Staging account
provider "aws" {
  alias  = "staging"
  region = "us-east-1"
  assume_role {
    role_arn = "arn:aws:iam::222222222222:role/TerraformRole"
  }
}

# Shared services account
provider "aws" {
  alias  = "shared"
  region = "us-east-1"
  assume_role {
    role_arn = "arn:aws:iam::333333333333:role/TerraformRole"
  }
}

resource "aws_instance" "prod_app" {
  provider      = aws.prod
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.large"
}

resource "aws_instance" "staging_app" {
  provider      = aws.staging
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"
}
```

### Passing Aliases to Modules

```hcl
# Root module
provider "aws" {
  alias  = "us_east"
  region = "us-east-1"
}

provider "aws" {
  alias  = "eu_west"
  region = "eu-west-1"
}

module "us_infrastructure" {
  source = "./modules/infrastructure"

  providers = {
    aws = aws.us_east      # Map the module's "aws" to our aliased provider
  }
}

module "eu_infrastructure" {
  source = "./modules/infrastructure"

  providers = {
    aws = aws.eu_west
  }
}
```

---

## Multi-Cloud Configuration

### Complete Multi-Cloud Example

```hcl
# providers.tf — Multi-cloud configuration

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    google = {
      source  = "hashicorp/google"
      version = "~> 5.10"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.85"
    }
  }
}

provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = {
      ManagedBy = "Terraform"
      Project   = "multi-cloud-demo"
    }
  }
}

provider "google" {
  project = "my-gcp-project"
  region  = "us-central1"
}

provider "azurerm" {
  features {}
}
```

```hcl
# main.tf — Resources across three clouds

# AWS: S3 Bucket
resource "aws_s3_bucket" "data_lake" {
  bucket = "multi-cloud-data-lake"
}

# GCP: Cloud Storage Bucket
resource "google_storage_bucket" "data_lake" {
  name     = "multi-cloud-data-lake-gcp"
  location = "US"

  uniform_bucket_level_access = true

  labels = {
    managed_by = "terraform"
    project    = "multi-cloud-demo"
  }
}

# Azure: Storage Account + Container
resource "azurerm_resource_group" "data" {
  name     = "multi-cloud-data-rg"
  location = "East US"
}

resource "azurerm_storage_account" "data_lake" {
  name                     = "multicloudlake"
  resource_group_name      = azurerm_resource_group.data.name
  location                 = azurerm_resource_group.data.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
}

resource "azurerm_storage_container" "data" {
  name                  = "data"
  storage_account_name  = azurerm_storage_account.data_lake.name
  container_access_type = "private"
}
```

---

## Provider-Related Commands

### terraform providers

```bash
# SYNTAX — show required providers for current configuration
terraform providers

# EXPECTED OUTPUT
Providers required by configuration:
.
├── provider[registry.terraform.io/hashicorp/aws] ~> 5.0
├── provider[registry.terraform.io/hashicorp/google] ~> 5.10
└── provider[registry.terraform.io/hashicorp/azurerm] ~> 3.85
```

### terraform providers lock

```bash
# SYNTAX — update lock file for additional platforms
terraform providers lock \
  -platform=linux_amd64 \
  -platform=darwin_arm64 \
  -platform=windows_amd64

# FLAGS
# -platform=OS_ARCH    Add checksums for additional platforms
# -fs-mirror=DIR       Use a local filesystem mirror
# -net-mirror=URL      Use a network mirror

# EXPECTED OUTPUT
- Fetching hashicorp/aws 5.31.0 for linux_amd64...
- Fetching hashicorp/aws 5.31.0 for darwin_arm64...
- Fetching hashicorp/aws 5.31.0 for windows_amd64...
- Obtained hashicorp/aws checksums for linux_amd64; Additional checksums for this platform are now tracked in the lock file
...
```

### terraform providers mirror

```bash
# SYNTAX — download providers for air-gapped environments
terraform providers mirror /path/to/mirror/directory

# FLAGS
# -platform=OS_ARCH    Only download for specific platforms

# EXPECTED OUTPUT
- Mirroring hashicorp/aws...
  - Selected v5.31.0 to meet constraints ~> 5.0
  - Downloading package for darwin_arm64...
  - Package authenticated: signed by HashiCorp
```

---

## Common Provider Patterns

### Using `required_providers` with Local Names

```hcl
terraform {
  required_providers {
    # You can use a local name different from the type name
    mycloud = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Then reference it by the local name
provider "mycloud" {
  region = "us-east-1"
}

# Resources still use the original type
resource "aws_instance" "web" {
  provider      = mycloud
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"
}
```

### Provider Configuration for Testing with LocalStack

```hcl
provider "aws" {
  region                      = "us-east-1"
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true

  endpoints {
    s3       = "http://localhost:4566"
    dynamodb = "http://localhost:4566"
    ec2      = "http://localhost:4566"
    iam      = "http://localhost:4566"
    lambda   = "http://localhost:4566"
    sqs      = "http://localhost:4566"
  }
}
```

---

## Troubleshooting Provider Issues

### Common Errors and Fixes

| Error | Cause | Fix |
|-------|-------|-----|
| `Failed to query available provider packages` | No internet or registry unreachable | Check network; use `-plugin-dir` for air-gapped |
| `Incompatible provider version` | Lock file pins a version not matching constraints | Run `terraform init -upgrade` |
| `Could not retrieve the list of available versions` | Wrong source address | Verify `source` in `required_providers` |
| `Missing required provider` | Provider not declared | Add to `required_providers` block |
| `Error configuring provider` | Bad credentials or config | Check auth settings and env vars |
| `Plugin reinitialization required` | Provider binary missing | Delete `.terraform/` and re-run `init` |

---

## Key Takeaways

1. Providers are separate plugin binaries that bridge Terraform Core to cloud APIs — they communicate via gRPC and are downloaded during `terraform init`.
2. Always declare providers in the `required_providers` block with explicit version constraints; use `~> MAJOR.MINOR` for safe upgrades.
3. The `.terraform.lock.hcl` file pins exact provider versions and checksums — always commit it to version control for reproducible builds.
4. AWS authentication follows a precedence chain: provider block, environment variables, shared credentials file, EC2 instance profile — prefer environment variables or IAM roles over hardcoded credentials.
5. GCP authentication is best done via `gcloud auth application-default login` for local development and service account keys (via `GOOGLE_APPLICATION_CREDENTIALS`) for CI/CD.
6. Azure requires the `features {}` block (even if empty) and supports CLI auth, service principal, and managed identity.
7. Provider aliases (`alias = "name"`) enable multi-region and multi-account deployments by configuring the same provider type multiple times.
8. Resources use the default (non-aliased) provider unless you explicitly set `provider = PROVIDER.ALIAS`.
9. Multi-cloud configurations simply declare multiple providers in the same Terraform project — each resource type is automatically associated with its provider.
10. For air-gapped or restricted environments, use `terraform providers mirror` to download provider binaries locally and `terraform init -plugin-dir` to use them.
