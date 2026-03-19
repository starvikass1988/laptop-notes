# =============================================================================
# Outputs for Static Site Infrastructure
# =============================================================================
# These outputs surface the key information you need after deployment:
# the URL to access your site, the bucket name for uploading content,
# and the S3 website endpoint for debugging.
# =============================================================================

output "cloudfront_url" {
  description = "The CloudFront distribution URL. This is the primary URL for accessing the static site."
  value       = "https://${aws_cloudfront_distribution.website.domain_name}"
}

output "cloudfront_distribution_id" {
  description = "The CloudFront distribution ID. Needed for cache invalidation commands."
  value       = aws_cloudfront_distribution.website.id
}

output "s3_bucket_name" {
  description = "The name of the S3 bucket storing the website files. Use this for aws s3 sync commands."
  value       = aws_s3_bucket.website.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket. Useful for IAM policies in CI/CD pipelines."
  value       = aws_s3_bucket.website.arn
}

output "s3_website_endpoint" {
  description = "The S3 website endpoint URL. Not directly accessible (blocked by public access settings) but useful for debugging."
  value       = aws_s3_bucket_website_configuration.website.website_endpoint
}
