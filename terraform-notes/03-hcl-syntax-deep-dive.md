# File 03: HCL Syntax Deep Dive

**Topic:** Blocks, Arguments, Types, Expressions, Interpolation, and Functions

**WHY THIS MATTERS:** HCL (HashiCorp Configuration Language) is the language you write every single Terraform file in. If you do not deeply understand HCL syntax — blocks, arguments, expressions, types, interpolation — you will be stuck copying and pasting examples without understanding why they work. Mastering HCL turns you from someone who "uses Terraform" into someone who "thinks in Terraform." Every error message you encounter will make sense once you understand the underlying syntax.

---

## Story: The Dabbawala Notation System

In Mumbai, the Dabbawala system delivers over 200,000 lunches daily with an error rate of roughly 1 in 16 million — better than most enterprise software. How? Through a remarkably precise coding system painted on each dabba (lunchbox). A series of colored symbols, numbers, and letters on the lid encodes everything: the pickup address, the destination building, the floor number, the delivery route, and the return path.

Each symbol has a specific position and meaning. The first group identifies the origin station. The second group encodes the destination station. A color marking indicates the route. A number indicates the building. Another number indicates the floor. This is not freestyle notation — it is a strict grammar. If you paint the building number where the station code should be, the entire system breaks. Yet within this grammar, the system is expressive enough to encode any address in Mumbai.

HCL works the same way. It has a strict grammar — blocks have types, labels, and bodies; arguments have names and values; expressions follow precedence rules. Yet within this grammar, you can express any infrastructure configuration imaginable. The Dabbawalas do not need to understand the entire Mumbai road network — they just need to read the notation correctly. Similarly, you do not need to memorize every AWS service — you need to master HCL syntax, and the rest follows.

---

## HCL Block Anatomy

Everything in Terraform is a **block**. Understanding block structure is the single most important concept in HCL.

```mermaid
graph TD
    subgraph "HCL Block Anatomy"
        A["BLOCK TYPE"] --> B["LABEL 1 (type)"]
        B --> C["LABEL 2 (name)"]
        C --> D["BODY { }"]
        D --> E["argument = value"]
        D --> F["nested_block { }"]
    end

    subgraph "Example: resource block"
        G["resource"] --> H["\"aws_instance\""]
        H --> I["\"web\""]
        I --> J["{ ... }"]
        J --> K["ami = \"ami-abc123\""]
        J --> L["tags { Name = \"web\" }"]
    end

    style A fill:#4169E1,color:#fff
    style B fill:#FFD700,color:#000
    style C fill:#FFD700,color:#000
    style D fill:#228B22,color:#fff
    style G fill:#4169E1,color:#fff
    style H fill:#FFD700,color:#000
    style I fill:#FFD700,color:#000
    style J fill:#228B22,color:#fff
```

### Block Structure

```hcl
# Generic block structure:
# block_type "label_1" "label_2" {
#   argument_name = argument_value
#
#   nested_block {
#     nested_argument = nested_value
#   }
# }

# Real example:
resource "aws_instance" "web_server" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"

  tags = {
    Name        = "Web Server"
    Environment = "production"
  }

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
  }
}
```

### Block Types in Terraform

| Block Type | Labels | Purpose | Example |
|-----------|--------|---------|---------|
| `terraform` | None | Global settings, backend, required_providers | `terraform { ... }` |
| `provider` | 1 (provider name) | Configure a provider | `provider "aws" { ... }` |
| `resource` | 2 (type, name) | Create infrastructure | `resource "aws_instance" "web" { ... }` |
| `data` | 2 (type, name) | Read existing infrastructure | `data "aws_ami" "latest" { ... }` |
| `variable` | 1 (variable name) | Declare input variable | `variable "region" { ... }` |
| `output` | 1 (output name) | Declare output value | `output "ip" { ... }` |
| `locals` | None | Define local values | `locals { ... }` |
| `module` | 1 (module name) | Use a reusable module | `module "vpc" { ... }` |

---

## Arguments and Attributes

### Arguments (What You Set)

Arguments are name-value pairs inside a block that configure the resource:

```hcl
resource "aws_instance" "web" {
  # These are all ARGUMENTS — you set them
  ami           = "ami-0c55b159cbfafe1f0"    # string
  instance_type = "t2.micro"                  # string
  monitoring    = true                         # boolean
  count         = 3                            # number

  tags = {                                     # map
    Name = "web-server"
  }
}
```

### Attributes (What You Read)

Attributes are values exported by a resource after creation. You reference them using `TYPE.NAME.ATTRIBUTE`:

```hcl
# After aws_instance.web is created, it exports attributes:
# aws_instance.web.id           --> "i-0abc123def456789"
# aws_instance.web.public_ip    --> "54.123.45.67"
# aws_instance.web.arn          --> "arn:aws:ec2:us-east-1:123456789:instance/i-0abc123"
# aws_instance.web.private_dns  --> "ip-10-0-1-42.ec2.internal"

# Use them in other resources:
resource "aws_eip" "web_ip" {
  instance = aws_instance.web.id    # reference an attribute
}

output "server_ip" {
  value = aws_instance.web.public_ip
}
```

---

## HCL Data Types

### Primitive Types

```hcl
# STRING — text enclosed in double quotes
variable "region" {
  type    = string
  default = "us-east-1"
}

# NUMBER — integer or floating point, no quotes
variable "instance_count" {
  type    = number
  default = 3
}

# BOOLEAN — true or false, no quotes
variable "enable_monitoring" {
  type    = bool
  default = true
}
```

### Collection Types

```hcl
# LIST — ordered sequence of values (same type)
variable "availability_zones" {
  type    = list(string)
  default = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

# Access by index (zero-based):
# var.availability_zones[0]  --> "us-east-1a"
# var.availability_zones[1]  --> "us-east-1b"

# MAP — key-value pairs (same value type)
variable "instance_tags" {
  type = map(string)
  default = {
    Name        = "web-server"
    Environment = "production"
    Team        = "platform"
  }
}

# Access by key:
# var.instance_tags["Name"]  --> "web-server"

# SET — unordered unique values (same type)
variable "allowed_ports" {
  type    = set(number)
  default = [80, 443, 8080]
}
```

### Structural Types

```hcl
# OBJECT — like a map but with defined attribute types
variable "database_config" {
  type = object({
    engine         = string
    instance_class = string
    allocated_storage = number
    multi_az       = bool
  })
  default = {
    engine            = "mysql"
    instance_class    = "db.t3.micro"
    allocated_storage = 20
    multi_az          = false
  }
}

# Access: var.database_config.engine  --> "mysql"

# TUPLE — like a list but each element can be a different type
variable "mixed_config" {
  type    = tuple([string, number, bool])
  default = ["web-server", 3, true]
}

# Access: var.mixed_config[0]  --> "web-server"
#         var.mixed_config[1]  --> 3
```

### The `any` Type

```hcl
# When you want to accept any type
variable "flexible_input" {
  type    = any
  default = "could be anything"
}
```

---

## Expressions and Interpolation

### String Interpolation

```hcl
# Embed expressions inside strings using ${ }
locals {
  # Simple variable reference
  bucket_name = "app-${var.environment}-${var.region}"

  # Expression inside interpolation
  instance_name = "web-${var.environment == "prod" ? "production" : "development"}"

  # Function call inside interpolation
  upper_env = "ENV-${upper(var.environment)}"
}

# Result (if environment = "prod", region = "us-east-1"):
# bucket_name    = "app-prod-us-east-1"
# instance_name  = "web-production"
# upper_env      = "ENV-PROD"
```

### Heredoc Strings

```hcl
# Multi-line strings using heredoc
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"

  user_data = <<-EOF
    #!/bin/bash
    apt-get update
    apt-get install -y nginx
    echo "Hello from ${var.environment}" > /var/www/html/index.html
    systemctl start nginx
  EOF
}

# <<-EOF (with dash) strips leading whitespace
# <<EOF  (without dash) preserves all whitespace
```

### Arithmetic and Comparison Operators

```hcl
locals {
  # Arithmetic
  total_storage = var.base_storage * var.instance_count    # multiplication
  half_storage  = var.base_storage / 2                     # division
  extra_storage = var.base_storage + 10                    # addition
  net_storage   = var.base_storage - 5                     # subtraction
  remainder     = var.base_storage % 3                     # modulo

  # Comparison (returns bool)
  is_production = var.environment == "prod"
  is_not_dev    = var.environment != "dev"
  needs_scaling = var.instance_count > 5
  within_limit  = var.instance_count <= 20

  # Logical
  should_alert  = var.is_production && var.monitoring_enabled
  needs_access  = var.is_admin || var.is_superuser
  is_disabled   = !var.is_enabled
}
```

### Conditional Expressions (Ternary)

```hcl
# SYNTAX: condition ? true_value : false_value

resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = var.environment == "prod" ? "t2.large" : "t2.micro"

  monitoring = var.environment == "prod" ? true : false

  root_block_device {
    volume_size = var.environment == "prod" ? 100 : 20
  }
}

# You can nest conditionals (but keep it readable)
locals {
  size = (
    var.environment == "prod" ? "large" :
    var.environment == "staging" ? "medium" :
    "small"
  )
}
```

### For Expressions

```hcl
# Transform a list
locals {
  # Input: ["us-east-1a", "us-east-1b", "us-east-1c"]
  upper_zones = [for az in var.availability_zones : upper(az)]
  # Result: ["US-EAST-1A", "US-EAST-1B", "US-EAST-1C"]

  # Filter a list
  short_zones = [for az in var.availability_zones : az if length(az) < 12]

  # Transform list to map
  zone_map = { for az in var.availability_zones : az => "${az}-subnet" }
  # Result: { "us-east-1a" = "us-east-1a-subnet", ... }
}

# Transform a map
variable "users" {
  default = {
    alice = { role = "admin", active = true }
    bob   = { role = "dev", active = true }
    carol = { role = "admin", active = false }
  }
}

locals {
  # Get only active admins
  active_admins = {
    for name, user in var.users : name => user
    if user.role == "admin" && user.active
  }
  # Result: { alice = { role = "admin", active = true } }
}
```

### Splat Expressions

```hcl
# The splat expression [*] is shorthand for a for expression

# These two are equivalent:
locals {
  # Splat expression
  instance_ids_splat = aws_instance.web[*].id

  # For expression equivalent
  instance_ids_for = [for inst in aws_instance.web : inst.id]
}

# With nested attributes
locals {
  all_private_ips = aws_instance.web[*].private_ip
  all_arns        = aws_instance.web[*].arn
}
```

---

## Built-in Functions

Terraform has a rich set of built-in functions. You CANNOT define custom functions.

### String Functions

```hcl
locals {
  # upper / lower
  upper_name = upper("terraform")          # "TERRAFORM"
  lower_name = lower("TERRAFORM")          # "terraform"

  # format — printf-style formatting
  server_name = format("web-%s-%02d", var.env, var.index)  # "web-prod-01"

  # join — combine list elements with separator
  csv_zones = join(", ", var.availability_zones)  # "us-east-1a, us-east-1b, us-east-1c"

  # split — break string into list
  parts = split("-", "us-east-1")  # ["us", "east", "1"]

  # replace
  clean_name = replace("hello-world", "-", "_")  # "hello_world"

  # trimspace
  trimmed = trimspace("  hello  ")  # "hello"

  # substr(string, offset, length)
  region_short = substr("us-east-1", 0, 2)  # "us"

  # regex
  match = regex("[a-z]+", "abc123")  # "abc"

  # startswith / endswith
  is_us = startswith(var.region, "us-")  # true
}
```

### Numeric Functions

```hcl
locals {
  minimum   = min(5, 12, 3)        # 3
  maximum   = max(5, 12, 3)        # 12
  absolute  = abs(-42)             # 42
  ceiling   = ceil(4.3)            # 5
  flooring  = floor(4.9)           # 4
  logarithm = log(100, 10)         # 2
  power     = pow(2, 10)           # 1024
  sign_val  = signum(-5)           # -1
}
```

### Collection Functions

```hcl
locals {
  # length — works on strings, lists, and maps
  list_len = length(["a", "b", "c"])           # 3
  map_len  = length({ a = 1, b = 2 })          # 2

  # concat — merge lists
  all_subnets = concat(var.public_subnets, var.private_subnets)

  # flatten — flatten nested lists
  flat = flatten([["a", "b"], ["c"], ["d", "e"]])  # ["a","b","c","d","e"]

  # merge — merge maps (later values override)
  all_tags = merge(var.default_tags, var.extra_tags)

  # lookup — get map value with default
  env_type = lookup(var.instance_types, var.environment, "t2.micro")

  # contains
  has_prod = contains(var.environments, "prod")  # true/false

  # distinct — remove duplicates
  unique = distinct(["a", "b", "a", "c"])  # ["a", "b", "c"]

  # keys / values
  tag_keys   = keys(var.tags)     # ["Name", "Env"]
  tag_values = values(var.tags)   # ["web", "prod"]

  # sort
  sorted = sort(["c", "a", "b"])  # ["a", "b", "c"]

  # zipmap — create map from two lists
  tags = zipmap(["Name", "Env"], ["web-server", "prod"])
  # { "Name" = "web-server", "Env" = "prod" }

  # element — get element by index (wraps around)
  first_az = element(var.azs, 0)       # "us-east-1a"
  wrapped  = element(var.azs, 5)       # wraps to index 5 % length
}
```

### Type Conversion Functions

```hcl
locals {
  # tostring, tonumber, tobool
  str_val  = tostring(42)        # "42"
  num_val  = tonumber("42")      # 42
  bool_val = tobool("true")      # true

  # tolist, toset, tomap
  my_list = tolist(["a", "b"])
  my_set  = toset(["a", "b", "a"])  # removes duplicate "a"
  my_map  = tomap({ a = 1, b = 2 })

  # try — return first expression that doesn't error
  safe_value = try(var.optional_map["key"], "default_value")

  # can — test if an expression is valid
  has_key = can(var.optional_map["key"])  # true/false
}
```

### Encoding Functions

```hcl
locals {
  # jsonencode / jsondecode
  json_string = jsonencode({
    name    = "web-server"
    port    = 8080
    enabled = true
  })
  # '{"enabled":true,"name":"web-server","port":8080}'

  parsed = jsondecode(file("config.json"))

  # base64encode / base64decode
  encoded = base64encode("Hello Terraform")
  decoded = base64decode("SGVsbG8gVGVycmFmb3Jt")

  # yamlencode / yamldecode
  yaml_string = yamlencode({
    apiVersion = "v1"
    kind       = "ConfigMap"
  })
}
```

### Filesystem Functions

```hcl
locals {
  # file — read file contents as string
  user_data = file("${path.module}/scripts/init.sh")

  # fileexists — check if file exists
  has_config = fileexists("${path.module}/config.json")

  # templatefile — render a template with variables
  rendered = templatefile("${path.module}/templates/userdata.tftpl", {
    hostname    = "web-server"
    environment = var.environment
    packages    = ["nginx", "curl", "jq"]
  })

  # basename / dirname
  filename = basename("/path/to/file.txt")   # "file.txt"
  dirpath  = dirname("/path/to/file.txt")    # "/path/to"

  # path.module — directory of current module
  # path.root — directory of root module
  # path.cwd — current working directory
}
```

### Template File Example

```hcl
# templates/userdata.tftpl
#!/bin/bash
hostname ${hostname}
echo "Environment: ${environment}"

%{ for pkg in packages ~}
apt-get install -y ${pkg}
%{ endfor ~}
```

---

## Testing Your HCL Syntax

### terraform fmt

```bash
# SYNTAX: Auto-format HCL files
terraform fmt

# FLAGS
# -check       Check if files are formatted (exit code 0 = formatted, 3 = not formatted)
# -diff        Show diff of formatting changes
# -recursive   Format files in subdirectories too
# -write=false Show changes without writing them

# EXPECTED OUTPUT (when files are reformatted)
main.tf
variables.tf
```

### terraform validate

```bash
# SYNTAX: Validate configuration syntax and internal consistency
terraform validate

# FLAGS
# -json        Output in JSON format
# -no-color    Disable color output

# EXPECTED OUTPUT (success)
Success! The configuration is valid.

# EXPECTED OUTPUT (error)
Error: Missing required argument

  on main.tf line 3, in resource "aws_instance" "web":
   3: resource "aws_instance" "web" {

The argument "ami" is required, but no definition was found.
```

### terraform console

```bash
# SYNTAX: Interactive console for testing expressions
terraform console

# EXPECTED OUTPUT (interactive prompt)
> upper("hello")
"HELLO"
> 1 + 2
3
> length(["a", "b", "c"])
3
> cidrsubnet("10.0.0.0/16", 8, 1)
"10.0.1.0/24"
> max(5, 12, 3)
12
> exit
```

---

## Comments in HCL

```hcl
# Single-line comment (hash style — preferred)

// Single-line comment (slash style — also valid)

/*
  Multi-line comment
  Useful for temporarily disabling blocks
  or adding long explanations
*/

resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"  # Inline comment
  instance_type = "t2.micro"               // Also valid inline
}
```

---

## Dynamic Blocks

When you need to generate repeated nested blocks dynamically:

```hcl
variable "ingress_rules" {
  default = [
    { port = 80, description = "HTTP" },
    { port = 443, description = "HTTPS" },
    { port = 8080, description = "App" },
  ]
}

resource "aws_security_group" "web" {
  name = "web-sg"

  # Dynamic block generates multiple ingress blocks
  dynamic "ingress" {
    for_each = var.ingress_rules
    content {
      from_port   = ingress.value.port
      to_port     = ingress.value.port
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
      description = ingress.value.description
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# This generates 3 ingress blocks, one for each rule
```

---

## Common HCL Patterns

### Conditional Resource Creation

```hcl
# Create a resource only if a condition is true
resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  count = var.environment == "prod" ? 1 : 0    # 1 = create, 0 = skip

  alarm_name          = "high-cpu-${var.environment}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 80
}
```

### Multiple Similar Resources with for_each

```hcl
variable "s3_buckets" {
  default = {
    logs    = { versioning = true, acl = "private" }
    assets  = { versioning = false, acl = "public-read" }
    backups = { versioning = true, acl = "private" }
  }
}

resource "aws_s3_bucket" "buckets" {
  for_each = var.s3_buckets
  bucket   = "${var.project}-${each.key}-${var.environment}"

  tags = {
    Name = each.key
    ACL  = each.value.acl
  }
}
```

### Null Values and Omitting Arguments

```hcl
# Use null to omit an optional argument
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"
  key_name      = var.enable_ssh ? var.key_pair_name : null  # omit if SSH disabled
}
```

---

## Key Takeaways

1. Everything in Terraform is a block — `resource`, `provider`, `variable`, `output`, `data`, `module`, `locals`, and `terraform` blocks each have a specific structure with required labels.
2. Arguments are what you set (inputs to a resource), attributes are what you read (outputs after creation), and you reference attributes using the `TYPE.NAME.ATTRIBUTE` syntax.
3. HCL has three primitive types (string, number, bool) and three collection types (list, map, set), plus structural types (object, tuple) for complex configurations.
4. String interpolation uses `${expression}` syntax inside double-quoted strings, and heredoc strings (`<<-EOF ... EOF`) handle multi-line content.
5. Conditional expressions use ternary syntax (`condition ? true_val : false_val`), and for expressions (`[for x in list : transform]`) enable list and map transformations.
6. Terraform provides 100+ built-in functions across categories: string, numeric, collection, encoding, filesystem, date/time, and type conversion — but you cannot define custom functions.
7. Dynamic blocks generate repeated nested blocks from a collection, replacing the need to copy-paste similar block definitions.
8. The `terraform fmt` command auto-formats your HCL files, `terraform validate` checks syntax, and `terraform console` lets you test expressions interactively.
9. Use `count` for conditional resource creation (0 or 1) and `for_each` for creating multiple similar resources from a map or set.
10. The `try()` and `can()` functions provide safe access to potentially missing values, and `null` can be used to omit optional arguments.
