# =============================================================================
# Compute: Launch Template, Auto Scaling Group, ALB, Target Group, Listener
# =============================================================================
# This file sets up the application tier:
# - A Launch Template defines HOW to create EC2 instances
# - An Auto Scaling Group decides HOW MANY instances to run
# - An ALB distributes traffic across healthy instances
# - A Target Group + Health Check ensures only healthy instances receive traffic
# =============================================================================

# -----------------------------------------------------------------------------
# Launch Template — defines the EC2 instance configuration
# Using a launch template (not launch config) because it supports versioning,
# mixed instance types, and is the modern AWS recommendation.
# -----------------------------------------------------------------------------
resource "aws_launch_template" "app" {
  name_prefix   = "${var.environment}-app-"
  image_id      = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type

  # Place instances in the EC2 security group (accepts traffic from ALB only)
  vpc_security_group_ids = [aws_security_group.ec2.id]

  # User data script runs on first boot. This installs the app and starts it.
  # In production, you'd use a golden AMI or container instead.
  user_data = base64encode(templatefile("${path.module}/user_data.sh.tpl", {
    db_host     = aws_db_instance.main.address
    db_port     = aws_db_instance.main.port
    db_name     = var.db_name
    db_username = var.db_username
    app_port    = var.app_port
    environment = var.environment
  }))

  # Enable detailed monitoring for 1-minute CloudWatch metrics (vs. 5-minute)
  monitoring {
    enabled = true
  }

  # Use gp3 EBS volumes — better price/performance than gp2
  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = var.ebs_volume_size
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  # Instance metadata service v2 (IMDSv2) — prevents SSRF attacks from
  # accessing instance credentials. Required by most security frameworks.
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.environment}-app-instance"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# User data template file — create this alongside the .tf files
# This is referenced by the launch template above

# -----------------------------------------------------------------------------
# Auto Scaling Group — maintains the desired number of healthy instances
# If an instance fails health checks, ASG automatically replaces it.
# Spans both private subnets for high availability across AZs.
# -----------------------------------------------------------------------------
resource "aws_autoscaling_group" "app" {
  name_prefix         = "${var.environment}-app-"
  desired_capacity    = var.asg_desired_capacity
  min_size            = var.asg_min_size
  max_size            = var.asg_max_size
  vpc_zone_identifier = aws_subnet.private[*].id
  target_group_arns   = [aws_lb_target_group.app.arn]

  # Use the ALB health check instead of EC2-only health check.
  # This catches application-level failures, not just instance-level.
  health_check_type         = "ELB"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.app.id
    version = "$Latest"
  }

  # Instance refresh: automatically rolling-update instances when the launch
  # template changes. Replaces instances in batches to maintain availability.
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }

  tag {
    key                 = "Name"
    value               = "${var.environment}-app-asg"
    propagate_at_launch = true
  }

  lifecycle {
    create_before_destroy = true
  }
}

# -----------------------------------------------------------------------------
# Auto Scaling Policies — scale based on CPU utilization
# Target tracking is the simplest and most effective scaling approach.
# AWS automatically adds/removes instances to maintain the target CPU %.
# -----------------------------------------------------------------------------
resource "aws_autoscaling_policy" "cpu_target" {
  name                   = "${var.environment}-cpu-target-tracking"
  autoscaling_group_name = aws_autoscaling_group.app.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = var.cpu_target_value
  }
}

# -----------------------------------------------------------------------------
# Application Load Balancer — distributes incoming HTTP traffic to EC2
# instances across multiple AZs. The ALB lives in public subnets so it's
# reachable from the internet.
# -----------------------------------------------------------------------------
resource "aws_lb" "app" {
  name               = "${var.environment}-app-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = aws_subnet.public[*].id

  # Enable deletion protection in production to prevent accidental deletion
  enable_deletion_protection = var.environment == "prod" ? true : false

  # Access logs are invaluable for debugging. In production, configure an S3
  # bucket for ALB access logs.

  tags = {
    Name = "${var.environment}-app-alb"
  }
}

# -----------------------------------------------------------------------------
# Target Group — defines how the ALB checks instance health and routes traffic
# -----------------------------------------------------------------------------
resource "aws_lb_target_group" "app" {
  name_prefix = "app-"
  port        = var.app_port
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "instance"

  # Health check configuration — the ALB periodically pings this endpoint.
  # Only healthy instances receive traffic. Unhealthy instances are deregistered.
  health_check {
    enabled             = true
    path                = var.health_check_path
    port                = "traffic-port"
    protocol            = "HTTP"
    healthy_threshold   = 3
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 30
    matcher             = "200"
  }

  # Deregistration delay: how long to wait before removing an instance from
  # the target group. Allows in-flight requests to complete.
  deregistration_delay = 30

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name = "${var.environment}-app-tg"
  }
}

# -----------------------------------------------------------------------------
# ALB Listener — listens on port 80 and forwards traffic to the target group
# In production, add an HTTPS (443) listener with an ACM certificate.
# -----------------------------------------------------------------------------
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}
