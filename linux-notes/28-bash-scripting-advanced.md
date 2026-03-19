# Lesson 28: Bash Scripting — Advanced

## Topic
Leveling up your bash scripts with loops (for, while, until), functions, arrays, the case statement, and string manipulation — the constructs that turn simple scripts into powerful automation tools.

---

## WHY THIS MATTERS

Fundamental scripts handle one-off tasks. Advanced scripts handle complexity at scale. When you need to process 50 log files, restart 12 services, check health across 20 servers, or parse configuration data — you need loops, functions, and arrays. The case statement gives you clean multi-way branching for CLI tools. String manipulation lets you parse filenames, extract extensions, and transform data without spawning external commands. These constructs transform you from "someone who writes bash scripts" to "someone who builds reliable automation."

---

## Story: The Assembly Line

Picture a modern car factory with an assembly line.

**Loops** are the assembly line conveyor belt. Each station (iteration) performs the same operation on whatever arrives: bolt the door, paint the panel, install the windshield. A **for loop** processes a known list of items — "install these 4 doors." A **while loop** keeps running as long as a condition holds — "keep building cars while we have parts in stock." An **until loop** is the reverse — "keep going until the shift ends."

**Functions** are specialized workstations. Instead of one person doing everything, you have "the welding station," "the paint station," and "the inspection station." Each station has a clear input (car body arrives), does its specific job, and produces a clear output (painted car body exits). You can rearrange workstations, add new ones, or reuse them across different assembly lines.

**Arrays** are the parts bins — labeled containers holding multiple items. Bin labeled "SERVERS" contains `web01`, `web02`, `web03`, `db01`. When the assembly line needs to process each server, it reaches into the bin and pulls them out one at a time.

**Case statements** are the quality control inspector with a checklist. They look at a value and decide which action to take: "If the car is a sedan, install a trunk. If it's a hatchback, install a liftgate. If it's a convertible, install the folding roof. Anything else? Flag it as unknown."

**String manipulation** is the label machine — trimming, cutting, and reformatting labels for each part. Extract the model number from a full part code, trim whitespace from a serial number, or convert a part name to uppercase for the database.

Together, these tools transform your scripts from a single handyman with a hammer into a fully automated factory.

---

## For Loops

### Iterating Over a List

```bash
#!/bin/bash

# Loop over explicit values
for FRUIT in apple banana cherry; do
    echo "I like $FRUIT"
done

# Loop over files
for FILE in /var/log/*.log; do
    echo "Log file: $FILE ($(wc -l < "$FILE") lines)"
done

# Loop over command output
for USER in $(cut -d: -f1 /etc/passwd); do
    echo "User: $USER"
done

# Loop over a range of numbers
for i in {1..10}; do
    echo "Number: $i"
done

# Range with step
for i in {0..100..10}; do
    echo "Percentage: $i%"
done

# C-style for loop
for ((i=1; i<=5; i++)); do
    echo "Iteration $i"
done
```

### Practical For Loop Examples

```bash
#!/bin/bash
# Check multiple servers

SERVERS=("web01.example.com" "web02.example.com" "db01.example.com" "cache01.example.com")

echo "=== Server Connectivity Check ==="
for SERVER in "${SERVERS[@]}"; do
    if ping -c 1 -W 2 "$SERVER" > /dev/null 2>&1; then
        echo "[  OK  ] $SERVER is reachable"
    else
        echo "[ FAIL ] $SERVER is unreachable"
    fi
done
```

```bash
#!/bin/bash
# Process all .conf files in a directory

for CONF_FILE in /etc/nginx/sites-enabled/*.conf; do
    if [ -f "$CONF_FILE" ]; then
        BASENAME=$(basename "$CONF_FILE")
        echo "Checking: $BASENAME"

        if nginx -t -c "$CONF_FILE" 2>/dev/null; then
            echo "  Valid configuration"
        else
            echo "  INVALID configuration!"
        fi
    fi
done
```

```bash
#!/bin/bash
# Create backup of multiple directories

DIRS=("/etc/nginx" "/etc/ssh" "/etc/myapp" "/var/www")
BACKUP_BASE="/var/backups/$(date +%Y%m%d)"

mkdir -p "$BACKUP_BASE"

for DIR in "${DIRS[@]}"; do
    if [ -d "$DIR" ]; then
        DIRNAME=$(basename "$DIR")
        tar czf "$BACKUP_BASE/${DIRNAME}.tar.gz" -C "$(dirname "$DIR")" "$DIRNAME"
        echo "Backed up: $DIR → $BACKUP_BASE/${DIRNAME}.tar.gz"
    else
        echo "Skipping: $DIR (does not exist)"
    fi
done
```

---

## While Loops

### Basic While Loop

```bash
#!/bin/bash

# Count down from 5
COUNT=5
while [ $COUNT -gt 0 ]; do
    echo "Countdown: $COUNT"
    COUNT=$((COUNT - 1))
    sleep 1
done
echo "Liftoff!"

# Infinite loop with break
while true; do
    read -p "Enter 'quit' to exit: " INPUT
    if [ "$INPUT" = "quit" ]; then
        break
    fi
    echo "You said: $INPUT"
done
```

### Reading Files Line by Line

```bash
#!/bin/bash

# Read a file line by line (the proper way)
while IFS= read -r LINE; do
    echo "Line: $LINE"
done < /etc/hosts

# Process a CSV file
while IFS=',' read -r NAME EMAIL ROLE; do
    echo "Name: $NAME, Email: $EMAIL, Role: $ROLE"
done < users.csv

# Read from command output
ps aux | while IFS= read -r LINE; do
    MEM=$(echo "$LINE" | awk '{print $4}')
    # Process high memory processes
done
```

### Retry Loop Pattern

```bash
#!/bin/bash
# Retry a command until it succeeds (with max attempts)

MAX_RETRIES=5
RETRY_DELAY=3
ATTEMPT=1

while [ $ATTEMPT -le $MAX_RETRIES ]; do
    echo "Attempt $ATTEMPT of $MAX_RETRIES..."

    if curl -sf http://api.example.com/health > /dev/null 2>&1; then
        echo "Service is up!"
        break
    fi

    echo "Service not ready, waiting ${RETRY_DELAY}s..."
    sleep $RETRY_DELAY
    ATTEMPT=$((ATTEMPT + 1))
done

if [ $ATTEMPT -gt $MAX_RETRIES ]; then
    echo "ERROR: Service not available after $MAX_RETRIES attempts"
    exit 1
fi
```

### Watch Pattern (Monitor Loop)

```bash
#!/bin/bash
# Monitor disk usage every 30 seconds

THRESHOLD=80

while true; do
    USAGE=$(df -h / | awk 'NR==2 {print $5}' | tr -d '%')
    TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

    if [ "$USAGE" -gt "$THRESHOLD" ]; then
        echo "[$TIMESTAMP] WARNING: Disk usage at ${USAGE}%"
    else
        echo "[$TIMESTAMP] OK: Disk usage at ${USAGE}%"
    fi

    sleep 30
done
```

---

## Until Loops

```bash
#!/bin/bash

# Until is the opposite of while — runs until condition becomes TRUE

# Wait for a service to start
until systemctl is-active --quiet nginx; do
    echo "Waiting for nginx to start..."
    sleep 2
done
echo "nginx is running!"

# Wait for a file to appear
until [ -f /tmp/ready.flag ]; do
    echo "Waiting for ready flag..."
    sleep 5
done
echo "Application is ready!"

# Count up to 10
NUM=1
until [ $NUM -gt 10 ]; do
    echo "Number: $NUM"
    NUM=$((NUM + 1))
done
```

---

## Loop Control

```bash
#!/bin/bash

# break — exit the loop entirely
for i in {1..100}; do
    if [ $i -eq 5 ]; then
        echo "Found 5, stopping"
        break
    fi
    echo "$i"
done

# continue — skip to next iteration
for i in {1..10}; do
    if [ $((i % 2)) -eq 0 ]; then
        continue    # Skip even numbers
    fi
    echo "Odd: $i"
done

# break from nested loops (break N — exit N levels)
for i in {1..3}; do
    for j in {1..3}; do
        if [ $j -eq 2 ]; then
            break 2    # Exit BOTH loops
        fi
        echo "$i-$j"
    done
done
```

---

## Functions

### Declaring Functions

```bash
#!/bin/bash

# Method 1: function keyword
function greet() {
    echo "Hello, $1!"
}

# Method 2: without function keyword (POSIX compatible)
greet() {
    echo "Hello, $1!"
}

# Call the function
greet "DevOps Engineer"
# Output: Hello, DevOps Engineer!
```

### Function Arguments

```bash
#!/bin/bash

# Functions receive arguments as $1, $2, etc. (just like scripts)
deploy() {
    local ENV=$1
    local VERSION=$2
    local APP=${3:-"myapp"}    # Default value

    echo "Deploying $APP version $VERSION to $ENV"
}

deploy "production" "v2.1.0"
# Output: Deploying myapp version v2.1.0 to production

deploy "staging" "v2.2.0-beta" "backend"
# Output: Deploying backend version v2.2.0-beta to staging
```

### Return Values

```bash
#!/bin/bash

# Functions return exit codes (0-255), not strings
is_port_open() {
    local PORT=$1
    ss -tln | grep -q ":${PORT} " && return 0 || return 1
}

if is_port_open 80; then
    echo "Port 80 is open"
else
    echo "Port 80 is closed"
fi

# To return a string, use echo + command substitution
get_public_ip() {
    curl -s ifconfig.me
}

MY_IP=$(get_public_ip)
echo "My IP: $MY_IP"

# Return a computed value
get_disk_usage() {
    df -h / | awk 'NR==2 {print $5}' | tr -d '%'
}

USAGE=$(get_disk_usage)
echo "Disk: ${USAGE}%"
```

### Local Variables

```bash
#!/bin/bash

# Without 'local', variables are global (BAD!)
bad_function() {
    RESULT="I'm global!"    # This pollutes the global scope
}

# With 'local', variables stay inside the function (GOOD!)
good_function() {
    local RESULT="I'm local!"    # Only exists inside this function
    echo "$RESULT"
}

# Always use 'local' for function variables
process_file() {
    local filename=$1
    local line_count=$(wc -l < "$filename")
    local size=$(stat -f%z "$filename" 2>/dev/null || stat -c%s "$filename" 2>/dev/null)

    echo "$filename: $line_count lines, $size bytes"
}
```

### Function Library Pattern

```bash
#!/bin/bash
# lib/logging.sh — Reusable logging functions

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'    # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $(date '+%H:%M:%S') $*"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $(date '+%H:%M:%S') $*"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $(date '+%H:%M:%S') $*" >&2
}

log_success() {
    echo -e "${GREEN}[  OK  ]${NC} $*"
}

log_fail() {
    echo -e "${RED}[ FAIL ]${NC} $*" >&2
}
```

```bash
#!/bin/bash
# deploy.sh — Using the logging library

source lib/logging.sh

log_info "Starting deployment..."

if [ -f config.yml ]; then
    log_success "Config file found"
else
    log_error "Config file missing!"
    exit 1
fi

log_warn "Deploying to production"
log_info "Deployment complete"
```

---

## Arrays

### Declaring Arrays

```bash
#!/bin/bash

# Method 1: Inline declaration
FRUITS=("apple" "banana" "cherry" "date")

# Method 2: One-by-one
SERVERS=()
SERVERS+=("web01.example.com")
SERVERS+=("web02.example.com")
SERVERS+=("db01.example.com")

# Method 3: From command output
LOG_FILES=($(ls /var/log/*.log 2>/dev/null))
```

### Accessing Array Elements

```bash
#!/bin/bash

SERVERS=("web01" "web02" "web03" "db01" "cache01")

# Single element (0-indexed)
echo "First: ${SERVERS[0]}"        # web01
echo "Third: ${SERVERS[2]}"        # web03

# All elements
echo "All: ${SERVERS[@]}"          # web01 web02 web03 db01 cache01

# Number of elements
echo "Count: ${#SERVERS[@]}"       # 5

# Length of a specific element
echo "Length of first: ${#SERVERS[0]}"  # 5

# Array indices
echo "Indices: ${!SERVERS[@]}"     # 0 1 2 3 4

# Slice (elements 1-3)
echo "Slice: ${SERVERS[@]:1:3}"    # web02 web03 db01

# Last element
echo "Last: ${SERVERS[-1]}"        # cache01
```

### Looping Over Arrays

```bash
#!/bin/bash

SERVICES=("nginx" "mysql" "redis-server" "ssh")

# The proper way (handles spaces in elements)
for SERVICE in "${SERVICES[@]}"; do
    echo "Checking $SERVICE..."
done

# With index
for i in "${!SERVICES[@]}"; do
    echo "Service $i: ${SERVICES[$i]}"
done
```

### Array Operations

```bash
#!/bin/bash

ITEMS=("one" "two" "three" "four" "five")

# Add an element
ITEMS+=("six")

# Remove an element (by index)
unset ITEMS[2]    # Removes "three" — but leaves a gap!

# Remove and reindex
ITEMS=("${ITEMS[@]}")    # Reindex after deletion

# Check if array contains a value
contains() {
    local SEARCH=$1
    shift
    for ITEM in "$@"; do
        if [ "$ITEM" = "$SEARCH" ]; then
            return 0
        fi
    done
    return 1
}

if contains "two" "${ITEMS[@]}"; then
    echo "Found 'two' in array"
fi
```

### Associative Arrays (Bash 4+)

```bash
#!/bin/bash

# Declare an associative array (key-value pairs)
declare -A SERVER_IPS

SERVER_IPS["web01"]="10.0.0.10"
SERVER_IPS["web02"]="10.0.0.11"
SERVER_IPS["db01"]="10.0.0.20"
SERVER_IPS["cache01"]="10.0.0.30"

# Access by key
echo "web01 IP: ${SERVER_IPS["web01"]}"

# All keys
echo "Servers: ${!SERVER_IPS[@]}"

# All values
echo "IPs: ${SERVER_IPS[@]}"

# Loop over associative array
for SERVER in "${!SERVER_IPS[@]}"; do
    echo "$SERVER → ${SERVER_IPS[$SERVER]}"
done

# Check if key exists
if [[ -v SERVER_IPS["web01"] ]]; then
    echo "web01 is configured"
fi
```

---

## Case Statement

### Basic Syntax

```bash
#!/bin/bash

case "$VARIABLE" in
    pattern1)
        # commands for pattern1
        ;;
    pattern2)
        # commands for pattern2
        ;;
    pattern3|pattern4)
        # commands for pattern3 OR pattern4
        ;;
    *)
        # default (if nothing else matches)
        ;;
esac
```

### Service Control Script

```bash
#!/bin/bash
# service-control.sh — Simple service manager

SERVICE="nginx"
ACTION=$1

case "$ACTION" in
    start)
        echo "Starting $SERVICE..."
        sudo systemctl start "$SERVICE"
        ;;
    stop)
        echo "Stopping $SERVICE..."
        sudo systemctl stop "$SERVICE"
        ;;
    restart)
        echo "Restarting $SERVICE..."
        sudo systemctl restart "$SERVICE"
        ;;
    status)
        systemctl status "$SERVICE"
        ;;
    reload)
        echo "Reloading $SERVICE configuration..."
        sudo systemctl reload "$SERVICE"
        ;;
    *)
        echo "Usage: $0 {start|stop|restart|status|reload}"
        exit 1
        ;;
esac
```

### Pattern Matching in Case

```bash
#!/bin/bash

read -p "Enter a filename: " FILENAME

case "$FILENAME" in
    *.tar.gz|*.tgz)
        echo "Extracting gzipped tar: $FILENAME"
        tar xzf "$FILENAME"
        ;;
    *.tar.bz2)
        echo "Extracting bzip2 tar: $FILENAME"
        tar xjf "$FILENAME"
        ;;
    *.zip)
        echo "Extracting zip: $FILENAME"
        unzip "$FILENAME"
        ;;
    *.gz)
        echo "Extracting gzip: $FILENAME"
        gunzip "$FILENAME"
        ;;
    *)
        echo "Unknown file type: $FILENAME"
        exit 1
        ;;
esac
```

### Menu System with Case

```bash
#!/bin/bash
# Interactive server menu

while true; do
    echo ""
    echo "=== Server Management Menu ==="
    echo "1) Show system info"
    echo "2) Show disk usage"
    echo "3) Show running services"
    echo "4) Show active connections"
    echo "5) Show recent logs"
    echo "q) Quit"
    echo ""
    read -p "Choose an option: " CHOICE

    case "$CHOICE" in
        1)
            echo "Hostname: $(hostname)"
            echo "Uptime: $(uptime -p)"
            echo "Load: $(cat /proc/loadavg)"
            ;;
        2)
            df -h
            ;;
        3)
            systemctl list-units --type=service --state=running
            ;;
        4)
            ss -tn state established | head -20
            ;;
        5)
            sudo journalctl --no-pager -n 20
            ;;
        q|Q|quit|exit)
            echo "Goodbye!"
            exit 0
            ;;
        *)
            echo "Invalid option: $CHOICE"
            ;;
    esac
done
```

---

## String Manipulation

### Substring Extraction

```bash
#!/bin/bash

STRING="Hello, DevOps World!"

# Length
echo "Length: ${#STRING}"          # 20

# Substring from position
echo "${STRING:7}"                 # DevOps World!
echo "${STRING:7:6}"               # DevOps

# First N characters
echo "${STRING:0:5}"               # Hello
```

### Search and Replace

```bash
#!/bin/bash

FILE="server-backup-2025-01-15.tar.gz"

# Replace first occurrence
echo "${FILE/backup/archive}"       # server-archive-2025-01-15.tar.gz

# Replace all occurrences
TEXT="the cat sat on the mat"
echo "${TEXT//the/a}"               # a cat sat on a mat

# Delete (replace with nothing)
echo "${FILE//-/}"                  # serverbackup20250115.tar.gz
```

### Pattern Removal

```bash
#!/bin/bash

FILEPATH="/home/user/documents/report.final.tar.gz"

# Remove shortest match from beginning (#)
echo "${FILEPATH#*/}"              # home/user/documents/report.final.tar.gz

# Remove longest match from beginning (##)
echo "${FILEPATH##*/}"             # report.final.tar.gz (basename!)

# Remove shortest match from end (%)
echo "${FILEPATH%.*}"              # /home/user/documents/report.final.tar

# Remove longest match from end (%%)
echo "${FILEPATH%%.*}"             # /home/user/documents/report

# Practical examples:
FILE="backup-2025-01-15.tar.gz"

# Get extension
echo "${FILE##*.}"                 # gz

# Get filename without extension
echo "${FILE%.*}"                  # backup-2025-01-15.tar

# Get filename without ALL extensions
echo "${FILE%%.*}"                 # backup-2025-01-15

# Get directory from path
echo "${FILEPATH%/*}"              # /home/user/documents
```

### Case Conversion (Bash 4+)

```bash
#!/bin/bash

TEXT="Hello World"

# To uppercase
echo "${TEXT^^}"                    # HELLO WORLD

# To lowercase
echo "${TEXT,,}"                    # hello world

# First letter uppercase
echo "${TEXT^}"                     # Hello World (already capitalized)

# Uppercase first letter only
NAME="john"
echo "${NAME^}"                    # John
```

### Default Values and Checks

```bash
#!/bin/bash

# Default value if unset or empty
echo "${UNDEFINED:-default}"       # default
echo "${UNDEFINED}"                # (empty — variable unchanged)

# Default value AND assign
echo "${UNDEFINED:=default}"       # default
echo "${UNDEFINED}"                # default (now it's set!)

# Error if unset
echo "${REQUIRED:?Variable REQUIRED must be set}"
# If REQUIRED is unset: prints error and exits

# Use alternate value if set
OVERRIDE="custom"
echo "${OVERRIDE:+was set}"        # was set
echo "${NOTSET:+was set}"          # (empty)
```

---

## Arithmetic

```bash
#!/bin/bash

# $(( )) for arithmetic
A=10
B=3

echo "Add: $((A + B))"            # 13
echo "Subtract: $((A - B))"       # 7
echo "Multiply: $((A * B))"       # 30
echo "Divide: $((A / B))"         # 3 (integer division!)
echo "Modulo: $((A % B))"         # 1
echo "Power: $((A ** B))"         # 1000

# Increment/decrement
COUNT=0
((COUNT++))
echo "$COUNT"    # 1
((COUNT+=5))
echo "$COUNT"    # 6

# Arithmetic in conditions
if (( A > B )); then
    echo "$A is greater than $B"
fi

# For floating point, use bc
echo "scale=2; 10 / 3" | bc       # 3.33
```

---

## Putting It All Together

### Complete Script: Multi-Server Health Check

```bash
#!/bin/bash
set -euo pipefail

# Configuration
declare -A SERVERS
SERVERS=(
    ["web01"]="10.0.0.10"
    ["web02"]="10.0.0.11"
    ["db01"]="10.0.0.20"
    ["cache01"]="10.0.0.30"
)

CHECKS_PASSED=0
CHECKS_FAILED=0

# Functions
log_ok() {
    echo -e "\033[0;32m[  OK  ]\033[0m $*"
    ((CHECKS_PASSED++))
}

log_fail() {
    echo -e "\033[0;31m[ FAIL ]\033[0m $*" >&2
    ((CHECKS_FAILED++))
}

check_ping() {
    local name=$1
    local ip=$2
    if ping -c 1 -W 2 "$ip" > /dev/null 2>&1; then
        log_ok "$name ($ip) is reachable"
    else
        log_fail "$name ($ip) is unreachable"
    fi
}

# Main
echo "=== Multi-Server Health Check ==="
echo "Date: $(date)"
echo ""

for SERVER in "${!SERVERS[@]}"; do
    check_ping "$SERVER" "${SERVERS[$SERVER]}"
done

echo ""
echo "Results: $CHECKS_PASSED passed, $CHECKS_FAILED failed"

if [ $CHECKS_FAILED -gt 0 ]; then
    exit 1
fi
exit 0
```

---

## Key Takeaways

1. **For loops iterate over known lists** — files, servers, arguments. Use `"${ARRAY[@]}"` (quoted!) to handle spaces correctly.

2. **While loops run until a condition changes** — perfect for retry logic, monitoring, and reading files line by line.

3. **Functions make scripts modular** — use `local` for variables, return exit codes for success/failure, echo for string output.

4. **Arrays hold multiple values** — indexed arrays for lists, associative arrays for key-value pairs. Always quote array expansion.

5. **Case statements replace long if/elif chains** — cleaner for multiple string patterns, service scripts, and menu systems.

6. **String manipulation is built into bash** — `${var#pattern}` (remove prefix), `${var%pattern}` (remove suffix), `${var/find/replace}`. Learn these to avoid unnecessary calls to sed/awk.

7. **`${var:-default}`** provides default values — essential for optional arguments and environment variables.

8. **`local` variables prevent bugs** — without `local`, function variables pollute the global scope and cause hard-to-find issues.

9. **Loop control with break and continue** gives you fine-grained control — break exits the loop, continue skips to the next iteration.

10. **Combine constructs freely** — arrays in loops, functions in loops, case inside functions. The power comes from composition.
