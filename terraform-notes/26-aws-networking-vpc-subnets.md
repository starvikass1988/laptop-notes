# AWS Networking: VPC, Subnets, and More

## Topic: VPC, subnets, Internet Gateways, NAT Gateways, route tables, and security groups

---

## WHY THIS MATTERS

Every AWS resource — every EC2 instance, every RDS database, every Lambda function that touches a VPC — lives inside a network. If you do not understand VPC networking, you cannot debug why your application cannot reach the database, why your servers cannot download packages from the internet, or why your load balancer returns 504 errors.

Networking is the foundation layer. Get it wrong, and nothing on top works. Get it right, and everything flows naturally.

Terraform makes VPC creation repeatable and version-controlled. But you must understand what you are creating and why. This lesson gives you the mental model first, then the Terraform code.

---

## The Story: The Gated Society

Imagine you are building a large **gated residential society** (housing complex) in the outskirts of a city.

**The VPC is the entire society** — a walled compound with a defined boundary. Inside, you have roads, buildings, parks, and utilities. The wall (VPC boundary) separates your society from the outside world.

**Subnets are individual blocks** within the society. Block A faces the main road and has shops — it is **public**. Block B is deeper inside, residential only — it is **private**. Block C houses the generator room and water tank — it is the **infrastructure** block.

**The Internet Gateway is the main gate** of the society. It connects your society to the city road (the internet). Anyone in Block A (public subnet) can walk out the main gate and reach the city.

**The NAT Gateway is the society's mail room**. Residents in Block B (private subnet) cannot leave the society directly, but they can send and receive mail through the mail room. The mail room has an address on the main road (an Elastic IP), but the residents themselves are hidden.

**Route tables are the internal signboards**. At every intersection inside the society, there is a signboard: "For city access → Main Gate." "For private deliveries → Mail Room." Different blocks have different signboards because they have different access rules.

**Security Groups are the individual apartment door locks**. Even though Block A faces the main road, each apartment decides who can enter. "Allow friends (port 443), allow delivery (port 80), do not allow strangers (block everything else)."

**Network ACLs are the block-level security guards**. Before someone even reaches your apartment door, the block security guard checks a list: "Is this person allowed in Block B at all?" ACLs are stateless (they check both entry and exit independently), while security groups are stateful (if you let someone in, the response goes out automatically).

---

## Full VPC Architecture

```mermaid
graph TB
    Internet["Internet"]

    subgraph VPC["VPC: 10.0.0.0/16"]
        IGW["Internet Gateway"]

        subgraph AZ1["Availability Zone: us-east-1a"]
            PubSub1["Public Subnet<br>10.0.1.0/24"]
            PrivSub1["Private Subnet<br>10.0.101.0/24"]
        end

        subgraph AZ2["Availability Zone: us-east-1b"]
            PubSub2["Public Subnet<br>10.0.2.0/24"]
            PrivSub2["Private Subnet<br>10.0.102.0/24"]
        end

        subgraph AZ3["Availability Zone: us-east-1c"]
            PubSub3["Public Subnet<br>10.0.3.0/24"]
            PrivSub3["Private Subnet<br>10.0.103.0/24"]
        end

        NAT["NAT Gateway<br>(in public subnet)"]
        EIP["Elastic IP"]

        PubRT["Public Route Table<br>0.0.0.0/0 → IGW"]
        PrivRT["Private Route Table<br>0.0.0.0/0 → NAT"]
    end

    Internet <--> IGW
    IGW <--> PubSub1
    IGW <--> PubSub2
    IGW <--> PubSub3

    PubSub1 --> NAT
    EIP --> NAT
    NAT --> PrivSub1
    NAT --> PrivSub2
    NAT --> PrivSub3

    PubRT -.-> PubSub1
    PubRT -.-> PubSub2
    PubRT -.-> PubSub3
    PrivRT -.-> PrivSub1
    PrivRT -.-> PrivSub2
    PrivRT -.-> PrivSub3

    style VPC fill:#232f3e,stroke:#ff9900,color:#fff
    style AZ1 fill:#3b48cc,stroke:#fff,color:#fff
    style AZ2 fill:#3b48cc,stroke:#fff,color:#fff
    style AZ3 fill:#3b48cc,stroke:#fff,color:#fff
    style IGW fill:#ff9900,stroke:#232f3e,color:#fff
    style NAT fill:#ff9900,stroke:#232f3e,color:#fff
    style PubRT fill:#1b660f,stroke:#232f3e,color:#fff
    style PrivRT fill:#1b660f,stroke:#232f3e,color:#fff
```

---

## Component Deep Dives

### 1. VPC (Virtual Private Cloud)

A VPC is your private, isolated network within AWS. You define its IP address range using CIDR notation.

```hcl
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"    # 65,536 IP addresses
  enable_dns_hostnames = true              # EC2 instances get DNS names
  enable_dns_support   = true              # Enable DNS resolution

  tags = {
    Name = "production-vpc"
  }
}
```

#### CIDR Notation Cheat Sheet

| CIDR | IP Range | Available IPs | Use Case |
|------|----------|---------------|----------|
| `10.0.0.0/16` | 10.0.0.0 - 10.0.255.255 | 65,536 | Large VPC |
| `10.0.0.0/20` | 10.0.0.0 - 10.0.15.255 | 4,096 | Medium VPC |
| `10.0.0.0/24` | 10.0.0.0 - 10.0.0.255 | 256 | Single subnet |
| `10.0.0.0/28` | 10.0.0.0 - 10.0.0.15 | 16 | Tiny subnet |

**AWS reserves 5 IPs per subnet**: network address, VPC router, DNS, future use, and broadcast. So a `/24` subnet gets 251 usable IPs, not 256.

#### VPC Best Practices

- Use `/16` for production VPCs (room to grow)
- Use private IP ranges: `10.0.0.0/8`, `172.16.0.0/12`, or `192.168.0.0/16`
- Plan CIDR ranges to avoid overlaps (important for VPC peering)
- Enable DNS hostnames and support

### 2. Subnets

Subnets divide the VPC into smaller networks across availability zones.

```hcl
# Public subnet — instances get public IPs, route to Internet Gateway
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = true          # Auto-assign public IPs

  tags = {
    Name = "public-subnet-1a"
    Tier = "public"
  }
}

# Private subnet — no public IPs, route to NAT Gateway (or no internet)
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.101.0/24"
  availability_zone = "us-east-1a"

  tags = {
    Name = "private-subnet-1a"
    Tier = "private"
  }
}
```

#### Public vs Private Subnets

| Attribute | Public Subnet | Private Subnet |
|-----------|--------------|----------------|
| `map_public_ip_on_launch` | `true` | `false` |
| Route to internet | Via Internet Gateway | Via NAT Gateway (or none) |
| Directly reachable from internet | Yes | No |
| Use case | Load balancers, bastion hosts | App servers, databases |
| Security | Exposed — needs strict SG rules | Hidden — inherently safer |

#### Multi-AZ Design

```mermaid
graph LR
    subgraph "us-east-1a"
        PA1["Public 10.0.1.0/24"]
        PR1["Private 10.0.101.0/24"]
    end

    subgraph "us-east-1b"
        PA2["Public 10.0.2.0/24"]
        PR2["Private 10.0.102.0/24"]
    end

    subgraph "us-east-1c"
        PA3["Public 10.0.3.0/24"]
        PR3["Private 10.0.103.0/24"]
    end

    style PA1 fill:#1b660f,stroke:#232f3e,color:#fff
    style PA2 fill:#1b660f,stroke:#232f3e,color:#fff
    style PA3 fill:#1b660f,stroke:#232f3e,color:#fff
    style PR1 fill:#3b48cc,stroke:#232f3e,color:#fff
    style PR2 fill:#3b48cc,stroke:#232f3e,color:#fff
    style PR3 fill:#3b48cc,stroke:#232f3e,color:#fff
```

Always create subnets in at least 2 AZs for high availability. ALBs and RDS require subnets in multiple AZs.

### 3. Internet Gateway (IGW)

The Internet Gateway enables communication between your VPC and the internet.

```hcl
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "production-igw"
  }
}
```

Key facts:
- One IGW per VPC
- Horizontally scaled, redundant, and highly available (AWS-managed)
- No bandwidth constraints
- Does NOT perform NAT for instances with public IPs (it just routes)

### 4. NAT Gateway

The NAT Gateway lets private subnet resources access the internet without being directly reachable.

```hcl
# NAT Gateway needs an Elastic IP
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "nat-gateway-eip"
  }
}

# NAT Gateway lives in a PUBLIC subnet
resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id    # MUST be in a public subnet

  tags = {
    Name = "production-nat-gw"
  }

  depends_on = [aws_internet_gateway.main]
}
```

#### NAT Gateway Flow

```mermaid
sequenceDiagram
    participant Private as Private Instance<br>10.0.101.50
    participant NAT as NAT Gateway<br>10.0.1.100<br>(EIP: 54.x.x.x)
    participant IGW as Internet Gateway
    participant Web as Internet Server<br>93.184.216.34

    Private->>NAT: Request to 93.184.216.34<br>Source: 10.0.101.50
    NAT->>IGW: Request to 93.184.216.34<br>Source: 54.x.x.x (EIP)
    IGW->>Web: Request arrives
    Web->>IGW: Response to 54.x.x.x
    IGW->>NAT: Response to NAT
    NAT->>Private: Response to 10.0.101.50

    Note over NAT: NAT translates<br>private IP ↔ public IP
```

#### NAT Gateway Costs

| Component | Cost |
|-----------|------|
| NAT Gateway hourly | ~$0.045/hr (~$32/mo) |
| Data processing | $0.045/GB |
| Elastic IP (when attached) | Free |
| Elastic IP (when detached) | ~$3.65/mo |

**Cost-saving tip**: For dev environments, use a NAT instance (t3.nano ~$3.75/mo) instead of a NAT Gateway. Or skip NAT entirely if private instances do not need internet access.

### 5. Route Tables

Route tables define where network traffic is directed.

```hcl
# Public route table — sends internet traffic to IGW
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"           # All internet traffic
    gateway_id = aws_internet_gateway.main.id
  }

  route {
    cidr_block = "10.0.0.0/16"         # VPC-internal traffic (implicit, shown for clarity)
    gateway_id = "local"
  }

  tags = {
    Name = "public-route-table"
  }
}

# Private route table — sends internet traffic to NAT
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name = "private-route-table"
  }
}

# Associate subnets with route tables
resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}
```

#### Route Table Decision Flow

```mermaid
graph TD
    A["Packet from instance<br>Destination: 8.8.8.8"]
    A --> B{"Check route table<br>for matching rule"}
    B --> C{"Match 10.0.0.0/16?"}
    C -->|"No<br>8.8.8.8 is not<br>in 10.0.0.0/16"| D{"Match 0.0.0.0/0?"}
    D -->|"Yes"| E{"Where does<br>0.0.0.0/0 point?"}
    E -->|"Public RT"| F["Internet Gateway"]
    E -->|"Private RT"| G["NAT Gateway"]
    E -->|"No route"| H["Packet dropped"]

    style F fill:#1b660f,stroke:#232f3e,color:#fff
    style G fill:#ff9900,stroke:#232f3e,color:#fff
    style H fill:#d13212,stroke:#232f3e,color:#fff
```

### 6. Security Groups

Security groups are stateful firewalls attached to ENIs (Elastic Network Interfaces).

```hcl
# Web server security group
resource "aws_security_group" "web" {
  name        = "web-server-sg"
  description = "Allow HTTP, HTTPS, and SSH"
  vpc_id      = aws_vpc.main.id

  # Inbound rules
  ingress {
    description = "HTTP from anywhere"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS from anywhere"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH from office IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["203.0.113.0/24"]    # Your office IP range
  }

  # Outbound rules
  egress {
    description = "All outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "web-server-sg"
  }
}

# Database security group — only allows traffic from web servers
resource "aws_security_group" "database" {
  name        = "database-sg"
  description = "Allow PostgreSQL from web servers only"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "PostgreSQL from web tier"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]  # Reference another SG!
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "database-sg"
  }
}
```

#### Security Group vs Network ACL

| Feature | Security Group | Network ACL |
|---------|---------------|-------------|
| Level | Instance (ENI) | Subnet |
| Statefulness | Stateful | Stateless |
| Rule type | Allow only | Allow and Deny |
| Rule evaluation | All rules evaluated | Rules evaluated in order |
| Default | Deny all inbound, allow all outbound | Allow all |
| Applies to | Only assigned instances | All instances in subnet |

#### Security Group Chaining

```mermaid
graph LR
    Internet["Internet"] -->|"Port 80, 443"| ALB_SG["ALB Security Group"]
    ALB_SG -->|"Port 8080<br>Source: ALB SG"| App_SG["App Security Group"]
    App_SG -->|"Port 5432<br>Source: App SG"| DB_SG["Database Security Group"]

    style ALB_SG fill:#ff9900,stroke:#232f3e,color:#fff
    style App_SG fill:#1b660f,stroke:#232f3e,color:#fff
    style DB_SG fill:#3b48cc,stroke:#232f3e,color:#fff
```

This pattern means: only ALB can talk to App, only App can talk to DB. Even if someone compromises the ALB, they cannot directly reach the database.

---

## Complete VPC Terraform Configuration

Here is a production-ready VPC configuration that ties everything together:

```hcl
# --- variables.tf ---
variable "environment" {
  type    = string
  default = "prod"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "availability_zones" {
  type    = list(string)
  default = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

# --- vpc.tf ---
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "${var.environment}-vpc"
    Environment = var.environment
  }
}

# Public subnets
resource "aws_subnet" "public" {
  count = length(var.availability_zones)

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index + 1)
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.environment}-public-${var.availability_zones[count.index]}"
    Tier = "public"
  }
}

# Private subnets
resource "aws_subnet" "private" {
  count = length(var.availability_zones)

  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 101)
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "${var.environment}-private-${var.availability_zones[count.index]}"
    Tier = "private"
  }
}

# Internet Gateway
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.environment}-igw" }
}

# NAT Gateway
resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "${var.environment}-nat-eip" }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id
  tags          = { Name = "${var.environment}-nat-gw" }
  depends_on    = [aws_internet_gateway.main]
}

# Route Tables
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "${var.environment}-public-rt" }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = { Name = "${var.environment}-private-rt" }
}

# Route Table Associations
resource "aws_route_table_association" "public" {
  count          = length(var.availability_zones)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  count          = length(var.availability_zones)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# --- outputs.tf ---
output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  value = aws_subnet.private[*].id
}

output "nat_gateway_ip" {
  value = aws_eip.nat.public_ip
}
```

---

## VPC Flow Logs

For debugging and compliance, enable VPC Flow Logs:

```hcl
resource "aws_flow_log" "vpc" {
  vpc_id          = aws_vpc.main.id
  traffic_type    = "ALL"
  iam_role_arn    = aws_iam_role.flow_log.arn
  log_destination = aws_cloudwatch_log_group.flow_log.arn

  tags = {
    Name = "${var.environment}-vpc-flow-log"
  }
}

resource "aws_cloudwatch_log_group" "flow_log" {
  name              = "/aws/vpc/flow-log/${var.environment}"
  retention_in_days = 30
}
```

---

## Debugging Network Issues

### Common Problems and Solutions

| Symptom | Likely Cause | Check |
|---------|-------------|-------|
| Instance cannot reach internet | Missing IGW route | Route table for the subnet |
| Private instance cannot reach internet | Missing NAT or NAT route | NAT Gateway + private route table |
| Cannot SSH into instance | SG missing port 22 rule | Security group inbound rules |
| App cannot connect to RDS | SG not referencing app SG | Database SG inbound rules |
| ALB returns 504 | Target not healthy | Health check path and SG rules |
| VPC peering not working | Missing routes in both VPCs | Route tables in both VPCs |

### Debugging Checklist

```mermaid
graph TD
    A["Cannot reach resource"] --> B{"Is the resource<br>in a public or<br>private subnet?"}
    B -->|Public| C{"Does the route table<br>have 0.0.0.0/0 → IGW?"}
    B -->|Private| D{"Does the route table<br>have 0.0.0.0/0 → NAT?"}
    C -->|No| E["Add IGW route"]
    C -->|Yes| F{"Does the SG<br>allow the traffic?"}
    D -->|No| G["Add NAT route<br>(or create NAT)"]
    D -->|Yes| F
    F -->|No| H["Update SG rules"]
    F -->|Yes| I{"Does the NACL<br>allow the traffic?"}
    I -->|No| J["Update NACL rules"]
    I -->|Yes| K["Check instance-level<br>issues (OS firewall,<br>service not running)"]

    style E fill:#1b660f,stroke:#232f3e,color:#fff
    style G fill:#1b660f,stroke:#232f3e,color:#fff
    style H fill:#1b660f,stroke:#232f3e,color:#fff
    style J fill:#1b660f,stroke:#232f3e,color:#fff
    style K fill:#ff9900,stroke:#232f3e,color:#fff
```

---

## Key Takeaways

1. **A VPC is your private network in AWS** — Define it with a CIDR block, subdivide it into subnets across availability zones. Plan your CIDR ranges to avoid overlaps with other VPCs.

2. **Public subnets route to the Internet Gateway; private subnets route to the NAT Gateway** — A subnet is not inherently "public" or "private." What makes it public is the route table pointing `0.0.0.0/0` to an IGW and `map_public_ip_on_launch = true`.

3. **NAT Gateways enable outbound-only internet access** — Private instances can download packages and call APIs, but cannot be reached from the internet. NAT Gateways cost ~$32/month plus data transfer.

4. **Security groups are your primary firewall** — They are stateful, instance-level, and support referencing other security groups. Chain them: ALB SG allows internet, App SG allows only ALB, DB SG allows only App.

5. **Always deploy across multiple AZs** — A single-AZ deployment is a single point of failure. ALBs and RDS require multi-AZ subnets.

6. **Route tables are the traffic signs** — If you cannot figure out why traffic is not flowing, check the route table first. Nine times out of ten, it is a missing route.

7. **VPC Flow Logs are your network debugger** — Enable them in production. When something breaks at 2 AM, flow logs tell you what traffic was accepted or rejected.

---

## What Comes Next

In the next lesson, we explore **AWS Compute: EC2, ALB, and Auto Scaling** — how to deploy applications on EC2 instances behind a load balancer with automatic scaling.
