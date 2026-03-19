# Lesson 41: Git on Linux

## Topic
Installing and configuring Git on Linux, setting up SSH keys for GitHub, working with Git hooks, and implementing push-to-deploy workflows on a VPS.

---

## WHY THIS MATTERS

Every DevOps workflow begins and ends with version control. Git is not just a developer tool — it is the backbone of CI/CD pipelines, infrastructure-as-code, configuration management, and deployment automation. If you cannot use Git confidently on a Linux server, you cannot do DevOps. Period.

On a VPS, Git serves double duty: it tracks your code AND deploys it. Understanding server-side Git — bare repositories, hooks, SSH authentication — separates a developer who "uses Git" from a DevOps engineer who builds deployment pipelines with it.

---

## Story: The Manuscript Revision System

Imagine a 19th-century publishing house in London. Authors submit handwritten manuscripts. Editors mark changes with red ink. But there is a problem — when multiple editors work on the same manuscript, pages get lost, conflicting edits overwrite each other, and nobody knows which version is the "real" one.

One day, a clever clerk named Linus invents a system:

1. **Every manuscript gets a unique seal** (commit hash) — a wax stamp that captures exactly what the document looked like at that moment
2. **Editors work on their own copies** (branches) — they can scribble freely without ruining the master
3. **A master ledger** (the main branch) keeps the authoritative version — only approved changes get merged in
4. **Carbon copies go to the vault** (remote repository) — even if the office burns down, the work survives
5. **When a manuscript is approved, a messenger delivers it to the printer** (push-to-deploy) — the printing press automatically starts when a new version arrives

The publishing house transforms overnight. No more lost pages. No more "which version is correct?" arguments. Every change is tracked, attributed, and reversible.

Git is that system. Your Linux server is both the vault and the printing press.

---

## How Git Works on Linux

```mermaid
graph TD
    A[Working Directory] -->|git add| B[Staging Area]
    B -->|git commit| C[Local Repository]
    C -->|git push| D[Remote Repository - GitHub]
    D -->|git pull| A

    C -->|git branch| E[Feature Branch]
    E -->|git merge| C

    style A fill:#e8f5e9
    style B fill:#fff3e0
    style C fill:#e3f2fd
    style D fill:#fce4ec
    style E fill:#f3e5f5
```

## SSH Key Authentication Flow

```mermaid
sequenceDiagram
    participant Dev as Developer Machine
    participant Server as Linux VPS
    participant GH as GitHub

    Dev->>Server: SSH into VPS
    Server->>Server: Generate SSH keypair
    Server->>GH: Add public key to GitHub
    Server->>GH: git clone via SSH
    GH->>GH: Verify public key
    GH->>Server: Grant access, clone repo
    Server->>Server: Make changes, commit
    Server->>GH: git push (SSH authenticated)
```

## Push-to-Deploy Architecture

```mermaid
graph LR
    A[Developer] -->|git push| B[GitHub]
    B -->|webhook or SSH| C[VPS: Bare Repo]
    C -->|post-receive hook| D[Deploy Script]
    D --> E[Copy to /var/www/app]
    D --> F[Install dependencies]
    D --> G[Restart PM2 / service]

    style A fill:#e8f5e9
    style B fill:#fce4ec
    style C fill:#e3f2fd
    style D fill:#fff3e0
    style E fill:#f3e5f5
    style F fill:#f3e5f5
    style G fill:#f3e5f5
```

---

## Command Reference

### Installing Git

#### SYNTAX
```bash
sudo apt update && sudo apt install git -y
```

#### Verify Installation
```bash
git --version
```

#### OUTPUT
```
git version 2.43.0
```

---

### Configuring Git Identity

#### SYNTAX
```bash
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
```

#### FLAGS
| Flag | Description |
|------|-------------|
| `--global` | Apply to all repositories for this user |
| `--local` | Apply only to current repository (default) |
| `--system` | Apply to all users on the machine |
| `--list` | Show all config settings |
| `--unset` | Remove a config setting |

#### View All Configuration
```bash
git config --list
```

#### OUTPUT
```
user.name=Your Name
user.email=you@example.com
core.editor=vim
init.defaultBranch=main
```

---

### Useful Global Settings

```bash
# Set default branch name to main
git config --global init.defaultBranch main

# Set default editor
git config --global core.editor vim

# Enable colored output
git config --global color.ui auto

# Set pull strategy to rebase (cleaner history)
git config --global pull.rebase true

# Cache credentials for 1 hour
git config --global credential.helper 'cache --timeout=3600'
```

---

### Generating SSH Keys for GitHub

#### SYNTAX
```bash
ssh-keygen -t ed25519 -C "you@example.com"
```

#### FLAGS
| Flag | Description |
|------|-------------|
| `-t ed25519` | Use Ed25519 algorithm (modern, secure) |
| `-t rsa -b 4096` | Alternative: RSA with 4096-bit key |
| `-C "comment"` | Add identifying comment (usually email) |
| `-f /path/to/key` | Specify output file |
| `-N ""` | Set empty passphrase (non-interactive) |

#### Step-by-Step Process
```bash
# 1. Generate the key
ssh-keygen -t ed25519 -C "devops@example.com"
# Press Enter for default location (~/.ssh/id_ed25519)
# Enter passphrase (optional but recommended)

# 2. Start SSH agent
eval "$(ssh-agent -s)"

# 3. Add key to agent
ssh-add ~/.ssh/id_ed25519

# 4. Display public key (copy this to GitHub)
cat ~/.ssh/id_ed25519.pub
```

#### OUTPUT (public key)
```
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHxR3k7M... devops@example.com
```

#### Adding Key to GitHub
1. Go to GitHub.com → Settings → SSH and GPG Keys
2. Click "New SSH Key"
3. Paste the public key
4. Give it a title (e.g., "Production VPS")

#### Test the Connection
```bash
ssh -T git@github.com
```

#### OUTPUT
```
Hi username! You've successfully authenticated, but GitHub does not provide shell access.
```

---

### SSH Config for Multiple Keys

#### SYNTAX — `~/.ssh/config`
```
# Personal GitHub
Host github.com-personal
    HostName github.com
    User git
    IdentityFile ~/.ssh/id_ed25519_personal

# Work GitHub
Host github.com-work
    HostName github.com
    User git
    IdentityFile ~/.ssh/id_ed25519_work
```

#### Usage with Multiple Identities
```bash
# Clone using personal key
git clone git@github.com-personal:username/repo.git

# Clone using work key
git clone git@github.com-work:company/repo.git
```

---

### Essential Git Commands on a Server

#### Cloning a Repository
```bash
git clone git@github.com:username/project.git
cd project
```

#### Checking Status
```bash
git status
```

#### OUTPUT
```
On branch main
Your branch is up to date with 'origin/main'.

Changes not staged for commit:
  (use "git add <file>..." to update what will be committed)

        modified:   server.js

Untracked files:
  (use "git add <file>..." to include in what will be committed)

        config/production.env

no changes added to commit (use "git add" to track)
```

#### Staging and Committing
```bash
# Stage specific files
git add server.js config/production.env

# Stage all changes
git add .

# Commit with message
git commit -m "Add production config and update server"

# Stage and commit in one step (tracked files only)
git commit -am "Quick fix for port binding"
```

#### Pushing and Pulling
```bash
# Push to remote
git push origin main

# Pull latest changes
git pull origin main

# Fetch without merging
git fetch origin
```

---

### Branching Workflow

```bash
# Create and switch to new branch
git checkout -b feature/add-auth

# List branches
git branch -a

# Switch branches
git checkout main

# Merge feature branch
git merge feature/add-auth

# Delete branch after merge
git branch -d feature/add-auth

# Delete remote branch
git push origin --delete feature/add-auth
```

---

### Git Log and History

#### SYNTAX
```bash
git log --oneline --graph --decorate -20
```

#### FLAGS
| Flag | Description |
|------|-------------|
| `--oneline` | Compact one-line format |
| `--graph` | ASCII art branch graph |
| `--decorate` | Show branch/tag names |
| `-n` or `-20` | Limit to n commits |
| `--author="name"` | Filter by author |
| `--since="2024-01-01"` | Filter by date |
| `--stat` | Show files changed per commit |
| `--patch` or `-p` | Show full diff |

#### OUTPUT
```
* a3b4c5d (HEAD -> main, origin/main) Add production config
* f6g7h8i Fix database connection timeout
| * j9k0l1m (feature/auth) Add JWT middleware
|/
* m2n3o4p Initial Express setup
```

---

### Git Stash

```bash
# Stash current changes
git stash

# Stash with a message
git stash save "WIP: fixing auth bug"

# List stashes
git stash list

# Apply most recent stash
git stash pop

# Apply specific stash
git stash apply stash@{2}

# Drop a stash
git stash drop stash@{0}
```

---

### Git Hooks

Git hooks are scripts that run automatically when certain Git events occur. They live in `.git/hooks/` inside every repository.

#### Common Hooks

| Hook | When It Runs | Use Case |
|------|-------------|----------|
| `pre-commit` | Before a commit is created | Lint code, run tests |
| `post-commit` | After a commit is created | Send notifications |
| `pre-push` | Before push to remote | Run full test suite |
| `post-receive` | After remote receives push | Deploy application |
| `prepare-commit-msg` | Before commit message editor | Add ticket numbers |

#### Creating a Pre-Commit Hook
```bash
# Create the hook file
cat > .git/hooks/pre-commit << 'EOF'
#!/bin/bash
echo "Running pre-commit checks..."

# Run linter
npm run lint
if [ $? -ne 0 ]; then
    echo "Linting failed. Fix errors before committing."
    exit 1
fi

# Run tests
npm test
if [ $? -ne 0 ]; then
    echo "Tests failed. Fix tests before committing."
    exit 1
fi

echo "All checks passed!"
exit 0
EOF

# Make it executable
chmod +x .git/hooks/pre-commit
```

#### Creating a Post-Receive Hook (for deployment)
```bash
# On the VPS — inside the bare repository
cat > /home/deploy/app.git/hooks/post-receive << 'EOF'
#!/bin/bash
TARGET="/var/www/myapp"
GIT_DIR="/home/deploy/app.git"
BRANCH="main"

while read oldrev newrev ref
do
    if [ "$ref" = "refs/heads/$BRANCH" ]; then
        echo "Deploying $BRANCH to $TARGET..."
        git --work-tree=$TARGET --git-dir=$GIT_DIR checkout -f $BRANCH

        cd $TARGET
        npm install --production
        pm2 restart myapp

        echo "Deployment complete!"
    fi
done
EOF

chmod +x /home/deploy/app.git/hooks/post-receive
```

---

### Setting Up Push-to-Deploy

#### Step 1: Create a Bare Repository on VPS
```bash
# On the VPS
mkdir -p /home/deploy/app.git
cd /home/deploy/app.git
git init --bare
```

A bare repository has no working directory — it only stores Git data. It is used as a remote target.

#### Step 2: Add the Post-Receive Hook
```bash
cat > /home/deploy/app.git/hooks/post-receive << 'HOOK'
#!/bin/bash
set -e

APP_DIR="/var/www/myapp"
BRANCH="main"

while read oldrev newrev ref
do
    if [ "$ref" = "refs/heads/$BRANCH" ]; then
        echo ">>> Deploying branch $BRANCH..."

        # Checkout latest code
        git --work-tree="$APP_DIR" checkout -f "$BRANCH"

        cd "$APP_DIR"

        # Install dependencies
        echo ">>> Installing dependencies..."
        npm ci --production

        # Run database migrations (if any)
        # npm run migrate

        # Restart application
        echo ">>> Restarting application..."
        pm2 restart ecosystem.config.js --env production

        echo ">>> Deployment successful!"
    else
        echo ">>> Received push to $ref — not deploying."
    fi
done
HOOK

chmod +x /home/deploy/app.git/hooks/post-receive
```

#### Step 3: Add VPS as a Remote on Dev Machine
```bash
# On your development machine
cd ~/projects/myapp
git remote add deploy ssh://deploy@your-vps-ip/home/deploy/app.git
```

#### Step 4: Deploy by Pushing
```bash
# From your dev machine
git push deploy main
```

#### OUTPUT
```
Counting objects: 5, done.
Delta compression using up to 4 threads.
Compressing objects: 100% (3/3), done.
Writing objects: 100% (5/5), 1.23 KiB | 1.23 MiB/s, done.
Total 5 (delta 2), reused 0 (delta 0)
remote: >>> Deploying branch main...
remote: >>> Installing dependencies...
remote: added 145 packages in 3.2s
remote: >>> Restarting application...
remote: [PM2] Applying action restartProcessId on app [myapp](ids: [0])
remote: >>> Deployment successful!
To ssh://your-vps-ip/home/deploy/app.git
   a3b4c5d..f6g7h8i  main -> main
```

---

### Git Tags for Release Versioning

```bash
# Create a lightweight tag
git tag v1.0.0

# Create an annotated tag (recommended)
git tag -a v1.0.0 -m "First production release"

# List tags
git tag -l

# Push tags to remote
git push origin v1.0.0

# Push all tags
git push origin --tags

# Checkout a specific tag
git checkout v1.0.0

# Delete a tag
git tag -d v1.0.0
git push origin --delete v1.0.0
```

---

### .gitignore Best Practices

```bash
cat > .gitignore << 'EOF'
# Dependencies
node_modules/
vendor/

# Environment files (NEVER commit these)
.env
.env.local
.env.production
*.env

# Logs
logs/
*.log
npm-debug.log*

# OS files
.DS_Store
Thumbs.db

# IDE files
.vscode/
.idea/
*.swp
*.swo

# Build output
dist/
build/
*.compiled.*

# Sensitive files
*.pem
*.key
*.cert
credentials.json
EOF
```

---

### Undoing Mistakes

```bash
# Undo last commit but keep changes staged
git reset --soft HEAD~1

# Undo last commit and unstage changes
git reset HEAD~1

# Completely discard last commit and changes (DANGEROUS)
git reset --hard HEAD~1

# Revert a specific commit (creates new commit — safe for shared branches)
git revert abc1234

# Discard changes to a specific file
git checkout -- server.js

# Unstage a file
git reset HEAD server.js
```

---

### Git Aliases for Productivity

```bash
git config --global alias.st status
git config --global alias.co checkout
git config --global alias.br branch
git config --global alias.ci commit
git config --global alias.lg "log --oneline --graph --decorate -20"
git config --global alias.last "log -1 HEAD --stat"
git config --global alias.unstage "reset HEAD --"
git config --global alias.amend "commit --amend --no-edit"
```

#### Usage
```bash
git st          # instead of git status
git co main     # instead of git checkout main
git lg          # pretty log
git last        # last commit details
```

---

### Troubleshooting Common Issues

#### Permission Denied (publickey)
```bash
# Check SSH agent is running
eval "$(ssh-agent -s)"

# Check which keys are loaded
ssh-add -l

# Add your key
ssh-add ~/.ssh/id_ed25519

# Verify correct key for GitHub
ssh -vT git@github.com
```

#### Remote Rejection on Push
```bash
# If remote has changes you don't have
git pull --rebase origin main
git push origin main

# If you need to force push (CAREFUL — rewrites history)
git push --force-with-lease origin main
```

#### Detached HEAD State
```bash
# You checked out a commit directly
# Create a branch from current state
git checkout -b fix-from-detached

# Or return to main
git checkout main
```

#### Large File Issues
```bash
# Find large files in history
git rev-list --objects --all | \
  git cat-file --batch-check='%(objecttype) %(objectname) %(objectsize) %(rest)' | \
  sort -k3 -n -r | head -10

# Use Git LFS for large files
sudo apt install git-lfs
git lfs install
git lfs track "*.zip"
git lfs track "*.tar.gz"
```

---

## Key Takeaways

1. **Install and configure Git first** — `user.name`, `user.email`, and `init.defaultBranch` are essential settings on any server.

2. **SSH keys are non-negotiable** — Never use HTTPS with passwords on a server. Ed25519 keys are the modern standard.

3. **Git hooks automate workflows** — `pre-commit` for quality gates, `post-receive` for deployment. They are just shell scripts.

4. **Push-to-deploy uses bare repositories** — A bare repo on your VPS with a `post-receive` hook gives you one-command deployments.

5. **Never commit secrets** — `.env` files, API keys, and certificates belong in `.gitignore`. Always.

6. **Tags mark releases** — Use annotated tags (`git tag -a v1.0.0 -m "message"`) to mark deployable versions.

7. **Use `--force-with-lease` not `--force`** — It prevents accidentally overwriting someone else's work.

8. **Git is a DevOps foundation** — CI/CD, infrastructure-as-code, GitOps — everything starts with Git on Linux.
