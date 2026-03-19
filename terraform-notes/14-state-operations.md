# Episode 14 — State Operations

## Topic
Hands-on state manipulation commands: `terraform import`, `terraform state mv`, `terraform state rm`, `terraform apply -replace`, `terraform apply -refresh-only`, and `terraform force-unlock`. When and why to use each, with safety guidelines.

---

## WHY THIS MATTERS

There comes a time in every Terraform practitioner's life when the state file does not match reality — and the normal plan/apply cycle cannot fix it. Maybe a resource was created manually in the console and now needs to be brought under Terraform management. Maybe you are refactoring your code and renaming resources. Maybe a colleague's apply crashed midway and left a lock behind.

State operations are the surgical tools for these situations. They let you modify what Terraform knows without touching real infrastructure. But like surgery, they carry risk — a wrong move can cause Terraform to delete resources it should keep, or create duplicates of things that already exist. Understanding when to use each command, and when not to, separates competent Terraform operators from dangerous ones.

---

## Story: Municipal Record Corrections

Think of the Municipal Corporation office in Pune that maintains property records. The building registry maps every property to its owner, tax status, and zoning classification.

Most of the time, new buildings go through the proper process: submit plans, get approval, construction, occupancy certificate, registry entry. This is the normal `terraform apply` workflow — Terraform creates the resource and records it in state.

But the real world is messy:

- **Import**: A building was constructed 20 years ago without municipal records. The owner wants to register it now. An inspector visits, verifies the building exists, and adds it to the registry. This is `terraform import` — bringing an existing resource under management.

- **State mv**: The municipality restructures its records. Ward 15 is split into Ward 15A and 15B. Property 15/301 becomes 15A/301. The building does not move; only its record address changes. This is `terraform state mv` — renaming a resource in state without affecting infrastructure.

- **State rm**: A building is demolished, but the demolition team forgot to update the records. The registry still shows it. A clerk removes the entry. This is `terraform state rm` — removing a resource from state without destroying the real resource.

- **Replace**: A building has structural damage and must be rebuilt. Instead of patching, the municipality orders complete demolition and reconstruction. This is `terraform apply -replace` — forcing recreation of a resource.

- **Refresh**: The annual survey where inspectors walk the ward and update records to match what they actually find. This is `terraform apply -refresh-only`.

- **Force-unlock**: The records room key is stuck in the lock. The previous clerk left for lunch without returning the key. The supervisor uses a master key. This is `terraform force-unlock` — breaking a lock that was not properly released.

---

## Command Reference

### Mermaid: State Operation Decision Tree

```mermaid
flowchart TD
    A["State Problem"] --> B{"What is the situation?"}

    B -->|"Resource exists in cloud<br/>but NOT in Terraform"| C["terraform import"]

    B -->|"Resource name changed<br/>in .tf files"| D["terraform state mv"]

    B -->|"Want to stop managing<br/>a resource WITHOUT<br/>destroying it"| E["terraform state rm"]

    B -->|"Resource is broken<br/>and needs to be<br/>recreated from scratch"| F["terraform apply -replace"]

    B -->|"State is stale<br/>need to sync with<br/>actual cloud state"| G["terraform apply -refresh-only"]

    B -->|"Lock is stuck<br/>no operation is<br/>actually running"| H["terraform force-unlock"]

    B -->|"Need to move resource<br/>to a different state file<br/>(different project)"| I["terraform state mv\n(with -state-out)"]

    C --> C1["Adds to state<br/>Does NOT create resource"]
    D --> D1["Renames in state<br/>Does NOT touch resource"]
    E --> E1["Removes from state<br/>Does NOT destroy resource"]
    F --> F1["Destroys and recreates<br/>the actual resource"]
    G --> G1["Updates state<br/>Does NOT change resources"]
    H --> H1["Releases DynamoDB lock<br/>Does NOT change resources"]

    style C fill:#4CAF50,color:#fff
    style D fill:#2196F3,color:#fff
    style E fill:#FF9800,color:#fff
    style F fill:#f44336,color:#fff
    style G fill:#9C27B0,color:#fff
    style H fill:#795548,color:#fff
```

---

## 1. terraform import

**Purpose**: Bring an existing cloud resource under Terraform management.

**What it does**: Writes the resource's current attributes into the state file. It does NOT generate configuration code.

**Syntax**:
```bash
terraform import <resource_address> <resource_id>
```

### Example: Import an Existing EC2 Instance

```hcl
# Step 1: Write the resource block in your .tf file FIRST
# main.tf
resource "aws_instance" "legacy_server" {
  # These will be filled in after import
  ami           = "ami-0abcdef1234567890"
  instance_type = "t2.micro"

  tags = {
    Name = "LegacyServer"
  }
}
```

```bash
# Step 2: Import the existing instance
terraform import aws_instance.legacy_server i-0abcdef1234567890

# Output:
# aws_instance.legacy_server: Importing from ID "i-0abcdef1234567890"...
# aws_instance.legacy_server: Import prepared!
# aws_instance.legacy_server: Refreshing state...
# Import successful!

# Step 3: Verify the import
terraform state show aws_instance.legacy_server

# Step 4: Run plan to see what differs
terraform plan
# This will show diffs between your .tf file and the actual resource
# Adjust your .tf file until plan shows NO changes

# Step 5: Repeat until plan is clean
terraform plan
# No changes. Your infrastructure matches the configuration.
```

### Import with Terraform 1.5+ (import block)

```hcl
# New declarative import syntax (Terraform >= 1.5)
import {
  to = aws_instance.legacy_server
  id = "i-0abcdef1234567890"
}

resource "aws_instance" "legacy_server" {
  ami           = "ami-0abcdef1234567890"
  instance_type = "t2.micro"
}
```

```bash
# Generate configuration automatically
terraform plan -generate-config-out=generated.tf
```

### Common Import IDs by Resource Type

```
+---------------------------+----------------------------------------+
| Resource Type             | Import ID Format                       |
+---------------------------+----------------------------------------+
| aws_instance              | i-0abcdef1234567890                    |
| aws_s3_bucket             | bucket-name                            |
| aws_security_group        | sg-0abcdef1234567890                   |
| aws_vpc                   | vpc-0abcdef1234567890                  |
| aws_subnet                | subnet-0abcdef1234567890               |
| aws_iam_role              | role-name                              |
| aws_iam_policy            | arn:aws:iam::123456:policy/name        |
| aws_route53_zone          | Z0123456789ABCDEF                      |
| aws_db_instance           | database-identifier                    |
| aws_lambda_function       | function-name                          |
+---------------------------+----------------------------------------+
```

---

## 2. terraform state mv

**Purpose**: Rename a resource in state or move it to a different state file.

**What it does**: Changes the address (name) of a resource in state. The actual cloud resource is untouched.

**Syntax**:
```bash
# Rename within the same state
terraform state mv <old_address> <new_address>

# Move to a different state file
terraform state mv -state-out=other.tfstate <old_address> <new_address>
```

### Example: Renaming a Resource

You refactored your code and renamed `aws_instance.web` to `aws_instance.app_server`:

```bash
# Without state mv, terraform would plan:
#   - destroy aws_instance.web
#   + create aws_instance.app_server
# That would cause downtime!

# Instead, update state to match the new name:
terraform state mv aws_instance.web aws_instance.app_server

# Output:
# Move "aws_instance.web" to "aws_instance.app_server"
# Successfully moved 1 object(s).

# Now plan shows no changes
terraform plan
# No changes. Your infrastructure matches the configuration.
```

### Example: Moving a Resource into a Module

You are refactoring flat code into modules:

```bash
# Before: resource "aws_instance" "web" in root module
# After:  module "compute" { ... } containing aws_instance.web

terraform state mv aws_instance.web module.compute.aws_instance.web

# Move multiple resources into a module
terraform state mv aws_security_group.web module.compute.aws_security_group.web
terraform state mv aws_eip.web module.compute.aws_eip.web
```

### Example: Moving Between State Files

Splitting a monolith into separate state files:

```bash
# Move the database resources to a separate state
terraform state mv -state-out=../database/terraform.tfstate \
  aws_db_instance.main \
  aws_db_instance.main

terraform state mv -state-out=../database/terraform.tfstate \
  aws_db_subnet_group.main \
  aws_db_subnet_group.main
```

### Mermaid: State mv Workflow

```mermaid
flowchart LR
    subgraph Before["Before state mv"]
        S1["State File"]
        R1["aws_instance.web<br/>id: i-abc123"]
    end

    subgraph After["After state mv"]
        S2["State File"]
        R2["aws_instance.app_server<br/>id: i-abc123"]
    end

    subgraph Cloud["Cloud (unchanged)"]
        EC2["EC2 Instance<br/>i-abc123"]
    end

    S1 --> R1
    R1 -.->|"state mv"| R2
    S2 --> R2
    R2 ---|"same ID"| EC2
    R1 ---|"same ID"| EC2
```

---

## 3. terraform state rm

**Purpose**: Remove a resource from state without destroying it in the cloud.

**What it does**: Terraform forgets about the resource. The resource continues to exist in the cloud but is no longer managed.

**Syntax**:
```bash
terraform state rm <resource_address>
```

### Example: Stop Managing a Resource

```bash
# Remove a single resource
terraform state rm aws_instance.legacy_server

# Output:
# Removed aws_instance.legacy_server
# Successfully removed 1 resource instance(s).

# Remove all resources in a module
terraform state rm module.old_network

# After removal, terraform plan will NOT try to destroy the resource
# But if the resource block still exists in .tf files,
# plan will try to CREATE a new one!
# So always remove the resource block from .tf files too.
```

### When to Use state rm

```
+--------------------------------------+-------------------------------------------+
| Scenario                             | Action                                    |
+--------------------------------------+-------------------------------------------+
| Handing resource to another team     | state rm here, import in their project    |
| Resource should not be managed by TF | state rm, remove from .tf files           |
| Splitting a monolith into projects   | state mv -state-out (preferred over rm)   |
| Resource accidentally imported       | state rm to undo the import               |
+--------------------------------------+-------------------------------------------+
```

---

## 4. terraform apply -replace

**Purpose**: Force Terraform to destroy and recreate a specific resource.

**What it does**: Marks a resource for replacement in the next apply. The resource is destroyed and created fresh.

**Syntax**:
```bash
# Modern syntax (Terraform >= 0.15.2)
terraform apply -replace="aws_instance.web"

# Legacy syntax (still works)
terraform taint aws_instance.web
terraform apply
```

### Example: Force Recreation

```bash
# Preview what will happen
terraform plan -replace="aws_instance.web"

# Output:
# Terraform will perform the following actions:
#
#   # aws_instance.web will be replaced, as requested
#   -/+ resource "aws_instance" "web" {
#       ~ id            = "i-old123" -> (known after apply)
#       ~ public_ip     = "54.1.2.3" -> (known after apply)
#         ami           = "ami-0abcdef"
#         instance_type = "t2.micro"
#       }
#
# Plan: 1 to add, 0 to change, 1 to destroy.

# Execute the replacement
terraform apply -replace="aws_instance.web"
```

### When to Use Replace

```
+--------------------------------------+--------------------------------------+
| Scenario                             | Why replace helps                    |
+--------------------------------------+--------------------------------------+
| Instance has corrupted OS/disk       | Fresh start with clean AMI           |
| SSL certificate needs regeneration   | Force new cert creation              |
| Instance metadata is stale           | User data scripts only run on create |
| Debugging: need a clean resource     | Eliminate accumulated state           |
| Provider bug: in-place update fails  | Destroy+create bypasses the bug      |
+--------------------------------------+--------------------------------------+
```

---

## 5. terraform apply -refresh-only

**Purpose**: Update the state file to match the actual cloud resources without making any changes to infrastructure.

**What it does**: Reads every resource from the cloud provider and updates state with current values. Does NOT change any infrastructure.

**Syntax**:
```bash
# Preview what state changes will be made
terraform plan -refresh-only

# Apply the state refresh
terraform apply -refresh-only
```

### Example: Detecting and Recording Drift

```bash
terraform plan -refresh-only

# Output:
# Note: Objects have changed outside of Terraform
#
# Terraform detected the following changes made outside of Terraform
# since the last "terraform apply":
#
#   # aws_instance.web has been changed
#   ~ resource "aws_instance" "web" {
#         id            = "i-0abcdef"
#       ~ instance_type = "t2.micro" -> "t2.small"     # changed externally!
#       ~ tags          = {
#           + "ManualTag" = "added-in-console"          # new tag added!
#         }
#     }
#
# This is a refresh-only plan, so Terraform will not take any actions
# to undo these. If you were expecting these changes then you can apply
# this plan to record the updated values in the Terraform state without
# changing any remote objects.

terraform apply -refresh-only
# State is now updated to reflect the real instance_type and tags
```

### Difference: refresh-only vs normal plan

```
+------------------------------+-------------------------------------------+
| terraform plan               | terraform plan -refresh-only              |
+------------------------------+-------------------------------------------+
| Shows planned CHANGES to     | Shows detected DRIFT from                 |
| infrastructure               | external changes                          |
|                              |                                           |
| Will modify/create/destroy   | Will ONLY update state                    |
| resources on apply           | No infrastructure changes on apply        |
|                              |                                           |
| Enforces config as truth     | Records reality as truth                  |
+------------------------------+-------------------------------------------+
```

---

## 6. terraform force-unlock

**Purpose**: Manually release a stuck state lock.

**What it does**: Removes the lock record from the lock store (e.g., DynamoDB). Does NOT modify state or infrastructure.

**Syntax**:
```bash
terraform force-unlock <lock_id>
```

### Example: Releasing a Stuck Lock

```bash
# You run plan and get this error:
terraform plan

# Error: Error locking state: Error acquiring the state lock
#
# Terraform acquires a state lock to protect the state from being written
# by multiple users at the same time. Please resolve the issue above and
# try again.
#
# Lock Info:
#   ID:        f2a1b3c4-d5e6-7890-abcd-ef1234567890
#   Path:      my-bucket/env/dev/terraform.tfstate
#   Operation: OperationTypeApply
#   Who:       alice@dev-laptop
#   Version:   1.6.3
#   Created:   2024-01-15 14:30:00.123456 +0000 UTC

# Step 1: Verify with Alice that she is NOT running terraform
# Step 2: If confirmed no active operation, force unlock
terraform force-unlock f2a1b3c4-d5e6-7890-abcd-ef1234567890

# Terraform will ask for confirmation:
# Do you really want to force-unlock?
#   Terraform will remove the lock on the remote state.
#   This will allow local Terraform commands to modify this state, even though it
#   may still be in use. Only 'yes' will be accepted to confirm.
# Enter a value: yes
# Terraform state has been successfully unlocked!
```

### Mermaid: Force Unlock Safety Checklist

```mermaid
flowchart TD
    A["Lock error encountered"] --> B{"Is someone actively\nrunning Terraform?"}
    B -->|"Yes"| C["WAIT for them to finish\nDo NOT force-unlock"]
    B -->|"No / Unknown"| D{"Can you contact\nthe lock holder?"}
    D -->|"Yes"| E["Ask them to verify\nno active operation"]
    D -->|"No"| F{"Has enough time\npassed? (>30 min)"}
    E -->|"Confirmed idle"| G["Safe to force-unlock"]
    F -->|"Yes"| G
    F -->|"No"| H["Wait longer\nor investigate"]
    G --> I["terraform force-unlock LOCK_ID"]
    I --> J["Verify with terraform plan"]

    style C fill:#f44336,color:#fff
    style G fill:#4CAF50,color:#fff
    style H fill:#FF9800,color:#fff
```

---

## Safety Guidelines

### Before Any State Operation

```bash
# ALWAYS back up state first
terraform state pull > state-backup-$(date +%Y%m%d-%H%M%S).json

# Verify what is currently in state
terraform state list

# Check the specific resource you plan to modify
terraform state show <resource_address>
```

### Risk Assessment

```
+----------------------------+--------+---------------------------------------+
| Operation                  | Risk   | Reversible?                           |
+----------------------------+--------+---------------------------------------+
| terraform state list/show  | None   | Read-only                             |
| terraform state pull       | None   | Read-only                             |
| terraform apply -refresh   | Low    | Only updates state, not infra         |
| terraform import           | Low    | Undo with state rm                    |
| terraform state mv         | Medium | Can mv back, but verify carefully     |
| terraform state rm         | Medium | Resource orphaned; re-import needed   |
| terraform apply -replace   | High   | Resource destroyed and recreated      |
| terraform force-unlock     | High   | Can cause corruption if misused       |
+----------------------------+--------+---------------------------------------+
```

### The Golden Rules

1. **Always back up state** before any state operation.
2. **Always run `terraform plan`** after a state operation to verify the result.
3. **Never `force-unlock`** without confirming no active operations.
4. **Never `state rm`** without also removing the resource block from `.tf` files (or it will be recreated).
5. **Never manually edit** the `terraform.tfstate` JSON file.

---

## Combining Operations: Real-World Scenarios

### Scenario 1: Refactoring Resource Names

```bash
# 1. Back up state
terraform state pull > backup.json

# 2. Rename in state
terraform state mv aws_instance.web aws_instance.application

# 3. Update .tf files to use the new name

# 4. Verify
terraform plan
# Should show: No changes
```

### Scenario 2: Adopting Manually Created Resources

```bash
# 1. Write the resource block in .tf files
# 2. Import the resource
terraform import aws_s3_bucket.logs my-app-logs-bucket

# 3. Check what differs
terraform plan

# 4. Adjust .tf files to match actual resource settings
# 5. Repeat until plan is clean
terraform plan
# No changes
```

### Scenario 3: Splitting a Monolith

```bash
# 1. Back up state
terraform state pull > monolith-backup.json

# 2. Move database resources to new state
terraform state mv -state-out=../database/terraform.tfstate \
  aws_db_instance.main aws_db_instance.main
terraform state mv -state-out=../database/terraform.tfstate \
  aws_db_subnet_group.main aws_db_subnet_group.main

# 3. Move the .tf code to the database project

# 4. Verify both projects
cd ../database && terraform plan   # No changes
cd ../app && terraform plan        # No changes
```

### Scenario 4: Recovering from a Bad Apply

```bash
# Apply crashed midway, lock is stuck
# 1. Verify no active operation
# 2. Force unlock
terraform force-unlock <lock-id>

# 3. Refresh state to see what actually exists
terraform apply -refresh-only

# 4. Plan to see what still needs to happen
terraform plan

# 5. Apply to complete the operation
terraform apply
```

---

## Command Quick Reference

```bash
# --- Read-only operations ---
terraform state list                           # List all resources
terraform state list module.network            # List resources in a module
terraform state show aws_instance.web          # Show resource details
terraform state pull                           # Download state as JSON
terraform state pull | jq '.resources | length' # Count resources

# --- Modification operations ---
terraform import aws_instance.web i-abc123     # Import existing resource
terraform state mv aws_instance.a aws_instance.b  # Rename resource
terraform state rm aws_instance.old            # Remove from state
terraform state push backup.tfstate            # Upload local state to remote

# --- Infrastructure operations ---
terraform apply -replace="aws_instance.web"    # Force recreate
terraform apply -refresh-only                  # Sync state with reality

# --- Lock operations ---
terraform force-unlock <lock-id>               # Release stuck lock
```

---

## Key Takeaways

1. **`terraform import` brings existing resources under management** — the resource must already have a matching resource block in your `.tf` files; import only updates state, not code.
2. **`terraform state mv` prevents destroy-and-recreate during refactoring** — when you rename a resource in code, use state mv to update the mapping without touching infrastructure.
3. **`terraform state rm` orphans a resource on purpose** — the resource stays in the cloud but Terraform forgets about it; always remove the corresponding `.tf` code too.
4. **`terraform apply -replace` forces a fresh start** — use it when in-place updates cannot fix a broken resource; it destroys then creates.
5. **`terraform apply -refresh-only` detects drift** — it updates state to match the cloud without making infrastructure changes; use it to audit external modifications.
6. **`terraform force-unlock` is dangerous** — only use it when you are certain no other Terraform process is running against the same state.
7. **Always back up state** before performing any state modification.
8. **Always run `terraform plan` after** any state operation to verify the result matches your expectations.
