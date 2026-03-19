# =============================================================================
# Prod Environment Variable Values
# =============================================================================
# Production-grade settings: larger instances, more replicas, 3 AZs.
# Database password should be set via: export TF_VAR_db_password="..."
# or fetched from a secrets manager in CI/CD.
# =============================================================================

aws_region   = "us-east-1"
project_name = "myapp"

# Networking — different CIDR from dev to allow VPC peering if needed
vpc_cidr = "10.1.0.0/16"
az_count = 3

# Compute — larger instances, more capacity
instance_type        = "t3.small"
app_port             = 8080
asg_desired_capacity = 3
asg_min_size         = 2
asg_max_size         = 10

# Database — production-grade
db_name           = "appdb"
db_username       = "app_admin"
db_instance_class = "db.r6g.large"
