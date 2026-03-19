# Provisioners and Escape Hatches

## Topic: local-exec, remote-exec, null_resource, and why you should almost always avoid them

---

## WHY THIS MATTERS

Terraform is a declarative tool. You describe the desired state, and Terraform figures out how to get there. But real infrastructure sometimes has messy edges: a database that needs a bootstrap script, a server that must register with a config management tool, or an API call that Terraform has no provider for.

Provisioners are Terraform's escape hatch for these situations. They let you run arbitrary commands — on your local machine or on a remote server — during resource creation or destruction. They are powerful. They are also dangerous.

Understanding provisioners means understanding when to use them (rarely), when to avoid them (usually), and what to use instead (almost always something better). This is the difference between a Terraform codebase that is reliable and reproducible, and one that fails unpredictably and cannot be safely re-run.

---

## The Story: The Jugaad Mechanic

In every Indian neighbourhood, there is a mechanic who can fix anything with wire, tape, and sheer ingenuity. Your car's side mirror broke? He will attach it with cable ties and it will hold for years. The AC stopped working? He will jam a wooden wedge somewhere and it blows cold again. This is **jugaad** — the art of the improvised fix.

Jugaad works. Often brilliantly. But it has a cost. Nobody else understands the fix. It cannot be replicated. If the mechanic is not available, the next person stares at the wooden wedge and has no idea what it does or why it is there.

**Provisioners in Terraform are jugaad.** They get the job done when nothing else will. But they bypass Terraform's declarative model, they do not participate in state tracking, and they cannot be un-done cleanly. Like the jugaad mechanic, they should be your last resort — not your first instinct.

The proper mechanic uses manufacturer parts, follows the manual, and leaves documentation. In Terraform, that means using **providers**, **user_data**, **cloud-init**, and **configuration management tools** instead of provisioners.

---

## Should I Use a Provisioner? Decision Tree

```mermaid
graph TD
    A["I need to run a script<br>or command as part of<br>my infrastructure"] --> B{"Is there a Terraform<br>provider or resource<br>that does this?"}

    B -->|Yes| C["Use the provider!<br>Examples: aws_s3_object,<br>aws_ssm_parameter,<br>kubernetes_manifest"]

    B -->|No| D{"Is this for initial<br>server bootstrapping?"}

    D -->|Yes| E{"Can you use<br>user_data or<br>cloud-init?"}

    E -->|Yes| F["Use user_data /<br>cloud-init<br>It runs in the<br>machine's context"]

    E -->|No| G{"Can you bake it<br>into a machine image?<br>Packer, AMI, etc."}

    G -->|Yes| H["Use Packer or<br>a custom AMI<br>Immutable infra<br>is more reliable"]

    G -->|No| I{"Can you use a<br>config management tool?<br>Ansible, Chef, Puppet"}

    I -->|Yes| J["Use the CM tool<br>Trigger it from<br>Terraform if needed"]

    I -->|No| K["OK, use a provisioner.<br>But document WHY<br>and plan to replace it."]

    style A fill:#232f3e,stroke:#ff9900,color:#fff
    style C fill:#1b660f,stroke:#232f3e,color:#fff
    style F fill:#1b660f,stroke:#232f3e,color:#fff
    style H fill:#1b660f,stroke:#232f3e,color:#fff
    style J fill:#1b660f,stroke:#232f3e,color:#fff
    style K fill:#d13212,stroke:#232f3e,color:#fff
```

---

## The Three Provisioner Types

### 1. local-exec

Runs a command **on the machine where Terraform is running** (your laptop, CI server, etc.).

```hcl
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t3.micro"

  provisioner "local-exec" {
    command = "echo 'Instance ${self.id} created at ${self.public_ip}' >> instances.log"
  }
}
```

#### local-exec Attributes

| Attribute | Description | Example |
|-----------|-------------|---------|
| `command` | (Required) The command to run | `"echo hello"` |
| `working_dir` | Directory to run the command in | `"/tmp"` |
| `interpreter` | List of interpreter arguments | `["/bin/bash", "-c"]` |
| `environment` | Map of environment variables | `{ FOO = "bar" }` |
| `when` | When to run: `create` (default) or `destroy` | `destroy` |
| `on_failure` | `fail` (default) or `continue` | `continue` |

#### Common local-exec Use Cases

```hcl
# Write an Ansible inventory file after creating instances
resource "aws_instance" "app" {
  count         = 3
  ami           = var.ami_id
  instance_type = "t3.micro"
}

resource "null_resource" "ansible_inventory" {
  triggers = {
    instance_ids = join(",", aws_instance.app[*].id)
  }

  provisioner "local-exec" {
    command = <<-EOT
      echo '[app_servers]' > inventory.ini
      %{for ip in aws_instance.app[*].private_ip~}
      echo '${ip}' >> inventory.ini
      %{endfor~}
    EOT
  }
}

# Run a database migration after RDS is ready
resource "aws_db_instance" "main" {
  # ... RDS configuration ...
}

resource "null_resource" "db_migration" {
  triggers = {
    db_endpoint = aws_db_instance.main.endpoint
  }

  provisioner "local-exec" {
    command     = "python manage.py migrate"
    working_dir = "/app"

    environment = {
      DATABASE_URL = "postgresql://${aws_db_instance.main.endpoint}/mydb"
    }
  }
}

# Call an API that has no Terraform provider
resource "null_resource" "register_service" {
  triggers = {
    instance_ip = aws_instance.web.public_ip
  }

  provisioner "local-exec" {
    command = <<-EOT
      curl -X POST https://service-registry.example.com/register \
        -H "Authorization: Bearer $TOKEN" \
        -d '{"name": "web", "ip": "${aws_instance.web.public_ip}"}'
    EOT

    environment = {
      TOKEN = var.registry_token
    }
  }
}
```

### 2. remote-exec

Runs a command **on the remote resource** via SSH or WinRM.

```hcl
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t3.micro"
  key_name      = aws_key_pair.deployer.key_name

  # Connection block is required for remote-exec
  connection {
    type        = "ssh"
    user        = "ubuntu"
    private_key = file("~/.ssh/deployer.pem")
    host        = self.public_ip
  }

  provisioner "remote-exec" {
    inline = [
      "sudo apt-get update",
      "sudo apt-get install -y nginx",
      "sudo systemctl enable nginx",
      "sudo systemctl start nginx"
    ]
  }
}
```

#### remote-exec Attributes

| Attribute | Description | Example |
|-----------|-------------|---------|
| `inline` | List of commands to execute | `["cmd1", "cmd2"]` |
| `script` | Path to a local script to upload and execute | `"./setup.sh"` |
| `scripts` | List of local scripts to upload and execute in order | `["a.sh", "b.sh"]` |

**NOTE**: You can only use ONE of `inline`, `script`, or `scripts` — not combinations.

#### Connection Block

```hcl
connection {
  type        = "ssh"           # or "winrm"
  user        = "ubuntu"        # SSH username
  private_key = file("key.pem") # SSH private key content
  host        = self.public_ip  # Target host
  port        = 22              # Default: 22 for SSH, 5985 for WinRM
  timeout     = "5m"            # Connection timeout
  bastion_host = "jump.example.com"  # Optional jump host
}
```

### 3. file Provisioner

Copies files or directories from the local machine to the remote resource.

```hcl
resource "aws_instance" "web" {
  # ... instance config ...

  connection {
    type        = "ssh"
    user        = "ubuntu"
    private_key = file("~/.ssh/deployer.pem")
    host        = self.public_ip
  }

  # Upload a single file
  provisioner "file" {
    source      = "config/nginx.conf"
    destination = "/tmp/nginx.conf"
  }

  # Upload a directory
  provisioner "file" {
    source      = "scripts/"
    destination = "/tmp/scripts"
  }

  # Upload content directly
  provisioner "file" {
    content     = templatefile("${path.module}/config.tpl", { port = 8080 })
    destination = "/tmp/config.yaml"
  }

  # Then run the uploaded scripts
  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/scripts/*.sh",
      "sudo /tmp/scripts/setup.sh"
    ]
  }
}
```

---

## null_resource and terraform_data

### null_resource (Legacy)

`null_resource` is a resource that does nothing by itself. Its only purpose is to hold provisioners and triggers.

```hcl
resource "null_resource" "example" {
  # triggers determine when this resource is "replaced"
  # (i.e., when provisioners run again)
  triggers = {
    script_hash = filemd5("${path.module}/scripts/setup.sh")
    instance_id = aws_instance.web.id
  }

  provisioner "local-exec" {
    command = "./scripts/setup.sh ${aws_instance.web.public_ip}"
  }
}
```

**Requires**: `hashicorp/null` provider.

### terraform_data (Modern — Terraform 1.4+)

`terraform_data` is the built-in replacement for `null_resource`. No extra provider needed.

```hcl
resource "terraform_data" "example" {
  # input replaces triggers
  input = {
    script_hash = filemd5("${path.module}/scripts/setup.sh")
    instance_id = aws_instance.web.id
  }

  provisioner "local-exec" {
    command = "./scripts/setup.sh ${aws_instance.web.public_ip}"
  }
}
```

### Comparison

| Feature | `null_resource` | `terraform_data` |
|---------|----------------|-------------------|
| Available since | Terraform 0.x | Terraform 1.4+ |
| Provider needed | `hashicorp/null` | None (built-in) |
| Trigger mechanism | `triggers` block | `input` argument |
| Access trigger values | No | Yes, via `output` attribute |
| Recommendation | Legacy code only | Use for new code |

---

## Provisioner Lifecycle

```mermaid
sequenceDiagram
    participant TF as Terraform
    participant R as Resource
    participant P as Provisioner

    Note over TF: terraform apply

    TF->>R: Create resource
    R-->>TF: Resource created (ID assigned)

    TF->>P: Run creation-time provisioner
    alt Provisioner succeeds
        P-->>TF: Success
        TF->>TF: Mark resource as created in state
    else Provisioner fails
        P-->>TF: Failure!
        TF->>TF: Mark resource as TAINTED
        Note over TF: Next apply will<br>DESTROY and RECREATE<br>the entire resource
    end

    Note over TF: terraform destroy

    TF->>P: Run destroy-time provisioner (if when = destroy)
    P-->>TF: Success/Failure
    TF->>R: Destroy resource
```

### What "Tainted" Means

When a provisioner fails:

1. The resource itself was created successfully (e.g., the EC2 instance is running)
2. But the provisioner did not complete
3. Terraform marks the resource as **tainted**
4. On the next `terraform apply`, Terraform will **destroy and recreate** the entire resource
5. This means: your running EC2 instance gets terminated just because a script failed

This is why provisioners are dangerous. A flaky script can cause perfectly good infrastructure to be destroyed.

---

## When Provisioners Are Acceptable

Despite the warnings, there are legitimate use cases:

### 1. One-Time Bootstrap Actions

```hcl
# Initialize a database schema on first creation
resource "aws_db_instance" "main" {
  # ... configuration ...
}

resource "terraform_data" "db_init" {
  input = aws_db_instance.main.id

  provisioner "local-exec" {
    command = "psql -h ${aws_db_instance.main.address} -f schema.sql"
    environment = {
      PGPASSWORD = var.db_password
    }
  }
}
```

### 2. Registering with External Systems

```hcl
# Register/deregister with a service that has no Terraform provider
resource "terraform_data" "service_mesh" {
  input = aws_instance.app.id

  provisioner "local-exec" {
    command = "consul-cli register ${aws_instance.app.private_ip}"
  }

  provisioner "local-exec" {
    when    = destroy
    command = "consul-cli deregister ${self.output}"
  }
}
```

### 3. Generating Local Files for Other Tools

```hcl
# Generate a kubeconfig after creating an EKS cluster
resource "terraform_data" "kubeconfig" {
  input = aws_eks_cluster.main.endpoint

  provisioner "local-exec" {
    command = "aws eks update-kubeconfig --name ${aws_eks_cluster.main.name}"
  }
}
```

---

## Better Alternatives to Provisioners

### Instead of remote-exec: Use user_data

```hcl
# BAD: remote-exec (requires SSH access, connection management)
resource "aws_instance" "web" {
  ami           = var.ami_id
  instance_type = "t3.micro"

  connection {
    type        = "ssh"
    user        = "ubuntu"
    private_key = file("~/.ssh/key.pem")
    host        = self.public_ip
  }

  provisioner "remote-exec" {
    inline = [
      "sudo apt-get update",
      "sudo apt-get install -y nginx",
    ]
  }
}

# GOOD: user_data (runs automatically, no SSH needed)
resource "aws_instance" "web" {
  ami           = var.ami_id
  instance_type = "t3.micro"

  user_data = <<-EOF
    #!/bin/bash
    apt-get update
    apt-get install -y nginx
    systemctl enable nginx
    systemctl start nginx
  EOF

  user_data_replace_on_change = true
}
```

### Instead of Provisioner Scripts: Use Packer

```hcl
# BAD: Installing software at deploy time
resource "aws_instance" "web" {
  ami = "ami-generic-ubuntu"
  # Then 5 minutes of provisioner scripts...
}

# GOOD: Bake everything into an AMI with Packer
# packer build web-server.pkr.hcl  (done separately)
resource "aws_instance" "web" {
  ami = "ami-your-custom-image"  # Already has everything installed
  # Instance is ready in seconds, not minutes
}
```

### Instead of local-exec for Files: Use Terraform Resources

```hcl
# BAD: Using local-exec to write files
resource "null_resource" "write_config" {
  provisioner "local-exec" {
    command = "echo '${jsonencode(local.config)}' > config.json"
  }
}

# GOOD: Use the local_file resource
resource "local_file" "config" {
  filename = "${path.module}/config.json"
  content  = jsonencode(local.config)
}
```

### Instead of local-exec for HTTP Calls: Use the HTTP Provider

```hcl
# BAD: Using curl in local-exec
resource "null_resource" "api_call" {
  provisioner "local-exec" {
    command = "curl -X POST https://api.example.com/register -d '{\"ip\": \"${aws_instance.web.public_ip}\"}'"
  }
}

# GOOD: Use the http provider (for reads) or restapi provider (for writes)
data "http" "api_check" {
  url = "https://api.example.com/health"

  request_headers = {
    Accept = "application/json"
  }
}
```

---

## Alternatives Comparison Table

| Need | Provisioner Approach | Better Alternative |
|------|--------------------|--------------------|
| Install software on EC2 | `remote-exec` with SSH | `user_data` / cloud-init |
| Pre-baked server image | `remote-exec` chain | Packer AMI |
| Write local files | `local-exec` with echo | `local_file` resource |
| HTTP API calls | `local-exec` with curl | `http` data source / `restapi` provider |
| Run Ansible | `local-exec` ansible-playbook | Ansible provider or separate pipeline |
| Database migrations | `local-exec` with psql | CI/CD pipeline step |
| Kubernetes manifests | `local-exec` with kubectl | `kubernetes` provider |
| DNS registration | `local-exec` with nsupdate | `aws_route53_record` (or equivalent) |

---

## Provisioner Failure Handling

### on_failure Behavior

```hcl
resource "aws_instance" "web" {
  ami           = var.ami_id
  instance_type = "t3.micro"

  # This provisioner failing will TAINT the resource
  provisioner "local-exec" {
    command    = "might-fail.sh"
    on_failure = fail  # Default behavior
  }

  # This provisioner failing will be IGNORED
  provisioner "local-exec" {
    command    = "optional-script.sh"
    on_failure = continue
  }
}
```

### Dealing with Tainted Resources

```bash
# Check if any resources are tainted
terraform plan
# Output will show: "aws_instance.web is tainted, so must be replaced"

# Option 1: Let Terraform recreate (destroys the instance!)
terraform apply

# Option 2: Remove the taint (keep the instance as-is)
terraform untaint aws_instance.web

# Option 3: Remove from state and re-import
terraform state rm aws_instance.web
terraform import aws_instance.web i-1234567890abcdef0
```

---

## Destroy-Time Provisioners: Special Considerations

```hcl
resource "aws_instance" "web" {
  ami           = var.ami_id
  instance_type = "t3.micro"

  # Deregister from load balancer before destroying
  provisioner "local-exec" {
    when    = destroy
    command = "aws elbv2 deregister-targets --target-group-arn ${self.tags.TargetGroupArn} --targets Id=${self.id}"

    # IMPORTANT: on_failure = continue is recommended for destroy provisioners
    # Otherwise, if the provisioner fails, the resource cannot be destroyed
    on_failure = continue
  }
}
```

### Destroy Provisioner Gotchas

1. **Cannot reference other resources** — By the time destroy runs, other resources may already be gone. Use `self` only.
2. **Failure blocks destruction** — If `on_failure = fail` (default) and the provisioner fails, `terraform destroy` is stuck. Always use `on_failure = continue` for destroy provisioners.
3. **Not guaranteed to run** — If someone deletes the resource outside Terraform, the destroy provisioner never executes.

---

## A Complete Practical Example

Here is a real-world-ish example that uses provisioners responsibly, with comments explaining why:

```hcl
terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# The EC2 instance uses user_data (NOT remote-exec) for bootstrapping
resource "aws_instance" "app" {
  ami           = var.ami_id
  instance_type = "t3.micro"
  subnet_id     = var.subnet_id

  user_data = templatefile("${path.module}/scripts/user_data.sh", {
    app_version = var.app_version
    db_endpoint = var.db_endpoint
  })

  tags = {
    Name = "app-server"
  }
}

# local-exec is acceptable here: generating a file for a separate Ansible run
# There is no Terraform resource that generates Ansible inventory format
resource "terraform_data" "ansible_inventory" {
  input = aws_instance.app.id

  provisioner "local-exec" {
    command     = "echo '${aws_instance.app.private_ip} ansible_user=ubuntu' > inventory.ini"
    working_dir = "${path.module}/ansible"
  }
}

# local-exec for an API call to a system with no Terraform provider
# This is documented and planned for replacement once a provider exists
resource "terraform_data" "register_monitoring" {
  input = aws_instance.app.id

  provisioner "local-exec" {
    command = <<-EOT
      curl -sf -X POST ${var.monitoring_api}/register \
        -H "Authorization: Bearer $TOKEN" \
        -d '{"host": "${aws_instance.app.private_ip}", "name": "app-server"}'
    EOT

    environment = {
      TOKEN = var.monitoring_token
    }
  }

  # Deregister on destroy
  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      curl -sf -X DELETE ${var.monitoring_api}/deregister/${self.output} || true
    EOT
    on_failure = continue
  }
}
```

---

## Quick Reference: Provisioner Syntax

### local-exec

```hcl
provisioner "local-exec" {
  command     = "echo hello"          # Required
  working_dir = "/tmp"                # Optional
  interpreter = ["/bin/bash", "-c"]   # Optional
  environment = { KEY = "value" }     # Optional
  when        = create                # create (default) or destroy
  on_failure  = fail                  # fail (default) or continue
}
```

### remote-exec

```hcl
provisioner "remote-exec" {
  # Use ONE of these three:
  inline  = ["cmd1", "cmd2"]          # List of commands
  script  = "path/to/script.sh"      # Single script
  scripts = ["a.sh", "b.sh"]         # Multiple scripts

  when       = create                 # create (default) or destroy
  on_failure = fail                   # fail (default) or continue
}
```

### file

```hcl
provisioner "file" {
  # Use ONE of these two:
  source      = "local/path"          # Local file or directory
  content     = "inline content"      # Inline content

  destination = "/remote/path"        # Required: remote path
}
```

---

## Key Takeaways

1. **Provisioners are Terraform's jugaad** — They work, but they bypass the declarative model. Scripts are not tracked in state, cannot be planned, and may not be idempotent.

2. **Use the decision tree before reaching for a provisioner** — Check if a provider, `user_data`, Packer, or a configuration management tool can do the job. In most cases, one of these is better.

3. **local-exec is the least dangerous provisioner** — It runs on your machine, does not require SSH access, and is useful for bridging Terraform with other tools. But it still has no state tracking.

4. **remote-exec is almost always replaceable** — `user_data` and cloud-init handle bootstrapping better. Packer handles image building better. Ansible handles configuration better.

5. **null_resource is legacy; use terraform_data** — Since Terraform 1.4, `terraform_data` is built-in and does everything `null_resource` does without an extra provider.

6. **Provisioner failure taints the resource** — A failing script causes the entire resource to be destroyed and recreated on the next apply. Use `on_failure = continue` when the provisioner is not critical.

7. **Always use `on_failure = continue` for destroy provisioners** — Otherwise, you cannot destroy your infrastructure if the cleanup script fails.

8. **Document every provisioner** — If you must use one, add a comment explaining why no better alternative exists. Plan to replace it when possible.

---

## What Comes Next

In the next lesson, we explore **Workspaces and Environments** — how to manage multiple copies of the same infrastructure (dev, staging, prod) with Terraform workspaces and when to use directory-based separation instead.
