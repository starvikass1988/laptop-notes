# File 01: What is Infrastructure as Code?

**Topic:** Infrastructure as Code (IaC) Concepts, Terraform vs Alternatives

**WHY THIS MATTERS:** Every modern organization manages infrastructure — servers, networks, databases, load balancers. Doing this manually through web consoles is slow, error-prone, and impossible to reproduce. Infrastructure as Code transforms your entire infrastructure into versioned, reviewable, testable code. Without IaC, you are one misconfigured security group away from a production outage — or worse, a data breach. Terraform is the most widely adopted IaC tool across clouds, and understanding why it exists is the foundation for everything that follows.

---

## Story: The Master Builder of Jaipur

In the 18th century, Maharaja Sawai Jai Singh II envisioned a new capital city — Jaipur. He did not simply gather laborers and say, "Start building." Instead, he worked with his chief architect Vidyadhar Bhattacharya to create detailed *blueprints* based on the principles of Vastu Shastra and the Shilpa Shastra. Every street width, every block dimension, every market placement was documented on paper before a single brick was laid.

Imagine if the Maharaja had instead walked through empty land pointing at spots saying, "Put a temple here, a market there." If he fell ill, no one would know the plan. If a flood destroyed a section, no one could rebuild it the same way. The blueprints were the "source of truth." Workers in different parts of the city could build simultaneously because they all referenced the same master document. If something was wrong, you changed the blueprint first, then adjusted the construction.

This is exactly what Infrastructure as Code does for cloud computing. Your Terraform files are the blueprints. AWS, Azure, and GCP are the land. The Terraform engine is your master builder who reads the blueprint and constructs exactly what is specified — no more, no less. And just like Jaipur's grid layout survives to this day because it was planned, your infrastructure survives team changes, scaling needs, and disaster recovery because it is codified.

---

## What is Infrastructure?

Before we talk about "as Code," let us define infrastructure in the cloud context:

| Layer | Examples |
|-------|----------|
| **Compute** | Virtual Machines (EC2, GCE), Containers (ECS, GKE), Serverless (Lambda) |
| **Networking** | VPCs, Subnets, Route Tables, Security Groups, Load Balancers |
| **Storage** | S3 Buckets, EBS Volumes, Cloud Storage, RDS Databases |
| **Identity** | IAM Users, Roles, Policies, Service Accounts |
| **DNS & CDN** | Route53, CloudFront, Cloud DNS |
| **Monitoring** | CloudWatch, Stackdriver, Alerts, Dashboards |

All of these were historically managed by clicking through web consoles or running ad-hoc CLI commands.

---

## The Problem with Manual Infrastructure

### The "ClickOps" Anti-Pattern

```
Developer: "Hey, can you set up a staging environment identical to production?"
Ops Engineer: "Sure, let me click through 47 AWS console screens for the next 3 hours."
Developer: "Is it exactly the same?"
Ops Engineer: "...mostly."
```

Problems with manual provisioning:

1. **No reproducibility** — You cannot guarantee two environments are identical
2. **No audit trail** — Who changed that security group last Tuesday at 2 AM?
3. **No collaboration** — You cannot code-review a series of mouse clicks
4. **No versioning** — You cannot roll back to "last Thursday's network config"
5. **Slow and error-prone** — Humans make mistakes, especially at 2 AM
6. **Knowledge silos** — Only Rajesh knows how production is configured. What if Rajesh leaves?

---

## What is Infrastructure as Code?

Infrastructure as Code (IaC) is the practice of managing and provisioning infrastructure through machine-readable definition files rather than manual processes.

### Core Principles of IaC

```mermaid
mindmap
  root((Infrastructure as Code))
    Declarative
      Describe WHAT not HOW
      Desired state model
      Idempotent operations
    Versioned
      Git-tracked
      Pull requests
      Blame and history
    Reproducible
      Same code = Same infra
      Dev/Staging/Prod parity
      Disaster recovery
    Automated
      CI/CD pipelines
      No manual steps
      Scheduled applies
    Tested
      Validation checks
      Plan before apply
      Policy as code
```

### Declarative vs Imperative

There are two fundamental approaches to IaC:

**Imperative (Procedural):** You write step-by-step instructions — "Create a VPC, then create a subnet, then attach an internet gateway..."

**Declarative:** You describe the desired end state — "I want a VPC with these subnets and an internet gateway." The tool figures out the steps.

```
# Imperative (like a recipe)
Step 1: Create VPC with CIDR 10.0.0.0/16
Step 2: Create Subnet in us-east-1a with CIDR 10.0.1.0/24
Step 3: Create Internet Gateway
Step 4: Attach Internet Gateway to VPC
Step 5: Create Route Table
Step 6: Add route 0.0.0.0/0 -> Internet Gateway
Step 7: Associate Route Table with Subnet
```

```hcl
# Declarative (like a blueprint) — Terraform HCL
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a"
}

resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}
```

---

## Timeline of IaC Evolution

```mermaid
timeline
    title Evolution of Infrastructure as Code
    section Manual Era
        1990s-2005 : Rack-and-stack servers
                   : Manual OS installs
                   : Shell scripts on floppy disks
    section Configuration Management
        2005-2010 : CFEngine gains traction
                  : Puppet released (2005)
                  : Chef released (2009)
    section Cloud + Automation
        2010-2014 : AWS CloudFormation (2011)
                  : Ansible released (2012)
                  : Docker released (2013)
                  : SaltStack matures
    section Modern IaC
        2014-2019 : Terraform released (2014)
                  : Terraform 0.12 — HCL2
                  : Pulumi released (2018)
    section Current Landscape
        2020-Present : Terraform 1.0 GA (2021)
                     : CDK for Terraform
                     : OpenTofu fork (2023)
                     : Terraform 1.6+ testing framework
```

---

## Terraform vs Alternatives — The Comparison Quadrant

```mermaid
quadrantChart
    title IaC Tools — Flexibility vs Ease of Use
    x-axis Low Flexibility --> High Flexibility
    y-axis Hard to Learn --> Easy to Learn
    quadrant-1 Powerful & Accessible
    quadrant-2 Easy but Limited
    quadrant-3 Hard & Limited
    quadrant-4 Powerful but Complex
    Terraform: [0.78, 0.72]
    Pulumi: [0.85, 0.55]
    CloudFormation: [0.45, 0.40]
    Ansible: [0.60, 0.75]
    Chef: [0.55, 0.30]
    Puppet: [0.50, 0.35]
    ARM Templates: [0.35, 0.25]
    CDK: [0.80, 0.50]
```

### Detailed Comparison

| Feature | Terraform | CloudFormation | Ansible | Pulumi |
|---------|-----------|---------------|---------|--------|
| **Language** | HCL (declarative) | JSON/YAML | YAML (procedural) | Python/TS/Go/C# |
| **Multi-cloud** | Yes (300+ providers) | AWS only | Yes (via modules) | Yes |
| **State Management** | State file (local/remote) | Managed by AWS | Stateless | State file (managed) |
| **Approach** | Declarative | Declarative | Imperative | Declarative |
| **Dry Run** | `terraform plan` | Change Sets | `--check` mode | `pulumi preview` |
| **Learning Curve** | Moderate | Moderate | Low | Varies by language |
| **Community** | Massive | AWS-focused | Massive | Growing |
| **Pricing** | Open source + paid | Free (AWS) | Open source + paid | Open source + paid |
| **Maturity** | Very mature | Very mature | Very mature | Maturing |

### When to Use What

- **Terraform** — Multi-cloud, large teams, complex infrastructure, need for plan/review workflow
- **CloudFormation** — AWS-only shops, deep AWS integration needed, already invested in AWS tooling
- **Ansible** — Configuration management (installing software, managing files), ad-hoc tasks, no state needed
- **Pulumi** — Teams that prefer general-purpose languages over DSLs, complex logic in infra code

---

## Why Terraform Wins for Most Use Cases

### 1. Multi-Cloud by Design

```hcl
# One tool, three clouds
provider "aws" {
  region = "us-east-1"
}

provider "google" {
  project = "my-project"
  region  = "us-central1"
}

provider "azurerm" {
  features {}
}
```

### 2. The Plan Step is a Superpower

Before making any change, Terraform shows you exactly what will happen:

```
$ terraform plan

Terraform will perform the following actions:

  # aws_instance.web will be created
  + resource "aws_instance" "web" {
      + ami                          = "ami-0c55b159cbfafe1f0"
      + instance_type                = "t2.micro"
      + associate_public_ip_address  = true
      + tags = {
          + "Name" = "web-server"
        }
    }

Plan: 1 to add, 0 to change, 0 to destroy.
```

### 3. Massive Provider Ecosystem

Terraform has providers for virtually every service:

- **Cloud:** AWS, GCP, Azure, DigitalOcean, Oracle Cloud, Alibaba Cloud
- **SaaS:** GitHub, Datadog, PagerDuty, Cloudflare, Okta
- **Databases:** MongoDB Atlas, MySQL, PostgreSQL
- **Networking:** Palo Alto, F5, Cisco
- **Kubernetes:** Helm, kubectl resources
- **Custom:** Write your own provider in Go

### 4. State Tracks Reality

Terraform maintains a state file that maps your configuration to real-world resources. This enables:

- Detecting drift (someone changed something manually)
- Efficient updates (only change what is different)
- Dependency tracking (delete in the right order)
- Resource import (adopt existing infrastructure)

---

## Key IaC Terminology

| Term | Definition | Example |
|------|-----------|---------|
| **Provider** | Plugin that knows how to talk to a specific API | `aws`, `google`, `azurerm` |
| **Resource** | A single infrastructure object | `aws_instance`, `aws_s3_bucket` |
| **Data Source** | Read-only query for existing infrastructure | `data.aws_ami.latest` |
| **State** | Mapping of config to real infrastructure | `terraform.tfstate` |
| **Module** | Reusable package of Terraform configuration | `module "vpc" { ... }` |
| **Plan** | Preview of changes Terraform will make | `terraform plan` output |
| **Apply** | Execute the planned changes | `terraform apply` |
| **HCL** | HashiCorp Configuration Language | `.tf` files |
| **Backend** | Where state is stored | Local, S3, Terraform Cloud |
| **Workspace** | Isolated state environments | `dev`, `staging`, `prod` |

---

## How Terraform Compares to Configuration Management

It is important to understand that Terraform and tools like Ansible solve different problems:

```mermaid
graph LR
    subgraph "Provisioning (Terraform)"
        A[Create VM] --> B[Create Network]
        B --> C[Create Database]
        C --> D[Create Load Balancer]
    end

    subgraph "Configuration (Ansible)"
        E[Install Nginx] --> F[Copy Config Files]
        F --> G[Start Services]
        G --> H[Set Permissions]
    end

    D -->|"VM exists"| E

    style A fill:#7B68EE,color:#fff
    style B fill:#7B68EE,color:#fff
    style C fill:#7B68EE,color:#fff
    style D fill:#7B68EE,color:#fff
    style E fill:#FF8C00,color:#fff
    style F fill:#FF8C00,color:#fff
    style G fill:#FF8C00,color:#fff
    style H fill:#FF8C00,color:#fff
```

**Terraform:** "Create a VM with 4 CPUs and 16 GB RAM in us-east-1."
**Ansible:** "On that VM, install Nginx, copy my config, and start the service."

They are complementary, not competing.

---

## The IaC Workflow in a Team

```
1. Developer writes .tf files
2. Commits to Git branch
3. Opens Pull Request
4. CI pipeline runs `terraform plan`
5. Team reviews the plan output
6. PR is approved and merged
7. CD pipeline runs `terraform apply`
8. Infrastructure is updated
9. State file is updated in remote backend
```

This is identical to how software teams already work — and that is the entire point of IaC.

---

## Common Misconceptions

### "IaC means I never touch the console"

Not true. The console is still valuable for:
- Debugging and investigation
- Learning how services work
- Viewing dashboards and metrics
- One-time emergency fixes (which you then codify)

### "Terraform replaces my cloud knowledge"

Absolutely not. Terraform is a tool for expressing your cloud knowledge as code. You still need to understand VPCs, subnets, IAM, and every service you provision. Terraform just makes it repeatable.

### "IaC is only for large organizations"

Even a solo developer benefits from IaC. When you tear down your dev environment on Friday and rebuild it Monday, you will be grateful everything is in code.

---

## Terraform Editions

| Edition | Who It's For | Key Features |
|---------|-------------|--------------|
| **Terraform CLI** (Open Source) | Individuals, small teams | Core engine, all providers, local/remote state |
| **Terraform Cloud** (Free Tier) | Small teams | Remote state, remote plan/apply, up to 500 resources |
| **Terraform Cloud** (Paid) | Organizations | SSO, Sentinel policies, audit logging, private registry |
| **Terraform Enterprise** | Large enterprises | Self-hosted, air-gapped, custom agents |

For this course, we use Terraform CLI exclusively. Everything you learn applies to all editions.

---

## Installing Terraform — Quick Reference

### macOS (Homebrew)

```bash
# SYNTAX
brew tap hashicorp/tap
brew install hashicorp/tap/terraform

# EXPECTED OUTPUT
==> Fetching hashicorp/tap/terraform
==> Downloading https://releases.hashicorp.com/terraform/1.7.4/terraform_1.7.4_darwin_arm64.zip
==> Installing terraform from hashicorp/tap
🍺  /opt/homebrew/bin/terraform
```

### Linux (Ubuntu/Debian)

```bash
# SYNTAX
wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install terraform

# EXPECTED OUTPUT
Reading package lists... Done
Setting up terraform (1.7.4-1) ...
```

### Verify Installation

```bash
# SYNTAX
terraform version

# EXPECTED OUTPUT
Terraform v1.7.4
on darwin_arm64
```

```bash
# SYNTAX
terraform -help

# FLAGS (commonly used)
# -help            Show help for any command
# -version         Show version
# -chdir=DIR       Switch to DIR before running the command

# EXPECTED OUTPUT
Usage: terraform [global options] <subcommand> [args]

The available commands for execution are listed below.
The most common, useful commands are shown first, followed by
less common or more advanced commands.

Main commands:
  init          Prepare your working directory for other commands
  validate      Check whether the configuration is valid
  plan          Show changes required by the current configuration
  apply         Create or update infrastructure
  destroy       Destroy previously-created infrastructure
...
```

---

## Key Takeaways

1. Infrastructure as Code (IaC) means managing infrastructure through machine-readable definition files instead of manual console clicks or ad-hoc scripts.
2. The "ClickOps" approach leads to unreproducible environments, knowledge silos, no audit trail, and slow disaster recovery.
3. Terraform uses a declarative approach — you describe WHAT you want, and Terraform figures out HOW to create it.
4. Terraform is multi-cloud by design, supporting 300+ providers including AWS, GCP, Azure, and hundreds of SaaS services.
5. The `terraform plan` command is a critical safety net that shows you exactly what changes will occur before anything is modified.
6. Terraform maintains a state file that maps your configuration to real infrastructure, enabling drift detection and efficient updates.
7. Terraform (provisioning) and Ansible (configuration management) solve different problems and are complementary tools.
8. IaC enables teams to use software engineering best practices — version control, code review, CI/CD — for infrastructure management.
9. Even solo developers benefit from IaC for reproducibility and disaster recovery.
10. The IaC landscape evolved from manual provisioning (1990s) through configuration management (Puppet, Chef) to modern declarative tools (Terraform, Pulumi).
