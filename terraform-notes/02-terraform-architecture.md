# File 02: Terraform Architecture

**Topic:** Providers, Terraform Core, State Management, and the Plan/Apply Cycle

**WHY THIS MATTERS:** Terraform is not a monolithic tool — it is an elegant system of components working together. Understanding how Terraform Core communicates with Providers, how State tracks your real infrastructure, and how the Plan/Apply cycle ensures safe changes is essential. Without this knowledge, you will be confused by provider version errors, state lock conflicts, and plan outputs that seem wrong. This file gives you the mental model to debug any Terraform issue.

---

## Story: The Panchayat System

In Indian villages, the Panchayati Raj system provides a layered governance model. At the center sits the Gram Panchayat — the core decision-making body. It does not directly build roads, dig wells, or run schools. Instead, it coordinates with specialized departments: the Public Works Department builds roads, the Water Board manages wells, the Education Department runs schools. Each department has expertise in its domain, and the Panchayat orchestrates them all according to the village development plan.

The Panchayat maintains a detailed register — the "Village Development Record" — that tracks what has been built, what is planned, and what needs repair. When a villager requests a new well, the Panchayat first checks the register: "Do we already have a well in that area? Is there one planned?" Then it creates a proposal, gets approval, and instructs the Water Board to dig the well. After completion, the register is updated.

Terraform works identically. **Terraform Core** is the Gram Panchayat — the brain that reads your configuration and coordinates everything. **Providers** are the specialized departments — the AWS provider knows how to create EC2 instances, the Google provider knows how to create GCE instances. The **State file** is the Village Development Record. And the **Plan/Apply cycle** is the proposal-approval-execution workflow. No resource is ever created without first checking the register and getting approval.

---

## Terraform Architecture Overview

```mermaid
graph TB
    subgraph "YOU (the Operator)"
        TF_FILES[".tf Configuration Files"]
        CLI["terraform CLI commands"]
    end

    subgraph "TERRAFORM CORE"
        PARSER["HCL Parser"]
        GRAPH["Dependency Graph Builder"]
        DIFF["Diff Engine (Plan)"]
        EXEC["Execution Engine (Apply)"]
        STATE_MGR["State Manager"]
    end

    subgraph "PROVIDERS (Plugins)"
        AWS["AWS Provider"]
        GCP["GCP Provider"]
        AZURE["Azure Provider"]
        K8S["Kubernetes Provider"]
        CUSTOM["Custom Providers"]
    end

    subgraph "REAL INFRASTRUCTURE"
        AWS_RES["EC2, S3, RDS, VPC..."]
        GCP_RES["GCE, GCS, Cloud SQL..."]
        AZURE_RES["Azure VM, Blob, SQL..."]
        K8S_RES["Pods, Services, Deployments..."]
    end

    subgraph "STATE STORAGE"
        LOCAL["Local: terraform.tfstate"]
        S3_BACK["Remote: S3 + DynamoDB"]
        TFC["Remote: Terraform Cloud"]
    end

    CLI --> PARSER
    TF_FILES --> PARSER
    PARSER --> GRAPH
    GRAPH --> DIFF
    DIFF --> EXEC
    STATE_MGR --> LOCAL
    STATE_MGR --> S3_BACK
    STATE_MGR --> TFC

    EXEC --> AWS
    EXEC --> GCP
    EXEC --> AZURE
    EXEC --> K8S
    EXEC --> CUSTOM

    AWS --> AWS_RES
    GCP --> GCP_RES
    AZURE --> AZURE_RES
    K8S --> K8S_RES

    DIFF -.->|reads| STATE_MGR
    EXEC -.->|updates| STATE_MGR

    style PARSER fill:#4169E1,color:#fff
    style GRAPH fill:#4169E1,color:#fff
    style DIFF fill:#4169E1,color:#fff
    style EXEC fill:#4169E1,color:#fff
    style STATE_MGR fill:#4169E1,color:#fff
    style AWS fill:#FF8C00,color:#fff
    style GCP fill:#FF8C00,color:#fff
    style AZURE fill:#FF8C00,color:#fff
    style K8S fill:#FF8C00,color:#fff
    style CUSTOM fill:#FF8C00,color:#fff
```

---

## Component 1: Terraform Core

Terraform Core is the main binary you download and install. It is written in Go and is responsible for:

### Responsibilities

| Responsibility | What It Does |
|---------------|-------------|
| **HCL Parsing** | Reads your `.tf` files and converts them into an internal representation |
| **Dependency Graph** | Determines the order in which resources must be created, updated, or destroyed |
| **Diff/Plan** | Compares desired state (config) with current state (state file) to compute changes |
| **Execution** | Calls provider APIs in the correct order to make changes |
| **State Management** | Reads, writes, and locks the state file |
| **Plugin Management** | Downloads and manages provider plugins |

### The Dependency Graph

When Terraform reads your configuration, it builds a **Directed Acyclic Graph (DAG)** of all resources and their dependencies:

```hcl
# Terraform automatically detects that the subnet
# depends on the VPC because it references aws_vpc.main.id

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public" {
  vpc_id     = aws_vpc.main.id          # <-- implicit dependency
  cidr_block = "10.0.1.0/24"
}

resource "aws_instance" "web" {
  subnet_id     = aws_subnet.public.id   # <-- implicit dependency
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"
}
```

This produces a graph where: VPC --> Subnet --> EC2 Instance. Terraform creates them in this order and destroys them in reverse.

### Viewing the Graph

```bash
# SYNTAX
terraform graph

# FLAGS
# -type=plan       Show the plan graph (default)
# -type=apply      Show the apply graph
# -draw-cycles     Highlight any dependency cycles

# EXPECTED OUTPUT (DOT format)
digraph {
    compound = "true"
    newrank = "true"
    subgraph "root" {
        "[root] aws_vpc.main" -> "[root] provider.aws"
        "[root] aws_subnet.public" -> "[root] aws_vpc.main"
        "[root] aws_instance.web" -> "[root] aws_subnet.public"
    }
}
```

```bash
# To visualize, pipe to Graphviz (optional)
# SYNTAX
terraform graph | dot -Tpng > graph.png

# EXPECTED OUTPUT
# A PNG image file showing the dependency graph
```

---

## Component 2: Providers

Providers are the bridge between Terraform Core and real-world APIs. Each provider is a separate binary (plugin) that Terraform downloads during `init`.

### Provider Plugin Download Flow

```mermaid
sequenceDiagram
    participant User as User
    participant Core as Terraform Core
    participant Registry as Terraform Registry<br/>(registry.terraform.io)
    participant Mirror as Provider Binary<br/>(releases.hashicorp.com)
    participant Disk as Local Plugin Cache<br/>(.terraform/providers/)

    User->>Core: terraform init
    Core->>Core: Parse .tf files for required_providers
    Core->>Disk: Check local cache
    alt Provider NOT cached
        Core->>Registry: Query provider metadata<br/>(version, platform, checksum)
        Registry-->>Core: Return download URL + SHA256
        Core->>Mirror: Download provider binary<br/>(e.g., terraform-provider-aws_v5.31.0)
        Mirror-->>Core: Binary zip file
        Core->>Core: Verify SHA256 checksum
        Core->>Core: Verify GPG signature
        Core->>Disk: Extract and cache binary
    else Provider IS cached
        Disk-->>Core: Use cached binary
    end
    Core-->>User: Terraform has been successfully initialized!
```

### Provider Configuration

```hcl
# Specifying required providers with version constraints
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"       # >= 5.0.0, < 6.0.0
    }
    google = {
      source  = "hashicorp/google"
      version = ">= 5.10.0"
    }
  }
}

# Provider configuration
provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      ManagedBy   = "Terraform"
      Environment = "dev"
    }
  }
}
```

### Version Constraint Syntax

| Operator | Meaning | Example | Matches |
|----------|---------|---------|---------|
| `=` | Exact version | `= 5.31.0` | Only 5.31.0 |
| `!=` | Exclude version | `!= 5.30.0` | Any except 5.30.0 |
| `>`, `>=`, `<`, `<=` | Comparison | `>= 5.0.0` | 5.0.0 and above |
| `~>` | Pessimistic (recommended) | `~> 5.31` | >= 5.31.0, < 5.32.0 |
| `~>` | Pessimistic (minor) | `~> 5.0` | >= 5.0.0, < 6.0.0 |

### Where Providers Live on Disk

```bash
# After terraform init, providers are stored in:
.terraform/
  providers/
    registry.terraform.io/
      hashicorp/
        aws/
          5.31.0/
            darwin_arm64/
              terraform-provider-aws_v5.31.0_x5   # <-- actual binary
        google/
          5.12.0/
            darwin_arm64/
              terraform-provider-google_v5.12.0_x5
```

---

## Component 3: State

The state file is Terraform's record of what it has created. It maps your configuration to real-world resource IDs.

### What State Contains

```json
{
  "version": 4,
  "terraform_version": "1.7.4",
  "serial": 3,
  "lineage": "a1b2c3d4-e5f6-7890-abcd-ef1234567890",
  "outputs": {
    "instance_ip": {
      "value": "54.123.45.67",
      "type": "string"
    }
  },
  "resources": [
    {
      "mode": "managed",
      "type": "aws_instance",
      "name": "web",
      "provider": "provider[\"registry.terraform.io/hashicorp/aws\"]",
      "instances": [
        {
          "attributes": {
            "id": "i-0abc123def456789",
            "ami": "ami-0c55b159cbfafe1f0",
            "instance_type": "t2.micro",
            "public_ip": "54.123.45.67",
            "tags": {
              "Name": "web-server"
            }
          }
        }
      ]
    }
  ]
}
```

### Why State Matters

| Purpose | Without State | With State |
|---------|-------------|-----------|
| **Know what exists** | Terraform would try to create everything every time | Terraform knows what already exists |
| **Track metadata** | No dependency ordering for destroy | Correct destroy order maintained |
| **Performance** | Must query every resource from the API | Only queries resources in state |
| **Drift detection** | Cannot detect manual changes | Compares state to reality on refresh |

### State Locking

When working in teams, two people running `terraform apply` simultaneously can corrupt state. Terraform uses **state locking**:

```hcl
# Remote backend with locking
terraform {
  backend "s3" {
    bucket         = "my-terraform-state"
    key            = "prod/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "terraform-locks"    # <-- locking table
    encrypt        = true
  }
}
```

```bash
# If someone else holds the lock:
# EXPECTED OUTPUT
Error: Error acquiring the state lock

  Error message: ConditionalCheckFailedException: The conditional request failed
  Lock Info:
    ID:        a1b2c3d4-e5f6-7890
    Path:      prod/terraform.tfstate
    Operation: OperationTypeApply
    Who:       rajesh@dev-machine
    Version:   1.7.4
    Created:   2024-01-15 10:30:00 UTC
```

### State Commands

```bash
# SYNTAX: List all resources in state
terraform state list

# EXPECTED OUTPUT
aws_vpc.main
aws_subnet.public
aws_instance.web
```

```bash
# SYNTAX: Show details of a specific resource
terraform state show aws_instance.web

# EXPECTED OUTPUT
# aws_instance.web:
resource "aws_instance" "web" {
    ami                          = "ami-0c55b159cbfafe1f0"
    instance_type                = "t2.micro"
    id                           = "i-0abc123def456789"
    public_ip                    = "54.123.45.67"
    subnet_id                    = "subnet-0123456789abcdef"
    tags                         = {
        "Name" = "web-server"
    }
}
```

```bash
# SYNTAX: Move a resource (rename in state)
terraform state mv aws_instance.web aws_instance.application

# FLAGS
# -dry-run    Preview the move without executing
# -lock=false Disable state locking (use with caution)

# EXPECTED OUTPUT
Move "aws_instance.web" to "aws_instance.application"
Successfully moved 1 object(s).
```

```bash
# SYNTAX: Remove a resource from state (does NOT destroy it)
terraform state rm aws_instance.web

# EXPECTED OUTPUT
Removed aws_instance.web
Successfully removed 1 resource instance(s).
```

```bash
# SYNTAX: Pull remote state to local file
terraform state pull > state_backup.json

# EXPECTED OUTPUT
# (JSON state content written to state_backup.json)
```

---

## Component 4: The Plan/Apply Cycle

This is the heart of how Terraform works. Every change follows a predictable cycle.

### The Full Lifecycle

```mermaid
flowchart TD
    A["Write .tf Configuration"] --> B["terraform init"]
    B --> C["terraform plan"]
    C --> D{"Review Plan Output"}
    D -->|Looks Good| E["terraform apply"]
    D -->|Issues Found| A
    E --> F{"Apply Successful?"}
    F -->|Yes| G["State Updated"]
    F -->|No| H["Error: Partial Apply"]
    H --> I["Fix Issue"]
    I --> C
    G --> J{"Need More Changes?"}
    J -->|Yes| A
    J -->|No| K["Infrastructure Ready"]
    K --> L{"Decommission?"}
    L -->|Yes| M["terraform destroy"]
    M --> N["All Resources Deleted"]
    L -->|No| O["Ongoing Operations"]

    style B fill:#4169E1,color:#fff
    style C fill:#FFD700,color:#000
    style E fill:#228B22,color:#fff
    style M fill:#DC143C,color:#fff
    style G fill:#228B22,color:#fff
```

### What Happens at Each Step

#### Step 1: `terraform init`

```bash
# SYNTAX
terraform init

# FLAGS
# -backend-config=FILE   Partial backend configuration
# -reconfigure           Reconfigure backend, ignoring saved config
# -migrate-state         Migrate state to new backend
# -upgrade               Upgrade provider plugins to latest within constraints
# -get=false             Skip module installation
# -input=false           Disable interactive input

# EXPECTED OUTPUT
Initializing the backend...

Initializing provider plugins...
- Finding hashicorp/aws versions matching "~> 5.0"...
- Installing hashicorp/aws v5.31.0...
- Installed hashicorp/aws v5.31.0 (signed by HashiCorp)

Terraform has created a lock file .terraform.lock.hcl to record the provider
selections it made above. Include this file in your version control repository
so that Terraform can guarantee to make the same selections by default when
you run "terraform init" in the future.

Terraform has been successfully initialized!
```

#### Step 2: `terraform plan`

```bash
# SYNTAX
terraform plan

# FLAGS
# -out=PLAN_FILE     Save plan to a binary file for later apply
# -var 'key=value'   Set a variable value
# -var-file=FILE     Load variable values from a file
# -target=RESOURCE   Only plan for a specific resource
# -refresh=false     Skip state refresh (faster but may be stale)
# -destroy           Create a destroy plan
# -detailed-exitcode Exit code 0=no changes, 1=error, 2=changes present

# EXPECTED OUTPUT
aws_vpc.main: Refreshing state... [id=vpc-0123456789abcdef]
aws_subnet.public: Refreshing state... [id=subnet-0123456789abcdef]

Terraform used the selected providers to generate the following execution plan.
Resource actions are indicated with the following symbols:
  + create
  ~ update in-place
  - destroy
  -/+ destroy and then create replacement

Terraform will perform the following actions:

  # aws_instance.web will be created
  + resource "aws_instance" "web" {
      + ami                          = "ami-0c55b159cbfafe1f0"
      + instance_type                = "t2.micro"
      + id                           = (known after apply)
      + public_ip                    = (known after apply)
    }

Plan: 1 to add, 0 to change, 0 to destroy.
```

#### Step 3: `terraform apply`

```bash
# SYNTAX
terraform apply

# FLAGS
# -auto-approve      Skip interactive approval
# -var 'key=value'   Set a variable value
# -var-file=FILE     Load variable values from a file
# -target=RESOURCE   Only apply a specific resource
# -parallelism=N     Limit concurrent operations (default: 10)
# PLAN_FILE          Apply a saved plan file

# EXPECTED OUTPUT
aws_instance.web: Creating...
aws_instance.web: Still creating... [10s elapsed]
aws_instance.web: Still creating... [20s elapsed]
aws_instance.web: Creation complete after 32s [id=i-0abc123def456789]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.

Outputs:

instance_ip = "54.123.45.67"
```

#### Step 4: `terraform destroy`

```bash
# SYNTAX
terraform destroy

# FLAGS
# -auto-approve      Skip interactive approval
# -target=RESOURCE   Only destroy a specific resource
# -var 'key=value'   Set a variable value

# EXPECTED OUTPUT
aws_instance.web: Destroying... [id=i-0abc123def456789]
aws_instance.web: Destruction complete after 45s
aws_subnet.public: Destroying... [id=subnet-0123456789abcdef]
aws_subnet.public: Destruction complete after 2s
aws_vpc.main: Destroying... [id=vpc-0123456789abcdef]
aws_vpc.main: Destruction complete after 1s

Destroy complete! Resources: 3 destroyed.
```

---

## The Lock File: `.terraform.lock.hcl`

When you run `terraform init`, Terraform creates a lock file that pins exact provider versions and their checksums:

```hcl
# This file is maintained automatically by "terraform init".
# Manual edits may be lost in future updates.

provider "registry.terraform.io/hashicorp/aws" {
  version     = "5.31.0"
  constraints = "~> 5.0"
  hashes = [
    "h1:abc123...",
    "zh:def456...",
    "zh:ghi789...",
  ]
}
```

**This file MUST be committed to version control.** It ensures that every team member and CI/CD pipeline uses the exact same provider versions.

---

## How Terraform Resolves Resource Changes

When you modify a configuration, Terraform determines one of four actions:

| Symbol | Action | When |
|--------|--------|------|
| `+` | **Create** | Resource exists in config but not in state |
| `-` | **Destroy** | Resource exists in state but not in config |
| `~` | **Update in-place** | Resource attribute changed, API supports in-place update |
| `-/+` | **Replace** | Resource attribute changed, requires destroy and recreate (e.g., changing AMI) |

```hcl
# Changing instance_type triggers UPDATE IN-PLACE (~)
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.small"  # was t2.micro --> update in-place
}

# Changing ami triggers REPLACEMENT (-/+)
resource "aws_instance" "web" {
  ami           = "ami-NEW-AMI-ID"  # new AMI --> must destroy and recreate
  instance_type = "t2.micro"
}
```

---

## Terraform Directory Structure

After running `terraform init`, your project looks like this:

```
my-project/
  main.tf                    # Primary configuration
  variables.tf               # Input variable declarations
  outputs.tf                 # Output value declarations
  providers.tf               # Provider configuration
  terraform.tfvars           # Variable values (may contain secrets - do NOT commit)
  .terraform/                # Downloaded providers and modules (do NOT commit)
    providers/
      registry.terraform.io/
        hashicorp/aws/...
    modules/
  .terraform.lock.hcl        # Provider version lock (DO commit)
  terraform.tfstate           # Local state (do NOT commit if using remote backend)
  terraform.tfstate.backup    # Previous state backup
```

### What to Commit and What to Ignore

```gitignore
# .gitignore for Terraform projects
.terraform/
*.tfstate
*.tfstate.backup
*.tfvars          # May contain secrets
crash.log
override.tf
override.tf.json
*_override.tf
*_override.tf.json
```

**Always commit:** `.tf` files, `.terraform.lock.hcl`
**Never commit:** `.terraform/` directory, `*.tfstate`, `*.tfvars` with secrets

---

## Key Takeaways

1. Terraform architecture consists of four main components: Core (the brain), Providers (the API bridges), State (the record), and the Plan/Apply cycle (the workflow).
2. Terraform Core parses HCL files, builds a dependency graph (DAG), computes a diff, and orchestrates provider API calls.
3. Providers are separate plugin binaries downloaded during `terraform init` from the Terraform Registry — they are not bundled with the Terraform CLI.
4. The state file maps your configuration to real-world resource IDs, enabling Terraform to know what exists, detect drift, and destroy resources in the correct order.
5. State locking (via DynamoDB for S3 backend, or built into Terraform Cloud) prevents concurrent modifications that could corrupt state.
6. The Plan/Apply cycle is a safety workflow: `init` downloads plugins, `plan` shows proposed changes, `apply` executes them, `destroy` tears them down.
7. The `.terraform.lock.hcl` file pins exact provider versions and must be committed to version control for reproducible builds.
8. Terraform determines four possible actions for each resource: create (+), destroy (-), update in-place (~), or replace (-/+).
9. The `terraform graph` command outputs a DOT-format dependency graph that can be visualized with Graphviz.
10. Never commit `.terraform/` directories, state files, or `.tfvars` files containing secrets to version control.
