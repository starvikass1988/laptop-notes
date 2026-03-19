# =============================================================================
# Dev Environment Variable Values
# =============================================================================
# These are intentionally small/cheap settings for development.
# Database password should be set via: export TF_VAR_db_password="..."
# =============================================================================

aws_region   = "us-east-1"
project_name = "myapp"

# Networking
vpc_cidr = "10.0.0.0/16"
az_count = 2

# Compute — minimal for dev
instance_type        = "t3.micro"
app_port             = 8080
asg_desired_capacity = 1
asg_min_size         = 1
asg_max_size         = 2

# Database — small and cheap
db_name           = "appdb"
db_username       = "app_admin"
db_instance_class = "db.t3.micro"
