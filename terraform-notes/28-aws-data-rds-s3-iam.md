# AWS Data Services: RDS, S3, and IAM

## Topic: RDS databases, S3 object storage, and IAM roles/policies

---

## WHY THIS MATTERS

Compute without data is useless. Your EC2 instances serve web pages, but where is the product catalog? Where are the user sessions? Where do you store uploaded images and backup files? And crucially — who is allowed to access what?

RDS handles your relational database. S3 handles your object storage. IAM ties everything together with permissions. These three services, alongside VPC and EC2, form the complete picture of a production AWS application.

Getting IAM wrong is not just an inconvenience — it is a security incident waiting to happen. Understanding least-privilege access, trust relationships, and policy documents is essential for anyone working with AWS infrastructure.

---

## The Story: The Bank Vault, the Godown, and Aadhaar

**RDS is the bank vault** — your most valuable, structured data lives here. Customer records, financial transactions, inventory counts. The vault has strict access controls: only authorized personnel with the right keys can enter. It has automatic backups (bank records are photographed daily), replication to a branch office in another part of the city (Multi-AZ), and read-only copies for auditors (read replicas).

**S3 is the godown (warehouse)** — a massive storage facility where you keep everything from small packages to shipping containers. Files, images, videos, backups, logs. The godown has unlimited capacity (you never run out of shelves), different storage tiers (front shelves for frequently accessed items, back warehouse for archives), and versioning (you can retrieve any previous version of a stored item).

**IAM is the Aadhaar card system** — India's biometric identity system. Every person (user) and every automated system (role) has a unique identity. Your Aadhaar card does not give you access to everything — it proves who you are, and then policies determine what you can do. A bank teller's Aadhaar lets them access the vault during business hours. A delivery person's Aadhaar lets them enter the godown but not the vault.

**IAM trust relationships** work like authorization letters. "I, the EC2 service, authorize this instance to assume the role of app-server, which has permission to read from S3 and write to RDS." The EC2 instance does not have permanent credentials — it assumes a role temporarily, just like a contractor shows an authorization letter to enter a building.

---

## IAM Trust Relationships

```mermaid
graph TB
    subgraph "IAM Architecture"
        subgraph "Identity (Who)"
            User["IAM User<br>(human)"]
            Role["IAM Role<br>(assumed by services)"]
        end

        subgraph "Policy (What)"
            Policy1["Policy: S3ReadOnly<br>Allow s3:GetObject<br>on my-bucket/*"]
            Policy2["Policy: RDSAccess<br>Allow rds-db:connect<br>on my-database"]
        end

        subgraph "Trust (How)"
            Trust["Trust Policy<br>Allow EC2 service<br>to assume this role"]
        end

        subgraph "Resources"
            EC2["EC2 Instance"]
            S3["S3 Bucket"]
            RDS["RDS Database"]
        end
    end

    User --> Policy1
    User --> Policy2
    Role --> Policy1
    Role --> Policy2
    Trust --> Role
    EC2 -->|"assumes"| Role
    Role -->|"accesses"| S3
    Role -->|"accesses"| RDS

    style Role fill:#ff9900,stroke:#232f3e,color:#fff
    style Trust fill:#d13212,stroke:#232f3e,color:#fff
    style Policy1 fill:#1b660f,stroke:#232f3e,color:#fff
    style Policy2 fill:#1b660f,stroke:#232f3e,color:#fff
```

---

## 1. RDS (Relational Database Service)

### Basic RDS Instance

```hcl
# Subnet group — RDS needs to know which subnets to use
resource "aws_db_subnet_group" "main" {
  name       = "${var.environment}-db-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = {
    Name        = "${var.environment}-db-subnet-group"
    Environment = var.environment
  }
}

# Security group for the database
resource "aws_security_group" "database" {
  name        = "${var.environment}-database-sg"
  description = "Security group for RDS"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from app tier"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.app_security_group_id]  # Only app servers
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.environment}-database-sg"
  }
}

# RDS Instance
resource "aws_db_instance" "main" {
  identifier = "${var.environment}-postgres"

  # Engine
  engine               = "postgres"
  engine_version       = "15.4"
  instance_class       = var.db_instance_class
  parameter_group_name = aws_db_parameter_group.main.name

  # Storage
  allocated_storage     = 20
  max_allocated_storage = 100   # Enable storage autoscaling
  storage_type          = "gp3"
  storage_encrypted     = true

  # Networking
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.database.id]
  publicly_accessible    = false  # NEVER make RDS public in prod

  # Authentication
  db_name  = var.db_name
  username = var.db_username
  password = var.db_password  # Use AWS Secrets Manager in production

  # High Availability
  multi_az = var.environment == "prod"

  # Backup
  backup_retention_period = var.environment == "prod" ? 30 : 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  # Protection
  deletion_protection       = var.environment == "prod"
  skip_final_snapshot       = var.environment != "prod"
  final_snapshot_identifier = var.environment == "prod" ? "${var.environment}-final-snapshot" : null
  copy_tags_to_snapshot     = true

  # Performance Insights (free for t3 instances)
  performance_insights_enabled = true

  tags = {
    Name        = "${var.environment}-postgres"
    Environment = var.environment
  }
}

# Parameter Group
resource "aws_db_parameter_group" "main" {
  family = "postgres15"
  name   = "${var.environment}-postgres15-params"

  parameter {
    name  = "log_connections"
    value = "1"
  }

  parameter {
    name  = "log_disconnections"
    value = "1"
  }

  parameter {
    name  = "log_statement"
    value = "ddl"
  }

  tags = {
    Name = "${var.environment}-postgres-params"
  }
}
```

### RDS Architecture

```mermaid
graph TB
    subgraph VPC
        subgraph "Private Subnets"
            subgraph AZ1["AZ 1"]
                Primary["RDS Primary<br>postgres-prod"]
            end
            subgraph AZ2["AZ 2"]
                Standby["RDS Standby<br>(Multi-AZ replica)"]
            end
        end

        App["App Instances<br>(via SG reference)"]
    end

    subgraph "Automated Backups"
        Snap["Automated Snapshots<br>30-day retention"]
        PITR["Point-in-Time<br>Recovery"]
    end

    Primary <-->|"Synchronous<br>replication"| Standby
    App -->|"Port 5432"| Primary
    Primary --> Snap
    Primary --> PITR

    style Primary fill:#3b48cc,stroke:#232f3e,color:#fff
    style Standby fill:#3b48cc,stroke:#232f3e,color:#fff
    style App fill:#1b660f,stroke:#232f3e,color:#fff
```

### RDS Instance Classes

| Class | vCPU | Memory | Use Case |
|-------|------|--------|----------|
| `db.t3.micro` | 2 | 1 GB | Dev/test, free tier |
| `db.t3.small` | 2 | 2 GB | Light staging |
| `db.t3.medium` | 2 | 4 GB | Staging |
| `db.r6g.large` | 2 | 16 GB | Production |
| `db.r6g.xlarge` | 4 | 32 GB | Heavy production |

### Read Replicas

```hcl
resource "aws_db_instance" "read_replica" {
  identifier = "${var.environment}-postgres-replica"

  replicate_source_db = aws_db_instance.main.identifier
  instance_class      = var.db_instance_class
  publicly_accessible = false

  # Read replicas can be in a different AZ
  # They use asynchronous replication

  tags = {
    Name = "${var.environment}-postgres-replica"
    Role = "read-replica"
  }
}
```

---

## 2. S3 (Simple Storage Service)

### S3 Bucket with Best Practices

```hcl
# S3 Bucket
resource "aws_s3_bucket" "main" {
  bucket = "${var.environment}-${var.project_name}-assets"

  tags = {
    Name        = "${var.environment}-assets"
    Environment = var.environment
  }
}

# Versioning
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Block all public access
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Lifecycle rules
resource "aws_s3_bucket_lifecycle_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    id     = "archive-old-objects"
    status = "Enabled"

    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 180
      storage_class = "GLACIER"
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }

  rule {
    id     = "cleanup-incomplete-uploads"
    status = "Enabled"

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# Bucket policy — restrict access to specific IAM roles
resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowAppRoleAccess"
        Effect    = "Allow"
        Principal = {
          AWS = aws_iam_role.app.arn
        }
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*"
        ]
      },
      {
        Sid       = "DenyUnencryptedTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}
```

### S3 Storage Classes

| Class | Access Pattern | Cost | Use Case |
|-------|---------------|------|----------|
| Standard | Frequent | $$$ | Active data, app assets |
| Standard-IA | Infrequent | $$ | Backups, older data |
| One Zone-IA | Infrequent, single AZ | $ | Reproducible data |
| Glacier Instant | Archive, instant access | $ | Compliance archives |
| Glacier Flexible | Archive, hours to retrieve | ¢ | Long-term backups |
| Glacier Deep Archive | Archive, 12+ hours | ¢¢ | Regulatory archives |

### S3 Lifecycle Flow

```mermaid
graph LR
    Upload["Object Uploaded<br>STANDARD"] -->|"90 days"| IA["STANDARD_IA<br>(cheaper storage)"]
    IA -->|"180 days"| Glacier["GLACIER<br>(archive)"]
    Glacier -->|"365 days"| Delete["Deleted"]

    style Upload fill:#1b660f,stroke:#232f3e,color:#fff
    style IA fill:#ff9900,stroke:#232f3e,color:#fff
    style Glacier fill:#3b48cc,stroke:#232f3e,color:#fff
    style Delete fill:#d13212,stroke:#232f3e,color:#fff
```

---

## 3. IAM (Identity and Access Management)

### IAM Role for EC2 Instances

```hcl
# Trust policy — who can assume this role
data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# The IAM role
resource "aws_iam_role" "app" {
  name               = "${var.environment}-app-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json

  tags = {
    Name        = "${var.environment}-app-role"
    Environment = var.environment
  }
}

# Permission policy — what can this role do
data "aws_iam_policy_document" "app_permissions" {
  # S3 access
  statement {
    sid    = "S3Access"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
      "s3:ListBucket"
    ]
    resources = [
      aws_s3_bucket.main.arn,
      "${aws_s3_bucket.main.arn}/*"
    ]
  }

  # CloudWatch Logs
  statement {
    sid    = "CloudWatchLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["arn:aws:logs:*:*:*"]
  }

  # Secrets Manager (for database credentials)
  statement {
    sid    = "SecretsManager"
    effect = "Allow"
    actions = [
      "secretsmanager:GetSecretValue"
    ]
    resources = [
      "arn:aws:secretsmanager:${var.aws_region}:${data.aws_caller_identity.current.account_id}:secret:${var.environment}/*"
    ]
  }

  # SSM Parameter Store
  statement {
    sid    = "SSMParameters"
    effect = "Allow"
    actions = [
      "ssm:GetParameter",
      "ssm:GetParameters",
      "ssm:GetParametersByPath"
    ]
    resources = [
      "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter/${var.environment}/*"
    ]
  }
}

# Attach the permission policy to the role
resource "aws_iam_role_policy" "app" {
  name   = "${var.environment}-app-policy"
  role   = aws_iam_role.app.id
  policy = data.aws_iam_policy_document.app_permissions.json
}

# Instance profile (required for EC2 to use IAM roles)
resource "aws_iam_instance_profile" "app" {
  name = "${var.environment}-app-instance-profile"
  role = aws_iam_role.app.name
}

# Data source for account ID
data "aws_caller_identity" "current" {}
```

### IAM Role Assumption Flow

```mermaid
sequenceDiagram
    participant EC2 as EC2 Instance
    participant IMDS as Instance Metadata<br>Service (IMDS)
    participant STS as AWS STS
    participant S3 as S3 Bucket

    EC2->>IMDS: Request role credentials
    IMDS->>STS: AssumeRole (instance profile)
    STS->>STS: Check trust policy<br>("Can EC2 assume this role?")
    STS-->>IMDS: Temporary credentials<br>(AccessKey, SecretKey, Token)
    IMDS-->>EC2: Credentials (auto-rotated)

    EC2->>S3: s3:GetObject (with temp credentials)
    S3->>S3: Check permission policy<br>("Can this role access this bucket?")
    S3-->>EC2: Object data

    Note over EC2,S3: Credentials auto-rotate<br>every ~6 hours
```

### IAM Policy Document Anatomy

```hcl
data "aws_iam_policy_document" "example" {
  # Each statement is a permission rule
  statement {
    sid    = "UniqueIdentifier"          # Optional: human-readable ID
    effect = "Allow"                      # "Allow" or "Deny"

    actions = [                           # What actions are permitted
      "s3:GetObject",
      "s3:PutObject",
    ]

    resources = [                         # Which resources (ARNs)
      "arn:aws:s3:::my-bucket/*",
    ]

    condition {                           # Optional: when does this apply
      test     = "StringEquals"
      variable = "s3:prefix"
      values   = ["uploads/"]
    }
  }
}
```

### IAM Best Practices

| Practice | Description |
|----------|-------------|
| **Least privilege** | Grant only the permissions needed, nothing more |
| **Use roles, not users** | EC2 instances should use IAM roles, not access keys |
| **Use `aws_iam_policy_document`** | Terraform data source is type-safe; raw JSON is error-prone |
| **Scope resources** | Use specific ARNs, not `"*"` |
| **Use conditions** | Add IP, time, or tag-based conditions where possible |
| **Enable IMDSv2** | Require token-based instance metadata access |
| **Audit regularly** | Use IAM Access Analyzer to find unused permissions |
| **Rotate credentials** | IAM roles auto-rotate; if using keys, rotate every 90 days |

### Common IAM Patterns

```mermaid
graph TB
    subgraph "Pattern 1: EC2 → S3"
        EC2_1["EC2 Instance"]
        Role1["IAM Role<br>+ Instance Profile"]
        S3_1["S3 Bucket"]
        EC2_1 -->|"assumes"| Role1
        Role1 -->|"s3:GetObject<br>s3:PutObject"| S3_1
    end

    subgraph "Pattern 2: Lambda → RDS"
        Lambda["Lambda Function"]
        Role2["IAM Role<br>+ Execution Role"]
        RDS_1["RDS Instance"]
        Lambda -->|"assumes"| Role2
        Role2 -->|"rds-db:connect"| RDS_1
    end

    subgraph "Pattern 3: Cross-Account"
        AccA["Account A<br>EC2 Instance"]
        RoleA["Role in Account A"]
        RoleB["Role in Account B"]
        AccB["Account B<br>S3 Bucket"]
        AccA -->|"assumes"| RoleA
        RoleA -->|"sts:AssumeRole"| RoleB
        RoleB -->|"s3:GetObject"| AccB
    end

    style Role1 fill:#ff9900,stroke:#232f3e,color:#fff
    style Role2 fill:#ff9900,stroke:#232f3e,color:#fff
    style RoleA fill:#ff9900,stroke:#232f3e,color:#fff
    style RoleB fill:#ff9900,stroke:#232f3e,color:#fff
```

---

## Storing Database Credentials Securely

### Using AWS Secrets Manager

```hcl
# Generate a random password
resource "random_password" "db_password" {
  length  = 32
  special = true
}

# Store in Secrets Manager
resource "aws_secretsmanager_secret" "db_password" {
  name = "${var.environment}/database/password"

  tags = {
    Environment = var.environment
  }
}

resource "aws_secretsmanager_secret_version" "db_password" {
  secret_id     = aws_secretsmanager_secret.db_password.id
  secret_string = jsonencode({
    username = var.db_username
    password = random_password.db_password.result
    host     = aws_db_instance.main.address
    port     = aws_db_instance.main.port
    dbname   = var.db_name
  })
}

# Use the password in RDS
resource "aws_db_instance" "main" {
  # ...
  username = var.db_username
  password = random_password.db_password.result
  # ...
}
```

### Using SSM Parameter Store

```hcl
resource "aws_ssm_parameter" "db_endpoint" {
  name  = "/${var.environment}/database/endpoint"
  type  = "String"
  value = aws_db_instance.main.endpoint

  tags = {
    Environment = var.environment
  }
}

resource "aws_ssm_parameter" "db_password" {
  name  = "/${var.environment}/database/password"
  type  = "SecureString"
  value = random_password.db_password.result

  tags = {
    Environment = var.environment
  }
}
```

---

## Tying It All Together

Here is how RDS, S3, and IAM connect in a typical three-tier application:

```mermaid
graph TB
    subgraph VPC
        subgraph "Public Subnets"
            ALB["ALB"]
        end

        subgraph "Private Subnets"
            EC2["EC2 Instances<br>(with IAM Role)"]
        end

        subgraph "Database Subnets"
            RDS["RDS PostgreSQL<br>(Multi-AZ)"]
        end
    end

    S3["S3 Bucket<br>(assets, uploads)"]
    SM["Secrets Manager<br>(DB credentials)"]
    CW["CloudWatch Logs"]

    ALB --> EC2
    EC2 -->|"IAM Role: rds-db:connect"| RDS
    EC2 -->|"IAM Role: s3:GetObject/PutObject"| S3
    EC2 -->|"IAM Role: secretsmanager:GetSecretValue"| SM
    EC2 -->|"IAM Role: logs:PutLogEvents"| CW

    style EC2 fill:#1b660f,stroke:#232f3e,color:#fff
    style RDS fill:#3b48cc,stroke:#232f3e,color:#fff
    style S3 fill:#ff9900,stroke:#232f3e,color:#fff
    style SM fill:#d13212,stroke:#232f3e,color:#fff
```

---

## Troubleshooting

| Problem | Likely Cause | Solution |
|---------|-------------|----------|
| EC2 cannot reach RDS | SG not referencing app SG | Update database SG inbound rules |
| "Access Denied" on S3 | IAM policy too restrictive | Check policy resource ARNs (bucket + bucket/*) |
| RDS publicly accessible | `publicly_accessible = true` | Set to `false`, move to private subnets |
| Cannot delete RDS | `deletion_protection = true` | Set to `false`, apply, then destroy |
| Password in state file | Plain text password used | Use `random_password` + Secrets Manager |
| Slow S3 uploads | Wrong region | Ensure S3 bucket is in same region as EC2 |

---

## Key Takeaways

1. **RDS is managed, not magic** — AWS handles patches, backups, and failover, but you must configure subnet groups, security groups, parameter groups, and backup windows correctly.

2. **Always encrypt at rest and in transit** — `storage_encrypted = true` for RDS, server-side encryption for S3, `aws:SecureTransport` condition in bucket policies.

3. **S3 security is deny-by-default** — Block all public access, use bucket policies to grant specific roles access, enable versioning for data protection.

4. **IAM roles are always preferred over access keys** — EC2 instances should assume roles via instance profiles. Temporary credentials auto-rotate and cannot be leaked in code.

5. **Use `aws_iam_policy_document` data sources** — They are type-safe, composable, and easier to read than raw JSON strings.

6. **Store secrets properly** — Database passwords should be in Secrets Manager or SSM Parameter Store, not in Terraform variables or tfvars files. Use `random_password` to generate them.

7. **Scope IAM policies to specific resources** — `"Resource": "*"` is almost never correct. Use specific ARNs to limit the blast radius of compromised credentials.

8. **Multi-AZ for production databases** — The cost is roughly 2x, but automatic failover in the event of an AZ outage is worth it for any production workload.

---

## What Comes Next

In the next lesson, we put everything together in a **LAB: AWS Three-Tier Application** — deploying a complete VPC + ALB + EC2 + RDS architecture from scratch with Terraform.
