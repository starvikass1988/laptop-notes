# Lab 32: Multi-Cloud Patterns — S3 + GCS and EC2 + Compute Engine

## Topic
Building a single Terraform configuration that provisions resources across AWS and Google Cloud Platform simultaneously, demonstrating true multi-cloud infrastructure as code.

---

## WHY THIS MATTERS

Most enterprises today operate across multiple cloud providers — sometimes by choice (avoiding vendor lock-in), sometimes by necessity (acquisitions, regulatory requirements, best-of-breed services). Terraform is uniquely positioned among IaC tools because it uses a single language (HCL) and a single workflow (`init`, `plan`, `apply`) to manage resources across every major cloud. Mastering multi-cloud patterns means you can be the engineer who bridges organizational silos and delivers unified infrastructure.

---

## Story: The Railway Catering Company

Imagine Indian Railways' catering arm, IRCTC, decides to modernize its food ordering system. They want the main application servers close to users in India (Google Cloud's Mumbai region) and a disaster-recovery data store in AWS's Mumbai region. The CTO insists on a single infrastructure codebase so that one team can manage everything. A junior DevOps engineer is tasked with making this work. She discovers Terraform's multi-provider capability and realizes she can define AWS S3 buckets and GCP Cloud Storage buckets side by side, spin up EC2 instances and Compute Engine VMs in the same `terraform apply`, and hand the whole thing off to CI/CD. This lab recreates her journey.

---

## Architecture Diagram

```mermaid
graph TB
    subgraph "Terraform Configuration"
        TF[main.tf]
    end

    subgraph "AWS Provider"
        S3[S3 Bucket<br/>ap-south-1]
        EC2[EC2 Instance<br/>t3.micro]
    end

    subgraph "GCP Provider"
        GCS[GCS Bucket<br/>asia-south1]
        GCE[Compute Engine<br/>e2-micro]
    end

    TF -->|aws provider| S3
    TF -->|aws provider| EC2
    TF -->|google provider| GCS
    TF -->|google provider| GCE

    EC2 -->|reads from| S3
    GCE -->|reads from| GCS

    S3 -.->|cross-cloud replication<br/>future enhancement| GCS
```

## Multi-Cloud Data Flow

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant TF as Terraform
    participant AWS as AWS API
    participant GCP as GCP API

    Dev->>TF: terraform init
    TF->>AWS: Download AWS provider
    TF->>GCP: Download Google provider
    Dev->>TF: terraform plan
    TF->>AWS: Plan S3 + EC2
    TF->>GCP: Plan GCS + GCE
    TF-->>Dev: Show combined plan (4 resources)
    Dev->>TF: terraform apply
    TF->>AWS: Create S3 Bucket
    TF->>AWS: Launch EC2 Instance
    TF->>GCP: Create GCS Bucket
    TF->>GCP: Launch Compute Engine VM
    TF-->>Dev: Apply complete! 4 resources added.
```

---

## Prerequisites

Before starting this lab, ensure you have:

1. **Terraform >= 1.5** installed
2. **AWS CLI** configured with credentials (`aws configure`)
3. **Google Cloud SDK** installed and authenticated (`gcloud auth application-default login`)
4. **A GCP project** with Compute Engine API and Cloud Storage API enabled
5. **An AWS account** with permissions for S3 and EC2
6. Basic understanding of Terraform providers, resources, and variables (Lessons 1-31)

### Verify Your Setup

```bash
# Check Terraform version
terraform version

# Verify AWS credentials
aws sts get-caller-identity

# Verify GCP credentials
gcloud auth application-default print-access-token | head -c 20
echo "..."

# Check GCP project
gcloud config get-value project
```

---

## Lab Exercise 1: Project Structure

Create the following directory structure:

```
multi-cloud-lab/
  providers.tf
  variables.tf
  aws-storage.tf
  aws-compute.tf
  gcp-storage.tf
  gcp-compute.tf
  outputs.tf
  terraform.tfvars
```

```bash
mkdir -p multi-cloud-lab && cd multi-cloud-lab
touch providers.tf variables.tf aws-storage.tf aws-compute.tf \
      gcp-storage.tf gcp-compute.tf outputs.tf terraform.tfvars
```

---

## Lab Exercise 2: Provider Configuration

### providers.tf

```hcl
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}

# AWS Provider — Mumbai region
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      ManagedBy   = "terraform"
      Environment = var.environment
    }
  }
}

# GCP Provider — Mumbai region
provider "google" {
  project = var.gcp_project_id
  region  = var.gcp_region

  default_labels = {
    project     = lower(var.project_name)
    managed-by  = "terraform"
    environment = var.environment
  }
}
```

### variables.tf

```hcl
variable "project_name" {
  description = "Name of the multi-cloud project"
  type        = string
  default     = "multi-cloud-lab"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

# --- AWS Variables ---

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "ap-south-1"
}

variable "aws_instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "aws_ami_id" {
  description = "AMI ID for EC2 instance (Amazon Linux 2023 in ap-south-1)"
  type        = string
  default     = "ami-0f58b397bc5c1f2e8"  # Update for your region
}

# --- GCP Variables ---

variable "gcp_project_id" {
  description = "GCP project ID"
  type        = string
}

variable "gcp_region" {
  description = "GCP region for resources"
  type        = string
  default     = "asia-south1"
}

variable "gcp_zone" {
  description = "GCP zone for compute resources"
  type        = string
  default     = "asia-south1-a"
}

variable "gcp_machine_type" {
  description = "GCP Compute Engine machine type"
  type        = string
  default     = "e2-micro"
}
```

### terraform.tfvars

```hcl
project_name   = "multi-cloud-lab"
environment    = "dev"
aws_region     = "ap-south-1"
gcp_project_id = "your-gcp-project-id"  # CHANGE THIS
gcp_region     = "asia-south1"
```

---

## Lab Exercise 3: AWS Resources

### aws-storage.tf

```hcl
# ---------------------------------------------------
# AWS S3 Bucket — Primary data store
# ---------------------------------------------------

resource "aws_s3_bucket" "data_store" {
  bucket = "${var.project_name}-${var.environment}-data-${random_id.suffix.hex}"

  tags = {
    Name = "${var.project_name}-data-store"
    Role = "primary-storage"
  }
}

resource "aws_s3_bucket_versioning" "data_store" {
  bucket = aws_s3_bucket.data_store.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "data_store" {
  bucket = aws_s3_bucket.data_store.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "data_store" {
  bucket = aws_s3_bucket.data_store.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Random suffix to ensure globally unique bucket names
resource "random_id" "suffix" {
  byte_length = 4
}

# Upload a sample object
resource "aws_s3_object" "sample" {
  bucket  = aws_s3_bucket.data_store.id
  key     = "hello.txt"
  content = "Hello from AWS S3 in ${var.aws_region}!"
}
```

### aws-compute.tf

```hcl
# ---------------------------------------------------
# AWS EC2 Instance
# ---------------------------------------------------

# Security Group
resource "aws_security_group" "web" {
  name        = "${var.project_name}-${var.environment}-sg"
  description = "Allow SSH and HTTP"

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # Restrict in production!
  }

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-sg"
  }
}

# IAM Role for S3 access
resource "aws_iam_role" "ec2_s3_access" {
  name = "${var.project_name}-${var.environment}-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "s3_read" {
  name = "s3-read-policy"
  role = aws_iam_role.ec2_s3_access.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.data_store.arn,
          "${aws_s3_bucket.data_store.arn}/*"
        ]
      }
    ]
  })
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.project_name}-${var.environment}-profile"
  role = aws_iam_role.ec2_s3_access.name
}

# EC2 Instance
resource "aws_instance" "web" {
  ami                    = var.aws_ami_id
  instance_type          = var.aws_instance_type
  iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name
  vpc_security_group_ids = [aws_security_group.web.id]

  user_data = <<-EOF
    #!/bin/bash
    yum update -y
    yum install -y httpd
    echo "<h1>Hello from AWS EC2 in ${var.aws_region}</h1>" > /var/www/html/index.html
    echo "<p>S3 Bucket: ${aws_s3_bucket.data_store.id}</p>" >> /var/www/html/index.html
    systemctl start httpd
    systemctl enable httpd
  EOF

  tags = {
    Name = "${var.project_name}-${var.environment}-web"
    Role = "web-server"
  }
}
```

---

## Lab Exercise 4: GCP Resources

### gcp-storage.tf

```hcl
# ---------------------------------------------------
# GCP Cloud Storage Bucket — DR data store
# ---------------------------------------------------

resource "google_storage_bucket" "data_store" {
  name          = "${var.project_name}-${var.environment}-data-${random_id.suffix.hex}"
  location      = var.gcp_region
  force_destroy = true  # Lab only — remove in production

  storage_class = "STANDARD"

  versioning {
    enabled = true
  }

  uniform_bucket_level_access = true

  labels = {
    role = "dr-storage"
  }
}

# Upload a sample object
resource "google_storage_bucket_object" "sample" {
  name    = "hello.txt"
  content = "Hello from GCP Cloud Storage in ${var.gcp_region}!"
  bucket  = google_storage_bucket.data_store.name
}
```

### gcp-compute.tf

```hcl
# ---------------------------------------------------
# GCP Compute Engine Instance
# ---------------------------------------------------

# Firewall rule for HTTP
resource "google_compute_firewall" "allow_http" {
  name    = "${var.project_name}-${var.environment}-allow-http"
  network = "default"

  allow {
    protocol = "tcp"
    ports    = ["80", "22"]
  }

  source_ranges = ["0.0.0.0/0"]  # Restrict in production!
  target_tags   = ["web-server"]
}

# Service Account for GCS access
resource "google_service_account" "gce_sa" {
  account_id   = "${var.project_name}-${var.environment}-sa"
  display_name = "GCE Service Account for ${var.project_name}"
}

resource "google_project_iam_member" "gcs_viewer" {
  project = var.gcp_project_id
  role    = "roles/storage.objectViewer"
  member  = "serviceAccount:${google_service_account.gce_sa.email}"
}

# Compute Engine Instance
resource "google_compute_instance" "web" {
  name         = "${var.project_name}-${var.environment}-web"
  machine_type = var.gcp_machine_type
  zone         = var.gcp_zone

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 10
    }
  }

  network_interface {
    network = "default"
    access_config {
      # Ephemeral public IP
    }
  }

  service_account {
    email  = google_service_account.gce_sa.email
    scopes = ["cloud-platform"]
  }

  tags = ["web-server"]

  metadata_startup_script = <<-EOF
    #!/bin/bash
    apt-get update
    apt-get install -y apache2
    echo "<h1>Hello from GCP Compute Engine in ${var.gcp_zone}</h1>" > /var/www/html/index.html
    echo "<p>GCS Bucket: ${google_storage_bucket.data_store.name}</p>" >> /var/www/html/index.html
    systemctl restart apache2
  EOF
}
```

---

## Lab Exercise 5: Outputs

### outputs.tf

```hcl
# ---------------------------------------------------
# Outputs — unified view of multi-cloud resources
# ---------------------------------------------------

# --- AWS Outputs ---

output "aws_s3_bucket_name" {
  description = "Name of the AWS S3 bucket"
  value       = aws_s3_bucket.data_store.id
}

output "aws_s3_bucket_arn" {
  description = "ARN of the AWS S3 bucket"
  value       = aws_s3_bucket.data_store.arn
}

output "aws_ec2_public_ip" {
  description = "Public IP of the AWS EC2 instance"
  value       = aws_instance.web.public_ip
}

output "aws_ec2_instance_id" {
  description = "Instance ID of the AWS EC2 instance"
  value       = aws_instance.web.id
}

# --- GCP Outputs ---

output "gcp_gcs_bucket_name" {
  description = "Name of the GCP Cloud Storage bucket"
  value       = google_storage_bucket.data_store.name
}

output "gcp_gcs_bucket_url" {
  description = "URL of the GCP Cloud Storage bucket"
  value       = google_storage_bucket.data_store.url
}

output "gcp_gce_public_ip" {
  description = "Public IP of the GCP Compute Engine instance"
  value       = google_compute_instance.web.network_interface[0].access_config[0].nat_ip
}

output "gcp_gce_instance_name" {
  description = "Name of the GCP Compute Engine instance"
  value       = google_compute_instance.web.name
}

# --- Summary ---

output "summary" {
  description = "Multi-cloud deployment summary"
  value = <<-EOT

    ============================================
    MULTI-CLOUD DEPLOYMENT SUMMARY
    ============================================

    AWS Resources (${var.aws_region}):
      S3 Bucket:   ${aws_s3_bucket.data_store.id}
      EC2 Instance: ${aws_instance.web.public_ip}
      Web URL:      http://${aws_instance.web.public_ip}

    GCP Resources (${var.gcp_region}):
      GCS Bucket:      ${google_storage_bucket.data_store.name}
      GCE Instance:    ${google_compute_instance.web.network_interface[0].access_config[0].nat_ip}
      Web URL:         http://${google_compute_instance.web.network_interface[0].access_config[0].nat_ip}

    ============================================
  EOT
}
```

---

## Lab Exercise 6: Deploy and Verify

### Step 1 — Initialize

```bash
cd multi-cloud-lab
terraform init
```

Expected output:
```
Initializing the backend...
Initializing provider plugins...
- Finding hashicorp/aws versions matching "~> 5.0"...
- Finding hashicorp/google versions matching "~> 5.0"...
- Finding hashicorp/random versions matching latest...
- Installing hashicorp/aws v5.x.x...
- Installing hashicorp/google v5.x.x...
- Installing hashicorp/random v3.x.x...

Terraform has been successfully initialized!
```

### Step 2 — Plan

```bash
terraform plan -out=multi-cloud.tfplan
```

Review the plan carefully. You should see approximately 12-14 resources across both clouds.

### Step 3 — Apply

```bash
terraform apply multi-cloud.tfplan
```

### Step 4 — Verify

```bash
# Check AWS resources
aws s3 ls | grep multi-cloud
aws ec2 describe-instances --filters "Name=tag:Project,Values=multi-cloud-lab" \
  --query 'Reservations[].Instances[].{ID:InstanceId,IP:PublicIpAddress,State:State.Name}'

# Check GCP resources
gsutil ls | grep multi-cloud
gcloud compute instances list --filter="name~multi-cloud"

# Test web servers
curl http://$(terraform output -raw aws_ec2_public_ip)
curl http://$(terraform output -raw gcp_gce_public_ip)
```

---

## Lab Exercise 7: Cross-Cloud Comparison

Create a script to compare resources across clouds:

```bash
#!/bin/bash
# compare-clouds.sh

echo "=== Multi-Cloud Resource Comparison ==="
echo ""
echo "--- Storage ---"
echo "AWS S3:  $(terraform output -raw aws_s3_bucket_name)"
echo "GCP GCS: $(terraform output -raw gcp_gcs_bucket_name)"
echo ""
echo "--- Compute ---"
echo "AWS EC2:  $(terraform output -raw aws_ec2_public_ip)"
echo "GCP GCE:  $(terraform output -raw gcp_gce_public_ip)"
echo ""
echo "--- State ---"
terraform state list | sort
```

---

## Cleanup

**IMPORTANT: Destroy all resources to avoid charges.**

```bash
# Destroy everything in one command
terraform destroy -auto-approve

# Verify destruction
aws s3 ls | grep multi-cloud          # Should return nothing
gcloud compute instances list          # Should not show lab instances

# Remove local files
cd ..
rm -rf multi-cloud-lab
```

---

## Multi-Cloud Pattern Comparison

| Aspect | Single Provider | Multi-Provider (This Lab) | Terragrunt Wrapper |
|--------|----------------|---------------------------|-------------------|
| Complexity | Low | Medium | Medium-High |
| State file | One per config | One shared state | Separate per module |
| Provider auth | One set | Multiple credentials | Multiple credentials |
| Blast radius | One cloud | Multiple clouds | Isolated per module |
| Best for | Simple projects | Tightly coupled multi-cloud | Large-scale multi-cloud |

---

## Common Issues and Solutions

| Issue | Cause | Solution |
|-------|-------|----------|
| `Error: No valid credential sources` | Missing cloud credentials | Run `aws configure` and `gcloud auth application-default login` |
| `Error: bucket name already exists` | S3/GCS names are globally unique | The `random_id` suffix handles this; ensure it is in your config |
| `Error: Quota exceeded` | Cloud free-tier limits | Destroy unused resources or request quota increase |
| `Error: API not enabled` | GCP APIs disabled | `gcloud services enable compute.googleapis.com storage.googleapis.com` |
| Slow `terraform plan` | Multiple provider API calls | Normal for multi-cloud; use `-target` for focused plans |

---

## Key Takeaways

1. **Single codebase, multiple clouds** — Terraform's provider model lets you manage AWS and GCP (or Azure, or dozens of other platforms) in one configuration.
2. **Provider blocks are the gateway** — Each `provider` block authenticates and configures access to a specific cloud. You can have multiple providers and even multiple instances of the same provider (using aliases).
3. **Resource naming collisions** — Cloud storage bucket names are globally unique; use `random_id` or project-specific prefixes to avoid conflicts.
4. **Security is per-cloud** — Each cloud has its own IAM, firewall, and encryption models. You must configure security correctly for each provider.
5. **State contains everything** — A single state file tracks resources across all providers. Consider the blast radius implications.
6. **Outputs unify visibility** — Use outputs to create a single view of your multi-cloud deployment.
7. **Always clean up** — Multi-cloud labs can incur charges on multiple platforms simultaneously. Destroy promptly.

---

## Bonus Challenge

Extend this lab to:
- Add an Azure Storage Account and Azure VM (triple-cloud)
- Use `terraform_remote_state` to share outputs between separate AWS and GCP configurations
- Create a module that abstracts "create a web server" across both clouds with a single interface

---

*Lab 32 Complete — You have deployed resources across two clouds with a single Terraform configuration.*
