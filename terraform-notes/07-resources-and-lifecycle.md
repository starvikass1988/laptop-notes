# File 07: Resources and Lifecycle

**Topic:** Resource Blocks, Dependencies (Implicit and Explicit), Lifecycle Meta-Arguments, Provisioners

**WHY THIS MATTERS:** Resources are the fundamental building blocks of Terraform — every piece of infrastructure you create is a resource. Understanding how resources relate to each other through dependencies, how Terraform decides the order of operations, and how lifecycle meta-arguments control creation, update, and destruction behavior is critical. Without this knowledge, you will face mysterious "resource not found" errors (dependency issues), unnecessary downtime (missing `create_before_destroy`), and accidental data loss (missing `prevent_destroy`). This file covers everything about the resource lifecycle.

---

## Story: The Joint Family House

In a traditional Indian joint family, building a house is a community affair with strict dependencies. You cannot install the roof before the walls are built. You cannot build walls before the foundation is laid. You cannot lay the foundation before the land is cleared and leveled. These are natural, implicit dependencies — one step physically requires the completion of another.

But there are also explicit dependencies that are not physically obvious. The family decides that the pooja room must be completed before any other room, even though structurally it has no dependency on others — this is a cultural requirement, an explicit dependency declared by the family. Similarly, the kitchen chimney must be installed before the ceiling is plastered in the kitchen, even though a builder from outside the family would not know this without being told.

The family also has lifecycle rules. The ancestral prayer alcove must never be demolished during renovations — it has `prevent_destroy` protection. When the old wooden doors are replaced, the new doors must be hung before the old ones are removed, so the house is never left open — this is `create_before_destroy`. And certain decorative elements on the outside walls are managed by a different craftsman and should be ignored during general renovations — these have `ignore_changes` applied. The house evolves over generations, but these lifecycle rules ensure continuity, safety, and respect for tradition.

---

## Resource Block Anatomy

```hcl
# Full resource block structure
resource "PROVIDER_TYPE" "LOCAL_NAME" {
  # Arguments — configure the resource
  argument_1 = "value"
  argument_2 = 42
  argument_3 = true

  # Nested block arguments
  nested_block {
    nested_arg = "value"
  }

  # Meta-arguments — control Terraform behavior
  count      = 1                    # or for_each
  provider   = aws.eu              # specific provider alias
  depends_on = [aws_vpc.main]      # explicit dependency

  lifecycle {
    create_before_destroy = true
    prevent_destroy       = false
    ignore_changes        = [tags]
    replace_triggered_by  = [null_resource.trigger.id]
  }

  # Provisioners (use sparingly)
  provisioner "local-exec" {
    command = "echo 'Resource created'"
  }
}
```

### Resource Naming Convention

```hcl
# resource "PROVIDER_RESOURCE_TYPE" "LOCAL_NAME"
#           ^^^^^^^^^^^^^^^^^^^^^^^^^  ^^^^^^^^^^
#           From the provider           You choose this
#           (e.g., aws_instance)        (e.g., web_server)

resource "aws_instance" "web_server" { ... }
resource "aws_s3_bucket" "data_lake" { ... }
resource "google_compute_instance" "api_server" { ... }
resource "azurerm_virtual_machine" "db_server" { ... }
```

**Referencing a resource:** `PROVIDER_TYPE.LOCAL_NAME.ATTRIBUTE`

```hcl
# Examples
aws_instance.web_server.id
aws_instance.web_server.public_ip
aws_s3_bucket.data_lake.arn
google_compute_instance.api_server.self_link
```

---

## Dependencies

Terraform must create resources in the correct order. There are two types of dependencies.

### Implicit Dependencies (Automatic)

When one resource references another resource's attribute, Terraform automatically creates a dependency:

```hcl
# VPC is created FIRST because the subnet references it
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
}

# Subnet is created SECOND — it depends on the VPC
resource "aws_subnet" "public" {
  vpc_id     = aws_vpc.main.id        # <-- implicit dependency on aws_vpc.main
  cidr_block = "10.0.1.0/24"
}

# Security Group is created SECOND (parallel with subnet) — depends on VPC
resource "aws_security_group" "web" {
  vpc_id = aws_vpc.main.id            # <-- implicit dependency on aws_vpc.main
  name   = "web-sg"

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# EC2 instance is created LAST — depends on both subnet and security group
resource "aws_instance" "web" {
  ami                    = "ami-0c55b159cbfafe1f0"
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.public.id              # <-- depends on subnet
  vpc_security_group_ids = [aws_security_group.web.id]       # <-- depends on SG
}
```

### Dependency Graph Visualization

```mermaid
graph TD
    VPC["aws_vpc.main"] --> SUBNET["aws_subnet.public"]
    VPC --> SG["aws_security_group.web"]
    SUBNET --> EC2["aws_instance.web"]
    SG --> EC2

    style VPC fill:#4169E1,color:#fff
    style SUBNET fill:#7B68EE,color:#fff
    style SG fill:#7B68EE,color:#fff
    style EC2 fill:#228B22,color:#fff
```

**Creation order:** VPC --> (Subnet + Security Group in parallel) --> EC2 Instance
**Destruction order:** EC2 Instance --> (Subnet + Security Group in parallel) --> VPC

### Explicit Dependencies (`depends_on`)

Sometimes there is no attribute reference, but a dependency still exists. Use `depends_on`:

```hcl
# The IAM role policy must exist before the Lambda function
# but the Lambda doesn't reference the policy directly

resource "aws_iam_role" "lambda_role" {
  name = "lambda-execution-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_logs" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_lambda_function" "api" {
  function_name = "api-handler"
  role          = aws_iam_role.lambda_role.arn    # implicit dep on role
  handler       = "index.handler"
  runtime       = "nodejs18.x"
  filename      = "lambda.zip"

  # Explicit dependency: wait for the policy attachment
  # Without this, Lambda might be created before it has CloudWatch permissions
  depends_on = [aws_iam_role_policy_attachment.lambda_logs]
}
```

**When to use `depends_on`:**
- IAM policies that must exist before the resource that uses them
- Network infrastructure that must be ready before services are deployed
- Any hidden dependency not captured by attribute references

**When NOT to use `depends_on`:**
- When an implicit dependency already exists (attribute reference)
- To force ordering that is not actually required (this slows down applies)

---

## Lifecycle Meta-Arguments

The `lifecycle` block controls how Terraform handles resource creation, updates, and destruction.

### Lifecycle Behavior Diagram

```mermaid
flowchart TD
    subgraph "Normal Update"
        A1["Detect Change"] --> A2["Destroy Old"]
        A2 --> A3["Create New"]
    end

    subgraph "create_before_destroy"
        B1["Detect Change"] --> B2["Create New"]
        B2 --> B3["Destroy Old"]
    end

    subgraph "prevent_destroy"
        C1["Detect Destroy"] --> C2["ERROR:<br/>Cannot destroy"]
    end

    subgraph "ignore_changes"
        D1["Detect Change<br/>to ignored attr"] --> D2["No action"]
    end

    subgraph "replace_triggered_by"
        E1["Referenced resource<br/>changes"] --> E2["Force replacement<br/>of this resource"]
    end

    style A2 fill:#DC143C,color:#fff
    style A3 fill:#228B22,color:#fff
    style B2 fill:#228B22,color:#fff
    style B3 fill:#DC143C,color:#fff
    style C2 fill:#DC143C,color:#fff
    style D2 fill:#808080,color:#fff
    style E2 fill:#FFD700,color:#000
```

### `create_before_destroy`

By default, when Terraform must replace a resource (destroy + recreate), it destroys first, then creates. With `create_before_destroy = true`, Terraform creates the new resource first, then destroys the old one. This prevents downtime.

```hcl
resource "aws_instance" "web" {
  ami           = "ami-NEW-VERSION"
  instance_type = "t2.micro"

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name = "web-server"
  }
}

# What happens when the AMI changes:
# WITHOUT create_before_destroy:
#   1. Destroy old instance (DOWNTIME STARTS)
#   2. Create new instance (DOWNTIME ENDS)

# WITH create_before_destroy:
#   1. Create new instance
#   2. Update any references
#   3. Destroy old instance
#   (ZERO DOWNTIME)
```

**Use cases:**
- Web servers behind load balancers
- Database read replicas
- Any resource where downtime is unacceptable

### `prevent_destroy`

Adds a safety check that prevents Terraform from destroying the resource. If destruction is attempted, Terraform will error out.

```hcl
resource "aws_db_instance" "production" {
  identifier     = "production-database"
  engine         = "mysql"
  engine_version = "8.0"
  instance_class = "db.r5.large"
  allocated_storage = 100

  lifecycle {
    prevent_destroy = true
  }
}

# If you try to destroy:
# terraform destroy
#
# EXPECTED ERROR:
# Error: Instance cannot be destroyed
#
#   on main.tf line 1:
#    1: resource "aws_db_instance" "production" {
#
# Resource aws_db_instance.production has lifecycle.prevent_destroy
# set, but the plan calls for this resource to be destroyed. To avoid
# this error and continue with the plan, either disable
# lifecycle.prevent_destroy or reduce the scope of the destroy using
# the -target flag.
```

**Use cases:**
- Production databases
- S3 buckets with critical data
- DNS zones
- Any resource where accidental deletion would be catastrophic

**Important:** `prevent_destroy` does NOT prevent destruction if you remove the resource block entirely from your configuration. It only prevents destruction when the resource still exists in config. To fully protect, combine with AWS resource-level protections (deletion protection, MFA delete, etc.).

### `ignore_changes`

Tells Terraform to ignore changes to specific attributes. Useful when external systems modify resources outside of Terraform.

```hcl
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"

  lifecycle {
    # Ignore changes to tags made by auto-scaling or other AWS services
    ignore_changes = [tags, tags_all]
  }
}

# More specific examples:
resource "aws_autoscaling_group" "web" {
  name                = "web-asg"
  min_size            = 2
  max_size            = 10
  desired_capacity    = 2         # Auto-scaling changes this
  launch_template {
    id      = aws_launch_template.web.id
    version = "$Latest"
  }

  lifecycle {
    # Auto-scaling adjusts desired_capacity — don't fight it
    ignore_changes = [desired_capacity]
  }
}

# Ignore ALL changes (resource is fully managed externally after creation)
resource "aws_instance" "legacy" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"

  lifecycle {
    ignore_changes = all
  }
}
```

**Use cases:**
- Auto-scaling groups (desired capacity changes dynamically)
- Resources with tags managed by AWS services (Cost Explorer, etc.)
- Kubernetes resources modified by controllers
- Any attribute managed by an external process

### `replace_triggered_by`

Forces a resource to be replaced when a referenced resource or attribute changes.

```hcl
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"

  lifecycle {
    # If the AMI data source finds a new AMI, replace this instance
    replace_triggered_by = [
      aws_launch_template.web.latest_version
    ]
  }
}

# Trigger replacement based on a null_resource
resource "null_resource" "force_replace" {
  triggers = {
    # Change this value to force replacement
    version = "2.0"
  }
}

resource "aws_instance" "app" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"

  lifecycle {
    replace_triggered_by = [null_resource.force_replace.id]
  }
}
```

### `precondition` and `postcondition`

Validation checks that run during plan and apply:

```hcl
resource "aws_instance" "web" {
  ami           = var.ami_id
  instance_type = var.instance_type

  lifecycle {
    # Check BEFORE creation
    precondition {
      condition     = contains(["t2.micro", "t2.small", "t2.medium"], var.instance_type)
      error_message = "Instance type must be t2.micro, t2.small, or t2.medium for this environment."
    }

    # Check AFTER creation
    postcondition {
      condition     = self.public_ip != ""
      error_message = "The instance must have a public IP address."
    }
  }
}
```

---

## Resource Meta-Arguments

### `count` — Create Multiple Identical Resources

```hcl
variable "instance_count" {
  default = 3
}

resource "aws_instance" "web" {
  count         = var.instance_count
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"

  tags = {
    Name = "web-server-${count.index}"     # web-server-0, web-server-1, web-server-2
  }
}

# Reference a specific instance
output "first_instance_ip" {
  value = aws_instance.web[0].public_ip
}

# Reference all instances
output "all_instance_ips" {
  value = aws_instance.web[*].public_ip
}
```

### `for_each` — Create Resources from a Map or Set

```hcl
variable "instances" {
  default = {
    web = { type = "t2.micro", az = "us-east-1a" }
    api = { type = "t2.small", az = "us-east-1b" }
    worker = { type = "t2.medium", az = "us-east-1c" }
  }
}

resource "aws_instance" "servers" {
  for_each      = var.instances
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = each.value.type
  availability_zone = each.value.az

  tags = {
    Name = "${each.key}-server"     # web-server, api-server, worker-server
    Role = each.key
  }
}

# Reference a specific instance
output "web_ip" {
  value = aws_instance.servers["web"].public_ip
}

# Reference all instances
output "all_ips" {
  value = { for k, v in aws_instance.servers : k => v.public_ip }
}
```

### `count` vs `for_each` — When to Use Which

| Feature | `count` | `for_each` |
|---------|---------|------------|
| **Input** | Number | Map or Set |
| **Index** | `count.index` (0, 1, 2...) | `each.key` / `each.value` |
| **Reference** | `resource[0]`, `resource[1]` | `resource["key"]` |
| **Reordering** | Adding/removing shifts ALL indices | Adding/removing only affects that key |
| **Best for** | Identical resources, conditional creation | Named resources, heterogeneous configs |

**Critical difference:** If you have 3 instances with `count = 3` and remove the middle one, Terraform will destroy and recreate resources because indices shift. With `for_each`, removing one key only affects that specific resource.

---

## Provisioners (Use Sparingly)

Provisioners execute scripts on resources after creation. They are a **last resort** — prefer cloud-init, user_data, or configuration management tools.

### `local-exec` — Run Command on Your Machine

```hcl
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"

  provisioner "local-exec" {
    command = "echo 'Instance ${self.id} created with IP ${self.public_ip}' >> instances.log"
  }

  # Run on destroy
  provisioner "local-exec" {
    when    = destroy
    command = "echo 'Instance ${self.id} is being destroyed' >> instances.log"
  }
}
```

### `remote-exec` — Run Command on the Remote Resource

```hcl
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"
  key_name      = "my-key-pair"

  connection {
    type        = "ssh"
    user        = "ec2-user"
    private_key = file("~/.ssh/my-key.pem")
    host        = self.public_ip
  }

  provisioner "remote-exec" {
    inline = [
      "sudo yum update -y",
      "sudo yum install -y nginx",
      "sudo systemctl start nginx",
    ]
  }
}
```

### `file` — Copy Files to Remote Resource

```hcl
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"
  key_name      = "my-key-pair"

  connection {
    type        = "ssh"
    user        = "ec2-user"
    private_key = file("~/.ssh/my-key.pem")
    host        = self.public_ip
  }

  provisioner "file" {
    source      = "configs/nginx.conf"
    destination = "/tmp/nginx.conf"
  }

  provisioner "remote-exec" {
    inline = [
      "sudo mv /tmp/nginx.conf /etc/nginx/nginx.conf",
      "sudo systemctl restart nginx",
    ]
  }
}
```

### Why Provisioners are a Last Resort

| Problem | Better Alternative |
|---------|-------------------|
| Install software on EC2 | `user_data` with cloud-init |
| Configure servers | Ansible, Chef, Puppet |
| Run scripts after creation | AWS SSM Run Command |
| Build AMIs | Packer |
| Store provisioning results | Use outputs and data sources |

```hcl
# PREFERRED: Use user_data instead of provisioners
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"

  user_data = <<-EOF
    #!/bin/bash
    yum update -y
    yum install -y nginx
    systemctl start nginx
    systemctl enable nginx
  EOF

  user_data_replace_on_change = true

  tags = {
    Name = "web-server"
  }
}
```

---

## Resource Import

Bring existing infrastructure under Terraform management.

### Classic Import Command

```bash
# SYNTAX
terraform import RESOURCE_ADDRESS RESOURCE_ID

# Example: Import an existing EC2 instance
# SYNTAX
terraform import aws_instance.web i-0abc123def456789

# EXPECTED OUTPUT
aws_instance.web: Importing from ID "i-0abc123def456789"...
aws_instance.web: Import prepared!
  Prepared aws_instance for import
aws_instance.web: Refreshing state... [id=i-0abc123def456789]

Import successful!
```

### Import Block (Terraform 1.5+)

```hcl
# import.tf — declarative import
import {
  to = aws_instance.web
  id = "i-0abc123def456789"
}

# Then run: terraform plan -generate-config-out=generated.tf
# Terraform will generate the resource configuration for you
```

```bash
# SYNTAX
terraform plan -generate-config-out=generated.tf

# EXPECTED OUTPUT
aws_instance.web: Preparing import... [id=i-0abc123def456789]
aws_instance.web: Refreshing state... [id=i-0abc123def456789]

Terraform will perform the following actions:

  # aws_instance.web will be imported
    resource "aws_instance" "web" {
        ami                          = "ami-0c55b159cbfafe1f0"
        instance_type                = "t2.micro"
        ...
    }

Plan: 1 to import, 0 to add, 0 to change, 0 to destroy.
```

---

## Moved Block — Refactoring Resources

When you rename a resource or move it into a module, use the `moved` block to preserve state:

```hcl
# OLD configuration
# resource "aws_instance" "web" { ... }

# NEW configuration (renamed)
resource "aws_instance" "web_server" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"
}

# Tell Terraform about the rename
moved {
  from = aws_instance.web
  to   = aws_instance.web_server
}
```

```bash
# SYNTAX
terraform plan

# EXPECTED OUTPUT
  # aws_instance.web has moved to aws_instance.web_server
    resource "aws_instance" "web_server" {
        id            = "i-0abc123def456789"
        # (no changes to attributes)
    }

Plan: 0 to add, 0 to change, 0 to destroy.
(1 resource instance will be moved.)
```

---

## Timeouts

Many resources support custom timeouts for long-running operations:

```hcl
resource "aws_db_instance" "production" {
  identifier     = "production-db"
  engine         = "mysql"
  instance_class = "db.r5.large"

  timeouts {
    create = "60m"     # Allow up to 60 minutes for creation
    update = "45m"     # Allow up to 45 minutes for updates
    delete = "30m"     # Allow up to 30 minutes for deletion
  }
}

resource "aws_eks_cluster" "main" {
  name     = "production-cluster"
  role_arn = aws_iam_role.eks.arn

  vpc_config {
    subnet_ids = var.subnet_ids
  }

  timeouts {
    create = "30m"
    update = "60m"
    delete = "15m"
  }
}
```

---

## Key Takeaways

1. Every piece of infrastructure in Terraform is a resource block with the format `resource "TYPE" "NAME" { ... }`, and resources are referenced using `TYPE.NAME.ATTRIBUTE`.
2. Implicit dependencies are created automatically when one resource references another's attribute — Terraform builds a DAG and executes operations in the correct order.
3. Explicit dependencies (`depends_on`) should only be used when there is a hidden dependency not captured by attribute references, such as IAM policy attachments.
4. `create_before_destroy = true` prevents downtime by creating the replacement resource before destroying the original — essential for web servers and load-balanced services.
5. `prevent_destroy = true` is a safety net that errors if Terraform tries to destroy the resource — use it on production databases, critical storage, and DNS zones.
6. `ignore_changes` tells Terraform to skip specific attributes that are managed externally, such as auto-scaling group desired capacity or tags added by AWS services.
7. Use `for_each` (with maps/sets) over `count` (with numbers) when creating multiple resources — `for_each` is more stable when adding or removing items.
8. Provisioners (`local-exec`, `remote-exec`, `file`) are a last resort — prefer `user_data`, cloud-init, or configuration management tools like Ansible.
9. The `import` block (Terraform 1.5+) and `moved` block enable safe adoption of existing infrastructure and refactoring of resource names without destroying and recreating.
10. Resource timeouts can be customized for long-running operations like database creation or Kubernetes cluster provisioning.
