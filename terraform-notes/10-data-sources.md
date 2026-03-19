# File 10: Data Sources

**Topic:** Data Source Blocks, aws_ami, aws_availability_zones, Querying Existing Infrastructure, Filtering, and Cross-Resource References

**WHY THIS MATTERS:** Not everything in your infrastructure is managed by Terraform. Existing VPCs, AMIs published by AWS, availability zones in a region, DNS zones managed by another team, SSL certificates stored in ACM — these all exist outside your Terraform configuration. Data sources let you read information about existing infrastructure and use it in your resources. Without data sources, you would hardcode AMI IDs (which change per region and become outdated), manually look up VPC IDs (error-prone), and lose the dynamic flexibility that makes Terraform powerful. Data sources are the bridge between what Terraform manages and what already exists.

---

## Story: The RTI Query

In India, the Right to Information (RTI) Act of 2005 gives every citizen the right to request information from any public authority. You file an RTI application — specifying what information you want, from which department, with filters (date range, subject, location) — and the government is obligated to respond with the facts. You do not create or modify any government record — you only read existing information.

Consider a journalist investigating water quality. She files an RTI query to the Jal Board: "Give me the water quality reports for all treatment plants in Mumbai district, filtered to the last 6 months, sorted by contamination level." The Jal Board processes the query, applies the filters, and returns the matching records. The journalist uses this data in her article — she references it, computes statistics from it, but she does not modify the original records.

Terraform data sources work identically. A `data` block is an RTI query to your cloud provider. You specify what information you want (an AMI, a VPC, availability zones), apply filters (name pattern, owner, tags), and Terraform returns the matching records. You then reference this data in your resources — using the AMI ID to launch an instance, using the VPC ID to create a subnet. You never create, modify, or destroy anything through a data source. It is purely a read operation.

---

## Data Source Anatomy

```mermaid
flowchart LR
    subgraph "Your Terraform Config"
        A["data block<br/>(the query)"]
        B["resource block<br/>(uses the data)"]
    end

    subgraph "Cloud Provider API"
        C["Existing Resources<br/>(AMIs, VPCs, Zones, etc.)"]
    end

    A -->|"API Read Call<br/>(DescribeImages, etc.)"| C
    C -->|"Returns matching<br/>resource data"| A
    A -->|"data.TYPE.NAME.ATTRIBUTE"| B
    B -->|"API Write Call<br/>(RunInstances, etc.)"| C

    style A fill:#4169E1,color:#fff
    style B fill:#228B22,color:#fff
    style C fill:#FF8C00,color:#fff
```

### Basic Syntax

```hcl
# data "PROVIDER_TYPE" "LOCAL_NAME" {
#   # Query parameters and filters
#   argument = "value"
#
#   filter {
#     name   = "filter-name"
#     values = ["filter-value"]
#   }
# }

# Reference: data.PROVIDER_TYPE.LOCAL_NAME.ATTRIBUTE
```

### Data Source vs Resource

| Aspect | Resource (`resource`) | Data Source (`data`) |
|--------|----------------------|---------------------|
| **Purpose** | Create, update, destroy infrastructure | Read existing infrastructure |
| **API Call** | Create/Update/Delete | Read/Describe/List |
| **State** | Tracked in state, managed by Terraform | Read on every plan, refreshed |
| **Lifecycle** | Full CRUD lifecycle | Read-only |
| **Syntax** | `resource "type" "name"` | `data "type" "name"` |
| **Reference** | `type.name.attribute` | `data.type.name.attribute` |

---

## Data Source: aws_ami

The most commonly used data source. Looks up Amazon Machine Images by filters.

### Find the Latest Amazon Linux 2023 AMI

```hcl
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]        # AMIs owned by Amazon

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

# Use it in a resource
resource "aws_instance" "web" {
  ami           = data.aws_ami.amazon_linux_2023.id
  instance_type = "t2.micro"

  tags = {
    Name     = "web-server"
    AMI_Name = data.aws_ami.amazon_linux_2023.name
    AMI_Date = data.aws_ami.amazon_linux_2023.creation_date
  }
}

# Available attributes from aws_ami
output "ami_details" {
  value = {
    id            = data.aws_ami.amazon_linux_2023.id
    name          = data.aws_ami.amazon_linux_2023.name
    description   = data.aws_ami.amazon_linux_2023.description
    creation_date = data.aws_ami.amazon_linux_2023.creation_date
    owner_id      = data.aws_ami.amazon_linux_2023.owner_id
    architecture  = data.aws_ami.amazon_linux_2023.architecture
    root_device_type = data.aws_ami.amazon_linux_2023.root_device_type
  }
}
```

### Find the Latest Ubuntu AMI

```hcl
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]    # Canonical's AWS account ID

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "ubuntu_server" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = "t2.micro"

  tags = {
    Name = "ubuntu-server"
  }
}
```

### Find a Custom/Team AMI by Tags

```hcl
data "aws_ami" "team_golden_image" {
  most_recent = true
  owners      = ["self"]           # AMIs owned by your account

  filter {
    name   = "tag:Team"
    values = ["platform"]
  }

  filter {
    name   = "tag:OS"
    values = ["amazon-linux-2023"]
  }

  filter {
    name   = "tag:Approved"
    values = ["true"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}
```

### Viewing Data Source Results

```bash
# SYNTAX — plan shows data source reads
terraform plan

# EXPECTED OUTPUT (data sources section)
data.aws_ami.amazon_linux_2023: Reading...
data.aws_ami.amazon_linux_2023: Read complete after 1s [id=ami-0c55b159cbfafe1f0]

# SYNTAX — check data source value in console
terraform console

> data.aws_ami.amazon_linux_2023.id
"ami-0c55b159cbfafe1f0"
> data.aws_ami.amazon_linux_2023.name
"al2023-ami-2023.3.20240131.0-kernel-6.1-x86_64"
> data.aws_ami.amazon_linux_2023.creation_date
"2024-01-31T00:00:00.000Z"
```

---

## Data Source: aws_availability_zones

Returns the list of availability zones in the current (or specified) region.

### Get All Available Zones

```hcl
data "aws_availability_zones" "available" {
  state = "available"        # Only zones that are currently available
}

# Use in resources
resource "aws_subnet" "public" {
  count             = length(data.aws_availability_zones.available.names)
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = {
    Name = "public-subnet-${data.aws_availability_zones.available.names[count.index]}"
  }
}

output "available_zones" {
  value = data.aws_availability_zones.available.names
  # Example: ["us-east-1a", "us-east-1b", "us-east-1c", "us-east-1d", "us-east-1e", "us-east-1f"]
}

output "zone_count" {
  value = length(data.aws_availability_zones.available.names)
  # Example: 6
}
```

### Filter Specific Zone Types

```hcl
# Only get standard availability zones (exclude Local Zones and Wavelength Zones)
data "aws_availability_zones" "standard" {
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

# Exclude specific zones
data "aws_availability_zones" "without_1e" {
  exclude_names = ["us-east-1e"]
  state         = "available"
}

# Only get zone IDs (useful for cross-account consistency)
data "aws_availability_zones" "available" {
  state = "available"
}

output "zone_ids" {
  value = data.aws_availability_zones.available.zone_ids
  # Example: ["use1-az1", "use1-az2", "use1-az4", "use1-az6"]
  # Zone IDs are consistent across accounts, unlike zone names
}
```

### Dynamic Subnet Creation Across All AZs

```hcl
data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  # Use at most 3 AZs for cost control
  selected_azs = slice(data.aws_availability_zones.available.names, 0, min(3, length(data.aws_availability_zones.available.names)))
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
  tags       = { Name = "main-vpc" }
}

resource "aws_subnet" "public" {
  for_each = toset(local.selected_azs)

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(aws_vpc.main.cidr_block, 8, index(local.selected_azs, each.value))
  availability_zone       = each.value
  map_public_ip_on_launch = true

  tags = {
    Name = "public-${each.value}"
    Tier = "public"
  }
}

resource "aws_subnet" "private" {
  for_each = toset(local.selected_azs)

  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(aws_vpc.main.cidr_block, 8, index(local.selected_azs, each.value) + 100)
  availability_zone = each.value

  tags = {
    Name = "private-${each.value}"
    Tier = "private"
  }
}
```

---

## Data Source: aws_vpc

Look up an existing VPC by ID, tags, CIDR block, or use the default VPC.

```hcl
# Find the default VPC
data "aws_vpc" "default" {
  default = true
}

# Find a VPC by tag
data "aws_vpc" "production" {
  tags = {
    Name        = "production-vpc"
    Environment = "prod"
  }
}

# Find a VPC by CIDR
data "aws_vpc" "by_cidr" {
  cidr_block = "10.0.0.0/16"
}

# Find a VPC by ID
data "aws_vpc" "by_id" {
  id = "vpc-0123456789abcdef"
}

# Use the VPC data
resource "aws_subnet" "new_subnet" {
  vpc_id     = data.aws_vpc.production.id
  cidr_block = cidrsubnet(data.aws_vpc.production.cidr_block, 8, 50)

  tags = {
    Name = "new-subnet-in-existing-vpc"
  }
}

output "vpc_details" {
  value = {
    id         = data.aws_vpc.default.id
    cidr_block = data.aws_vpc.default.cidr_block
    owner_id   = data.aws_vpc.default.owner_id
  }
}
```

---

## Data Source: aws_subnets and aws_subnet

```hcl
# Find all subnets in a VPC
data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.production.id]
  }

  tags = {
    Tier = "public"
  }
}

# Get details of a specific subnet
data "aws_subnet" "first_public" {
  id = tolist(data.aws_subnets.public.ids)[0]
}

# Use subnets for an auto-scaling group
resource "aws_autoscaling_group" "web" {
  name                = "web-asg"
  vpc_zone_identifier = data.aws_subnets.public.ids
  min_size            = 2
  max_size            = 10

  launch_template {
    id      = aws_launch_template.web.id
    version = "$Latest"
  }
}

output "public_subnet_ids" {
  value = data.aws_subnets.public.ids
}

output "first_subnet_az" {
  value = data.aws_subnet.first_public.availability_zone
}
```

---

## Data Source: aws_caller_identity

Returns information about the AWS account currently being used.

```hcl
data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

data "aws_partition" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name
  partition  = data.aws_partition.current.partition

  # Build ARN patterns
  arn_prefix = "arn:${local.partition}:iam::${local.account_id}"
}

output "account_info" {
  value = {
    account_id = data.aws_caller_identity.current.account_id
    caller_arn = data.aws_caller_identity.current.arn
    user_id    = data.aws_caller_identity.current.user_id
    region     = data.aws_region.current.name
    partition  = data.aws_partition.current.partition
  }
}

# Use in IAM policies
resource "aws_iam_policy" "s3_access" {
  name = "s3-access-policy"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:ListBucket"]
        Resource = [
          "arn:${local.partition}:s3:::${var.bucket_name}",
          "arn:${local.partition}:s3:::${var.bucket_name}/*"
        ]
      }
    ]
  })
}
```

---

## Data Source: aws_iam_policy_document

A powerful data source that generates IAM policy JSON from HCL — much more readable than writing JSON directly.

```hcl
# Define the policy using HCL (much cleaner than raw JSON)
data "aws_iam_policy_document" "s3_read_policy" {
  statement {
    sid       = "AllowS3Read"
    effect    = "Allow"
    actions   = [
      "s3:GetObject",
      "s3:GetObjectVersion",
      "s3:ListBucket",
    ]
    resources = [
      aws_s3_bucket.data.arn,
      "${aws_s3_bucket.data.arn}/*",
    ]
  }

  statement {
    sid     = "AllowCloudWatchLogs"
    effect  = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = ["*"]
  }

  statement {
    sid     = "DenyDeleteBucket"
    effect  = "Deny"
    actions = ["s3:DeleteBucket"]
    resources = [aws_s3_bucket.data.arn]
  }
}

# Use the generated policy
resource "aws_iam_policy" "s3_read" {
  name   = "s3-read-policy"
  policy = data.aws_iam_policy_document.s3_read_policy.json
}

# Assume role policy document
data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda" {
  name               = "lambda-execution-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}
```

---

## Data Source: aws_ssm_parameter

Read parameters from AWS Systems Manager Parameter Store — great for secrets and shared configuration.

```hcl
# Read a parameter
data "aws_ssm_parameter" "db_host" {
  name = "/myapp/database/host"
}

data "aws_ssm_parameter" "db_password" {
  name            = "/myapp/database/password"
  with_decryption = true           # Decrypt SecureString parameters
}

resource "aws_instance" "app" {
  ami           = data.aws_ami.amazon_linux_2023.id
  instance_type = "t2.micro"

  user_data = <<-EOF
    #!/bin/bash
    export DB_HOST="${data.aws_ssm_parameter.db_host.value}"
    export DB_PASS="${data.aws_ssm_parameter.db_password.value}"
    /opt/app/start.sh
  EOF
}
```

---

## Data Source: External Data

Run an external script and use its output as data.

```hcl
# Run a local script and use its JSON output
data "external" "git_info" {
  program = ["bash", "${path.module}/scripts/git-info.sh"]
}

# scripts/git-info.sh must output JSON:
# { "commit_hash": "abc123", "branch": "main", "author": "dev@example.com" }

resource "aws_instance" "web" {
  ami           = data.aws_ami.amazon_linux_2023.id
  instance_type = "t2.micro"

  tags = {
    Name       = "web-server"
    GitCommit  = data.external.git_info.result.commit_hash
    GitBranch  = data.external.git_info.result.branch
  }
}
```

---

## Data Source Flow Diagram

```mermaid
sequenceDiagram
    participant TF as Terraform Core
    participant State as State File
    participant API as Cloud Provider API

    Note over TF: terraform plan/apply begins
    TF->>API: data.aws_ami: DescribeImages<br/>(filters: name, owner, etc.)
    API-->>TF: Returns matching AMIs
    TF->>TF: Select most_recent AMI
    TF->>API: data.aws_availability_zones:<br/>DescribeAvailabilityZones
    API-->>TF: Returns AZ list
    TF->>API: data.aws_vpc: DescribeVpcs<br/>(filter: default=true)
    API-->>TF: Returns VPC details

    Note over TF: All data sources resolved
    TF->>TF: Build dependency graph<br/>with resolved data values
    TF->>TF: Compute plan diff
    TF->>State: Compare with state

    Note over TF: terraform apply continues
    TF->>API: CreateInstance<br/>(ami from data source)
    API-->>TF: Instance created
    TF->>State: Update state
```

---

## Common Patterns with Data Sources

### Pattern 1: Region-Agnostic AMI Lookup

```hcl
# This configuration works in ANY AWS region
# because the AMI is looked up dynamically
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

resource "aws_instance" "web" {
  ami           = data.aws_ami.amazon_linux.id   # Always correct for the current region
  instance_type = "t2.micro"
}
```

### Pattern 2: Multi-Environment with Data Sources

```hcl
# Look up resources from another Terraform state
data "terraform_remote_state" "networking" {
  backend = "s3"

  config = {
    bucket = "terraform-state-bucket"
    key    = "${var.environment}/networking/terraform.tfstate"
    region = "us-east-1"
  }
}

# Use outputs from the networking state
resource "aws_instance" "app" {
  ami           = data.aws_ami.amazon_linux.id
  instance_type = "t2.micro"
  subnet_id     = data.terraform_remote_state.networking.outputs.private_subnet_ids[0]

  vpc_security_group_ids = [
    data.terraform_remote_state.networking.outputs.app_security_group_id
  ]
}
```

### Pattern 3: ACM Certificate Lookup

```hcl
# Find an existing ACM certificate by domain name
data "aws_acm_certificate" "main" {
  domain      = "*.example.com"
  statuses    = ["ISSUED"]
  most_recent = true
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-2016-08"
  certificate_arn   = data.aws_acm_certificate.main.arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}
```

### Pattern 4: Route53 Zone Lookup

```hcl
# Find an existing hosted zone
data "aws_route53_zone" "main" {
  name         = "example.com."
  private_zone = false
}

resource "aws_route53_record" "app" {
  zone_id = data.aws_route53_zone.main.zone_id
  name    = "app.example.com"
  type    = "A"

  alias {
    name                   = aws_lb.main.dns_name
    zone_id                = aws_lb.main.zone_id
    evaluate_target_health = true
  }
}
```

---

## Data Source Commands

```bash
# SYNTAX — show a data source from state
terraform state show data.aws_ami.amazon_linux_2023

# EXPECTED OUTPUT
# data.aws_ami.amazon_linux_2023:
data "aws_ami" "amazon_linux_2023" {
    architecture          = "x86_64"
    creation_date         = "2024-01-31T00:00:00.000Z"
    description           = "Amazon Linux 2023 AMI 2023.3.20240131.0 x86_64 HVM kernel-6.1"
    hypervisor            = "xen"
    id                    = "ami-0c55b159cbfafe1f0"
    image_type            = "machine"
    most_recent           = true
    name                  = "al2023-ami-2023.3.20240131.0-kernel-6.1-x86_64"
    owner_id              = "137112412989"
    root_device_name      = "/dev/xvda"
    root_device_type      = "ebs"
    virtualization_type   = "hvm"
}
```

```bash
# SYNTAX — test data source values in console
terraform console

> data.aws_ami.amazon_linux_2023.id
"ami-0c55b159cbfafe1f0"

> data.aws_availability_zones.available.names
tolist([
  "us-east-1a",
  "us-east-1b",
  "us-east-1c",
  "us-east-1d",
  "us-east-1e",
  "us-east-1f",
])

> length(data.aws_availability_zones.available.names)
6

> data.aws_caller_identity.current.account_id
"123456789012"

> data.aws_vpc.default.cidr_block
"172.31.0.0/16"
```

---

## Troubleshooting Data Sources

### Common Errors

| Error | Cause | Fix |
|-------|-------|-----|
| `Your query returned no results` | Filters too restrictive or wrong values | Loosen filters, check with AWS CLI |
| `Your query returned more than one result` | Missing `most_recent = true` or filters too broad | Add `most_recent = true` or tighten filters |
| `Error: Unsupported attribute` | Referencing an attribute that does not exist | Check provider docs for available attributes |
| `Data source depends on resource` | Circular dependency | Restructure dependencies or use `depends_on` |

### Debugging with AWS CLI

```bash
# SYNTAX — verify what your AMI filter would return
aws ec2 describe-images \
  --owners amazon \
  --filters "Name=name,Values=al2023-ami-2023.*-x86_64" \
             "Name=state,Values=available" \
  --query "Images | sort_by(@, &CreationDate) | [-1].[ImageId,Name,CreationDate]" \
  --output table

# EXPECTED OUTPUT
-----------------------------------------------------------------
|                        DescribeImages                          |
+------------------------+----------------------------+----------+
|  ami-0c55b159cbfafe1f0 | al2023-ami-2023.3.2024...  | 2024-... |
+------------------------+----------------------------+----------+
```

```bash
# SYNTAX — verify availability zones
aws ec2 describe-availability-zones \
  --query "AvailabilityZones[?State=='available'].[ZoneName,ZoneId]" \
  --output table

# EXPECTED OUTPUT
-----------------------------------
|    DescribeAvailabilityZones     |
+-------------+-------------------+
|  us-east-1a |  use1-az1         |
|  us-east-1b |  use1-az2         |
|  us-east-1c |  use1-az4         |
|  us-east-1d |  use1-az6         |
|  us-east-1e |  use1-az3         |
|  us-east-1f |  use1-az5         |
+-------------+-------------------+
```

---

## Key Takeaways

1. Data sources are read-only queries to existing infrastructure — they never create, modify, or destroy resources, making them completely safe to use.
2. The `data "type" "name"` block syntax mirrors resource blocks, but references use the `data.` prefix: `data.aws_ami.latest.id`.
3. `aws_ami` with `most_recent = true` and filters is the standard pattern for dynamically looking up AMI IDs, making configurations region-agnostic and always up-to-date.
4. `aws_availability_zones` returns the AZ list for the current region, enabling dynamic subnet creation that adapts to any region's available zones.
5. Data sources are evaluated during every `plan` and `apply`, meaning they always reflect the current state of your cloud environment.
6. The `aws_caller_identity` and `aws_region` data sources provide account and region information without hardcoding, essential for building dynamic ARNs and cross-account policies.
7. `aws_iam_policy_document` generates IAM policy JSON from HCL, which is more readable, composable, and less error-prone than writing raw JSON strings.
8. `terraform_remote_state` reads outputs from another Terraform state file, enabling modular architectures where networking, compute, and database layers are managed separately.
9. When a data source query returns no results, debug by reproducing the query with the AWS CLI (e.g., `aws ec2 describe-images`) to verify your filters are correct.
10. Data sources respect provider configuration (region, account, credentials), so they automatically query the correct cloud environment based on your provider setup.
