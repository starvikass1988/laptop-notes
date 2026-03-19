# File 09: Variables and Outputs

**Topic:** Input Variables, Output Values, Local Values, Validation Rules, Sensitive Variables, Variable Precedence

**WHY THIS MATTERS:** Hardcoding values in Terraform configurations makes them rigid and impossible to reuse across environments. Variables transform a one-off configuration into a reusable template that can deploy to dev, staging, and production with different settings. Understanding input variables, output values, local computations, validation rules, sensitive data handling, and the precedence hierarchy of variable sources is essential for writing professional, production-grade Terraform code. Without this, you will either duplicate entire configurations per environment or make dangerous mistakes when values are not what you expect.

---

## Story: The Darshini Restaurant

If you have been to Bangalore, you know Darshini restaurants — the fast, affordable, self-service eateries that serve idli, dosa, vada, and coffee to hundreds of people every hour. What makes them remarkable is their standardized system with customizable inputs.

The menu is fixed — the kitchen knows how to make 30 items. But each customer customizes their order. "Masala dosa, extra crispy, with extra chutney." "Plain dosa, no onion, with sambar on the side." The base recipe (the configuration) is the same, but the inputs (customer preferences) vary. The kitchen does not rewrite the recipe for each customer — it takes the standard recipe and applies the customer's variable inputs.

Now imagine the billing counter. After your meal, the output is a printed bill: total amount, items ordered, GST breakdown. You did not ask for the GST calculation — it is a computed output derived from your inputs. Similarly, Terraform outputs are computed values derived from your resources: the IP address of a server, the DNS name of a load balancer, the connection string of a database. You declare what you want to output, and Terraform computes it.

The Darshini also has a hierarchy of defaults. If you say nothing about chutney, you get coconut chutney (the default). If you say "tomato chutney," that overrides the default. If the manager has put up a sign saying "No mint chutney today," that is a constraint (validation). And the secret recipe for the sambar — that is a sensitive variable that the kitchen uses but never prints on the bill.

---

## Input Variables

Input variables are parameters that customize a Terraform configuration without modifying the source code.

### Variable Declaration

```hcl
# variables.tf

# Basic variable — string with a default
variable "region" {
  description = "AWS region for resource deployment"
  type        = string
  default     = "us-east-1"
}

# Variable without default — MUST be provided
variable "project_name" {
  description = "Name of the project"
  type        = string
  # No default — Terraform will prompt or error if not provided
}

# Number variable
variable "instance_count" {
  description = "Number of EC2 instances to create"
  type        = number
  default     = 1
}

# Boolean variable
variable "enable_monitoring" {
  description = "Enable detailed monitoring on instances"
  type        = bool
  default     = false
}

# List variable
variable "availability_zones" {
  description = "List of availability zones"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

# Map variable
variable "instance_types" {
  description = "Instance types per environment"
  type        = map(string)
  default = {
    dev     = "t2.micro"
    staging = "t2.small"
    prod    = "t2.large"
  }
}

# Set variable
variable "allowed_cidr_blocks" {
  description = "CIDR blocks allowed for SSH access"
  type        = set(string)
  default     = ["10.0.0.0/8", "172.16.0.0/12"]
}

# Object variable (complex structured type)
variable "database_config" {
  description = "Database configuration"
  type = object({
    engine            = string
    version           = string
    instance_class    = string
    allocated_storage = number
    multi_az          = bool
    backup_retention  = number
  })
  default = {
    engine            = "mysql"
    version           = "8.0"
    instance_class    = "db.t3.micro"
    allocated_storage = 20
    multi_az          = false
    backup_retention  = 7
  }
}

# Tuple variable
variable "notification_config" {
  description = "Notification settings: [email, severity_threshold, enabled]"
  type        = tuple([string, number, bool])
  default     = ["admin@example.com", 3, true]
}

# Variable with any type
variable "extra_tags" {
  description = "Additional tags to apply to all resources"
  type        = any
  default     = {}
}
```

### Using Variables in Resources

```hcl
# main.tf — referencing variables with var.<name>

resource "aws_instance" "web" {
  count         = var.instance_count
  ami           = data.aws_ami.latest.id
  instance_type = var.instance_types[var.environment]

  monitoring = var.enable_monitoring

  availability_zone = var.availability_zones[count.index % length(var.availability_zones)]

  tags = merge(
    {
      Name        = "${var.project_name}-web-${count.index}"
      Environment = var.environment
    },
    var.extra_tags
  )
}

resource "aws_db_instance" "main" {
  engine            = var.database_config.engine
  engine_version    = var.database_config.version
  instance_class    = var.database_config.instance_class
  allocated_storage = var.database_config.allocated_storage
  multi_az          = var.database_config.multi_az
  backup_retention_period = var.database_config.backup_retention

  identifier = "${var.project_name}-db"
}
```

---

## Variable Validation

Validation blocks enforce constraints on variable values at plan time.

```hcl
variable "environment" {
  description = "Deployment environment"
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t2.micro"

  validation {
    condition     = can(regex("^t[23]\\.", var.instance_type))
    error_message = "Instance type must be a t2 or t3 type (e.g., t2.micro, t3.small)."
  }
}

variable "cidr_block" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.cidr_block, 0))
    error_message = "Must be a valid CIDR block (e.g., 10.0.0.0/16)."
  }

  validation {
    condition     = tonumber(split("/", var.cidr_block)[1]) <= 24
    error_message = "CIDR block prefix must be /24 or larger (smaller number)."
  }
}

variable "bucket_name" {
  description = "S3 bucket name"
  type        = string

  validation {
    condition     = length(var.bucket_name) >= 3 && length(var.bucket_name) <= 63
    error_message = "Bucket name must be between 3 and 63 characters."
  }

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]*[a-z0-9]$", var.bucket_name))
    error_message = "Bucket name must start and end with lowercase letter or number, and contain only lowercase letters, numbers, hyphens, and dots."
  }
}

# Multiple validation blocks are evaluated independently
variable "port" {
  description = "Application port"
  type        = number
  default     = 8080

  validation {
    condition     = var.port > 0 && var.port < 65536
    error_message = "Port must be between 1 and 65535."
  }

  validation {
    condition     = var.port != 22 && var.port != 3389
    error_message = "Port 22 (SSH) and 3389 (RDP) are not allowed for the application."
  }
}
```

### Validation Error Output

```bash
# SYNTAX
terraform plan -var="environment=test"

# EXPECTED OUTPUT
╷
│ Error: Invalid value for variable
│
│   on variables.tf line 1:
│    1: variable "environment" {
│
│ Environment must be one of: dev, staging, prod.
│
│ This was checked by the validation rule at variables.tf:5,3-13.
╵
```

---

## Sensitive Variables

Mark variables as sensitive to prevent their values from appearing in plan output and logs.

```hcl
variable "db_password" {
  description = "Database master password"
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.db_password) >= 16
    error_message = "Database password must be at least 16 characters."
  }
}

variable "api_key" {
  description = "External API key"
  type        = string
  sensitive   = true
}

# Using sensitive variables
resource "aws_db_instance" "main" {
  identifier     = "production-db"
  engine         = "mysql"
  instance_class = "db.t3.micro"
  username       = "admin"
  password       = var.db_password    # <-- sensitive value
}

resource "aws_ssm_parameter" "api_key" {
  name  = "/app/api_key"
  type  = "SecureString"
  value = var.api_key                 # <-- sensitive value
}
```

### How Sensitive Values Appear in Plan Output

```bash
# SYNTAX
terraform plan

# EXPECTED OUTPUT (sensitive values are hidden)
  # aws_db_instance.main will be created
  + resource "aws_db_instance" "main" {
      + identifier     = "production-db"
      + engine         = "mysql"
      + instance_class = "db.t3.micro"
      + username       = "admin"
      + password       = (sensitive value)     # <-- hidden!
    }
```

**Important:** Sensitive values are still stored in the state file in plain text. Always encrypt your state file and restrict access.

---

## Variable Precedence

Terraform loads variable values from multiple sources. When the same variable is set in multiple places, the later source wins.

### Precedence Hierarchy (Lowest to Highest)

```mermaid
graph BT
    A["1. Default value<br/>(in variable block)"] --> B["2. terraform.tfvars<br/>(auto-loaded)"]
    B --> C["3. terraform.tfvars.json<br/>(auto-loaded)"]
    C --> D["4. *.auto.tfvars<br/>(alphabetical order)"]
    D --> E["5. *.auto.tfvars.json<br/>(alphabetical order)"]
    E --> F["6. -var-file flag<br/>(in order specified)"]
    F --> G["7. -var flag<br/>(in order specified)"]
    G --> H["8. TF_VAR_ environment variable"]

    style A fill:#90EE90,color:#000
    style B fill:#87CEEB,color:#000
    style C fill:#87CEEB,color:#000
    style D fill:#87CEEB,color:#000
    style E fill:#87CEEB,color:#000
    style F fill:#FFA500,color:#000
    style G fill:#FF6347,color:#fff
    style H fill:#DC143C,color:#fff
```

**CORRECTION:** The actual precedence from lowest to highest is:
1. Default values in variable declarations
2. Environment variables (`TF_VAR_*`)
3. `terraform.tfvars` file (auto-loaded)
4. `terraform.tfvars.json` file (auto-loaded)
5. `*.auto.tfvars` / `*.auto.tfvars.json` files (alphabetical)
6. `-var-file` flag (in order specified)
7. `-var` flag (in order specified)

The **`-var` flag has the highest precedence** and always wins.

### Examples of Each Source

#### Source 1: Default Value

```hcl
# variables.tf
variable "region" {
  default = "us-east-1"    # used if nothing else sets it
}
```

#### Source 2: Environment Variables

```bash
# SYNTAX — set variable via environment
export TF_VAR_region="eu-west-1"
export TF_VAR_instance_count=5
export TF_VAR_enable_monitoring=true

# For complex types, use JSON:
export TF_VAR_availability_zones='["eu-west-1a","eu-west-1b"]'
export TF_VAR_instance_types='{"dev":"t2.micro","prod":"t2.large"}'
```

#### Source 3: terraform.tfvars (Auto-loaded)

```hcl
# terraform.tfvars — automatically loaded by Terraform
region         = "us-west-2"
instance_count = 3
project_name   = "my-application"
environment    = "staging"

# Complex types
availability_zones = ["us-west-2a", "us-west-2b"]

instance_types = {
  dev     = "t2.micro"
  staging = "t2.small"
  prod    = "t2.xlarge"
}

database_config = {
  engine            = "postgres"
  version           = "15"
  instance_class    = "db.r5.large"
  allocated_storage = 100
  multi_az          = true
  backup_retention  = 30
}
```

#### Source 4: *.auto.tfvars (Auto-loaded, Alphabetical)

```hcl
# prod.auto.tfvars — auto-loaded because it ends with .auto.tfvars
environment    = "prod"
instance_count = 10
enable_monitoring = true
```

#### Source 5: -var-file Flag

```bash
# SYNTAX
terraform plan -var-file="environments/prod.tfvars"

# environments/prod.tfvars
region         = "us-east-1"
environment    = "prod"
instance_count = 10
instance_type  = "t2.xlarge"
```

#### Source 6: -var Flag (Highest Precedence)

```bash
# SYNTAX — override any variable from the command line
terraform plan -var="region=ap-south-1" -var="instance_count=1"

# This wins over ALL other sources
```

### Practical Example: Variable Precedence in Action

```hcl
# variables.tf
variable "environment" {
  default = "dev"          # Priority 1 (lowest)
}
```

```bash
# Set via environment variable
export TF_VAR_environment="staging"    # Priority 2
```

```hcl
# terraform.tfvars
environment = "qa"                     # Priority 3
```

```hcl
# prod.auto.tfvars
environment = "preprod"                # Priority 5
```

```bash
# Command line
terraform plan -var="environment=prod"  # Priority 7 (highest) — WINS
```

Result: `var.environment` = `"prod"`

---

## Output Values

Outputs expose values from your Terraform configuration for:
- Displaying information after `apply`
- Passing data between modules
- Querying with `terraform output` for scripts

### Output Declaration

```hcl
# outputs.tf

# Simple string output
output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.main.id
}

# Output with a conditional
output "database_endpoint" {
  description = "Database connection endpoint"
  value       = var.create_database ? aws_db_instance.main[0].endpoint : "No database created"
}

# Sensitive output
output "db_password" {
  description = "Database password (sensitive)"
  value       = aws_db_instance.main.password
  sensitive   = true
}

# Complex output
output "instance_details" {
  description = "Details of all web instances"
  value = {
    for idx, instance in aws_instance.web :
    "web-${idx}" => {
      id         = instance.id
      public_ip  = instance.public_ip
      private_ip = instance.private_ip
      az         = instance.availability_zone
    }
  }
}

# List output
output "all_instance_ips" {
  description = "List of all instance public IPs"
  value       = aws_instance.web[*].public_ip
}

# Output that depends on a precondition
output "load_balancer_dns" {
  description = "DNS name of the load balancer"
  value       = aws_lb.main.dns_name

  precondition {
    condition     = aws_lb.main.dns_name != ""
    error_message = "Load balancer DNS name is empty — deployment may have failed."
  }
}
```

### Querying Outputs

```bash
# SYNTAX — show all outputs
terraform output

# EXPECTED OUTPUT
all_instance_ips = [
  "54.123.45.67",
  "54.123.45.68",
  "54.123.45.69",
]
db_password = <sensitive>
instance_details = {
  "web-0" = {
    "az" = "us-east-1a"
    "id" = "i-0abc123"
    "private_ip" = "10.0.1.42"
    "public_ip" = "54.123.45.67"
  }
  ...
}
vpc_id = "vpc-0123456789"
```

```bash
# SYNTAX — get a specific output
terraform output vpc_id

# EXPECTED OUTPUT
"vpc-0123456789"
```

```bash
# SYNTAX — get raw value (no quotes, useful for scripting)
terraform output -raw vpc_id

# EXPECTED OUTPUT
vpc-0123456789
```

```bash
# SYNTAX — get output as JSON
terraform output -json instance_details

# EXPECTED OUTPUT
{
  "web-0": {
    "az": "us-east-1a",
    "id": "i-0abc123",
    "private_ip": "10.0.1.42",
    "public_ip": "54.123.45.67"
  }
}
```

```bash
# SYNTAX — use output in a bash script
INSTANCE_IP=$(terraform output -raw all_instance_ips | head -1)
ssh ec2-user@$INSTANCE_IP

# SYNTAX — use output with jq
terraform output -json instance_details | jq -r '."web-0".public_ip'

# EXPECTED OUTPUT
54.123.45.67
```

---

## Local Values

Locals are computed values within a module — like local variables in a programming language. They reduce repetition and improve readability.

### Defining Locals

```hcl
# locals.tf

locals {
  # Simple computed values
  project_prefix = "${var.project_name}-${var.environment}"
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    Team        = var.team_name
    CostCenter  = var.cost_center
  }

  # Conditional logic
  is_production   = var.environment == "prod"
  instance_type   = local.is_production ? "t2.large" : "t2.micro"
  instance_count  = local.is_production ? 3 : 1
  enable_backups  = local.is_production ? true : false

  # Computed from other locals
  name_prefix = "${local.project_prefix}-${var.region}"

  # Complex transformations
  subnet_cidrs = {
    for idx, az in var.availability_zones :
    az => cidrsubnet(var.vpc_cidr, 8, idx)
  }
  # Result: { "us-east-1a" = "10.0.0.0/24", "us-east-1b" = "10.0.1.0/24", ... }

  # Merging maps
  all_tags = merge(local.common_tags, var.extra_tags)

  # Flatten nested structures
  ingress_rules = flatten([
    for env, config in var.environments : [
      for port in config.allowed_ports : {
        environment = env
        port        = port
        cidr        = config.cidr_block
      }
    ]
  ])
}
```

### Using Locals in Resources

```hcl
resource "aws_instance" "web" {
  count         = local.instance_count
  ami           = data.aws_ami.latest.id
  instance_type = local.instance_type

  tags = merge(local.all_tags, {
    Name = "${local.project_prefix}-web-${count.index}"
    Role = "web-server"
  })
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr
  tags       = merge(local.all_tags, { Name = "${local.project_prefix}-vpc" })
}

resource "aws_subnet" "main" {
  for_each = local.subnet_cidrs

  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value
  availability_zone = each.key

  tags = merge(local.all_tags, {
    Name = "${local.project_prefix}-subnet-${each.key}"
  })
}
```

### Variables vs Locals — When to Use Which

| Feature | Variables (`var.`) | Locals (`local.`) |
|---------|-------------------|-------------------|
| **Set by** | User/caller | Computed in config |
| **Changeable** | Yes (per environment) | No (derived from config) |
| **Declared in** | `variable` blocks | `locals` blocks |
| **Purpose** | Accept external input | Reduce repetition, compute values |
| **Exposed** | Can be set from CLI, env, files | Internal to the module |
| **Example** | `var.region = "us-east-1"` | `local.name_prefix = "${var.project}-${var.env}"` |

**Rule of thumb:** If a value comes from outside the configuration, use a variable. If a value is computed from other values inside the configuration, use a local.

---

## File Organization for Variables

### Recommended File Structure

```
project/
  main.tf              # Resource definitions
  providers.tf         # Provider configuration
  variables.tf         # ALL variable declarations
  outputs.tf           # ALL output declarations
  locals.tf            # ALL local value definitions
  terraform.tfvars     # Default variable values (auto-loaded)
  environments/
    dev.tfvars         # Dev-specific values
    staging.tfvars     # Staging-specific values
    prod.tfvars        # Production-specific values
```

### Using Per-Environment Variable Files

```bash
# SYNTAX — deploy to dev
terraform plan -var-file="environments/dev.tfvars"

# SYNTAX — deploy to staging
terraform plan -var-file="environments/staging.tfvars"

# SYNTAX — deploy to production
terraform plan -var-file="environments/prod.tfvars"
```

```hcl
# environments/dev.tfvars
environment    = "dev"
instance_count = 1
instance_type  = "t2.micro"
enable_monitoring = false
database_config = {
  engine            = "mysql"
  version           = "8.0"
  instance_class    = "db.t3.micro"
  allocated_storage = 20
  multi_az          = false
  backup_retention  = 1
}
```

```hcl
# environments/prod.tfvars
environment    = "prod"
instance_count = 5
instance_type  = "t2.xlarge"
enable_monitoring = true
database_config = {
  engine            = "mysql"
  version           = "8.0"
  instance_class    = "db.r5.2xlarge"
  allocated_storage = 500
  multi_az          = true
  backup_retention  = 30
}
```

---

## Nullable Variables

By default, variables with defaults can be set to `null`, which uses the default. You can control this with `nullable`:

```hcl
variable "optional_name" {
  type     = string
  default  = "default-name"
  nullable = false            # Cannot be set to null
}

variable "override_ami" {
  type     = string
  default  = null             # Explicitly nullable
  nullable = true
}

# Usage
resource "aws_instance" "web" {
  ami = var.override_ami != null ? var.override_ami : data.aws_ami.latest.id
}
```

---

## Key Takeaways

1. Input variables parameterize Terraform configurations, supporting types: string, number, bool, list, map, set, object, and tuple.
2. Variables without a `default` value are required — Terraform will error if they are not provided from any source.
3. Variable validation blocks enforce constraints at plan time, catching invalid inputs before any resources are created or modified.
4. Sensitive variables (`sensitive = true`) hide values from plan output and logs, but values are still stored in plain text in the state file.
5. Variable precedence from lowest to highest: default value, environment variables (`TF_VAR_*`), `terraform.tfvars`, `*.auto.tfvars`, `-var-file` flag, `-var` flag — the `-var` flag always wins.
6. Output values expose resource attributes for display, scripting (`terraform output -raw`), and passing data between modules.
7. Local values (`locals {}`) reduce repetition and compute derived values — use them for common tags, naming prefixes, conditional logic, and complex transformations.
8. Use variables for values that change between environments (external input) and locals for values computed from other configuration values (internal computation).
9. Organize variables into separate files: `variables.tf` for declarations, `terraform.tfvars` for defaults, and `environments/*.tfvars` for per-environment overrides.
10. Per-environment variable files (`-var-file="environments/prod.tfvars"`) enable a single Terraform configuration to deploy to multiple environments with different settings.
