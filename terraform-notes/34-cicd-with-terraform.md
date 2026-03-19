# Lesson 34: CI/CD with Terraform

## Topic
Integrating Terraform with GitHub Actions for automated infrastructure deployment — plan on pull request, apply on merge to main, secured with OIDC authentication.

---

## WHY THIS MATTERS

Running Terraform from your laptop is fine for learning but dangerous for production. There is no audit trail, no peer review of the plan, and no guarantee that the person applying has the latest code. CI/CD pipelines solve all of these problems: every change is version-controlled, every plan is reviewed, every apply is automated and logged. In the real world, organizations that manage infrastructure without CI/CD eventually suffer an outage caused by "someone ran apply with uncommitted local changes." This lesson teaches you the industry-standard approach.

---

## Story: Tata Motors Assembly Line

Tata Motors' Pune assembly line produces the Nexon SUV. Every car follows an identical, automated pipeline: chassis welding, painting, engine installation, quality inspection, and final delivery. No worker can skip a step. No car leaves the factory without passing every quality gate. If the paint inspection fails, the car loops back for rework — it does not proceed to engine installation.

A Terraform CI/CD pipeline works the same way:

1. **Code change** (the raw materials arrive) — A developer pushes Terraform changes to a branch.
2. **Automated plan** (welding and assembly) — GitHub Actions runs `terraform plan` and posts the result as a PR comment.
3. **Peer review** (quality inspection) — A teammate reviews the plan output and approves the PR.
4. **Automated apply** (final delivery) — Merging to `main` triggers `terraform apply`, and the infrastructure rolls off the assembly line.
5. **OIDC authentication** (factory access control) — No long-lived AWS keys stored in GitHub. Instead, GitHub proves its identity to AWS using short-lived tokens, just like factory workers badge in with their ID cards.

If any step fails — the plan shows errors, the reviewer rejects, the apply fails — the pipeline stops. No half-built infrastructure escapes into production.

---

## CI/CD Pipeline Architecture

```mermaid
graph TB
    subgraph "Developer"
        A[Create Branch] --> B[Write Terraform Code]
        B --> C[Push to GitHub]
        C --> D[Open Pull Request]
    end

    subgraph "GitHub Actions — PR Workflow"
        D --> E[Trigger: pull_request]
        E --> F[Checkout Code]
        F --> G[Authenticate via OIDC]
        G --> H[terraform init]
        H --> I[terraform fmt -check]
        I --> J[terraform validate]
        J --> K[terraform plan]
        K --> L[Post Plan as PR Comment]
    end

    subgraph "Review"
        L --> M{Reviewer Approves?}
        M -->|No| N[Developer Fixes]
        N --> C
        M -->|Yes| O[Merge to main]
    end

    subgraph "GitHub Actions — Apply Workflow"
        O --> P[Trigger: push to main]
        P --> Q[Checkout Code]
        Q --> R[Authenticate via OIDC]
        R --> S[terraform init]
        S --> T[terraform plan]
        T --> U[terraform apply -auto-approve]
        U --> V[Post Result to Slack/Teams]
    end

    style G fill:#f96,stroke:#333,stroke-width:2px
    style R fill:#f96,stroke:#333,stroke-width:2px
    style U fill:#6f6,stroke:#333,stroke-width:2px
```

## OIDC Authentication Flow

```mermaid
sequenceDiagram
    participant GH as GitHub Actions
    participant OIDC as GitHub OIDC Provider
    participant STS as AWS STS
    participant TF as Terraform
    participant AWS as AWS Services

    GH->>OIDC: Request OIDC token
    OIDC-->>GH: JWT token (short-lived)
    GH->>STS: AssumeRoleWithWebIdentity<br/>(JWT + Role ARN)
    STS->>STS: Validate JWT signature<br/>Check trust policy conditions
    STS-->>GH: Temporary credentials<br/>(15-60 min expiry)
    GH->>TF: Run terraform with temp creds
    TF->>AWS: Create/modify resources
    AWS-->>TF: Success
    Note over GH,AWS: No long-lived secrets stored in GitHub!
```

---

## OIDC Setup: AWS Side

Before the pipeline works, you need an IAM OIDC identity provider and role in AWS.

### Step 1: Create OIDC Identity Provider

```hcl
# oidc-setup/main.tf — Run this once to bootstrap

resource "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"

  client_id_list = ["sts.amazonaws.com"]

  # GitHub's OIDC thumbprint
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
}
```

### Step 2: Create IAM Role for GitHub Actions

```hcl
resource "aws_iam_role" "github_actions" {
  name = "github-actions-terraform"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            # Restrict to specific repo and branch
            "token.actions.githubusercontent.com:sub" = "repo:myorg/my-infra-repo:*"
          }
        }
      }
    ]
  })
}

# Attach permissions the Terraform role needs
resource "aws_iam_role_policy_attachment" "terraform_permissions" {
  role       = aws_iam_role.github_actions.name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"  # Scope down in production!
}

output "role_arn" {
  value = aws_iam_role.github_actions.arn
}
```

---

## Full GitHub Actions Workflow YAML

### Plan on Pull Request

```yaml
# .github/workflows/terraform-plan.yml

name: "Terraform Plan"

on:
  pull_request:
    branches:
      - main
    paths:
      - 'infrastructure/**'
      - '.github/workflows/terraform-*.yml'

permissions:
  id-token: write    # Required for OIDC
  contents: read     # Required to checkout code
  pull-requests: write  # Required to post PR comments

env:
  TF_VERSION: "1.7.0"
  TF_WORKING_DIR: "infrastructure"
  AWS_REGION: "ap-south-1"

jobs:
  terraform-plan:
    name: "Terraform Plan"
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: ${{ env.TF_WORKING_DIR }}

    steps:
      # 1. Checkout repository
      - name: Checkout
        uses: actions/checkout@v4

      # 2. Configure AWS credentials via OIDC
      - name: Configure AWS Credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::123456789012:role/github-actions-terraform
          aws-region: ${{ env.AWS_REGION }}

      # 3. Setup Terraform
      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: ${{ env.TF_VERSION }}
          terraform_wrapper: true  # Enables output capture

      # 4. Terraform Init
      - name: Terraform Init
        id: init
        run: terraform init -no-color

      # 5. Terraform Format Check
      - name: Terraform Format
        id: fmt
        run: terraform fmt -check -recursive -no-color
        continue-on-error: true

      # 6. Terraform Validate
      - name: Terraform Validate
        id: validate
        run: terraform validate -no-color

      # 7. Terraform Plan
      - name: Terraform Plan
        id: plan
        run: terraform plan -no-color -out=tfplan
        continue-on-error: true

      # 8. Post plan output as PR comment
      - name: Post Plan to PR
        uses: actions/github-script@v7
        if: github.event_name == 'pull_request'
        env:
          PLAN: "${{ steps.plan.outputs.stdout }}"
        with:
          github-token: ${{ secrets.GITHUB_TOKEN }}
          script: |
            const output = `### Terraform Plan Results

            | Step | Status |
            |------|--------|
            | Format | ${{ steps.fmt.outcome == 'success' && '&#x2705;' || '&#x274C;' }} |
            | Init | ${{ steps.init.outcome == 'success' && '&#x2705;' || '&#x274C;' }} |
            | Validate | ${{ steps.validate.outcome == 'success' && '&#x2705;' || '&#x274C;' }} |
            | Plan | ${{ steps.plan.outcome == 'success' && '&#x2705;' || '&#x274C;' }} |

            <details><summary>Show Plan Output</summary>

            \`\`\`terraform
            ${process.env.PLAN}
            \`\`\`

            </details>

            *Pushed by: @${{ github.actor }}, Action: \`${{ github.event_name }}\`*`;

            github.rest.issues.createComment({
              issue_number: context.issue.number,
              owner: context.repo.owner,
              repo: context.repo.repo,
              body: output
            });

      # 9. Fail if plan failed
      - name: Plan Status
        if: steps.plan.outcome == 'failure'
        run: exit 1
```

### Apply on Merge to Main

```yaml
# .github/workflows/terraform-apply.yml

name: "Terraform Apply"

on:
  push:
    branches:
      - main
    paths:
      - 'infrastructure/**'

permissions:
  id-token: write
  contents: read

env:
  TF_VERSION: "1.7.0"
  TF_WORKING_DIR: "infrastructure"
  AWS_REGION: "ap-south-1"

jobs:
  terraform-apply:
    name: "Terraform Apply"
    runs-on: ubuntu-latest
    environment: production  # Requires environment approval in GitHub Settings
    defaults:
      run:
        working-directory: ${{ env.TF_WORKING_DIR }}

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Configure AWS Credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::123456789012:role/github-actions-terraform
          aws-region: ${{ env.AWS_REGION }}

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: ${{ env.TF_VERSION }}

      - name: Terraform Init
        run: terraform init -no-color

      - name: Terraform Plan
        run: terraform plan -no-color -out=tfplan

      - name: Terraform Apply
        run: terraform apply -auto-approve -no-color tfplan

      # Optional: Notify team
      - name: Notify Slack
        if: always()
        uses: slackapi/slack-github-action@v1
        with:
          payload: |
            {
              "text": "Terraform Apply ${{ job.status }}\nRepo: ${{ github.repository }}\nCommit: ${{ github.sha }}\nActor: ${{ github.actor }}"
            }
        env:
          SLACK_WEBHOOK_URL: ${{ secrets.SLACK_WEBHOOK_URL }}
```

---

## Multi-Environment Pipeline

For organizations managing dev, staging, and production:

```yaml
# .github/workflows/terraform-multi-env.yml

name: "Terraform Multi-Environment"

on:
  push:
    branches:
      - main
      - 'release/**'
  pull_request:
    branches:
      - main

permissions:
  id-token: write
  contents: read
  pull-requests: write

jobs:
  detect-changes:
    runs-on: ubuntu-latest
    outputs:
      dev: ${{ steps.filter.outputs.dev }}
      staging: ${{ steps.filter.outputs.staging }}
      prod: ${{ steps.filter.outputs.prod }}
    steps:
      - uses: actions/checkout@v4
      - uses: dorny/paths-filter@v3
        id: filter
        with:
          filters: |
            dev:
              - 'infrastructure/environments/dev/**'
              - 'infrastructure/modules/**'
            staging:
              - 'infrastructure/environments/staging/**'
              - 'infrastructure/modules/**'
            prod:
              - 'infrastructure/environments/prod/**'
              - 'infrastructure/modules/**'

  plan-dev:
    needs: detect-changes
    if: needs.detect-changes.outputs.dev == 'true'
    uses: ./.github/workflows/terraform-reusable.yml
    with:
      environment: dev
      working-directory: infrastructure/environments/dev
    secrets: inherit

  plan-staging:
    needs: detect-changes
    if: needs.detect-changes.outputs.staging == 'true'
    uses: ./.github/workflows/terraform-reusable.yml
    with:
      environment: staging
      working-directory: infrastructure/environments/staging
    secrets: inherit

  plan-prod:
    needs: detect-changes
    if: needs.detect-changes.outputs.prod == 'true'
    uses: ./.github/workflows/terraform-reusable.yml
    with:
      environment: production
      working-directory: infrastructure/environments/prod
    secrets: inherit
```

### Reusable Workflow

```yaml
# .github/workflows/terraform-reusable.yml

name: "Terraform Reusable"

on:
  workflow_call:
    inputs:
      environment:
        required: true
        type: string
      working-directory:
        required: true
        type: string

permissions:
  id-token: write
  contents: read
  pull-requests: write

jobs:
  plan:
    name: "Plan (${{ inputs.environment }})"
    runs-on: ubuntu-latest
    if: github.event_name == 'pull_request'
    defaults:
      run:
        working-directory: ${{ inputs.working-directory }}
    steps:
      - uses: actions/checkout@v4
      - uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::123456789012:role/github-actions-${{ inputs.environment }}
          aws-region: ap-south-1
      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: "1.7.0"
      - run: terraform init -no-color
      - run: terraform plan -no-color

  apply:
    name: "Apply (${{ inputs.environment }})"
    runs-on: ubuntu-latest
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    environment: ${{ inputs.environment }}
    defaults:
      run:
        working-directory: ${{ inputs.working-directory }}
    steps:
      - uses: actions/checkout@v4
      - uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::123456789012:role/github-actions-${{ inputs.environment }}
          aws-region: ap-south-1
      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: "1.7.0"
      - run: terraform init -no-color
      - run: terraform plan -no-color -out=tfplan
      - run: terraform apply -auto-approve -no-color tfplan
```

---

## OIDC vs Static Credentials

| Aspect | Static Keys (AWS_ACCESS_KEY_ID) | OIDC (Recommended) |
|--------|-------------------------------|---------------------|
| Credential lifetime | Permanent until rotated | 15-60 minutes |
| Rotation | Manual (often forgotten) | Automatic every run |
| Secret storage | GitHub Secrets | No secrets needed |
| Blast radius if leaked | Full access until revoked | Already expired |
| Audit trail | Key ID in CloudTrail | Full OIDC subject in CloudTrail |
| Setup complexity | Low | Medium (one-time) |
| Security | Acceptable | Excellent |

---

## Pipeline Safety Features

### Branch Protection Rules

Configure in GitHub Settings > Branches > Branch protection rules:

```
Branch name pattern: main

[x] Require a pull request before merging
    [x] Require approvals: 1
    [x] Dismiss stale pull request approvals when new commits are pushed
[x] Require status checks to pass before merging
    [x] Require branches to be up to date
    Status checks: "Terraform Plan"
[x] Require conversation resolution before merging
[x] Do not allow bypassing the above settings
```

### Environment Protection Rules

Configure in GitHub Settings > Environments > production:

```
[x] Required reviewers: @infra-team
[x] Wait timer: 5 minutes (gives time to cancel)
[x] Deployment branches: main only
```

### Plan File Artifact Strategy

```yaml
# Save plan as artifact in plan job
- name: Upload Plan
  uses: actions/upload-artifact@v4
  with:
    name: tfplan
    path: infrastructure/tfplan
    retention-days: 1

# Download plan in apply job
- name: Download Plan
  uses: actions/download-artifact@v4
  with:
    name: tfplan
    path: infrastructure/
```

This ensures the apply uses the exact plan that was reviewed — no drift between plan and apply.

---

## Debugging CI/CD Pipelines

### Enable Terraform Debug Logging

```yaml
- name: Terraform Plan (Debug)
  run: terraform plan -no-color
  env:
    TF_LOG: DEBUG
    TF_LOG_PATH: terraform-debug.log

- name: Upload Debug Log
  if: failure()
  uses: actions/upload-artifact@v4
  with:
    name: terraform-debug-log
    path: infrastructure/terraform-debug.log
```

### Common Pipeline Failures

| Error | Cause | Fix |
|-------|-------|-----|
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | OIDC trust policy misconfigured | Check `sub` condition matches repo/branch |
| `Backend initialization required` | Missing `-no-color` or working directory wrong | Verify `working-directory` setting |
| `Error: No changes. Infrastructure is up-to-date` | Plan shows no changes | Normal — not an error. Consider `continue-on-error: true` |
| `Error acquiring the state lock` | Previous run didn't release lock | Wait or `terraform force-unlock` |
| `terraform: command not found` | Setup step missing | Add `hashicorp/setup-terraform` step |
| PR comment too large | Plan output exceeds GitHub API limits | Truncate output or link to full artifact |

---

## Alternative CI/CD Platforms

### GitLab CI

```yaml
# .gitlab-ci.yml
stages:
  - validate
  - plan
  - apply

plan:
  stage: plan
  image: hashicorp/terraform:1.7
  script:
    - terraform init
    - terraform plan -out=tfplan
  artifacts:
    paths:
      - tfplan
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'

apply:
  stage: apply
  image: hashicorp/terraform:1.7
  script:
    - terraform init
    - terraform apply -auto-approve tfplan
  dependencies:
    - plan
  rules:
    - if: '$CI_COMMIT_BRANCH == "main"'
  when: manual
```

### Azure DevOps

```yaml
# azure-pipelines.yml
trigger:
  branches:
    include:
      - main
  paths:
    include:
      - infrastructure/*

pool:
  vmImage: 'ubuntu-latest'

steps:
  - task: TerraformInstaller@0
    inputs:
      terraformVersion: '1.7.0'

  - task: TerraformCLI@0
    inputs:
      command: 'init'
      workingDirectory: '$(System.DefaultWorkingDirectory)/infrastructure'

  - task: TerraformCLI@0
    inputs:
      command: 'plan'
      workingDirectory: '$(System.DefaultWorkingDirectory)/infrastructure'

  - task: TerraformCLI@0
    inputs:
      command: 'apply'
      workingDirectory: '$(System.DefaultWorkingDirectory)/infrastructure'
    condition: and(succeeded(), eq(variables['Build.SourceBranch'], 'refs/heads/main'))
```

---

## Key Takeaways

1. **Never apply from laptops in production** — CI/CD pipelines provide audit trails, peer review, and consistency. Treat `terraform apply` from a laptop like deploying code by FTP — it works, but it is not professional.

2. **Plan on PR, apply on merge** — This two-phase approach ensures every infrastructure change is reviewed before it takes effect, just like Tata Motors' quality inspection before a car leaves the factory.

3. **OIDC eliminates long-lived secrets** — No more AWS access keys stored in GitHub Secrets that someone forgets to rotate. OIDC tokens expire in minutes.

4. **Use plan file artifacts** — Save the plan from the PR workflow and use it in the apply workflow. This guarantees the applied changes are exactly what was reviewed.

5. **Branch protection is mandatory** — Without it, anyone can push directly to `main` and bypass the plan-review-apply cycle.

6. **Environment protection adds a safety net** — Required reviewers and wait timers for production deployments catch last-minute mistakes.

7. **Reusable workflows reduce duplication** — For multi-environment setups, define the pipeline once and call it with different parameters.

---

*Lesson 34 Complete — You now know how to build a production-grade CI/CD pipeline for Terraform using GitHub Actions and OIDC authentication.*
