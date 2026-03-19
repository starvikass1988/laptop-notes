# =============================================================================
# Outputs for the Database Module
# =============================================================================

output "endpoint" {
  description = "RDS endpoint (host:port) for database connections."
  value       = aws_db_instance.this.endpoint
}

output "address" {
  description = "RDS hostname (without port)."
  value       = aws_db_instance.this.address
}

output "port" {
  description = "RDS port number."
  value       = aws_db_instance.this.port
}

output "db_name" {
  description = "Name of the database."
  value       = aws_db_instance.this.db_name
}

output "security_group_id" {
  description = "Security group ID of the RDS instance."
  value       = aws_security_group.database.id
}

output "identifier" {
  description = "The RDS instance identifier."
  value       = aws_db_instance.this.identifier
}
