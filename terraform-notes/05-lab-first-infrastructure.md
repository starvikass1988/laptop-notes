# File 05: Lab — Your First Infrastructure

**Topic:** LAB: Install Terraform, Configure AWS Credentials, Create an S3 Bucket, Modify It, Destroy It

**WHY THIS MATTERS:** Theory without practice is incomplete. This lab takes you through the complete Terraform lifecycle on real AWS infrastructure. You will install Terraform, configure credentials, create an S3 bucket, modify it, observe how Terraform handles changes, and cleanly destroy everything. By the end, you will have muscle memory for the init-plan-apply-destroy cycle that you will use daily.

---

## Prerequisites

Before starting this lab, ensure you have the following:

### 1. An AWS Account

- Free tier is sufficient for this lab
- If you do not have one, create an account at https://aws.amazon.com/
- Estimated cost for this lab: $0.00 (S3 bucket creation is free, we delete everything at the end)

### 2. AWS CLI Installed

```bash
# Check if AWS CLI is installed
# SYNTAX
aws --version

# EXPECTED OUTPUT
aws-cli/2.15.10 Python/3.11.6 Darwin/23.2.0 source/arm64 prompt/off
```

If not installed:

```bash
# macOS
# SYNTAX
brew install awscli

# Linux
# SYNTAX
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install

# Windows
# Download and run: https://awscli.amazonaws.com/AWSCLIV2.msi
```

### 3. AWS IAM Credentials

You need an IAM user with programmatic access. For this lab, the user needs:
- `AmazonS3FullAccess` policy (or create a custom policy with limited S3 permissions)

```bash
# SYNTAX — configure AWS credentials
aws configure

# EXPECTED INTERACTION
AWS Access Key ID [None]: AKIAIOSFODNN7EXAMPLE
AWS Secret Access Key [None]: wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY
Default region name [None]: us-east-1
Default output format [None]: json
```

```bash
# Verify credentials work
# SYNTAX
aws sts get-caller-identity

# EXPECTED OUTPUT
{
    "UserId": "AIDAIOSFODNN7EXAMPLE",
    "Account": "123456789012",
    "Arn": "arn:aws:iam::123456789012:user/terraform-lab-user"
}
```

### 4. Terraform Installed

```bash
# macOS (Homebrew)
# SYNTAX
brew tap hashicorp/tap
brew install hashicorp/tap/terraform

# Linux (Ubuntu/Debian)
# SYNTAX
wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install terraform

# Verify installation
# SYNTAX
terraform version

# EXPECTED OUTPUT
Terraform v1.7.4
on darwin_arm64
```

### 5. A Text Editor

- VS Code with the HashiCorp Terraform extension (recommended)
- Or any text editor you are comfortable with

### 6. A Terminal

- macOS: Terminal.app or iTerm2
- Linux: Any terminal emulator
- Windows: PowerShell, Git Bash, or WSL

---

## Exercise 1: Project Setup

### Step 1.1: Create a Project Directory

```bash
# SYNTAX
mkdir -p ~/terraform-labs/lab-01-s3-bucket
cd ~/terraform-labs/lab-01-s3-bucket

# EXPECTED OUTPUT
# (no output — directory created)
```

### Step 1.2: Create the Provider Configuration

Create a file called `providers.tf`:

```hcl
# providers.tf — Provider configuration

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      ManagedBy = "Terraform"
      Lab       = "01-s3-bucket"
    }
  }
}
```

### Step 1.3: Initialize the Project

```bash
# SYNTAX
terraform init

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

You may now begin working with Terraform. Try running "terraform plan" to see
any changes that are required for your infrastructure.
```

### Step 1.4: Verify the Directory Structure

```bash
# SYNTAX
ls -la

# EXPECTED OUTPUT
total 24
drwxr-xr-x  5 user  staff   160 Jan 15 10:00 .
drwxr-xr-x  3 user  staff    96 Jan 15 09:58 ..
drwxr-xr-x  3 user  staff    96 Jan 15 10:00 .terraform
-rw-r--r--  1 user  staff  1234 Jan 15 10:00 .terraform.lock.hcl
-rw-r--r--  1 user  staff   312 Jan 15 09:59 providers.tf
```

---

## Exercise 2: Create an S3 Bucket

### Step 2.1: Create the Main Configuration

Create a file called `main.tf`:

```hcl
# main.tf — S3 Bucket configuration

# Generate a random suffix to ensure bucket name is globally unique
resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# Create the S3 bucket
resource "aws_s3_bucket" "lab_bucket" {
  bucket = "terraform-lab-${random_id.bucket_suffix.hex}"

  tags = {
    Name        = "Terraform Lab Bucket"
    Environment = "learning"
    Purpose     = "First Terraform lab exercise"
  }
}
```

### Step 2.2: Add the Random Provider

Since we used the `random_id` resource, we need the random provider. Update `providers.tf`:

```hcl
# providers.tf — Provider configuration (updated)

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      ManagedBy = "Terraform"
      Lab       = "01-s3-bucket"
    }
  }
}
```

### Step 2.3: Create Outputs

Create a file called `outputs.tf`:

```hcl
# outputs.tf — Output values

output "bucket_name" {
  description = "The name of the S3 bucket"
  value       = aws_s3_bucket.lab_bucket.bucket
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket"
  value       = aws_s3_bucket.lab_bucket.arn
}

output "bucket_region" {
  description = "The region of the S3 bucket"
  value       = aws_s3_bucket.lab_bucket.region
}

output "bucket_domain_name" {
  description = "The domain name of the S3 bucket"
  value       = aws_s3_bucket.lab_bucket.bucket_domain_name
}
```

### Step 2.4: Re-Initialize (We Added a New Provider)

```bash
# SYNTAX
terraform init

# EXPECTED OUTPUT
Initializing the backend...

Initializing provider plugins...
- Reusing previous version of hashicorp/aws from the dependency lock file
- Finding hashicorp/random versions matching "~> 3.6"...
- Using previously-installed hashicorp/aws v5.31.0
- Installing hashicorp/random v3.6.0...
- Installed hashicorp/random v3.6.0 (signed by HashiCorp)

Terraform has made some changes to the provider dependency selections recorded
in the .terraform.lock.hcl file. Review those changes and commit them to your
version control system if they represent changes you intended to make.

Terraform has been successfully initialized!
```

### Step 2.5: Format and Validate

```bash
# SYNTAX — format all files
terraform fmt

# EXPECTED OUTPUT
# (lists any files that were reformatted, or no output if already formatted)
```

```bash
# SYNTAX — validate configuration
terraform validate

# EXPECTED OUTPUT
Success! The configuration is valid.
```

### Step 2.6: Plan

```bash
# SYNTAX
terraform plan

# EXPECTED OUTPUT
Terraform used the selected providers to generate the following execution
plan. Resource actions are indicated with the following symbols:
  + create

Terraform will perform the following actions:

  # random_id.bucket_suffix will be created
  + resource "random_id" "bucket_suffix" {
      + b64_std     = (known after apply)
      + b64_url     = (known after apply)
      + byte_length = 4
      + dec         = (known after apply)
      + hex         = (known after apply)
      + id          = (known after apply)
    }

  # aws_s3_bucket.lab_bucket will be created
  + resource "aws_s3_bucket" "lab_bucket" {
      + acceleration_status         = (known after apply)
      + acl                         = (known after apply)
      + arn                         = (known after apply)
      + bucket                      = (known after apply)
      + bucket_domain_name          = (known after apply)
      + bucket_prefix               = (known after apply)
      + bucket_regional_domain_name = (known after apply)
      + force_destroy               = false
      + hosted_zone_id              = (known after apply)
      + id                          = (known after apply)
      + object_lock_enabled         = (known after apply)
      + policy                      = (known after apply)
      + region                      = (known after apply)
      + request_payer               = (known after apply)
      + tags                        = {
          + "Environment" = "learning"
          + "Name"        = "Terraform Lab Bucket"
          + "Purpose"     = "First Terraform lab exercise"
        }
      + tags_all                    = {
          + "Environment" = "learning"
          + "Lab"         = "01-s3-bucket"
          + "ManagedBy"   = "Terraform"
          + "Name"        = "Terraform Lab Bucket"
          + "Purpose"     = "First Terraform lab exercise"
        }
      + website_domain              = (known after apply)
      + website_endpoint            = (known after apply)
    }

Plan: 2 to add, 0 to change, 0 to destroy.

Changes to Outputs:
  + bucket_arn         = (known after apply)
  + bucket_domain_name = (known after apply)
  + bucket_name        = (known after apply)
  + bucket_region      = (known after apply)
```

**Review the plan carefully.** You should see:
- 2 resources to add: `random_id.bucket_suffix` and `aws_s3_bucket.lab_bucket`
- 0 to change, 0 to destroy
- 4 new outputs

### Step 2.7: Apply

```bash
# SYNTAX
terraform apply

# EXPECTED INTERACTION
Plan: 2 to add, 0 to change, 0 to destroy.

Do you want to perform these actions?
  Terraform will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value: yes

# EXPECTED OUTPUT
random_id.bucket_suffix: Creating...
random_id.bucket_suffix: Creation complete after 0s [id=q80cXA]
aws_s3_bucket.lab_bucket: Creating...
aws_s3_bucket.lab_bucket: Creation complete after 2s [id=terraform-lab-abcd1c5c]

Apply complete! Resources: 2 added, 0 changed, 0 destroyed.

Outputs:

bucket_arn         = "arn:aws:s3:::terraform-lab-abcd1c5c"
bucket_domain_name = "terraform-lab-abcd1c5c.s3.amazonaws.com"
bucket_name        = "terraform-lab-abcd1c5c"
bucket_region      = "us-east-1"
```

### Step 2.8: Verify in AWS

```bash
# SYNTAX — verify the bucket exists using AWS CLI
aws s3 ls | grep terraform-lab

# EXPECTED OUTPUT
2024-01-15 10:05:23 terraform-lab-abcd1c5c
```

### Step 2.9: Examine the State

```bash
# SYNTAX — list resources in state
terraform state list

# EXPECTED OUTPUT
random_id.bucket_suffix
aws_s3_bucket.lab_bucket
```

```bash
# SYNTAX — show bucket details in state
terraform state show aws_s3_bucket.lab_bucket

# EXPECTED OUTPUT
# aws_s3_bucket.lab_bucket:
resource "aws_s3_bucket" "lab_bucket" {
    arn                         = "arn:aws:s3:::terraform-lab-abcd1c5c"
    bucket                      = "terraform-lab-abcd1c5c"
    bucket_domain_name          = "terraform-lab-abcd1c5c.s3.amazonaws.com"
    bucket_regional_domain_name = "terraform-lab-abcd1c5c.s3.us-east-1.amazonaws.com"
    force_destroy               = false
    hosted_zone_id              = "Z3AQBSTGFYJSTF"
    id                          = "terraform-lab-abcd1c5c"
    object_lock_enabled         = false
    region                      = "us-east-1"
    request_payer               = "BucketOwner"
    tags                        = {
        "Environment" = "learning"
        "Name"        = "Terraform Lab Bucket"
        "Purpose"     = "First Terraform lab exercise"
    }
    tags_all                    = {
        "Environment" = "learning"
        "Lab"         = "01-s3-bucket"
        "ManagedBy"   = "Terraform"
        "Name"        = "Terraform Lab Bucket"
        "Purpose"     = "First Terraform lab exercise"
    }
}
```

---

## Exercise 3: Modify the Infrastructure

Now let us modify the bucket and observe how Terraform handles changes.

### Step 3.1: Enable Versioning

Add the following to `main.tf` (below the existing bucket resource):

```hcl
# Enable versioning on the bucket
resource "aws_s3_bucket_versioning" "lab_bucket_versioning" {
  bucket = aws_s3_bucket.lab_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}
```

### Step 3.2: Add Server-Side Encryption

Add this to `main.tf` as well:

```hcl
# Enable server-side encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "lab_bucket_sse" {
  bucket = aws_s3_bucket.lab_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}
```

### Step 3.3: Add a Public Access Block

```hcl
# Block all public access (security best practice)
resource "aws_s3_bucket_public_access_block" "lab_bucket_pab" {
  bucket = aws_s3_bucket.lab_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
```

### Step 3.4: Update Tags on the Original Bucket

Modify the tags in the `aws_s3_bucket.lab_bucket` resource:

```hcl
resource "aws_s3_bucket" "lab_bucket" {
  bucket = "terraform-lab-${random_id.bucket_suffix.hex}"

  tags = {
    Name        = "Terraform Lab Bucket"
    Environment = "learning"
    Purpose     = "First Terraform lab exercise"
    Version     = "2.0"                            # <-- NEW TAG
    Encryption  = "AES256"                         # <-- NEW TAG
  }
}
```

### Step 3.5: Plan the Changes

```bash
# SYNTAX
terraform plan

# EXPECTED OUTPUT
random_id.bucket_suffix: Refreshing state... [id=q80cXA]
aws_s3_bucket.lab_bucket: Refreshing state... [id=terraform-lab-abcd1c5c]

Terraform used the selected providers to generate the following execution
plan. Resource actions are indicated with the following symbols:
  + create
  ~ update in-place

Terraform will perform the following actions:

  # aws_s3_bucket.lab_bucket will be updated in-place
  ~ resource "aws_s3_bucket" "lab_bucket" {
        id     = "terraform-lab-abcd1c5c"
      ~ tags   = {
          + "Encryption"  = "AES256"
          + "Version"     = "2.0"
            # (3 unchanged elements hidden)
        }
      ~ tags_all = {
          + "Encryption"  = "AES256"
          + "Version"     = "2.0"
            # (5 unchanged elements hidden)
        }
        # (9 unchanged attributes hidden)
    }

  # aws_s3_bucket_public_access_block.lab_bucket_pab will be created
  + resource "aws_s3_bucket_public_access_block" "lab_bucket_pab" { ... }

  # aws_s3_bucket_server_side_encryption_configuration.lab_bucket_sse will be created
  + resource "aws_s3_bucket_server_side_encryption_configuration" "lab_bucket_sse" { ... }

  # aws_s3_bucket_versioning.lab_bucket_versioning will be created
  + resource "aws_s3_bucket_versioning" "lab_bucket_versioning" { ... }

Plan: 3 to add, 1 to change, 0 to destroy.
```

**Notice:** Terraform knows to UPDATE the existing bucket (tag change) and CREATE 3 new resources. It does NOT recreate the bucket.

### Step 3.6: Apply the Changes

```bash
# SYNTAX
terraform apply

# Type 'yes' when prompted

# EXPECTED OUTPUT
aws_s3_bucket.lab_bucket: Modifying... [id=terraform-lab-abcd1c5c]
aws_s3_bucket.lab_bucket: Modifications complete after 1s [id=terraform-lab-abcd1c5c]
aws_s3_bucket_versioning.lab_bucket_versioning: Creating...
aws_s3_bucket_server_side_encryption_configuration.lab_bucket_sse: Creating...
aws_s3_bucket_public_access_block.lab_bucket_pab: Creating...
aws_s3_bucket_versioning.lab_bucket_versioning: Creation complete after 2s
aws_s3_bucket_server_side_encryption_configuration.lab_bucket_sse: Creation complete after 1s
aws_s3_bucket_public_access_block.lab_bucket_pab: Creation complete after 1s

Apply complete! Resources: 3 added, 1 changed, 0 destroyed.
```

### Step 3.7: Verify All Resources

```bash
# SYNTAX
terraform state list

# EXPECTED OUTPUT
aws_s3_bucket.lab_bucket
aws_s3_bucket_public_access_block.lab_bucket_pab
aws_s3_bucket_server_side_encryption_configuration.lab_bucket_sse
aws_s3_bucket_versioning.lab_bucket_versioning
random_id.bucket_suffix
```

---

## Exercise 4: Observe Idempotency

One of the most important properties of Terraform is **idempotency** — running the same configuration again produces no changes.

### Step 4.1: Run Plan Again (No Changes)

```bash
# SYNTAX
terraform plan

# EXPECTED OUTPUT
random_id.bucket_suffix: Refreshing state... [id=q80cXA]
aws_s3_bucket.lab_bucket: Refreshing state... [id=terraform-lab-abcd1c5c]
aws_s3_bucket_versioning.lab_bucket_versioning: Refreshing state...
aws_s3_bucket_server_side_encryption_configuration.lab_bucket_sse: Refreshing state...
aws_s3_bucket_public_access_block.lab_bucket_pab: Refreshing state...

No changes. Your infrastructure matches the configuration.

Terraform has compared your real infrastructure against your configuration
and found no differences, so no changes are needed.
```

This confirms your infrastructure is in the desired state. Running `apply` would do nothing.

---

## Exercise 5: Use Outputs in Scripts

### Step 5.1: Query Outputs

```bash
# SYNTAX — show all outputs
terraform output

# EXPECTED OUTPUT
bucket_arn         = "arn:aws:s3:::terraform-lab-abcd1c5c"
bucket_domain_name = "terraform-lab-abcd1c5c.s3.amazonaws.com"
bucket_name        = "terraform-lab-abcd1c5c"
bucket_region      = "us-east-1"
```

```bash
# SYNTAX — get a specific output for scripting
terraform output -raw bucket_name

# EXPECTED OUTPUT
terraform-lab-abcd1c5c
```

### Step 5.2: Use Output in AWS CLI

```bash
# SYNTAX — upload a test file using the bucket name from Terraform output
echo "Hello from Terraform!" > test.txt
aws s3 cp test.txt "s3://$(terraform output -raw bucket_name)/test.txt"

# EXPECTED OUTPUT
upload: ./test.txt to s3://terraform-lab-abcd1c5c/test.txt
```

```bash
# SYNTAX — verify the file was uploaded
aws s3 ls "s3://$(terraform output -raw bucket_name)/"

# EXPECTED OUTPUT
2024-01-15 10:20:00         22 test.txt
```

---

## Exercise 6: Explore the State File

### Step 6.1: View the State File

```bash
# SYNTAX — show full state in human-readable format
terraform show

# EXPECTED OUTPUT
# (shows all resources and their attributes)
```

```bash
# SYNTAX — show state in JSON format
terraform show -json | python3 -m json.tool | head -50

# EXPECTED OUTPUT (partial)
{
    "format_version": "1.0",
    "terraform_version": "1.7.4",
    "values": {
        "outputs": {
            "bucket_arn": {
                "sensitive": false,
                "value": "arn:aws:s3:::terraform-lab-abcd1c5c",
                "type": "string"
            },
            ...
        },
        "root_module": {
            "resources": [
                ...
            ]
        }
    }
}
```

### Step 6.2: Understand State File Location

```bash
# SYNTAX — the state file is stored locally
ls -la terraform.tfstate

# EXPECTED OUTPUT
-rw-r--r--  1 user  staff  5432 Jan 15 10:15 terraform.tfstate

# IMPORTANT: This file contains sensitive information.
# In production, always use a remote backend (S3, Terraform Cloud).
# NEVER commit this file to version control.
```

---

## Cleanup

**IMPORTANT:** Always clean up lab resources to avoid unexpected AWS charges.

### Step 7.1: Empty the S3 Bucket

S3 buckets must be empty before they can be deleted. Remove the test file we uploaded:

```bash
# SYNTAX — delete all objects in the bucket
aws s3 rm "s3://$(terraform output -raw bucket_name)" --recursive

# EXPECTED OUTPUT
delete: s3://terraform-lab-abcd1c5c/test.txt
```

### Step 7.2: Preview the Destroy

```bash
# SYNTAX
terraform plan -destroy

# EXPECTED OUTPUT
Terraform will perform the following actions:

  # aws_s3_bucket.lab_bucket will be destroyed
  - resource "aws_s3_bucket" "lab_bucket" { ... }

  # aws_s3_bucket_public_access_block.lab_bucket_pab will be destroyed
  - resource "aws_s3_bucket_public_access_block" "lab_bucket_pab" { ... }

  # aws_s3_bucket_server_side_encryption_configuration.lab_bucket_sse will be destroyed
  - resource "aws_s3_bucket_server_side_encryption_configuration" "lab_bucket_sse" { ... }

  # aws_s3_bucket_versioning.lab_bucket_versioning will be destroyed
  - resource "aws_s3_bucket_versioning" "lab_bucket_versioning" { ... }

  # random_id.bucket_suffix will be destroyed
  - resource "random_id" "bucket_suffix" { ... }

Plan: 0 to add, 0 to change, 5 to destroy.

Changes to Outputs:
  - bucket_arn         = "arn:aws:s3:::terraform-lab-abcd1c5c" -> null
  - bucket_domain_name = "terraform-lab-abcd1c5c.s3.amazonaws.com" -> null
  - bucket_name        = "terraform-lab-abcd1c5c" -> null
  - bucket_region      = "us-east-1" -> null
```

### Step 7.3: Destroy All Resources

```bash
# SYNTAX
terraform destroy

# EXPECTED INTERACTION
Plan: 0 to add, 0 to change, 5 to destroy.

Do you really want to destroy all resources?
  Terraform will destroy all your managed infrastructure, as shown above.
  There is no undo. Only 'yes' will be accepted to confirm.

  Enter a value: yes

# EXPECTED OUTPUT
aws_s3_bucket_public_access_block.lab_bucket_pab: Destroying...
aws_s3_bucket_versioning.lab_bucket_versioning: Destroying...
aws_s3_bucket_server_side_encryption_configuration.lab_bucket_sse: Destroying...
aws_s3_bucket_public_access_block.lab_bucket_pab: Destruction complete after 1s
aws_s3_bucket_server_side_encryption_configuration.lab_bucket_sse: Destruction complete after 1s
aws_s3_bucket_versioning.lab_bucket_versioning: Destruction complete after 2s
aws_s3_bucket.lab_bucket: Destroying... [id=terraform-lab-abcd1c5c]
aws_s3_bucket.lab_bucket: Destruction complete after 1s
random_id.bucket_suffix: Destroying... [id=q80cXA]
random_id.bucket_suffix: Destruction complete after 0s

Destroy complete! Resources: 5 destroyed.
```

### Step 7.4: Verify Destruction

```bash
# SYNTAX — confirm the bucket no longer exists
aws s3 ls | grep terraform-lab

# EXPECTED OUTPUT
# (no output — bucket is gone)
```

```bash
# SYNTAX — confirm state is empty
terraform state list

# EXPECTED OUTPUT
# (no output — state is empty)
```

### Step 7.5: Optionally Clean Up Local Files

```bash
# SYNTAX — remove the lab directory entirely (optional)
cd ~
rm -rf ~/terraform-labs/lab-01-s3-bucket
```

---

## Troubleshooting Common Issues

### Error: No Valid Credential Sources Found

```
Error: No valid credential sources found for AWS Provider.
```

**Fix:** Run `aws configure` and ensure your Access Key ID and Secret Access Key are correct.

### Error: Bucket Already Exists

```
Error: creating Amazon S3 Bucket: BucketAlreadyExists
```

**Fix:** S3 bucket names are globally unique. The `random_id` resource should prevent this, but if it happens, delete the `.terraform/` directory and `terraform.tfstate`, then re-run `init` and `apply`.

### Error: Access Denied

```
Error: creating Amazon S3 Bucket: AccessDenied
```

**Fix:** Your IAM user lacks S3 permissions. Attach the `AmazonS3FullAccess` policy to your IAM user.

### Error: Provider Not Found

```
Error: Failed to query available provider packages
```

**Fix:** Run `terraform init` again. If behind a corporate proxy, configure the `HTTPS_PROXY` environment variable.

---

## Key Takeaways

1. The complete Terraform lifecycle for any resource is: create project directory, write configuration, `init`, `validate`, `fmt`, `plan`, review, `apply`, and eventually `destroy`.
2. Always use `random_id` or similar mechanisms for globally unique resource names like S3 buckets.
3. Terraform separates S3 bucket configuration into multiple resources (bucket, versioning, encryption, public access) — this is by design for granular control.
4. The `terraform plan` output clearly shows what will be created (+), modified (~), or destroyed (-) before any action is taken.
5. Terraform is idempotent — running `plan` or `apply` when infrastructure matches configuration results in zero changes.
6. Outputs let you extract values from your infrastructure for use in scripts, documentation, or other Terraform configurations.
7. The state file (`terraform.tfstate`) is critical and should never be committed to version control — use remote backends in production.
8. S3 buckets must be emptied before Terraform can destroy them (unless `force_destroy = true` is set).
9. Always run `terraform destroy` when you are done with lab environments to avoid unexpected cloud charges.
10. When troubleshooting, check credentials first (`aws sts get-caller-identity`), then permissions, then configuration syntax (`terraform validate`).
