# Terraform Cloud and HCP (HashiCorp Cloud Platform)

## Topic: Remote runs, VCS integration, private registry, Sentinel policies, and cost estimation

---

## WHY THIS MATTERS

Running Terraform on your laptop works for learning and small projects. But in a team of five, ten, or fifty engineers — all making infrastructure changes — local execution breaks down fast.

Who ran the last apply? Where is the state stored? Did someone forget to pull the latest changes before applying? Did the intern accidentally run `terraform destroy` on production?

Terraform Cloud solves these problems by centralizing execution, state management, policy enforcement, and team collaboration. It is the difference between a shared Google Doc and everyone emailing Word files back and forth.

Whether you use Terraform Cloud (SaaS), Terraform Enterprise (self-hosted), or HCP Terraform (the rebranded name), the concepts are the same. Understanding them is essential for any team that takes infrastructure seriously.

---

## The Story: The Co-Working Space

You have been running your startup from home. Your desk is your state file. Your living room is your execution environment. It works, until your team grows.

Then you rent a **co-working space**. Suddenly you have:

- **A shared address** — Everyone knows where the office is (centralized state)
- **Meeting rooms** — Changes are discussed before they happen (plan reviews)
- **A receptionist** — Visitors are checked before entering (Sentinel policies)
- **A mail room** — All packages go through one place (VCS integration)
- **Usage tracking** — You know how much each team spends on facilities (cost estimation)
- **Access cards** — Not everyone can enter every room (RBAC)

The co-working space does not change what your startup does. It changes how your team works together. That is Terraform Cloud — it does not change what Terraform does, it changes how your team uses Terraform together.

---

## Terraform Cloud Architecture

```mermaid
graph TB
    subgraph Developers["Development Team"]
        D1["Developer 1<br>git push"]
        D2["Developer 2<br>git push"]
        D3["Developer 3<br>git push"]
    end

    subgraph VCS["Version Control (GitHub/GitLab)"]
        Repo["Infrastructure<br>Repository"]
    end

    subgraph TFC["Terraform Cloud"]
        Webhook["Webhook<br>Listener"]
        Queue["Run Queue"]

        subgraph Workspace["Workspace"]
            Plan["Plan Phase"]
            Sentinel["Sentinel<br>Policy Check"]
            Cost["Cost<br>Estimation"]
            Apply["Apply Phase"]
            State["State<br>Storage"]
        end

        Registry["Private<br>Module Registry"]
    end

    subgraph Cloud["Cloud Providers"]
        AWS["AWS"]
        GCP["GCP"]
        Azure["Azure"]
    end

    D1 --> Repo
    D2 --> Repo
    D3 --> Repo
    Repo -->|"webhook"| Webhook
    Webhook --> Queue
    Queue --> Plan
    Plan --> Sentinel
    Sentinel -->|"pass"| Cost
    Cost --> Apply
    Apply --> State
    Apply --> Cloud

    Registry -.->|"modules"| Plan

    style TFC fill:#7b42bc,stroke:#232f3e,color:#fff
    style Sentinel fill:#d13212,stroke:#232f3e,color:#fff
    style Cost fill:#ff9900,stroke:#232f3e,color:#fff
    style State fill:#1b660f,stroke:#232f3e,color:#fff
```

---

## Core Concepts

### Organizations and Workspaces

```mermaid
graph TB
    subgraph Org["Organization: mycompany"]
        subgraph Team1["Team: Platform"]
            W1["Workspace:<br>networking-prod"]
            W2["Workspace:<br>networking-staging"]
        end

        subgraph Team2["Team: Application"]
            W3["Workspace:<br>app-prod"]
            W4["Workspace:<br>app-staging"]
        end

        subgraph Team3["Team: Data"]
            W5["Workspace:<br>database-prod"]
            W6["Workspace:<br>database-staging"]
        end

        VS["Variable Sets<br>(shared across workspaces)"]
        PM["Policy Sets<br>(enforced across workspaces)"]
    end

    VS -.-> W1
    VS -.-> W3
    VS -.-> W5
    PM -.-> W1
    PM -.-> W3
    PM -.-> W5

    style Org fill:#232f3e,stroke:#ff9900,color:#fff
    style Team1 fill:#3b48cc,stroke:#fff,color:#fff
    style Team2 fill:#1b660f,stroke:#fff,color:#fff
    style Team3 fill:#7b42bc,stroke:#fff,color:#fff
```

### Key Terminology

| Concept | Description |
|---------|-------------|
| **Organization** | Top-level container. Usually one per company. |
| **Workspace** | A single Terraform configuration + its state. Maps to one environment of one project. |
| **Team** | A group of users with specific permissions on workspaces. |
| **Run** | A single plan + apply cycle. Tracked, auditable, and reviewable. |
| **Variable Set** | Shared variables (e.g., AWS credentials) applied across multiple workspaces. |
| **Policy Set** | Sentinel or OPA policies enforced across workspaces. |
| **Private Registry** | Internal module and provider registry for your organization. |

---

## Remote Runs: How They Work

### The Workflow

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant VCS as GitHub
    participant TFC as Terraform Cloud
    participant Cloud as AWS

    Dev->>VCS: git push (PR)
    VCS->>TFC: Webhook trigger

    Note over TFC: Speculative Plan<br>(no apply, just preview)
    TFC->>TFC: Download code
    TFC->>TFC: terraform plan
    TFC->>VCS: Post plan output as PR comment

    Dev->>VCS: Merge PR
    VCS->>TFC: Webhook trigger

    Note over TFC: Full Run
    TFC->>TFC: terraform plan
    TFC->>TFC: Sentinel policy check
    TFC->>TFC: Cost estimation
    TFC-->>Dev: Notification: "Plan ready for review"

    Dev->>TFC: Approve apply
    TFC->>Cloud: terraform apply
    TFC->>TFC: Store new state
    TFC-->>Dev: Notification: "Apply complete"
```

### Run Modes

| Mode | Trigger | Applies? | Use Case |
|------|---------|----------|----------|
| **Plan only** | Manual or API | No | Review what would change |
| **Plan and apply** | Manual, VCS, or API | Yes (after approval) | Standard deployment |
| **Speculative plan** | Pull request | No | PR review |
| **Destroy** | Manual or API | Yes (destroys resources) | Teardown |
| **Refresh only** | Manual or API | No (updates state only) | Drift detection |

### Configuring Remote Backend

```hcl
terraform {
  cloud {
    organization = "mycompany"

    workspaces {
      name = "networking-prod"
    }
  }
}
```

Or using the older `remote` backend syntax:

```hcl
terraform {
  backend "remote" {
    hostname     = "app.terraform.io"
    organization = "mycompany"

    workspaces {
      name = "networking-prod"
    }
  }
}
```

### Tag-Based Workspace Selection

```hcl
terraform {
  cloud {
    organization = "mycompany"

    workspaces {
      tags = ["networking", "prod"]
    }
  }
}

# Then select workspace:
# terraform workspace select networking-prod-us-east-1
```

---

## VCS Integration

### Supported Providers

- GitHub (github.com and GitHub Enterprise)
- GitLab (gitlab.com and self-managed)
- Bitbucket Cloud and Bitbucket Server
- Azure DevOps

### VCS-Driven Workflow

```mermaid
graph LR
    subgraph "VCS-Driven Workflow"
        A["Push to branch"] --> B["PR opened"]
        B --> C["Speculative plan<br>posted to PR"]
        C --> D["Team reviews<br>code + plan"]
        D --> E["PR merged"]
        E --> F["Full run<br>triggered"]
        F --> G["Auto-apply or<br>manual confirm"]
    end

    style A fill:#232f3e,stroke:#ff9900,color:#fff
    style C fill:#ff9900,stroke:#232f3e,color:#fff
    style F fill:#1b660f,stroke:#232f3e,color:#fff
    style G fill:#7b42bc,stroke:#232f3e,color:#fff
```

### Configuration

In the Terraform Cloud workspace settings:

1. **VCS Connection**: Link to your GitHub/GitLab repository
2. **Working Directory**: Set if Terraform files are in a subdirectory (e.g., `environments/prod/`)
3. **VCS Branch**: Which branch triggers runs (usually `main`)
4. **Automatic Apply**: Whether to auto-apply after successful plan (not recommended for prod)
5. **Trigger Patterns**: File path patterns that trigger a run when changed

### Run Triggers

```mermaid
graph LR
    subgraph "Run Triggers (Cross-Workspace)"
        Net["networking workspace<br>Apply succeeds"] -->|"triggers"| App["app workspace<br>Plan starts"]
        Net -->|"triggers"| DB["database workspace<br>Plan starts"]
    end

    style Net fill:#3b48cc,stroke:#232f3e,color:#fff
    style App fill:#1b660f,stroke:#232f3e,color:#fff
    style DB fill:#7b42bc,stroke:#232f3e,color:#fff
```

When the networking workspace applies successfully, it can automatically trigger runs in dependent workspaces. This ensures changes cascade correctly.

---

## Private Module Registry

### Why a Private Registry?

Your organization writes custom modules for its specific needs: a "compliant VPC" module that includes all required tags, logging, and security controls. You want every team to use this module, not write their own.

### Publishing a Module

```
# Repository naming convention:
terraform-<PROVIDER>-<NAME>

# Examples:
terraform-aws-compliant-vpc
terraform-aws-secure-rds
terraform-google-standard-gke
```

### Using a Private Module

```hcl
module "vpc" {
  source  = "app.terraform.io/mycompany/compliant-vpc/aws"
  version = "~> 2.0"

  environment = "prod"
  vpc_cidr    = "10.0.0.0/16"
}
```

### Module Registry Workflow

```mermaid
graph TB
    subgraph "Module Development"
        Dev["Module Developer"]
        Repo["GitHub Repo<br>terraform-aws-compliant-vpc"]
        Tag["Git Tag v2.1.0"]
    end

    subgraph "Terraform Cloud"
        Registry["Private Registry"]
        Version["Version 2.1.0<br>published"]
    end

    subgraph "Module Consumers"
        WS1["Workspace: app-prod<br>source = 'app.terraform.io/...'<br>version = '~> 2.0'"]
        WS2["Workspace: data-prod"]
        WS3["Workspace: api-staging"]
    end

    Dev --> Repo
    Repo --> Tag
    Tag -->|"auto-publish"| Registry
    Registry --> Version
    Version -.-> WS1
    Version -.-> WS2
    Version -.-> WS3

    style Registry fill:#7b42bc,stroke:#232f3e,color:#fff
    style Version fill:#1b660f,stroke:#232f3e,color:#fff
```

### No-Code Modules

Terraform Cloud supports "no-code" modules: workspace templates that non-Terraform users can deploy through a UI. Platform teams create the module; application teams click a button to get infrastructure.

---

## Sentinel: Policy as Code

### What is Sentinel?

Sentinel is HashiCorp's policy-as-code framework. It lets you define rules that every Terraform run must pass before an apply is allowed.

Think of it as a bouncer at the door of your infrastructure: "No t-shirts allowed" becomes "No unencrypted S3 buckets allowed."

### Sentinel Policy Enforcement Flow

```mermaid
graph LR
    A["terraform plan"] --> B{"Sentinel<br>Policy Check"}
    B -->|"All policies pass"| C["Cost Estimation"]
    C --> D["terraform apply"]
    B -->|"Advisory failure"| E["Warning shown<br>Apply continues"]
    B -->|"Soft mandatory fail"| F["Override required<br>by admin"]
    B -->|"Hard mandatory fail"| G["Apply blocked<br>No override"]

    style B fill:#d13212,stroke:#232f3e,color:#fff
    style D fill:#1b660f,stroke:#232f3e,color:#fff
    style E fill:#ff9900,stroke:#232f3e,color:#fff
    style F fill:#ff9900,stroke:#232f3e,color:#fff
    style G fill:#d13212,stroke:#232f3e,color:#fff
```

### Enforcement Levels

| Level | Behavior | Use Case |
|-------|----------|----------|
| **Advisory** | Warns but allows apply | "Please add cost center tags" |
| **Soft Mandatory** | Blocks unless an admin overrides | "Instances should be < m5.xlarge" |
| **Hard Mandatory** | Blocks with no override possible | "S3 buckets MUST have encryption" |

### Example Sentinel Policies

#### Require Tags on All Resources

```python
# require-tags.sentinel

import "tfplan/v2" as tfplan

required_tags = ["Environment", "ManagedBy", "CostCenter"]

main = rule {
  all tfplan.resource_changes as _, rc {
    rc.mode is "managed" and
    rc.change.after.tags is not null and
    all required_tags as tag {
      tag in rc.change.after.tags
    }
  }
}
```

#### Restrict Instance Types

```python
# restrict-instance-types.sentinel

import "tfplan/v2" as tfplan

allowed_types = [
  "t3.micro", "t3.small", "t3.medium",
  "t3.large", "t3.xlarge",
  "m5.large", "m5.xlarge",
]

main = rule {
  all tfplan.resource_changes as _, rc {
    rc.type is "aws_instance" implies
      rc.change.after.instance_type in allowed_types
  }
}
```

#### Enforce S3 Encryption

```python
# enforce-s3-encryption.sentinel

import "tfplan/v2" as tfplan

main = rule {
  all tfplan.resource_changes as _, rc {
    rc.type is "aws_s3_bucket" implies
      has_encryption(rc)
  }
}

has_encryption = func(rc) {
  server_side_encryption = rc.change.after.server_side_encryption_configuration
  return server_side_encryption is not null and
         length(server_side_encryption) > 0
}
```

### Sentinel Policy Sets

Policy sets are applied to workspaces:

```json
{
  "name": "production-policies",
  "description": "Policies enforced on all production workspaces",
  "enforcement_level": "hard-mandatory",
  "workspaces": {
    "tags": ["prod"]
  },
  "policies": [
    { "path": "require-tags.sentinel" },
    { "path": "restrict-instance-types.sentinel" },
    { "path": "enforce-s3-encryption.sentinel" }
  ]
}
```

### OPA (Open Policy Agent) Alternative

Terraform Cloud also supports OPA policies as an alternative to Sentinel:

```rego
# restrict-instance-types.rego
package terraform

deny[msg] {
  rc := input.resource_changes[_]
  rc.type == "aws_instance"
  not rc.change.after.instance_type in allowed_types
  msg := sprintf("Instance type %s is not allowed", [rc.change.after.instance_type])
}

allowed_types := {"t3.micro", "t3.small", "t3.medium", "t3.large"}
```

---

## Cost Estimation

### How It Works

Terraform Cloud estimates the monthly cost of resources in your plan:

```
Cost Estimation:

  Resources: 5 of 12 estimated
  Monthly cost will increase by $156.42

    + $0.00/mo   aws_security_group.web
    + $8.47/mo   aws_instance.app (t3.micro)
    + $115.00/mo aws_db_instance.main (db.t3.small)
    + $32.95/mo  aws_nat_gateway.main
    + $0.00/mo   aws_subnet.public["public-1"]

  Overall monthly cost: $156.42 → $312.84
  Change: +$156.42
```

### Cost Estimation in the Pipeline

```mermaid
graph LR
    Plan["Plan"] --> Cost["Cost Estimation"]
    Cost --> PolicyCost{"Cost Policy<br>Check"}
    PolicyCost -->|"Under budget"| Apply["Apply"]
    PolicyCost -->|"Over budget"| Block["Blocked:<br>Requires approval"]

    style Cost fill:#ff9900,stroke:#232f3e,color:#fff
    style PolicyCost fill:#d13212,stroke:#232f3e,color:#fff
```

### Cost Policy Example (Sentinel)

```python
# cost-limit.sentinel
import "tfrun"

max_monthly_increase = 500  # dollars

main = rule {
  tfrun.cost_estimate.delta_monthly_cost <= max_monthly_increase
}
```

---

## Variable Management

### Variable Types in Terraform Cloud

| Type | Stored As | Use Case |
|------|-----------|----------|
| **Terraform Variables** | `TF_VAR_*` | Input variables for your configuration |
| **Environment Variables** | Standard env vars | Provider credentials, CLI config |

### Sensitive Variables

```
Variable: aws_secret_access_key
Value: ********** (write-only)
Category: Environment
Sensitive: Yes
```

Sensitive variables are:
- Write-only (cannot be read back)
- Encrypted at rest
- Never shown in plan output
- Available to runs as environment variables

### Variable Sets (Shared Variables)

```mermaid
graph TB
    VS["Variable Set:<br>AWS Credentials"]
    VS --> W1["networking-prod"]
    VS --> W2["app-prod"]
    VS --> W3["database-prod"]

    VS2["Variable Set:<br>Common Tags"]
    VS2 --> W1
    VS2 --> W2
    VS2 --> W3
    VS2 --> W4["app-staging"]

    style VS fill:#ff9900,stroke:#232f3e,color:#fff
    style VS2 fill:#7b42bc,stroke:#232f3e,color:#fff
```

---

## Team and Access Management

### Permission Levels

| Permission | Description |
|------------|-------------|
| **Read** | View workspace, state, and run output |
| **Plan** | Queue plans (no apply) |
| **Write** | Queue plans and apply |
| **Admin** | Full workspace management (variables, settings, team access) |

### Example Team Structure

```mermaid
graph TB
    subgraph "Organization: acme-corp"
        subgraph "Owners"
            O["CTO, VP Engineering"]
        end

        subgraph "Team: Platform"
            P1["Platform Eng 1"]
            P2["Platform Eng 2"]
        end

        subgraph "Team: Backend"
            B1["Backend Dev 1"]
            B2["Backend Dev 2"]
        end

        subgraph "Workspaces"
            WN["networking-prod<br>Platform: Admin<br>Backend: Read"]
            WA["app-prod<br>Platform: Admin<br>Backend: Write"]
            WD["app-dev<br>Platform: Admin<br>Backend: Admin"]
        end
    end

    style O fill:#d13212,stroke:#232f3e,color:#fff
    style WN fill:#3b48cc,stroke:#232f3e,color:#fff
    style WA fill:#1b660f,stroke:#232f3e,color:#fff
    style WD fill:#ff9900,stroke:#232f3e,color:#fff
```

---

## Terraform Cloud Tiers

| Feature | Free | Team & Governance | Business | Enterprise |
|---------|------|-------------------|----------|------------|
| Remote state | Yes | Yes | Yes | Yes |
| Remote runs | Yes | Yes | Yes | Yes |
| VCS integration | Yes | Yes | Yes | Yes |
| Team management | No | Yes | Yes | Yes |
| Sentinel policies | No | Yes | Yes | Yes |
| Cost estimation | No | Yes | Yes | Yes |
| SSO / SAML | No | No | Yes | Yes |
| Audit logging | No | No | Yes | Yes |
| Self-hosted agents | No | No | Yes | Yes |
| Private networking | No | No | No | Yes |
| Users | Up to 5 | Paid per user | Paid per user | Custom |

---

## CLI-Driven Workflow

You can still use the CLI while leveraging Terraform Cloud for state and runs:

```bash
# Login to Terraform Cloud
terraform login

# Initialize with cloud backend
terraform init

# Plan (runs remotely, output streamed to your terminal)
terraform plan

# Apply (runs remotely)
terraform apply

# State operations (against remote state)
terraform state list
terraform output
```

### Local Plan, Remote Apply

```hcl
terraform {
  cloud {
    organization = "mycompany"
    workspaces {
      name = "app-dev"
    }
  }
}
```

```bash
# Plan locally (useful for quick iterations)
terraform plan -target=aws_instance.app

# Apply remotely (with all safety checks)
terraform apply
```

---

## API-Driven Workflow

For CI/CD pipelines that need full control:

```bash
# Create a run via API
curl -s \
  --header "Authorization: Bearer $TFC_TOKEN" \
  --header "Content-Type: application/vnd.api+json" \
  --request POST \
  --data '{
    "data": {
      "attributes": {
        "message": "Triggered from CI/CD",
        "auto-apply": false
      },
      "type": "runs",
      "relationships": {
        "workspace": {
          "data": {
            "type": "workspaces",
            "id": "ws-abc123"
          }
        }
      }
    }
  }' \
  https://app.terraform.io/api/v2/runs
```

---

## Quick Reference: Key Terraform Cloud Commands

| Command | Description |
|---------|-------------|
| `terraform login` | Authenticate with Terraform Cloud |
| `terraform logout` | Remove stored credentials |
| `terraform init` | Initialize with cloud backend |
| `terraform plan` | Run plan remotely (streamed to terminal) |
| `terraform apply` | Run apply remotely |

---

## Key Takeaways

1. **Terraform Cloud centralizes execution and state** — No more "who has the latest state?" or "who ran the last apply?" Every run is tracked, auditable, and visible to the team.

2. **VCS integration creates a GitOps workflow** — Push code, get a speculative plan on your PR, merge to main, get a full run. Infrastructure changes follow the same review process as application code.

3. **Sentinel provides guardrails, not gates** — Policy as code prevents mistakes (unencrypted buckets, oversized instances) without slowing down teams. Advisory policies educate; hard-mandatory policies protect.

4. **Cost estimation prevents surprise bills** — Seeing "$500/month increase" before you apply is infinitely better than seeing it on your next AWS bill.

5. **The private registry standardizes module usage** — Platform teams publish blessed modules; application teams consume them. Everyone gets consistent, compliant infrastructure.

6. **Variable sets reduce credential sprawl** — AWS credentials configured once, applied to many workspaces. No more "add the secret key to every workspace."

7. **Start free, scale as needed** — Terraform Cloud's free tier includes remote state and runs for up to 5 users. That is enough for most small teams.

---

## What Comes Next

In the next lesson, we put all of this into practice with a **LAB: Workspaces and Remote Runs** — creating dev/staging/prod workspaces and deploying different-sized infrastructure to each.
