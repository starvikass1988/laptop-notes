# GCP Infrastructure with Terraform

## Topic: GCP VPC, Compute Engine, Cloud SQL, Cloud Storage, and IAM

---

## WHY THIS MATTERS

Cloud infrastructure is not a single-vendor game. Companies use multiple clouds for redundancy, compliance, cost optimization, or because different teams made different choices. A Terraform engineer who only knows AWS is like a translator who only speaks one language — useful, but limited.

GCP is the second most popular cloud for Terraform users. Its concepts are similar to AWS but different in important ways: VPC is global (not regional), subnets are regional (not zonal), IAM uses service accounts (not instance profiles), and resource hierarchy uses projects (not accounts).

Understanding GCP through the lens of AWS — mapping concepts you already know to their GCP equivalents — is the fastest path to multi-cloud competence.

---

## The Story: The Two-Language Menu

You walk into a restaurant in a tourist area. The menu is in two languages — Hindi and English. The dishes are the same: butter chicken is still butter chicken whether the menu says "Murgh Makhani" or "Butter Chicken." But the words are different, the descriptions have different nuances, and some dishes exist in one language but not the other.

**AWS and GCP are two menus for the same meal.** A virtual machine is an EC2 instance in AWS and a Compute Engine instance in GCP. A managed database is RDS in AWS and Cloud SQL in GCP. Object storage is S3 in AWS and Cloud Storage (GCS) in GCP.

The underlying concepts are the same: you need a network, compute, storage, databases, and permissions. But the terminology, defaults, and organizational structures differ. Once you learn to "read both menus," you can order infrastructure in either cloud.

---

## AWS to GCP Resource Mapping

| Category | AWS Service | GCP Equivalent | Key Difference |
|----------|-----------|----------------|----------------|
| **Organization** | AWS Account | GCP Project | GCP has a project hierarchy: Org > Folder > Project |
| **Region** | Region (us-east-1) | Region (us-central1) | Naming convention differs |
| **Network** | VPC (regional) | VPC (global) | GCP VPCs span all regions automatically |
| **Subnet** | Subnet (AZ-scoped) | Subnet (regional) | GCP subnets span all zones in a region |
| **Internet Gateway** | Internet Gateway | Implicit (always exists) | GCP VPCs have built-in internet routing |
| **NAT** | NAT Gateway | Cloud NAT | Cloud NAT is a software-defined service, not a gateway instance |
| **Firewall** | Security Groups | Firewall Rules | GCP firewall rules are VPC-level, not instance-level |
| **Compute** | EC2 | Compute Engine | Very similar; GCP uses "machine types" not "instance types" |
| **Auto Scaling** | Auto Scaling Group | Managed Instance Group (MIG) | MIG includes health checks, rolling updates |
| **Load Balancer** | ALB/NLB | Cloud Load Balancing | GCP LB is global by default |
| **Database** | RDS | Cloud SQL | Similar feature set; GCP has AlloyDB for PostgreSQL |
| **Object Storage** | S3 | Cloud Storage (GCS) | GCS buckets are globally unique, like S3 |
| **IAM Identity** | IAM User/Role | Service Account | Service accounts are the primary identity for services |
| **IAM Policy** | IAM Policy (JSON) | IAM Binding | GCP uses role bindings at resource level |
| **Secrets** | Secrets Manager | Secret Manager | Nearly identical |
| **DNS** | Route 53 | Cloud DNS | Similar |
| **CDN** | CloudFront | Cloud CDN | Similar |
| **Container Orchestration** | EKS | GKE | GKE is considered more mature |
| **Serverless** | Lambda | Cloud Functions | Similar |
| **CLI** | aws cli | gcloud cli | Different syntax and authentication |

---

## GCP Resource Hierarchy

```mermaid
graph TB
    Org["Organization<br>(company.com)"]
    Folder1["Folder: Engineering"]
    Folder2["Folder: Finance"]
    Proj1["Project: eng-prod<br>(like AWS Account)"]
    Proj2["Project: eng-dev"]
    Proj3["Project: fin-prod"]

    Org --> Folder1
    Org --> Folder2
    Folder1 --> Proj1
    Folder1 --> Proj2
    Folder2 --> Proj3

    Proj1 --> R1["VPCs, VMs, DBs..."]
    Proj2 --> R2["VPCs, VMs, DBs..."]
    Proj3 --> R3["VPCs, VMs, DBs..."]

    style Org fill:#4285f4,stroke:#232f3e,color:#fff
    style Folder1 fill:#34a853,stroke:#232f3e,color:#fff
    style Folder2 fill:#34a853,stroke:#232f3e,color:#fff
    style Proj1 fill:#ea4335,stroke:#232f3e,color:#fff
    style Proj2 fill:#fbbc04,stroke:#232f3e,color:#fff
    style Proj3 fill:#ea4335,stroke:#232f3e,color:#fff
```

---

## Setting Up the GCP Provider

```hcl
terraform {
  required_version = ">= 1.5"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

variable "project_id" {
  description = "GCP project ID"
  type        = string
}

variable "region" {
  description = "GCP region"
  type        = string
  default     = "us-central1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

locals {
  name_prefix = "${var.environment}-app"
}
```

### Authentication

```bash
# Option 1: User credentials (development)
gcloud auth application-default login

# Option 2: Service account key (CI/CD)
export GOOGLE_APPLICATION_CREDENTIALS="/path/to/service-account-key.json"

# Option 3: Workload Identity Federation (recommended for CI/CD)
# Configured in the provider block
```

---

## 1. GCP VPC and Networking

### Key Differences from AWS

```mermaid
graph LR
    subgraph "AWS VPC (Regional)"
        AV["VPC: us-east-1"]
        AS1["Subnet: us-east-1a"]
        AS2["Subnet: us-east-1b"]
        AV --> AS1
        AV --> AS2
    end

    subgraph "GCP VPC (Global)"
        GV["VPC: my-vpc<br>(spans ALL regions)"]
        GS1["Subnet: us-central1<br>(spans all zones in region)"]
        GS2["Subnet: europe-west1<br>(spans all zones in region)"]
        GV --> GS1
        GV --> GS2
    end

    style AV fill:#ff9900,stroke:#232f3e,color:#fff
    style GV fill:#4285f4,stroke:#232f3e,color:#fff
```

### VPC and Subnets

```hcl
# GCP VPC — note: no CIDR block at VPC level
resource "google_compute_network" "main" {
  name                    = "${local.name_prefix}-vpc"
  auto_create_subnetworks = false  # Custom mode (like AWS)
  routing_mode            = "REGIONAL"
}

# Subnet — regional, not zonal
resource "google_compute_subnetwork" "public" {
  name          = "${local.name_prefix}-public"
  ip_cidr_range = "10.0.1.0/24"
  region        = var.region
  network       = google_compute_network.main.id

  # Secondary ranges (for GKE pods/services)
  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = "10.1.0.0/16"
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = "10.2.0.0/16"
  }
}

resource "google_compute_subnetwork" "private" {
  name                     = "${local.name_prefix}-private"
  ip_cidr_range            = "10.0.2.0/24"
  region                   = var.region
  network                  = google_compute_network.main.id
  private_ip_google_access = true  # Access Google APIs without public IP
}
```

### Cloud NAT (replaces AWS NAT Gateway)

```hcl
# Cloud Router (required for Cloud NAT)
resource "google_compute_router" "main" {
  name    = "${local.name_prefix}-router"
  region  = var.region
  network = google_compute_network.main.id
}

# Cloud NAT
resource "google_compute_router_nat" "main" {
  name                               = "${local.name_prefix}-nat"
  router                             = google_compute_router.main.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"

  subnetwork {
    name                    = google_compute_subnetwork.private.id
    source_ip_ranges_to_nat = ["ALL_IP_RANGES"]
  }
}
```

### Firewall Rules (replaces AWS Security Groups)

```hcl
# Allow HTTP from internet
resource "google_compute_firewall" "allow_http" {
  name    = "${local.name_prefix}-allow-http"
  network = google_compute_network.main.name

  allow {
    protocol = "tcp"
    ports    = ["80", "443"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["web"]  # Applied to instances with this tag
}

# Allow internal traffic
resource "google_compute_firewall" "allow_internal" {
  name    = "${local.name_prefix}-allow-internal"
  network = google_compute_network.main.name

  allow {
    protocol = "tcp"
    ports    = ["0-65535"]
  }

  allow {
    protocol = "udp"
    ports    = ["0-65535"]
  }

  allow {
    protocol = "icmp"
  }

  source_ranges = ["10.0.0.0/16"]
}

# Allow SSH via IAP (GCP's secure SSH tunnel)
resource "google_compute_firewall" "allow_iap_ssh" {
  name    = "${local.name_prefix}-allow-iap-ssh"
  network = google_compute_network.main.name

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  # IAP's IP range
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["allow-ssh"]
}
```

### GCP vs AWS Firewall Comparison

| Feature | AWS Security Group | GCP Firewall Rule |
|---------|-------------------|-------------------|
| Scope | Instance (ENI) level | VPC level |
| Targeting | Attached to instances | Network tags or service accounts |
| Direction | Ingress + Egress in one resource | One direction per rule |
| Statefulness | Stateful | Stateful |
| Priority | All rules evaluated | Priority number (lower = higher priority) |
| Deny rules | No (allow-only) | Yes (allow and deny) |

---

## 2. GCP Compute Engine

### Single Instance

```hcl
resource "google_compute_instance" "web" {
  name         = "${local.name_prefix}-web"
  machine_type = "e2-medium"  # Equivalent to t3.medium
  zone         = "${var.region}-a"

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 20
      type  = "pd-balanced"
    }
  }

  network_interface {
    network    = google_compute_network.main.id
    subnetwork = google_compute_subnetwork.public.id

    access_config {
      # Include this block to assign external IP (like map_public_ip_on_launch)
    }
  }

  metadata_startup_script = <<-EOF
    #!/bin/bash
    apt-get update
    apt-get install -y apache2
    echo "<h1>Hello from $(hostname)</h1>" > /var/www/html/index.html
    systemctl enable apache2
    systemctl start apache2
  EOF

  service_account {
    email  = google_service_account.app.email
    scopes = ["cloud-platform"]
  }

  tags = ["web", "allow-ssh"]  # Used by firewall rules

  labels = {
    environment = var.environment
  }
}
```

### Machine Type Comparison

| GCP Machine Type | vCPU | Memory | AWS Equivalent |
|-----------------|------|--------|----------------|
| `e2-micro` | 0.25-2 | 1 GB | `t3.micro` |
| `e2-small` | 0.5-2 | 2 GB | `t3.small` |
| `e2-medium` | 1-2 | 4 GB | `t3.medium` |
| `e2-standard-2` | 2 | 8 GB | `m5.large` |
| `e2-standard-4` | 4 | 16 GB | `m5.xlarge` |
| `n2-standard-2` | 2 | 8 GB | `m5.large` (better performance) |
| `c2-standard-4` | 4 | 16 GB | `c5.xlarge` (compute optimized) |

### Managed Instance Group (MIG) — GCP's Auto Scaling Group

```hcl
# Instance Template (like AWS Launch Template)
resource "google_compute_instance_template" "app" {
  name_prefix  = "${local.name_prefix}-app-"
  machine_type = "e2-medium"
  region       = var.region

  disk {
    source_image = "debian-cloud/debian-12"
    auto_delete  = true
    boot         = true
    disk_size_gb = 20
    disk_type    = "pd-balanced"
  }

  network_interface {
    network    = google_compute_network.main.id
    subnetwork = google_compute_subnetwork.private.id
  }

  metadata = {
    startup-script = file("${path.module}/scripts/startup.sh")
  }

  service_account {
    email  = google_service_account.app.email
    scopes = ["cloud-platform"]
  }

  tags = ["app", "allow-ssh"]

  labels = {
    environment = var.environment
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Managed Instance Group
resource "google_compute_region_instance_group_manager" "app" {
  name               = "${local.name_prefix}-mig"
  base_instance_name = "${local.name_prefix}-app"
  region             = var.region
  target_size        = 2

  version {
    instance_template = google_compute_instance_template.app.id
  }

  named_port {
    name = "http"
    port = 80
  }

  auto_healing_policies {
    health_check      = google_compute_health_check.app.id
    initial_delay_sec = 300
  }

  update_policy {
    type                  = "PROACTIVE"
    minimal_action        = "REPLACE"
    max_surge_fixed       = 1
    max_unavailable_fixed = 0
  }
}

# Autoscaler
resource "google_compute_region_autoscaler" "app" {
  name   = "${local.name_prefix}-autoscaler"
  region = var.region
  target = google_compute_region_instance_group_manager.app.id

  autoscaling_policy {
    min_replicas    = 1
    max_replicas    = 4
    cooldown_period = 60

    cpu_utilization {
      target = 0.7
    }
  }
}

# Health Check
resource "google_compute_health_check" "app" {
  name               = "${local.name_prefix}-health-check"
  check_interval_sec = 30
  timeout_sec        = 5

  http_health_check {
    port         = 80
    request_path = "/health"
  }
}
```

### GCP Load Balancer

```hcl
# Backend Service
resource "google_compute_backend_service" "app" {
  name                  = "${local.name_prefix}-backend"
  port_name             = "http"
  protocol              = "HTTP"
  timeout_sec           = 30
  health_checks         = [google_compute_health_check.app.id]
  load_balancing_scheme = "EXTERNAL"

  backend {
    group = google_compute_region_instance_group_manager.app.instance_group
  }
}

# URL Map (routing rules)
resource "google_compute_url_map" "app" {
  name            = "${local.name_prefix}-url-map"
  default_service = google_compute_backend_service.app.id
}

# HTTP Proxy
resource "google_compute_target_http_proxy" "app" {
  name    = "${local.name_prefix}-http-proxy"
  url_map = google_compute_url_map.app.id
}

# Global Forwarding Rule (the actual LB endpoint)
resource "google_compute_global_forwarding_rule" "app" {
  name       = "${local.name_prefix}-lb"
  target     = google_compute_target_http_proxy.app.id
  port_range = "80"
}

output "lb_ip" {
  value = google_compute_global_forwarding_rule.app.ip_address
}
```

---

## 3. Cloud SQL (GCP's RDS)

```hcl
resource "google_sql_database_instance" "main" {
  name             = "${local.name_prefix}-postgres"
  database_version = "POSTGRES_15"
  region           = var.region

  settings {
    tier              = "db-f1-micro"  # Smallest; use db-custom-2-7680 for prod
    availability_type = "ZONAL"        # Use "REGIONAL" for prod (like Multi-AZ)
    disk_size         = 20
    disk_type         = "PD_SSD"
    disk_autoresize   = true

    ip_configuration {
      ipv4_enabled    = false
      private_network = google_compute_network.main.id
    }

    backup_configuration {
      enabled                        = true
      point_in_time_recovery_enabled = true
      start_time                     = "03:00"
    }

    maintenance_window {
      day          = 1  # Monday
      hour         = 4
      update_track = "stable"
    }

    database_flags {
      name  = "log_connections"
      value = "on"
    }
  }

  deletion_protection = false  # true for prod
}

resource "google_sql_database" "app" {
  name     = "appdb"
  instance = google_sql_database_instance.main.name
}

resource "google_sql_user" "app" {
  name     = "appadmin"
  instance = google_sql_database_instance.main.name
  password = random_password.db_password.result
}

resource "random_password" "db_password" {
  length  = 32
  special = false  # Cloud SQL has restrictions on special chars
}

# Private Service Connection (required for private Cloud SQL)
resource "google_compute_global_address" "private_ip" {
  name          = "${local.name_prefix}-private-ip"
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  prefix_length = 16
  network       = google_compute_network.main.id
}

resource "google_service_networking_connection" "private" {
  network                 = google_compute_network.main.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.private_ip.name]
}
```

### Cloud SQL vs RDS

| Feature | AWS RDS | GCP Cloud SQL |
|---------|---------|---------------|
| Private access | Via VPC subnets + SG | Via VPC peering (Private Service Connect) |
| Multi-AZ | `multi_az = true` | `availability_type = "REGIONAL"` |
| Read replicas | Separate resource | Separate resource |
| Instance sizing | `db.t3.micro`, `db.r6g.large` | `db-f1-micro`, `db-custom-2-7680` |
| Auto-storage | `max_allocated_storage` | `disk_autoresize = true` |
| Parameter groups | Separate resource | `database_flags` inline |
| IAM auth | Supported | Supported |

---

## 4. Cloud Storage (GCP's S3)

```hcl
resource "google_storage_bucket" "assets" {
  name          = "${var.project_id}-${local.name_prefix}-assets"
  location      = var.region
  force_destroy = true  # false for prod

  uniform_bucket_level_access = true  # Recommended (like S3 bucket-level ACLs)

  versioning {
    enabled = true
  }

  lifecycle_rule {
    condition {
      age = 90
    }
    action {
      type          = "SetStorageClass"
      storage_class = "NEARLINE"
    }
  }

  lifecycle_rule {
    condition {
      age = 365
    }
    action {
      type          = "SetStorageClass"
      storage_class = "COLDLINE"
    }
  }

  labels = {
    environment = var.environment
  }
}
```

### Storage Class Comparison

| AWS S3 | GCP Cloud Storage | Access Pattern |
|--------|-------------------|----------------|
| Standard | Standard | Frequent |
| Standard-IA | Nearline | Monthly |
| Glacier Instant | Coldline | Quarterly |
| Glacier Flexible | Archive | Yearly |

---

## 5. GCP IAM

GCP IAM is fundamentally different from AWS. Instead of policies attached to identities, GCP uses **role bindings** at the resource level.

```hcl
# Service Account (like AWS IAM Role)
resource "google_service_account" "app" {
  account_id   = "${local.name_prefix}-app-sa"
  display_name = "App Service Account"
}

# Grant roles to the service account
# This is like attaching an IAM policy in AWS
resource "google_project_iam_member" "app_storage" {
  project = var.project_id
  role    = "roles/storage.objectAdmin"
  member  = "serviceAccount:${google_service_account.app.email}"
}

resource "google_project_iam_member" "app_sql" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = "serviceAccount:${google_service_account.app.email}"
}

resource "google_project_iam_member" "app_logging" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.app.email}"
}
```

### GCP IAM Model

```mermaid
graph TB
    subgraph "AWS IAM Model"
        AUser["IAM User/Role"]
        APolicy["Policy Document<br>(JSON)"]
        AResource["Resources"]
        AUser -->|"has attached"| APolicy
        APolicy -->|"allows/denies"| AResource
    end

    subgraph "GCP IAM Model"
        GMember["Member<br>(user, serviceAccount, group)"]
        GRole["Role<br>(roles/storage.admin)"]
        GResource["Resource<br>(project, bucket, instance)"]
        GResource -->|"has binding"| GRole
        GRole -->|"granted to"| GMember
    end

    style APolicy fill:#ff9900,stroke:#232f3e,color:#fff
    style GRole fill:#4285f4,stroke:#232f3e,color:#fff
```

### Key IAM Differences

| Concept | AWS | GCP |
|---------|-----|-----|
| Service identity | IAM Role + Instance Profile | Service Account |
| Permission model | Policy document (JSON) | Role binding |
| Binding location | Policy attached to identity | Binding attached to resource |
| Predefined roles | AWS Managed Policies | Predefined Roles (roles/*) |
| Custom permissions | Custom Policy | Custom Role |
| Cross-project | Cross-account roles | Service account impersonation |

---

## Complete GCP Architecture

```mermaid
graph TB
    Users["Users"]

    subgraph GCP["GCP Project"]
        LB["Global Load Balancer"]

        subgraph VPC["VPC (Global)"]
            subgraph Region["us-central1"]
                PubSub["Public Subnet<br>10.0.1.0/24"]
                PrivSub["Private Subnet<br>10.0.2.0/24"]

                MIG["Managed Instance Group"]
                VM1["VM 1"]
                VM2["VM 2"]
                MIG --> VM1
                MIG --> VM2

                NAT["Cloud NAT"]
            end

            CSQL["Cloud SQL<br>(Private Service Connect)"]
        end

        GCS["Cloud Storage"]
        SA["Service Account"]
    end

    Users --> LB
    LB --> VM1
    LB --> VM2
    VM1 --> CSQL
    VM2 --> CSQL
    VM1 --> GCS
    VM2 --> GCS
    VM1 -.-> NAT
    NAT -.-> Users
    SA -.-> VM1
    SA -.-> VM2

    style GCP fill:#e8eaed,stroke:#4285f4,color:#000
    style VPC fill:#e8f5e9,stroke:#34a853,color:#000
    style LB fill:#4285f4,stroke:#232f3e,color:#fff
    style CSQL fill:#4285f4,stroke:#232f3e,color:#fff
    style GCS fill:#4285f4,stroke:#232f3e,color:#fff
```

---

## GCP-Specific Terraform Tips

### 1. Enable APIs Before Using Resources

```hcl
resource "google_project_service" "compute" {
  service = "compute.googleapis.com"
}

resource "google_project_service" "sql" {
  service = "sqladmin.googleapis.com"
}

resource "google_project_service" "networking" {
  service = "servicenetworking.googleapis.com"
}
```

### 2. Use google-beta Provider for Newer Features

```hcl
provider "google-beta" {
  project = var.project_id
  region  = var.region
}

resource "google_compute_instance" "beta_feature" {
  provider = google-beta
  # ... uses beta API features
}
```

### 3. Labels Instead of Tags

GCP uses "labels" (key-value pairs) for billing and organization, and "network tags" for firewall targeting. They are separate concepts.

---

## Key Takeaways

1. **GCP VPCs are global; subnets are regional** — This is the biggest conceptual difference from AWS. A single GCP VPC can have subnets in every region, while AWS requires a separate VPC per region.

2. **Firewall rules are VPC-level, not instance-level** — GCP uses network tags and service accounts to target firewall rules to specific instances, rather than attaching security groups directly.

3. **Service accounts replace IAM roles** — GCP service accounts are the primary identity mechanism for services. They are bound to Compute Engine instances directly, without the "instance profile" indirection.

4. **IAM bindings are resource-centric** — Instead of "this role has this policy," GCP says "this resource grants this role to this member." The mental model is inverted compared to AWS.

5. **Cloud SQL requires VPC peering for private access** — Unlike AWS RDS which sits directly in your VPC subnets, Cloud SQL uses Private Service Connect (VPC peering) to provide private connectivity.

6. **The AWS-to-GCP translation table is your friend** — When approaching a new GCP project, start by mapping what you know from AWS to GCP equivalents. The concepts are the same; only the names and configurations differ.

7. **Enable APIs first** — GCP requires explicit API enablement before you can create resources. This is a common gotcha for AWS engineers new to GCP.

---

## What Comes Next

In the next lesson, we take a brief tour of **Azure Infrastructure with Terraform** — the third major cloud provider, and how its resource model compares to AWS and GCP.
