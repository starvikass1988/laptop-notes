# Lesson 49: Capstone Part 2 — Deploy and CI/CD

## Topic
Deploying the full-stack application from `projects/fullstack-app/` with a complete GitHub Actions CI/CD pipeline, including automated testing, SSH deployment, database migrations, zero-downtime reload, and rollback capability.

---

## WHY THIS MATTERS

In Part 1, you built the infrastructure — the restaurant is constructed, the kitchen is equipped, the front door is open. But right now, every time the chef creates a new dish (a developer pushes code), someone has to manually walk the recipe to the kitchen, retype it, and restart the stove.

That is not sustainable. In a real team, code changes happen multiple times per day. Manual deployments are slow, error-prone, and block developers from shipping features. CI/CD is the conveyor belt that takes code from "committed" to "live in production" automatically, reliably, and safely.

This lesson builds the complete pipeline for your capstone project — from git push to verified production deployment.

---

## Deployment Flow

```mermaid
graph TD
    A[Developer pushes to main] --> B[GitHub Actions Triggered]

    subgraph "CI Phase"
        B --> C[Checkout Code]
        C --> D[Setup Node.js 20]
        D --> E[npm ci]
        E --> F[ESLint]
        F --> G[Jest Tests]
    end

    subgraph "CD Phase"
        G -->|pass| H[SSH into VPS]
        H --> I[git pull origin main]
        I --> J[npm ci --production]
        J --> K[Run DB Migrations]
        K --> L[PM2 Reload - zero downtime]
    end

    subgraph "Verify Phase"
        L --> M[Wait 10 seconds]
        M --> N{Health Check}
        N -->|HTTP 200| O[Deployment Successful]
        N -->|HTTP != 200| P[Rollback to Previous Commit]
        P --> Q[Notify: Deployment Failed]
    end

    G -->|fail| R[CI Failed - No Deploy]

    style A fill:#e8f5e9
    style O fill:#e8f5e9
    style R fill:#ffebee
    style Q fill:#ffebee
```

## Rollback Flow

```mermaid
graph LR
    A[Health Check Fails] --> B[Retrieve PREV_COMMIT]
    B --> C[git checkout PREV_COMMIT]
    C --> D[npm ci --production]
    D --> E[PM2 Reload]
    E --> F{Health Check Again}
    F -->|pass| G[Rollback Successful]
    F -->|fail| H[Manual Intervention Required]

    style A fill:#ffebee
    style G fill:#fff3e0
    style H fill:#ffebee
```

---

## Step 1: Prepare the Repository

### 1.1 Add ESLint Configuration

```bash
cd /path/to/fullstack-app/backend
npm install --save-dev eslint
```

Create `.eslintrc.json`:
```json
{
  "env": {
    "node": true,
    "es2021": true,
    "jest": true
  },
  "extends": "eslint:recommended",
  "parserOptions": {
    "ecmaVersion": "latest"
  },
  "rules": {
    "no-unused-vars": ["warn", { "argsIgnorePattern": "^_" }],
    "no-console": "off",
    "semi": ["error", "always"],
    "quotes": ["error", "single"]
  }
}
```

### 1.2 Add Tests

```javascript
// backend/tests/health.test.js
const request = require('supertest');
const app = require('../server');

describe('Health Check', () => {
  test('GET /api/health returns 200 with status ok', async () => {
    const res = await request(app).get('/api/health');
    expect(res.statusCode).toBe(200);
    expect(res.body).toHaveProperty('status', 'ok');
    expect(res.body).toHaveProperty('timestamp');
    expect(res.body).toHaveProperty('uptime');
  });
});

describe('API Endpoints', () => {
  test('GET /api/users returns array', async () => {
    const res = await request(app).get('/api/users');
    expect(res.statusCode).toBe(200);
    expect(Array.isArray(res.body)).toBe(true);
  });

  test('POST /api/auth/register validates input', async () => {
    const res = await request(app)
      .post('/api/auth/register')
      .send({});
    expect(res.statusCode).toBe(400);
  });

  test('GET /unknown returns 404', async () => {
    const res = await request(app).get('/unknown-route');
    expect(res.statusCode).toBe(404);
  });
});
```

### 1.3 Update package.json Scripts

```json
{
  "scripts": {
    "start": "node server.js",
    "dev": "nodemon server.js",
    "test": "jest --forceExit --detectOpenHandles --coverage",
    "lint": "eslint .",
    "migrate": "node db/migrate.js",
    "migrate:rollback": "node db/migrate.js rollback"
  }
}
```

### 1.4 Verify Locally

```bash
npm run lint
npm test
```

Both must pass before creating the pipeline.

---

## Step 2: Configure GitHub Secrets

Add these secrets in your GitHub repository settings (Settings → Secrets → Actions):

| Secret | Value | Purpose |
|--------|-------|---------|
| `VPS_HOST` | `203.0.113.50` or `app.example.com` | Server address |
| `VPS_USER` | `deploy` | SSH username |
| `VPS_SSH_KEY` | Full private key content | SSH authentication |
| `VPS_PORT` | `22` | SSH port |
| `PRODUCTION_URL` | `https://app.example.com` | For health check verification |

### Generate Deploy Key (if not done)

```bash
# On your local machine
ssh-keygen -t ed25519 -C "github-actions-capstone" -f ~/.ssh/capstone_deploy

# Copy public key to VPS
ssh-copy-id -i ~/.ssh/capstone_deploy.pub deploy@your-vps-ip

# The private key goes to GitHub Secrets as VPS_SSH_KEY
cat ~/.ssh/capstone_deploy
```

---

## Step 3: Write the CI/CD Workflow

### Create `.github/workflows/deploy.yml`

```yaml
name: Fullstack CI/CD Pipeline

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

env:
  NODE_VERSION: '20'

jobs:
  # ============================================
  # Job 1: Lint
  # ============================================
  lint:
    name: Lint Code
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: backend

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: ${{ env.NODE_VERSION }}
          cache: 'npm'
          cache-dependency-path: backend/package-lock.json

      - name: Install dependencies
        run: npm ci

      - name: Run ESLint
        run: npm run lint

  # ============================================
  # Job 2: Test
  # ============================================
  test:
    name: Run Tests
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: backend

    services:
      postgres:
        image: postgres:16
        env:
          POSTGRES_USER: testuser
          POSTGRES_PASSWORD: testpass
          POSTGRES_DB: testdb
        ports:
          - 5432:5432
        options: >-
          --health-cmd pg_isready
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: ${{ env.NODE_VERSION }}
          cache: 'npm'
          cache-dependency-path: backend/package-lock.json

      - name: Install dependencies
        run: npm ci

      - name: Run tests
        run: npm test
        env:
          CI: true
          NODE_ENV: test
          DATABASE_URL: postgres://testuser:testpass@localhost:5432/testdb
          JWT_SECRET: test-secret-for-ci

      - name: Upload coverage report
        if: always()
        uses: actions/upload-artifact@v4
        with:
          name: coverage-report
          path: backend/coverage/

  # ============================================
  # Job 3: Deploy Backend
  # ============================================
  deploy-backend:
    name: Deploy Backend
    runs-on: ubuntu-latest
    needs: [lint, test]
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'

    steps:
      - name: Deploy via SSH
        uses: appleboy/ssh-action@v1
        with:
          host: ${{ secrets.VPS_HOST }}
          username: ${{ secrets.VPS_USER }}
          key: ${{ secrets.VPS_SSH_KEY }}
          port: ${{ secrets.VPS_PORT }}
          command_timeout: 5m
          script: |
            set -e

            echo "========================================="
            echo "  DEPLOYMENT STARTED"
            echo "  $(date '+%Y-%m-%d %H:%M:%S')"
            echo "========================================="

            cd /var/www/fullstack-app

            # Save current state for rollback
            PREV_COMMIT=$(git rev-parse HEAD)
            echo "Current commit: $PREV_COMMIT"

            # Pull latest code
            echo ""
            echo ">>> Pulling latest code..."
            git fetch origin main
            git reset --hard origin/main
            NEW_COMMIT=$(git rev-parse HEAD)
            echo "New commit: $NEW_COMMIT"

            if [ "$PREV_COMMIT" = "$NEW_COMMIT" ]; then
              echo "No changes to deploy."
              exit 0
            fi

            # Install backend dependencies
            echo ""
            echo ">>> Installing backend dependencies..."
            cd backend
            npm ci --production

            # Run database migrations
            echo ""
            echo ">>> Running database migrations..."
            npm run migrate || true

            # Reload PM2 (zero-downtime)
            echo ""
            echo ">>> Reloading application..."
            pm2 reload fullstack-api

            # Wait for startup
            sleep 5

            # Health check
            echo ""
            echo ">>> Running health check..."
            HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:3000/api/health)

            if [ "$HTTP_STATUS" = "200" ]; then
              echo "Health check PASSED (HTTP $HTTP_STATUS)"
              echo ""
              echo "========================================="
              echo "  DEPLOYMENT SUCCESSFUL"
              echo "  Commit: $NEW_COMMIT"
              echo "  $(date '+%Y-%m-%d %H:%M:%S')"
              echo "========================================="
            else
              echo "Health check FAILED (HTTP $HTTP_STATUS)"
              echo ""
              echo ">>> ROLLING BACK to $PREV_COMMIT..."
              cd /var/www/fullstack-app
              git checkout "$PREV_COMMIT"
              cd backend
              npm ci --production
              pm2 reload fullstack-api
              sleep 5

              ROLLBACK_STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:3000/api/health)
              echo "Rollback health check: HTTP $ROLLBACK_STATUS"
              echo ""
              echo "========================================="
              echo "  DEPLOYMENT FAILED — ROLLED BACK"
              echo "  Reverted to: $PREV_COMMIT"
              echo "========================================="
              exit 1
            fi

  # ============================================
  # Job 4: Deploy Frontend
  # ============================================
  deploy-frontend:
    name: Deploy Frontend
    runs-on: ubuntu-latest
    needs: [lint, test]
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'

    steps:
      - name: Deploy frontend via SSH
        uses: appleboy/ssh-action@v1
        with:
          host: ${{ secrets.VPS_HOST }}
          username: ${{ secrets.VPS_USER }}
          key: ${{ secrets.VPS_SSH_KEY }}
          port: ${{ secrets.VPS_PORT }}
          script: |
            set -e
            echo ">>> Deploying frontend..."
            cd /var/www/fullstack-app

            # Pull is already done by backend deploy
            # Just copy frontend files
            sudo cp -r frontend/* /var/www/frontend/
            sudo chown -R www-data:www-data /var/www/frontend/

            echo ">>> Frontend deployed successfully!"

  # ============================================
  # Job 5: Verify Production
  # ============================================
  verify:
    name: Verify Production
    runs-on: ubuntu-latest
    needs: [deploy-backend, deploy-frontend]

    steps:
      - name: Wait for stabilization
        run: sleep 15

      - name: Verify health endpoint
        run: |
          echo "Checking production health..."
          RESPONSE=$(curl -sf ${{ secrets.PRODUCTION_URL }}/api/health || echo '{"status":"error"}')
          echo "Response: $RESPONSE"

          STATUS=$(echo "$RESPONSE" | jq -r '.status')
          if [ "$STATUS" = "ok" ]; then
            echo "Production health check: PASSED"
          else
            echo "Production health check: FAILED"
            exit 1
          fi

      - name: Verify frontend
        run: |
          echo "Checking frontend..."
          HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" ${{ secrets.PRODUCTION_URL }}/)
          if [ "$HTTP_CODE" = "200" ]; then
            echo "Frontend check: PASSED (HTTP $HTTP_CODE)"
          else
            echo "Frontend check: FAILED (HTTP $HTTP_CODE)"
            exit 1
          fi

      - name: Deployment summary
        run: |
          echo "========================================"
          echo "  ALL CHECKS PASSED"
          echo "  Production URL: ${{ secrets.PRODUCTION_URL }}"
          echo "  Deployed at: $(date '+%Y-%m-%d %H:%M:%S UTC')"
          echo "========================================"
```

---

## Step 4: Create the Pull Request Workflow

For PRs, we only run CI (no deploy):

```yaml
# .github/workflows/pr-checks.yml
name: PR Checks

on:
  pull_request:
    branches: [main]

jobs:
  ci:
    name: Lint & Test
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: backend

    services:
      postgres:
        image: postgres:16
        env:
          POSTGRES_USER: testuser
          POSTGRES_PASSWORD: testpass
          POSTGRES_DB: testdb
        ports:
          - 5432:5432
        options: >-
          --health-cmd pg_isready
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5

    steps:
      - uses: actions/checkout@v4

      - uses: actions/setup-node@v4
        with:
          node-version: '20'
          cache: 'npm'
          cache-dependency-path: backend/package-lock.json

      - run: npm ci
      - run: npm run lint
      - run: npm test
        env:
          CI: true
          NODE_ENV: test
          DATABASE_URL: postgres://testuser:testpass@localhost:5432/testdb
          JWT_SECRET: test-secret-for-ci
```

---

## Step 5: First Deployment

```bash
# Commit everything
git add .
git commit -m "Add CI/CD pipeline for fullstack app"
git push origin main
```

### Watch the Pipeline

1. Go to GitHub → Actions tab
2. See the workflow triggered
3. Watch lint and test jobs run in parallel
4. After both pass, deploy-backend and deploy-frontend start
5. After both deploy, verify runs
6. All green = production is updated

---

## Step 6: Test the Rollback

### Simulate a Bad Deployment

Create a branch with a broken health check:

```bash
git checkout -b break-health
```

Edit `backend/routes/health.js`:
```javascript
router.get('/health', (req, res) => {
  // Simulate a broken dependency
  throw new Error('Database connection failed');
});
```

But keep the test mocked so CI passes:
```bash
git add .
git commit -m "Introduce health check bug (testing rollback)"
git checkout main
git merge break-health
git push origin main
```

### Expected Behavior
1. CI passes (test has mocked dependencies)
2. Deploy runs: pulls code, installs deps, restarts PM2
3. Health check returns HTTP 500
4. Rollback triggers: reverts to previous commit
5. Pipeline exits with failure
6. Production is still running the previous good version

### Verify Rollback
```bash
ssh deploy@your-vps-ip
cd /var/www/fullstack-app
git log --oneline -3
# Should show the previous commit, not the broken one
pm2 status
curl http://localhost:3000/api/health
# Should return 200
```

### Fix and Redeploy
```bash
git revert HEAD
git push origin main
# Pipeline runs again, this time successfully
```

---

## Step 7: Manual Deployment Trigger

Add to your workflow:

```yaml
on:
  push:
    branches: [main]
  workflow_dispatch:
    inputs:
      skip_tests:
        description: 'Skip tests (emergency deploy)'
        required: false
        default: 'false'
        type: boolean
```

This adds a "Run workflow" button on the Actions tab for emergency deployments.

---

## Deployment Checklist

```
Repository
[ ] ESLint configured and passing
[ ] Tests written and passing
[ ] package.json scripts: lint, test, migrate
[ ] .github/workflows/deploy.yml created

GitHub
[ ] All secrets configured (VPS_HOST, VPS_USER, VPS_SSH_KEY, VPS_PORT, PRODUCTION_URL)
[ ] Deploy SSH key authorized on VPS

Pipeline
[ ] Lint job passes
[ ] Test job passes (with PostgreSQL service)
[ ] Deploy job completes successfully
[ ] Health check passes
[ ] Verify job confirms production is live
[ ] Rollback tested and working

Production
[ ] App accessible via HTTPS
[ ] API health check returns 200
[ ] Frontend loads correctly
[ ] Database migrations ran
```

---

## Key Takeaways

1. **Separate CI from CD** — lint and test run on every push and PR. Deploy only runs on push to main, after CI passes.

2. **Use GitHub Actions services for test databases** — spin up PostgreSQL in the CI runner so tests run against a real database, not mocks.

3. **Zero-downtime with PM2 reload** — `pm2 reload` gracefully restarts workers one by one, unlike `pm2 restart` which kills all at once.

4. **Always include rollback** — save the previous commit before deploying. If the health check fails, revert automatically.

5. **Deploy backend and frontend separately** — they have different deployment needs and can be parallelized.

6. **Verify after deploy** — the verify job confirms the live production endpoint is actually working, not just that the deploy commands ran.

7. **Keep deploy scripts idempotent** — running the deploy twice should produce the same result. No "it deployed already so now it is broken."

8. **Test the failure path** — a rollback you have never tested is as unreliable as a backup you have never restored.
