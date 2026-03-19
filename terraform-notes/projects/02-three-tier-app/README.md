# Project 2: Three-Tier Application (VPC + ALB + EC2 ASG + RDS PostgreSQL)

## What It Builds

This project deploys a classic three-tier web application architecture on AWS:

- **Presentation Tier** -- Application Load Balancer (ALB) in public subnets, handling HTTP traffic and distributing it across app servers
- **Application Tier** -- EC2 instances in an Auto Scaling Group (ASG) in private subnets, running your application code
- **Data Tier** -- RDS PostgreSQL in private subnets, accessible only from the application tier

The architecture follows AWS Well-Architected best practices: multi-AZ for high availability, least-privilege security group chaining, private subnets for sensitive resources, and auto-scaling for elasticity.

## Architecture Diagram

```mermaid
graph TB
    Internet["Internet"]

    subgraph VPC["VPC (10.0.0.0/16)"]
        subgraph PublicSubnets["Public Subnets"]
            IGW["Internet<br/>Gateway"]
            ALB["Application<br/>Load Balancer"]
            NAT["NAT<br/>Gateway"]
        end

        subgraph PrivateSubnets["Private Subnets"]
            subgraph ASG["Auto Scaling Group"]
                EC2_1["EC2 Instance<br/>AZ-1"]
                EC2_2["EC2 Instance<br/>AZ-2"]
            end

            subgraph DBSubnet["DB Subnet Group"]
                RDS["RDS PostgreSQL<br/>(Multi-AZ optional)"]
            end
        end
    end

    Internet -->|"HTTP/HTTPS"| IGW
    IGW --> ALB
    ALB -->|"Port 8080"| EC2_1
    ALB -->|"Port 8080"| EC2_2
    EC2_1 -->|"Port 5432"| RDS
    EC2_2 -->|"Port 5432"| RDS
    EC2_1 -->|"Outbound"| NAT
    EC2_2 -->|"Outbound"| NAT
    NAT -->|"Internet Access"| IGW

    style Internet fill:#e1f5fe,stroke:#0288d1
    style ALB fill:#fff3e0,stroke:#f57c00
    style EC2_1 fill:#e8f5e9,stroke:#2e7d32
    style EC2_2 fill:#e8f5e9,stroke:#2e7d32
    style RDS fill:#fce4ec,stroke:#c62828
    style NAT fill:#f3e5f5,stroke:#7b1fa2
    style IGW fill:#fff3e0,stroke:#f57c00
```

**Security Group Chaining (Least Privilege):**

```mermaid
graph LR
    Internet["Internet<br/>(0.0.0.0/0)"]
    ALB_SG["ALB SG<br/>IN: 80, 443"]
    EC2_SG["EC2 SG<br/>IN: 8080 from ALB SG"]
    RDS_SG["RDS SG<br/>IN: 5432 from EC2 SG"]

    Internet -->|"HTTP/HTTPS"| ALB_SG
    ALB_SG -->|"App Port"| EC2_SG
    EC2_SG -->|"PostgreSQL"| RDS_SG

    style Internet fill:#e1f5fe,stroke:#0288d1
    style ALB_SG fill:#fff3e0,stroke:#f57c00
    style EC2_SG fill:#e8f5e9,stroke:#2e7d32
    style RDS_SG fill:#fce4ec,stroke:#c62828
```

## Prerequisites

- **AWS Account** with programmatic access
- **Terraform** >= 1.5.0
- **AWS CLI** configured with appropriate credentials
- A **secure password** for the RDS database (at least 8 characters)

## Step-by-Step Deployment

### 1. Configure Variables

```bash
cd 02-three-tier-app
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` with your desired values.

### 2. Set the Database Password

Never put passwords in files. Use an environment variable:

```bash
export TF_VAR_db_password="YourSecurePassword123!"
```

### 3. Initialize Terraform

```bash
terraform init
```

### 4. Preview Changes

```bash
terraform plan
```

You should see approximately 25-30 resources to be created.

### 5. Deploy

```bash
terraform apply
```

Type `yes` when prompted. Deployment takes 10-15 minutes (RDS is the slowest).

### 6. Test the Application

```bash
# Get the ALB URL
echo "App URL: $(terraform output -raw alb_url)"

# Test the health endpoint
curl "$(terraform output -raw alb_url)/health"
```

### 7. Connect to the Database (optional)

Since RDS is in a private subnet, you need to connect through an EC2 instance (bastion/jump box) or use AWS Session Manager:

```bash
# Via SSM Session Manager (if configured)
aws ssm start-session --target <instance-id>

# Then from the EC2 instance:
psql -h $(terraform output -raw rds_address) -U app_admin -d appdb
```

## Cost Estimate

| Resource | Monthly Cost (approx.) | Notes |
|----------|----------------------|-------|
| NAT Gateway | $32 + $0.045/GB | Fixed cost + data transfer |
| ALB | $16 + $0.008/LCU-hr | Fixed cost + usage |
| EC2 t3.micro (x2) | $15 | On-demand pricing, ~$7.50 each |
| RDS db.t3.micro | $13 | Single-AZ, on-demand |
| EBS gp3 (20GB x2) | $3.20 | $0.08/GB/month |
| Elastic IP | $3.65 | When attached to NAT GW |
| Data Transfer | Variable | $0.09/GB outbound |

**Estimated total for dev (minimum config): ~$85/month**

**Cost-saving tips:**
- Use Reserved Instances or Savings Plans for 30-60% savings on EC2 and RDS
- In dev, consider a NAT instance (t3.micro) instead of NAT Gateway to save ~$30/month
- Use `db.t3.micro` and single-AZ in dev environments
- Stop or scale down dev environments outside business hours

## Cleanup

```bash
# If deletion protection is enabled (prod), disable it first:
# In terraform.tfvars, ensure environment = "dev" or manually:
# aws rds modify-db-instance --db-instance-identifier <id> --no-deletion-protection

# Destroy all resources
terraform destroy
```

Type `yes` when prompted. Destruction takes 5-10 minutes (RDS deletion is slowest).

> **Warning:** This will delete the RDS database and all its data. In production, ensure you have a final snapshot (automatic if `environment = "prod"`).
