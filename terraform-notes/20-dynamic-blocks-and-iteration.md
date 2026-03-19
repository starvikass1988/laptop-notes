# Episode 20 — Dynamic Blocks and Iteration

## Topic
Iteration mechanisms in Terraform: `count`, `for_each`, dynamic blocks, and conditional resource creation. When to use each, how they differ, and the pitfalls of choosing the wrong one.

---

## WHY THIS MATTERS

Real infrastructure is rarely "create one of this." It is "create three subnets," "create a security group with twelve ingress rules," "create an instance for each microservice," or "create this resource only if a feature flag is enabled." Iteration is how Terraform handles multiplicity.

Choosing between `count` and `for_each` is one of the most consequential decisions in Terraform configuration design. Choose wrong, and adding or removing an item from a list triggers the destruction and recreation of unrelated resources. Choose right, and modifications are surgical — only the affected resources change.

Dynamic blocks extend this pattern inside resource blocks, letting you generate repeated nested configuration (like security group rules or tags) from data structures. Together, these tools let you write configurations that scale from one resource to one hundred without duplicating code.

---

## Story: The Maruti Suzuki Assembly Line

In the 1980s, Maruti Udyog transformed Indian automobile manufacturing by introducing the assembly line to Gurgaon. Before Maruti, cars were built one at a time by craftsmen — each car was unique, each took weeks, and quality was inconsistent.

The assembly line changed everything with two key innovations:

**Sequential Station Model (like `count`)**: Cars move through numbered stations — Station 1 (chassis), Station 2 (engine), Station 3 (body), Station 4 (paint), Station 5 (interior). Every car gets the same treatment at each station. But there is a problem: if Station 3 is removed, every car after it gets renumbered. Station 4 becomes Station 3, Station 5 becomes Station 4. The entire downstream line is disrupted even though only one station changed.

**Named Station Model (like `for_each`)**: Instead of numbers, each station has a name — "chassis-station," "engine-station," "body-station." If the body station is removed, the chassis station and engine station are completely unaffected. Each station is identified by its name, not its position.

**Modular Sub-Assemblies (like `dynamic` blocks)**: The dashboard is not built as one piece. It is a collection of sub-components — speedometer, fuel gauge, AC controls, audio system. The number and type of gauges vary by model (base has 3, premium has 7). The assembly line dynamically includes the right sub-components based on the model specification, without requiring a separate assembly instruction for each gauge.

**Conditional Assembly (like `count = condition ? 1 : 0`)**: The sunroof station only activates for premium models. For base models, the car skips that station entirely. The station exists in the factory layout, but it only does work when the condition (model == premium) is true.

---

## count vs for_each: The Critical Decision

### Mermaid: count vs for_each Decision Flowchart

```mermaid
flowchart TD
    A["Need multiple instances\nof a resource?"] --> B{"Are instances\nidentical?"}

    B -->|"Yes, identical copies"| C{"Will you ever add/remove\nfrom the middle?"}
    C -->|"No, only add/remove\nat the end"| D["count is acceptable"]
    C -->|"Yes, or not sure"| E["Use for_each"]

    B -->|"No, each has\nunique config"| F{"Is each instance\ndefined by a key\n(name, ID, etc.)?"}
    F -->|"Yes"| G["for_each with map\nor set of strings"]
    F -->|"No"| H["for_each with\nlist of objects\n(via tomap/toset)"]

    A -->|"No, just conditionally\ncreate one resource"| I["count = condition ? 1 : 0"]

    style D fill:#FF9800,color:#fff
    style E fill:#4CAF50,color:#fff
    style G fill:#4CAF50,color:#fff
    style H fill:#4CAF50,color:#fff
    style I fill:#2196F3,color:#fff
```

---

## count — Index-Based Iteration

### Syntax

```hcl
resource "aws_instance" "web" {
  count = 3

  ami           = data.aws_ami.amazon_linux.id
  instance_type = "t3.micro"

  tags = {
    Name = "web-server-${count.index}"
  }
}
```

### How count Works Internally

```
+------------------+----------------------------+
| State Address    | Real Resource              |
+------------------+----------------------------+
| aws_instance.web[0] | i-aaa (web-server-0)   |
| aws_instance.web[1] | i-bbb (web-server-1)   |
| aws_instance.web[2] | i-ccc (web-server-2)   |
+------------------+----------------------------+
```

### The count Reindexing Problem

What happens when you remove the second item (index 1)?

```
BEFORE: count = 3
  [0] -> i-aaa (web-server-0)
  [1] -> i-bbb (web-server-1)  <-- remove this
  [2] -> i-ccc (web-server-2)

AFTER: count = 2
  [0] -> i-aaa (web-server-0)  -- unchanged
  [1] -> i-ccc (web-server-2)  -- RENUMBERED! Was [2], now [1]

Terraform plan:
  ~ aws_instance.web[1]: update (i-bbb becomes i-ccc's config) or destroy/recreate
  - aws_instance.web[2]: destroy (index no longer exists)
```

This means removing one item from the middle causes ALL subsequent resources to be modified or recreated. This is why count is dangerous for non-trivial use cases.

### Mermaid: count Reindexing Problem

```mermaid
flowchart LR
    subgraph Before["Before: count = 3"]
        B0["[0] web-a"]
        B1["[1] web-b"]
        B2["[2] web-c"]
    end

    subgraph Remove["Remove web-b"]
        X["web-b deleted"]
    end

    subgraph After["After: count = 2"]
        A0["[0] web-a\n(unchanged)"]
        A1["[1] web-c\n(SHIFTED from [2])"]
    end

    B0 --> A0
    B1 --> X
    B2 -->|"reindexed!"| A1

    style X fill:#f44336,color:#fff
    style A1 fill:#FF9800,color:#fff
```

### When count IS Appropriate

```hcl
# 1. Fixed number of identical resources (rarely changes)
resource "aws_instance" "worker" {
  count = var.worker_count  # 3 workers, always 3
  # ...
}

# 2. Conditional creation (0 or 1)
resource "aws_nat_gateway" "main" {
  count = var.enable_nat_gateway ? 1 : 0
  # ...
}

# 3. Simple numeric generation
resource "aws_subnet" "public" {
  count             = length(var.availability_zones)
  availability_zone = var.availability_zones[count.index]
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 1)
}
```

---

## for_each — Key-Based Iteration

### Syntax with Set of Strings

```hcl
resource "aws_iam_user" "team" {
  for_each = toset(["alice", "bob", "charlie"])

  name = each.value

  tags = {
    Name = each.value
  }
}
```

### Syntax with Map

```hcl
variable "instances" {
  default = {
    web = {
      instance_type = "t3.micro"
      ami           = "ami-web123"
    }
    api = {
      instance_type = "t3.small"
      ami           = "ami-api456"
    }
    worker = {
      instance_type = "t3.medium"
      ami           = "ami-wrk789"
    }
  }
}

resource "aws_instance" "app" {
  for_each = var.instances

  ami           = each.value.ami
  instance_type = each.value.instance_type

  tags = {
    Name = "${each.key}-server"
    Role = each.key
  }
}
```

### How for_each Works Internally

```
+----------------------------+----------------------------+
| State Address              | Real Resource              |
+----------------------------+----------------------------+
| aws_instance.app["web"]    | i-aaa (web-server)        |
| aws_instance.app["api"]    | i-bbb (api-server)        |
| aws_instance.app["worker"] | i-ccc (worker-server)     |
+----------------------------+----------------------------+
```

### The for_each Advantage: Stable Identity

Removing "api" from the map:

```
BEFORE:
  ["web"]    -> i-aaa (web-server)
  ["api"]    -> i-bbb (api-server)     <-- remove this
  ["worker"] -> i-ccc (worker-server)

AFTER:
  ["web"]    -> i-aaa (web-server)     -- UNCHANGED
  ["worker"] -> i-ccc (worker-server)  -- UNCHANGED

Terraform plan:
  - aws_instance.app["api"]: destroy (only this one)
```

Only the removed resource is destroyed. Everything else is untouched.

### Mermaid: for_each Stability

```mermaid
flowchart LR
    subgraph Before["Before"]
        B_W["[\"web\"] web-server"]
        B_A["[\"api\"] api-server"]
        B_K["[\"worker\"] worker-server"]
    end

    subgraph Remove["Remove api"]
        X["api-server deleted"]
    end

    subgraph After["After"]
        A_W["[\"web\"] web-server\n(unchanged)"]
        A_K["[\"worker\"] worker-server\n(unchanged)"]
    end

    B_W --> A_W
    B_A --> X
    B_K --> A_K

    style X fill:#f44336,color:#fff
    style A_W fill:#4CAF50,color:#fff
    style A_K fill:#4CAF50,color:#fff
```

### for_each with Computed Keys

```hcl
# Common pattern: convert a list of objects to a map
variable "subnets" {
  default = [
    { name = "public-1",  cidr = "10.0.1.0/24", az = "ap-south-1a" },
    { name = "public-2",  cidr = "10.0.2.0/24", az = "ap-south-1b" },
    { name = "private-1", cidr = "10.0.11.0/24", az = "ap-south-1a" },
  ]
}

resource "aws_subnet" "this" {
  for_each = { for subnet in var.subnets : subnet.name => subnet }

  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.az

  tags = {
    Name = each.key
  }
}
```

---

## Comparison Table: count vs for_each

```
+---------------------------+---------------------------+---------------------------+
| Feature                   | count                     | for_each                  |
+---------------------------+---------------------------+---------------------------+
| Index type                | Integer (0, 1, 2...)      | String key                |
| State address             | resource.name[0]          | resource.name["key"]      |
| Reference in expressions  | count.index               | each.key / each.value     |
| Accepts                   | Number                    | Map or Set of strings     |
| Adding items              | Safe (at end)             | Safe (anywhere)           |
| Removing items            | DANGEROUS (reindexes)     | Safe (surgical)           |
| Reordering items          | DANGEROUS (reindexes)     | Safe (keys are stable)    |
| Conditional creation      | count = condition ? 1 : 0 | Not the right tool        |
| Known at plan time?       | Must be known             | Keys must be known        |
+---------------------------+---------------------------+---------------------------+
```

---

## Dynamic Blocks

Dynamic blocks generate repeated nested blocks inside a resource from a data structure.

### Problem: Hardcoded Repeated Blocks

```hcl
# BAD: Hardcoded ingress rules — not scalable
resource "aws_security_group" "web" {
  name   = "web-sg"
  vpc_id = var.vpc_id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/8"]
  }
}
```

### Solution: Dynamic Block

```hcl
variable "ingress_rules" {
  description = "List of ingress rules for the security group"
  type = list(object({
    from_port   = number
    to_port     = number
    protocol    = string
    cidr_blocks = list(string)
    description = string
  }))

  default = [
    {
      from_port   = 80
      to_port     = 80
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
      description = "HTTP"
    },
    {
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
      description = "HTTPS"
    },
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = ["10.0.0.0/8"]
      description = "SSH from internal"
    }
  ]
}

resource "aws_security_group" "web" {
  name   = "web-sg"
  vpc_id = var.vpc_id

  dynamic "ingress" {
    for_each = var.ingress_rules

    content {
      from_port   = ingress.value.from_port
      to_port     = ingress.value.to_port
      protocol    = ingress.value.protocol
      cidr_blocks = ingress.value.cidr_blocks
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
```

### Dynamic Block Anatomy

```mermaid
flowchart TD
    A["dynamic \"BLOCK_TYPE\" {"] --> B["for_each = COLLECTION"]
    B --> C["content {"]
    C --> D["BLOCK_TYPE.value.ATTR"]
    C --> E["BLOCK_TYPE.key"]
    D --> F["}"]
    E --> F
    F --> G["}"]

    style A fill:#E3F2FD
    style C fill:#E8F5E9
```

```
dynamic "BLOCK_TYPE" {
  for_each = COLLECTION         # What to iterate over
  iterator = ALIAS              # Optional: custom name (default = block type)

  content {
    attr1 = ALIAS.value.field1  # Access current element
    attr2 = ALIAS.key           # Access current key
  }
}
```

### Dynamic Block with Custom Iterator

```hcl
resource "aws_security_group" "web" {
  name   = "web-sg"
  vpc_id = var.vpc_id

  dynamic "ingress" {
    for_each = var.ingress_rules
    iterator = rule    # Use "rule" instead of "ingress"

    content {
      from_port   = rule.value.from_port
      to_port     = rule.value.to_port
      protocol    = rule.value.protocol
      cidr_blocks = rule.value.cidr_blocks
      description = rule.value.description
    }
  }
}
```

### Nested Dynamic Blocks

```hcl
# AWS LB Listener with multiple rules, each with multiple conditions
variable "listener_rules" {
  default = {
    api = {
      priority = 100
      paths    = ["/api/*", "/graphql/*"]
      target_group_arn = "arn:aws:elasticloadbalancing:..."
    }
    static = {
      priority = 200
      paths    = ["/static/*", "/images/*", "/css/*"]
      target_group_arn = "arn:aws:elasticloadbalancing:..."
    }
  }
}

resource "aws_lb_listener_rule" "app" {
  for_each = var.listener_rules

  listener_arn = aws_lb_listener.front_end.arn
  priority     = each.value.priority

  action {
    type             = "forward"
    target_group_arn = each.value.target_group_arn
  }

  dynamic "condition" {
    for_each = each.value.paths

    content {
      path_pattern {
        values = [condition.value]
      }
    }
  }
}
```

---

## Conditional Resource Creation

### Pattern 1: count for On/Off

```hcl
variable "create_bastion" {
  description = "Whether to create a bastion host"
  type        = bool
  default     = false
}

resource "aws_instance" "bastion" {
  count = var.create_bastion ? 1 : 0

  ami           = data.aws_ami.amazon_linux.id
  instance_type = "t3.micro"

  tags = {
    Name = "bastion"
  }
}

# Reference: use [0] with a conditional
output "bastion_ip" {
  value = var.create_bastion ? aws_instance.bastion[0].public_ip : "N/A"
}

# Or use one() for cleaner syntax
output "bastion_ip_clean" {
  value = one(aws_instance.bastion[*].public_ip)
  # Returns the IP if exists, null if count = 0
}
```

### Pattern 2: for_each for Feature-Based Creation

```hcl
variable "features" {
  description = "Map of features to enable"
  type        = map(bool)
  default = {
    logging    = true
    monitoring = true
    alerting   = false
  }
}

# Create an SNS topic only for enabled features
resource "aws_sns_topic" "feature" {
  for_each = { for k, v in var.features : k => v if v == true }

  name = "${var.project}-${each.key}"

  tags = {
    Feature = each.key
  }
}

# Result: topics for "logging" and "monitoring" but NOT "alerting"
```

### Pattern 3: Conditional Nested Block with Dynamic

```hcl
variable "enable_encryption" {
  type    = bool
  default = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  count  = var.enable_encryption ? 1 : 0
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
  }
}
```

---

## Real-World Examples

### Example 1: Multi-Environment Security Group

```hcl
locals {
  env_rules = {
    dev = [
      { port = 22, cidr = "0.0.0.0/0", desc = "SSH from anywhere (dev only)" },
      { port = 80, cidr = "0.0.0.0/0", desc = "HTTP" },
    ]
    prod = [
      { port = 22, cidr = "10.0.0.0/8", desc = "SSH from VPN only" },
      { port = 80, cidr = "0.0.0.0/0", desc = "HTTP" },
      { port = 443, cidr = "0.0.0.0/0", desc = "HTTPS" },
    ]
  }

  selected_rules = local.env_rules[var.environment]
}

resource "aws_security_group" "app" {
  name   = "${var.environment}-app-sg"
  vpc_id = var.vpc_id

  dynamic "ingress" {
    for_each = local.selected_rules

    content {
      from_port   = ingress.value.port
      to_port     = ingress.value.port
      protocol    = "tcp"
      cidr_blocks = [ingress.value.cidr]
      description = ingress.value.desc
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
```

### Example 2: IAM Policies from Map

```hcl
variable "iam_users" {
  default = {
    alice = {
      groups   = ["developers", "admin"]
      policies = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
    }
    bob = {
      groups   = ["developers"]
      policies = ["arn:aws:iam::aws:policy/ReadOnlyAccess", "arn:aws:iam::aws:policy/AmazonS3FullAccess"]
    }
  }
}

resource "aws_iam_user" "this" {
  for_each = var.iam_users
  name     = each.key
}

resource "aws_iam_user_policy_attachment" "this" {
  for_each = {
    for pair in flatten([
      for user, config in var.iam_users : [
        for policy in config.policies : {
          user   = user
          policy = policy
        }
      ]
    ]) : "${pair.user}-${basename(pair.policy)}" => pair
  }

  user       = aws_iam_user.this[each.value.user].name
  policy_arn = each.value.policy
}
```

### Example 3: Subnet with for_each and Dynamic Tags

```hcl
variable "subnets" {
  default = {
    "public-1" = {
      cidr   = "10.0.1.0/24"
      az     = "ap-south-1a"
      public = true
      extra_tags = { Tier = "frontend" }
    }
    "public-2" = {
      cidr   = "10.0.2.0/24"
      az     = "ap-south-1b"
      public = true
      extra_tags = { Tier = "frontend" }
    }
    "private-1" = {
      cidr   = "10.0.11.0/24"
      az     = "ap-south-1a"
      public = false
      extra_tags = { Tier = "backend", DataClass = "sensitive" }
    }
  }
}

resource "aws_subnet" "this" {
  for_each = var.subnets

  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = each.value.public

  tags = merge(
    {
      Name        = each.key
      Environment = var.environment
    },
    each.value.extra_tags
  )
}
```

---

## Mermaid: Dynamic Block Lifecycle

```mermaid
sequenceDiagram
    participant TF as Terraform
    participant Var as Variable (ingress_rules)
    participant Dyn as Dynamic Block
    participant Res as Resource Config

    TF->>Var: Read ingress_rules list
    Var-->>TF: [{port:80,...}, {port:443,...}, {port:22,...}]
    TF->>Dyn: Iterate for_each
    loop For each rule in list
        Dyn->>Res: Generate ingress { from_port=X, to_port=X, ... }
    end
    TF->>Res: Resource now has 3 ingress blocks
    TF->>TF: Plan/Apply with expanded config
```

---

## Common Pitfalls

### Pitfall 1: for_each Keys Must Be Known at Plan Time

```hcl
# BAD: AMI ID is not known until apply
resource "aws_instance" "bad" {
  for_each = {
    (data.aws_ami.latest.id) = "web"  # Error: key depends on data source
  }
}

# GOOD: Use a static key
resource "aws_instance" "good" {
  for_each = toset(["web", "api"])
  ami      = data.aws_ami.latest.id  # Values can be dynamic
}
```

### Pitfall 2: count with Lists That Change Order

```hcl
# BAD: If list order changes, resources get recreated
variable "azs" {
  default = ["ap-south-1a", "ap-south-1b"]  # What if someone reorders?
}

resource "aws_subnet" "bad" {
  count             = length(var.azs)
  availability_zone = var.azs[count.index]
}

# GOOD: Use for_each for stable identity
resource "aws_subnet" "good" {
  for_each          = toset(var.azs)
  availability_zone = each.value
}
```

### Pitfall 3: Overusing Dynamic Blocks

```hcl
# BAD: Dynamic block for something that never changes
resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr

  dynamic "tags" {  # Tags are not a repeated block in aws_vpc!
    # This is wrong — tags is a map attribute, not a repeated block
  }
}

# Dynamic blocks are ONLY for repeated nested blocks like:
# - ingress/egress in security groups
# - rule in aws_lb_listener_rule
# - setting in aws_ssm_parameter
# - stage in aws_api_gateway_rest_api
```

---

## Key Takeaways

1. **Use `for_each` by default** — it provides stable resource identity based on keys; `count` reindexes when items are added or removed from the middle.
2. **Use `count` only for simple on/off** — `count = var.enabled ? 1 : 0` is the primary valid use case for count in modern Terraform.
3. **Dynamic blocks replace repeated nested blocks** — use them for security group rules, listener rules, and any repeated configuration block that varies by environment or input.
4. **for_each keys must be known at plan time** — you cannot use computed values (like resource IDs) as keys; use static strings or known variables.
5. **Convert lists to maps for for_each** — the pattern `{ for item in list : item.key => item }` transforms a list into a for_each-compatible map.
6. **Use `one()` to safely reference conditional resources** — `one(aws_instance.bastion[*].public_ip)` returns the value or null without index errors.
7. **Do not overuse dynamic blocks** — they add complexity; if you have 2-3 static ingress rules, hardcoding them is clearer than a dynamic block.
8. **The `iterator` argument renames the loop variable** — use it when the default name (the block type) would be confusing or conflicts with other names.
