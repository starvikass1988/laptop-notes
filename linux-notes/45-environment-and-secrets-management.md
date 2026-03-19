# Lesson 45: Environment and Secrets Management

## Topic
Managing environment variables and secrets across development, staging, and production using `.env` files, dotenv libraries, GitHub Secrets, and systemd EnvironmentFile directives.

---

## WHY THIS MATTERS

Every application has secrets: database passwords, API keys, JWT signing keys, SMTP credentials, third-party tokens. How you manage these secrets is the difference between a secure application and a headline-making data breach.

Hardcoding secrets in source code is the number one security mistake new developers make. Committing `.env` files to Git is the number two. As a DevOps engineer, you are responsible for ensuring secrets are stored securely, injected at runtime, rotated regularly, and never exposed in logs, repositories, or error messages.

This lesson covers the full lifecycle of secrets management — from local development to CI/CD pipelines to production servers.

---

## Story: The Bank Vault vs The Business Card

Imagine you run a business. You have two types of information:

**Business cards** are public. Your company name, phone number, website — you hand these out freely. Anyone can have them. These are your public environment variables: `NODE_ENV=production`, `PORT=3000`, `APP_NAME=MyApp`.

**The bank vault** holds your real valuables. Account numbers, passwords, access codes. You would never print these on a business card. You would not tape them to the wall. Only authorized people know the combination, and you change it regularly. These are your secrets: `DATABASE_PASSWORD`, `JWT_SECRET`, `STRIPE_API_KEY`.

Now imagine a junior employee photocopies the vault combination and emails it to the entire company "for convenience." That is what happens when someone commits a `.env` file to Git. The secret is now in the repository history forever — even if you delete it in the next commit.

The rule is simple: **business card information goes in code, vault information goes in environment variables that are injected at runtime and never stored in version control.**

---

## The Environment Variable Hierarchy

```mermaid
graph TD
    A[Application Needs a Secret] --> B{Where does it come from?}

    B -->|Development| C[.env file - local only]
    B -->|CI/CD Pipeline| D[GitHub Secrets]
    B -->|Production Server| E[systemd EnvironmentFile]
    B -->|Containers| F[Docker env / Compose env]

    C --> G[dotenv loads into process.env]
    D --> H[Injected into workflow runner]
    E --> I[Loaded by systemd on service start]
    F --> J[Passed to container at runtime]

    G --> K[Application reads process.env.SECRET]
    H --> K
    I --> K
    J --> K

    style A fill:#fff3e0
    style C fill:#e8f5e9
    style D fill:#e3f2fd
    style E fill:#fce4ec
    style F fill:#f3e5f5
    style K fill:#e8f5e9
```

## Secrets Flow Across Environments

```mermaid
graph LR
    subgraph "Developer Machine"
        A[.env file]
        B[dotenv package]
    end

    subgraph "GitHub"
        C[Repository Secrets]
        D[Environment Secrets]
    end

    subgraph "CI/CD Runner"
        E[Workflow Environment]
    end

    subgraph "Production VPS"
        F[/etc/myapp/env]
        G[systemd service]
        H[Running Application]
    end

    A --> B
    C --> E
    D --> E
    E -->|SSH deploy| F
    F --> G
    G --> H

    style A fill:#e8f5e9
    style C fill:#e3f2fd
    style F fill:#fce4ec
    style H fill:#f3e5f5
```

---

## Command Reference

### .env Files — Local Development

A `.env` file stores key-value pairs that configure your application.

#### SYNTAX — `.env`
```
# Database
DATABASE_URL=postgres://user:password@localhost:5432/myapp
DATABASE_POOL_SIZE=10

# Authentication
JWT_SECRET=super-secret-key-change-in-production
JWT_EXPIRES_IN=7d

# External APIs
STRIPE_SECRET_KEY=sk_test_abc123
SENDGRID_API_KEY=SG.xyz789

# Application
NODE_ENV=development
PORT=3000
APP_URL=http://localhost:3000
LOG_LEVEL=debug
```

#### Rules for .env Files
1. One variable per line
2. Format: `KEY=VALUE` (no spaces around `=`)
3. Values with spaces need quotes: `APP_NAME="My Cool App"`
4. Comments start with `#`
5. No export keyword (unlike shell scripts)
6. Blank lines are ignored

---

### .env.example — The Template

#### SYNTAX — `.env.example`
```
# Database
DATABASE_URL=postgres://user:password@localhost:5432/myapp
DATABASE_POOL_SIZE=10

# Authentication
JWT_SECRET=change-me-in-production
JWT_EXPIRES_IN=7d

# External APIs
STRIPE_SECRET_KEY=sk_test_your_key_here
SENDGRID_API_KEY=your_sendgrid_key_here

# Application
NODE_ENV=development
PORT=3000
APP_URL=http://localhost:3000
LOG_LEVEL=debug
```

**This file IS committed to Git.** It shows what variables are needed without revealing actual values. New developers copy it to `.env` and fill in their own values.

```bash
cp .env.example .env
nano .env  # Fill in real values
```

---

### .gitignore — Protecting Secrets

#### SYNTAX
```
# Environment files — NEVER commit these
.env
.env.local
.env.development
.env.staging
.env.production
*.env

# BUT commit the template
!.env.example
```

---

### dotenv — Loading .env in Node.js

#### Installation
```bash
npm install dotenv
```

#### SYNTAX — Loading at Application Start
```javascript
// server.js — at the very top, before any other imports
require('dotenv').config();

// Now use environment variables
const port = process.env.PORT || 3000;
const dbUrl = process.env.DATABASE_URL;
const jwtSecret = process.env.JWT_SECRET;

console.log(`Starting server on port ${port}`);
```

#### Loading a Specific File
```javascript
require('dotenv').config({ path: '.env.production' });
```

#### With ES Modules
```javascript
import 'dotenv/config';
// or
import dotenv from 'dotenv';
dotenv.config();
```

---

### Environment-Specific .env Files

```
.env                 # Default (loaded always)
.env.local           # Local overrides (not committed)
.env.development     # Development settings
.env.staging         # Staging settings
.env.production      # Production settings (NEVER in Git)
.env.example         # Template (committed to Git)
```

#### Loading Order Pattern
```javascript
const dotenv = require('dotenv');

// Load base .env first
dotenv.config();

// Then load environment-specific file (overrides base)
const envFile = `.env.${process.env.NODE_ENV || 'development'}`;
dotenv.config({ path: envFile, override: true });
```

---

### Validating Environment Variables

#### SYNTAX — Simple Validation
```javascript
// config/validate-env.js
const required = [
  'DATABASE_URL',
  'JWT_SECRET',
  'NODE_ENV'
];

for (const key of required) {
  if (!process.env[key]) {
    console.error(`FATAL: Missing required environment variable: ${key}`);
    process.exit(1);
  }
}
```

#### Using a Validation Library (joi, envalid, zod)
```javascript
const envalid = require('envalid');

const env = envalid.cleanEnv(process.env, {
  NODE_ENV: envalid.str({ choices: ['development', 'staging', 'production'] }),
  PORT: envalid.port({ default: 3000 }),
  DATABASE_URL: envalid.url(),
  JWT_SECRET: envalid.str({ desc: 'JWT signing secret' }),
  STRIPE_SECRET_KEY: envalid.str({ default: '' }),
  LOG_LEVEL: envalid.str({ choices: ['debug', 'info', 'warn', 'error'], default: 'info' }),
});

module.exports = env;
```

---

### GitHub Secrets

GitHub Secrets provide encrypted storage for sensitive values used in GitHub Actions workflows.

#### Adding Secrets via GitHub UI
1. Repository → Settings → Secrets and variables → Actions
2. Click "New repository secret"
3. Enter name (e.g., `DATABASE_URL`) and value
4. Click "Add secret"

#### Adding Secrets via GitHub CLI
```bash
# Set a secret
gh secret set DATABASE_URL --body "postgres://user:pass@host:5432/db"

# Set from a file
gh secret set VPS_SSH_KEY < ~/.ssh/deploy_key

# List secrets (names only — values are never shown)
gh secret list

# Delete a secret
gh secret delete OLD_SECRET
```

#### FLAGS — `gh secret set`
| Flag | Description |
|------|-------------|
| `--body "value"` | Set the secret value inline |
| `-f filename` | Read value from file |
| `--env ENV_NAME` | Set as environment secret |
| `--org ORG_NAME` | Set as organization secret |
| `-R owner/repo` | Target a specific repository |

#### Using Secrets in Workflows
```yaml
jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - name: Deploy
        env:
          DATABASE_URL: ${{ secrets.DATABASE_URL }}
          JWT_SECRET: ${{ secrets.JWT_SECRET }}
        run: |
          echo "Deploying with secrets..."
          # Secrets are masked in logs — they show as ***

      - name: SSH Deploy
        uses: appleboy/ssh-action@v1
        with:
          host: ${{ secrets.VPS_HOST }}
          username: ${{ secrets.VPS_USER }}
          key: ${{ secrets.VPS_SSH_KEY }}
          script: |
            cd /var/www/myapp
            git pull origin main
            npm ci --production
            pm2 reload myapp
```

#### Secret Scopes

| Scope | Access | Use Case |
|-------|--------|----------|
| Repository secrets | One repo only | App-specific keys |
| Environment secrets | One repo, specific environment | Staging vs production |
| Organization secrets | All or selected repos in org | Shared credentials |

#### GitHub Environments
```yaml
jobs:
  deploy-staging:
    runs-on: ubuntu-latest
    environment: staging    # Uses staging environment secrets
    steps:
      - name: Deploy to staging
        env:
          DATABASE_URL: ${{ secrets.DATABASE_URL }}  # staging DB
        run: echo "Deploying to staging"

  deploy-production:
    runs-on: ubuntu-latest
    environment: production  # Uses production environment secrets
    needs: deploy-staging
    steps:
      - name: Deploy to production
        env:
          DATABASE_URL: ${{ secrets.DATABASE_URL }}  # production DB
        run: echo "Deploying to production"
```

---

### systemd EnvironmentFile — Production Servers

On a production VPS, the most secure way to provide environment variables to your application is through systemd's `EnvironmentFile` directive.

#### Step 1: Create the Environment File
```bash
# Create a secure directory for env files
sudo mkdir -p /etc/myapp
sudo chmod 750 /etc/myapp

# Create the environment file
sudo nano /etc/myapp/env
```

#### SYNTAX — `/etc/myapp/env`
```
NODE_ENV=production
PORT=3000
DATABASE_URL=postgres://user:password@localhost:5432/myapp
JWT_SECRET=long-random-production-secret
STRIPE_SECRET_KEY=sk_live_abc123
```

#### Step 2: Set Permissions
```bash
# Only root and the app user can read
sudo chown root:www-data /etc/myapp/env
sudo chmod 640 /etc/myapp/env
```

#### Step 3: Reference in systemd Service
```ini
# /etc/systemd/system/myapp.service
[Unit]
Description=My Express Application
After=network.target

[Service]
Type=simple
User=www-data
WorkingDirectory=/var/www/myapp
EnvironmentFile=/etc/myapp/env
ExecStart=/usr/bin/node server.js
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
```

#### Step 4: If Using PM2 with systemd
```bash
# PM2 reads environment from the EnvironmentFile
# because it inherits the environment from systemd

# Alternatively, PM2 ecosystem file can reference env
# ecosystem.config.js
module.exports = {
  apps: [{
    name: 'myapp',
    script: 'server.js',
    env_production: {
      NODE_ENV: 'production',
      PORT: 3000
      // Other non-secret vars here
      // Secrets come from EnvironmentFile
    }
  }]
};
```

#### Reloading After Changes
```bash
# After editing /etc/myapp/env
sudo systemctl daemon-reload
sudo systemctl restart myapp

# Or if using PM2
pm2 reload myapp
```

---

### Comparing Secrets Management Approaches

| Approach | Security | Ease | Best For |
|----------|----------|------|----------|
| Hardcoded in code | Terrible | Easy | Never |
| `.env` file in Git | Terrible | Easy | Never |
| `.env` file (local only) | OK | Easy | Local development |
| GitHub Secrets | Good | Easy | CI/CD pipelines |
| systemd EnvironmentFile | Good | Medium | Production VPS |
| HashiCorp Vault | Excellent | Complex | Enterprise, many secrets |
| AWS Secrets Manager | Excellent | Medium | AWS infrastructure |
| Cloud KMS | Excellent | Medium | Cloud-native apps |

---

### Secret Rotation Checklist

```bash
# 1. Generate a new secret
openssl rand -base64 32   # For JWT_SECRET, encryption keys
openssl rand -hex 32      # Alternative format

# 2. Update in all locations
# - GitHub Secrets (gh secret set)
# - Production env file (/etc/myapp/env)
# - Any other environments

# 3. Restart the application
pm2 reload myapp
# or
sudo systemctl restart myapp

# 4. Verify the app is working
curl https://api.example.com/api/health

# 5. Invalidate old sessions/tokens if needed
# (depends on your app — JWT rotation means old tokens stop working)
```

---

### Common Mistakes and How to Avoid Them

#### Mistake 1: Committing .env to Git
```bash
# Check if .env is tracked
git ls-files | grep .env

# If it is tracked, remove from Git (but keep the file)
git rm --cached .env
echo ".env" >> .gitignore
git add .gitignore
git commit -m "Remove .env from tracking"
```

**Warning:** The secret is still in Git history. If it was ever committed, consider it compromised and rotate it.

#### Mistake 2: Logging Secrets
```javascript
// BAD — this logs the secret
console.log('Config:', process.env);
console.log(`Connecting to ${process.env.DATABASE_URL}`);

// GOOD — log safely
console.log(`Connecting to database: ${process.env.DATABASE_URL ? '[SET]' : '[MISSING]'}`);
console.log(`Environment: ${process.env.NODE_ENV}`);
```

#### Mistake 3: Exposing Secrets in Error Messages
```javascript
// BAD
app.use((err, req, res, next) => {
  res.status(500).json({ error: err.message, config: process.env });
});

// GOOD
app.use((err, req, res, next) => {
  console.error('Server error:', err);  // Log full error server-side
  res.status(500).json({ error: 'Internal server error' });  // Generic to client
});
```

#### Mistake 4: Using the Same Secrets Everywhere
```
Development: JWT_SECRET=dev-secret-123
Staging:     JWT_SECRET=staging-secret-456
Production:  JWT_SECRET=8f3k9...long-random-string
```

Each environment should have unique secrets. If staging is compromised, production remains safe.

---

### Scanning for Leaked Secrets

```bash
# Check Git history for potential secrets
git log --all --diff-filter=A -- '*.env'
git log --all -p | grep -i "password\|secret\|api_key\|token" | head -20

# Use a tool like git-secrets
# Install
git clone https://github.com/awslabs/git-secrets.git
cd git-secrets && sudo make install

# Set up in your repo
cd /path/to/your/repo
git secrets --install
git secrets --register-aws

# Scan entire history
git secrets --scan-history
```

---

## Key Takeaways

1. **Never commit secrets to Git** — use `.env` for local development, `.env.example` as a committed template, and `.gitignore` to exclude real `.env` files.

2. **dotenv loads `.env` into `process.env`** — call `require('dotenv').config()` at the very top of your entry file, before any other imports.

3. **GitHub Secrets are for CI/CD** — store VPS credentials, API keys, and deploy keys as encrypted repository secrets.

4. **systemd EnvironmentFile is for production** — store secrets in `/etc/myapp/env` with strict permissions (640, root:appuser).

5. **Validate environment variables at startup** — fail fast with clear error messages if required variables are missing.

6. **Rotate secrets regularly** — generate new secrets with `openssl rand`, update all locations, restart services, verify health.

7. **Never log secrets** — use `[SET]`/`[MISSING]` indicators instead of actual values in log output.

8. **Each environment gets unique secrets** — development, staging, and production should never share credentials.
