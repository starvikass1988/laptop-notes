# Lesson 38: Cost Estimation and Policy as Code

## Topic
Integrating Infracost for cost estimation, enforcing policies with HashiCorp Sentinel and Open Policy Agent (OPA), and implementing tagging policies — all within the CI/CD pipeline.

---

## WHY THIS MATTERS

Infrastructure is free to create but expensive to run. A single `terraform apply` can provision resources that cost thousands of dollars per month. Without cost visibility in the development workflow, engineers discover the bill weeks later — after the damage is done. Policy as code adds guardrails: mandatory tags, forbidden instance types, required encryption, and spending limits. Together, cost estimation and policy enforcement transform Terraform from "deploy anything" to "deploy responsibly."

---

## Story: The Household Budget

Every Indian household knows the monthly budget ritual. Amma (mother) sits down with the family's income and allocates: rent, groceries, school fees, savings, and a small discretionary fund. Before any large purchase — a new TV, a family trip — the question is always: "Does this fit the budget?"

Infracost is Amma's budget calculator. Before `terraform apply` runs, it estimates the monthly cost of the proposed changes and posts it as a PR comment. "This change adds Rs. 15,000/month to the cloud bill."

Sentinel and OPA are the household rules. "No single item over Rs. 50,000 without family discussion" becomes "No EC2 instance larger than t3.xlarge without manager approval." "Always save 20% of income" becomes "All resources must have cost-center and team tags."

Just as a well-managed household avoids surprise expenses, a well-managed cloud avoids surprise bills.

---

## Cost Estimation and Policy in CI/CD

```mermaid
graph TB
    subgraph "Pull Request Pipeline"
        A[Developer pushes code] --> B[terraform plan]
        B --> C[Infracost estimate]
        C --> D{Cost within budget?}
        D -->|Yes| E[Policy checks<br/>Sentinel/OPA]
        D -->|No| F[Flag for finance review]
        E --> G{Policies pass?}
        G -->|Yes| H[Approved for merge]
        G -->|No| I[Block merge<br/>Show violations]
        F --> J[Requires manual approval]
    end

    subgraph "PR Comments"
        C -.-> K["Cost: +$150/month<br/>Breakdown by resource"]
        I -.-> L["FAIL: Missing tags<br/>FAIL: Instance too large"]
    end

    style D fill:#FFC107,stroke:#333
    style G fill:#FF9800,stroke:#333
    style H fill:#4CAF50,stroke:#333,color:#fff
    style I fill:#F44336,stroke:#333,color:#fff
```

## Policy Enforcement Architecture

```mermaid
graph LR
    subgraph "Code"
        TF[Terraform Config]
        PLAN[terraform plan JSON]
    end

    subgraph "Cost"
        IC[Infracost]
        ICO[Cost Estimate JSON]
    end

    subgraph "Policy Engines"
        SEN[Sentinel]
        OPA[Open Policy Agent]
    end

    subgraph "Decisions"
        PASS[Allow Apply]
        FAIL[Block Apply]
    end

    TF --> PLAN
    PLAN --> IC
    IC --> ICO

    PLAN --> SEN
    PLAN --> OPA
    ICO --> SEN
    ICO --> OPA

    SEN --> PASS
    SEN --> FAIL
    OPA --> PASS
    OPA --> FAIL
```

---

## Part 1: Infracost

### Installation

```bash
# macOS
brew install infracost

# Linux
curl -fsSL https://raw.githubusercontent.com/infracost/infracost/master/scripts/install.sh | sh

# Verify
infracost --version

# Register for free API key
infracost auth login
```

### Basic Usage

```bash
# Generate cost estimate from Terraform directory
infracost breakdown --path .

# Generate from a plan file
terraform plan -out=tfplan.binary
terraform show -json tfplan.binary > tfplan.json
infracost breakdown --path tfplan.json

# Compare costs between current and proposed changes
infracost diff --path .
```

### Sample Output

```
Project: my-infrastructure

 Name                                     Monthly Qty  Unit         Monthly Cost

 aws_instance.web
 ├─ Instance usage (Linux/UNIX, on-demand, t3.large)
 │                                                730  hours              $60.74
 ├─ root_block_device
 │  └─ Storage (general purpose SSD, gp3)          30  GB                  $2.40
 └─ ebs_block_device[0]
    └─ Storage (general purpose SSD, gp3)         100  GB                  $8.00

 aws_db_instance.main
 ├─ Database instance (on-demand, db.t3.medium)
 │                                                730  hours              $49.93
 └─ Storage (general purpose SSD, gp3)             50  GB                  $5.75

 aws_s3_bucket.data
 └─ Standard
    ├─ Storage                                    100  GB                  $2.30
    ├─ PUT, COPY, POST, LIST requests              10  1k requests         $0.05
    └─ GET, SELECT requests                       100  1k requests         $0.04

 OVERALL TOTAL                                                          $129.21

──────────────────────────────────
 14 cloud resources were detected:
 ∙ 3 were estimated
 ∙ 11 were free (vpc, subnets, security groups, etc.)
```

### Infracost in GitHub Actions

```yaml
# .github/workflows/infracost.yml

name: "Infracost"

on:
  pull_request:
    branches: [main]
    paths: ['**.tf']

permissions:
  contents: read
  pull-requests: write

jobs:
  infracost:
    name: "Cost Estimate"
    runs-on: ubuntu-latest
    steps:
      - name: Checkout base branch
        uses: actions/checkout@v4
        with:
          ref: ${{ github.event.pull_request.base.ref }}

      - name: Setup Infracost
        uses: infracost/actions/setup@v3
        with:
          api-key: ${{ secrets.INFRACOST_API_KEY }}

      - name: Generate base cost
        run: |
          infracost breakdown --path=. \
            --format=json \
            --out-file=/tmp/infracost-base.json

      - name: Checkout PR branch
        uses: actions/checkout@v4

      - name: Generate PR cost diff
        run: |
          infracost diff --path=. \
            --compare-to=/tmp/infracost-base.json \
            --format=json \
            --out-file=/tmp/infracost-diff.json

      - name: Post cost comment
        run: |
          infracost comment github \
            --path=/tmp/infracost-diff.json \
            --repo=${{ github.repository }} \
            --pull-request=${{ github.event.pull_request.number }} \
            --github-token=${{ secrets.GITHUB_TOKEN }} \
            --behavior=update
```

### Infracost Configuration

```yaml
# infracost.yml — Project configuration

version: 0.1

projects:
  - path: infrastructure/environments/dev
    name: Development
    terraform_var_files:
      - terraform.tfvars

  - path: infrastructure/environments/prod
    name: Production
    terraform_var_files:
      - terraform.tfvars

  - path: infrastructure/environments/staging
    name: Staging
    terraform_var_files:
      - terraform.tfvars
```

### Cost Policies with Infracost

```yaml
# infracost-policy.yml

version: 0.1

policies:
  # Alert if monthly cost increase exceeds $500
  - name: monthly-cost-threshold
    description: "Flag PRs that increase monthly costs by more than $500"
    resource_type: "*"
    condition:
      monthly_cost_change: "> 500"
    action: flag

  # Block if a single resource costs more than $1000/month
  - name: expensive-resource
    description: "Block individual resources over $1000/month"
    resource_type: "*"
    condition:
      monthly_cost: "> 1000"
    action: block
```

---

## Part 2: HashiCorp Sentinel

Sentinel is HashiCorp's policy-as-code framework, available in Terraform Cloud and Enterprise.

### Sentinel Policy Structure

```sentinel
# policy: enforce-mandatory-tags.sentinel

import "tfplan/v2" as tfplan

# List of mandatory tags
mandatory_tags = ["Environment", "Team", "CostCenter", "ManagedBy"]

# Find all resources that support tags
tagged_resources = filter tfplan.resource_changes as _, rc {
  rc.mode is "managed" and
  rc.change.after is not null and
  keys(rc.change.after) contains "tags"
}

# Check each resource has all mandatory tags
violations = []
for tagged_resources as address, rc {
  tags = rc.change.after.tags else {}
  for mandatory_tags as tag {
    if tags[tag] is null or tags[tag] is "" {
      append(violations, "${address} is missing tag '${tag}'")
    }
  }
}

# Policy result
main = rule {
  length(violations) is 0
}

# Print violations for debugging
print("Tag violations found:", length(violations))
for violations as v {
  print("  -", v)
}
```

### Sentinel: Restrict Instance Types

```sentinel
# policy: restrict-instance-types.sentinel

import "tfplan/v2" as tfplan

# Allowed instance types per environment
allowed_types = {
  "dev":     ["t3.micro", "t3.small", "t3.medium"],
  "staging": ["t3.small", "t3.medium", "t3.large"],
  "prod":    ["t3.medium", "t3.large", "t3.xlarge", "m5.large", "m5.xlarge"],
}

# Find all EC2 instances
ec2_instances = filter tfplan.resource_changes as _, rc {
  rc.type is "aws_instance" and
  rc.mode is "managed" and
  rc.change.actions contains "create"
}

# Check instance types
violations = []
for ec2_instances as address, rc {
  instance_type = rc.change.after.instance_type
  environment = rc.change.after.tags["Environment"] else "unknown"

  if environment not in keys(allowed_types) {
    append(violations, "${address}: unknown environment '${environment}'")
  } else if instance_type not in allowed_types[environment] {
    append(violations, "${address}: instance type '${instance_type}' not allowed in '${environment}'")
  }
}

main = rule {
  length(violations) is 0
}
```

### Sentinel: Enforce Encryption

```sentinel
# policy: enforce-encryption.sentinel

import "tfplan/v2" as tfplan

# Check S3 buckets have encryption
s3_buckets = filter tfplan.resource_changes as _, rc {
  rc.type is "aws_s3_bucket" and
  rc.change.actions contains "create"
}

# Check RDS instances have encryption
rds_instances = filter tfplan.resource_changes as _, rc {
  rc.type is "aws_db_instance" and
  rc.change.actions contains "create"
}

s3_violations = []
for s3_buckets as address, rc {
  # S3 encryption is in a separate resource now, so we check for its existence
  # This is a simplified check
}

rds_violations = []
for rds_instances as address, rc {
  if rc.change.after.storage_encrypted is not true {
    append(rds_violations, "${address}: storage_encrypted must be true")
  }
}

main = rule {
  length(s3_violations) is 0 and
  length(rds_violations) is 0
}
```

### Sentinel Policy Sets

```hcl
# sentinel.hcl — Policy set configuration

policy "enforce-mandatory-tags" {
  source            = "./enforce-mandatory-tags.sentinel"
  enforcement_level = "hard-mandatory"  # Cannot override
}

policy "restrict-instance-types" {
  source            = "./restrict-instance-types.sentinel"
  enforcement_level = "soft-mandatory"  # Can override with approval
}

policy "enforce-encryption" {
  source            = "./enforce-encryption.sentinel"
  enforcement_level = "hard-mandatory"
}
```

### Enforcement Levels

| Level | Behavior | Use Case |
|-------|----------|----------|
| `advisory` | Warns but does not block | New policies being tested |
| `soft-mandatory` | Blocks unless overridden by admin | Policies with valid exceptions |
| `hard-mandatory` | Always blocks, no override | Security and compliance requirements |

---

## Part 3: Open Policy Agent (OPA)

OPA is a general-purpose policy engine that works with any Terraform setup (not just Terraform Cloud).

### Installation

```bash
# macOS
brew install opa

# Linux
curl -L -o opa https://openpolicyagent.org/downloads/latest/opa_linux_amd64
chmod 755 opa && mv opa /usr/local/bin/

# Verify
opa version
```

### OPA Policy: Mandatory Tags

```rego
# policies/mandatory_tags.rego

package terraform.tags

import rego.v1

# Define mandatory tags
mandatory_tags := ["Environment", "Team", "CostCenter", "ManagedBy"]

# Find resources with tags
resources_with_tags contains rc if {
    some rc in input.resource_changes
    rc.change.after.tags
}

# Check for missing tags
violation contains msg if {
    some rc in resources_with_tags
    some tag in mandatory_tags
    not rc.change.after.tags[tag]
    msg := sprintf("Resource %s is missing mandatory tag '%s'", [rc.address, tag])
}

# Policy decision
deny contains msg if {
    some msg in violation
}

# Summary
allow if {
    count(deny) == 0
}
```

### OPA Policy: Cost Guardrails

```rego
# policies/cost_guardrails.rego

package terraform.cost

import rego.v1

# Maximum allowed instance types
max_instance_types := {
    "dev": {"t3.micro", "t3.small", "t3.medium"},
    "staging": {"t3.medium", "t3.large"},
    "prod": {"t3.large", "t3.xlarge", "m5.large", "m5.xlarge"},
}

# Find EC2 instances being created
new_instances contains rc if {
    some rc in input.resource_changes
    rc.type == "aws_instance"
    rc.change.actions[_] == "create"
}

# Violations
deny contains msg if {
    some rc in new_instances
    env := rc.change.after.tags.Environment
    allowed := max_instance_types[env]
    not rc.change.after.instance_type in allowed
    msg := sprintf(
        "Instance %s uses type '%s' which is not allowed in '%s' environment. Allowed: %v",
        [rc.address, rc.change.after.instance_type, env, allowed]
    )
}

# Block untagged instances
deny contains msg if {
    some rc in new_instances
    not rc.change.after.tags.Environment
    msg := sprintf("Instance %s has no Environment tag", [rc.address])
}
```

### OPA Policy: S3 Security

```rego
# policies/s3_security.rego

package terraform.s3

import rego.v1

# Find S3 buckets being created
new_buckets contains rc if {
    some rc in input.resource_changes
    rc.type == "aws_s3_bucket"
    rc.change.actions[_] == "create"
}

# Check for public access block
deny contains msg if {
    some rc in new_buckets
    # Check if there's a corresponding public access block
    not has_public_access_block(rc.change.after.bucket)
    msg := sprintf("S3 bucket %s must have a public access block", [rc.address])
}

has_public_access_block(bucket_name) if {
    some rc in input.resource_changes
    rc.type == "aws_s3_bucket_public_access_block"
    rc.change.after.bucket == bucket_name
}
```

### Running OPA with Terraform

```bash
# Step 1: Generate plan JSON
terraform plan -out=tfplan.binary
terraform show -json tfplan.binary > tfplan.json

# Step 2: Evaluate policies
opa eval \
  --data policies/ \
  --input tfplan.json \
  "data.terraform.tags.deny"

# Step 3: Check if allowed
opa eval \
  --data policies/ \
  --input tfplan.json \
  "data.terraform.tags.allow" \
  --fail-defined  # Exits non-zero if allow is false
```

### OPA in GitHub Actions

```yaml
- name: Run OPA Policies
  run: |
    # Generate plan JSON
    terraform show -json tfplan.binary > tfplan.json

    # Evaluate all policies
    RESULT=$(opa eval \
      --data policies/ \
      --input tfplan.json \
      --format pretty \
      "data.terraform")

    echo "$RESULT"

    # Check for denials
    DENIALS=$(echo "$RESULT" | jq -r '.tags.deny // [] | length')
    COST_DENIALS=$(echo "$RESULT" | jq -r '.cost.deny // [] | length')

    if [ "$DENIALS" -gt 0 ] || [ "$COST_DENIALS" -gt 0 ]; then
      echo "Policy violations found!"
      exit 1
    fi
```

---

## Part 4: Tagging Policies

### Why Tags Matter

| Purpose | Tag Key | Example Value |
|---------|---------|---------------|
| Cost allocation | `CostCenter` | `CC-12345` |
| Ownership | `Team` | `platform-engineering` |
| Environment | `Environment` | `prod` |
| Automation | `ManagedBy` | `terraform` |
| Compliance | `DataClassification` | `confidential` |
| Operations | `BackupSchedule` | `daily` |
| Lifecycle | `ExpiryDate` | `2025-12-31` |

### Enforcing Tags with Terraform Variables

```hcl
# variables.tf

variable "required_tags" {
  description = "Tags required on all resources"
  type = object({
    Environment = string
    Team        = string
    CostCenter  = string
    ManagedBy   = string
  })

  validation {
    condition     = contains(["dev", "staging", "prod"], var.required_tags.Environment)
    error_message = "Environment tag must be dev, staging, or prod."
  }

  validation {
    condition     = can(regex("^CC-[0-9]{5}$", var.required_tags.CostCenter))
    error_message = "CostCenter must match pattern CC-XXXXX."
  }
}
```

### Using AWS Provider Default Tags

```hcl
provider "aws" {
  region = "ap-south-1"

  default_tags {
    tags = {
      Environment = var.environment
      Team        = var.team
      CostCenter  = var.cost_center
      ManagedBy   = "terraform"
      Repository  = "github.com/myorg/infrastructure"
    }
  }
}
```

---

## Sentinel vs OPA Comparison

| Feature | Sentinel | OPA (Rego) |
|---------|----------|------------|
| Vendor | HashiCorp | CNCF |
| License | Commercial (TFC/TFE) | Open source |
| Language | Sentinel | Rego |
| Terraform integration | Native | Via plan JSON |
| Learning curve | Moderate | Steep |
| Community policies | Moderate | Large |
| Non-Terraform use | No | Yes (K8s, APIs, etc.) |
| CI/CD integration | TFC/TFE only | Any pipeline |
| Cost | Included in TFC/TFE | Free |

---

## Complete Pipeline with Cost and Policy

```yaml
# .github/workflows/terraform-full.yml — Relevant jobs only

jobs:
  plan:
    name: "Plan"
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: hashicorp/setup-terraform@v3
      - run: terraform init
      - run: terraform plan -out=tfplan.binary -no-color
      - run: terraform show -json tfplan.binary > tfplan.json
      - uses: actions/upload-artifact@v4
        with:
          name: plan
          path: |
            tfplan.binary
            tfplan.json

  cost:
    name: "Cost Estimate"
    needs: plan
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/download-artifact@v4
        with:
          name: plan
      - uses: infracost/actions/setup@v3
        with:
          api-key: ${{ secrets.INFRACOST_API_KEY }}
      - run: infracost breakdown --path tfplan.json --format json --out-file cost.json
      - run: |
          MONTHLY=$(jq '.totalMonthlyCost | tonumber' cost.json)
          if (( $(echo "$MONTHLY > 5000" | bc -l) )); then
            echo "COST ALERT: Monthly estimate exceeds $5000 ($MONTHLY)"
            exit 1
          fi

  policy:
    name: "Policy Check"
    needs: plan
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/download-artifact@v4
        with:
          name: plan
      - run: |
          curl -L -o opa https://openpolicyagent.org/downloads/latest/opa_linux_amd64_static
          chmod 755 opa
      - run: |
          DENIALS=$(./opa eval --data policies/ --input tfplan.json \
            --format json "data.terraform.tags.deny" | jq '.result[0].expressions[0].value | length')
          if [ "$DENIALS" -gt 0 ]; then
            ./opa eval --data policies/ --input tfplan.json \
              --format pretty "data.terraform.tags.deny"
            exit 1
          fi

  apply:
    name: "Apply"
    needs: [cost, policy]
    if: github.ref == 'refs/heads/main'
    runs-on: ubuntu-latest
    environment: production
    steps:
      - uses: actions/checkout@v4
      - uses: hashicorp/setup-terraform@v3
      - run: terraform init
      - run: terraform apply -auto-approve
```

---

## Common Issues and Solutions

| Issue | Cause | Solution |
|-------|-------|----------|
| Infracost shows $0 for all resources | Missing usage file or free-tier resources | Add `infracost-usage.yml` with expected usage |
| Sentinel policy fails on data sources | Data sources don't have tags | Filter for `rc.mode is "managed"` only |
| OPA Rego syntax errors | Rego is not intuitive | Use `opa check` and the Rego playground |
| Cost estimate missing some resources | Infracost doesn't support all resources | Check supported resources list; add manual estimates |
| Tags on provider vs resource conflict | `default_tags` merge with resource tags | Resource tags take precedence; be consistent |

---

## Key Takeaways

1. **Cost visibility belongs in the PR** — Infracost shows the financial impact of infrastructure changes before they are approved, just like checking the household budget before a purchase.

2. **Policy as code prevents mistakes at scale** — Manual reviews catch some issues; automated policies catch all of them, consistently, every time.

3. **Sentinel for Terraform Cloud, OPA for everything else** — If you use Terraform Cloud/Enterprise, Sentinel is deeply integrated. For open-source Terraform, OPA with Rego policies is the standard choice.

4. **Tagging is not optional** — Without consistent tags, cost allocation, ownership tracking, and compliance auditing all break down. Enforce tags through provider defaults and policy checks.

5. **Three enforcement levels matter** — Advisory for new policies, soft-mandatory for policies with valid exceptions, hard-mandatory for non-negotiable security requirements.

6. **Cost thresholds prevent bill shock** — Set automated alerts when monthly cost estimates exceed thresholds. A $50/month instance is fine; 20 of them without review is not.

7. **Layer cost and policy into the existing pipeline** — These checks run after plan and before apply. They add minutes to the pipeline but save thousands in unexpected costs and security incidents.

---

*Lesson 38 Complete — You now know how to estimate costs, enforce policies, and ensure every Terraform deployment meets your organization's financial and security standards.*
