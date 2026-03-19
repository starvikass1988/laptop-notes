# Recording Guide: Lesson 41 — Git on Linux

## Total Estimated Time: 50–60 minutes

---

## Segment 1: Introduction and Story (5 minutes)

### What to Show
- Terminal open on a Linux VPS
- Title slide or text: "Git on Linux — The DevOps Foundation"

### What to Explain
- Why Git on a server is different from Git on your laptop
- Tell the Manuscript Revision System story — relate each part to Git concepts
- Preview: by end of lesson, students will push code from their machine and it auto-deploys on the VPS

### Key Talking Points
- "Every DevOps pipeline starts with Git"
- "Today we go beyond git add/commit — we learn server-side Git"

---

## Segment 2: Installing and Configuring Git (8 minutes)

### What to Show
- Run `sudo apt update && sudo apt install git -y`
- Run `git --version` to verify
- Configure user.name, user.email, defaultBranch
- Show `git config --list`
- Set up useful defaults (color.ui, pull.rebase, core.editor)

### What to Explain
- Why `--global` vs `--local` vs `--system` matters
- Why `init.defaultBranch main` is the modern standard
- Why `pull.rebase true` keeps history clean

### Demo Commands
```bash
sudo apt update && sudo apt install git -y
git --version
git config --global user.name "DevOps Student"
git config --global user.email "student@example.com"
git config --global init.defaultBranch main
git config --global color.ui auto
git config --list
```

---

## Segment 3: SSH Keys for GitHub (10 minutes)

### What to Show
- Generate SSH key with `ssh-keygen -t ed25519`
- Start ssh-agent and add key
- Display public key with `cat`
- Switch to browser: add key to GitHub Settings
- Test with `ssh -T git@github.com`
- Clone a repo using SSH URL

### What to Explain
- Why SSH over HTTPS for servers (no password prompts, automation-friendly)
- Ed25519 vs RSA — why Ed25519 is preferred
- Public key = lock, private key = key (never share private key)
- Passphrase: optional but good practice; ssh-agent caches it
- Show `~/.ssh/config` for multiple GitHub accounts

### Demo Commands
```bash
ssh-keygen -t ed25519 -C "student@example.com"
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/id_ed25519
cat ~/.ssh/id_ed25519.pub
ssh -T git@github.com
git clone git@github.com:username/test-repo.git
```

---

## Segment 4: Essential Git Workflow (10 minutes)

### What to Show
- Clone a repo, make changes, stage, commit, push
- Show `git status` at each step — emphasize reading the output
- Demonstrate branching: create branch, make changes, merge
- Show `git log --oneline --graph --decorate`
- Demonstrate `git stash` for saving work temporarily

### What to Explain
- Working Directory → Staging → Local Repo → Remote Repo flow
- Why we stage before committing (selective commits)
- Branch-based workflow: never commit directly to main
- Reading `git log` output — what HEAD, origin/main mean
- When to use stash (switching context, pulling with local changes)

### Demo Commands
```bash
cd test-repo
echo "Hello DevOps" > README.md
git status
git add README.md
git commit -m "Add README"
git push origin main
git checkout -b feature/add-config
echo "PORT=3000" > config.txt
git add config.txt
git commit -m "Add config file"
git checkout main
git merge feature/add-config
git log --oneline --graph --decorate -10
```

---

## Segment 5: Git Hooks (8 minutes)

### What to Show
- Navigate to `.git/hooks/` and list the sample files
- Create a simple `pre-commit` hook that runs a check
- Demonstrate the hook preventing a bad commit
- Show how to bypass hooks with `--no-verify` (and why you usually should not)

### What to Explain
- Hooks are just shell scripts triggered by Git events
- Client-side hooks: pre-commit, prepare-commit-msg, pre-push
- Server-side hooks: pre-receive, post-receive, update
- Hooks are NOT transferred when you clone — they live in `.git/hooks/`
- For shared hooks, use a `hooks/` directory in the repo and symlink

### Demo Commands
```bash
ls .git/hooks/
cat > .git/hooks/pre-commit << 'EOF'
#!/bin/bash
echo "Running pre-commit check..."
if grep -r "TODO" *.js 2>/dev/null; then
    echo "ERROR: Found TODO comments. Please resolve before committing."
    exit 1
fi
echo "Pre-commit check passed!"
EOF
chmod +x .git/hooks/pre-commit
# Show it triggering
```

---

## Segment 6: Push-to-Deploy (12 minutes)

### What to Show
- Create a bare repository on VPS with `git init --bare`
- Explain the difference between bare and regular repos
- Create the `post-receive` hook script
- Add VPS as a remote on local machine
- Push and watch the deployment happen in real time

### What to Explain
- Bare repo = no working directory, just Git data — used as a remote target
- post-receive hook fires AFTER the push is accepted
- The hook checks out code to the deployment directory
- Then runs npm install and restarts the app
- This is the simplest form of CI/CD — no external services needed

### Demo Commands
```bash
# On VPS
mkdir -p /home/deploy/myapp.git
cd /home/deploy/myapp.git
git init --bare
# Create post-receive hook (show full script)
chmod +x hooks/post-receive

# On local machine
git remote add deploy ssh://deploy@vps-ip/home/deploy/myapp.git
git push deploy main
# Watch deployment output
```

### Key Points to Emphasize
- "This is YOUR deployment pipeline — no GitHub Actions, no Jenkins, just Git"
- Show the output streaming back as the hook runs
- Verify the app is running after deploy

---

## Segment 7: Tags, .gitignore, and Undoing Mistakes (5 minutes)

### What to Show
- Create annotated tags for versioning
- Show a well-structured `.gitignore` file
- Demonstrate `git reset`, `git revert`, and the difference
- Show `git checkout -- filename` for discarding changes

### What to Explain
- Tags mark release points — use them to know what is deployed
- `.gitignore` prevents secrets from being committed
- `reset` rewrites history (local only), `revert` creates a new commit (safe for shared)
- "When in doubt, use revert — it is always safe"

---

## Segment 8: Recap and Preview (2 minutes)

### What to Show
- Quick summary slide or terminal notes

### What to Explain
- Today: Git installed, SSH keys set up, hooks created, push-to-deploy working
- "You now have a manual deployment pipeline — push and it deploys"
- Next lesson: Docker basics — containerizing applications on Linux
- The push-to-deploy pattern we learned today will evolve into full CI/CD with GitHub Actions in Lesson 44

---

## Production Notes

- **Screen layout**: Terminal full screen, browser for GitHub SSH key setup
- **Font size**: 18px minimum in terminal
- **Pause points**: After SSH key generation, after first push-to-deploy
- **Common student issues**: SSH key permissions (should be 600), agent not running, wrong remote URL
- **Backup plan**: Have a pre-configured SSH key ready in case keygen demo has issues
