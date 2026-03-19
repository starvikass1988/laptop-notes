# Project 3: Multi-Cloud Deployment (AWS + GCP)

## What It Builds

This project deploys the **same application** on both **AWS** and **Google Cloud Platform** using Terraform local modules. It demonstrates how to abstract cloud-specific details behind a common module interface, enabling multi-cloud strategies for redundancy, compliance, or migration.

Each cloud gets:
- **A VPC/Network** with a subnet and firewall/security group rules
- **A compute instance** (EC2 on AWS, Compute Engine on GCP) running a simple web server
- **An object storage bucket** (S3 on AWS, GCS on GCP) with versioning and encryption

The root module orchestrates both deployments, making it easy to compare concepts across clouds.

## Architecture Diagram

```mermaid
graph TB
    subgraph Root["Root Module (main.tf)"]
        direction LR
        Vars["Shared Variables:<br/>project_name<br/>environment"]
    end

    subgraph AWS["AWS Module (./aws)"]
        direction TB
        AWS_VPC["VPC<br/>10.0.0.0/16"]
        AWS_SG["Security Group<br/>HTTP + SSH"]
        AWS_EC2["EC2 Instance<br/>t3.micro<br/>Amazon Linux 2023"]
        AWS_S3["S3 Bucket<br/>Versioned + Encrypted"]

        AWS_VPC --> AWS_SG
        AWS_SG --> AWS_EC2
    end

    subgraph GCP["GCP Module (./gcp)"]
        direction TB
        GCP_VPC["VPC Network<br/>Custom Mode"]
        GCP_FW["Firewall Rules<br/>HTTP + SSH"]
        GCP_CE["Compute Engine<br/>e2-micro<br/>Debian 12"]
        GCP_GCS["GCS Bucket<br/>Versioned + Uniform ACL"]

        GCP_VPC --> GCP_FW
        GCP_FW --> GCP_CE
    end

    Root -->|"module.aws"| AWS
    Root -->|"module.gcp"| GCP

    style Root fill:#f5f5f5,stroke:#616161
    style AWS fill:#fff3e0,stroke:#f57c00
    style GCP fill:#e3f2fd,stroke:#1976d2
    style AWS_EC2 fill:#e8f5e9,stroke:#2e7d32
    style GCP_CE fill:#e8f5e9,stroke:#2e7d32
    style AWS_S3 fill:#fce4ec,stroke:#c62828
    style GCP_GCS fill:#fce4ec,stroke:#c62828
```

**Side-by-Side Resource Mapping:**

```mermaid
graph LR
    subgraph AWS["Amazon Web Services"]
        A1["aws_vpc"]
        A2["aws_security_group"]
        A3["aws_instance (EC2)"]
        A4["aws_s3_bucket"]
    end

    subgraph GCP["Google Cloud Platform"]
        G1["google_compute_network"]
        G2["google_compute_firewall"]
        G3["google_compute_instance"]
        G4["google_storage_bucket"]
    end

    A1 ---|"Equivalent"| G1
    A2 ---|"Equivalent"| G2
    A3 ---|"Equivalent"| G3
    A4 ---|"Equivalent"| G4

    style AWS fill:#fff3e0,stroke:#f57c00
    style GCP fill:#e3f2fd,stroke:#1976d2
```

| Concept | AWS | GCP |
|---------|-----|-----|
| Virtual Network | VPC | VPC Network |
| Subnet | Subnet (AZ-scoped) | Subnetwork (region-scoped) |
| Firewall | Security Group (instance-attached) | Firewall Rule (tag-based) |
| Compute | EC2 Instance | Compute Engine Instance |
| Object Storage | S3 | Cloud Storage (GCS) |
| Instance Image | AMI | Public Image |
| Boot Script | User Data | Startup Script |
| Resource Labels | Tags | Labels |

## Prerequisites

- **AWS Account** with programmatic access (access key + secret key)
- **GCP Account** with a project and service account key, or `gcloud` CLI authenticated
- **Terraform** >= 1.5.0
- **AWS CLI** configured:
  ```bash
  aws configure
  ```
- **GCP CLI** authenticated:
  ```bash
  gcloud auth application-default login
  ```
- **GCP APIs enabled** in your project:
  ```bash
  gcloud services enable compute.googleapis.com storage.googleapis.com
  ```

## Step-by-Step Deployment

### 1. Configure Variables

Create a `terraform.tfvars` file:

```hcl
project_name   = "my-multi-cloud-app"
environment    = "dev"

# AWS
aws_region        = "us-east-1"
aws_vpc_cidr      = "10.0.0.0/16"
aws_instance_type = "t3.micro"
aws_bucket_prefix = "my-app-assets-aws"

# GCP
gcp_project_id   = "my-gcp-project-123"
gcp_region       = "us-central1"
gcp_zone         = "us-central1-a"
gcp_vpc_cidr     = "10.1.0.0/16"
gcp_machine_type = "e2-micro"
gcp_bucket_prefix = "my-app-assets-gcp"
```

### 2. Initialize Terraform

```bash
terraform init
```

This downloads both the AWS and Google providers.

### 3. Preview Changes

```bash
terraform plan
```

You should see resources for both clouds in the plan output.

### 4. Deploy

```bash
terraform apply
```

Type `yes` when prompted. AWS and GCP resources are created in parallel.

### 5. Verify Both Deployments

```bash
# View the summary comparison
terraform output summary

# Test AWS instance
curl http://$(terraform output -raw aws_instance_public_ip)

# Test GCP instance
curl http://$(terraform output -raw gcp_instance_external_ip)
```

### 6. Deploy to Only One Cloud (Optional)

```bash
# Deploy only AWS resources
terraform apply -target=module.aws

# Deploy only GCP resources
terraform apply -target=module.gcp
```

## Cost Estimate

| Resource | AWS Monthly Cost | GCP Monthly Cost |
|----------|-----------------|-----------------|
| Compute (micro instance) | ~$7.50 (t3.micro) | ~$6.11 (e2-micro) |
| Object Storage (10 GB) | ~$0.23 | ~$0.20 |
| Network (VPC) | Free | Free |
| Data Transfer (10 GB out) | ~$0.90 | ~$0.85 |
| Elastic/External IP | ~$3.65 (if instance stopped) | ~$2.88 (if instance stopped) |

**Estimated total for both clouds: ~$20-25/month (dev config)**

Both AWS and GCP offer free tiers that may cover most of these costs for the first 12 months.

## Cleanup

```bash
# Destroy everything on both clouds
terraform destroy
```

Type `yes` when prompted.

To destroy only one cloud:

```bash
# Destroy only AWS resources
terraform destroy -target=module.aws

# Destroy only GCP resources
terraform destroy -target=module.gcp
```
