# Recording Guide: Lesson 49 — Capstone Part 2: Deploy and CI/CD

## Total Estimated Time: 55–65 minutes

---

## Segment 1: Introduction and Context (4 minutes)

### What to Show
- Deployment flow diagram on screen
- Recap architecture from Part 1 briefly

### What to Explain
- "Part 1: infrastructure. Part 2: automation."
- The restaurant analogy continues: "the kitchen is built, now we set up the conveyor belt"
- Walk through the flow: push → lint → test → deploy → health check → verify
- Preview the rollback mechanism

### Key Talking Points
- "After this lesson, pushing to main automatically updates production"
- "More importantly, if something breaks, it automatically rolls back"

---

## Segment 2: Prepare the Repository (10 minutes)

### What to Show
- Add ESLint config to the project
- Write test files for health check and API endpoints
- Run `npm run lint` locally — fix any issues
- Run `npm test` locally — show all tests passing
- Show test coverage output

### What to Explain
- Linting catches code quality issues before they reach production
- Tests verify behavior: "does the health check return 200? does registration validate input?"
- Run everything locally FIRST — never push hoping CI will tell you what is wrong
- Coverage: aim for at least the critical paths (health, auth, main endpoints)

### Demo Commands
```bash
cd backend
npm install --save-dev eslint jest supertest
npm run lint
npm test
```

---

## Segment 3: Configure GitHub Secrets (5 minutes)

### What to Show
- GitHub repo → Settings → Secrets → Actions
- Add each secret: VPS_HOST, VPS_USER, VPS_SSH_KEY, VPS_PORT, PRODUCTION_URL
- Show `gh secret list` from terminal
- Generate deploy key if needed

### What to Explain
- Each secret's purpose
- VPS_SSH_KEY is the ENTIRE private key file content
- PRODUCTION_URL is used by the verify job to check the live site
- "Never use your personal SSH key — create a dedicated deploy key"

---

## Segment 4: Write the CI/CD Workflow (15 minutes)

### What to Show
- Create `.github/workflows/deploy.yml`
- Type each job, explaining as you go:
  1. **lint**: checkout, setup-node, npm ci, eslint
  2. **test**: same setup + PostgreSQL service container, run jest
  3. **deploy-backend**: SSH action with full deploy script including rollback
  4. **deploy-frontend**: SSH action to copy static files
  5. **verify**: curl production URL, check health and frontend
- Show the `needs` dependencies and `if` conditions

### What to Explain
- PostgreSQL service: GitHub Actions spins up a real database for tests
- `needs: [lint, test]` — both must pass before deploy starts
- `if: github.event_name == 'push' && github.ref == 'refs/heads/main'` — deploy only on main push
- The deploy script in detail: save PREV_COMMIT, pull, install, migrate, reload, health check
- Rollback logic: if health check fails, checkout PREV_COMMIT, reinstall, reload
- "This is the most important file in your repository"

---

## Segment 5: First Deployment (10 minutes)

### What to Show
- Commit and push the workflow file
- Go to GitHub Actions tab — watch it LIVE
- Show each job starting, running, completing
- Click into deploy-backend — show the SSH output streaming
- After all jobs pass (5 green checkmarks): verify on VPS
- SSH into VPS: `pm2 status`, `curl localhost:3000/api/health`
- Open HTTPS URL in browser

### What to Explain
- "Watch the pipeline — lint and test run in parallel"
- "Deploy waits for both to pass — this is the safety gate"
- Point out caching on second run
- "The verify job is the final confirmation — production is live and healthy"
- Show the complete deployment output from SSH action

### Demo Commands
```bash
git add .
git commit -m "Add CI/CD pipeline"
git push origin main
# Watch GitHub Actions
# After success:
ssh deploy@vps-ip
pm2 status
curl https://app.example.com/api/health
```

---

## Segment 6: Make a Real Change (5 minutes)

### What to Show
- Add a new API endpoint (e.g., `/api/version`)
- Add a test for it
- Run tests locally
- Push to main
- Watch the pipeline deploy the change
- Verify the new endpoint is live

### What to Explain
- "This is the normal workflow — write code, write test, push, it deploys"
- Show how fast subsequent deploys are (cached dependencies)
- "No SSH-ing into the server, no manual steps, no forgotten npm install"

---

## Segment 7: Test the Rollback (10 minutes)

### What to Show
- Break the health check endpoint (make it throw an error or return 500)
- Keep tests passing (or skip for this demo)
- Push to main
- Watch the pipeline: CI passes, deploy runs, HEALTH CHECK FAILS
- Show the rollback output: "Rolling back to previous commit..."
- Show the pipeline marked as FAILED
- SSH into VPS: verify the previous version is still running
- Fix the code, push again, watch successful deployment

### What to Explain
- "This is the most important demo — the safety net catching a bad deploy"
- Walk through the rollback script output line by line
- "Production never went down — the previous version was restored within seconds"
- "The pipeline failed, so you know something went wrong — check the logs"
- This is why health check endpoints exist

### Demo Commands
```bash
# Break health, push
git push origin main
# Watch rollback happen
# SSH in and verify
ssh deploy@vps-ip
curl http://localhost:3000/api/health  # Still works!
git log --oneline -3  # Previous commit is HEAD
```

---

## Segment 8: PR Workflow (3 minutes)

### What to Show
- Create a branch, make a change, push the branch
- Open a PR on GitHub
- Show the CI running on the PR (lint + test only, no deploy)
- Show the green checkmark on the PR

### What to Explain
- PRs only run CI — they never deploy
- This gives you confidence before merging
- "Merge to main triggers the deployment — PR lets you verify first"

---

## Segment 9: Recap and Preview (3 minutes)

### What to Show
- The deployment flow diagram one more time
- Pipeline status badges

### What to Explain
- "You now have a production-grade CI/CD pipeline with automatic rollback"
- Recap: lint → test → deploy → health check → verify (or rollback)
- Part 3 (next lesson): monitoring, backups, hardening, production checklist
- "Infrastructure is built (Part 1), automation is done (Part 2), protection is next (Part 3)"

---

## Production Notes

- **Pre-recording prep**: VPS from Part 1 fully working, GitHub repo ready with the fullstack app
- **Screen layout**: Terminal on left, GitHub Actions on right
- **Font size**: 18px terminal, browser zoomed
- **Critical moments**: First pipeline run completing, rollback demo — let these play out live
- **Timing**: Pipeline runs take 2-4 minutes — explain what is happening during waits
- **Backup plan**: Have a pre-recorded pipeline run clip in case GitHub Actions is slow
- **Most important segment**: The rollback demo (Segment 7) — this is what separates a basic pipeline from a production-ready one
