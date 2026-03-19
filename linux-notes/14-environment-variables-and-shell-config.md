# File 14: Environment Variables and Shell Configuration

**Topic:** export, PATH, .bashrc, .profile, source, alias — configuring your shell environment

**WHY THIS MATTERS:** Environment variables control how every program on your system behaves — from which Python version runs, to where your database connects, to which cloud region your CLI targets. Misconfigured environments are behind countless "it works on my machine" bugs. Understanding shell startup files means you can customize any server in seconds.

---

## Story: The Office Noticeboard

Imagine a large IT company office in Hyderabad's HITEC City. The office has a system of noticeboards that every employee can read:

**The Building Noticeboard (System Environment Variables):** Mounted in the lobby, visible to everyone who enters — the office address, emergency numbers, WiFi password, cafeteria timings. These are set by the building management and every tenant sees them. In Linux, these are system-wide variables set in `/etc/environment` or `/etc/profile`.

**The Department Noticeboard (User Profile):** Each department — Engineering, HR, Marketing — has its own board. When you join the Engineering department, you automatically see their board: the Git server URL, deployment procedures, team Slack channel. In Linux, this is your `~/.profile` or `~/.bash_profile` — loaded once when you "enter" (login).

**Your Desk Sticky Notes (Shell Variables):** Your personal reminders — your current project name, your preferred editor, shortcuts you use daily. These are only on YOUR desk; nobody else sees them. In Linux, these are unexported shell variables and aliases in `~/.bashrc`.

**The key insight:** When you `export` a sticky note, you're photocopying it and handing it to every person (child process) you send on an errand. Without `export`, your note stays on your desk and your errands (child processes) can't see it.

---

## Shell Startup File Flow

```mermaid
flowchart TD
    A{Login Shell?} -->|Yes| B[/etc/profile]
    A -->|No| F[~/.bashrc]

    B --> C[/etc/profile.d/*.sh]
    C --> D{~/.bash_profile exists?}
    D -->|Yes| E[~/.bash_profile]
    D -->|No| D2{~/.bash_login exists?}
    D2 -->|Yes| E2[~/.bash_login]
    D2 -->|No| E3[~/.profile]

    E --> G[Shell Ready]
    E2 --> G
    E3 --> G

    F --> G

    H["Note: ~/.bash_profile<br/>often sources ~/.bashrc<br/>so both get loaded for<br/>login shells too"]

    style A fill:#f9f,stroke:#333
    style G fill:#9f9,stroke:#333
    style H fill:#ffe,stroke:#999,stroke-dasharray: 5 5
```

### Login Shell vs Non-Login Shell

```
LOGIN SHELL (reads ~/.profile or ~/.bash_profile):
  - SSH into a server: ssh user@server
  - First terminal in some desktop environments
  - su - username (note the dash!)
  - Console login (tty1-tty6)

NON-LOGIN SHELL (reads ~/.bashrc):
  - Opening a new terminal tab in GUI (Ubuntu desktop)
  - Running bash inside an existing shell
  - Scripts (#!/bin/bash)
  - su username (no dash)

HOW TO CHECK:
  echo $0
  # -bash  → login shell (note the leading dash)
  # bash   → non-login shell
```

---

## Section 1: Environment Variables — The Basics

### Viewing Environment Variables

```bash
SYNTAX:
  env                     # Show all environment variables
  printenv                # Same as env
  printenv <VAR_NAME>     # Show one specific variable
  echo $VAR_NAME          # Show one variable (shell expansion)
  set                     # Show ALL variables (env + shell + functions)

EXAMPLE:
  echo $HOME

EXPECTED OUTPUT:
  /home/devops

  echo $USER

EXPECTED OUTPUT:
  devops

  echo $SHELL

EXPECTED OUTPUT:
  /bin/bash

  echo $PWD

EXPECTED OUTPUT:
  /home/devops
```

### Important Built-in Variables

```bash
# Show all the important ones at once
echo "User:    $USER"
echo "Home:    $HOME"
echo "Shell:   $SHELL"
echo "Path:    $PATH"
echo "PWD:     $PWD"
echo "Editor:  $EDITOR"
echo "Lang:    $LANG"
echo "Term:    $TERM"
echo "Hostname:$(hostname)"

EXPECTED OUTPUT:
  User:    devops
  Home:    /home/devops
  Shell:   /bin/bash
  Path:    /usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
  PWD:     /home/devops
  Editor:  (might be empty)
  Lang:    en_US.UTF-8
  Term:    xterm-256color
  Hostname:server01
```

### Common Environment Variables Reference

```
| Variable     | Purpose                              | Example Value                    |
|-------------|--------------------------------------|----------------------------------|
| HOME        | User's home directory                | /home/devops                     |
| USER        | Current username                     | devops                           |
| SHELL       | Default shell                        | /bin/bash                        |
| PATH        | Directories to search for commands   | /usr/local/bin:/usr/bin:/bin     |
| PWD         | Current working directory            | /home/devops/projects            |
| OLDPWD      | Previous working directory           | /home/devops                     |
| EDITOR      | Default text editor                  | vim                              |
| LANG        | Language/locale setting              | en_US.UTF-8                      |
| TERM        | Terminal type                        | xterm-256color                   |
| PS1         | Prompt string                        | \u@\h:\w$                        |
| HISTSIZE    | Number of commands in history        | 1000                             |
| HISTFILE    | Where history is saved               | /home/devops/.bash_history       |
| HOSTNAME    | Machine's hostname                   | server01                         |
| LOGNAME     | Login name                           | devops                           |
| DISPLAY     | X11 display (GUI)                    | :0                               |
| SSH_CLIENT  | SSH connection info                  | 192.168.1.5 54321 22             |
```

---

## Section 2: Setting Variables

### Shell Variables (Local — Not Inherited by Child Processes)

```bash
SYNTAX:
  VARIABLE_NAME=value          # No spaces around =

EXAMPLE:
  GREETING="Hello World"
  echo $GREETING

EXPECTED OUTPUT:
  Hello World

  # IMPORTANT: This variable is LOCAL to this shell
  bash -c 'echo $GREETING'     # Run a child process

EXPECTED OUTPUT:
  (empty — child process can't see it!)
```

### Environment Variables (Exported — Inherited by Children)

```bash
SYNTAX:
  export VARIABLE_NAME=value
  # OR:
  VARIABLE_NAME=value
  export VARIABLE_NAME

EXAMPLE:
  export GREETING="Hello World"
  bash -c 'echo $GREETING'

EXPECTED OUTPUT:
  Hello World    ← Now the child process CAN see it!
```

### The Difference Visualized

```bash
# Shell variable (local only)
MY_VAR="I am local"
echo $MY_VAR                    # Works in current shell
bash -c 'echo "Child sees: $MY_VAR"'    # Empty — not inherited

EXPECTED OUTPUT:
  I am local
  Child sees:

# Environment variable (exported)
export MY_VAR="I am exported"
bash -c 'echo "Child sees: $MY_VAR"'    # Works in child!

EXPECTED OUTPUT:
  Child sees: I am exported
```

### Unsetting Variables

```bash
SYNTAX:
  unset VARIABLE_NAME

EXAMPLE:
  export TEST_VAR="temporary"
  echo $TEST_VAR

EXPECTED OUTPUT:
  temporary

  unset TEST_VAR
  echo $TEST_VAR

EXPECTED OUTPUT:
  (empty)
```

---

## Section 3: The PATH Variable — The Most Important Variable

### What PATH Does

When you type a command like `node` or `python3`, the shell doesn't search your entire filesystem. It only looks in the directories listed in `$PATH`, from left to right.

```bash
echo $PATH

EXPECTED OUTPUT:
  /usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# See it more clearly:
echo $PATH | tr ':' '\n'

EXPECTED OUTPUT:
  /usr/local/sbin
  /usr/local/bin
  /usr/sbin
  /usr/bin
  /sbin
  /bin
```

### How Command Resolution Works

```bash
# When you type "python3", the shell searches:
# 1. /usr/local/sbin/python3  — not found, next
# 2. /usr/local/bin/python3   — not found, next
# 3. /usr/sbin/python3        — not found, next
# 4. /usr/bin/python3         — FOUND! Execute this one.

# You can verify with 'which':
which python3

EXPECTED OUTPUT:
  /usr/bin/python3

# Or 'type' for more detail:
type python3

EXPECTED OUTPUT:
  python3 is /usr/bin/python3
```

### Adding to PATH

```bash
SYNTAX:
  export PATH="$PATH:/new/directory"          # Add to END
  export PATH="/new/directory:$PATH"          # Add to BEGINNING (higher priority)

EXAMPLE:
  # Add your own scripts directory
  mkdir -p ~/bin
  export PATH="$HOME/bin:$PATH"

  echo $PATH | tr ':' '\n' | head -3

EXPECTED OUTPUT:
  /home/devops/bin       ← Now first in the search order!
  /usr/local/sbin
  /usr/local/bin

  # Create a custom command
  cat > ~/bin/hello << 'EOF'
#!/bin/bash
echo "Hello from my custom command!"
EOF
  chmod +x ~/bin/hello

  # Now you can run it from anywhere:
  hello

EXPECTED OUTPUT:
  Hello from my custom command!
```

### Common PATH Additions for DevOps

```bash
# Node.js (nvm)
export PATH="$HOME/.nvm/versions/node/v20.11.0/bin:$PATH"

# Go
export PATH="/usr/local/go/bin:$PATH"
export PATH="$HOME/go/bin:$PATH"

# Rust (cargo)
export PATH="$HOME/.cargo/bin:$PATH"

# Python (pip user installs)
export PATH="$HOME/.local/bin:$PATH"

# Homebrew on macOS
export PATH="/opt/homebrew/bin:$PATH"

# Custom scripts
export PATH="$HOME/bin:$PATH"
```

---

## Section 4: Shell Configuration Files

### ~/.bashrc — Your Personal Shell Settings

```bash
# View your current .bashrc
cat ~/.bashrc

# Common things to add to .bashrc:

# ---- Custom Aliases ----
alias ll='ls -alh'
alias la='ls -A'
alias ..='cd ..'
alias ...='cd ../..'
alias gs='git status'
alias gp='git pull'
alias dc='docker-compose'
alias k='kubectl'

# ---- Custom PATH ----
export PATH="$HOME/bin:$HOME/.local/bin:$PATH"

# ---- Default Editor ----
export EDITOR=vim
export VISUAL=vim

# ---- History Settings ----
export HISTSIZE=10000
export HISTFILESIZE=20000
export HISTCONTROL=ignoredups:erasedups   # No duplicate entries
shopt -s histappend                        # Append, don't overwrite

# ---- Custom Prompt (PS1) ----
export PS1='\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ '

# ---- Application-Specific ----
export NODE_ENV=development
export MONGO_URI="mongodb://localhost:27017/myapp"
```

### ~/.profile or ~/.bash_profile — Login Shell Settings

```bash
# ~/.profile is loaded once at login
# Typically used for:
# - Environment variables that should be set once
# - PATH modifications

# Common ~/.profile content:
# ---- Source .bashrc if it exists ----
if [ -f "$HOME/.bashrc" ]; then
    . "$HOME/.bashrc"
fi

# ---- User-specific PATH ----
if [ -d "$HOME/bin" ]; then
    PATH="$HOME/bin:$PATH"
fi

if [ -d "$HOME/.local/bin" ]; then
    PATH="$HOME/.local/bin:$PATH"
fi

# ---- Environment variables ----
export JAVA_HOME="/usr/lib/jvm/java-17-openjdk-amd64"
export GOPATH="$HOME/go"
```

### System-Wide Configuration Files

```bash
# These affect ALL users:

# /etc/environment — Simple KEY=VALUE pairs (not a script!)
cat /etc/environment

EXPECTED OUTPUT:
  PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

# /etc/profile — Login shell script for all users
# (Usually sources everything in /etc/profile.d/)

# /etc/profile.d/*.sh — Drop-in scripts
ls /etc/profile.d/

EXPECTED OUTPUT:
  bash_completion.sh
  01-locale-fix.sh
  apps-bin-path.sh
  ...

# /etc/bash.bashrc — System-wide .bashrc
```

---

## Section 5: The source Command (and Its Alias `.`)

### Why You Need source

```bash
# When you edit .bashrc, changes don't take effect immediately.
# Opening a NEW terminal will load the updated .bashrc.
# But to apply changes to your CURRENT terminal:

SYNTAX:
  source <file>
  . <file>              # The dot is a shorthand for source

EXAMPLE:
  # Edit .bashrc (add a new alias)
  echo 'alias myip="curl -s ifconfig.me"' >> ~/.bashrc

  # This WON'T work yet:
  myip
  EXPECTED OUTPUT:
    bash: myip: command not found

  # Source the file to apply changes:
  source ~/.bashrc

  # NOW it works:
  myip
  EXPECTED OUTPUT:
    203.0.113.45
```

### How source Differs from Running a Script

```bash
# Running a script creates a CHILD process (subshell)
# Variables set inside don't affect the parent

cat > /tmp/setvars.sh << 'EOF'
#!/bin/bash
export MY_PROJECT="awesome-app"
echo "Set MY_PROJECT=$MY_PROJECT"
EOF
chmod +x /tmp/setvars.sh

# Running it as a script (child process):
/tmp/setvars.sh
echo $MY_PROJECT

EXPECTED OUTPUT:
  Set MY_PROJECT=awesome-app
  (empty — variable was set in child, not in parent!)

# Sourcing it (same process):
source /tmp/setvars.sh
echo $MY_PROJECT

EXPECTED OUTPUT:
  Set MY_PROJECT=awesome-app
  awesome-app    ← Now it's set in the current shell!
```

---

## Section 6: Aliases — Command Shortcuts

### Creating Aliases

```bash
SYNTAX:
  alias name='command'
  alias name='command --with --flags'
  unalias name                      # Remove an alias
  alias                             # List all aliases

EXAMPLES:
  # Navigation
  alias ..='cd ..'
  alias ...='cd ../..'
  alias home='cd ~'

  # Safety nets
  alias rm='rm -i'                  # Always ask before deleting
  alias cp='cp -i'                  # Always ask before overwriting
  alias mv='mv -i'                  # Always ask before overwriting

  # Listing
  alias ll='ls -alh --color=auto'
  alias la='ls -A --color=auto'
  alias lt='ls -alht --color=auto'  # Sort by time

  # Git shortcuts
  alias gs='git status'
  alias ga='git add'
  alias gc='git commit'
  alias gp='git push'
  alias gl='git log --oneline -10'
  alias gd='git diff'

  # Docker shortcuts
  alias dps='docker ps'
  alias dpa='docker ps -a'
  alias di='docker images'
  alias dc='docker-compose'
  alias dcu='docker-compose up -d'
  alias dcd='docker-compose down'

  # Kubernetes shortcuts
  alias k='kubectl'
  alias kgp='kubectl get pods'
  alias kgs='kubectl get services'
  alias kgn='kubectl get nodes'

  # System
  alias ports='sudo lsof -i -P -n | grep LISTEN'
  alias meminfo='free -h'
  alias diskinfo='df -h | grep -v tmpfs'
  alias myip='curl -s ifconfig.me && echo'
```

### Using Aliases

```bash
  # After defining aliases:
  ll

  EXPECTED OUTPUT:
    total 12K
    drwxr-xr-x 3 devops devops 4.0K Mar 19 11:00 .
    drwxr-xr-x 5 root   root   4.0K Mar 14 10:00 ..
    -rw-r--r-- 1 devops devops  220 Mar 14 10:00 .bash_logout
    -rw-r--r-- 1 devops devops 3.7K Mar 19 11:30 .bashrc
    -rw-r--r-- 1 devops devops  807 Mar 14 10:00 .profile

  # See what an alias expands to:
  type ll

  EXPECTED OUTPUT:
    ll is aliased to 'ls -alh --color=auto'

  # Bypass an alias temporarily (use the real command):
  \rm file.txt           # Backslash ignores the alias
  command rm file.txt    # 'command' builtin ignores aliases
```

### Making Aliases Permanent

```bash
# Aliases defined in the terminal are TEMPORARY (gone after you close the terminal)
# To make them permanent, add them to ~/.bashrc:

echo "alias ll='ls -alh --color=auto'" >> ~/.bashrc
source ~/.bashrc

# Better approach: create a dedicated alias file
cat > ~/.bash_aliases << 'EOF'
# Navigation
alias ..='cd ..'
alias ...='cd ../..'

# Git
alias gs='git status'
alias gp='git push'

# Docker
alias dps='docker ps'
alias dc='docker-compose'
EOF

# Then in ~/.bashrc, add:
echo '
if [ -f ~/.bash_aliases ]; then
    . ~/.bash_aliases
fi
' >> ~/.bashrc

source ~/.bashrc
```

---

## Section 7: Custom Functions (Beyond Aliases)

When aliases aren't enough (you need arguments or logic), use shell functions.

```bash
# Create a function to make a directory and cd into it
mkcd() {
    mkdir -p "$1" && cd "$1"
}

# Usage:
mkcd /tmp/my-new-project

EXPECTED OUTPUT:
  (You're now in /tmp/my-new-project)
  pwd
  /tmp/my-new-project
```

```bash
# Function to extract any archive
extract() {
    if [ -f "$1" ]; then
        case "$1" in
            *.tar.bz2) tar xjf "$1"   ;;
            *.tar.gz)  tar xzf "$1"   ;;
            *.tar.xz)  tar xJf "$1"   ;;
            *.bz2)     bunzip2 "$1"    ;;
            *.gz)      gunzip "$1"     ;;
            *.tar)     tar xf "$1"     ;;
            *.zip)     unzip "$1"      ;;
            *.7z)      7z x "$1"       ;;
            *)         echo "Unknown archive format: $1" ;;
        esac
    else
        echo "File not found: $1"
    fi
}
```

```bash
# Function to show top N processes by CPU
topcpu() {
    local n=${1:-5}
    ps aux --sort=-%cpu | head -$((n + 1))
}

# Usage:
topcpu 3

EXPECTED OUTPUT:
  USER       PID %CPU %MEM    VSZ   RSS TTY      STAT START   TIME COMMAND
  mongodb   1234  2.3  8.5 987654 345678 ?       Sl   Mar14  45:23 /usr/bin/mongod
  mysql     5678  1.1  4.2 567890 171234 ?       Sl   Mar14  23:45 /usr/sbin/mysqld
  www-data  9012  0.5  2.1 456789  87654 ?       S    10:30   1:23 nginx: worker
```

```bash
# Add functions to ~/.bashrc to make them permanent
cat >> ~/.bashrc << 'FUNCTIONS'

# Make directory and cd into it
mkcd() {
    mkdir -p "$1" && cd "$1"
}

# Quick git add, commit, push
gacp() {
    git add -A && git commit -m "$1" && git push
}

FUNCTIONS

source ~/.bashrc
```

---

## Section 8: Practical DevOps Environment Setup

### Setting Up a New Server

```bash
#!/bin/bash
# Server environment setup script

# ---- Add to ~/.bashrc ----
cat >> ~/.bashrc << 'BASHRC'

# ============================================
# DevOps Environment Configuration
# ============================================

# -- History --
export HISTSIZE=50000
export HISTFILESIZE=100000
export HISTCONTROL=ignoredups:erasedups
export HISTTIMEFORMAT="%Y-%m-%d %H:%M:%S  "
shopt -s histappend

# -- Default Programs --
export EDITOR=vim
export VISUAL=vim
export PAGER=less

# -- PATH --
export PATH="$HOME/bin:$HOME/.local/bin:$PATH"

# -- Aliases --
alias ll='ls -alh --color=auto'
alias la='ls -A --color=auto'
alias ..='cd ..'
alias ...='cd ../..'
alias gs='git status'
alias gp='git pull'
alias ports='sudo ss -tlnp'
alias meminfo='free -h'
alias diskinfo='df -h | grep -v tmpfs'
alias myip='curl -s ifconfig.me && echo'
alias reload='source ~/.bashrc && echo "bashrc reloaded"'

# -- Functions --
mkcd() { mkdir -p "$1" && cd "$1"; }

# -- Custom Prompt with Git Branch --
parse_git_branch() {
    git branch 2>/dev/null | sed -e '/^[^*]/d' -e 's/* \(.*\)/ (\1)/'
}
export PS1='\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[33m\]$(parse_git_branch)\[\033[00m\]\$ '

BASHRC

source ~/.bashrc
echo "Environment configured!"
```

### Application-Specific Environment Variables

```bash
# Node.js application
export NODE_ENV=production
export PORT=3000
export MONGO_URI="mongodb://db-server:27017/myapp"
export JWT_SECRET="your-secret-key"
export LOG_LEVEL="info"

# AWS CLI
export AWS_DEFAULT_REGION="ap-south-1"
export AWS_PROFILE="production"

# Docker
export DOCKER_BUILDKIT=1
export COMPOSE_DOCKER_CLI_BUILD=1

# Kubernetes
export KUBECONFIG="$HOME/.kube/config"
```

### Using .env Files (The Modern Approach)

```bash
# .env file (DO NOT commit to git!)
cat > /opt/myapp/.env << 'EOF'
DB_HOST=prod-db.example.com
DB_PORT=5432
DB_NAME=myapp
DB_USER=appuser
DB_PASS=supersecret
REDIS_URL=redis://cache.example.com:6379
API_KEY=abc123def456
EOF

# Load .env file into current shell
set -a                    # Automatically export all variables
source /opt/myapp/.env
set +a                    # Stop auto-exporting

# Or load with a function in .bashrc:
loadenv() {
    if [ -f "$1" ]; then
        set -a
        source "$1"
        set +a
        echo "Loaded environment from $1"
    else
        echo "File not found: $1"
    fi
}

# Usage:
loadenv /opt/myapp/.env
```

---

## Section 9: Debugging Environment Issues

### Common Troubleshooting Commands

```bash
# Check if a variable is set
echo ${MY_VAR:-"NOT SET"}

EXPECTED OUTPUT (if not set):
  NOT SET

EXPECTED OUTPUT (if set to "hello"):
  hello

# Check which file sets a variable
grep -rn "PATH" ~/.bashrc ~/.profile ~/.bash_profile /etc/profile /etc/environment 2>/dev/null

# Check if a command is an alias, function, or binary
type -a python3

EXPECTED OUTPUT:
  python3 is /usr/bin/python3

type -a ls

EXPECTED OUTPUT:
  ls is aliased to 'ls --color=auto'
  ls is /usr/bin/ls

# See the full environment a command would receive
env | sort | less

# Check shell options
shopt | grep histappend

EXPECTED OUTPUT:
  histappend      on
```

### Common Problems and Fixes

```bash
# Problem: "command not found" after installing something
# Fix: Check if it's in PATH
which node              # Where is it?
echo $PATH             # Is that directory in PATH?
# Add to PATH if needed:
export PATH="/usr/local/bin/node:$PATH"

# Problem: Changes to .bashrc not taking effect
# Fix: Source the file!
source ~/.bashrc

# Problem: Variable set in script but not available after
# Fix: Source the script instead of running it
source ./setup.sh      # NOT: ./setup.sh

# Problem: Environment variable with spaces
# Wrong:
export MY_VAR=Hello World        # "World" becomes a separate command!
# Right:
export MY_VAR="Hello World"      # Quotes preserve the space

# Problem: PS1 prompt broken after editing
# Fix: Restore default
export PS1='\u@\h:\w\$ '
```

---

## Section 10: Practice Exercises

### Exercise 1: Variable Scoping

```bash
# 1. Set a shell variable
MY_COLOR="blue"
echo "In current shell: $MY_COLOR"

# 2. Try to access it in a child process
bash -c 'echo "In child: $MY_COLOR"'
# (Should be empty)

# 3. Export it and try again
export MY_COLOR
bash -c 'echo "In child: $MY_COLOR"'
# (Should show "blue")

# 4. Unset it
unset MY_COLOR
echo "After unset: ${MY_COLOR:-GONE}"
```

### Exercise 2: Customize Your Prompt

```bash
# Basic prompt with username, host, directory
export PS1='\u@\h:\w\$ '

# Colored prompt
export PS1='\[\033[32m\]\u@\h\[\033[0m\]:\[\033[34m\]\w\[\033[0m\]\$ '

# Prompt with timestamp
export PS1='[\t] \u@\h:\w\$ '

# Prompt with git branch (add the parse_git_branch function first)
export PS1='\u@\h:\w$(parse_git_branch)\$ '
```

### Exercise 3: Build a .bashrc from Scratch

```bash
# 1. Back up your current .bashrc
cp ~/.bashrc ~/.bashrc.backup

# 2. Add 5 useful aliases
# 3. Set EDITOR and HISTSIZE
# 4. Add ~/bin to PATH
# 5. Create one useful function
# 6. Source it and test everything
# 7. Open a new terminal to verify persistence
```

---

## Key Takeaways

1. **Shell variables are local; `export` makes them global** — a variable without `export` is invisible to child processes (scripts, commands you run).
2. **PATH is the single most important variable** — when "command not found" strikes, check PATH first; add new directories with `export PATH="$HOME/bin:$PATH"`.
3. **`~/.bashrc` runs for every new shell; `~/.profile` runs only at login** — put aliases and prompt customizations in `.bashrc`, put PATH and exports in `.profile`.
4. **`source` (or `.`) loads a file into the current shell** — running a script (`./script.sh`) creates a child process where variable changes don't come back to you.
5. **Always `source ~/.bashrc` after editing it** — or your changes won't apply until the next terminal session.
6. **Use `.env` files for application secrets, never `.bashrc`** — and NEVER commit `.env` files to git.
7. **Aliases are for shortcuts; functions are for logic** — if you need arguments or conditionals, write a function, not an alias.
8. **Quote your variable values** — `export VAR="value with spaces"` prevents word splitting bugs that are painful to debug.
9. **`type -a <command>` tells you exactly what a command resolves to** — alias, function, builtin, or binary; essential for debugging "wrong version" problems.
10. **Keep a personal dotfiles repository** — version-control your `.bashrc`, `.profile`, and other config files so you can set up any new server in one command.
