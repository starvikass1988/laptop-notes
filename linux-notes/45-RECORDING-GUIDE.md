# Recording Guide: Lesson 45 — Environment and Secrets Management

## Total Estimated Time: 45–50 minutes

---

## Segment 1: Introduction and Story (5 minutes)

### What to Show
- Title: "Environment and Secrets Management"
- Show a redacted `.env` file on screen

### What to Explain
- Tell the Bank Vault vs Business Card story
- Emphasize: this is a SECURITY lesson wrapped in a configuration lesson
- "One leaked secret can compromise your entire application"
- Show real-world examples: GitHub has a secret scanning feature because this happens so often

### Key Talking Points
- "If your API key is in your Git history, consider it compromised"
- "Today we learn the right way to handle secrets at every stage"

---

## Segment 2: .env Files and dotenv (10 minutes)

### What to Show
- Create a `.env` file with sample variables
- Create a `.env.example` with placeholder values
- Show `.gitignore` with `.env` excluded but `.env.example` included
- Write a simple Node.js app that uses `dotenv`
- Show `process.env` loading the values
- Demonstrate what happens when a required variable is missing

### What to Explain
- `.env` = real secrets, never committed
- `.env.example` = template, always committed
- `dotenv` must be loaded FIRST — before any other imports
- Format rules: no spaces around `=`, quotes for values with spaces
- Environment-specific files: `.env.development`, `.env.production`

### Demo Commands
```bash
# Create project
mkdir env-demo && cd env-demo
npm init -y
npm install dotenv
# Create .env, .env.example, .gitignore
# Create server.js with dotenv
node server.js
```

---

## Segment 3: Validating Environment Variables (5 minutes)

### What to Show
- Add validation code that checks for required variables
- Run the app with a missing variable — show it fail with a clear message
- Show the `envalid` library approach for stricter validation

### What to Explain
- Fail fast: if a secret is missing, crash immediately with a helpful message
- Do not let the app start and then fail mysteriously later
- Type validation: ensure PORT is a number, URLs are valid, etc.
- "5 seconds of validation saves 5 hours of debugging"

---

## Segment 4: GitHub Secrets (10 minutes)

### What to Show
- Go to a GitHub repo → Settings → Secrets and variables → Actions
- Add several secrets: VPS_HOST, VPS_USER, VPS_SSH_KEY, DATABASE_URL
- Show `gh secret set` from terminal as alternative
- Show `gh secret list` — note that values are never displayed
- Open a workflow file — show `${{ secrets.SECRET_NAME }}` syntax
- Run a workflow that uses secrets — show they appear as `***` in logs

### What to Explain
- Repository secrets vs Environment secrets vs Organization secrets
- Environment secrets: staging has one DATABASE_URL, production has another
- Secrets are encrypted at rest, decrypted only during workflow execution
- Even workflow maintainers cannot view secret values after they are set
- Use `gh secret set` for scripted secret management

### Demo Commands
```bash
gh secret set DATABASE_URL --body "postgres://user:pass@host:5432/db"
gh secret list
# Show workflow using secrets
```

---

## Segment 5: systemd EnvironmentFile (10 minutes)

### What to Show
- SSH into VPS
- Create `/etc/myapp/` directory with restricted permissions
- Create the environment file
- Show `chmod 640` and `chown root:www-data`
- Create or modify a systemd service to use `EnvironmentFile=`
- Restart the service
- Verify the app is reading the variables

### What to Explain
- systemd EnvironmentFile is the production standard for VPS deployments
- File permissions: 640 means owner (root) reads/writes, group (app user) reads, others get nothing
- This is more secure than `.env` in the app directory — it is outside the web root
- After editing, you must `daemon-reload` and restart the service
- If using PM2, it inherits the environment from systemd

### Demo Commands
```bash
sudo mkdir -p /etc/myapp
sudo nano /etc/myapp/env
sudo chown root:www-data /etc/myapp/env
sudo chmod 640 /etc/myapp/env
# Edit systemd service to add EnvironmentFile
sudo systemctl daemon-reload
sudo systemctl restart myapp
```

---

## Segment 6: Common Mistakes Demo (5 minutes)

### What to Show
- LIVE DEMO: Accidentally commit a `.env` file, show it in Git history
- Remove it with `git rm --cached .env` — show it is STILL in history
- Show how to search Git history for secrets
- Demo: logging `process.env` and why it is dangerous
- Demo: safe logging with `[SET]`/`[MISSING]` indicators

### What to Explain
- "Once a secret is in Git history, it is there forever (unless you rewrite history)"
- If a secret was ever committed, rotate it immediately
- `git rm --cached` removes from tracking, NOT from history
- Tools like `git-secrets` and GitHub's secret scanning help catch leaks
- Production error handlers should never expose config to clients

---

## Segment 7: Recap and Best Practices (3 minutes)

### What to Show
- Summary comparison table: .env vs GitHub Secrets vs systemd EnvironmentFile
- Quick checklist on screen

### What to Explain
- Development: .env + dotenv
- CI/CD: GitHub Secrets
- Production: systemd EnvironmentFile
- Always: validate at startup, never log secrets, rotate regularly
- Next lesson: backup strategies — protecting your data, not just your secrets

---

## Production Notes

- **Screen layout**: Terminal full screen, browser for GitHub Secrets UI
- **Font size**: 18px minimum
- **Pause points**: After showing .env committed to Git (dramatic moment), after GitHub Secrets demo
- **Common student issues**: Forgetting to add .env to .gitignore before first commit, wrong file permissions on EnvironmentFile
- **Safety**: Use fake/demo secrets in the recording — never show real API keys
- **Pre-recording**: Have a GitHub repo ready with a workflow that uses secrets
