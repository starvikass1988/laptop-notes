# AWS Compute: EC2, ALB, and Auto Scaling

## Topic: EC2 instances, launch templates, Auto Scaling Groups, Application Load Balancers, and user_data

---

## WHY THIS MATTERS

A VPC without compute is an empty building — nice architecture, but nobody lives there. EC2 instances are where your applications actually run. But a single EC2 instance is fragile: if it dies, your application goes down.

Production systems need multiple instances behind a load balancer, with automatic scaling to handle traffic spikes and self-healing to replace failed instances. This is not optional for any serious workload.

Understanding how to wire together Launch Templates, Auto Scaling Groups, Target Groups, and Application Load Balancers in Terraform gives you the ability to deploy production-grade compute infrastructure that survives instance failures, scales with demand, and distributes traffic efficiently.

---

## The Story: The Auto-Rickshaw Stand

Outside a busy Indian railway station, there is an **auto-rickshaw stand**. Let us map this to AWS compute:

**Auto-rickshaws are EC2 instances** — each one carries passengers (handles requests). They are identical: same model, same meter, same capacity.

**The stand supervisor is the Auto Scaling Group (ASG)** — he watches the queue of passengers. Too many passengers waiting? He calls more rickshaws. No passengers? He sends some rickshaws home. He also replaces any rickshaw that breaks down. His rules: "Always keep at least 3 rickshaws. Never more than 10. Add one when the queue exceeds 20 passengers."

**The rickshaw blueprint is the Launch Template** — it defines what every new rickshaw looks like: engine type (instance type), color (AMI), meter settings (user_data), CNG sticker (security group). When the supervisor needs a new rickshaw, he does not design one from scratch — he follows the blueprint.

**The traffic policeman at the station exit is the ALB (Application Load Balancer)** — passengers come out of the station, and the policeman directs them to available rickshaws. He does not send anyone to a rickshaw that is full or broken. He checks each rickshaw periodically: "Are you available? Can you take passengers?" (health checks).

**The target group is the waiting line** — it is the registered list of rickshaws that the policeman knows about. When a new rickshaw arrives at the stand, the supervisor registers it with the policeman. When one leaves, it is deregistered.

---

## Architecture: ALB, Target Group, ASG, EC2

```mermaid
graph TB
    Users["Users / Internet"]
    DNS["DNS<br>app.example.com"]

    subgraph VPC["VPC"]
        subgraph PublicSubnets["Public Subnets"]
            ALB["Application Load Balancer<br>(distributes traffic)"]
        end

        subgraph PrivateSubnets["Private Subnets"]
            subgraph ASG["Auto Scaling Group"]
                EC2_1["EC2 Instance 1<br>t3.medium"]
                EC2_2["EC2 Instance 2<br>t3.medium"]
                EC2_3["EC2 Instance 3<br>t3.medium"]
            end
        end

        TG["Target Group<br>(health checks)"]
    end

    Users --> DNS
    DNS --> ALB
    ALB --> TG
    TG --> EC2_1
    TG --> EC2_2
    TG --> EC2_3

    style ALB fill:#ff9900,stroke:#232f3e,color:#fff
    style TG fill:#7b42bc,stroke:#232f3e,color:#fff
    style ASG fill:#1b660f,stroke:#232f3e,color:#fff
    style EC2_1 fill:#3b48cc,stroke:#232f3e,color:#fff
    style EC2_2 fill:#3b48cc,stroke:#232f3e,color:#fff
    style EC2_3 fill:#3b48cc,stroke:#232f3e,color:#fff
```

---

## Request Flow: From User to Instance

```mermaid
sequenceDiagram
    participant User
    participant DNS as Route 53
    participant ALB as Application<br>Load Balancer
    participant TG as Target Group
    participant EC2 as EC2 Instance

    User->>DNS: app.example.com
    DNS->>User: ALB DNS name

    User->>ALB: HTTPS request
    ALB->>ALB: SSL termination
    ALB->>TG: Forward to target group

    TG->>TG: Select healthy target<br>(round robin / least connections)
    TG->>EC2: Forward request

    EC2->>TG: Response
    TG->>ALB: Response
    ALB->>User: Response

    Note over TG,EC2: Health checks run<br>every 30 seconds
```

---

## Component Deep Dives

### 1. EC2 Instance (Standalone)

A basic EC2 instance for reference:

```hcl
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "web" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t3.micro"
  subnet_id              = var.public_subnet_id
  vpc_security_group_ids = [aws_security_group.web.id]
  key_name               = var.key_pair_name

  user_data = <<-EOF
    #!/bin/bash
    yum update -y
    yum install -y httpd
    echo "<h1>Hello from $(hostname)</h1>" > /var/www/html/index.html
    systemctl enable httpd
    systemctl start httpd
  EOF

  user_data_replace_on_change = true

  root_block_device {
    volume_type = "gp3"
    volume_size = 20
    encrypted   = true
  }

  tags = {
    Name = "web-server"
  }
}
```

### 2. Launch Template

Launch templates define the configuration for instances launched by an ASG. They replace the older "launch configurations" which are now deprecated.

```hcl
resource "aws_launch_template" "app" {
  name_prefix   = "app-"
  description   = "Launch template for application servers"
  image_id      = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type

  # Network configuration
  network_interfaces {
    associate_public_ip_address = false  # Private subnets
    security_groups             = [aws_security_group.app.id]
  }

  # Storage
  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = 30
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  # Bootstrapping script
  user_data = base64encode(templatefile("${path.module}/scripts/user_data.sh", {
    app_version = var.app_version
    environment = var.environment
    db_endpoint = var.db_endpoint
  }))

  # IAM Instance Profile
  iam_instance_profile {
    name = aws_iam_instance_profile.app.name
  }

  # Instance metadata options (security best practice)
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"  # Enforce IMDSv2
    http_put_response_hop_limit = 1
  }

  # Tags applied to launched instances
  tag_specifications {
    resource_type = "instance"
    tags = {
      Name        = "${var.environment}-app"
      Environment = var.environment
    }
  }

  tag_specifications {
    resource_type = "volume"
    tags = {
      Name        = "${var.environment}-app-volume"
      Environment = var.environment
    }
  }

  # Use latest version by default
  lifecycle {
    create_before_destroy = true
  }
}
```

#### Launch Template vs Launch Configuration

| Feature | Launch Template | Launch Configuration (Deprecated) |
|---------|----------------|-----------------------------------|
| Versioning | Yes (multiple versions) | No (immutable) |
| Modification | Create new version | Must create new resource |
| Mixed instances | Yes | No |
| Spot + On-Demand | Yes | Limited |
| T2/T3 Unlimited | Yes | No |
| Network interfaces | Full control | Limited |
| Status | Current, recommended | Deprecated |

### 3. user_data: Bootstrapping Instances

user_data is a script that runs when an instance first boots. It is the standard way to configure instances at launch time.

```bash
#!/bin/bash
# scripts/user_data.sh

set -euxo pipefail

# Log all output
exec > >(tee /var/log/user-data.log) 2>&1

echo "=== Starting bootstrap ==="

# System updates
yum update -y

# Install application dependencies
yum install -y httpd php php-mysqlnd jq

# Configure application
cat > /var/www/html/index.php <<'PHPEOF'
<?php
$hostname = gethostname();
$instance_id = file_get_contents("http://169.254.169.254/latest/meta-data/instance-id");
echo "<h1>${environment} Environment</h1>";
echo "<p>Hostname: $hostname</p>";
echo "<p>Instance ID: $instance_id</p>";
echo "<p>App Version: ${app_version}</p>";
PHPEOF

# Configure and start Apache
systemctl enable httpd
systemctl start httpd

# Signal success (for ASG health checks)
echo "=== Bootstrap complete ==="
```

#### user_data Best Practices

| Practice | Reason |
|----------|--------|
| Use `set -euxo pipefail` | Fail fast on errors, log all commands |
| Log to a file | Debug bootstrap issues via `/var/log/user-data.log` |
| Keep it short | Long scripts slow instance launch and increase failure risk |
| Use `templatefile()` | Inject Terraform variables into the script |
| Use `base64encode()` in launch templates | Launch templates require base64-encoded user_data |
| Consider cloud-init | More structured than raw bash for complex setups |

### 4. Auto Scaling Group (ASG)

The ASG maintains a fleet of instances, automatically scaling up or down based on demand.

```hcl
resource "aws_autoscaling_group" "app" {
  name                = "${var.environment}-app-asg"
  desired_capacity    = var.desired_capacity
  min_size            = var.min_size
  max_size            = var.max_size
  vpc_zone_identifier = var.private_subnet_ids  # Subnets to launch in

  # Link to target group for ALB
  target_group_arns = [aws_lb_target_group.app.arn]

  # Health check configuration
  health_check_type         = "ELB"    # Use ALB health checks (not just EC2)
  health_check_grace_period = 300      # Wait 5 min after launch before checking

  # Launch template
  launch_template {
    id      = aws_launch_template.app.id
    version = "$Latest"
  }

  # Instance refresh (rolling updates)
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 75
      instance_warmup        = 300
    }
  }

  # Tags propagated to instances
  tag {
    key                 = "Name"
    value               = "${var.environment}-app"
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = var.environment
    propagate_at_launch = true
  }

  lifecycle {
    create_before_destroy = true
  }
}
```

#### ASG Scaling Policies

```hcl
# Scale up when CPU > 70%
resource "aws_autoscaling_policy" "scale_up" {
  name                   = "${var.environment}-scale-up"
  autoscaling_group_name = aws_autoscaling_group.app.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 70.0
  }
}

# Scale based on ALB request count
resource "aws_autoscaling_policy" "request_count" {
  name                   = "${var.environment}-request-count"
  autoscaling_group_name = aws_autoscaling_group.app.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ALBRequestCountPerTarget"
      resource_label         = "${aws_lb.app.arn_suffix}/${aws_lb_target_group.app.arn_suffix}"
    }
    target_value = 1000.0  # 1000 requests per target
  }
}
```

#### ASG Scaling Visualization

```mermaid
graph LR
    subgraph "Normal Traffic"
        N1["Instance 1"]
        N2["Instance 2"]
    end

    subgraph "High Traffic (CPU > 70%)"
        H1["Instance 1"]
        H2["Instance 2"]
        H3["Instance 3 ← NEW"]
        H4["Instance 4 ← NEW"]
    end

    subgraph "Low Traffic (CPU < 30%)"
        L1["Instance 1"]
        L2["Instance 2"]
    end

    Normal --> |"Scale Up"| High
    High --> |"Scale Down"| Low

    style H3 fill:#1b660f,stroke:#232f3e,color:#fff
    style H4 fill:#1b660f,stroke:#232f3e,color:#fff
```

### 5. Application Load Balancer (ALB)

The ALB distributes incoming HTTP/HTTPS traffic across multiple targets.

```hcl
# ALB Security Group
resource "aws_security_group" "alb" {
  name        = "${var.environment}-alb-sg"
  description = "Security group for ALB"
  vpc_id      = var.vpc_id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.environment}-alb-sg"
  }
}

# Application Load Balancer
resource "aws_lb" "app" {
  name               = "${var.environment}-app-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = var.public_subnet_ids  # ALB in PUBLIC subnets

  enable_deletion_protection = var.environment == "prod"

  access_logs {
    bucket  = var.alb_log_bucket
    prefix  = "${var.environment}-alb"
    enabled = true
  }

  tags = {
    Name        = "${var.environment}-app-alb"
    Environment = var.environment
  }
}

# Target Group
resource "aws_lb_target_group" "app" {
  name     = "${var.environment}-app-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  # Health check configuration
  health_check {
    enabled             = true
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    healthy_threshold   = 3
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 30
    matcher             = "200"
  }

  # Deregistration delay (time to drain connections)
  deregistration_delay = 60

  # Stickiness (optional — send same user to same instance)
  stickiness {
    type            = "lb_cookie"
    cookie_duration = 3600
    enabled         = false
  }

  tags = {
    Name = "${var.environment}-app-tg"
  }
}

# HTTP Listener (redirect to HTTPS)
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

# HTTPS Listener
resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.app.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}
```

#### ALB Components

```mermaid
graph TB
    subgraph ALB["Application Load Balancer"]
        L80["Listener :80<br>HTTP"]
        L443["Listener :443<br>HTTPS"]

        L80 -->|"301 Redirect"| L443

        L443 --> Rules["Listener Rules"]

        Rules -->|"/api/*"| TG_API["Target Group: API<br>Port 8080"]
        Rules -->|"/static/*"| TG_Static["Target Group: Static<br>Port 80"]
        Rules -->|"default"| TG_Web["Target Group: Web<br>Port 80"]
    end

    TG_API --> API1["API Instance 1"]
    TG_API --> API2["API Instance 2"]
    TG_Web --> Web1["Web Instance 1"]
    TG_Web --> Web2["Web Instance 2"]
    TG_Static --> S3["S3 Bucket"]

    style ALB fill:#ff9900,stroke:#232f3e,color:#fff
    style TG_API fill:#7b42bc,stroke:#232f3e,color:#fff
    style TG_Web fill:#7b42bc,stroke:#232f3e,color:#fff
    style TG_Static fill:#7b42bc,stroke:#232f3e,color:#fff
```

#### ALB Listener Rules

```hcl
# Path-based routing
resource "aws_lb_listener_rule" "api" {
  listener_arn = aws_lb_listener.https.arn
  priority     = 100

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.api.arn
  }

  condition {
    path_pattern {
      values = ["/api/*"]
    }
  }
}

# Host-based routing
resource "aws_lb_listener_rule" "admin" {
  listener_arn = aws_lb_listener.https.arn
  priority     = 200

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.admin.arn
  }

  condition {
    host_header {
      values = ["admin.example.com"]
    }
  }
}
```

---

## Load Balancer Types Comparison

| Feature | ALB | NLB | CLB (Legacy) |
|---------|-----|-----|-------------|
| Layer | 7 (HTTP/HTTPS) | 4 (TCP/UDP) | 4 and 7 |
| Routing | Path, host, header | Port-based | Basic |
| WebSockets | Yes | Yes | No |
| Static IP | No (use Global Accelerator) | Yes | No |
| Performance | Good | Ultra-high | Good |
| Use case | Web apps, APIs | Gaming, IoT, high throughput | Legacy only |
| SSL termination | Yes | Yes (TLS) | Yes |
| Cost | ~$16/mo + LCU | ~$16/mo + NLCU | ~$18/mo + data |

---

## Health Check Deep Dive

```mermaid
sequenceDiagram
    participant TG as Target Group
    participant I1 as Instance 1<br>(Healthy)
    participant I2 as Instance 2<br>(Unhealthy)

    loop Every 30 seconds
        TG->>I1: GET /health
        I1->>TG: 200 OK
        Note over TG,I1: healthy_threshold: 3<br>Consecutive passes: 3/3<br>Status: HEALTHY

        TG->>I2: GET /health
        I2->>TG: 500 Error
        Note over TG,I2: unhealthy_threshold: 3<br>Consecutive fails: 3/3<br>Status: UNHEALTHY
    end

    Note over TG: Traffic only sent<br>to Instance 1
    TG->>I1: User request
    I1->>TG: Response
```

### Health Check Configuration

| Parameter | Description | Recommended |
|-----------|-------------|-------------|
| `path` | URL to check | `/health` (not `/` — dedicated endpoint) |
| `interval` | Seconds between checks | 30 |
| `timeout` | Seconds to wait for response | 5 |
| `healthy_threshold` | Consecutive successes to mark healthy | 3 |
| `unhealthy_threshold` | Consecutive failures to mark unhealthy | 3 |
| `matcher` | Expected HTTP status code | "200" |

---

## Rolling Deployments with Instance Refresh

When you update the launch template (new AMI, new user_data), the ASG can perform a rolling update:

```mermaid
graph TD
    subgraph "Step 1: Start refresh"
        S1A["Instance A (old)"]
        S1B["Instance B (old)"]
        S1C["Instance C (old)"]
        S1D["Instance D (new) ← launching"]
    end

    subgraph "Step 2: Replace first instance"
        S2A["Instance A (old) ← terminating"]
        S2B["Instance B (old)"]
        S2C["Instance C (old)"]
        S2D["Instance D (new) ← healthy"]
    end

    subgraph "Step 3: Continue rolling"
        S3B["Instance B (old) ← terminating"]
        S3C["Instance C (old)"]
        S3D["Instance D (new)"]
        S3E["Instance E (new) ← launching"]
    end

    subgraph "Step 4: Complete"
        S4D["Instance D (new)"]
        S4E["Instance E (new)"]
        S4F["Instance F (new)"]
    end

    style S1D fill:#1b660f,stroke:#232f3e,color:#fff
    style S2A fill:#d13212,stroke:#232f3e,color:#fff
    style S2D fill:#1b660f,stroke:#232f3e,color:#fff
    style S3B fill:#d13212,stroke:#232f3e,color:#fff
    style S3E fill:#1b660f,stroke:#232f3e,color:#fff
```

---

## Complete Example: ALB + ASG + EC2

```hcl
# Tie it all together
# Assuming VPC, subnets, and security groups exist

# Launch Template
resource "aws_launch_template" "app" {
  name_prefix   = "${var.environment}-app-"
  image_id      = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type

  network_interfaces {
    associate_public_ip_address = false
    security_groups             = [aws_security_group.app.id]
  }

  user_data = base64encode(templatefile("${path.module}/user_data.sh", {
    environment = var.environment
  }))

  tag_specifications {
    resource_type = "instance"
    tags = { Name = "${var.environment}-app", Environment = var.environment }
  }

  lifecycle { create_before_destroy = true }
}

# Auto Scaling Group
resource "aws_autoscaling_group" "app" {
  name                = "${var.environment}-app-asg"
  desired_capacity    = var.desired_capacity
  min_size            = var.min_size
  max_size            = var.max_size
  vpc_zone_identifier = var.private_subnet_ids
  target_group_arns   = [aws_lb_target_group.app.arn]

  health_check_type         = "ELB"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.app.id
    version = "$Latest"
  }

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 75
    }
  }

  tag {
    key                 = "Name"
    value               = "${var.environment}-app"
    propagate_at_launch = true
  }
}

# ALB
resource "aws_lb" "app" {
  name               = "${var.environment}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = var.public_subnet_ids
}

# Target Group
resource "aws_lb_target_group" "app" {
  name     = "${var.environment}-app-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    path                = "/health"
    healthy_threshold   = 3
    unhealthy_threshold = 3
    interval            = 30
  }
}

# Listener
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

# Scaling Policy
resource "aws_autoscaling_policy" "cpu" {
  name                   = "${var.environment}-cpu-target"
  autoscaling_group_name = aws_autoscaling_group.app.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 70.0
  }
}

# Outputs
output "alb_dns_name" {
  value = aws_lb.app.dns_name
}

output "alb_zone_id" {
  value = aws_lb.app.zone_id
}
```

---

## Debugging Compute Issues

| Symptom | Check | Solution |
|---------|-------|----------|
| ALB returns 502/503 | Health check logs | Fix health check path or app startup |
| Instances keep launching and terminating | user_data script | Check `/var/log/user-data.log` on the instance |
| ASG stuck at 0 healthy | Launch template | Verify AMI, SG, subnet, IAM role |
| Cannot SSH to instance | Security group | Add SSH rule with your IP |
| App works on instance but not via ALB | SG chaining | Ensure app SG allows ALB SG on app port |
| Scaling too aggressive | Scaling policy | Increase cooldown period or adjust thresholds |

---

## Key Takeaways

1. **Launch templates are the blueprint** — They define everything about an instance: AMI, type, storage, security groups, user_data. Always use launch templates over launch configurations (deprecated).

2. **Auto Scaling Groups provide resilience and elasticity** — They maintain a desired count of healthy instances, replace failed ones, and scale based on metrics. Set `health_check_type = "ELB"` to use ALB health checks.

3. **ALBs are the front door** — They terminate SSL, route traffic based on paths and hostnames, and distribute requests across healthy targets. ALBs live in public subnets; app instances live in private subnets.

4. **Health checks are critical** — A dedicated `/health` endpoint that checks actual app functionality (not just "server is running") prevents traffic from reaching broken instances.

5. **user_data bootstraps instances** — Keep it short, log everything, and use `templatefile()` to inject Terraform variables. For complex setups, use Packer to bake AMIs instead.

6. **Security group chaining** — ALB SG allows internet traffic. App SG allows only ALB SG. DB SG allows only App SG. This is defense in depth.

7. **Instance refresh enables zero-downtime deployments** — When you update the launch template, the ASG can replace instances in a rolling fashion, maintaining availability throughout.

---

## What Comes Next

In the next lesson, we explore **AWS Data Services: RDS, S3, and IAM** — how to provision databases, object storage, and the permissions that tie everything together.
