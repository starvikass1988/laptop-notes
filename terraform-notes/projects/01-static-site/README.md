# Project 1: S3 Static Website + CloudFront CDN

## What It Builds

This project deploys a production-ready static website hosting stack on AWS. It creates an S3 bucket to store your website files (HTML, CSS, JS, images) and puts a CloudFront CDN in front of it. An Origin Access Identity (OAI) ensures that users can **only** access the site through CloudFront — the S3 bucket itself is completely private.

This pattern is the standard way to host static sites, single-page applications (React, Vue, Angular), and documentation sites on AWS.

**Key properties:**
- S3 bucket with versioning, encryption, and all public access blocked
- CloudFront distribution with HTTPS redirect and gzip compression
- OAI + bucket policy to restrict S3 access to CloudFront only
- SPA-friendly error handling (returns index.html for 403/404)

## Architecture Diagram

```mermaid
graph LR
    User["User (Browser)"]
    CF["CloudFront CDN<br/>Edge Locations Worldwide"]
    OAI["Origin Access<br/>Identity (OAI)"]
    S3["S3 Bucket<br/>(Private, Encrypted,<br/>Versioned)"]

    User -->|"HTTPS Request"| CF
    CF -->|"Cache Miss"| OAI
    OAI -->|"Authenticated<br/>GetObject"| S3
    S3 -->|"HTML/CSS/JS"| OAI
    OAI -->|"Response"| CF
    CF -->|"Cached Response<br/>(gzip compressed)"| User

    style User fill:#e1f5fe,stroke:#0288d1
    style CF fill:#fff3e0,stroke:#f57c00
    style OAI fill:#fce4ec,stroke:#c62828
    style S3 fill:#e8f5e9,stroke:#2e7d32
```

**Request flow:**
1. User requests `https://d1234abcdef.cloudfront.net/index.html`
2. CloudFront checks its edge cache — if cached, returns immediately (fast)
3. On cache miss, CloudFront uses the OAI to fetch the object from S3
4. S3 validates the OAI identity via the bucket policy and returns the object
5. CloudFront caches the response and serves it to the user

## Prerequisites

- **AWS Account** with programmatic access (access key + secret key)
- **Terraform** >= 1.5.0 installed ([install guide](https://developer.hashicorp.com/terraform/install))
- **AWS CLI** configured (`aws configure`) or environment variables set:
  ```bash
  export AWS_ACCESS_KEY_ID="your-access-key"
  export AWS_SECRET_ACCESS_KEY="your-secret-key"
  export AWS_DEFAULT_REGION="us-east-1"
  ```

## Step-by-Step Deployment

### 1. Configure Variables

```bash
cd 01-static-site
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` — at minimum, change the `bucket_name` to something globally unique.

### 2. Initialize Terraform

```bash
terraform init
```

This downloads the AWS provider plugin.

### 3. Preview Changes

```bash
terraform plan
```

Review the output. You should see ~8 resources to be created.

### 4. Deploy

```bash
terraform apply
```

Type `yes` when prompted. CloudFront deployment takes 5-15 minutes.

### 5. Upload Your Site

```bash
# Upload your static files to S3
aws s3 sync ./my-site/ s3://$(terraform output -raw s3_bucket_name) --delete

# Invalidate CloudFront cache so changes appear immediately
aws cloudfront create-invalidation \
  --distribution-id $(terraform output -raw cloudfront_distribution_id) \
  --paths "/*"
```

### 6. Access Your Site

```bash
echo "Site URL: $(terraform output -raw cloudfront_url)"
```

## Cost Estimate

| Resource | Monthly Cost (approx.) | Notes |
|----------|----------------------|-------|
| S3 Storage | $0.023/GB | Standard tier, first 50 TB |
| S3 Requests | $0.005/1,000 PUT, $0.0004/1,000 GET | Minimal for static sites |
| CloudFront Data Transfer | $0.085/GB | First 10 TB, US/EU |
| CloudFront Requests | $0.01/10,000 HTTPS | |

**Typical cost for a small-to-medium static site: $1-5/month**

A site with 10,000 monthly visitors, 50 MB of assets, and ~500,000 CloudFront requests would cost roughly $1-2/month. CloudFront has a generous free tier (1 TB data transfer + 10M requests/month for the first year).

## Cleanup

```bash
# Remove all files from the bucket first (required before bucket deletion)
aws s3 rm s3://$(terraform output -raw s3_bucket_name) --recursive

# Destroy all infrastructure
terraform destroy
```

Type `yes` when prompted. CloudFront deletion takes 5-15 minutes.

> **Note:** If `force_destroy = true` is set in your variables, `terraform destroy` will automatically empty the bucket. Otherwise, you must empty it manually first.
