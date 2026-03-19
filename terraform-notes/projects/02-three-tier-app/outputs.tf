# =============================================================================
# Outputs for Three-Tier Application
# =============================================================================

output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer. Use this to access the application."
  value       = aws_lb.app.dns_name
}

output "alb_url" {
  description = "Full HTTP URL of the Application Load Balancer."
  value       = "http://${aws_lb.app.dns_name}"
}

output "rds_endpoint" {
  description = "RDS instance endpoint (host:port). Use this in your application's database connection string."
  value       = aws_db_instance.main.endpoint
}

output "rds_address" {
  description = "RDS instance hostname (without port). Useful when host and port are configured separately."
  value       = aws_db_instance.main.address
}

output "vpc_id" {
  description = "VPC ID. Needed if you want to add more resources to this VPC."
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets. Useful for adding more public-facing resources."
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of the private subnets. Useful for adding more private resources."
  value       = aws_subnet.private[*].id
}
