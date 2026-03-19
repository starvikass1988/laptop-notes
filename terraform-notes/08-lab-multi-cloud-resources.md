# File 08: Lab — Multi-Cloud Resources

**Topic:** LAB: Create an AWS EC2 Instance and a GCP Compute Engine Instance in One Terraform Configuration

**WHY THIS MATTERS:** Multi-cloud is not just a buzzword — it is a real architectural pattern used by organizations to avoid vendor lock-in, leverage best-of-breed services, meet compliance requirements for data residency, and provide disaster recovery across cloud providers. This lab proves that Terraform's multi-cloud promise is real: you will create resources on both AWS and GCP from a single configuration, managed by a single state file, using a single workflow.

---

## Prerequisites

### 1. Terraform Installed (v1.5+)

```bash
# SYNTAX
terraform version

# EXPECTED OUTPUT
Terraform v1.7.4
on darwin_arm64
```

### 2. AWS Account and Credentials Configured

```bash
# Verify AWS credentials
# SYNTAX
aws sts get-caller-identity

# EXPECTED OUTPUT
{
    "UserId": "AIDAIOSFODNN7EXAMPLE",
    "Account": "123456789012",
    "Arn": "arn:aws:iam::123456789012:user/terraform-user"
}
```

**Required IAM Permissions for this lab:**
- `AmazonEC2FullAccess` (or a custom policy with ec2:RunInstances, ec2:DescribeInstances, ec2:TerminateInstances, ec2:CreateTags)
- `AmazonVPCReadOnlyAccess` (to use default VPC)

### 3. GCP Account and Credentials Configured

```bash
# Step 1: Install Google Cloud SDK (if not installed)
# macOS
# SYNTAX
brew install --cask google-cloud-sdk

# Linux
# SYNTAX
curl https://sdk.cloud.google.com | bash
exec -l $SHELL
```

```bash
# Step 2: Initialize gcloud and authenticate
# SYNTAX
gcloud init

# EXPECTED INTERACTION
Welcome! This command will take you through the configuration of gcloud.
Pick configuration to use:
 [1] Create a new configuration
Please enter your numeric choice: 1
Enter configuration name: terraform-lab
Choose the account you would like to use to perform operations:
 [1] your-email@gmail.com
Please enter your numeric choice: 1
Pick cloud project to use:
 [1] my-gcp-project-123
Please enter your numeric choice: 1
```

```bash
# Step 3: Set up Application Default Credentials
# SYNTAX
gcloud auth application-default login

# EXPECTED OUTPUT
Your browser has been opened to visit:
    https://accounts.google.com/o/oauth2/auth?...
Credentials saved to file: [/Users/you/.config/gcloud/application_default_credentials.json]
```

```bash
# Step 4: Enable the Compute Engine API
# SYNTAX
gcloud services enable compute.googleapis.com

# EXPECTED OUTPUT
Operation "operations/acf.p2-123456789-..." finished successfully.
```

```bash
# Step 5: Verify GCP credentials
# SYNTAX
gcloud compute zones list --limit=3

# EXPECTED OUTPUT
NAME           REGION       STATUS
us-central1-a  us-central1  UP
us-central1-b  us-central1  UP
us-central1-c  us-central1  UP
```

### 4. Note Your GCP Project ID

```bash
# SYNTAX
gcloud config get-value project

# EXPECTED OUTPUT
my-gcp-project-123
```

Save this project ID — you will need it in the Terraform configuration.

### 5. SSH Key Pair (Optional, for Connecting to Instances)

```bash
# SYNTAX — generate an SSH key pair if you don't have one
ssh-keygen -t ed25519 -f ~/.ssh/terraform-lab -C "terraform-lab"

# EXPECTED OUTPUT
Generating public/private ed25519 key pair.
Enter passphrase (empty for no passphrase):
Your identification has been saved in /Users/you/.ssh/terraform-lab
Your public key has been saved in /Users/you/.ssh/terraform-lab.pub
```

### 6. Estimated Costs

| Resource | Provider | Cost |
|----------|----------|------|
| EC2 t2.micro | AWS | Free tier eligible (750 hrs/month for 12 months) |
| e2-micro GCE | GCP | Free tier eligible (1 instance per month in select regions) |

**Total estimated cost: $0.00** (if within free tier). We destroy everything at the end.

---

## Exercise 1: Project Setup

### Step 1.1: Create the Project Directory

```bash
# SYNTAX
mkdir -p ~/terraform-labs/lab-02-multi-cloud
cd ~/terraform-labs/lab-02-multi-cloud

# EXPECTED OUTPUT
# (no output — directory created)
```

### Step 1.2: Create the Provider Configuration

Create `providers.tf`:

```hcl
# providers.tf — Multi-cloud provider configuration

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    google = {
      source  = "hashicorp/google"
      version = "~> 5.10"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      ManagedBy = "Terraform"
      Lab       = "02-multi-cloud"
      Project   = "terraform-training"
    }
  }
}

provider "google" {
  project = var.gcp_project_id
  region  = var.gcp_region
  zone    = var.gcp_zone
}
```

### Step 1.3: Create the Variables File

Create `variables.tf`:

```hcl
# variables.tf — Input variables for both clouds

# ─────────────────────────────────────────────
# AWS Variables
# ─────────────────────────────────────────────

variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "us-east-1"
}

variable "aws_instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t2.micro"
}

variable "aws_instance_name" {
  description = "Name tag for the EC2 instance"
  type        = string
  default     = "multi-cloud-lab-aws"
}

# ─────────────────────────────────────────────
# GCP Variables
# ─────────────────────────────────────────────

variable "gcp_project_id" {
  description = "GCP project ID"
  type        = string
  # No default — you must provide this
}

variable "gcp_region" {
  description = "GCP region to deploy resources"
  type        = string
  default     = "us-central1"
}

variable "gcp_zone" {
  description = "GCP zone to deploy resources"
  type        = string
  default     = "us-central1-a"
}

variable "gcp_machine_type" {
  description = "GCP machine type"
  type        = string
  default     = "e2-micro"
}

variable "gcp_instance_name" {
  description = "Name for the GCE instance"
  type        = string
  default     = "multi-cloud-lab-gcp"
}

# ─────────────────────────────────────────────
# Common Variables
# ─────────────────────────────────────────────

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "lab"
}
```

### Step 1.4: Create the Variable Values File

Create `terraform.tfvars`:

```hcl
# terraform.tfvars — Variable values
# IMPORTANT: Replace gcp_project_id with YOUR actual GCP project ID

aws_region     = "us-east-1"
gcp_project_id = "my-gcp-project-123"    # <-- CHANGE THIS
gcp_region     = "us-central1"
gcp_zone       = "us-central1-a"
environment    = "lab"
```

---

## Exercise 2: Create the AWS EC2 Instance

### Step 2.1: Create the AWS Resources File

Create `aws-resources.tf`:

```hcl
# aws-resources.tf — AWS EC2 Instance

# ─────────────────────────────────────────────
# Data Sources — Look up existing AWS resources
# ─────────────────────────────────────────────

# Get the latest Amazon Linux 2023 AMI
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# Get the default VPC
data "aws_vpc" "default" {
  default = true
}

# Get a default subnet
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# ─────────────────────────────────────────────
# Security Group
# ─────────────────────────────────────────────

resource "aws_security_group" "lab_sg" {
  name        = "multi-cloud-lab-sg"
  description = "Security group for multi-cloud lab EC2 instance"
  vpc_id      = data.aws_vpc.default.id

  # Allow SSH
  ingress {
    description = "SSH from anywhere"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]    # In production, restrict this!
  }

  # Allow HTTP
  ingress {
    description = "HTTP from anywhere"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow all outbound
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "multi-cloud-lab-sg"
  }
}

# ─────────────────────────────────────────────
# EC2 Instance
# ─────────────────────────────────────────────

resource "aws_instance" "lab_instance" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.aws_instance_type
  subnet_id              = tolist(data.aws_subnets.default.ids)[0]
  vpc_security_group_ids = [aws_security_group.lab_sg.id]

  associate_public_ip_address = true

  user_data = <<-EOF
    #!/bin/bash
    yum update -y
    yum install -y httpd
    systemctl start httpd
    systemctl enable httpd
    echo "<h1>Hello from AWS EC2!</h1><p>Instance: $(hostname)</p><p>Region: ${var.aws_region}</p>" > /var/www/html/index.html
  EOF

  user_data_replace_on_change = true

  tags = {
    Name        = var.aws_instance_name
    Environment = var.environment
    Cloud       = "AWS"
  }
}
```

---

## Exercise 3: Create the GCP Compute Engine Instance

### Step 3.1: Create the GCP Resources File

Create `gcp-resources.tf`:

```hcl
# gcp-resources.tf — GCP Compute Engine Instance

# ─────────────────────────────────────────────
# Firewall Rule (equivalent to AWS Security Group)
# ─────────────────────────────────────────────

resource "google_compute_firewall" "lab_firewall" {
  name    = "multi-cloud-lab-firewall"
  network = "default"

  allow {
    protocol = "tcp"
    ports    = ["22", "80"]
  }

  source_ranges = ["0.0.0.0/0"]    # In production, restrict this!
  target_tags   = ["multi-cloud-lab"]
}

# ─────────────────────────────────────────────
# Compute Engine Instance
# ─────────────────────────────────────────────

resource "google_compute_instance" "lab_instance" {
  name         = var.gcp_instance_name
  machine_type = var.gcp_machine_type
  zone         = var.gcp_zone

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 10    # GB
      type  = "pd-standard"
    }
  }

  network_interface {
    network = "default"

    # Assign an external IP
    access_config {
      # Ephemeral public IP
    }
  }

  # Startup script (equivalent to AWS user_data)
  metadata_startup_script = <<-EOF
    #!/bin/bash
    apt-get update
    apt-get install -y nginx
    systemctl start nginx
    systemctl enable nginx
    echo "<h1>Hello from GCP Compute Engine!</h1><p>Instance: $(hostname)</p><p>Zone: ${var.gcp_zone}</p>" > /var/www/html/index.html
  EOF

  tags = ["multi-cloud-lab"]

  labels = {
    managed_by  = "terraform"
    environment = var.environment
    cloud       = "gcp"
    lab         = "02-multi-cloud"
  }
}
```

---

## Exercise 4: Create Outputs

### Step 4.1: Create the Outputs File

Create `outputs.tf`:

```hcl
# outputs.tf — Output values from both clouds

# ─────────────────────────────────────────────
# AWS Outputs
# ─────────────────────────────────────────────

output "aws_instance_id" {
  description = "AWS EC2 instance ID"
  value       = aws_instance.lab_instance.id
}

output "aws_instance_public_ip" {
  description = "AWS EC2 instance public IP"
  value       = aws_instance.lab_instance.public_ip
}

output "aws_instance_public_dns" {
  description = "AWS EC2 instance public DNS"
  value       = aws_instance.lab_instance.public_dns
}

output "aws_ami_used" {
  description = "AMI ID used for the AWS instance"
  value       = data.aws_ami.amazon_linux.id
}

output "aws_instance_url" {
  description = "URL to access the AWS web server"
  value       = "http://${aws_instance.lab_instance.public_ip}"
}

# ─────────────────────────────────────────────
# GCP Outputs
# ─────────────────────────────────────────────

output "gcp_instance_name" {
  description = "GCP instance name"
  value       = google_compute_instance.lab_instance.name
}

output "gcp_instance_external_ip" {
  description = "GCP instance external IP"
  value       = google_compute_instance.lab_instance.network_interface[0].access_config[0].nat_ip
}

output "gcp_instance_self_link" {
  description = "GCP instance self link"
  value       = google_compute_instance.lab_instance.self_link
}

output "gcp_instance_url" {
  description = "URL to access the GCP web server"
  value       = "http://${google_compute_instance.lab_instance.network_interface[0].access_config[0].nat_ip}"
}

# ─────────────────────────────────────────────
# Combined Outputs
# ─────────────────────────────────────────────

output "all_instance_ips" {
  description = "All instance IPs across clouds"
  value = {
    aws = aws_instance.lab_instance.public_ip
    gcp = google_compute_instance.lab_instance.network_interface[0].access_config[0].nat_ip
  }
}

output "summary" {
  description = "Human-readable summary of deployed resources"
  value       = <<-EOT

    ╔══════════════════════════════════════════════════╗
    ║         Multi-Cloud Deployment Summary           ║
    ╠══════════════════════════════════════════════════╣
    ║ AWS EC2 Instance:                                ║
    ║   ID:     ${aws_instance.lab_instance.id}
    ║   IP:     ${aws_instance.lab_instance.public_ip}
    ║   Region: ${var.aws_region}
    ║   URL:    http://${aws_instance.lab_instance.public_ip}
    ║                                                  ║
    ║ GCP Compute Engine Instance:                     ║
    ║   Name:   ${google_compute_instance.lab_instance.name}
    ║   IP:     ${google_compute_instance.lab_instance.network_interface[0].access_config[0].nat_ip}
    ║   Zone:   ${var.gcp_zone}
    ║   URL:    http://${google_compute_instance.lab_instance.network_interface[0].access_config[0].nat_ip}
    ╚══════════════════════════════════════════════════╝
  EOT
}
```

---

## Exercise 5: Initialize, Plan, and Apply

### Step 5.1: Initialize

```bash
# SYNTAX
terraform init

# EXPECTED OUTPUT
Initializing the backend...

Initializing provider plugins...
- Finding hashicorp/aws versions matching "~> 5.0"...
- Finding hashicorp/google versions matching "~> 5.10"...
- Installing hashicorp/aws v5.31.0...
- Installed hashicorp/aws v5.31.0 (signed by HashiCorp)
- Installing hashicorp/google v5.12.0...
- Installed hashicorp/google v5.12.0 (signed by HashiCorp)

Terraform has been successfully initialized!
```

### Step 5.2: Validate and Format

```bash
# SYNTAX
terraform validate

# EXPECTED OUTPUT
Success! The configuration is valid.
```

```bash
# SYNTAX
terraform fmt

# EXPECTED OUTPUT
# (lists reformatted files, or no output if already formatted)
```

### Step 5.3: Plan

```bash
# SYNTAX
terraform plan

# EXPECTED OUTPUT (abbreviated)
data.aws_ami.amazon_linux: Reading...
data.aws_vpc.default: Reading...
data.aws_ami.amazon_linux: Read complete after 1s [id=ami-0123456789abcdef]
data.aws_vpc.default: Read complete after 0s [id=vpc-0123456789]
data.aws_subnets.default: Reading...
data.aws_subnets.default: Read complete after 0s

Terraform used the selected providers to generate the following execution
plan. Resource actions are indicated with the following symbols:
  + create

Terraform will perform the following actions:

  # aws_instance.lab_instance will be created
  + resource "aws_instance" "lab_instance" {
      + ami                          = "ami-0123456789abcdef"
      + instance_type                = "t2.micro"
      ...
    }

  # aws_security_group.lab_sg will be created
  + resource "aws_security_group" "lab_sg" { ... }

  # google_compute_firewall.lab_firewall will be created
  + resource "google_compute_firewall" "lab_firewall" { ... }

  # google_compute_instance.lab_instance will be created
  + resource "google_compute_instance" "lab_instance" {
      + machine_type                = "e2-micro"
      + name                        = "multi-cloud-lab-gcp"
      + zone                        = "us-central1-a"
      ...
    }

Plan: 4 to add, 0 to change, 0 to destroy.

Changes to Outputs:
  + all_instance_ips       = (known after apply)
  + aws_ami_used           = "ami-0123456789abcdef"
  + aws_instance_id        = (known after apply)
  + aws_instance_public_dns = (known after apply)
  + aws_instance_public_ip = (known after apply)
  + aws_instance_url       = (known after apply)
  + gcp_instance_external_ip = (known after apply)
  + gcp_instance_name      = "multi-cloud-lab-gcp"
  + gcp_instance_self_link = (known after apply)
  + gcp_instance_url       = (known after apply)
  + summary                = (known after apply)
```

**Review the plan.** You should see 4 resources to create:
- `aws_security_group.lab_sg`
- `aws_instance.lab_instance`
- `google_compute_firewall.lab_firewall`
- `google_compute_instance.lab_instance`

### Step 5.4: Apply

```bash
# SYNTAX
terraform apply

# Type 'yes' when prompted

# EXPECTED OUTPUT
aws_security_group.lab_sg: Creating...
google_compute_firewall.lab_firewall: Creating...
aws_security_group.lab_sg: Creation complete after 3s [id=sg-0123456789abcdef]
aws_instance.lab_instance: Creating...
google_compute_firewall.lab_firewall: Creation complete after 12s [id=projects/my-project/global/firewalls/multi-cloud-lab-firewall]
google_compute_instance.lab_instance: Creating...
aws_instance.lab_instance: Still creating... [10s elapsed]
google_compute_instance.lab_instance: Still creating... [10s elapsed]
aws_instance.lab_instance: Creation complete after 32s [id=i-0abc123def456789]
google_compute_instance.lab_instance: Still creating... [20s elapsed]
google_compute_instance.lab_instance: Creation complete after 25s [id=projects/my-project/zones/us-central1-a/instances/multi-cloud-lab-gcp]

Apply complete! Resources: 4 added, 0 changed, 0 destroyed.

Outputs:

all_instance_ips = {
  "aws" = "54.123.45.67"
  "gcp" = "35.192.78.90"
}
aws_ami_used = "ami-0123456789abcdef"
aws_instance_id = "i-0abc123def456789"
aws_instance_public_dns = "ec2-54-123-45-67.compute-1.amazonaws.com"
aws_instance_public_ip = "54.123.45.67"
aws_instance_url = "http://54.123.45.67"
gcp_instance_external_ip = "35.192.78.90"
gcp_instance_name = "multi-cloud-lab-gcp"
gcp_instance_self_link = "https://www.googleapis.com/compute/v1/projects/my-project/zones/us-central1-a/instances/multi-cloud-lab-gcp"
gcp_instance_url = "http://35.192.78.90"
```

---

## Exercise 6: Verify the Deployment

### Step 6.1: Verify AWS Instance

```bash
# SYNTAX — check the AWS instance via CLI
aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=multi-cloud-lab-aws" \
  --query "Reservations[].Instances[].[InstanceId,State.Name,PublicIpAddress]" \
  --output table

# EXPECTED OUTPUT
-------------------------------------------------
|              DescribeInstances                  |
+----------------------+---------+---------------+
|  i-0abc123def456789  | running | 54.123.45.67  |
+----------------------+---------+---------------+
```

```bash
# SYNTAX — test the AWS web server
curl -s http://$(terraform output -raw aws_instance_public_ip)

# EXPECTED OUTPUT
<h1>Hello from AWS EC2!</h1><p>Instance: ip-10-0-1-42</p><p>Region: us-east-1</p>
```

### Step 6.2: Verify GCP Instance

```bash
# SYNTAX — check the GCP instance via gcloud
gcloud compute instances list --filter="name=multi-cloud-lab-gcp"

# EXPECTED OUTPUT
NAME                 ZONE           MACHINE_TYPE  PREEMPTIBLE  INTERNAL_IP  EXTERNAL_IP   STATUS
multi-cloud-lab-gcp  us-central1-a  e2-micro                   10.128.0.2   35.192.78.90  RUNNING
```

```bash
# SYNTAX — test the GCP web server (may take a minute for nginx to start)
curl -s http://$(terraform output -raw gcp_instance_external_ip)

# EXPECTED OUTPUT
<h1>Hello from GCP Compute Engine!</h1><p>Instance: multi-cloud-lab-gcp</p><p>Zone: us-central1-a</p>
```

### Step 6.3: View the Combined State

```bash
# SYNTAX
terraform state list

# EXPECTED OUTPUT
data.aws_ami.amazon_linux
data.aws_subnets.default
data.aws_vpc.default
aws_instance.lab_instance
aws_security_group.lab_sg
google_compute_firewall.lab_firewall
google_compute_instance.lab_instance
```

Notice how AWS and GCP resources coexist in the same state file — managed by a single Terraform configuration.

---

## Exercise 7: Modify Resources

### Step 7.1: Add a Label/Tag to Both Instances

Update the tags in `aws-resources.tf`:

```hcl
  tags = {
    Name        = var.aws_instance_name
    Environment = var.environment
    Cloud       = "AWS"
    UpdatedAt   = "lab-exercise-7"     # <-- NEW TAG
  }
```

Update the labels in `gcp-resources.tf`:

```hcl
  labels = {
    managed_by  = "terraform"
    environment = var.environment
    cloud       = "gcp"
    lab         = "02-multi-cloud"
    updated_at  = "lab-exercise-7"     # <-- NEW LABEL
  }
```

### Step 7.2: Plan and Apply

```bash
# SYNTAX
terraform plan

# EXPECTED OUTPUT (abbreviated)
  # aws_instance.lab_instance will be updated in-place
  ~ resource "aws_instance" "lab_instance" {
      ~ tags     = {
          + "UpdatedAt" = "lab-exercise-7"
            # (3 unchanged elements hidden)
        }
    }

  # google_compute_instance.lab_instance will be updated in-place
  ~ resource "google_compute_instance" "lab_instance" {
      ~ labels   = {
          + "updated_at" = "lab-exercise-7"
            # (4 unchanged elements hidden)
        }
    }

Plan: 0 to add, 2 to change, 0 to destroy.
```

```bash
# SYNTAX
terraform apply -auto-approve

# EXPECTED OUTPUT
aws_instance.lab_instance: Modifying...
google_compute_instance.lab_instance: Modifying...
aws_instance.lab_instance: Modifications complete after 3s
google_compute_instance.lab_instance: Modifications complete after 5s

Apply complete! Resources: 0 added, 2 changed, 0 destroyed.
```

---

## Cleanup

**CRITICAL: Destroy all resources to avoid charges.**

### Step 8.1: Preview the Destroy

```bash
# SYNTAX
terraform plan -destroy

# EXPECTED OUTPUT
Plan: 0 to add, 0 to change, 4 to destroy.
```

### Step 8.2: Destroy All Resources

```bash
# SYNTAX
terraform destroy

# EXPECTED INTERACTION
Plan: 0 to add, 0 to change, 4 to destroy.

Do you really want to destroy all resources?
  Terraform will destroy all your managed infrastructure, as shown above.
  There is no undo. Only 'yes' will be accepted to confirm.

  Enter a value: yes

# EXPECTED OUTPUT
google_compute_instance.lab_instance: Destroying... [id=projects/my-project/zones/us-central1-a/instances/multi-cloud-lab-gcp]
aws_instance.lab_instance: Destroying... [id=i-0abc123def456789]
google_compute_instance.lab_instance: Still destroying... [10s elapsed]
aws_instance.lab_instance: Still destroying... [10s elapsed]
google_compute_instance.lab_instance: Still destroying... [20s elapsed]
aws_instance.lab_instance: Still destroying... [20s elapsed]
google_compute_instance.lab_instance: Destruction complete after 22s
google_compute_firewall.lab_firewall: Destroying...
aws_instance.lab_instance: Still destroying... [30s elapsed]
aws_instance.lab_instance: Destruction complete after 35s
aws_security_group.lab_sg: Destroying...
google_compute_firewall.lab_firewall: Destruction complete after 12s
aws_security_group.lab_sg: Destruction complete after 2s

Destroy complete! Resources: 4 destroyed.
```

### Step 8.3: Verify Destruction

```bash
# SYNTAX — verify AWS resources are gone
aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=multi-cloud-lab-aws" "Name=instance-state-name,Values=running" \
  --query "Reservations[].Instances[].InstanceId" \
  --output text

# EXPECTED OUTPUT
# (no output — instance terminated)
```

```bash
# SYNTAX — verify GCP resources are gone
gcloud compute instances list --filter="name=multi-cloud-lab-gcp"

# EXPECTED OUTPUT
Listed 0 items.
```

```bash
# SYNTAX — verify state is empty
terraform state list

# EXPECTED OUTPUT
# (no output — state is empty)
```

### Step 8.4: Optional — Clean Up Local Files

```bash
# SYNTAX
cd ~
rm -rf ~/terraform-labs/lab-02-multi-cloud
```

---

## Troubleshooting

### GCP: "Compute Engine API has not been enabled"

```bash
# SYNTAX
gcloud services enable compute.googleapis.com
# Then re-run terraform apply
```

### GCP: "Could not find default credentials"

```bash
# SYNTAX
gcloud auth application-default login
# Then re-run terraform apply
```

### AWS: "UnauthorizedAccess"

Ensure your IAM user has `AmazonEC2FullAccess` and `AmazonVPCReadOnlyAccess` policies attached.

### GCP: "Quota exceeded"

Free tier GCP accounts have limited quotas. Try a different zone or machine type.

### General: "Error acquiring the state lock"

If a previous apply was interrupted:

```bash
# SYNTAX (use with caution)
terraform force-unlock LOCK_ID

# Only use this if you are SURE no other process is running
```

---

## Key Takeaways

1. Terraform manages resources across multiple cloud providers from a single configuration — AWS and GCP resources coexist in the same state file.
2. Each cloud provider requires its own authentication setup: AWS uses access keys or IAM roles, GCP uses application default credentials or service account keys.
3. The `terraform plan` output clearly shows resources from both providers, letting you review cross-cloud changes in one view.
4. Provider-specific patterns differ: AWS uses Security Groups for firewalls while GCP uses Firewall Rules; AWS uses `user_data` while GCP uses `metadata_startup_script`.
5. Data sources (`data.aws_ami`, `data.aws_vpc`) let you reference existing infrastructure without managing it, which is essential for looking up AMIs and default VPCs.
6. All four resources (2 AWS, 2 GCP) are created in parallel where possible — Terraform automatically parallelizes operations that have no dependencies.
7. Outputs can combine values from both clouds into a single view, making multi-cloud deployments easy to inspect.
8. Modifying tags/labels on instances across both clouds is a simple in-place update — no recreation needed.
9. `terraform destroy` cleanly removes resources from both clouds in the correct order, respecting dependencies.
10. Always destroy lab resources immediately after completing exercises to avoid unexpected cloud charges.
