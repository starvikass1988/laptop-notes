# =============================================================================
# Outputs for the GCP Module
# =============================================================================

output "network_name" {
  description = "The name of the GCP VPC network."
  value       = google_compute_network.main.name
}

output "subnet_name" {
  description = "The name of the GCP subnet."
  value       = google_compute_subnetwork.public.name
}

output "instance_external_ip" {
  description = "The external IP address of the Compute Engine instance."
  value       = google_compute_instance.app.network_interface[0].access_config[0].nat_ip
}

output "instance_name" {
  description = "The name of the Compute Engine instance."
  value       = google_compute_instance.app.name
}

output "gcs_bucket_name" {
  description = "The name of the GCS bucket."
  value       = google_storage_bucket.assets.name
}

output "gcs_bucket_url" {
  description = "The URL of the GCS bucket."
  value       = google_storage_bucket.assets.url
}
