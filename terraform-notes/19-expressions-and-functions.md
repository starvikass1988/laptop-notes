# Episode 19 — Expressions and Functions

## Topic
Terraform's built-in functions, conditional expressions, splat expressions, `for` expressions, and type conversion. The toolkit for transforming, filtering, and computing values within HCL.

---

## WHY THIS MATTERS

Terraform configurations often need to compute values dynamically — calculate subnet CIDRs from a VPC CIDR, transform a list of maps into a map of lists, conditionally include resources, or format strings for naming conventions. Without functions and expressions, you would need to pre-compute every value outside Terraform and hardcode the results, defeating the purpose of infrastructure as code.

Functions and expressions are what make Terraform configurations truly dynamic. They let you write a single configuration that handles 3 subnets or 6 subnets, generates unique names per environment, filters lists based on conditions, and adapts to whatever data sources return. Mastering them is the difference between writing brittle, copy-paste configurations and writing elegant, self-adapting infrastructure code.

---

## Story: The Mixie and Its Attachments

Every Indian kitchen has a mixie (mixer-grinder). The base motor unit is always the same, but it comes with multiple attachments — a grinding jar, a blending jar, a chutney jar, and sometimes a juicer attachment.

Each attachment is a **function** — it takes an input and produces a transformed output:

- **Grinding jar** (`upper()`, `lower()`, `title()`) — transforms the texture of the input without changing the substance. You put in whole spices, you get ground spices. The spices are the same; only the form changes.

- **Blending jar** (`join()`, `split()`, `concat()`) — combines multiple inputs into one output, or separates one input into many. You put in tomatoes, onions, and chilies separately; you get a single smooth paste.

- **Chutney jar** (`lookup()`, `element()`, `index()`) — extracts specific items from a collection. You have a tray of condiments; the jar picks exactly the one you asked for.

- **Juicer** (`flatten()`, `distinct()`, `compact()`) — takes a complex input and reduces it to a cleaner form. You put in whole oranges; you get juice without pulp or seeds.

- **The motor** (`for` expressions) — the workhorse that drives all attachments. It iterates through inputs, applying the selected function to each one.

Just as you do not reinvent the mixie for every recipe, you do not write custom logic in Terraform when a built-in function does the job. Learn the attachments, and the motor does the rest.

---

## Function Categories

### Table: Terraform Built-in Functions by Category

```
+------------------+----------------------------+------------------------------------------+
| Category         | Functions                  | Purpose                                  |
+------------------+----------------------------+------------------------------------------+
| String           | upper, lower, title        | Change case                              |
|                  | format, formatlist         | Printf-style formatting                  |
|                  | join, split                | Combine/separate strings                 |
|                  | replace, regex, regexall   | Pattern matching and replacement         |
|                  | trim, trimprefix,          | Remove whitespace or prefixes/suffixes   |
|                  |   trimsuffix, trimspace    |                                          |
|                  | substr, startswith,        | Substring operations                     |
|                  |   endswith                 |                                          |
|                  | indent, chomp              | Formatting                               |
+------------------+----------------------------+------------------------------------------+
| Numeric          | abs, ceil, floor           | Rounding                                 |
|                  | min, max                   | Extremes                                 |
|                  | log, pow, signum           | Math                                     |
|                  | parseint                   | String to number                         |
+------------------+----------------------------+------------------------------------------+
| Collection       | length, keys, values       | Collection info                          |
|                  | lookup, element, index     | Access elements                          |
|                  | contains, alltrue, anytrue | Membership testing                       |
|                  | concat, flatten            | Combine collections                      |
|                  | distinct, compact, sort    | Clean collections                        |
|                  | reverse, range             | Ordering and generation                  |
|                  | merge, zipmap              | Combine maps                             |
|                  | slice, chunklist           | Subset collections                       |
|                  | toset, tolist, tomap       | Type conversion                          |
|                  | one                        | Extract single element or null           |
+------------------+----------------------------+------------------------------------------+
| Encoding         | jsonencode, jsondecode     | JSON conversion                          |
|                  | yamlencode, yamldecode     | YAML conversion                          |
|                  | csvdecode                  | CSV to list of maps                      |
|                  | base64encode, base64decode | Base64 conversion                        |
|                  | urlencode                  | URL encoding                             |
+------------------+----------------------------+------------------------------------------+
| Filesystem       | file, fileexists           | Read files                               |
|                  | templatefile               | Render templates                         |
|                  | filebase64, filemd5,       | File hashing                             |
|                  |   filesha256               |                                          |
|                  | abspath, basename, dirname | Path manipulation                        |
|                  | pathexpand                 | Expand ~ in paths                        |
+------------------+----------------------------+------------------------------------------+
| Date/Time        | timestamp                  | Current UTC timestamp                    |
|                  | timeadd                    | Add duration to timestamp                |
|                  | timecmp                    | Compare timestamps                       |
|                  | formatdate                 | Format timestamp                         |
|                  | plantimestamp              | Plan-time timestamp (stable)             |
+------------------+----------------------------+------------------------------------------+
| IP/Network       | cidrhost                   | Calculate host IP in CIDR                |
|                  | cidrnetmask                | Get netmask from CIDR                    |
|                  | cidrsubnet                 | Calculate subnet CIDR                    |
|                  | cidrsubnets                | Calculate multiple subnet CIDRs          |
+------------------+----------------------------+------------------------------------------+
| Type             | can, try                   | Error handling                           |
|                  | type                       | Get type of value                        |
|                  | sensitive, nonsensitive    | Sensitivity markers                      |
|                  | tobool, tonumber, tostring | Type conversion                          |
+------------------+----------------------------+------------------------------------------+
| Hash/Crypto      | md5, sha1, sha256, sha512  | Hash functions                           |
|                  | bcrypt                     | Password hashing                         |
|                  | uuid, uuidv5               | UUID generation                          |
+------------------+----------------------------+------------------------------------------+
```

---

## String Functions — Deep Dive

```hcl
# Case transformation
upper("hello")            # "HELLO"
lower("HELLO")            # "hello"
title("hello world")      # "Hello World"

# Formatting
format("Hello, %s! You have %d servers.", "Priya", 5)
# "Hello, Priya! You have 5 servers."

format("Server-%03d", 7)
# "Server-007"

formatlist("server-%s", ["web", "api", "db"])
# ["server-web", "server-api", "server-db"]

# Join and Split
join("-", ["web", "prod", "001"])
# "web-prod-001"

join(", ", ["a", "b", "c"])
# "a, b, c"

split(",", "a,b,c")
# ["a", "b", "c"]

# Replace
replace("hello-world", "-", "_")
# "hello_world"

replace("ami-0abc123", "/ami-/", "")
# "0abc123"

# Trim
trimprefix("helloworld", "hello")   # "world"
trimsuffix("helloworld", "world")   # "hello"
trimspace("  hello  ")              # "hello"

# Substring and matching
substr("terraform", 0, 5)           # "terra"
startswith("terraform", "terra")    # true
endswith("main.tf", ".tf")          # true
```

### Practical Examples

```hcl
# Generate resource names
locals {
  name_prefix = format("%s-%s", var.project, var.environment)
  # "myapp-prod"

  bucket_name = format("%s-%s-%s", var.project, var.environment, random_id.suffix.hex)
  # "myapp-prod-a1b2c3d4"

  # Sanitize a name for use as S3 bucket (lowercase, no underscores)
  safe_name = replace(lower(var.raw_name), "_", "-")
}
```

---

## Collection Functions — Deep Dive

```hcl
# Length
length(["a", "b", "c"])        # 3
length({a = 1, b = 2})         # 2
length("hello")                # 5

# Element access
element(["a", "b", "c"], 0)    # "a"
element(["a", "b", "c"], 4)    # "b" (wraps around!)

# Lookup (maps)
lookup({a = 1, b = 2}, "a", 0)     # 1
lookup({a = 1, b = 2}, "c", 0)     # 0 (default)

# Contains
contains(["web", "api", "db"], "api")   # true
contains(["web", "api", "db"], "ml")    # false

# Keys and Values
keys({name = "web", env = "prod"})      # ["env", "name"] (alphabetical)
values({name = "web", env = "prod"})    # ["prod", "web"]

# Merge maps
merge(
  {a = 1, b = 2},
  {b = 3, c = 4}
)
# {a = 1, b = 3, c = 4}  (second map wins on conflict)

# Concat lists
concat(["a", "b"], ["c", "d"])          # ["a", "b", "c", "d"]

# Flatten nested lists
flatten([["a", "b"], ["c"], ["d", "e"]])
# ["a", "b", "c", "d", "e"]

# Distinct (remove duplicates)
distinct(["a", "b", "a", "c", "b"])     # ["a", "b", "c"]

# Compact (remove empty strings)
compact(["a", "", "b", "", "c"])        # ["a", "b", "c"]

# Sort
sort(["banana", "apple", "cherry"])     # ["apple", "banana", "cherry"]

# Reverse
reverse(["a", "b", "c"])               # ["c", "b", "a"]

# Range
range(5)           # [0, 1, 2, 3, 4]
range(1, 5)        # [1, 2, 3, 4]
range(0, 10, 2)    # [0, 2, 4, 6, 8]

# Slice
slice(["a", "b", "c", "d", "e"], 1, 4) # ["b", "c", "d"]

# Zipmap (create map from two lists)
zipmap(
  ["name", "env", "region"],
  ["web", "prod", "ap-south-1"]
)
# {name = "web", env = "prod", region = "ap-south-1"}
```

---

## Conditional Expressions

### Ternary Syntax

```hcl
# condition ? true_value : false_value

locals {
  instance_type = var.environment == "prod" ? "t3.large" : "t3.micro"

  enable_monitoring = var.environment == "prod" ? true : false

  # Nested conditionals (avoid if possible — use locals for readability)
  instance_size = (
    var.environment == "prod" ? "t3.large" :
    var.environment == "staging" ? "t3.medium" :
    "t3.micro"
  )
}

# Conditional resource creation
resource "aws_nat_gateway" "main" {
  count = var.enable_nat_gateway ? 1 : 0

  allocation_id = aws_eip.nat[0].id
  subnet_id     = aws_subnet.public[0].id
}

# Conditional output
output "nat_gateway_ip" {
  value = var.enable_nat_gateway ? aws_eip.nat[0].public_ip : "N/A"
}
```

### Conditional with `try` and `can`

```hcl
# try: returns the first expression that does not produce an error
locals {
  # Safely access nested attributes
  db_port = try(var.database_config.port, 5432)

  # Try multiple access patterns
  instance_id = try(
    aws_instance.web[0].id,
    aws_instance.backup[0].id,
    "no-instance"
  )
}

# can: returns true if the expression can be evaluated without error
variable "cidr_block" {
  type = string
  validation {
    condition     = can(cidrhost(var.cidr_block, 0))
    error_message = "Must be a valid CIDR block."
  }
}
```

---

## Splat Expressions

Splat expressions are shorthand for extracting attributes from lists of objects.

```hcl
# Given: aws_subnet.public is a list of subnet resources (created with count)

# Full splat: [*] works on any list
aws_subnet.public[*].id
# Returns: ["subnet-abc", "subnet-def", "subnet-ghi"]

aws_subnet.public[*].cidr_block
# Returns: ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]

# Legacy splat: .*.  (equivalent to [*] for list resources)
aws_subnet.public.*.id
# Same result

# Practical use: pass all subnet IDs to another resource
resource "aws_db_subnet_group" "main" {
  name       = "my-db-subnet-group"
  subnet_ids = aws_subnet.private[*].id
}
```

---

## For Expressions

The most powerful expression type in Terraform. It transforms one collection into another.

### List to List

```hcl
# Transform every element
locals {
  upper_names = [for name in var.names : upper(name)]
  # ["alice", "bob"] -> ["ALICE", "BOB"]

  # With index
  indexed_names = [for i, name in var.names : "${i}: ${name}"]
  # ["0: alice", "1: bob"]

  # With filter
  long_names = [for name in var.names : name if length(name) > 4]
  # ["alice", "bob", "charlie"] -> ["alice", "charlie"]
}
```

### List to Map

```hcl
locals {
  # Create a map from a list of objects
  instances_by_name = {
    for inst in var.instances :
    inst.name => inst.id
  }
  # [{name="web", id="i-123"}, {name="api", id="i-456"}]
  # -> {web = "i-123", api = "i-456"}

  # Create a map of subnet IDs by AZ
  subnets_by_az = {
    for subnet in aws_subnet.public :
    subnet.availability_zone => subnet.id
  }
  # {ap-south-1a = "subnet-abc", ap-south-1b = "subnet-def"}
}
```

### Map to Map

```hcl
locals {
  # Transform map values
  upper_tags = {
    for key, value in var.tags :
    key => upper(value)
  }
  # {env = "prod", team = "platform"}
  # -> {env = "PROD", team = "PLATFORM"}

  # Filter a map
  important_tags = {
    for key, value in var.tags :
    key => value
    if key != "temporary"
  }
}
```

### Nested For Expressions

```hcl
locals {
  # Flatten: For each VPC, for each subnet, create a record
  all_subnets = flatten([
    for vpc_key, vpc in var.vpcs : [
      for subnet_key, subnet in vpc.subnets : {
        vpc_name    = vpc_key
        subnet_name = subnet_key
        cidr        = subnet.cidr
      }
    ]
  ])
}
```

### For Expression with Grouping

```hcl
locals {
  # Group instances by instance type
  instances_by_type = {
    for inst in var.instances :
    inst.instance_type => inst.name...  # The ... groups values into a list
  }
  # Input: [{name="web", instance_type="t3.micro"}, {name="api", instance_type="t3.micro"}, {name="db", instance_type="t3.large"}]
  # Output: {
  #   "t3.micro" = ["web", "api"]
  #   "t3.large" = ["db"]
  # }
}
```

---

## Network Functions

```hcl
# cidrsubnet: Calculate a subnet CIDR from a VPC CIDR
cidrsubnet("10.0.0.0/16", 8, 1)    # "10.0.1.0/24"   (add 8 bits, subnet #1)
cidrsubnet("10.0.0.0/16", 8, 2)    # "10.0.2.0/24"   (add 8 bits, subnet #2)
cidrsubnet("10.0.0.0/16", 4, 1)    # "10.0.16.0/20"  (add 4 bits, subnet #1)

# cidrsubnets: Calculate multiple subnets at once
cidrsubnets("10.0.0.0/16", 8, 8, 8, 8)
# ["10.0.0.0/24", "10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]

# cidrhost: Calculate a specific host IP
cidrhost("10.0.1.0/24", 5)         # "10.0.1.5"
cidrhost("10.0.1.0/24", 254)       # "10.0.1.254"

# cidrnetmask: Get the netmask
cidrnetmask("10.0.0.0/16")         # "255.255.0.0"
cidrnetmask("10.0.1.0/24")         # "255.255.255.0"
```

### Practical Network Calculation

```hcl
locals {
  # Dynamically calculate subnet CIDRs for any number of AZs
  public_subnets = {
    for i, az in var.availability_zones :
    az => cidrsubnet(var.vpc_cidr, 8, i + 1)
  }
  # With vpc_cidr = "10.0.0.0/16" and azs = ["ap-south-1a", "ap-south-1b"]:
  # {
  #   "ap-south-1a" = "10.0.1.0/24"
  #   "ap-south-1b" = "10.0.2.0/24"
  # }

  private_subnets = {
    for i, az in var.availability_zones :
    az => cidrsubnet(var.vpc_cidr, 8, i + 101)
  }
  # {
  #   "ap-south-1a" = "10.0.101.0/24"
  #   "ap-south-1b" = "10.0.102.0/24"
  # }
}
```

---

## Encoding Functions

```hcl
# JSON
jsonencode({name = "web", port = 80})
# '{"name":"web","port":80}'

jsondecode("{\"name\":\"web\",\"port\":80}")
# {name = "web", port = 80}

# Practical: IAM policy
resource "aws_iam_policy" "example" {
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject"]
        Resource = ["arn:aws:s3:::my-bucket/*"]
      }
    ]
  })
}

# YAML
yamlencode({
  apiVersion = "v1"
  kind       = "ConfigMap"
  metadata   = { name = "my-config" }
})

# Base64 (for user data, etc.)
base64encode("#!/bin/bash\necho hello")

# Template file
templatefile("${path.module}/user-data.sh.tpl", {
  server_name = var.server_name
  db_endpoint = aws_db_instance.main.endpoint
})
```

---

## Date and Time Functions

```hcl
# Current timestamp
timestamp()
# "2024-01-15T10:30:00Z"

# Plan-time timestamp (stable across plan and apply)
plantimestamp()

# Format a date
formatdate("YYYY-MM-DD", timestamp())
# "2024-01-15"

formatdate("DD MMM YYYY hh:mm", timestamp())
# "15 Jan 2024 10:30"

# Add time
timeadd(timestamp(), "24h")    # 24 hours from now
timeadd(timestamp(), "720h")   # 30 days from now

# Practical: resource expiry tags
resource "aws_instance" "temp" {
  tags = {
    CreatedAt = timestamp()
    ExpiresAt = timeadd(timestamp(), "168h")  # 7 days
  }
}
```

---

## Type Conversion Functions

```hcl
# Convert between types
tostring(42)          # "42"
tonumber("42")        # 42
tobool("true")        # true

# Convert collections
tolist(toset(["a", "b", "a"]))   # ["a", "b"]  (deduplicated)
toset(["a", "b", "a"])           # toset(["a", "b"])

tomap({a = "1", b = "2"})       # {a = "1", b = "2"}

# one: extract single element from a list, or null if empty
one([])                          # null
one(["hello"])                   # "hello"
one(["a", "b"])                  # error: must have 0 or 1 elements
```

---

## Testing Functions in the Console

Terraform has an interactive console for testing expressions:

```bash
# Start the console (requires terraform init)
terraform console

# Test expressions
> upper("hello")
"HELLO"

> cidrsubnet("10.0.0.0/16", 8, 3)
"10.0.3.0/24"

> formatdate("YYYY-MM-DD", timestamp())
"2024-01-15"

> length([1, 2, 3, 4, 5])
5

> merge({a=1}, {b=2}, {a=3})
{
  "a" = 3
  "b" = 2
}

> [for i in range(5) : format("server-%02d", i)]
[
  "server-00",
  "server-01",
  "server-02",
  "server-03",
  "server-04",
]

# Access actual state
> aws_instance.web.public_ip
"54.123.45.67"

# Exit
> exit
```

---

## Putting It All Together: Real-World Locals Block

```hcl
locals {
  # Environment-specific sizing
  instance_type = {
    dev     = "t3.micro"
    staging = "t3.small"
    prod    = "t3.large"
  }[var.environment]

  # Dynamic subnet calculation
  subnet_cidrs = {
    for i, az in data.aws_availability_zones.available.names :
    az => cidrsubnet(var.vpc_cidr, 8, i + 1)
    if i < var.subnet_count
  }

  # Merge default and custom tags
  tags = merge(
    {
      Environment = var.environment
      Project     = var.project_name
      ManagedBy   = "terraform"
      CreatedAt   = formatdate("YYYY-MM-DD", timestamp())
    },
    var.extra_tags
  )

  # Generate server names
  server_names = [
    for i in range(var.server_count) :
    format("%s-%s-%03d", var.project_name, var.environment, i + 1)
  ]
  # ["myapp-prod-001", "myapp-prod-002", "myapp-prod-003"]

  # Filter enabled features
  enabled_features = [
    for feature, enabled in var.features :
    feature
    if enabled
  ]
  # {logging = true, monitoring = false, alerting = true}
  # -> ["alerting", "logging"]
}
```

---

## Key Takeaways

1. **Terraform has 100+ built-in functions** — learn the categories (string, collection, network, encoding, date) so you know where to look.
2. **`for` expressions are the Swiss Army knife** — they transform lists to lists, lists to maps, maps to maps, and support filtering with `if`.
3. **Splat expressions (`[*]`) extract attributes from lists** — `aws_subnet.public[*].id` is cleaner than a `for` loop for simple attribute extraction.
4. **Conditionals use the ternary syntax** — `condition ? true_value : false_value` works for values; `count = condition ? 1 : 0` works for resource creation.
5. **`try` and `can` handle errors gracefully** — use `try` for safe defaults and `can` in validation blocks.
6. **`cidrsubnet` is essential for networking** — it calculates subnet CIDRs mathematically, eliminating manual IP planning.
7. **Use `terraform console` to test** — the interactive console lets you experiment with functions without writing a full configuration.
8. **Keep complex expressions in locals** — resource blocks should be clean; move all computation into `locals.tf`.
