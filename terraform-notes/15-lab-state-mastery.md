# Episode 15 — LAB: State Mastery

## Topic
Hands-on lab covering state file inspection, importing an existing resource, migrating from local to S3 backend, and simulating a state lock conflict.

---

## WHY THIS MATTERS

Reading about state operations is not enough. The only way to build confidence with `terraform import`, state migration, and lock management is to do them with real resources. Mistakes in production state management can orphan resources (costing money), corrupt state (causing outages), or create duplicate infrastructure. This lab gives you a safe environment to make those mistakes, understand the consequences, and develop the muscle memory to handle them in production.

By the end of this lab, you will have:
- Opened and understood a real state file at the JSON level
- Imported a pre-existing AWS resource into Terraform management
- Migrated state from local disk to an S3 remote backend
- Witnessed what happens when two processes fight over a state lock

---

## Story: The Apprentice Patwari

Recall the Patwari from Episode 12 — the village land records officer. Today, his apprentice Kiran is being trained. The senior Patwari does not start with theory. He hands Kiran the actual register and says:

"First, read it. Understand every column. Then I will take you to the village to find a building that is not in the register. You will survey it and add it. After that, we will move the register from this rusty cabinet to the new government vault. And finally, I will show you what happens when two people try to write in the register at the same time."

This lab follows Kiran's training day, step by step.

---

## Prerequisites

1. **Terraform >= 1.5** installed
   ```bash
   terraform version
   ```

2. **AWS CLI configured** with credentials
   ```bash
   aws sts get-caller-identity
   ```

3. **jq installed** for JSON parsing
   ```bash
   jq --version
   # If not installed: brew install jq (macOS) or sudo apt install jq (Linux)
   ```

4. **Two terminal windows** (needed for Exercise 4)

5. **Lab working directory**
   ```bash
   mkdir -p ~/terraform-labs/lab-15-state
   cd ~/terraform-labs/lab-15-state
   ```

---

## Mermaid: Lab Exercise Flow

```mermaid
flowchart TD
    A["Exercise 1<br/>Inspect State JSON"] --> B["Exercise 2<br/>Import Existing Resource"]
    B --> C["Exercise 3<br/>Migrate to S3 Backend"]
    C --> D["Exercise 4<br/>Simulate Lock Conflict"]
    D --> E["Cleanup"]

    style A fill:#4CAF50,color:#fff
    style B fill:#2196F3,color:#fff
    style C fill:#FF9800,color:#fff
    style D fill:#f44336,color:#fff
    style E fill:#795548,color:#fff
```

---

## Exercise 1: Inspect State JSON

**Goal**: Create a small deployment, then explore the state file structure at the JSON level.

### Step 1: Create the Configuration

```hcl
# main.tf
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "ap-south-1"
}

resource "aws_s3_bucket" "lab_bucket" {
  bucket = "terraform-lab15-${random_id.suffix.hex}"

  tags = {
    Name        = "Lab15-StateMastery"
    Environment = "lab"
    ManagedBy   = "terraform"
  }
}

resource "random_id" "suffix" {
  byte_length = 4
}

resource "aws_s3_bucket_versioning" "lab_bucket" {
  bucket = aws_s3_bucket.lab_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

output "bucket_name" {
  value = aws_s3_bucket.lab_bucket.bucket
}

output "bucket_arn" {
  value = aws_s3_bucket.lab_bucket.arn
}
```

### Step 2: Deploy

```bash
terraform init
terraform apply -auto-approve
```

### Step 3: Explore the State File

```bash
# View the full state file (it is just JSON)
cat terraform.tfstate | jq '.'

# Check the state format version and Terraform version
cat terraform.tfstate | jq '{version: .version, terraform_version: .terraform_version, serial: .serial, lineage: .lineage}'

# Expected output similar to:
# {
#   "version": 4,
#   "terraform_version": "1.6.3",
#   "serial": 3,
#   "lineage": "abc123-def456-..."
# }
```

### Step 4: Inspect Resources in State

```bash
# Count how many resources are in state
cat terraform.tfstate | jq '.resources | length'
# Expected: 3 (random_id, s3_bucket, s3_bucket_versioning)

# List all resource types and names
cat terraform.tfstate | jq '.resources[] | {mode, type, name}'

# Expected output:
# { "mode": "managed", "type": "random_id", "name": "suffix" }
# { "mode": "managed", "type": "aws_s3_bucket", "name": "lab_bucket" }
# { "mode": "managed", "type": "aws_s3_bucket_versioning", "name": "lab_bucket" }

# View the S3 bucket's attributes
cat terraform.tfstate | jq '.resources[] | select(.type == "aws_s3_bucket") | .instances[0].attributes'

# View just the bucket name and ARN
cat terraform.tfstate | jq '.resources[] | select(.type == "aws_s3_bucket") | .instances[0].attributes | {bucket, arn, id}'
```

### Step 5: Inspect Outputs in State

```bash
# View outputs stored in state
cat terraform.tfstate | jq '.outputs'

# Compare with terraform output command
terraform output
terraform output bucket_name
```

### Step 6: Use terraform state Commands

```bash
# List all resources (cleaner than jq)
terraform state list

# Show detailed info for the bucket
terraform state show aws_s3_bucket.lab_bucket

# Pull state as JSON (same as reading the file, but works with remote state too)
terraform state pull | jq '.serial'
```

### Step 7: Observe Serial Number Changes

```bash
# Record current serial
cat terraform.tfstate | jq '.serial'

# Make a no-op apply (adds a tag)
# First, add a tag to the bucket resource:
# tags = { ..., "Lab" = "exercise1" }
# Then apply:
terraform apply -auto-approve

# Check serial again — it should have incremented
cat terraform.tfstate | jq '.serial'
```

### Checkpoint Questions

Answer these before moving on:
1. What is the `lineage` field? Why does it exist?
2. How many `instances` does the `random_id` resource have?
3. What happens to the `serial` number after each apply?
4. Can you find the actual bucket name in the state JSON?

---

## Exercise 2: Import an Existing Resource

**Goal**: Create an S3 bucket manually via AWS CLI, then import it into Terraform management.

### Step 1: Create a Bucket Outside Terraform

```bash
# Create a bucket using AWS CLI (not Terraform)
aws s3api create-bucket \
  --bucket terraform-lab15-manual-$(date +%s) \
  --region ap-south-1 \
  --create-bucket-configuration LocationConstraint=ap-south-1

# Save the bucket name for later
MANUAL_BUCKET=$(aws s3 ls | grep terraform-lab15-manual | awk '{print $3}')
echo "Manual bucket: $MANUAL_BUCKET"

# Add some tags to it
aws s3api put-bucket-tagging \
  --bucket $MANUAL_BUCKET \
  --tagging 'TagSet=[{Key=CreatedBy,Value=manual},{Key=Purpose,Value=import-lab}]'

# Verify the bucket exists
aws s3api get-bucket-tagging --bucket $MANUAL_BUCKET
```

### Step 2: Verify Terraform Does Not Know About It

```bash
terraform state list
# The manual bucket is NOT in this list — Terraform does not manage it
```

### Step 3: Write the Resource Block

```hcl
# Add to main.tf

resource "aws_s3_bucket" "imported_bucket" {
  bucket = "REPLACE_WITH_MANUAL_BUCKET_NAME"

  tags = {
    CreatedBy = "manual"
    Purpose   = "import-lab"
    ManagedBy = "terraform"  # We will add this new tag
  }
}
```

Replace `REPLACE_WITH_MANUAL_BUCKET_NAME` with the actual bucket name from Step 1.

### Step 4: Import the Resource

```bash
# Import syntax: terraform import <resource_address> <bucket_name>
terraform import aws_s3_bucket.imported_bucket $MANUAL_BUCKET

# Expected output:
# aws_s3_bucket.imported_bucket: Importing from ID "terraform-lab15-manual-..."
# aws_s3_bucket.imported_bucket: Import prepared!
# aws_s3_bucket.imported_bucket: Refreshing state...
# Import successful!
```

### Step 5: Verify Import

```bash
# Check state now includes the imported bucket
terraform state list
# Should now show: aws_s3_bucket.imported_bucket

# Show the imported resource details
terraform state show aws_s3_bucket.imported_bucket

# Count resources in state
cat terraform.tfstate | jq '.resources | length'
# Should be 4 now (random_id + original bucket + versioning + imported bucket)
```

### Step 6: Align Configuration with Reality

```bash
# Run plan to see what differs
terraform plan

# You will likely see diffs — your .tf file may not perfectly match
# the actual bucket settings. Adjust your .tf until plan is clean.

# Common things to adjust:
# - force_destroy attribute
# - exact tag values
# - bucket prefix vs full name
```

### Step 7: Apply to Add the New Tag

```bash
# Your config adds ManagedBy=terraform, which the manual bucket did not have
terraform apply -auto-approve

# Verify the tag was added
aws s3api get-bucket-tagging --bucket $MANUAL_BUCKET
# Should now include ManagedBy=terraform
```

### Mermaid: Import Workflow

```mermaid
sequenceDiagram
    participant You
    participant TF as Terraform
    participant State as State File
    participant AWS as AWS

    Note over AWS: Bucket already exists<br/>(created manually)
    You->>TF: Write resource block in .tf
    You->>TF: terraform import bucket_addr bucket_name
    TF->>AWS: Read bucket attributes
    AWS-->>TF: Return all bucket details
    TF->>State: Write resource to state
    TF-->>You: Import successful!
    You->>TF: terraform plan
    TF->>TF: Compare .tf vs state
    TF-->>You: Show diffs (if any)
    You->>You: Adjust .tf to match
    You->>TF: terraform plan
    TF-->>You: No changes (clean!)
```

---

## Exercise 3: Migrate to S3 Remote Backend

**Goal**: Move the local state file to an S3 remote backend with DynamoDB locking.

### Step 1: Create Backend Infrastructure

```bash
# Create a SEPARATE bucket for state storage (not the lab buckets!)
STATE_BUCKET="terraform-state-lab15-$(date +%s)"
echo "State bucket: $STATE_BUCKET"

aws s3api create-bucket \
  --bucket $STATE_BUCKET \
  --region ap-south-1 \
  --create-bucket-configuration LocationConstraint=ap-south-1

# Enable versioning on the state bucket
aws s3api put-bucket-versioning \
  --bucket $STATE_BUCKET \
  --versioning-configuration Status=Enabled

# Create DynamoDB table for locking
aws dynamodb create-table \
  --table-name terraform-lab15-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region ap-south-1

# Wait for table to be active
aws dynamodb wait table-exists --table-name terraform-lab15-locks --region ap-south-1
echo "DynamoDB table is ready"
```

### Step 2: Record Current Local State

```bash
# Save a backup of local state
cp terraform.tfstate terraform.tfstate.pre-migration

# Note the serial number
cat terraform.tfstate | jq '.serial'

# Note the resource count
terraform state list | wc -l
```

### Step 3: Add Backend Configuration

```hcl
# Add to main.tf (inside the terraform block)
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  required_version = ">= 1.5.0"

  backend "s3" {
    bucket         = "REPLACE_WITH_STATE_BUCKET_NAME"
    key            = "lab15/terraform.tfstate"
    region         = "ap-south-1"
    encrypt        = true
    dynamodb_table = "terraform-lab15-locks"
  }
}
```

Replace `REPLACE_WITH_STATE_BUCKET_NAME` with the actual state bucket name.

### Step 4: Reinitialize to Migrate

```bash
terraform init

# Terraform will detect the backend change and ask:
# "Do you want to copy existing state to the new backend?"
# Answer: yes

# Expected output:
# Initializing the backend...
# Acquiring state lock. This may take a few moments...
# Successfully configured the backend "s3"! Terraform will automatically
# use this backend unless the backend configuration changes.
```

### Step 5: Verify Migration

```bash
# The local state file should now be empty or gone
# But Terraform can still list resources (from S3)
terraform state list

# Verify the state file exists in S3
aws s3 ls s3://$STATE_BUCKET/lab15/

# Download and inspect the remote state
terraform state pull | jq '.serial'

# Confirm plan shows no changes
terraform plan
# No changes. Infrastructure is up-to-date.
```

### Step 6: Clean Up Local State

```bash
# The local state file is now a leftover — safe to remove
rm -f terraform.tfstate
rm -f terraform.tfstate.backup

# State is fully remote now
terraform state list
# Still works! Reading from S3.
```

### Mermaid: Migration Process

```mermaid
flowchart LR
    subgraph Before["Before Migration"]
        LOCAL["Local File<br/>terraform.tfstate<br/>serial: 7"]
    end

    subgraph Migration["terraform init"]
        COPY["Copy state<br/>to S3"]
    end

    subgraph After["After Migration"]
        S3["S3 Bucket<br/>lab15/terraform.tfstate<br/>serial: 7"]
        DDB["DynamoDB<br/>terraform-lab15-locks"]
    end

    LOCAL --> COPY
    COPY --> S3
    S3 ---|"locking"| DDB
```

---

## Exercise 4: Simulate Lock Conflict

**Goal**: Observe what happens when two Terraform processes try to modify state simultaneously.

### Step 1: Create a Long-Running Change

Add a resource that takes time to create (we will use a sleep-based `null_resource`):

```hcl
# Add to main.tf
resource "null_resource" "slow_operation" {
  provisioner "local-exec" {
    command = "echo 'Starting slow operation...' && sleep 30 && echo 'Done!'"
  }

  triggers = {
    always_run = timestamp()
  }
}
```

```bash
# Make sure null provider is available
terraform init -upgrade
```

### Step 2: Start Apply in Terminal 1

```bash
# Terminal 1: Start the slow apply
terraform apply -auto-approve
# This will acquire the lock and hold it for ~30 seconds
```

### Step 3: Immediately Try Plan in Terminal 2

```bash
# Terminal 2: While Terminal 1 is still running...
terraform plan

# Expected error:
# Error: Error acquiring the state lock
#
# Terraform acquires a state lock to protect the state from being written
# by multiple users at the same time. Please resolve the issue above and
# try again. For most commands, you can disable locking with the
# "-lock=false" flag, but this is not recommended.
#
# Lock Info:
#   ID:        <uuid>
#   Path:      <bucket>/lab15/terraform.tfstate
#   Operation: OperationTypeApply
#   Who:       <your-username>@<your-hostname>
#   Version:   1.6.3
#   Created:   <timestamp>
```

### Step 4: Observe the Lock in DynamoDB

```bash
# While the lock is held, query DynamoDB
aws dynamodb scan --table-name terraform-lab15-locks --region ap-south-1

# You will see the lock record with all the info shown in the error message
# The LockID matches the state file path
```

### Step 5: Wait for Terminal 1 to Finish

Once Terminal 1's apply completes (after ~30 seconds), the lock is released.

```bash
# Terminal 2: Try plan again
terraform plan
# Now it works! The lock was released.
```

### Step 6: Test force-unlock (Optional Advanced)

```bash
# Start another slow apply in Terminal 1
terraform apply -auto-approve

# In Terminal 2, get the lock ID from the error message
terraform plan
# Copy the ID from the error: "ID: <uuid>"

# Force unlock (while Terminal 1 is still running!)
terraform force-unlock <lock-id>
# Answer: yes

# WARNING: This is dangerous in production!
# Terminal 1 may now corrupt state if it writes after the lock is released.
```

### Mermaid: Lock Conflict Scenario

```mermaid
sequenceDiagram
    participant T1 as Terminal 1 (apply)
    participant DDB as DynamoDB
    participant T2 as Terminal 2 (plan)

    T1->>DDB: Acquire lock
    DDB-->>T1: Lock granted (ID: abc-123)
    Note over T1: Running apply...<br/>(holding lock)

    T2->>DDB: Acquire lock
    DDB-->>T2: DENIED - Lock held

    Note over T2: Error displayed:<br/>"Error acquiring state lock"

    Note over T1: Apply completes
    T1->>DDB: Release lock
    DDB-->>T1: Lock released

    T2->>DDB: Acquire lock (retry)
    DDB-->>T2: Lock granted (ID: def-456)
    Note over T2: Plan runs successfully
    T2->>DDB: Release lock
```

---

## Bonus: State File Forensics

Use these queries to analyze any state file:

```bash
# Total number of managed resources
terraform state pull | jq '[.resources[] | select(.mode == "managed")] | length'

# Total number of data sources
terraform state pull | jq '[.resources[] | select(.mode == "data")] | length'

# List all resource types used
terraform state pull | jq '[.resources[].type] | unique | sort'

# Find resources by provider
terraform state pull | jq '.resources[] | select(.provider | contains("aws")) | {type, name}'

# Find resources with specific tags
terraform state pull | jq '.resources[] | select(.instances[0].attributes.tags.Environment == "lab") | {type, name}'

# Show dependency graph (if recorded)
terraform state pull | jq '.resources[].instances[0].dependencies // empty'

# Compare resource count between state and config
echo "State resources: $(terraform state list | wc -l)"
echo "Config resources: $(grep -c 'resource "' *.tf)"
```

---

## Cleanup

```bash
# Step 1: Destroy all managed resources
terraform destroy -auto-approve

# Step 2: Delete the manually created bucket (if not already imported/destroyed)
aws s3 rb s3://$MANUAL_BUCKET --force 2>/dev/null

# Step 3: Delete the state bucket
# First, remove all versions
aws s3api list-object-versions --bucket $STATE_BUCKET --query 'Versions[].{Key:Key,VersionId:VersionId}' --output json | \
  jq -c '.[]' | while read obj; do
    KEY=$(echo $obj | jq -r '.Key')
    VID=$(echo $obj | jq -r '.VersionId')
    aws s3api delete-object --bucket $STATE_BUCKET --key "$KEY" --version-id "$VID"
  done

aws s3api list-object-versions --bucket $STATE_BUCKET --query 'DeleteMarkers[].{Key:Key,VersionId:VersionId}' --output json | \
  jq -c '.[]' | while read obj; do
    KEY=$(echo $obj | jq -r '.Key')
    VID=$(echo $obj | jq -r '.VersionId')
    aws s3api delete-object --bucket $STATE_BUCKET --key "$KEY" --version-id "$VID"
  done

aws s3 rb s3://$STATE_BUCKET

# Step 4: Delete the DynamoDB table
aws dynamodb delete-table --table-name terraform-lab15-locks --region ap-south-1

# Step 5: Clean up local files
cd ~
rm -rf ~/terraform-labs/lab-15-state

echo "Cleanup complete!"
```

---

## Key Takeaways

1. **The state file is readable JSON** — understanding its structure (version, serial, lineage, resources, instances, attributes) lets you debug problems that the CLI cannot surface.
2. **`terraform import` bridges manual and managed infrastructure** — import the resource, align the config to match, then manage it normally going forward.
3. **State migration is seamless** — `terraform init` detects backend changes and offers to copy state automatically; always verify with `terraform plan` afterward.
4. **State locking prevents concurrent corruption** — DynamoDB (for S3 backend) ensures only one operation runs at a time; the error message tells you who holds the lock.
5. **`force-unlock` is a last resort** — only use it after confirming the lock holder is truly not running; misuse can corrupt state.
6. **Back up state before every state operation** — `terraform state pull > backup.json` takes two seconds and can save hours of recovery work.
7. **jq is your best friend for state inspection** — combine it with `terraform state pull` for powerful queries against local or remote state.
8. **Practice in a lab before production** — every state operation has consequences; build confidence here before touching real infrastructure.
