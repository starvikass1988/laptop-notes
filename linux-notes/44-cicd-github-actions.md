# Lesson 44: CI/CD with GitHub Actions

## Topic
Understanding CI/CD principles, writing GitHub Actions workflow YAML files, configuring triggers, setting up SSH-based deployment to a VPS, and building a complete build-test-deploy pipeline.

---

## WHY THIS MATTERS

In the last lesson, you deployed an Express API manually: SSH into the server, git pull, npm install, pm2 restart. That works for a solo project. But what happens when your team has five developers pushing code every day? What if someone pushes broken code to production? What if you forget the npm install step?

CI/CD (Continuous Integration / Continuous Deployment) automates the entire process. Every push triggers a pipeline that builds your code, runs tests, and — if everything passes — deploys automatically. No human intervention. No forgotten steps. No "oops I deployed without running tests."

GitHub Actions is the most accessible CI/CD tool for modern developers. It is free for public repos, integrated directly into GitHub, and requires nothing more than a YAML file in your repository.

---

## Story: The Automated Printing Press

In the 1800s, newspapers were produced manually. A journalist wrote an article. An editor reviewed it. A typesetter arranged metal letters by hand. A printer operated the press. A distributor loaded trucks. Every step required a human, and every human could make a mistake — typos in the typesetting, wrong page order, missed deadline.

Then came automation. The journalist types the article into a computer. The system automatically checks spelling and grammar (CI — Continuous Integration). If it passes, the layout engine arranges it on the page (build). An editor approves with one click (merge to main). The printing press starts automatically (CD — Continuous Deployment). Trucks are loaded based on subscriber lists (deploy to production).

Nobody manually carries metal letters anymore. The entire pipeline from writing to delivery is automated, with quality checks at every stage.

Your GitHub Actions workflow is that automated printing press. Push code, and everything happens automatically — testing, building, deploying. The only human decisions are writing the code and approving the merge.

---

## CI/CD Pipeline Architecture

```mermaid
graph LR
    A[Developer] -->|git push| B[GitHub]
    B -->|trigger| C[GitHub Actions]
    C --> D[Build]
    D --> E[Test]
    E -->|pass| F[Deploy via SSH]
    E -->|fail| G[Notify Developer]
    F --> H[VPS: Pull & Restart]

    style A fill:#e8f5e9
    style B fill:#fce4ec
    style C fill:#fff3e0
    style D fill:#e3f2fd
    style E fill:#e3f2fd
    style F fill:#e8f5e9
    style G fill:#ffebee
    style H fill:#f3e5f5
```

## Detailed Pipeline Flow

```mermaid
graph TD
    A[Push to main branch] --> B{GitHub Actions Triggered}
    B --> C[Checkout Code]
    C --> D[Setup Node.js]
    D --> E[Install Dependencies]
    E --> F[Run Linter]
    F -->|fail| Z[Pipeline Failed - Notify]
    F -->|pass| G[Run Unit Tests]
    G -->|fail| Z
    G -->|pass| H[Run Integration Tests]
    H -->|fail| Z
    H -->|pass| I[Build Application]
    I --> J[SSH into VPS]
    J --> K[Pull Latest Code]
    K --> L[Install Production Deps]
    L --> M[Run Migrations]
    M --> N[Restart PM2]
    N --> O[Health Check]
    O -->|fail| P[Rollback]
    O -->|pass| Q[Deployment Successful]

    style A fill:#e8f5e9
    style Q fill:#e8f5e9
    style Z fill:#ffebee
    style P fill:#ffebee
```

---

## Understanding CI/CD

### Continuous Integration (CI)
Every time code is pushed, automatically:
- Build the project
- Run linters (code quality)
- Run tests (correctness)
- Report results

**Goal:** Catch bugs early, before they reach production.

### Continuous Deployment (CD)
After CI passes, automatically:
- Deploy to staging or production
- Run health checks
- Roll back if something goes wrong

**Goal:** Ship working code to users quickly and safely.

### Continuous Delivery vs Continuous Deployment

| Term | Description |
|------|-------------|
| Continuous Delivery | CI passes, then waits for manual approval to deploy |
| Continuous Deployment | CI passes, then deploys automatically — no human gate |

---

## GitHub Actions Fundamentals

### Key Concepts

| Concept | Description |
|---------|-------------|
| **Workflow** | A YAML file in `.github/workflows/` that defines your pipeline |
| **Event/Trigger** | What starts the workflow (push, pull_request, schedule, etc.) |
| **Job** | A set of steps that run on the same runner |
| **Step** | A single task within a job (run a command, use an action) |
| **Action** | A reusable unit of code (e.g., `actions/checkout@v4`) |
| **Runner** | The virtual machine that executes jobs (ubuntu-latest) |
| **Secret** | Encrypted variable stored in GitHub (for passwords, SSH keys) |

### Workflow File Location
```
your-repo/
  ├── .github/
  │   └── workflows/
  │       ├── ci.yml           # Runs tests on every push
  │       ├── deploy.yml       # Deploys on push to main
  │       └── scheduled.yml    # Runs on a cron schedule
  ├── src/
  ├── package.json
  └── ...
```

---

## Command Reference

### Basic Workflow — CI Only

#### SYNTAX — `.github/workflows/ci.yml`
```yaml
name: CI Pipeline

# Triggers
on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]

# Jobs
jobs:
  test:
    runs-on: ubuntu-latest

    steps:
      # Step 1: Checkout code
      - name: Checkout repository
        uses: actions/checkout@v4

      # Step 2: Setup Node.js
      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: '20'
          cache: 'npm'

      # Step 3: Install dependencies
      - name: Install dependencies
        run: npm ci

      # Step 4: Run linter
      - name: Run linter
        run: npm run lint

      # Step 5: Run tests
      - name: Run tests
        run: npm test

      # Step 6: Run build (verify it compiles)
      - name: Build
        run: npm run build --if-present
```

---

### Trigger Types

#### SYNTAX
```yaml
on:
  # Push to specific branches
  push:
    branches: [main, develop]
    paths:
      - 'src/**'           # Only trigger if src/ files change
      - '!docs/**'          # Ignore docs changes

  # Pull requests
  pull_request:
    branches: [main]
    types: [opened, synchronize, reopened]

  # Manual trigger (from GitHub UI)
  workflow_dispatch:
    inputs:
      environment:
        description: 'Deploy environment'
        required: true
        default: 'staging'
        type: choice
        options:
          - staging
          - production

  # Scheduled (cron)
  schedule:
    - cron: '0 2 * * 1'    # Every Monday at 2 AM UTC

  # After another workflow completes
  workflow_run:
    workflows: ["CI Pipeline"]
    types: [completed]

  # On release
  release:
    types: [published]
```

---

### Full CI/CD Pipeline with SSH Deploy

#### SYNTAX — `.github/workflows/deploy.yml`
```yaml
name: Deploy to Production

on:
  push:
    branches: [main]

jobs:
  # Job 1: Build and Test
  build-and-test:
    runs-on: ubuntu-latest

    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: '20'
          cache: 'npm'

      - name: Install dependencies
        run: npm ci

      - name: Run linter
        run: npm run lint

      - name: Run tests
        run: npm test
        env:
          CI: true

      - name: Build
        run: npm run build --if-present

  # Job 2: Deploy (only runs if build-and-test passes)
  deploy:
    runs-on: ubuntu-latest
    needs: build-and-test    # Wait for Job 1

    steps:
      - name: Deploy via SSH
        uses: appleboy/ssh-action@v1
        with:
          host: ${{ secrets.VPS_HOST }}
          username: ${{ secrets.VPS_USER }}
          key: ${{ secrets.VPS_SSH_KEY }}
          port: ${{ secrets.VPS_PORT }}
          script: |
            cd /var/www/express-api
            git pull origin main
            npm ci --production
            pm2 reload express-api
            echo "Deployment complete!"

      - name: Health check
        run: |
          sleep 10
          curl -f https://${{ secrets.VPS_HOST }}/api/health || exit 1
```

---

### Setting Up GitHub Secrets

Secrets are encrypted environment variables stored in your GitHub repository settings.

#### Required Secrets for SSH Deploy

| Secret Name | Value | Example |
|-------------|-------|---------|
| `VPS_HOST` | Your server IP or domain | `203.0.113.50` |
| `VPS_USER` | SSH username | `deploy` |
| `VPS_SSH_KEY` | Private SSH key (entire file) | `-----BEGIN OPENSSH PRIVATE KEY-----...` |
| `VPS_PORT` | SSH port | `22` |

#### How to Add Secrets
1. Go to your GitHub repo → Settings → Secrets and variables → Actions
2. Click "New repository secret"
3. Enter name and value
4. Secrets are masked in logs — they never appear in output

#### Generating a Deploy Key
```bash
# On your local machine
ssh-keygen -t ed25519 -C "github-actions-deploy" -f ~/.ssh/github_deploy_key

# Copy the public key to VPS
ssh-copy-id -i ~/.ssh/github_deploy_key.pub deploy@your-vps-ip

# Copy the private key contents — paste this as VPS_SSH_KEY secret
cat ~/.ssh/github_deploy_key
```

---

### Environment Variables in Workflows

```yaml
# Global environment variables
env:
  NODE_ENV: production
  CI: true

jobs:
  build:
    runs-on: ubuntu-latest

    # Job-level environment variables
    env:
      DATABASE_URL: ${{ secrets.DATABASE_URL }}

    steps:
      - name: Step with env var
        # Step-level environment variables
        env:
          API_KEY: ${{ secrets.API_KEY }}
        run: |
          echo "Node env: $NODE_ENV"
          echo "Running tests..."
          npm test
```

---

### Matrix Strategy — Test Across Versions

```yaml
jobs:
  test:
    runs-on: ubuntu-latest
    strategy:
      matrix:
        node-version: [18, 20, 22]

    steps:
      - uses: actions/checkout@v4

      - name: Setup Node.js ${{ matrix.node-version }}
        uses: actions/setup-node@v4
        with:
          node-version: ${{ matrix.node-version }}

      - run: npm ci
      - run: npm test
```

This runs three parallel jobs — one for each Node.js version.

---

### Caching Dependencies

```yaml
      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: '20'
          cache: 'npm'    # Caches node_modules based on package-lock.json
```

With caching, subsequent runs skip `npm ci` if `package-lock.json` has not changed. This can save 30-60 seconds per run.

---

### Conditional Steps

```yaml
      - name: Deploy to staging
        if: github.ref == 'refs/heads/develop'
        run: echo "Deploying to staging..."

      - name: Deploy to production
        if: github.ref == 'refs/heads/main'
        run: echo "Deploying to production..."

      - name: Comment on PR
        if: github.event_name == 'pull_request'
        run: echo "This is a PR build"

      - name: Only on failure
        if: failure()
        run: echo "Something went wrong!"
```

---

### Notifications on Failure

```yaml
      - name: Notify on failure
        if: failure()
        uses: slackapi/slack-github-action@v1
        with:
          payload: |
            {
              "text": "Deployment FAILED for ${{ github.repository }}!\nCommit: ${{ github.sha }}\nAuthor: ${{ github.actor }}"
            }
        env:
          SLACK_WEBHOOK_URL: ${{ secrets.SLACK_WEBHOOK }}
```

---

### Advanced: Deploy with Rollback

```yaml
      - name: Deploy with rollback
        uses: appleboy/ssh-action@v1
        with:
          host: ${{ secrets.VPS_HOST }}
          username: ${{ secrets.VPS_USER }}
          key: ${{ secrets.VPS_SSH_KEY }}
          script: |
            set -e
            cd /var/www/express-api

            # Save current commit for rollback
            PREV_COMMIT=$(git rev-parse HEAD)

            # Pull and deploy
            git pull origin main
            npm ci --production
            pm2 reload express-api

            # Health check
            sleep 5
            if ! curl -sf http://localhost:3000/api/health > /dev/null; then
              echo "Health check failed! Rolling back..."
              git checkout $PREV_COMMIT
              npm ci --production
              pm2 reload express-api
              echo "Rolled back to $PREV_COMMIT"
              exit 1
            fi

            echo "Deploy successful!"
```

---

### Workflow Status Badge

Add this to your README.md to show pipeline status:

```markdown
![CI/CD](https://github.com/username/repo/actions/workflows/deploy.yml/badge.svg)
```

---

### Viewing Workflow Runs

```bash
# Using GitHub CLI (gh)
gh run list
gh run view <run-id>
gh run watch <run-id>    # Live output
gh run rerun <run-id>    # Re-run a failed workflow
```

---

### Common Workflow Patterns

#### Lint + Test on PR, Deploy on Merge
```yaml
name: CI/CD

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

jobs:
  ci:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: '20'
          cache: 'npm'
      - run: npm ci
      - run: npm run lint
      - run: npm test

  deploy:
    runs-on: ubuntu-latest
    needs: ci
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    steps:
      - name: Deploy
        uses: appleboy/ssh-action@v1
        with:
          host: ${{ secrets.VPS_HOST }}
          username: ${{ secrets.VPS_USER }}
          key: ${{ secrets.VPS_SSH_KEY }}
          script: |
            cd /var/www/express-api
            git pull origin main
            npm ci --production
            pm2 reload express-api
```

---

### Debugging Workflows

```yaml
      # Add verbose logging
      - name: Debug info
        run: |
          echo "Event: ${{ github.event_name }}"
          echo "Ref: ${{ github.ref }}"
          echo "SHA: ${{ github.sha }}"
          echo "Actor: ${{ github.actor }}"
          echo "Repository: ${{ github.repository }}"
          echo "Runner OS: ${{ runner.os }}"

      # Enable debug logging for actions
      # Set secret: ACTIONS_STEP_DEBUG = true
```

---

## GitHub Actions vs Other CI/CD Tools

| Feature | GitHub Actions | Jenkins | GitLab CI | CircleCI |
|---------|---------------|---------|-----------|----------|
| Hosting | GitHub-hosted or self-hosted | Self-hosted | GitLab-hosted or self-hosted | Cloud |
| Config | YAML in repo | Jenkinsfile or UI | .gitlab-ci.yml | .circleci/config.yml |
| Free tier | 2000 min/month (public: unlimited) | Free (self-hosted) | 400 min/month | 6000 min/month |
| Setup | Zero — works with GitHub | Install & configure Jenkins server | Zero — works with GitLab | Connect account |
| Marketplace | 20,000+ reusable actions | 1800+ plugins | Templates | Orbs |

---

## Key Takeaways

1. **CI/CD automates the path from code to production** — no more manual SSH-and-deploy. Push to main, and the pipeline handles the rest.

2. **GitHub Actions workflows live in `.github/workflows/`** — they are YAML files versioned alongside your code.

3. **Triggers control when pipelines run** — `push`, `pull_request`, `schedule`, `workflow_dispatch` for different use cases.

4. **Jobs run in parallel by default** — use `needs` to create sequential dependencies (test before deploy).

5. **Secrets keep credentials safe** — SSH keys, API tokens, and passwords are encrypted and masked in logs.

6. **Always include a health check** after deployment — verify the app is actually working, not just "deployed."

7. **Build rollback into your pipeline** — save the current commit hash before deploying so you can revert if the health check fails.

8. **SSH deploy is the simplest approach for VPS** — no Docker registry, no Kubernetes, just SSH + git pull + pm2 reload.
