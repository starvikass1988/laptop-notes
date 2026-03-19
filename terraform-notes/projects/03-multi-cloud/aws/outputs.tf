# =============================================================================
# Outputs for the AWS Module
# =============================================================================

output "vpc_id" {
  description = "The ID of the AWS VPC."
  value       = aws_vpc.main.id
}

output "instance_public_ip" {
  description = "The public IP address of the EC2 instance."
  value       = aws_instance.app.public_ip
}

output "instance_id" {
  description = "The EC2 instance ID."
  value       = aws_instance.app.id
}

output "s3_bucket_name" {
  description = "The name of the S3 bucket."
  value       = aws_s3_bucket.assets.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.assets.arn
}
