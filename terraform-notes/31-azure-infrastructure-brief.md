# Azure Infrastructure: A Brief Tour

## Topic: Azure Resource Groups, Virtual Machines, Storage Accounts, and the Azure resource model

---

## WHY THIS MATTERS

Azure is the second largest cloud provider by market share and the dominant choice for enterprises already invested in the Microsoft ecosystem. If your company uses Active Directory, Office 365, or .NET, there is a very high chance your infrastructure runs on — or will run on — Azure.

For a Terraform engineer, Azure is the third language on your resume. You already speak AWS fluently and can read GCP. Azure adds a third dialect that opens doors to an enormous segment of the enterprise market.

This lesson is not a deep dive. It is a guided tour — enough to understand Azure's resource model, see how it maps to AWS and GCP, and write basic Terraform configurations. When you get a project that requires Azure, you will know where to start and what to expect.

---

## The Story: The Third Branch

Your restaurant business is thriving. You started with your original location (**AWS** — the first and largest). Then you opened a second location across town (**GCP** — modern, well-designed, slightly different menu format). Now, a corporate client wants you to open a branch inside their office building (**Azure**).

The corporate building has its own rules. Every room must belong to a **floor** (Resource Group). The building management assigns you a **tenant ID** (Azure AD Tenant). You get a **suite number** (Subscription). Within your suite, you organize rooms by floor — "Kitchen on Floor 3" (Storage Account in Resource Group "production").

The food is the same — compute, storage, networking, databases. But the building's organizational structure is different. AWS organizes by account and region. GCP organizes by project and folder. Azure organizes by **tenant, subscription, and resource group**.

Once you understand this hierarchy, everything else is just mapping concepts you already know.

---

## Azure Resource Hierarchy

```mermaid
graph TB
    Tenant["Azure AD Tenant<br>(company identity)"]
    MG["Management Group<br>(optional grouping)"]
    Sub1["Subscription: Production<br>(billing boundary)"]
    Sub2["Subscription: Development<br>(billing boundary)"]
    RG1["Resource Group: prod-networking"]
    RG2["Resource Group: prod-app"]
    RG3["Resource Group: dev-app"]

    Tenant --> MG
    MG --> Sub1
    MG --> Sub2
    Sub1 --> RG1
    Sub1 --> RG2
    Sub2 --> RG3

    RG1 --> VNet["Virtual Network"]
    RG1 --> NSG["Network Security Group"]
    RG2 --> VM["Virtual Machine"]
    RG2 --> SA["Storage Account"]
    RG3 --> DevVM["Dev Virtual Machine"]

    style Tenant fill:#0078d4,stroke:#232f3e,color:#fff
    style Sub1 fill:#50e6ff,stroke:#232f3e,color:#000
    style Sub2 fill:#50e6ff,stroke:#232f3e,color:#000
    style RG1 fill:#f25022,stroke:#232f3e,color:#fff
    style RG2 fill:#7fba00,stroke:#232f3e,color:#fff
    style RG3 fill:#ffb900,stroke:#232f3e,color:#000
```

### Hierarchy Comparison

| Level | AWS | GCP | Azure |
|-------|-----|-----|-------|
| **Identity root** | AWS Organization | GCP Organization | Azure AD Tenant |
| **Grouping** | Organizational Unit (OU) | Folder | Management Group |
| **Billing boundary** | AWS Account | GCP Project | Subscription |
| **Resource container** | (implicit — tags/VPC) | (implicit — labels) | Resource Group (explicit) |

---

## Setting Up the Azure Provider

```hcl
terraform {
  required_version = ">= 1.5"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}

  # Authentication options:
  # 1. Azure CLI (development): az login
  # 2. Service Principal (CI/CD): set ARM_* env variables
  # 3. Managed Identity (Azure-hosted CI/CD)
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "East US"  # Azure uses friendly names, not codes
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
# Option 1: Azure CLI (development)
az login
az account set --subscription "YOUR_SUBSCRIPTION_ID"

# Option 2: Service Principal (CI/CD)
export ARM_CLIENT_ID="00000000-0000-0000-0000-000000000000"
export ARM_CLIENT_SECRET="your-secret"
export ARM_SUBSCRIPTION_ID="00000000-0000-0000-0000-000000000000"
export ARM_TENANT_ID="00000000-0000-0000-0000-000000000000"
```

---

## Azure Resource Groups

The most distinctive Azure concept. Every resource MUST belong to a resource group. Resource groups are the primary organizational unit.

```hcl
resource "azurerm_resource_group" "main" {
  name     = "${local.name_prefix}-rg"
  location = var.location

  tags = {
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}
```

### Resource Group Rules

- Every Azure resource belongs to exactly one resource group
- Resource groups are regional (have a location), but can contain resources from any region
- Deleting a resource group deletes ALL resources inside it
- Resource groups cannot be nested
- They serve as both organizational and lifecycle boundaries

```mermaid
graph TB
    subgraph RG["Resource Group: prod-app"]
        VM["Virtual Machine<br>(East US)"]
        Disk["Managed Disk<br>(East US)"]
        NIC["Network Interface<br>(East US)"]
        PIP["Public IP<br>(East US)"]
        SA["Storage Account<br>(East US)"]
    end

    Note["Deleting the Resource Group<br>deletes ALL of these"]

    style RG fill:#f25022,stroke:#232f3e,color:#fff
    style Note fill:#ffb900,stroke:#232f3e,color:#000
```

---

## Azure Networking

### Virtual Network (VNet)

Azure's VNet is regional (like AWS VPC, unlike GCP's global VPC).

```hcl
resource "azurerm_virtual_network" "main" {
  name                = "${local.name_prefix}-vnet"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.0.0.0/16"]

  tags = {
    Environment = var.environment
  }
}

resource "azurerm_subnet" "public" {
  name                 = "public"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_subnet" "private" {
  name                 = "private"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.2.0/24"]
}
```

### Network Security Group (NSG)

Azure's NSGs are similar to AWS Security Groups but with priority-based rule ordering.

```hcl
resource "azurerm_network_security_group" "web" {
  name                = "${local.name_prefix}-web-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "AllowHTTP"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowHTTPS"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowSSH"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "10.0.0.0/16"
    destination_address_prefix = "*"
  }

  tags = {
    Environment = var.environment
  }
}

# Associate NSG with subnet
resource "azurerm_subnet_network_security_group_association" "public" {
  subnet_id                 = azurerm_subnet.public.id
  network_security_group_id = azurerm_network_security_group.web.id
}
```

### Networking Comparison

| Concept | AWS | GCP | Azure |
|---------|-----|-----|-------|
| Virtual network | VPC (regional) | VPC (global) | VNet (regional) |
| Subnet | AZ-scoped | Regional | VNet-scoped |
| Firewall (instance) | Security Group | Firewall Rule | NSG |
| Firewall (subnet) | NACL | Firewall Rule | NSG (can attach to subnet) |
| NAT | NAT Gateway | Cloud NAT | NAT Gateway |
| Load Balancer | ALB / NLB | Cloud LB | Azure LB / App Gateway |
| DNS | Route 53 | Cloud DNS | Azure DNS |
| VPN | VPN Gateway | Cloud VPN | VPN Gateway |

---

## Azure Virtual Machines

Azure VMs are more verbose in Terraform than EC2 because each component is a separate resource.

```hcl
# Public IP
resource "azurerm_public_ip" "web" {
  name                = "${local.name_prefix}-web-pip"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"

  tags = { Environment = var.environment }
}

# Network Interface
resource "azurerm_network_interface" "web" {
  name                = "${local.name_prefix}-web-nic"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.public.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.web.id
  }

  tags = { Environment = var.environment }
}

# Virtual Machine
resource "azurerm_linux_virtual_machine" "web" {
  name                = "${local.name_prefix}-web-vm"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  size                = "Standard_B2s"  # 2 vCPU, 4 GB RAM
  admin_username      = "adminuser"

  network_interface_ids = [
    azurerm_network_interface.web.id
  ]

  admin_ssh_key {
    username   = "adminuser"
    public_key = file("~/.ssh/id_rsa.pub")
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
    disk_size_gb         = 30
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  custom_data = base64encode(<<-EOF
    #!/bin/bash
    apt-get update
    apt-get install -y nginx
    echo "<h1>Hello from Azure - $(hostname)</h1>" > /var/www/html/index.html
    systemctl enable nginx
    systemctl start nginx
  EOF
  )

  tags = { Environment = var.environment }
}
```

### VM Size Comparison

| Azure VM Size | vCPU | Memory | AWS Equivalent | GCP Equivalent |
|--------------|------|--------|----------------|----------------|
| `Standard_B1s` | 1 | 1 GB | `t3.micro` | `e2-micro` |
| `Standard_B2s` | 2 | 4 GB | `t3.medium` | `e2-medium` |
| `Standard_D2s_v5` | 2 | 8 GB | `m5.large` | `e2-standard-2` |
| `Standard_D4s_v5` | 4 | 16 GB | `m5.xlarge` | `e2-standard-4` |
| `Standard_F2s_v2` | 2 | 4 GB | `c5.large` | `c2-standard-2` |

### Azure VM Components

```mermaid
graph TB
    subgraph "Azure VM (Explicit Components)"
        PIP["Public IP<br>(separate resource)"]
        NIC["Network Interface<br>(separate resource)"]
        VM["Virtual Machine"]
        Disk["OS Disk<br>(separate resource)"]
        DataDisk["Data Disk<br>(optional, separate)"]
    end

    subgraph "AWS EC2 (Bundled)"
        EC2["EC2 Instance<br>(NIC, EBS, IP<br>all configured inline)"]
    end

    PIP --> NIC
    NIC --> VM
    VM --> Disk
    VM --> DataDisk

    style VM fill:#0078d4,stroke:#232f3e,color:#fff
    style EC2 fill:#ff9900,stroke:#232f3e,color:#fff
```

---

## Azure Storage Accounts

Azure Storage is a multi-purpose service that includes blobs (like S3), files (like EFS), queues, and tables — all under one storage account.

```hcl
resource "azurerm_storage_account" "main" {
  name                     = "${replace(local.name_prefix, "-", "")}storage"  # Must be globally unique, alphanumeric only
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"  # Locally redundant

  blob_properties {
    versioning_enabled = true
  }

  tags = { Environment = var.environment }
}

# Blob container (like an S3 bucket prefix)
resource "azurerm_storage_container" "assets" {
  name                  = "assets"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}
```

### Storage Comparison

| Concept | AWS | GCP | Azure |
|---------|-----|-----|-------|
| Object storage | S3 Bucket | GCS Bucket | Blob Container (in Storage Account) |
| File storage | EFS | Filestore | Azure Files (in Storage Account) |
| Block storage | EBS | Persistent Disk | Managed Disk |
| Queue storage | SQS | Pub/Sub | Azure Queue (in Storage Account) |
| Table storage | DynamoDB | Bigtable / Datastore | Azure Table (in Storage Account) |
| Replication | Cross-region replication | Multi-regional bucket | GRS, ZRS, RA-GRS |
| Naming | Globally unique bucket name | Globally unique bucket name | Globally unique account name |

### Storage Redundancy Options

| Azure Option | Description | AWS Equivalent |
|-------------|-------------|----------------|
| LRS | 3 copies in one datacenter | Default S3 (within AZ) |
| ZRS | 3 copies across 3 AZs | S3 (cross-AZ by default) |
| GRS | 6 copies across 2 regions | S3 Cross-Region Replication |
| RA-GRS | GRS + read access to secondary | S3 CRR with read |

---

## Azure SQL Database

```hcl
resource "azurerm_mssql_server" "main" {
  name                         = "${local.name_prefix}-sqlserver"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  version                      = "12.0"
  administrator_login          = "sqladmin"
  administrator_login_password = random_password.db_password.result

  tags = { Environment = var.environment }
}

resource "azurerm_mssql_database" "main" {
  name      = "appdb"
  server_id = azurerm_mssql_server.main.id
  sku_name  = "S0"  # Standard tier

  tags = { Environment = var.environment }
}

# For PostgreSQL, use:
resource "azurerm_postgresql_flexible_server" "main" {
  name                   = "${local.name_prefix}-postgres"
  resource_group_name    = azurerm_resource_group.main.name
  location               = azurerm_resource_group.main.location
  version                = "15"
  administrator_login    = "psqladmin"
  administrator_password = random_password.db_password.result
  sku_name               = "B_Standard_B1ms"
  storage_mb             = 32768
  zone                   = "1"

  tags = { Environment = var.environment }
}

resource "random_password" "db_password" {
  length  = 32
  special = true
}
```

---

## Azure Identity and Access

Azure uses **Azure Active Directory (Azure AD)** — now called **Microsoft Entra ID** — as its identity provider. The IAM model uses role-based access control (RBAC) with scoped role assignments.

```hcl
# Managed Identity (like IAM Role for Azure VMs)
resource "azurerm_user_assigned_identity" "app" {
  name                = "${local.name_prefix}-identity"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
}

# Role Assignment (like IAM policy attachment)
resource "azurerm_role_assignment" "app_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
}

# Assign identity to VM
resource "azurerm_linux_virtual_machine" "app" {
  # ... other config ...

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.app.id]
  }
}
```

### IAM Comparison Across Clouds

| Concept | AWS | GCP | Azure |
|---------|-----|-----|-------|
| Service identity | IAM Role + Instance Profile | Service Account | Managed Identity |
| Human identity | IAM User | Google Account | Azure AD User |
| Permission | IAM Policy (JSON) | IAM Role (predefined) | Role Definition |
| Assignment | Policy attached to identity | Binding at resource | Role Assignment (scoped) |
| Federation | SAML/OIDC | Workload Identity | Azure AD + OIDC |
| MFA | IAM MFA | 2-Step Verification | Azure MFA |

---

## Complete Azure Architecture

```mermaid
graph TB
    Users["Users"]

    subgraph Azure["Azure Subscription"]
        subgraph RG["Resource Group"]
            subgraph VNet["Virtual Network"]
                subgraph PubSubnet["Public Subnet"]
                    LB["Azure Load Balancer"]
                    PIP["Public IP"]
                end
                subgraph PrivSubnet["Private Subnet"]
                    VM1["VM 1"]
                    VM2["VM 2"]
                    NIC1["NIC 1"]
                    NIC2["NIC 2"]
                end
                NSG["Network Security Group"]
            end
            Storage["Storage Account"]
            SQL["Azure SQL / PostgreSQL"]
            MI["Managed Identity"]
        end
    end

    Users --> PIP --> LB
    LB --> NIC1 --> VM1
    LB --> NIC2 --> VM2
    VM1 --> SQL
    VM2 --> SQL
    VM1 --> Storage
    VM2 --> Storage
    MI -.-> VM1
    MI -.-> VM2

    style Azure fill:#e8f0fe,stroke:#0078d4,color:#000
    style RG fill:#fde7e7,stroke:#f25022,color:#000
    style VNet fill:#e8f5e9,stroke:#7fba00,color:#000
    style LB fill:#0078d4,stroke:#232f3e,color:#fff
    style SQL fill:#0078d4,stroke:#232f3e,color:#fff
```

---

## Terraform Resource Count Comparison

A simple "VM with public IP in a VNet" requires different numbers of Terraform resources across clouds:

| Component | AWS Resources | GCP Resources | Azure Resources |
|-----------|--------------|---------------|-----------------|
| Network | 1 (VPC) | 1 (VPC) | 1 (VNet) + 1 (Resource Group) |
| Subnet | 1 | 1 | 1 |
| Firewall | 1 (Security Group) | 1 (Firewall Rule) | 1 (NSG) + 1 (Association) |
| Public IP | (included in instance) | (included in instance) | 1 (Public IP) |
| NIC | (implicit) | (implicit) | 1 (Network Interface) |
| VM | 1 (EC2 Instance) | 1 (Compute Instance) | 1 (Linux VM) |
| **Total** | **~4** | **~4** | **~7** |

Azure is the most verbose because components are more explicitly separated. This is both a strength (flexibility) and a weakness (more code to write).

---

## Quick Reference: Multi-Cloud Provider Blocks

```hcl
# AWS
provider "aws" {
  region = "us-east-1"
}

# GCP
provider "google" {
  project = "my-project-id"
  region  = "us-central1"
}

# Azure
provider "azurerm" {
  features {}
}
```

---

## When to Use Which Cloud

| Scenario | Recommended Cloud | Why |
|----------|------------------|-----|
| Microsoft ecosystem (.NET, AD, O365) | Azure | Deep integration |
| Kubernetes-first | GCP (GKE) | Most mature managed K8s |
| Broadest service catalog | AWS | Most services available |
| Data analytics / ML | GCP (BigQuery, Vertex) | Best-in-class data tools |
| Enterprise with existing Microsoft licensing | Azure | Cost advantages with AHUB |
| Startup with no vendor preference | AWS | Largest community, most examples |
| Multi-cloud strategy | Terraform | One tool, all clouds |

---

## Key Takeaways

1. **Resource Groups are Azure's organizational primitive** — Unlike AWS and GCP where resource grouping is implicit (tags, labels), Azure requires every resource to belong to an explicit resource group. Deleting the group deletes everything in it.

2. **Azure VMs require more Terraform resources** — Public IP, Network Interface, and Managed Disk are separate resources in Azure. This is more verbose but offers fine-grained control over each component.

3. **Azure networking is similar to AWS** — VNets are regional (like VPCs), NSGs are similar to Security Groups (but with priority-based rules), and subnets work the same way.

4. **Managed Identities replace access keys** — Like AWS IAM Roles and GCP Service Accounts, Azure Managed Identities provide automatic credential management for VMs and services.

5. **Storage Accounts are multi-purpose** — A single Azure Storage Account provides blobs (objects), files (NFS/SMB), queues, and tables. This is different from AWS and GCP where these are separate services.

6. **The three-cloud mental model works** — VPC/VNet/VPC, EC2/Compute/VM, RDS/CloudSQL/AzureSQL, S3/GCS/Blob, IAM/IAM/RBAC. The concepts map across all three clouds; only the syntax differs.

7. **Terraform is the unifying layer** — Whether you deploy to AWS, GCP, Azure, or all three, the workflow is the same: `init`, `plan`, `apply`. The provider handles the cloud-specific API calls. This is Terraform's greatest strength.

---

## Course Checkpoint

You have now covered:
- Terraform fundamentals (state, providers, resources, modules)
- Dynamic infrastructure (count, for_each, dynamic blocks, conditionals)
- Provisioners and escape hatches
- Workspaces and environment management
- Terraform Cloud and remote operations
- AWS infrastructure (VPC, EC2, ALB, RDS, S3, IAM)
- GCP infrastructure
- Azure infrastructure

You have the knowledge to manage infrastructure across all three major cloud providers using Terraform. The next step is practice: build projects, contribute to modules, and deploy real workloads.
