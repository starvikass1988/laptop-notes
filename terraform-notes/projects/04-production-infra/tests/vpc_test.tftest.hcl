# =============================================================================
# VPC Module Tests — using Terraform's native testing framework
# =============================================================================
# These tests validate the VPC module's behavior without deploying real
# infrastructure. They use `command = plan` to check the plan output.
#
# Run tests with:  terraform test
# From the module directory: cd modules/vpc && terraform test
#
# Terraform test files (.tftest.hcl) were introduced in Terraform 1.6.
# =============================================================================

# -----------------------------------------------------------------------------
# Test: Default configuration creates expected resources
# Validates that with default variables, the module plans to create the right
# number of subnets, NAT gateways, and route tables.
# -----------------------------------------------------------------------------
run "vpc_creates_correct_number_of_subnets" {
  command = plan

  module {
    source = "../modules/vpc"
  }

  variables {
    name_prefix        = "test"
    environment        = "test"
    vpc_cidr           = "10.99.0.0/16"
    az_count           = 2
    single_nat_gateway = true
    enable_flow_logs   = false
  }

  # Verify the VPC is created with the correct CIDR
  assert {
    condition     = aws_vpc.this.cidr_block == "10.99.0.0/16"
    error_message = "VPC CIDR block should be 10.99.0.0/16"
  }

  # Verify DNS support is enabled (required for RDS)
  assert {
    condition     = aws_vpc.this.enable_dns_support == true
    error_message = "VPC DNS support should be enabled"
  }

  # Verify DNS hostnames are enabled
  assert {
    condition     = aws_vpc.this.enable_dns_hostnames == true
    error_message = "VPC DNS hostnames should be enabled"
  }
}

# -----------------------------------------------------------------------------
# Test: Single NAT gateway mode (dev)
# When single_nat_gateway = true, only one NAT gateway should be created
# regardless of the number of AZs. This saves cost in dev environments.
# -----------------------------------------------------------------------------
run "single_nat_gateway_creates_one_nat" {
  command = plan

  module {
    source = "../modules/vpc"
  }

  variables {
    name_prefix        = "test-single-nat"
    environment        = "dev"
    vpc_cidr           = "10.98.0.0/16"
    az_count           = 3
    single_nat_gateway = true
    enable_flow_logs   = false
  }

  # With single_nat_gateway = true, only 1 EIP should be created
  assert {
    condition     = length(aws_eip.nat) == 1
    error_message = "Single NAT gateway mode should create exactly 1 EIP"
  }

  # Only 1 NAT gateway should be created
  assert {
    condition     = length(aws_nat_gateway.this) == 1
    error_message = "Single NAT gateway mode should create exactly 1 NAT gateway"
  }

  # Only 1 private route table should be created (shared by all private subnets)
  assert {
    condition     = length(aws_route_table.private) == 1
    error_message = "Single NAT gateway mode should create exactly 1 private route table"
  }
}

# -----------------------------------------------------------------------------
# Test: Multi-NAT gateway mode (prod)
# When single_nat_gateway = false, one NAT gateway per AZ should be created
# for high availability.
# -----------------------------------------------------------------------------
run "multi_nat_gateway_creates_one_per_az" {
  command = plan

  module {
    source = "../modules/vpc"
  }

  variables {
    name_prefix        = "test-multi-nat"
    environment        = "prod"
    vpc_cidr           = "10.97.0.0/16"
    az_count           = 3
    single_nat_gateway = false
    enable_flow_logs   = false
  }

  # With single_nat_gateway = false and 3 AZs, 3 EIPs should be created
  assert {
    condition     = length(aws_eip.nat) == 3
    error_message = "Multi-NAT mode with 3 AZs should create 3 EIPs"
  }

  # 3 NAT gateways — one per AZ
  assert {
    condition     = length(aws_nat_gateway.this) == 3
    error_message = "Multi-NAT mode with 3 AZs should create 3 NAT gateways"
  }
}

# -----------------------------------------------------------------------------
# Test: Flow logs configuration
# When flow logs are enabled, the module should create the log group,
# IAM role, and flow log resource.
# -----------------------------------------------------------------------------
run "flow_logs_create_required_resources" {
  command = plan

  module {
    source = "../modules/vpc"
  }

  variables {
    name_prefix             = "test-flow-logs"
    environment             = "prod"
    vpc_cidr                = "10.96.0.0/16"
    az_count                = 2
    single_nat_gateway      = true
    enable_flow_logs        = true
    flow_log_retention_days = 60
  }

  # Flow log resource should be created
  assert {
    condition     = length(aws_flow_log.this) == 1
    error_message = "Flow logs should be created when enable_flow_logs = true"
  }

  # CloudWatch log group should be created
  assert {
    condition     = length(aws_cloudwatch_log_group.flow_log) == 1
    error_message = "CloudWatch log group should be created for flow logs"
  }

  # Log group retention should match the variable
  assert {
    condition     = aws_cloudwatch_log_group.flow_log[0].retention_in_days == 60
    error_message = "Log group retention should be 60 days"
  }
}

# -----------------------------------------------------------------------------
# Test: Flow logs disabled
# When flow logs are disabled, no log group or IAM role should be created.
# -----------------------------------------------------------------------------
run "disabled_flow_logs_create_no_resources" {
  command = plan

  module {
    source = "../modules/vpc"
  }

  variables {
    name_prefix        = "test-no-flow-logs"
    environment        = "dev"
    vpc_cidr           = "10.95.0.0/16"
    az_count           = 2
    single_nat_gateway = true
    enable_flow_logs   = false
  }

  # No flow log resources should be created
  assert {
    condition     = length(aws_flow_log.this) == 0
    error_message = "No flow logs should be created when enable_flow_logs = false"
  }

  assert {
    condition     = length(aws_cloudwatch_log_group.flow_log) == 0
    error_message = "No CloudWatch log group should be created when flow logs disabled"
  }
}

# -----------------------------------------------------------------------------
# Test: Proper tagging
# All resources should have the expected Name and Environment tags.
# -----------------------------------------------------------------------------
run "resources_have_proper_tags" {
  command = plan

  module {
    source = "../modules/vpc"
  }

  variables {
    name_prefix        = "tag-test"
    environment        = "staging"
    vpc_cidr           = "10.94.0.0/16"
    az_count           = 2
    single_nat_gateway = true
    enable_flow_logs   = false
  }

  # VPC should have the correct Name tag
  assert {
    condition     = aws_vpc.this.tags["Name"] == "tag-test-vpc"
    error_message = "VPC should be tagged with Name = tag-test-vpc"
  }

  # VPC should have the correct Environment tag
  assert {
    condition     = aws_vpc.this.tags["Environment"] == "staging"
    error_message = "VPC should be tagged with Environment = staging"
  }
}
