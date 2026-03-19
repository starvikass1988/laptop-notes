# =============================================================================
# GCP Module: VPC + Compute Engine + GCS
# =============================================================================
# This module creates a minimal but functional GCP deployment:
# - A VPC network with one subnet (for the Compute Engine instance)
# - A Compute Engine instance running a simple web server
# - A Cloud Storage (GCS) bucket for asset/object storage
#
# This mirrors the AWS module to demonstrate equivalent infrastructure
# across clouds. Comments highlight the AWS equivalents.
# =============================================================================

# -----------------------------------------------------------------------------
# VPC Network — isolated network for our GCP resources
# AWS equivalent: aws_vpc
#
# GCP VPCs are global (not regional), but subnets are regional.
# We use custom subnet mode so we control the IP ranges explicitly,
# matching our AWS VPC CIDR approach.
# -----------------------------------------------------------------------------
resource "google_compute_network" "main" {
  name                    = "${var.project_name}-${var.environment}-vpc"
  auto_create_subnetworks = false  # Custom mode — we define subnets explicitly
  project                 = var.gcp_project
}

# Subnet — regional, equivalent to an AWS subnet.
# Unlike AWS, GCP subnets can span all zones in a region.
resource "google_compute_subnetwork" "public" {
  name          = "${var.project_name}-${var.environment}-subnet"
  ip_cidr_range = cidrsubnet(var.vpc_cidr, 8, 1)
  region        = var.region
  network       = google_compute_network.main.id
  project       = var.gcp_project

  # Enable Private Google Access so instances without external IPs can
  # reach Google APIs (Cloud Storage, etc.) without a NAT gateway.
  private_ip_google_access = true
}

# -----------------------------------------------------------------------------
# Firewall Rules — GCP equivalent of AWS Security Groups
# GCP firewalls are applied at the VPC level and use network tags to
# target specific instances (unlike AWS SGs which attach directly).
# -----------------------------------------------------------------------------

# Allow HTTP from anywhere — same as the AWS SG ingress rule on port 80
resource "google_compute_firewall" "allow_http" {
  name    = "${var.project_name}-${var.environment}-allow-http"
  network = google_compute_network.main.name
  project = var.gcp_project

  allow {
    protocol = "tcp"
    ports    = ["80"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["web-server"]  # Only applies to instances with this tag
}

# Allow SSH from anywhere — same as the AWS SG ingress rule on port 22.
# In production, use IAP (Identity-Aware Proxy) tunneling instead.
resource "google_compute_firewall" "allow_ssh" {
  name    = "${var.project_name}-${var.environment}-allow-ssh"
  network = google_compute_network.main.name
  project = var.gcp_project

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["web-server"]
}

# -----------------------------------------------------------------------------
# Compute Engine Instance — runs the application
# AWS equivalent: aws_instance (EC2)
#
# Key differences from AWS:
# - GCP instances are zone-scoped (not AZ, but same concept)
# - Metadata startup-script replaces AWS user_data
# - Network tags replace direct SG attachment
# -----------------------------------------------------------------------------
resource "google_compute_instance" "app" {
  name         = "${var.project_name}-${var.environment}-instance"
  machine_type = var.machine_type
  zone         = var.zone
  project      = var.gcp_project

  # Network tags determine which firewall rules apply to this instance
  tags = ["web-server"]

  # Boot disk — equivalent to AWS root_block_device
  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"  # GCP equivalent of Amazon Linux
      size  = 20
      type  = "pd-balanced"  # Similar to AWS gp3
    }
  }

  # Network interface — attach to our custom subnet with an external IP
  network_interface {
    subnetwork = google_compute_subnetwork.public.id

    # Allocating an ephemeral external IP (like AWS map_public_ip_on_launch)
    access_config {
      # Ephemeral external IP
    }
  }

  # Startup script — GCP equivalent of AWS user_data.
  # Runs on first boot (and on reboot if the script changes).
  metadata_startup_script = <<-SCRIPT
    #!/bin/bash
    apt-get update
    apt-get install -y apache2
    echo "<h1>Hello from GCP (${var.environment})</h1><p>Zone: ${var.zone}</p>" > /var/www/html/index.html
    systemctl enable apache2
    systemctl start apache2
  SCRIPT

  # Labels are GCP's equivalent of AWS tags
  labels = {
    project     = var.project_name
    environment = var.environment
    managed_by  = "terraform"
  }

  # Allow the instance to be stopped for updates (like AWS apply_immediately)
  allow_stopping_for_update = true
}

# -----------------------------------------------------------------------------
# Cloud Storage Bucket — object storage for application assets
# AWS equivalent: aws_s3_bucket
#
# Key differences from AWS S3:
# - GCS bucket names are globally unique (same as S3)
# - GCS uses "uniform" bucket-level access (similar to S3 bucket policies)
# - GCS has similar storage classes (Standard, Nearline, Coldline, Archive)
# -----------------------------------------------------------------------------
resource "google_storage_bucket" "assets" {
  name          = "${var.bucket_prefix}-${var.environment}-${var.gcp_project}"
  location      = var.region
  project       = var.gcp_project
  force_destroy = true

  # Uniform access control — equivalent to S3 "BucketOwnerEnforced" with
  # block public access. Simplifies permissions by using IAM only.
  uniform_bucket_level_access = true

  # Versioning — same concept as S3 bucket versioning
  versioning {
    enabled = true
  }

  # Lifecycle rule — automatically delete old object versions after 30 days
  # to control storage costs. Equivalent to S3 lifecycle rules.
  lifecycle_rule {
    condition {
      age = 30
      with_state = "ARCHIVED"
    }
    action {
      type = "Delete"
    }
  }

  labels = {
    project     = var.project_name
    environment = var.environment
    managed_by  = "terraform"
  }
}
