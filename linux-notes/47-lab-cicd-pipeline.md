# Lesson 47: Lab — CI/CD Pipeline

## Topic
HANDS-ON LAB: Build a complete GitHub Actions pipeline that tests, deploys via SSH, and verifies a live application. Then intentionally break the pipeline and fix it.

---

## WHY THIS MATTERS

Theory is easy. Building a real pipeline that works under pressure is hard. This lab takes everything from Lessons 43-46 and puts it together in a single, working CI/CD pipeline.

More importantly, we practice BREAKING things. Real DevOps is not just building systems — it is diagnosing and fixing them when they fail. Failed deployments, broken tests, SSH connection issues, misconfigured secrets — you will encounter all of these in this lab so that when they happen at 2 AM on a Friday, you know exactly what to do.

---

## Lab Architecture

```mermaid
graph LR
    A[Developer] -->|git push| B[GitHub Repository]
    B -->|trigger| C[GitHub Actions]

    subgraph "CI Phase"
        C --> D[Checkout Code]
        D --> E[Install Dependencies]
        E --> F[Run Linter]
        F --> G[Run Tests]
    end

    subgraph "CD Phase"
        G -->|pass| H[SSH to VPS]
        H --> I[git pull]
        I --> J[npm ci --production]
        J --> K[pm2 reload]
    end

    subgraph "Verify Phase"
        K --> L[Wait 10s]
        L --> M[Health Check]
        M -->|pass| N[Success Notification]
        M -->|fail| O[Rollback + Alert]
    end

    style A fill:#e8f5e9
    style N fill:#e8f5e9
    style O fill:#ffebee
```

---

## Prerequisites

Before starting this lab, you need:

- A VPS from Lesson 43 with Node.js, PM2, and Nginx configured
- A GitHub repository with your Express API
- SSH key pair for GitHub Actions deploy (from Lesson 44)
- GitHub Secrets configured: VPS_HOST, VPS_USER, VPS_SSH_KEY, VPS_PORT

---

## Part 1: Set Up the Repository

### Step 1: Project Structure

Ensure your project has this structure:
```
express-api/
  ├── .github/
  │   └── workflows/
  │       └── deploy.yml
  ├── server.js
  ├── package.json
  ├── package-lock.json
  ├── routes/
  │   └── api.js
  ├── tests/
  │   └── api.test.js
  ├── ecosystem.config.js
  ├── .env.example
  ├── .gitignore
  └── .eslintrc.json
```

### Step 2: Add Test Script to package.json

```json
{
  "name": "express-api",
  "version": "1.0.0",
  "scripts": {
    "start": "node server.js",
    "dev": "nodemon server.js",
    "test": "jest --forceExit --detectOpenHandles",
    "lint": "eslint ."
  },
  "dependencies": {
    "express": "^4.18.0",
    "dotenv": "^16.3.0"
  },
  "devDependencies": {
    "jest": "^29.7.0",
    "supertest": "^6.3.0",
    "eslint": "^8.56.0"
  }
}
```

### Step 3: Add a Health Check Endpoint

```javascript
// routes/api.js
const express = require('express');
const router = express.Router();

router.get('/health', (req, res) => {
  res.json({
    status: 'ok',
    timestamp: new Date().toISOString(),
    uptime: process.uptime(),
    version: process.env.npm_package_version || '1.0.0'
  });
});

router.get('/users', (req, res) => {
  res.json([
    { id: 1, name: 'Alice' },
    { id: 2, name: 'Bob' }
  ]);
});

module.exports = router;
```

### Step 4: Add a Basic Test

```javascript
// tests/api.test.js
const request = require('supertest');
const app = require('../server');

describe('API Endpoints', () => {
  test('GET /api/health returns 200', async () => {
    const res = await request(app).get('/api/health');
    expect(res.statusCode).toBe(200);
    expect(res.body.status).toBe('ok');
  });

  test('GET /api/users returns array', async () => {
    const res = await request(app).get('/api/users');
    expect(res.statusCode).toBe(200);
    expect(Array.isArray(res.body)).toBe(true);
    expect(res.body.length).toBeGreaterThan(0);
  });

  test('GET /nonexistent returns 404', async () => {
    const res = await request(app).get('/nonexistent');
    expect(res.statusCode).toBe(404);
  });
});
```

---

## Part 2: Write the CI/CD Workflow

### Step 5: Create the Workflow File

```yaml
# .github/workflows/deploy.yml
name: CI/CD Pipeline

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

jobs:
  # ==========================================
  # Job 1: Lint and Test
  # ==========================================
  ci:
    name: Lint & Test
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
          NODE_ENV: test

  # ==========================================
  # Job 2: Deploy to Production
  # ==========================================
  deploy:
    name: Deploy to VPS
    runs-on: ubuntu-latest
    needs: ci
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'

    steps:
      - name: Deploy via SSH
        uses: appleboy/ssh-action@v1
        with:
          host: ${{ secrets.VPS_HOST }}
          username: ${{ secrets.VPS_USER }}
          key: ${{ secrets.VPS_SSH_KEY }}
          port: ${{ secrets.VPS_PORT }}
          script: |
            set -e

            echo "=== Starting deployment ==="
            cd /var/www/express-api

            # Save current commit for rollback
            PREV_COMMIT=$(git rev-parse HEAD)
            echo "Previous commit: $PREV_COMMIT"

            # Pull latest code
            echo "=== Pulling latest code ==="
            git pull origin main

            # Install dependencies
            echo "=== Installing dependencies ==="
            npm ci --production

            # Reload application (zero-downtime)
            echo "=== Reloading PM2 ==="
            pm2 reload express-api

            # Health check
            echo "=== Running health check ==="
            sleep 5
            HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:3000/api/health)

            if [ "$HTTP_STATUS" != "200" ]; then
              echo "Health check FAILED (HTTP $HTTP_STATUS)!"
              echo "Rolling back to $PREV_COMMIT..."
              git checkout "$PREV_COMMIT"
              npm ci --production
              pm2 reload express-api
              echo "Rollback complete."
              exit 1
            fi

            echo "=== Health check passed (HTTP $HTTP_STATUS) ==="
            echo "=== Deployment successful! ==="

  # ==========================================
  # Job 3: Verify Deployment
  # ==========================================
  verify:
    name: Verify Live
    runs-on: ubuntu-latest
    needs: deploy

    steps:
      - name: Check live endpoint
        run: |
          echo "Waiting for deployment to stabilize..."
          sleep 15

          echo "Checking health endpoint..."
          RESPONSE=$(curl -sf https://${{ secrets.VPS_HOST }}/api/health)
          echo "Response: $RESPONSE"

          STATUS=$(echo $RESPONSE | jq -r '.status')
          if [ "$STATUS" != "ok" ]; then
            echo "Live verification FAILED!"
            exit 1
          fi

          echo "Live verification PASSED!"
```

---

## Part 3: Deploy and Verify

### Step 6: Push and Watch

```bash
# Add all files
git add .
git commit -m "Add CI/CD pipeline with tests and deploy"
git push origin main
```

Now go to GitHub → Actions tab and watch the pipeline run.

#### What You Should See
1. **ci** job starts: checkout, install, lint, test
2. **ci** job passes (green checkmark)
3. **deploy** job starts: SSH into VPS, pull, install, restart, health check
4. **deploy** job passes
5. **verify** job starts: check live endpoint
6. **verify** job passes — all three jobs green

### Step 7: Verify on VPS

```bash
# SSH into your VPS
ssh deploy@your-vps-ip

# Check PM2
pm2 status

# Check logs
pm2 logs express-api --lines 10

# Test endpoint
curl http://localhost:3000/api/health
curl https://your-domain.com/api/health
```

---

## Part 4: Break It and Fix It

This is the most important part of the lab. You will intentionally cause failures and learn to diagnose them.

### Exercise 1: Break the Tests

```javascript
// Edit tests/api.test.js — introduce a failing test
test('GET /api/health returns 200', async () => {
  const res = await request(app).get('/api/health');
  expect(res.statusCode).toBe(500);  // Wrong! Should be 200
});
```

```bash
git add tests/api.test.js
git commit -m "Break the tests (intentional)"
git push origin main
```

#### Expected Result
- **ci** job FAILS at the test step
- **deploy** job is SKIPPED (because ci failed)
- Production is SAFE — broken code never deployed

#### Fix It
```javascript
// Revert the test
expect(res.statusCode).toBe(200);  // Correct
```

```bash
git add tests/api.test.js
git commit -m "Fix failing test"
git push origin main
```

---

### Exercise 2: Break the SSH Connection

1. Go to GitHub → Settings → Secrets → Actions
2. Edit `VPS_SSH_KEY` — change one character in the middle
3. Push any small change to trigger the pipeline

#### Expected Result
- **ci** job passes
- **deploy** job FAILS with "SSH connection failed" or "Permission denied"
- Check the Actions logs — the error message tells you exactly what went wrong

#### Fix It
1. Re-paste the correct SSH private key in the `VPS_SSH_KEY` secret
2. Re-run the failed workflow (or push a new commit)

---

### Exercise 3: Break the Application

```javascript
// server.js — add a syntax error
const express = require('express';  // Missing closing parenthesis
```

```bash
git add server.js
git commit -m "Introduce syntax error (intentional)"
git push origin main
```

#### Expected Result
- **ci** job FAILS at the lint step (ESLint catches syntax errors)
- If lint is not configured to catch this, tests will FAIL
- Production is SAFE

#### Fix It
```javascript
const express = require('express');  // Fixed
```

---

### Exercise 4: Deploy Working Code, Break the Health Check

```javascript
// routes/api.js — make health check return 500
router.get('/health', (req, res) => {
  res.status(500).json({ status: 'error' });
});
```

But keep the tests pointing to the OLD behavior (testing against the test instance, which may differ).

#### Expected Result
If this gets past CI:
- **deploy** job's health check FAILS
- Rollback triggers automatically
- Previous version is restored

#### Fix It
```javascript
router.get('/health', (req, res) => {
  res.json({ status: 'ok', timestamp: new Date().toISOString() });
});
```

---

### Exercise 5: Missing Secret

1. Delete the `VPS_PORT` secret from GitHub
2. Push a change

#### Expected Result
- SSH action uses empty port — connection fails or uses default
- Error message: timeout or connection refused

#### Fix It
- Re-add `VPS_PORT` secret with value `22`

---

## Part 5: Enhancement Challenges

### Challenge 1: Add Slack/Discord Notification
Add a step that sends a message to Slack or Discord on deploy success or failure.

### Challenge 2: Add PR Comment
When a PR is opened, have the pipeline comment with test results.

### Challenge 3: Add Branch Deploy
Deploy to a staging server when pushing to `develop` branch.

### Challenge 4: Add Manual Trigger
Add `workflow_dispatch` so you can manually trigger a deploy from the GitHub UI.

---

## Lab Checklist

```
Part 1: Setup
[ ] Project has correct structure
[ ] Tests pass locally (npm test)
[ ] Linter passes locally (npm run lint)
[ ] Health check endpoint works

Part 2: Workflow
[ ] deploy.yml created with ci, deploy, verify jobs
[ ] GitHub Secrets configured (VPS_HOST, VPS_USER, VPS_SSH_KEY, VPS_PORT)
[ ] Workflow uses correct branch trigger (main)

Part 3: Deploy
[ ] Pipeline runs successfully (all green)
[ ] Application accessible via HTTPS
[ ] Health check returns 200

Part 4: Break and Fix
[ ] Exercise 1: Broke tests, saw ci fail, fixed
[ ] Exercise 2: Broke SSH, saw deploy fail, fixed
[ ] Exercise 3: Broke syntax, saw lint fail, fixed
[ ] Exercise 4: Broke health check, saw rollback, fixed
[ ] Exercise 5: Removed secret, saw failure, fixed

Part 5: Enhancement (Bonus)
[ ] Added notification
[ ] Added PR comment
[ ] Added branch deploy
[ ] Added manual trigger
```

---

## Key Takeaways

1. **CI prevents broken code from reaching production** — tests and linting are your safety net.

2. **CD automates deployment** — no manual SSH, no forgotten steps, consistent every time.

3. **Health checks catch deployment failures** — your pipeline should verify the app is actually working, not just "deployed."

4. **Rollback is essential** — save the previous commit hash and restore if the health check fails.

5. **Breaking things teaches more than building them** — practice failures in a controlled environment so you are ready for real ones.

6. **Secrets management is critical** — a missing or wrong secret can silently break your entire pipeline.

7. **Read the logs** — GitHub Actions provides detailed logs for every step. The answer to "why did it fail?" is always in the logs.

8. **Every pipeline should have three phases** — CI (test), CD (deploy), Verify (health check). Skipping any one creates risk.
