# =============================================================================
# Static Site Infrastructure: S3 + CloudFront + OAI
# =============================================================================
# This configuration creates a fully functional static website hosting setup
# using S3 as the origin and CloudFront as the CDN. An Origin Access Identity
# (OAI) ensures that users can only access the S3 content through CloudFront,
# preventing direct S3 access and enabling edge caching worldwide.
# =============================================================================

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "static-site"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

# -----------------------------------------------------------------------------
# S3 Bucket — stores the static website files (HTML, CSS, JS, images)
# We disable ACLs in favor of bucket policies, which are the modern best
# practice for access control.
# -----------------------------------------------------------------------------
resource "aws_s3_bucket" "website" {
  bucket = var.bucket_name

  # Prevent accidental deletion of the bucket and all its contents.
  # Remove this or set to false when you genuinely want to tear down.
  force_destroy = var.force_destroy
}

# Ownership controls ensure the bucket owner has full control over all objects,
# which is required when we disable ACLs below.
resource "aws_s3_bucket_ownership_controls" "website" {
  bucket = aws_s3_bucket.website.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Block ALL public access to the bucket. Users must go through CloudFront.
# This is a security best practice — the OAI + bucket policy handles
# CloudFront's access, so we never need the bucket to be public.
resource "aws_s3_bucket_public_access_block" "website" {
  bucket = aws_s3_bucket.website.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Website configuration tells S3 which file to serve as the default page
# and which file to show for errors (useful for SPA routing).
resource "aws_s3_bucket_website_configuration" "website" {
  bucket = aws_s3_bucket.website.id

  index_document {
    suffix = var.default_root_object
  }

  error_document {
    key = var.error_document
  }
}

# Versioning protects against accidental overwrites and deletions.
# You can roll back to any previous version of any object.
resource "aws_s3_bucket_versioning" "website" {
  bucket = aws_s3_bucket.website.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption ensures all objects are encrypted at rest.
# AES256 (SSE-S3) is free and sufficient for public website content.
resource "aws_s3_bucket_server_side_encryption_configuration" "website" {
  bucket = aws_s3_bucket.website.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# -----------------------------------------------------------------------------
# CloudFront Origin Access Identity (OAI)
# This creates a special CloudFront "user" that can read from the S3 bucket.
# Without OAI, we'd have to make the bucket public, which is insecure.
# -----------------------------------------------------------------------------
resource "aws_cloudfront_origin_access_identity" "website" {
  comment = "OAI for ${var.bucket_name} static site"
}

# Bucket policy grants read access ONLY to the CloudFront OAI.
# This is the mechanism that keeps the bucket private while allowing
# CloudFront to serve the content.
resource "aws_s3_bucket_policy" "website" {
  bucket = aws_s3_bucket.website.id

  # Ensure public access block is in place before we attach the policy,
  # so there's never a window where the bucket is accidentally public.
  depends_on = [aws_s3_bucket_public_access_block.website]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowCloudFrontOAIRead"
        Effect    = "Allow"
        Principal = {
          AWS = aws_cloudfront_origin_access_identity.website.iam_arn
        }
        Action   = "s3:GetObject"
        Resource = "${aws_s3_bucket.website.arn}/*"
      }
    ]
  })
}

# -----------------------------------------------------------------------------
# CloudFront Distribution — the CDN that serves content from edge locations
# worldwide. This drastically reduces latency for global users and offloads
# traffic from S3.
# -----------------------------------------------------------------------------
resource "aws_cloudfront_distribution" "website" {
  enabled             = true
  is_ipv6_enabled     = true
  comment             = "CDN for ${var.bucket_name} static site (${var.environment})"
  default_root_object = var.default_root_object
  price_class         = var.cloudfront_price_class

  # Wait for the distribution to fully deploy before marking it as created.
  # Set to false if you want faster terraform apply (distribution still works).
  wait_for_deployment = var.wait_for_deployment

  # The S3 bucket as the origin. We use the bucket's regional domain name
  # (not the website endpoint) because OAI only works with the REST endpoint.
  origin {
    domain_name = aws_s3_bucket.website.bucket_regional_domain_name
    origin_id   = "S3-${var.bucket_name}"

    s3_origin_config {
      origin_access_identity = aws_cloudfront_origin_access_identity.website.cloudfront_access_identity_path
    }
  }

  # Default cache behavior — how CloudFront handles requests that don't
  # match any other cache behavior pattern.
  default_cache_behavior {
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = "S3-${var.bucket_name}"
    viewer_protocol_policy = "redirect-to-https"

    # Use the managed CachingOptimized policy for best performance.
    # This forwards no query strings or cookies, maximizing cache hit ratio.
    forwarded_values {
      query_string = false

      cookies {
        forward = "none"
      }
    }

    min_ttl     = 0
    default_ttl = var.default_ttl
    max_ttl     = var.max_ttl
    compress    = true
  }

  # No geographic restrictions — serve content everywhere.
  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # Use the default CloudFront certificate. For a custom domain, you'd add
  # an ACM certificate ARN and aliases here.
  viewer_certificate {
    cloudfront_default_certificate = true
  }

  # Custom error response: return index.html for 403/404 errors.
  # This is essential for single-page applications (React, Vue, etc.)
  # where client-side routing handles the URLs.
  custom_error_response {
    error_code         = 403
    response_code      = 200
    response_page_path = "/${var.default_root_object}"
  }

  custom_error_response {
    error_code         = 404
    response_code      = 200
    response_page_path = "/${var.error_document}"
  }
}
