# File 04: The Core Workflow

**Topic:** init, plan, apply, destroy, fmt, validate — The Complete Terraform Workflow

**WHY THIS MATTERS:** Terraform's core workflow is the rhythm you will follow hundreds of times in your career: write configuration, initialize, plan, review, apply. Every production incident you prevent, every infrastructure change you make safely, depends on executing this workflow correctly. Understanding not just the commands but the philosophy behind each step — especially the plan-before-apply safety net — separates confident practitioners from anxious ones. This file covers every command, every flag, and every output format you need.

---

## Story: The Rangoli Process

During Diwali and other festivals, millions of Indian households create rangoli — intricate patterns made with colored powders, flower petals, or rice flour at the entrance of homes. Watch a skilled rangoli artist at work and you will see a disciplined process, not random creativity.

First, the artist **prepares the surface** — sweeping the floor clean, ensuring it is dry and smooth. This is `terraform init`. Without a clean surface and the right materials (colored powders, stencils), you cannot begin. Next, the artist **sketches the outline** — using chalk dots or a light dusting of white powder to mark where each element will go. This is `terraform plan`. No color is applied yet, but the entire design is visible. The family gathers around and reviews: "Should the lotus be bigger? Move that peacock to the left." Changes are made to the outline, not the final work.

Only after everyone agrees does the artist **fill in the colors** — carefully applying vibrant powders within the boundaries. This is `terraform apply`. The outline (plan) guides the execution, preventing mistakes. If a section does not look right, the artist can clean that specific area and redo it — not the entire rangoli. And when the festival ends, the rangoli is **washed away** — `terraform destroy` — returning the entrance to its original state, ready for the next design. The beauty of the process is that the same artist can recreate the exact same rangoli next year by following the same outline.

---

## The Core Workflow Overview

```mermaid
flowchart LR
    A["WRITE<br/>.tf files"] --> B["INIT<br/>terraform init"]
    B --> C["VALIDATE<br/>terraform validate"]
    C --> D["FORMAT<br/>terraform fmt"]
    D --> E["PLAN<br/>terraform plan"]
    E --> F{"REVIEW<br/>Is the plan correct?"}
    F -->|"Yes"| G["APPLY<br/>terraform apply"]
    F -->|"No"| A
    G --> H{"MORE CHANGES?"}
    H -->|"Yes"| A
    H -->|"No"| I{"DECOMMISSION?"}
    I -->|"Yes"| J["DESTROY<br/>terraform destroy"]
    I -->|"No"| K["DONE"]

    style A fill:#7B68EE,color:#fff
    style B fill:#4169E1,color:#fff
    style C fill:#20B2AA,color:#fff
    style D fill:#20B2AA,color:#fff
    style E fill:#FFD700,color:#000
    style G fill:#228B22,color:#fff
    style J fill:#DC143C,color:#fff
```

---

## Command 1: terraform init

The initialization command. You run this first in any Terraform project. It downloads providers, initializes the backend, and downloads modules.

### What `init` Does

1. Reads `terraform {}` block to find required providers and backend configuration
2. Downloads provider plugins from the Terraform Registry
3. Downloads modules referenced in `module {}` blocks
4. Initializes the backend (local or remote state storage)
5. Creates the `.terraform/` directory and `.terraform.lock.hcl` file

### Full Command Reference

```bash
# SYNTAX
terraform init [options]

# FLAGS
#   -backend=false         Disable backend initialization
#   -backend-config=FILE   Provide backend config from a file
#   -backend-config="KEY=VALUE"  Provide backend config as key-value
#   -reconfigure           Reconfigure backend, discard any saved configuration
#   -migrate-state         Reconfigure backend and attempt to migrate state
#   -upgrade               Upgrade modules and providers to latest matching versions
#   -get=false             Disable downloading modules
#   -input=false           Disable interactive prompts
#   -no-color              Disable color in output
#   -lockfile=readonly     Don't update the lock file
#   -plugin-dir=PATH       Directory containing pre-downloaded provider plugins
```

### Example: First Init

```bash
# SYNTAX
terraform init

# EXPECTED OUTPUT
Initializing the backend...

Initializing provider plugins...
- Finding hashicorp/aws versions matching "~> 5.0"...
- Installing hashicorp/aws v5.31.0...
- Installed hashicorp/aws v5.31.0 (signed by HashiCorp)

Terraform has created a lock file .terraform.lock.hcl to record the provider
selections it made above. Include this file in your version control repository
so that Terraform can guarantee to make the same selections by default when
you run "terraform init" in the future.

Terraform has been successfully initialized!

You may now begin working with Terraform. Try running "terraform plan" to see
any changes that are required for your infrastructure.
```

### Example: Init with Backend Config

```bash
# SYNTAX — passing backend config as flags
terraform init \
  -backend-config="bucket=my-terraform-state" \
  -backend-config="key=prod/terraform.tfstate" \
  -backend-config="region=us-east-1" \
  -backend-config="dynamodb_table=terraform-locks"

# EXPECTED OUTPUT
Initializing the backend...

Successfully configured the backend "s3"! Terraform will automatically
use this backend unless the backend configuration changes.

Initializing provider plugins...
...
Terraform has been successfully initialized!
```

### Example: Upgrading Providers

```bash
# SYNTAX
terraform init -upgrade

# EXPECTED OUTPUT
Initializing the backend...

Initializing provider plugins...
- Finding hashicorp/aws versions matching "~> 5.0"...
- Installing hashicorp/aws v5.35.0...
- Installed hashicorp/aws v5.35.0 (signed by HashiCorp)

Terraform has made some changes to the provider dependency selections recorded
in the .terraform.lock.hcl file. Review those changes and commit them to your
version control system if they represent changes you intended to make.

Terraform has been successfully initialized!
```

### When to Re-Run Init

| Scenario | Command |
|----------|---------|
| First time in a project | `terraform init` |
| Added a new provider | `terraform init` |
| Changed backend configuration | `terraform init -reconfigure` |
| Want latest provider version | `terraform init -upgrade` |
| Added a new module | `terraform init` |
| Cloned repo on new machine | `terraform init` |
| Switching state backend | `terraform init -migrate-state` |

---

## Command 2: terraform validate

Checks your configuration for syntax errors and internal consistency — without accessing any remote services.

### Full Command Reference

```bash
# SYNTAX
terraform validate [options]

# FLAGS
#   -json        Output validation result in JSON format
#   -no-color    Disable color output

# PREREQUISITE: Must run terraform init first (needs provider schemas)
```

### Example: Valid Configuration

```bash
# SYNTAX
terraform validate

# EXPECTED OUTPUT
Success! The configuration is valid.
```

### Example: Invalid Configuration

```bash
# SYNTAX
terraform validate

# EXPECTED OUTPUT (missing required argument)
╷
│ Error: Missing required argument
│
│   on main.tf line 1, in resource "aws_instance" "web":
│    1: resource "aws_instance" "web" {
│
│ The argument "ami" is required, but no definition was found.
╵
```

```bash
# EXPECTED OUTPUT (invalid reference)
╷
│ Error: Reference to undeclared resource
│
│   on main.tf line 5, in resource "aws_eip" "web_ip":
│    5:   instance = aws_instance.webserver.id
│
│ A managed resource "aws_instance" "webserver" has not been declared in the
│ root module.
╵
```

### Example: JSON Output

```bash
# SYNTAX
terraform validate -json

# EXPECTED OUTPUT
{
  "valid": false,
  "error_count": 1,
  "warning_count": 0,
  "diagnostics": [
    {
      "severity": "error",
      "summary": "Missing required argument",
      "detail": "The argument \"ami\" is required, but no definition was found.",
      "range": {
        "filename": "main.tf",
        "start": { "line": 1, "column": 1 },
        "end": { "line": 1, "column": 34 }
      }
    }
  ]
}
```

### What Validate Checks vs What It Does NOT Check

| Checks | Does NOT Check |
|--------|---------------|
| HCL syntax correctness | Whether an AMI ID actually exists |
| Required arguments present | Whether you have valid AWS credentials |
| Variable type constraints | Whether a CIDR block conflicts with existing resources |
| Internal references valid | Whether an instance type is available in your region |
| Expression type compatibility | Whether you have sufficient quota |

---

## Command 3: terraform fmt

Automatically formats your HCL files to a consistent style. Terraform's canonical format uses 2-space indentation, aligned equals signs within blocks, and consistent spacing.

### Full Command Reference

```bash
# SYNTAX
terraform fmt [options] [target...]

# FLAGS
#   -check       Don't format — just check if files are formatted
#                Exit code 0 = all formatted, 3 = some not formatted
#   -diff        Show diff of formatting changes
#   -recursive   Also format files in subdirectories
#   -write=false Don't write changes (just show what would change)
#   -list=false  Don't list files that were changed
#   -no-color    Disable color output
```

### Example: Format All Files

```bash
# SYNTAX
terraform fmt

# EXPECTED OUTPUT (lists files that were reformatted)
main.tf
variables.tf
```

### Example: Check Formatting in CI/CD

```bash
# SYNTAX
terraform fmt -check -recursive

# EXPECTED OUTPUT (if all files are formatted)
# (no output, exit code 0)

# EXPECTED OUTPUT (if files need formatting)
main.tf
modules/vpc/main.tf
# (exit code 3)
```

### Example: Show Diff Without Writing

```bash
# SYNTAX
terraform fmt -diff -write=false

# EXPECTED OUTPUT
--- main.tf
+++ main.tf
@@ -1,4 +1,4 @@
 resource "aws_instance" "web" {
-  ami = "ami-0c55b159cbfafe1f0"
-  instance_type     = "t2.micro"
+  ami           = "ami-0c55b159cbfafe1f0"
+  instance_type = "t2.micro"
 }
```

### Before and After `fmt`

```hcl
# BEFORE fmt — messy formatting
resource "aws_instance" "web" {
ami = "ami-0c55b159cbfafe1f0"
    instance_type     = "t2.micro"
  monitoring = true
      tags = {
    Name = "web"
  Environment    = "prod"
  }
}
```

```hcl
# AFTER fmt — clean, consistent formatting
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"
  monitoring    = true
  tags = {
    Name        = "web"
    Environment = "prod"
  }
}
```

---

## Command 4: terraform plan

The most important safety command. It compares your configuration to the current state and shows exactly what changes will be made — without making them.

### Full Command Reference

```bash
# SYNTAX
terraform plan [options]

# FLAGS
#   -out=PLAN_FILE         Save the plan to a binary file
#   -var 'key=value'       Set a variable
#   -var-file=FILE         Load variables from a file
#   -target=RESOURCE       Plan only specific resource(s)
#   -refresh=false         Skip refreshing state from real infrastructure
#   -refresh-only          Only refresh state, don't plan changes
#   -replace=RESOURCE      Force replacement of a specific resource
#   -destroy               Create a plan for destroying all resources
#   -detailed-exitcode     Exit code: 0=no changes, 1=error, 2=changes present
#   -input=false           Disable interactive input
#   -no-color              Disable color output
#   -parallelism=N         Limit concurrent operations (default 10)
#   -compact-warnings      Show warnings in compact form
#   -generate-config-out=FILE  Generate config for import blocks
```

### Understanding Plan Output Symbols

| Symbol | Meaning | Description |
|--------|---------|-------------|
| `+` | **create** | Resource will be created |
| `-` | **destroy** | Resource will be destroyed |
| `~` | **update in-place** | Resource will be modified without recreation |
| `-/+` | **replace** | Resource must be destroyed and recreated |
| `<=` | **read** | Data source will be read |

### Example: Plan with Creates

```bash
# SYNTAX
terraform plan

# EXPECTED OUTPUT
aws_vpc.main: Refreshing state... [id=vpc-0123456789]

Terraform used the selected providers to generate the following execution
plan. Resource actions are indicated with the following symbols:
  + create

Terraform will perform the following actions:

  # aws_instance.web will be created
  + resource "aws_instance" "web" {
      + ami                                  = "ami-0c55b159cbfafe1f0"
      + arn                                  = (known after apply)
      + associate_public_ip_address          = (known after apply)
      + availability_zone                    = (known after apply)
      + cpu_core_count                       = (known after apply)
      + cpu_threads_per_core                 = (known after apply)
      + disable_api_stop                     = (known after apply)
      + disable_api_termination              = (known after apply)
      + ebs_optimized                        = (known after apply)
      + get_password_data                    = false
      + host_id                              = (known after apply)
      + host_resource_group_arn              = (known after apply)
      + id                                   = (known after apply)
      + instance_initiated_shutdown_behavior = (known after apply)
      + instance_state                       = (known after apply)
      + instance_type                        = "t2.micro"
      + ipv6_address_count                   = (known after apply)
      + ipv6_addresses                       = (known after apply)
      + key_name                             = (known after apply)
      + monitoring                           = false
      + primary_network_interface_id         = (known after apply)
      + private_dns                          = (known after apply)
      + private_ip                           = (known after apply)
      + public_dns                           = (known after apply)
      + public_ip                            = (known after apply)
      + secondary_private_ips                = (known after apply)
      + security_groups                      = (known after apply)
      + subnet_id                            = "subnet-0123456789"
      + tags                                 = {
          + "Name" = "web-server"
        }
      + tags_all                             = {
          + "Name" = "web-server"
        }
      + tenancy                              = (known after apply)
      + vpc_security_group_ids               = (known after apply)
    }

Plan: 1 to add, 0 to change, 0 to destroy.

Changes to Outputs:
  + instance_ip = (known after apply)
```

### Example: Plan with Updates and Replacements

```bash
# EXPECTED OUTPUT — mixed changes
Terraform will perform the following actions:

  # aws_instance.web will be updated in-place
  ~ resource "aws_instance" "web" {
        id            = "i-0abc123def456789"
      ~ instance_type = "t2.micro" -> "t2.small"
        tags          = {
            "Name" = "web-server"
        }
        # (7 unchanged attributes hidden)
    }

  # aws_instance.api must be replaced
  -/+ resource "aws_instance" "api" {
      ~ ami           = "ami-OLD" -> "ami-NEW"   # forces replacement
      ~ id            = "i-0def456" -> (known after apply)
        instance_type = "t2.micro"
        # (5 unchanged attributes hidden)
    }

Plan: 1 to add, 1 to change, 1 to destroy.
```

### Example: Save Plan to File

```bash
# SYNTAX — save plan
terraform plan -out=tfplan

# EXPECTED OUTPUT
...
Plan: 1 to add, 0 to change, 0 to destroy.

Saved the plan to: tfplan

To perform exactly these actions, run the following command to apply:
    terraform apply "tfplan"
```

```bash
# SYNTAX — view saved plan
terraform show tfplan

# EXPECTED OUTPUT
# (shows the same plan output as above)
```

### Example: Plan with Detailed Exit Code (for CI/CD)

```bash
# SYNTAX
terraform plan -detailed-exitcode

# Exit code 0: No changes needed
# Exit code 1: Error occurred
# Exit code 2: Changes are needed

# In a CI script:
terraform plan -detailed-exitcode
EXIT_CODE=$?
if [ $EXIT_CODE -eq 2 ]; then
  echo "Changes detected — review required"
elif [ $EXIT_CODE -eq 0 ]; then
  echo "No changes needed"
else
  echo "Error in plan"
  exit 1
fi
```

---

## Command 5: terraform apply

Executes the planned changes. By default, it runs a plan first and asks for confirmation.

### Full Command Reference

```bash
# SYNTAX
terraform apply [options] [PLAN_FILE]

# FLAGS
#   -auto-approve          Skip interactive approval
#   -var 'key=value'       Set a variable
#   -var-file=FILE         Load variables from a file
#   -target=RESOURCE       Apply only specific resource(s)
#   -replace=RESOURCE      Force replacement of a specific resource
#   -refresh=false         Skip refreshing state
#   -input=false           Disable interactive input
#   -no-color              Disable color output
#   -parallelism=N         Limit concurrent operations (default 10)
#   -compact-warnings      Show warnings in compact form
#   PLAN_FILE              Apply a saved plan file (no flags allowed with this)
```

### Example: Apply with Confirmation

```bash
# SYNTAX
terraform apply

# EXPECTED OUTPUT
Terraform will perform the following actions:

  # aws_instance.web will be created
  + resource "aws_instance" "web" {
      + ami           = "ami-0c55b159cbfafe1f0"
      + instance_type = "t2.micro"
      ...
    }

Plan: 1 to add, 0 to change, 0 to destroy.

Do you want to perform these actions?
  Terraform will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value: yes

aws_instance.web: Creating...
aws_instance.web: Still creating... [10s elapsed]
aws_instance.web: Still creating... [20s elapsed]
aws_instance.web: Creation complete after 32s [id=i-0abc123def456789]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.

Outputs:

instance_ip = "54.123.45.67"
```

### Example: Apply a Saved Plan

```bash
# SYNTAX — two-step workflow (recommended for CI/CD)
terraform plan -out=tfplan
terraform apply tfplan

# EXPECTED OUTPUT
aws_instance.web: Creating...
aws_instance.web: Creation complete after 32s [id=i-0abc123def456789]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

### Example: Auto-Approve (Use with Caution)

```bash
# SYNTAX — skip confirmation prompt
terraform apply -auto-approve

# EXPECTED OUTPUT
aws_instance.web: Creating...
aws_instance.web: Creation complete after 32s [id=i-0abc123def456789]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

### Example: Target a Specific Resource

```bash
# SYNTAX — only apply changes to a specific resource
terraform apply -target=aws_instance.web

# EXPECTED OUTPUT
# Warning: Resource targeting is in effect
...
Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

---

## Command 6: terraform destroy

Destroys all resources managed by the current configuration. This is the reverse of apply.

### Full Command Reference

```bash
# SYNTAX
terraform destroy [options]

# FLAGS
#   -auto-approve          Skip interactive approval
#   -var 'key=value'       Set a variable
#   -var-file=FILE         Load variables from a file
#   -target=RESOURCE       Destroy only specific resource(s)
#   -input=false           Disable interactive input
#   -no-color              Disable color output
#   -parallelism=N         Limit concurrent operations (default 10)
```

### Example: Destroy with Confirmation

```bash
# SYNTAX
terraform destroy

# EXPECTED OUTPUT
aws_instance.web: Refreshing state... [id=i-0abc123def456789]
aws_subnet.public: Refreshing state... [id=subnet-0123456789]
aws_vpc.main: Refreshing state... [id=vpc-0123456789]

Terraform used the selected providers to generate the following execution plan.
Resource actions are indicated with the following symbols:
  - destroy

Terraform will perform the following actions:

  # aws_instance.web will be destroyed
  - resource "aws_instance" "web" {
      - ami           = "ami-0c55b159cbfafe1f0" -> null
      - id            = "i-0abc123def456789" -> null
      - instance_type = "t2.micro" -> null
      ...
    }

  # aws_subnet.public will be destroyed
  - resource "aws_subnet" "public" { ... }

  # aws_vpc.main will be destroyed
  - resource "aws_vpc" "main" { ... }

Plan: 0 to add, 0 to change, 3 to destroy.

Do you really want to destroy all resources?
  Terraform will destroy all your managed infrastructure, as shown above.
  There is no undo. Only 'yes' will be accepted to confirm.

  Enter a value: yes

aws_instance.web: Destroying... [id=i-0abc123def456789]
aws_instance.web: Destruction complete after 45s
aws_subnet.public: Destroying... [id=subnet-0123456789]
aws_subnet.public: Destruction complete after 2s
aws_vpc.main: Destroying... [id=vpc-0123456789]
aws_vpc.main: Destruction complete after 1s

Destroy complete! Resources: 3 destroyed.
```

### Destroy vs Plan -destroy

```bash
# You can preview a destroy without executing it:
# SYNTAX
terraform plan -destroy

# EXPECTED OUTPUT
Plan: 0 to add, 0 to change, 3 to destroy.
# (Does NOT destroy anything — just shows what would happen)
```

---

## Additional Workflow Commands

### terraform show

```bash
# SYNTAX — show current state
terraform show

# FLAGS
#   -json        Output in JSON format
#   -no-color    Disable color

# EXPECTED OUTPUT
# aws_instance.web:
resource "aws_instance" "web" {
    ami                          = "ami-0c55b159cbfafe1f0"
    id                           = "i-0abc123def456789"
    instance_type                = "t2.micro"
    public_ip                    = "54.123.45.67"
    ...
}
```

### terraform output

```bash
# SYNTAX — show all outputs
terraform output

# FLAGS
#   -json        Output in JSON format
#   -raw         Output raw value (no quotes for strings)
#   [NAME]       Show a specific output

# EXPECTED OUTPUT
instance_ip = "54.123.45.67"
vpc_id = "vpc-0123456789"
```

```bash
# SYNTAX — get a specific output (useful in scripts)
terraform output -raw instance_ip

# EXPECTED OUTPUT
54.123.45.67
```

### terraform refresh (Deprecated in favor of -refresh-only)

```bash
# SYNTAX — reconcile state with real infrastructure
terraform apply -refresh-only

# FLAGS
#   -auto-approve    Skip confirmation

# EXPECTED OUTPUT
aws_instance.web: Refreshing state... [id=i-0abc123def456789]

No changes. Your infrastructure matches the configuration.

Apply complete! Resources: 0 added, 0 changed, 0 destroyed.
```

### terraform import

```bash
# SYNTAX — import existing infrastructure into state
terraform import aws_instance.web i-0abc123def456789

# EXPECTED OUTPUT
aws_instance.web: Importing from ID "i-0abc123def456789"...
aws_instance.web: Import prepared!
  Prepared aws_instance for import
aws_instance.web: Refreshing state... [id=i-0abc123def456789]

Import successful!

The resources that were imported are shown above. These resources are now in
your Terraform state and will henceforth be managed by Terraform.
```

---

## The Recommended Team Workflow

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant Git as Git Repository
    participant CI as CI/CD Pipeline
    participant TF as Terraform Cloud/CLI
    participant Cloud as Cloud Provider

    Dev->>Dev: terraform fmt<br/>terraform validate
    Dev->>Git: git push (branch)
    Dev->>Git: Open Pull Request
    Git->>CI: Trigger CI Pipeline
    CI->>TF: terraform init
    CI->>TF: terraform plan
    TF-->>CI: Plan output
    CI-->>Git: Post plan as PR comment
    Git->>Dev: Team reviews plan
    Dev->>Git: Merge PR
    Git->>CI: Trigger CD Pipeline
    CI->>TF: terraform apply -auto-approve
    TF->>Cloud: Create/Update resources
    Cloud-->>TF: Resource IDs
    TF-->>CI: Apply complete
    CI-->>Dev: Notification: Deploy successful
```

---

## Command Quick Reference Table

| Command | Purpose | Safe? | Modifies Infra? |
|---------|---------|-------|-----------------|
| `terraform init` | Download providers, init backend | Yes | No |
| `terraform fmt` | Format HCL files | Yes | No |
| `terraform validate` | Check syntax | Yes | No |
| `terraform plan` | Preview changes | Yes | No |
| `terraform apply` | Execute changes | Review first | **Yes** |
| `terraform destroy` | Delete everything | Review first | **Yes** |
| `terraform show` | Display state/plan | Yes | No |
| `terraform output` | Show output values | Yes | No |
| `terraform state list` | List state resources | Yes | No |
| `terraform state show` | Show resource detail | Yes | No |
| `terraform console` | Interactive expression testing | Yes | No |
| `terraform graph` | Generate dependency graph | Yes | No |
| `terraform import` | Import existing resource | Careful | State only |
| `terraform taint` | Mark for recreation (deprecated) | Careful | Next apply |

---

## Key Takeaways

1. The core Terraform workflow is: write code, `init`, `validate`, `fmt`, `plan`, review, `apply` — and this cycle repeats for every change.
2. `terraform init` must be run first in any project and re-run whenever you add providers, change backends, or add modules.
3. `terraform validate` checks syntax and internal consistency without contacting any cloud provider — run it early and often.
4. `terraform fmt` enforces consistent HCL formatting and should be run before every commit; use `-check` in CI/CD pipelines.
5. `terraform plan` is your safety net — it shows exactly what will be created, modified, or destroyed before any action is taken. Never skip reviewing the plan.
6. `terraform apply` executes the plan; use `-auto-approve` only in automated pipelines after a plan has been reviewed, never in interactive sessions on production.
7. Save plans to files with `terraform plan -out=tfplan` for a two-step workflow that guarantees the exact reviewed plan is what gets applied.
8. `terraform destroy` removes all managed resources — always run `plan -destroy` first to preview, and never auto-approve destroy on production.
9. Use `-target` sparingly for applying changes to specific resources — it can lead to state inconsistencies if overused.
10. The recommended team workflow is: local fmt/validate, push to Git, CI runs plan, team reviews plan in PR, merge triggers apply — treating infrastructure changes with the same rigor as code changes.
