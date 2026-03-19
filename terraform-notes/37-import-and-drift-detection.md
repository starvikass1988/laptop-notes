# Lesson 37: Import and Drift Detection

## Topic
Bringing existing cloud resources under Terraform management using the `import` block (Terraform 1.5+), generating configuration from imports, detecting and handling infrastructure drift, and using `refresh-only` plans.

---

## WHY THIS MATTERS

In the real world, Terraform is rarely the first tool on the scene. Most organizations have existing infrastructure — servers launched from the console, databases created by scripts, VPCs set up years ago by someone who has since left the company. Before Terraform can manage these resources, you must import them. Additionally, even Terraform-managed infrastructure drifts — someone clicks a button in the console, an automated process changes a setting, or a teammate uses the CLI directly. Drift detection lets you discover these unauthorized changes and decide whether to accept them or revert them.

---

## Story: The Census and the Survey

India conducts a national census every ten years — a massive effort to count and catalog every person, household, and dwelling. But between censuses, the government runs the National Sample Survey to detect changes in population patterns.

Terraform import is the census. You go out and discover every existing resource, catalog it (write configuration), and register it in the state file. It is a deliberate, comprehensive effort.

Terraform drift detection is the survey. Between "censuses" (imports), you periodically check whether the real-world infrastructure still matches what the state file says. If someone added a room to their house (changed a security group rule), the survey catches it.

A junior engineer at a fintech startup faces this exact scenario. The company ran on manually provisioned AWS infrastructure for two years. Now they want to adopt Terraform. She must:
1. Import 47 existing resources into Terraform state
2. Generate matching configuration for each
3. Set up drift detection to catch future manual changes
4. Establish a workflow where `terraform plan` shows zero changes (the "clean census")

---

## Import Workflow

```mermaid
graph TB
    subgraph "Phase 1: Discovery"
        A[Identify existing resources<br/>in cloud console/CLI] --> B[List resource types<br/>and cloud IDs]
        B --> C[Map to Terraform<br/>resource types]
    end

    subgraph "Phase 2: Import"
        C --> D[Write import blocks<br/>in .tf files]
        D --> E[terraform plan<br/>-generate-config-out=generated.tf]
        E --> F[Review generated<br/>configuration]
        F --> G[Clean up generated<br/>code manually]
        G --> H[terraform apply<br/>imports resources into state]
    end

    subgraph "Phase 3: Verification"
        H --> I[terraform plan]
        I --> J{Zero changes?}
        J -->|Yes| K[Import complete!<br/>Config matches reality]
        J -->|No| L[Fix config to<br/>match reality]
        L --> I
    end

    style K fill:#4CAF50,stroke:#333,color:#fff
```

## Drift Detection Flow

```mermaid
sequenceDiagram
    participant TF as Terraform
    participant State as State File
    participant Cloud as Cloud Provider

    Note over TF: terraform plan (normal)
    TF->>State: Read desired state from config
    TF->>Cloud: Read actual state via API
    TF->>TF: Compare config vs actual

    alt No Drift
        TF-->>TF: "No changes. Infrastructure is up-to-date."
    end

    alt Drift Detected
        TF-->>TF: "Configuration has changed outside of Terraform"
        Note over TF: Shows what changed
    end

    Note over TF: terraform plan -refresh-only
    TF->>Cloud: Read actual state via API
    TF->>State: Compare actual vs recorded state
    TF-->>TF: Show differences between<br/>cloud reality and state file
    Note over TF: Does NOT compare against config
```

---

## The import Block (Terraform 1.5+)

Before Terraform 1.5, importing required the CLI command `terraform import <address> <id>`, one resource at a time. The new `import` block is declarative, reviewable in PRs, and supports bulk imports.

### Syntax

```hcl
import {
  to = <terraform_resource_address>
  id = "<cloud_resource_id>"
}
```

### Example: Import an Existing S3 Bucket

```hcl
# imports.tf

import {
  to = aws_s3_bucket.legacy_data
  id = "my-company-legacy-data-bucket"
}

import {
  to = aws_s3_bucket_versioning.legacy_data
  id = "my-company-legacy-data-bucket"
}

import {
  to = aws_s3_bucket_server_side_encryption_configuration.legacy_data
  id = "my-company-legacy-data-bucket"
}
```

### Example: Import an Existing EC2 Instance

```hcl
import {
  to = aws_instance.legacy_web
  id = "i-0abc123def456789"
}

import {
  to = aws_security_group.legacy_web_sg
  id = "sg-0abc123def456789"
}

import {
  to = aws_eip.legacy_web
  id = "eipalloc-0abc123def456789"
}
```

### Example: Import an Existing VPC and Subnets

```hcl
import {
  to = aws_vpc.main
  id = "vpc-0abc123def456789"
}

import {
  to = aws_subnet.public_a
  id = "subnet-0abc111def456789"
}

import {
  to = aws_subnet.public_b
  id = "subnet-0abc222def456789"
}

import {
  to = aws_subnet.private_a
  id = "subnet-0abc333def456789"
}

import {
  to = aws_internet_gateway.main
  id = "igw-0abc123def456789"
}
```

---

## Configuration Generation (1.5.2+)

Terraform can generate the matching HCL configuration for imported resources automatically.

### Step 1: Write Import Blocks (Without Configuration)

```hcl
# imports.tf — only import blocks, no resource blocks yet

import {
  to = aws_s3_bucket.legacy_data
  id = "my-company-legacy-data-bucket"
}

import {
  to = aws_instance.legacy_web
  id = "i-0abc123def456789"
}
```

### Step 2: Generate Configuration

```bash
terraform plan -generate-config-out=generated_resources.tf
```

This creates `generated_resources.tf` with resource blocks that match the current cloud state:

```hcl
# generated_resources.tf (auto-generated — clean up before committing)

resource "aws_s3_bucket" "legacy_data" {
  bucket              = "my-company-legacy-data-bucket"
  object_lock_enabled = false
  tags                = {}
  tags_all            = {}
}

resource "aws_instance" "legacy_web" {
  ami                         = "ami-0abc123def456789"
  instance_type               = "t3.medium"
  key_name                    = "legacy-key"
  subnet_id                   = "subnet-0abc111def456789"
  vpc_security_group_ids      = ["sg-0abc123def456789"]
  associate_public_ip_address = true
  # ... many more attributes
  tags = {
    Name = "legacy-web-server"
  }
  tags_all = {
    Name = "legacy-web-server"
  }
}
```

### Step 3: Clean Up Generated Code

The generated code includes every attribute, including computed ones. Clean it up:

```hcl
# After cleanup — only include attributes you want to manage

resource "aws_s3_bucket" "legacy_data" {
  bucket = "my-company-legacy-data-bucket"

  tags = {
    Name      = "Legacy Data Bucket"
    ManagedBy = "terraform"
  }
}

resource "aws_instance" "legacy_web" {
  ami                    = "ami-0abc123def456789"
  instance_type          = "t3.medium"
  key_name               = "legacy-key"
  subnet_id              = "subnet-0abc111def456789"
  vpc_security_group_ids = ["sg-0abc123def456789"]

  tags = {
    Name      = "legacy-web-server"
    ManagedBy = "terraform"
  }
}
```

### Step 4: Apply the Import

```bash
# This imports the resources into state (no cloud changes)
terraform apply

# Verify — should show zero changes
terraform plan
```

---

## The Legacy CLI Import (Pre-1.5)

For reference, the older CLI-based import still works:

```bash
# One resource at a time
terraform import aws_s3_bucket.legacy_data my-company-legacy-data-bucket
terraform import aws_instance.legacy_web i-0abc123def456789
terraform import aws_vpc.main vpc-0abc123def456789
```

### import Block vs CLI Import

| Feature | `import` Block (1.5+) | CLI `terraform import` |
|---------|----------------------|----------------------|
| Declarative | Yes (in .tf files) | No (CLI command) |
| Reviewable in PR | Yes | No |
| Bulk import | Yes (multiple blocks) | One at a time |
| Config generation | Yes (`-generate-config-out`) | No |
| Plannable | Yes (`terraform plan`) | No (immediate) |
| Removed after import | Optional (can keep or remove) | N/A |

---

## Drift Detection

### What Causes Drift?

| Source | Example |
|--------|---------|
| Console clicks | Someone changes a security group rule in AWS Console |
| CLI commands | `aws ec2 modify-instance-attribute` run manually |
| Other tools | Ansible, CloudFormation, or scripts modifying resources |
| Auto-scaling | Cloud adds/removes instances based on load |
| Cloud provider | AWS applies patches to RDS, changes default settings |
| Human error | Emergency fix applied directly, never back-ported to code |

### Detecting Drift with Normal Plan

```bash
# Standard plan compares config + state against cloud reality
terraform plan
```

If someone changed a security group rule in the console:

```
  # aws_security_group.web has changed
  ~ resource "aws_security_group" "web" {
        id   = "sg-0abc123"
        name = "web-sg"

      ~ ingress {
          ~ cidr_blocks = [
              - "10.0.0.0/8",
              + "0.0.0.0/0",    # DRIFT: Someone opened this to the world!
            ]
            from_port   = 443
            to_port     = 443
            protocol    = "tcp"
        }
    }

Plan: 0 to add, 1 to change, 0 to destroy.
```

Running `terraform apply` would revert the change back to what the code says (`10.0.0.0/8`).

### Refresh-Only Plan

Use `refresh-only` when you want to update the state file to match reality WITHOUT reverting changes:

```bash
# Show what changed in the cloud since last apply
terraform plan -refresh-only

# Accept the drift — update state to match cloud reality
terraform apply -refresh-only
```

This is useful when:
- An authorized change was made outside Terraform and you want to accept it
- Auto-scaling changed instance counts and you want the state to reflect reality
- You need to sync state before making further changes

### Refresh-Only vs Normal Plan

```
Normal plan:
  Config says: security_group.ingress.cidr = "10.0.0.0/8"
  Cloud has:   security_group.ingress.cidr = "0.0.0.0/0"
  Action:      CHANGE cloud back to "10.0.0.0/8" (revert drift)

Refresh-only plan:
  State says:  security_group.ingress.cidr = "10.0.0.0/8"
  Cloud has:   security_group.ingress.cidr = "0.0.0.0/0"
  Action:      UPDATE STATE to "0.0.0.0/0" (accept drift)
```

---

## Drift Detection in CI/CD

### Scheduled Drift Check

```yaml
# .github/workflows/drift-detection.yml

name: "Drift Detection"

on:
  schedule:
    - cron: '0 6 * * *'  # Every day at 6:00 AM UTC
  workflow_dispatch:       # Manual trigger

permissions:
  id-token: write
  contents: read
  issues: write

jobs:
  drift-check:
    name: "Check for Infrastructure Drift"
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Configure AWS Credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
          aws-region: ap-south-1

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: "1.7.0"

      - name: Terraform Init
        run: terraform init

      - name: Check for Drift
        id: drift
        run: |
          terraform plan -detailed-exitcode -no-color 2>&1 | tee plan_output.txt
          echo "exit_code=$?" >> $GITHUB_OUTPUT
        continue-on-error: true

      - name: Create Issue if Drift Detected
        if: steps.drift.outputs.exit_code == '2'
        uses: actions/github-script@v7
        with:
          script: |
            const fs = require('fs');
            const planOutput = fs.readFileSync('plan_output.txt', 'utf8');

            github.rest.issues.create({
              owner: context.repo.owner,
              repo: context.repo.repo,
              title: `Infrastructure Drift Detected - ${new Date().toISOString().split('T')[0]}`,
              body: `## Drift Detected\n\nTerraform plan shows differences between code and cloud reality.\n\n<details><summary>Plan Output</summary>\n\n\`\`\`\n${planOutput.substring(0, 60000)}\n\`\`\`\n\n</details>\n\n### Action Required\n- Review the drift\n- Either update code to match or apply to revert`,
              labels: ['drift', 'infrastructure']
            });
```

### Plan Exit Codes

| Exit Code | Meaning | Action |
|:---------:|---------|--------|
| 0 | No changes | All good — no drift |
| 1 | Error | Something is wrong with config or credentials |
| 2 | Changes detected | Drift exists — investigate and remediate |

Use `-detailed-exitcode` to get exit code 2 for drift detection:

```bash
terraform plan -detailed-exitcode
echo $?  # 0 = no changes, 1 = error, 2 = changes detected
```

---

## Importing Resources from Different Providers

### AWS Resources

```hcl
# VPC
import {
  to = aws_vpc.main
  id = "vpc-0abc123"
}

# RDS Instance
import {
  to = aws_db_instance.main
  id = "my-database"
}

# IAM Role
import {
  to = aws_iam_role.app
  id = "my-app-role"
}

# Route53 Record
import {
  to = aws_route53_record.www
  id = "Z123456_www.example.com_A"
}
```

### GCP Resources

```hcl
# Compute Instance
import {
  to = google_compute_instance.web
  id = "projects/my-project/zones/asia-south1-a/instances/web-server"
}

# Cloud Storage Bucket
import {
  to = google_storage_bucket.data
  id = "my-project-data-bucket"
}

# Cloud SQL
import {
  to = google_sql_database_instance.main
  id = "projects/my-project/instances/main-db"
}
```

### Azure Resources

```hcl
# Resource Group
import {
  to = azurerm_resource_group.main
  id = "/subscriptions/xxx/resourceGroups/my-rg"
}

# Virtual Machine
import {
  to = azurerm_linux_virtual_machine.web
  id = "/subscriptions/xxx/resourceGroups/my-rg/providers/Microsoft.Compute/virtualMachines/web-vm"
}
```

---

## Import Strategies for Large Environments

### Strategy 1: Component-by-Component

```
Week 1: Import VPC and networking
Week 2: Import security groups and IAM
Week 3: Import compute (EC2, ECS, Lambda)
Week 4: Import databases (RDS, DynamoDB)
Week 5: Import storage (S3, EFS)
Week 6: Import DNS and CDN
```

### Strategy 2: Environment-by-Environment

```
Phase 1: Import dev environment (low risk)
Phase 2: Import staging environment (medium risk)
Phase 3: Import production environment (high risk, most careful)
```

### Strategy 3: Use Discovery Tools

```bash
# Terraformer — auto-generate Terraform from existing infrastructure
terraformer import aws --resources=s3,ec2,vpc --regions=ap-south-1

# AWS2TF — AWS-specific import tool
aws2tf -t vpc -i vpc-0abc123

# aztfexport — Azure-specific import tool
aztfexport resource-group my-rg
```

---

## State Surgery Commands

When imports go wrong or state needs manual fixes:

```bash
# List all resources in state
terraform state list

# Show a specific resource
terraform state show aws_instance.web

# Move a resource to a new address (rename)
terraform state mv aws_instance.web aws_instance.web_server

# Remove a resource from state (keeps cloud resource)
terraform state rm aws_instance.deprecated

# Pull raw state as JSON
terraform state pull > state_backup.json

# Push state (DANGEROUS — use only for recovery)
terraform state push state_backup.json

# Replace a provider in state
terraform state replace-provider hashicorp/aws registry.example.com/aws
```

---

## Common Import Issues

| Issue | Cause | Solution |
|-------|-------|----------|
| `Cannot import to address that already exists` | Resource already in state | Remove from state first: `terraform state rm` |
| `Resource not found` | Wrong import ID format | Check provider docs for correct ID format |
| `Generated config has errors` | Complex resource with computed attributes | Manually clean up generated config |
| `Plan shows changes after import` | Config doesn't exactly match cloud | Adjust config to match or accept the drift |
| `Import succeeds but plan wants to recreate` | Force-new attributes differ | Check which attributes trigger replacement |
| `Circular dependency in generated config` | Resources reference each other | Split into multiple import passes |

---

## Key Takeaways

1. **The `import` block is superior to CLI import** — It is declarative, reviewable in pull requests, supports bulk operations, and can generate configuration. Use it for all new imports (Terraform 1.5+).

2. **Config generation saves hours** — `terraform plan -generate-config-out` creates a starting point. You still need to clean up the output, but it beats writing 47 resource blocks by hand.

3. **Zero-change plan is the goal** — After importing, `terraform plan` should show zero changes. Any difference means your configuration does not match reality and future applies will modify resources unexpectedly.

4. **Drift happens — detect it** — Schedule daily drift detection in CI/CD. When drift is found, investigate: was it authorized (accept it) or unauthorized (revert it)?

5. **`refresh-only` accepts drift into state** — Use it when the cloud change is intentional and you want the state to reflect reality without reverting.

6. **`-detailed-exitcode` is essential for automation** — Exit code 2 means "changes detected," which is how your CI/CD pipeline knows drift exists.

7. **Import is a one-time cost, drift detection is ongoing** — The census (import) happens once. The survey (drift detection) runs continuously.

---

*Lesson 37 Complete — You can now bring existing infrastructure under Terraform management and detect unauthorized changes with confidence.*
