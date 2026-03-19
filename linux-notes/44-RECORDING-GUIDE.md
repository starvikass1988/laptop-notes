# Recording Guide: Lesson 44 — CI/CD with GitHub Actions

## Total Estimated Time: 50–60 minutes

---

## Segment 1: Introduction and Story (5 minutes)

### What to Show
- Title: "CI/CD with GitHub Actions"
- Pipeline diagram: push -> build -> test -> deploy -> VPS
- Open GitHub.com showing a repository

### What to Explain
- Tell the Automated Printing Press story
- Define CI (catch bugs automatically) and CD (deploy automatically)
- "Last lesson you deployed manually. Today we automate that entire process."
- Show the pain: imagine doing git pull, npm install, pm2 restart 10 times a day

### Key Talking Points
- "CI/CD is not optional in modern DevOps — it is expected"
- "GitHub Actions is free and built into GitHub — no extra tools needed"

---

## Segment 2: GitHub Actions Fundamentals (8 minutes)

### What to Show
- Navigate to `.github/workflows/` in a repo
- Show a simple workflow file
- Explain each section: name, on, jobs, steps
- Show the Actions tab on GitHub — where runs appear

### What to Explain
- Workflow = the YAML file (recipe)
- Event/Trigger = what starts it (push, PR, schedule)
- Job = a group of steps running on one machine
- Step = one command or action
- Runner = the VM that executes everything (ubuntu-latest)
- Walk through the YAML hierarchy: on -> jobs -> steps

### Visual Aid
- Draw the hierarchy on screen or show a diagram
- Point to each section in the YAML as you explain it

---

## Segment 3: Write a CI Workflow (10 minutes)

### What to Show
- Create `.github/workflows/ci.yml` from scratch
- Type each section, explaining as you go
- Push the workflow file to GitHub
- Go to the Actions tab — watch it run LIVE
- Show it passing (green checkmark)
- Intentionally break a test, push, watch it fail (red X)
- Fix the test, push again, watch it pass

### What to Explain
- `uses: actions/checkout@v4` — checks out your code
- `uses: actions/setup-node@v4` — installs Node.js on the runner
- `cache: 'npm'` — speeds up future runs
- `npm ci` — deterministic install from lock file
- Each step runs sequentially; if one fails, later steps are skipped
- Show the log output for each step

### Demo Commands
```bash
mkdir -p .github/workflows
nano .github/workflows/ci.yml
# Write the CI workflow
git add .github/workflows/ci.yml
git commit -m "Add CI pipeline"
git push origin main
# Switch to browser — watch Actions tab
```

---

## Segment 4: Set Up GitHub Secrets (5 minutes)

### What to Show
- Go to repo Settings -> Secrets and variables -> Actions
- Add VPS_HOST, VPS_USER, VPS_SSH_KEY, VPS_PORT
- Show how to generate a deploy key on local machine
- Demonstrate that secrets are masked in logs

### What to Explain
- Secrets are encrypted at rest, decrypted only during workflow execution
- They appear as `***` in logs — never exposed
- Use a dedicated SSH key for GitHub Actions (not your personal key)
- Repository secrets vs Environment secrets vs Organization secrets

### Demo Commands
```bash
# On local machine
ssh-keygen -t ed25519 -C "github-actions-deploy" -f ~/.ssh/github_deploy_key
cat ~/.ssh/github_deploy_key  # Copy this to VPS_SSH_KEY secret
ssh-copy-id -i ~/.ssh/github_deploy_key.pub deploy@vps-ip
```

---

## Segment 5: Write the Deploy Workflow (12 minutes)

### What to Show
- Create `.github/workflows/deploy.yml`
- Two jobs: build-and-test, then deploy
- Use `needs: build-and-test` for sequential execution
- Use `appleboy/ssh-action` for SSH deploy
- Push the workflow
- Watch the full pipeline: build -> test -> deploy
- SSH into VPS and verify the deployment happened
- Show the app responding to requests

### What to Explain
- `needs` keyword creates job dependencies
- `secrets.VPS_HOST` references the secrets you just created
- The SSH action connects to your VPS and runs commands
- The deploy script: git pull, npm ci, pm2 reload
- Health check: verify the app is actually working after deploy
- "This is the same thing you did manually in Lesson 43, but now it is automated"

### Demo Commands
```bash
nano .github/workflows/deploy.yml
# Write the deploy workflow
git add .github/workflows/deploy.yml
git commit -m "Add deployment pipeline"
git push origin main
# Watch Actions tab — see both jobs run
# SSH into VPS, verify
curl https://api.example.com/api/health
```

---

## Segment 6: Advanced Patterns (8 minutes)

### What to Show
- Add rollback logic to the deploy script
- Show matrix strategy (test across Node.js versions)
- Show conditional steps with `if:`
- Show `workflow_dispatch` for manual triggers
- Demonstrate triggering a manual deploy from GitHub UI

### What to Explain
- Rollback: save current commit hash, deploy, health check, revert if failed
- Matrix: run tests on Node 18, 20, 22 in parallel — catch version-specific bugs
- Conditionals: deploy only from main, different behavior for PRs vs pushes
- Manual triggers: useful for production deploys that need human approval
- Status badges: add to README for visibility

### Demo
```yaml
# Show the rollback script in action
# Show matrix running 3 parallel jobs
# Trigger workflow_dispatch from the UI
```

---

## Segment 7: Debugging and Best Practices (5 minutes)

### What to Show
- A failed workflow run — walk through the error logs
- Show how to re-run a failed job
- Show `gh run list` and `gh run view` from terminal
- Show the workflow status badge in a README

### What to Explain
- Read the logs carefully — GitHub Actions tells you exactly what failed
- Each step expands to show full output
- Re-run options: re-run all jobs vs re-run failed jobs
- Best practices: pin action versions, use caching, keep secrets minimal
- Never echo secrets in scripts (they are masked, but be careful)

---

## Segment 8: Recap and Preview (2 minutes)

### What to Show
- The full pipeline diagram one more time
- The green checkmarks in the Actions tab

### What to Explain
- "You now have a fully automated pipeline: push code, it tests, it deploys"
- Compare: manual deploy (Lesson 43) vs automated deploy (this lesson)
- Next lesson: environment and secrets management — going deeper on how to handle .env files, GitHub Secrets, and systemd environment config

---

## Production Notes

- **Pre-recording prep**: Have a GitHub repo with a working Express app, VPS already set up from Lesson 43
- **Screen layout**: Terminal on left, browser (GitHub) on right
- **Font size**: 18px in terminal, zoom browser to 125%
- **Critical moments**: The first workflow run completing live — let it run and show real-time output
- **Timing**: The deploy step takes 30-60 seconds; fill time by explaining what is happening
- **Backup plan**: Have a pre-recorded screen capture of a successful pipeline run in case of network issues during live demo
