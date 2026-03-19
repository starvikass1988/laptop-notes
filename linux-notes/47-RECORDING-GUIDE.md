# Recording Guide: Lesson 47 — Lab: CI/CD Pipeline

## Total Estimated Time: 55–65 minutes

---

## Segment 1: Introduction and Lab Overview (3 minutes)

### What to Show
- Lab architecture diagram on screen
- GitHub repo ready to go

### What to Explain
- "This is a hands-on lab — we build a real pipeline, then we break it"
- Walk through the architecture: CI (lint + test) → CD (SSH deploy) → Verify (health check)
- Prerequisites recap: VPS from Lesson 43, GitHub Secrets from Lesson 44
- "The breaking part is the most important — failures teach more than successes"

---

## Segment 2: Project Setup (8 minutes)

### What to Show
- Show the project structure (server.js, routes, tests)
- Add the health check endpoint to routes/api.js
- Write the test file (tests/api.test.js)
- Run `npm test` locally to verify tests pass
- Run `npm run lint` locally to verify linter passes
- Show package.json scripts

### What to Explain
- Health check endpoint: every production app needs one — it answers "is the app alive?"
- Tests verify behavior BEFORE deploying — catch bugs in CI, not production
- Run everything locally first — never push untested code expecting the pipeline to catch it

### Demo Commands
```bash
npm test
npm run lint
curl http://localhost:3000/api/health
```

---

## Segment 3: Write the Workflow (12 minutes)

### What to Show
- Create `.github/workflows/deploy.yml` from scratch
- Type the CI job: checkout, setup-node, install, lint, test
- Type the deploy job: SSH action, git pull, npm ci, pm2 reload, health check
- Type the verify job: curl the live endpoint
- Explain `needs: ci` and `if: github.event_name == 'push'`
- Show the rollback logic in the deploy script

### What to Explain
- Three jobs: CI, Deploy, Verify — each has a specific purpose
- `needs` creates a dependency chain — deploy waits for ci
- `if` condition ensures deploy only runs on push to main (not on PRs)
- SSH action: connects to VPS and runs a shell script
- Rollback: save PREV_COMMIT, deploy, health check, revert if failed
- "The deploy script is just what you would type manually — but automated"

---

## Segment 4: First Deployment (10 minutes)

### What to Show
- Commit and push the workflow file
- Switch to browser: GitHub → Actions tab
- Watch the pipeline run LIVE — show each job starting and completing
- Click into each job to show step-by-step logs
- After success: SSH into VPS, run `pm2 status`, curl the endpoint
- Open HTTPS URL in browser to verify

### What to Explain
- First run may take longer due to no cache
- Point out caching: "next time, npm ci will be faster"
- Show the SSH deploy output — "this is what is happening on your server"
- Health check output: HTTP 200 means success
- "Three green checkmarks — your pipeline is working"

### Demo Commands
```bash
git add .github/workflows/deploy.yml
git commit -m "Add CI/CD pipeline"
git push origin main
# Switch to GitHub Actions tab
# After success:
ssh deploy@vps-ip
pm2 status
curl https://your-domain.com/api/health
```

---

## Segment 5: Break the Tests (8 minutes)

### What to Show
- Edit test file to have a wrong assertion
- Push the change
- Watch the CI job FAIL
- Click into the logs — show the exact error message
- Point out: deploy job is SKIPPED
- Fix the test, push again, watch everything pass

### What to Explain
- "This is CI doing its job — protecting production from broken code"
- The deploy job has `needs: ci` — it never runs if CI fails
- Read the error: Jest tells you exactly which test failed and why
- "Your production server is completely untouched — the safety net worked"

---

## Segment 6: Break the SSH Connection (7 minutes)

### What to Show
- Go to GitHub Secrets, modify VPS_SSH_KEY (change one character)
- Push a trivial change to trigger the pipeline
- Watch CI pass, then deploy FAIL
- Show the SSH error in the logs
- Fix the secret, re-run the workflow
- Watch it succeed

### What to Explain
- SSH key issues are the most common pipeline failure
- Error messages: "Permission denied (publickey)", "Connection refused", "Host key verification failed"
- Troubleshooting: check the key is correct, check the user, check the port
- "Re-run failed jobs" button: do not need to push a new commit

---

## Segment 7: Break the Application (7 minutes)

### What to Show
- Add a syntax error to server.js
- Push — watch lint or test fail
- Fix it, push again
- Then: break the health check endpoint (return 500)
- Push — if it gets past CI, watch the rollback happen on the VPS
- Show in VPS logs: rollback to previous commit
- Fix, push, verify

### What to Explain
- Syntax errors are caught by linting — first line of defense
- If something slips past CI, the health check is the last line of defense
- Rollback logic: `git checkout $PREV_COMMIT` restores the previous working version
- "Multiple layers of protection: lint → test → health check → rollback"

---

## Segment 8: Missing Secret Exercise (3 minutes)

### What to Show
- Delete VPS_PORT secret
- Push a change, watch the failure
- Re-add the secret, re-run

### What to Explain
- Missing secrets produce cryptic errors — now you know what to look for
- Always verify all required secrets are set before first pipeline run
- "Secrets are the most common 'it works for me but not in the pipeline' issue"

---

## Segment 9: Recap and Challenges (2 minutes)

### What to Show
- Lab checklist on screen
- Enhancement challenges listed

### What to Explain
- "You now have a production-grade CI/CD pipeline"
- "More importantly, you know how to diagnose and fix failures"
- Challenges: Slack notification, PR comments, branch deploys, manual triggers
- Next lesson: Capstone Part 1 — full-stack infrastructure setup

---

## Production Notes

- **Pre-recording prep**: VPS ready from Lesson 43, GitHub repo with Express app, secrets configured
- **Screen layout**: Terminal on left, GitHub Actions on right (side by side)
- **Font size**: 18px terminal, browser zoomed to 125%
- **Critical timing**: The live pipeline runs take 1-3 minutes — fill time by explaining what each step does
- **Backup plan**: Have screenshots of successful/failed runs in case GitHub is slow or unavailable
- **Energy level**: This is a lab — keep it interactive and energetic, especially during the "break it" sections
- **Common issues**: GitHub Actions runner queue delays, SSH timeout on first connect, npm ci taking too long
