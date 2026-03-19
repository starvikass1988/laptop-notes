# Lesson 27: Bash Scripting Fundamentals

## Topic
Writing your first bash scripts — the shebang line, variables, user input with read, conditional logic with if/elif/else, exit codes, and the foundational patterns that every DevOps script is built upon.

---

## WHY THIS MATTERS

Every repetitive task you do on a Linux server should eventually become a script. Checking server health? Script. Deploying code? Script. Setting up a new server? Script. Bash scripting is the glue that holds DevOps together. It automates the mundane, eliminates human error, and lets you build reliable workflows that run the same way every time — whether it's 3 PM on a Tuesday or 3 AM during an outage. You don't need to be a programmer. You need to be someone who refuses to do the same thing twice manually.

---

## Story: The Recipe Book

Imagine you're training a new chef in a restaurant kitchen. For every dish, you write down a **recipe** — step-by-step instructions that anyone can follow.

The **shebang line** (`#!/bin/bash`) is the note at the top of each recipe that says: "This recipe is for the **Bash Kitchen**. Don't try to cook it in the Python Kitchen or the Node Kitchen."

**Variables** are your labeled ingredient containers. `GARLIC=3` means "we need 3 cloves of garlic." You can change the number for different servings without rewriting the entire recipe.

**Reading input** (`read`) is when the recipe says: "Ask the customer how spicy they want it." The answer gets stored in a variable.

**Conditionals** (`if/elif/else`) are decision points in the recipe: "**If** the customer ordered mild, use 1 chili. **Elif** they ordered medium, use 3 chilies. **Else** (they ordered hot), use 5 chilies and warn them."

**Exit codes** are the kitchen's quality control system. When a dish is completed, the chef signals: "0" means "perfect, ready to serve." Any other number means "something went wrong" — 1 for "we're out of an ingredient," 2 for "the oven broke."

The beauty of a recipe book is that **any chef** can follow it. Your bash scripts are the same — any server can run them, any team member can understand them, and they produce the same result every time. No more "it works on my machine."

When the head chef (you) goes on vacation, the restaurant keeps running because the recipes are written down. That's the power of scripting.

---

## Diagram: if/elif/else Logic Flow

```mermaid
flowchart TD
    START["Script Starts"] --> READ["Read input:<br/>disk_usage = 85"]

    READ --> IF{"if disk_usage > 90"}
    IF -->|"TRUE"| CRITICAL["echo 'CRITICAL!'<br/>Send alert<br/>exit 2"]
    IF -->|"FALSE"| ELIF{"elif disk_usage > 80"}

    ELIF -->|"TRUE"| WARNING["echo 'WARNING!'<br/>Send warning<br/>exit 1"]
    ELIF -->|"FALSE"| ELIF2{"elif disk_usage > 60"}

    ELIF2 -->|"TRUE"| INFO["echo 'INFO: Getting full'<br/>Log it<br/>exit 0"]
    ELIF2 -->|"FALSE"| ELSE["else<br/>echo 'OK: Plenty of space'<br/>exit 0"]

    CRITICAL --> END["Script Ends"]
    WARNING --> END
    INFO --> END
    ELSE --> END

    style CRITICAL fill:#f44336,stroke:#333,color:#fff
    style WARNING fill:#FF9800,stroke:#333,color:#fff
    style INFO fill:#2196F3,stroke:#333,color:#fff
    style ELSE fill:#4CAF50,stroke:#333,color:#fff
```

```mermaid
flowchart LR
    subgraph "Exit Code Flow"
        CMD["Command Runs"] --> EC{"Exit Code?"}
        EC -->|"0"| SUCCESS["Success<br/>$? = 0"]
        EC -->|"1-255"| FAIL["Failure<br/>$? = non-zero"]
        SUCCESS --> NEXT["Next Command<br/>(&& runs)"]
        FAIL --> HANDLE["Error Handler<br/>(|| runs)"]
    end

    style SUCCESS fill:#4CAF50,stroke:#333,color:#fff
    style FAIL fill:#f44336,stroke:#333,color:#fff
```

---

## The Shebang Line

Every script starts with a shebang — it tells the system which interpreter to use.

```bash
#!/bin/bash
# This script will be executed by bash

#!/usr/bin/env bash
# This finds bash in the PATH — more portable

#!/bin/sh
# Uses the system's default shell (may not support all bash features)

#!/usr/bin/python3
# Not bash — this would be a Python script

#!/usr/bin/env node
# This would be a Node.js script
```

### Creating and Running Your First Script

```bash
# Step 1: Create the script
nano hello.sh

# Step 2: Write the content
#!/bin/bash
echo "Hello, DevOps World!"
echo "Today is $(date)"
echo "You are logged in as: $(whoami)"
echo "On server: $(hostname)"

# Step 3: Make it executable
chmod +x hello.sh

# Step 4: Run it
./hello.sh

# Output:
# Hello, DevOps World!
# Today is Thu Jan 15 10:30:00 UTC 2025
# You are logged in as: deploy
# On server: prod-web-01
```

### Three Ways to Run a Script

```bash
# Method 1: Direct execution (needs chmod +x)
./hello.sh

# Method 2: Explicitly call bash (no chmod needed)
bash hello.sh

# Method 3: Source it (runs in CURRENT shell — variables persist)
source hello.sh
# or
. hello.sh
```

---

## Variables

### Declaring Variables

```bash
#!/bin/bash

# Variable assignment — NO SPACES around the equals sign!
NAME="Production Server"
PORT=8080
LOG_DIR="/var/log/myapp"
TODAY=$(date +%Y-%m-%d)

# WRONG — these will fail:
# NAME = "value"     # Spaces around = cause errors
# NAME="value"       # This is correct

echo "Server: $NAME"
echo "Port: $PORT"
echo "Logs: $LOG_DIR"
echo "Date: $TODAY"
```

### Variable Types and Usage

```bash
#!/bin/bash

# String variables
APP_NAME="my-web-app"
ENVIRONMENT="production"

# Numeric variables (still strings in bash, but used in arithmetic)
MAX_RETRIES=3
TIMEOUT=30

# Command output stored in variable
CURRENT_IP=$(curl -s ifconfig.me)
DISK_USAGE=$(df -h / | awk 'NR==2 {print $5}' | tr -d '%')
PROCESS_COUNT=$(ps aux | wc -l)

# Using variables in strings
echo "Deploying $APP_NAME to $ENVIRONMENT"
echo "Server IP: $CURRENT_IP"
echo "Disk usage: ${DISK_USAGE}%"

# Curly braces for clarity (required when variable is adjacent to text)
FILE="${APP_NAME}_backup.tar.gz"    # my-web-app_backup.tar.gz
echo "Backup file: $FILE"
```

### Quoting Rules

```bash
#!/bin/bash

NAME="DevOps Engineer"

# Double quotes: variables are expanded
echo "Hello, $NAME"           # Hello, DevOps Engineer

# Single quotes: everything is literal
echo 'Hello, $NAME'           # Hello, $NAME

# No quotes: word splitting can happen (dangerous with filenames)
FILE="my file.txt"
cat $FILE                      # ERROR: tries to cat "my" and "file.txt" separately
cat "$FILE"                    # CORRECT: cats "my file.txt"

# RULE: Always double-quote your variables unless you have a specific reason not to
```

### Special Variables

```bash
#!/bin/bash

echo "Script name: $0"          # The script's own name
echo "First argument: $1"       # First positional argument
echo "Second argument: $2"      # Second positional argument
echo "All arguments: $@"        # All arguments as separate words
echo "All arguments: $*"        # All arguments as one word
echo "Number of arguments: $#"  # Count of arguments
echo "Process ID: $$"           # PID of this script
echo "Last exit code: $?"       # Exit code of last command
echo "Last background PID: $!"  # PID of last background process
```

```bash
# Example: script that uses arguments
#!/bin/bash
# deploy.sh

if [ $# -lt 2 ]; then
    echo "Usage: $0 <environment> <version>"
    echo "Example: $0 production v2.1.0"
    exit 1
fi

ENVIRONMENT=$1
VERSION=$2

echo "Deploying version $VERSION to $ENVIRONMENT..."
```

### Environment Variables

```bash
#!/bin/bash

# Access existing environment variables
echo "Home directory: $HOME"
echo "Current user: $USER"
echo "PATH: $PATH"
echo "Shell: $SHELL"
echo "Current directory: $PWD"

# Set an environment variable for child processes
export API_KEY="secret123"
export DB_HOST="10.0.0.100"

# These are available to any program this script runs
./my-app    # my-app can read $API_KEY and $DB_HOST

# Read from a .env file
if [ -f .env ]; then
    source .env
    echo "Loaded environment from .env"
fi
```

### Read-Only Variables

```bash
#!/bin/bash

readonly CONFIG_DIR="/etc/myapp"
readonly MAX_WORKERS=4

CONFIG_DIR="/tmp"   # ERROR: CONFIG_DIR: readonly variable
```

---

## Reading User Input

### The read Command

```bash
#!/bin/bash

# Basic input
echo "What is your name?"
read NAME
echo "Hello, $NAME!"

# Prompt on the same line
read -p "Enter your name: " NAME
echo "Hello, $NAME!"

# Silent input (for passwords)
read -sp "Enter password: " PASSWORD
echo ""   # New line after silent input
echo "Password received (${#PASSWORD} characters)"

# Timeout
read -t 10 -p "Enter value (10 second timeout): " VALUE
if [ $? -ne 0 ]; then
    echo ""
    echo "Timed out, using default"
    VALUE="default"
fi

# Default value pattern
read -p "Enter port [8080]: " PORT
PORT=${PORT:-8080}    # Use 8080 if empty
echo "Using port: $PORT"

# Read multiple values
read -p "Enter first and last name: " FIRST LAST
echo "First: $FIRST, Last: $LAST"
```

### Read with Validation

```bash
#!/bin/bash

# Keep asking until valid input
while true; do
    read -p "Enter a number between 1-10: " NUM

    # Check if input is a number
    if ! [[ "$NUM" =~ ^[0-9]+$ ]]; then
        echo "Error: Not a number. Try again."
        continue
    fi

    # Check range
    if [ "$NUM" -lt 1 ] || [ "$NUM" -gt 10 ]; then
        echo "Error: Must be between 1 and 10. Try again."
        continue
    fi

    break
done

echo "You entered: $NUM"
```

### Yes/No Confirmation

```bash
#!/bin/bash

read -p "Are you sure you want to deploy to PRODUCTION? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo "Deployment cancelled."
    exit 0
fi

echo "Deploying to production..."
```

---

## Conditionals: if, elif, else

### Basic Syntax

```bash
#!/bin/bash

# Basic if
if [ condition ]; then
    # commands
fi

# if-else
if [ condition ]; then
    # commands if true
else
    # commands if false
fi

# if-elif-else
if [ condition1 ]; then
    # commands if condition1 is true
elif [ condition2 ]; then
    # commands if condition2 is true
else
    # commands if all conditions are false
fi
```

### String Comparisons

```bash
#!/bin/bash

NAME="admin"

# Equal
if [ "$NAME" = "admin" ]; then
    echo "Welcome, administrator"
fi

# Not equal
if [ "$NAME" != "guest" ]; then
    echo "You are not a guest"
fi

# Empty check
if [ -z "$NAME" ]; then
    echo "Name is empty"
fi

# Not empty check
if [ -n "$NAME" ]; then
    echo "Name is set to: $NAME"
fi

# IMPORTANT: Always quote variables in [ ] comparisons
# [ $NAME = "admin" ]  ← BREAKS if NAME is empty
# [ "$NAME" = "admin" ] ← Safe, always works
```

### Numeric Comparisons

```bash
#!/bin/bash

COUNT=15

# Equal
if [ "$COUNT" -eq 15 ]; then echo "Exactly 15"; fi

# Not equal
if [ "$COUNT" -ne 10 ]; then echo "Not 10"; fi

# Greater than
if [ "$COUNT" -gt 10 ]; then echo "More than 10"; fi

# Less than
if [ "$COUNT" -lt 20 ]; then echo "Less than 20"; fi

# Greater than or equal
if [ "$COUNT" -ge 15 ]; then echo "15 or more"; fi

# Less than or equal
if [ "$COUNT" -le 15 ]; then echo "15 or less"; fi
```

### File Tests

```bash
#!/bin/bash

FILE="/etc/nginx/nginx.conf"
DIR="/var/log"

# File exists
if [ -f "$FILE" ]; then echo "File exists"; fi

# Directory exists
if [ -d "$DIR" ]; then echo "Directory exists"; fi

# File exists (any type)
if [ -e "$FILE" ]; then echo "Path exists"; fi

# File is readable
if [ -r "$FILE" ]; then echo "File is readable"; fi

# File is writable
if [ -w "$FILE" ]; then echo "File is writable"; fi

# File is executable
if [ -x "/usr/bin/nginx" ]; then echo "nginx is executable"; fi

# File is not empty
if [ -s "$FILE" ]; then echo "File is not empty"; fi

# Symbolic link
if [ -L "/etc/alternatives/editor" ]; then echo "Is a symlink"; fi
```

### Compound Conditions

```bash
#!/bin/bash

# AND — both must be true
if [ "$USER" = "deploy" ] && [ -f "/etc/myapp/config.yml" ]; then
    echo "Deploy user with config file — ready to go"
fi

# OR — at least one must be true
if [ "$ENV" = "staging" ] || [ "$ENV" = "development" ]; then
    echo "Non-production environment"
fi

# NOT
if ! [ -f "/tmp/lockfile" ]; then
    echo "No lockfile found — safe to proceed"
fi

# Combined
if [ -f "$CONFIG" ] && [ -r "$CONFIG" ] && ! [ -z "$CONFIG" ]; then
    echo "Config file exists, is readable, and path is not empty"
fi
```

### Double Brackets [[ ]] — Modern Bash

```bash
#!/bin/bash

# [[ ]] is bash-specific but more powerful and forgiving

# Pattern matching
if [[ "$HOSTNAME" == prod-* ]]; then
    echo "This is a production server"
fi

# Regex matching
if [[ "$EMAIL" =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]]; then
    echo "Valid email format"
fi

# No need to quote variables (but still good practice)
if [[ $NAME == "admin" ]]; then
    echo "Admin detected"
fi

# AND/OR inside brackets
if [[ "$AGE" -gt 18 && "$COUNTRY" == "US" ]]; then
    echo "US adult"
fi
```

---

## Exit Codes

Every command returns an exit code. `0` means success, anything else means failure.

### Checking Exit Codes

```bash
#!/bin/bash

# The $? variable holds the last command's exit code
ls /etc/passwd
echo "Exit code: $?"     # 0 (success — file exists)

ls /nonexistent
echo "Exit code: $?"     # 2 (failure — file not found)

# Using exit codes in conditionals
if grep -q "root" /etc/passwd; then
    echo "root user exists"
fi
# The if statement checks if grep's exit code is 0

# Explicit exit code check
ping -c 1 -W 2 google.com > /dev/null 2>&1
if [ $? -eq 0 ]; then
    echo "Internet is reachable"
else
    echo "No internet connection"
fi
```

### Setting Exit Codes

```bash
#!/bin/bash
# health-check.sh

# Check if nginx is running
if ! systemctl is-active --quiet nginx; then
    echo "ERROR: nginx is not running"
    exit 1
fi

# Check if port 80 is listening
if ! ss -tln | grep -q ':80 '; then
    echo "ERROR: port 80 is not listening"
    exit 2
fi

# Check if website responds
if ! curl -sf http://localhost > /dev/null; then
    echo "ERROR: website not responding"
    exit 3
fi

echo "OK: All health checks passed"
exit 0
```

### Exit Code Conventions

```
0   — Success
1   — General error
2   — Misuse of shell command / missing file
126 — Command found but not executable
127 — Command not found
128 — Invalid exit argument
130 — Script terminated by Ctrl+C
255 — Exit code out of range
```

### Using && and ||

```bash
#!/bin/bash

# && (AND) — run second command only if first succeeds
mkdir -p /tmp/deploy && echo "Directory created"

# || (OR) — run second command only if first fails
cd /nonexistent || echo "Directory doesn't exist"

# Common pattern: command || exit
cd /var/www/app || { echo "ERROR: Cannot enter app directory"; exit 1; }

# Chain of operations
apt update && apt upgrade -y && echo "System updated" || echo "Update failed"
```

---

## Practical Script Examples

### Example 1: Server Info Script

```bash
#!/bin/bash
# server-info.sh — Display key server information

echo "================================"
echo "  SERVER INFORMATION"
echo "  $(date)"
echo "================================"
echo ""
echo "Hostname:    $(hostname)"
echo "OS:          $(cat /etc/os-release | grep PRETTY_NAME | cut -d'"' -f2)"
echo "Kernel:      $(uname -r)"
echo "Uptime:      $(uptime -p)"
echo "CPU Cores:   $(nproc)"
echo "Memory:      $(free -h | awk 'NR==2 {print $3 "/" $2}')"
echo "Disk:        $(df -h / | awk 'NR==2 {print $3 "/" $2 " (" $5 " used)"}')"
echo "Public IP:   $(curl -s ifconfig.me)"
echo "Load:        $(cat /proc/loadavg | awk '{print $1, $2, $3}')"
echo ""
echo "Logged-in Users:"
who
echo ""
echo "Top 5 Processes:"
ps aux --sort=-%mem | head -6
```

### Example 2: Service Checker

```bash
#!/bin/bash
# check-services.sh — Verify critical services are running

SERVICES=("nginx" "mysql" "redis-server" "ssh")
ALL_OK=true

echo "=== Service Health Check ==="
echo "Date: $(date)"
echo ""

for SERVICE in "${SERVICES[@]}"; do
    if systemctl is-active --quiet "$SERVICE" 2>/dev/null; then
        echo "[  OK  ] $SERVICE is running"
    else
        echo "[ FAIL ] $SERVICE is NOT running"
        ALL_OK=false
    fi
done

echo ""
if [ "$ALL_OK" = true ]; then
    echo "All services healthy."
    exit 0
else
    echo "WARNING: Some services are down!"
    exit 1
fi
```

### Example 3: Disk Space Alert

```bash
#!/bin/bash
# disk-alert.sh — Alert if disk usage exceeds threshold

THRESHOLD=${1:-80}    # Default to 80% if no argument given

USAGE=$(df -h / | awk 'NR==2 {print $5}' | tr -d '%')

if [ "$USAGE" -gt 90 ]; then
    echo "CRITICAL: Disk usage is ${USAGE}% (threshold: ${THRESHOLD}%)"
    exit 2
elif [ "$USAGE" -gt "$THRESHOLD" ]; then
    echo "WARNING: Disk usage is ${USAGE}% (threshold: ${THRESHOLD}%)"
    exit 1
else
    echo "OK: Disk usage is ${USAGE}% (threshold: ${THRESHOLD}%)"
    exit 0
fi
```

### Example 4: Deployment Script

```bash
#!/bin/bash
# deploy.sh — Simple deployment script

set -e    # Exit on any error

# Validate arguments
if [ $# -ne 2 ]; then
    echo "Usage: $0 <environment> <version>"
    echo "Example: $0 production v2.1.0"
    exit 1
fi

ENV=$1
VERSION=$2
APP_DIR="/var/www/myapp"
BACKUP_DIR="/var/backups/myapp"
TIMESTAMP=$(date +%Y%m%d-%H%M%S)

# Confirm production deployments
if [ "$ENV" = "production" ]; then
    read -p "Deploy $VERSION to PRODUCTION? (yes/no): " CONFIRM
    if [ "$CONFIRM" != "yes" ]; then
        echo "Deployment cancelled."
        exit 0
    fi
fi

echo "=== Deploying $VERSION to $ENV ==="

# Step 1: Backup current version
echo "Step 1: Creating backup..."
if [ -d "$APP_DIR" ]; then
    mkdir -p "$BACKUP_DIR"
    tar czf "$BACKUP_DIR/backup-$TIMESTAMP.tar.gz" -C "$APP_DIR" .
    echo "  Backup saved to $BACKUP_DIR/backup-$TIMESTAMP.tar.gz"
else
    echo "  No existing deployment to backup"
fi

# Step 2: Deploy new version
echo "Step 2: Deploying new version..."
mkdir -p "$APP_DIR"
echo "  Deploying version $VERSION..."
# In a real script: git pull, rsync, docker pull, etc.

# Step 3: Restart service
echo "Step 3: Restarting service..."
# sudo systemctl restart myapp

echo ""
echo "=== Deployment complete ==="
echo "Environment: $ENV"
echo "Version: $VERSION"
echo "Timestamp: $TIMESTAMP"
exit 0
```

---

## Best Practices

```bash
#!/bin/bash

# 1. Always start with set options
set -e          # Exit on error
set -u          # Error on undefined variables
set -o pipefail # Catch errors in piped commands
# Or all together:
set -euo pipefail

# 2. Use meaningful variable names
BACKUP_RETENTION_DAYS=30    # Good
BRD=30                      # Bad — what does BRD mean?

# 3. Quote your variables
echo "$FILENAME"            # Good
echo $FILENAME              # Bad — breaks with spaces

# 4. Use functions for reusable logic (covered in next lesson)

# 5. Add comments explaining WHY, not WHAT
# Bad: Increment counter by 1
# Good: Retry the download (max 3 attempts)

# 6. Validate input at the start
if [ $# -lt 1 ]; then
    echo "Usage: $0 <argument>"
    exit 1
fi

# 7. Use exit codes consistently
# 0 = success, 1 = general error, 2 = critical error
```

---

## Key Takeaways

1. **Every script starts with `#!/bin/bash`** — the shebang tells the system which interpreter to use. Make the script executable with `chmod +x`.

2. **No spaces around `=` in assignments** — `NAME="value"` is correct, `NAME = "value"` is an error. This trips up every beginner.

3. **Always double-quote your variables** — `"$VAR"` prevents word splitting and glob expansion. The only time you skip quotes is when you intentionally want splitting.

4. **`$?` holds the last exit code** — 0 means success, non-zero means failure. Use this to check if commands succeeded.

5. **`set -euo pipefail`** at the top of every script catches errors early — exit on error, error on undefined variables, catch pipe failures.

6. **if/elif/else checks conditions top to bottom** — the first true condition wins. Always have an else as a safety net.

7. **`[ ]` vs `[[ ]]`** — use `[[ ]]` in bash for pattern matching and regex. Use `[ ]` for POSIX compatibility. Always quote variables in `[ ]`.

8. **Exit codes are your script's language** — other scripts and cron jobs read your exit codes to decide what to do next. Use them consistently.

9. **`&&` and `||` are elegant control flow** — `command && echo "OK" || echo "FAIL"` replaces many if statements.

10. **Start simple, add complexity** — get a script working with hardcoded values first, then add variables, then add arguments, then add error handling.
