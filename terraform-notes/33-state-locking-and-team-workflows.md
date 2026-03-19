# Lesson 33: State Locking and Team Workflows

## Topic
Understanding Terraform state locking mechanics, DynamoDB-based locks, team collaboration patterns, and automated workflows with Atlantis.

---

## WHY THIS MATTERS

When you work alone, Terraform state is straightforward — one person, one state file, no conflicts. The moment a second engineer joins, everything changes. Two people running `terraform apply` simultaneously can corrupt state, create duplicate resources, or destroy each other's work. State locking is the mechanism that prevents this chaos. In production environments with 5, 50, or 500 engineers, robust locking and team workflows are not optional — they are the foundation of safe infrastructure management.

---

## Story: The Passenger Reservation System (PRS)

Indian Railways operates one of the world's largest reservation systems — PRS. Imagine thousands of booking clerks across India, all trying to reserve seats on the same train at the same time. Without a locking mechanism, Clerk A in Delhi and Clerk B in Chennai could both see Seat 42 as available, both book it, and two passengers show up for one seat. PRS solves this with a locking mechanism: when Clerk A starts booking Seat 42, the system locks that seat. Clerk B sees "seat being processed" and must wait.

Terraform state locking works identically. Your state file is the train's seat chart. Each `terraform apply` is a booking clerk. The DynamoDB lock table is the reservation lock. When Engineer A runs `terraform apply`, the state file is locked. Engineer B's concurrent `terraform apply` is blocked with a clear message: "state is locked by Engineer A." Only when Engineer A's operation completes (success or failure) does the lock release, and Engineer B can proceed.

This is not theoretical. Teams that skip state locking eventually face "the 3 AM incident" — a corrupted state file that requires manual surgery to repair while production is down.

---

## How State Locking Works

```mermaid
sequenceDiagram
    participant EA as Engineer A
    participant EB as Engineer B
    participant TF_A as Terraform (A)
    participant TF_B as Terraform (B)
    participant DDB as DynamoDB Lock Table
    participant S3 as S3 State Backend

    EA->>TF_A: terraform apply
    TF_A->>DDB: Acquire lock (LockID = state-file-path)
    DDB-->>TF_A: Lock acquired (Lock ID: abc-123)
    TF_A->>S3: Read current state

    EB->>TF_B: terraform apply
    TF_B->>DDB: Acquire lock (LockID = state-file-path)
    DDB-->>TF_B: DENIED — Lock held by Engineer A

    TF_B-->>EB: Error: state locked by Engineer A<br/>Lock ID: abc-123<br/>Started: 2 minutes ago

    TF_A->>S3: Write updated state
    TF_A->>DDB: Release lock
    DDB-->>TF_A: Lock released

    EB->>TF_B: terraform apply (retry)
    TF_B->>DDB: Acquire lock
    DDB-->>TF_B: Lock acquired
    TF_B->>S3: Read current state (includes A's changes)
```

## Team Workflow with Atlantis

```mermaid
graph TB
    subgraph "Developer Workflow"
        A[Developer creates branch] --> B[Push Terraform changes]
        B --> C[Open Pull Request]
    end

    subgraph "Atlantis Automation"
        C --> D[Atlantis detects PR]
        D --> E[atlantis plan]
        E --> F{Plan output as<br/>PR comment}
        F --> G[Team reviews plan]
        G --> H{Approved?}
        H -->|No| I[Developer fixes & pushes]
        I --> E
        H -->|Yes| J[Comment: atlantis apply]
        J --> K[Atlantis applies changes]
        K --> L[PR auto-merged]
    end

    subgraph "Safety Mechanisms"
        E -.-> M[State Lock Acquired]
        K -.-> N[State Lock Acquired]
        L -.-> O[State Lock Released]
    end

    style D fill:#f96,stroke:#333,stroke-width:2px
    style K fill:#6f6,stroke:#333,stroke-width:2px
```

## Lock Architecture

```mermaid
graph LR
    subgraph "Backend Configuration"
        TF[Terraform Config]
        TF --> BE[S3 Backend]
        TF --> LK[DynamoDB Lock Table]
    end

    subgraph "DynamoDB Lock Table"
        LK --> R1["LockID: project-a/terraform.tfstate<br/>Info: {user: alice, operation: apply}"]
        LK --> R2["LockID: project-b/terraform.tfstate<br/>Info: {user: bob, operation: plan}"]
        LK --> R3["LockID: project-c/terraform.tfstate<br/>Info: (empty = unlocked)"]
    end

    subgraph "S3 State Files"
        BE --> SF1[project-a/terraform.tfstate]
        BE --> SF2[project-b/terraform.tfstate]
        BE --> SF3[project-c/terraform.tfstate]
    end
```

---

## State Locking Deep Dive

### What Gets Locked

When Terraform acquires a lock, it writes a lock record containing:

```json
{
  "ID": "a1b2c3d4-e5f6-7890-abcd-ef1234567890",
  "Operation": "OperationTypeApply",
  "Info": "",
  "Who": "alice@laptop",
  "Version": "1.7.0",
  "Created": "2025-06-15T10:30:00Z",
  "Path": "terraform.tfstate"
}
```

### Operations That Acquire Locks

| Operation | Lock Required | Lock Type |
|-----------|:------------:|-----------|
| `terraform plan` | Yes | Read lock (short-lived) |
| `terraform apply` | Yes | Write lock (held during apply) |
| `terraform destroy` | Yes | Write lock |
| `terraform import` | Yes | Write lock |
| `terraform state mv` | Yes | Write lock |
| `terraform state rm` | Yes | Write lock |
| `terraform refresh` | Yes | Read lock |
| `terraform output` | No | No lock needed |
| `terraform show` | No | No lock needed |

### Backend Configuration with Locking

```hcl
# backend.tf — S3 backend with DynamoDB locking

terraform {
  backend "s3" {
    bucket         = "mycompany-terraform-state"
    key            = "projects/webapp/terraform.tfstate"
    region         = "ap-south-1"
    encrypt        = true

    # Locking configuration
    dynamodb_table = "terraform-state-locks"

    # Optional: Use a KMS key for encryption
    # kms_key_id   = "arn:aws:kms:ap-south-1:123456789:key/xxx"
  }
}
```

### Creating the DynamoDB Lock Table

```hcl
# This is a bootstrap configuration — run once, separately

resource "aws_dynamodb_table" "terraform_locks" {
  name         = "terraform-state-locks"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }

  tags = {
    Name      = "Terraform State Lock Table"
    ManagedBy = "terraform-bootstrap"
  }
}
```

Or with AWS CLI:

```bash
aws dynamodb create-table \
  --table-name terraform-state-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region ap-south-1
```

---

## Handling Lock Conflicts

### When You Encounter a Lock

```
Error: Error acquiring the state lock

Error message: ConditionalCheckFailedException: The conditional request failed
Lock Info:
  ID:        a1b2c3d4-e5f6-7890-abcd-ef1234567890
  Path:      terraform.tfstate
  Operation: OperationTypeApply
  Who:       alice@alice-laptop
  Version:   1.7.0
  Created:   2025-06-15 10:30:00.000000 +0000 UTC
```

### What To Do

```bash
# Option 1: Wait and retry (preferred)
# The other operation will release the lock when complete.

# Option 2: Check if the lock is stale (holder's process crashed)
# Talk to the lock holder first!

# Option 3: Force unlock (DANGEROUS — use only when certain the holder crashed)
terraform force-unlock a1b2c3d4-e5f6-7890-abcd-ef1234567890
```

**WARNING**: Never force-unlock unless you have confirmed the lock holder's Terraform process is no longer running. Force-unlocking while another apply is in progress will corrupt your state.

---

## Team Collaboration Patterns

### Pattern 1: Trunk-Based with Atlantis

```
Recommended for: Small to medium teams (2-15 engineers)

Workflow:
1. Developer creates feature branch
2. Makes Terraform changes
3. Opens PR → Atlantis runs `plan` automatically
4. Team reviews plan in PR comments
5. Reviewer approves PR
6. Developer comments `atlantis apply`
7. Atlantis applies and auto-merges
```

### Pattern 2: Environment Branches

```
Recommended for: Teams with strict promotion pipelines

Branches:
  main     → production environment
  staging  → staging environment
  develop  → development environment

Workflow:
1. Developer works on feature branch
2. Merges to develop → auto-applies to dev
3. PR from develop to staging → applies to staging after approval
4. PR from staging to main → applies to production after approval
```

### Pattern 3: Workspace-Based Isolation

```hcl
# Each team member gets a workspace for testing

# Create workspace
terraform workspace new alice-feature-123

# Work in isolation
terraform plan   # Plans against alice-feature-123 state
terraform apply  # Applies to alice-feature-123 state

# Return to shared workspace
terraform workspace select default
```

### Pattern 4: Directory-Based Isolation (Recommended for Large Teams)

```
infrastructure/
  modules/              # Shared modules
    vpc/
    eks/
    rds/
  environments/
    dev/
      main.tf           # Separate state per environment
      backend.tf        # s3://state/dev/terraform.tfstate
    staging/
      main.tf
      backend.tf        # s3://state/staging/terraform.tfstate
    production/
      main.tf
      backend.tf        # s3://state/prod/terraform.tfstate
```

---

## Atlantis Setup Guide

### What is Atlantis?

Atlantis is an open-source application that automates Terraform via pull requests. It runs as a server that listens for GitHub/GitLab webhooks.

### Installation

```bash
# Docker (recommended)
docker run -d \
  --name atlantis \
  -p 4141:4141 \
  -e ATLANTIS_GH_USER=my-bot \
  -e ATLANTIS_GH_TOKEN=ghp_xxxx \
  -e ATLANTIS_GH_WEBHOOK_SECRET=my-secret \
  -e ATLANTIS_REPO_ALLOWLIST="github.com/myorg/*" \
  ghcr.io/runatlantis/atlantis:latest \
  server
```

### atlantis.yaml (Repository Configuration)

```yaml
version: 3
projects:
  - name: network
    dir: infrastructure/network
    workspace: default
    terraform_version: v1.7.0
    autoplan:
      when_modified:
        - "*.tf"
        - "*.tfvars"
      enabled: true
    apply_requirements:
      - approved
      - mergeable

  - name: compute
    dir: infrastructure/compute
    workspace: default
    terraform_version: v1.7.0
    autoplan:
      when_modified:
        - "*.tf"
        - "../../modules/ec2/**/*.tf"
      enabled: true
    apply_requirements:
      - approved
      - mergeable
```

### Atlantis Commands in PR Comments

```
atlantis plan                    # Plan all modified projects
atlantis plan -p network         # Plan specific project
atlantis apply                   # Apply all planned projects
atlantis apply -p network        # Apply specific project
atlantis unlock                  # Release all locks
```

---

## State Locking with Other Backends

### GCS Backend (Google Cloud)

```hcl
terraform {
  backend "gcs" {
    bucket = "mycompany-terraform-state"
    prefix = "projects/webapp"
    # GCS provides built-in locking — no separate table needed!
  }
}
```

### Azure Blob Backend

```hcl
terraform {
  backend "azurerm" {
    resource_group_name  = "terraform-state-rg"
    storage_account_name = "tfstateaccount"
    container_name       = "tfstate"
    key                  = "projects/webapp/terraform.tfstate"
    # Azure uses blob leases for locking — automatic!
  }
}
```

### Consul Backend

```hcl
terraform {
  backend "consul" {
    address = "consul.example.com:8500"
    scheme  = "https"
    path    = "terraform/webapp"
    lock    = true  # Consul supports native locking
  }
}
```

---

## Best Practices for Team Workflows

### State File Organization

```
s3://terraform-state/
  network/
    vpc/terraform.tfstate
    dns/terraform.tfstate
  compute/
    eks/terraform.tfstate
    ec2/terraform.tfstate
  data/
    rds/terraform.tfstate
    redis/terraform.tfstate
```

### Access Control Checklist

- [ ] State bucket has versioning enabled
- [ ] State bucket has encryption (SSE-S3 or SSE-KMS)
- [ ] State bucket blocks public access
- [ ] DynamoDB table uses PAY_PER_REQUEST billing
- [ ] IAM policies restrict who can read/write state
- [ ] Separate state files per environment (dev/staging/prod)
- [ ] CI/CD service account has minimum required permissions

### Code Review Checklist for Terraform PRs

- [ ] `terraform fmt` passes
- [ ] `terraform validate` passes
- [ ] Plan output reviewed and understood
- [ ] No secrets in `.tf` files or `.tfvars` committed
- [ ] Resource naming follows conventions
- [ ] Tags/labels applied consistently
- [ ] Destructive changes (resource replacement) explicitly acknowledged

---

## Command Reference

```bash
# Backend initialization
terraform init                         # Initialize backend and download providers
terraform init -migrate-state          # Migrate state to a new backend
terraform init -reconfigure            # Reconfigure backend (discard old state)

# Lock management
terraform force-unlock LOCK_ID         # Force release a stuck lock
terraform plan -lock=false             # Plan without acquiring lock (read-only, risky)
terraform apply -lock-timeout=5m       # Wait up to 5 minutes for lock

# State inspection
terraform state list                   # List all resources in state
terraform state show RESOURCE          # Show details of one resource
terraform state pull                   # Download raw state JSON
terraform state push                   # Upload state (DANGEROUS)
```

---

## Troubleshooting Common Issues

| Problem | Symptoms | Solution |
|---------|----------|----------|
| Stale lock | Error says lock held by someone who left hours ago | Confirm process is dead, then `terraform force-unlock` |
| State corruption | Resources in state don't match reality | `terraform state pull > backup.json`, fix manually, `terraform state push` |
| Backend auth failure | "Access Denied" on init | Check IAM policy allows s3:GetObject, s3:PutObject, dynamodb:PutItem, dynamodb:GetItem, dynamodb:DeleteItem |
| Lock table missing | "ResourceNotFoundException" | Create DynamoDB table with `LockID` as hash key |
| Concurrent PR conflicts | Two PRs modify same state | Use Atlantis locking or merge sequentially |
| Workspace confusion | Changes applied to wrong env | Always verify workspace with `terraform workspace show` before apply |

---

## Key Takeaways

1. **State locking prevents concurrent modifications** — Just like PRS prevents double-booking train seats, DynamoDB locks prevent two engineers from corrupting state simultaneously.

2. **DynamoDB is the standard AWS lock backend** — It is cheap (PAY_PER_REQUEST), reliable, and purpose-built for this pattern. GCS and Azure have built-in locking.

3. **Never force-unlock casually** — Always confirm the lock holder's process has actually terminated. Force-unlocking during an active apply is the fastest path to a corrupted state.

4. **Atlantis automates the review loop** — Plan on PR, apply on approval. This eliminates "I ran apply from my laptop" incidents and creates an audit trail in Git.

5. **Organize state files by blast radius** — Separate state per environment and per logical component. A mistake in the `redis` state should never affect the `vpc` state.

6. **Lock timeout is your friend** — Use `-lock-timeout=5m` in CI/CD pipelines to gracefully handle brief lock contention instead of failing immediately.

7. **Every operation that writes state needs a lock** — Plan, apply, import, state mv, state rm, destroy, refresh — all of them acquire locks.

---

*Lesson 33 Complete — You now understand how Terraform state locking keeps teams safe and how workflows like Atlantis bring infrastructure changes into the pull request review process.*
