# Episode 13 — Remote State and Backends

## Topic
Configuring remote backends for Terraform state: S3 with DynamoDB locking, GCS backend, state locking mechanisms, encryption at rest, and cross-team state sharing.

---

## WHY THIS MATTERS

Local state works fine when you are learning alone on your laptop. The moment a second person joins your project — or the moment you need to run Terraform from a CI/CD pipeline — local state becomes a liability. Two people running `terraform apply` simultaneously against the same infrastructure, each with their own local copy of state, will produce corrupted infrastructure and orphaned resources.

Remote backends solve three critical problems: (1) shared access so teams can collaborate, (2) state locking so concurrent operations are blocked, and (3) encryption so sensitive data in state is protected at rest and in transit. Every production Terraform deployment uses a remote backend. There are no exceptions to this rule.

---

## Story: The Shared Google Sheet

Priya's startup tracked customer orders in a local Excel file on her laptop. It worked perfectly when she was the only person handling orders. Then she hired Ankit and Meera.

At first, she emailed the spreadsheet to both of them every morning. They would add their orders and email it back. But one Tuesday, both Ankit and Meera edited the same file at the same time. Ankit added 5 orders, Meera added 3. When Priya tried to merge the files, she found conflicting row numbers, duplicate entries, and missing data. They spent the entire evening reconciling.

The next day, Priya moved the spreadsheet to Google Sheets. Now:

- **Everyone sees the same data** (shared state)
- **Only one person can edit a cell at a time** (state locking)
- **Every change is tracked with version history** (state versioning)
- **The sheet requires login to access** (authentication and encryption)
- **Anyone can view the latest totals without downloading** (remote state data source)

This is exactly what a remote backend does for Terraform state. The S3 bucket is the Google Sheet. The DynamoDB table is the cell-level lock. IAM policies are the login requirement. S3 versioning is the version history.

---

## Backend Architecture

### Mermaid: Remote State Architecture (S3 + DynamoDB)

```mermaid
flowchart TD
    subgraph Team["Team Members"]
        DEV1["Developer A<br/>terraform apply"]
        DEV2["Developer B<br/>terraform plan"]
        CI["CI/CD Pipeline<br/>terraform apply"]
    end

    subgraph AWS["AWS Account"]
        S3["S3 Bucket<br/>terraform-state-bucket<br/>(stores .tfstate)"]
        DDB["DynamoDB Table<br/>terraform-locks<br/>(state locking)"]
        KMS["KMS Key<br/>(encryption at rest)"]
    end

    DEV1 -->|"1. Acquire lock"| DDB
    DEV1 -->|"2. Read/write state"| S3
    DEV2 -->|"1. Acquire lock"| DDB
    DEV2 -->|"2. Read state"| S3
    CI -->|"1. Acquire lock"| DDB
    CI -->|"2. Read/write state"| S3

    S3 ---|"encrypted by"| KMS
    DDB ---|"lock record"| S3

    style S3 fill:#FF9800,color:#fff
    style DDB fill:#2196F3,color:#fff
    style KMS fill:#9C27B0,color:#fff
```

### Mermaid: State Locking Sequence

```mermaid
sequenceDiagram
    participant DevA as Developer A
    participant DDB as DynamoDB (Lock)
    participant S3 as S3 (State)
    participant DevB as Developer B

    DevA->>DDB: Request lock (terraform apply)
    DDB-->>DevA: Lock acquired (LockID: abc-123)
    DevA->>S3: Read terraform.tfstate
    S3-->>DevA: State file (serial: 10)

    DevB->>DDB: Request lock (terraform apply)
    DDB-->>DevB: DENIED - Lock held by DevA

    DevA->>S3: Write updated state (serial: 11)
    DevA->>DDB: Release lock
    DDB-->>DevA: Lock released

    DevB->>DDB: Request lock (retry)
    DDB-->>DevB: Lock acquired (LockID: def-456)
    DevB->>S3: Read terraform.tfstate
    S3-->>DevB: State file (serial: 11)
```

### Mermaid: Backend Selection Decision Tree

```mermaid
flowchart TD
    A["Choose a backend"] --> B{"Cloud provider?"}

    B -->|AWS| C{"Need locking?"}
    C -->|Yes| D["S3 + DynamoDB"]
    C -->|No| E["S3 only\n(not recommended)"]

    B -->|GCP| F["GCS Bucket\n(locking built-in)"]

    B -->|Azure| G["Azure Blob Storage\n(locking built-in)"]

    B -->|Multi-cloud| H{"Team size?"}
    H -->|Small| I["Terraform Cloud\nFree tier"]
    H -->|Large| J["Terraform Enterprise\nor Cloud Business"]

    B -->|On-premises| K["Consul\nor PostgreSQL"]

    style D fill:#4CAF50,color:#fff
    style F fill:#4CAF50,color:#fff
    style G fill:#4CAF50,color:#fff
```

---

## S3 Backend Configuration (AWS)

### Step 1: Create the Backend Infrastructure

You need to create the S3 bucket and DynamoDB table before configuring the backend. This is a chicken-and-egg problem — you typically create these with a separate, minimal Terraform config or with AWS CLI.

```bash
# Create S3 bucket for state
aws s3api create-bucket \
  --bucket my-terraform-state-bucket-12345 \
  --region ap-south-1 \
  --create-bucket-configuration LocationConstraint=ap-south-1

# Enable versioning (critical for state recovery)
aws s3api put-bucket-versioning \
  --bucket my-terraform-state-bucket-12345 \
  --versioning-configuration Status=Enabled

# Enable default encryption
aws s3api put-bucket-encryption \
  --bucket my-terraform-state-bucket-12345 \
  --server-side-encryption-configuration '{
    "Rules": [
      {
        "ApplyServerSideEncryptionByDefault": {
          "SSEAlgorithm": "aws:kms"
        },
        "BucketKeyEnabled": true
      }
    ]
  }'

# Block all public access
aws s3api put-public-access-block \
  --bucket my-terraform-state-bucket-12345 \
  --public-access-block-configuration \
    "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

# Create DynamoDB table for state locking
aws dynamodb create-table \
  --table-name terraform-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region ap-south-1
```

### Step 2: Configure the Backend in Terraform

```hcl
# backend.tf
terraform {
  backend "s3" {
    bucket         = "my-terraform-state-bucket-12345"
    key            = "environments/dev/terraform.tfstate"
    region         = "ap-south-1"
    encrypt        = true
    dynamodb_table = "terraform-locks"

    # Optional: use a specific KMS key
    # kms_key_id   = "arn:aws:kms:ap-south-1:123456789012:key/mrk-abc123"
  }
}
```

### Step 3: Initialize with the New Backend

```bash
# This migrates local state to S3
terraform init

# Terraform will ask:
# "Do you want to migrate all workspaces to "s3"?"
# Answer: yes

# Verify state is now remote
terraform state list
```

### Key Parameters Explained

```
+-------------------+-------------------------------------------------------+
| Parameter         | Purpose                                               |
+-------------------+-------------------------------------------------------+
| bucket            | S3 bucket name where state is stored                  |
| key               | Path within the bucket (use folders for organization) |
| region            | AWS region of the bucket                              |
| encrypt           | Enable server-side encryption (always true)           |
| dynamodb_table    | DynamoDB table name for state locking                 |
| kms_key_id        | Custom KMS key ARN (default: aws/s3 managed key)     |
| workspace_key_prefix | Prefix for workspace-separated state files         |
| profile           | AWS CLI profile to use for authentication             |
| role_arn          | IAM role to assume for backend access                 |
+-------------------+-------------------------------------------------------+
```

---

## GCS Backend Configuration (Google Cloud)

GCS has built-in state locking — no separate lock table needed.

```hcl
# backend.tf
terraform {
  backend "gcs" {
    bucket  = "my-terraform-state-bucket"
    prefix  = "terraform/state"

    # Optional: specify project
    # project = "my-gcp-project"
  }
}
```

```bash
# Create the GCS bucket
gsutil mb -p my-gcp-project -l asia-south1 gs://my-terraform-state-bucket

# Enable versioning
gsutil versioning set on gs://my-terraform-state-bucket
```

---

## Azure Backend Configuration

Azure Blob Storage also has built-in lease-based locking.

```hcl
# backend.tf
terraform {
  backend "azurerm" {
    resource_group_name  = "tfstate-rg"
    storage_account_name = "tfstateaccount12345"
    container_name       = "tfstate"
    key                  = "environments/dev/terraform.tfstate"
  }
}
```

---

## State Locking Deep Dive

### What the DynamoDB Lock Record Looks Like

When Terraform acquires a lock, it writes a record to DynamoDB:

```json
{
  "LockID": {
    "S": "my-terraform-state-bucket/environments/dev/terraform.tfstate"
  },
  "Info": {
    "S": "{\"ID\":\"a1b2c3d4-e5f6\",\"Operation\":\"OperationTypeApply\",\"Info\":\"\",\"Who\":\"username@hostname\",\"Version\":\"1.6.3\",\"Created\":\"2024-01-15T10:30:00Z\",\"Path\":\"my-terraform-state-bucket/environments/dev/terraform.tfstate\"}"
  }
}
```

### Lock Information Fields

```
+-------------+---------------------------------------------------+
| Field       | Description                                       |
+-------------+---------------------------------------------------+
| ID          | Unique lock identifier (UUID)                     |
| Operation   | What operation holds the lock (Apply, Plan, etc.) |
| Who         | username@hostname of the lock holder              |
| Version     | Terraform version of the lock holder              |
| Created     | Timestamp when lock was acquired                  |
| Path        | State file path being locked                      |
+-------------+---------------------------------------------------+
```

### When Locks Get Stuck

Sometimes a lock is not released (crashed process, network failure, killed terminal):

```bash
# View the lock info
terraform plan
# Error: Error locking state: Error acquiring the state lock
# Lock Info:
#   ID:        a1b2c3d4-e5f6
#   Path:      my-terraform-state-bucket/env/dev/terraform.tfstate
#   Operation: OperationTypeApply
#   Who:       alice@dev-laptop
#   Version:   1.6.3
#   Created:   2024-01-15 10:30:00.000000 +0000 UTC

# Force unlock ONLY after confirming the holder is not running
terraform force-unlock a1b2c3d4-e5f6
```

**Warning**: Never force-unlock while someone else is genuinely running Terraform. This can cause state corruption.

---

## State Encryption

### Encryption at Rest

```
+----------------------+----------------------------------------+
| Backend              | Encryption Method                      |
+----------------------+----------------------------------------+
| S3                   | SSE-S3, SSE-KMS, or SSE-C             |
| GCS                  | Google-managed or CMEK                 |
| Azure Blob           | Microsoft-managed or customer-managed  |
| Terraform Cloud      | HashiCorp-managed encryption           |
+----------------------+----------------------------------------+
```

### Encryption in Transit

All backends use HTTPS/TLS by default. Terraform communicates with S3, GCS, and Azure over encrypted connections.

### S3 Bucket Policy to Enforce Encryption

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyUnencryptedObjectUploads",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::my-terraform-state-bucket/*",
      "Condition": {
        "StringNotEquals": {
          "s3:x-amz-server-side-encryption": "aws:kms"
        }
      }
    },
    {
      "Sid": "DenyInsecureTransport",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:*",
      "Resource": [
        "arn:aws:s3:::my-terraform-state-bucket",
        "arn:aws:s3:::my-terraform-state-bucket/*"
      ],
      "Condition": {
        "Bool": {
          "aws:SecureTransport": "false"
        }
      }
    }
  ]
}
```

---

## State File Organization Strategies

### Strategy 1: Path-Based (Recommended for Most Teams)

```
s3://my-terraform-state/
  environments/
    dev/
      terraform.tfstate
    staging/
      terraform.tfstate
    prod/
      terraform.tfstate
  shared/
    networking/
      terraform.tfstate
    dns/
      terraform.tfstate
```

```hcl
# Dev backend
terraform {
  backend "s3" {
    bucket = "my-terraform-state"
    key    = "environments/dev/terraform.tfstate"
    # ...
  }
}

# Prod backend
terraform {
  backend "s3" {
    bucket = "my-terraform-state"
    key    = "environments/prod/terraform.tfstate"
    # ...
  }
}
```

### Strategy 2: Workspace-Based

```hcl
terraform {
  backend "s3" {
    bucket               = "my-terraform-state"
    key                  = "app/terraform.tfstate"
    workspace_key_prefix = "environments"
    # ...
  }
}
```

```bash
# Creates: environments/dev/app/terraform.tfstate
terraform workspace new dev

# Creates: environments/prod/app/terraform.tfstate
terraform workspace new prod
```

### Strategy 3: Account-Based (Large Organizations)

```
Account: shared-services (111111111111)
  s3://shared-terraform-state/
    networking/terraform.tfstate
    dns/terraform.tfstate

Account: dev (222222222222)
  s3://dev-terraform-state/
    app/terraform.tfstate
    database/terraform.tfstate

Account: prod (333333333333)
  s3://prod-terraform-state/
    app/terraform.tfstate
    database/terraform.tfstate
```

---

## Reading Remote State from Other Configurations

Sometimes one Terraform project needs outputs from another. The `terraform_remote_state` data source enables this:

```hcl
# In the networking project: outputs VPC ID
output "vpc_id" {
  value = aws_vpc.main.id
}

# In the application project: reads networking state
data "terraform_remote_state" "networking" {
  backend = "s3"

  config = {
    bucket = "my-terraform-state"
    key    = "shared/networking/terraform.tfstate"
    region = "ap-south-1"
  }
}

# Use the VPC ID from the networking project
resource "aws_instance" "web" {
  subnet_id = data.terraform_remote_state.networking.outputs.vpc_id
  # ...
}
```

### Mermaid: Cross-Project State Sharing

```mermaid
flowchart LR
    subgraph NetworkProject["Networking Project"]
        NC["network config<br/>main.tf"] --> NS["State File<br/>networking/terraform.tfstate"]
    end

    subgraph AppProject["Application Project"]
        AD["data terraform_remote_state"] --> AC["app config<br/>main.tf"]
    end

    NS -->|"reads vpc_id,<br/>subnet_ids"| AD

    style NS fill:#FF9800,color:#fff
    style AD fill:#2196F3,color:#fff
```

---

## Migrating from Local to Remote Backend

### Step-by-Step Migration

```bash
# 1. Verify current local state
terraform state list

# 2. Add backend configuration to your .tf files
# (add the backend "s3" block shown above)

# 3. Re-initialize Terraform
terraform init

# Terraform output:
# Initializing the backend...
# Do you want to copy existing state to the new backend?
#   Enter a value: yes

# 4. Verify state is accessible from remote
terraform state list

# 5. Remove the local state file (optional, but recommended)
rm terraform.tfstate
rm terraform.tfstate.backup

# 6. Verify everything still works
terraform plan
# Should show "No changes."
```

---

## Backend Configuration Best Practices

```
+------------------------------------------+--------------------------------------------+
| Practice                                 | Reason                                     |
+------------------------------------------+--------------------------------------------+
| Enable S3 versioning                     | Recover from accidental state corruption   |
| Enable DynamoDB locking                  | Prevent concurrent state modifications     |
| Use KMS encryption                       | Protect secrets stored in state            |
| Block public access on S3 bucket         | State contains sensitive data              |
| Use separate state per environment       | Isolate blast radius of changes            |
| Enable S3 access logging                 | Audit who accessed state and when          |
| Use IAM roles, not long-lived keys       | Reduce credential exposure                 |
| Set bucket lifecycle policy              | Auto-delete old state versions after N days|
| Use partial backend configuration        | Keep secrets out of .tf files              |
+------------------------------------------+--------------------------------------------+
```

### Partial Backend Configuration

Avoid hardcoding bucket names in code; pass them at init time:

```hcl
# backend.tf — only structural config
terraform {
  backend "s3" {
    key     = "app/terraform.tfstate"
    encrypt = true
  }
}
```

```bash
# Pass dynamic values at init time
terraform init \
  -backend-config="bucket=my-state-bucket" \
  -backend-config="region=ap-south-1" \
  -backend-config="dynamodb_table=terraform-locks"

# Or use a file
terraform init -backend-config=backend.hcl
```

```hcl
# backend.hcl (not committed to git)
bucket         = "my-state-bucket"
region         = "ap-south-1"
dynamodb_table = "terraform-locks"
```

---

## Key Takeaways

1. **Remote backends enable team collaboration** — everyone reads and writes the same state, eliminating the "emailed spreadsheet" problem.
2. **State locking prevents corruption** — DynamoDB (AWS), built-in (GCS/Azure), or Terraform Cloud all ensure only one operation runs at a time.
3. **Encryption is non-negotiable** — state files contain passwords, keys, and infrastructure details; encrypt at rest and in transit.
4. **S3 versioning is your undo button** — if state gets corrupted, you can restore any previous version from S3's version history.
5. **Organize state by environment and component** — separate state files limit the blast radius of any single change.
6. **Use partial backend configuration** — keep bucket names and credentials out of committed code by passing them at `terraform init` time.
7. **Cross-project references use `terraform_remote_state`** — one project's outputs become another project's inputs, enabling modular infrastructure.
8. **Force-unlock is a last resort** — only use it after confirming no other operation is running; misuse causes corruption.
