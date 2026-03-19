# =============================================================================
# Outputs for Dev Environment
# =============================================================================

output "alb_dns_name" {
  description = "ALB DNS name — access the application here."
  value       = module.compute.alb_dns_name
}

output "alb_url" {
  description = "Full HTTP URL for the application."
  value       = "http://${module.compute.alb_dns_name}"
}

output "rds_endpoint" {
  description = "RDS endpoint for database connections."
  value       = module.database.endpoint
}

output "vpc_id" {
  description = "VPC ID."
  value       = module.vpc.vpc_id
}

output "nat_gateway_ips" {
  description = "NAT Gateway public IPs (for allowlisting)."
  value       = module.vpc.nat_gateway_ips
}
