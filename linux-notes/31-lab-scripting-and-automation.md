# Lesson 31: Lab - Scripting and Automation

## Topic
Hands-on lab: Writing production-ready Bash scripts for backup, health checks, log cleanup, and scheduling them with cron for automated execution.

---

## WHY THIS MATTERS

Every DevOps engineer eventually faces the same realization: the tasks you do manually every day are stealing hours from your life. Backup the database. Check if the server is healthy. Clean up old logs before the disk fills up. These repetitive tasks are perfect candidates for automation.

In this lab, you will write real scripts that solve real problems. By the end, you will have a toolkit of scripts that run themselves on a schedule, freeing you to focus on work that actually requires human judgment.

This is not theory. This is the practical culmination of everything you have learned about Bash scripting, file management, process control, and system administration.

---

## Story: The Night Watchman's Routine

Imagine a night watchman at a large factory complex. Every night, he follows the same route:

1. **Check all the locks** (health check) - Are the doors secure? Are the alarms working?
2. **File the daily report** (backup) - Copy the security logs to the safe room
3. **Clean the guard station** (log cleanup) - Remove old newspapers, empty the trash
4. **Set the alarm clock** (cron) - Make sure he wakes up for the next shift

One day, the factory owner installs an automated security system. Cameras check the locks. Reports are filed automatically. Old footage is cleaned up on a schedule. The watchman is promoted to security manager, overseeing the automated system instead of walking the same route every night.

That is what we are doing today: promoting ourselves from manual laborers to automation managers.

---

## Lab Overview

```mermaid
graph TD
    A[Lab: Scripting & Automation] --> B[Script 1: Backup Script]
    A --> C[Script 2: Health Check]
    A --> D[Script 3: Log Cleanup]
    A --> E[Scheduling with Cron]

    B --> B1[Database backup]
    B --> B2[File backup with rotation]
    B --> B3[Compression and timestamping]

    C --> C1[Disk space check]
    C --> C2[Service status check]
    C --> C3[Memory and CPU check]
    C --> C4[Alert notification]

    D --> D1[Find old log files]
    D --> D2[Compress recent logs]
    D --> D3[Delete ancient logs]

    E --> E1[crontab syntax]
    E --> E2[Schedule all scripts]
    E --> E3[Logging cron output]

    style A fill:#e74c3c,stroke:#c0392b,color:#fff
    style B fill:#3498db,stroke:#2980b9,color:#fff
    style C fill:#2ecc71,stroke:#27ae60,color:#fff
    style D fill:#f39c12,stroke:#e67e22,color:#fff
    style E fill:#9b59b6,stroke:#8e44ad,color:#fff
```

---

## Part 1: Backup Script

### Goal
Write a script that backs up a specified directory, compresses it with a timestamp, and keeps only the last N backups.

### Setup

```bash
# Create a project directory for this lab
mkdir -p ~/lab-scripts
cd ~/lab-scripts

# Create sample data to back up
mkdir -p ~/sample-project/{src,config,data}
echo "console.log('hello');" > ~/sample-project/src/app.js
echo "DB_HOST=localhost" > ~/sample-project/config/.env
echo "id,name,score" > ~/sample-project/data/users.csv
```

### The Backup Script

Create the file `~/lab-scripts/backup.sh`:

```bash
#!/bin/bash
# =============================================================================
# backup.sh - Automated Backup Script with Rotation
# =============================================================================
# Usage: ./backup.sh [source_dir] [backup_dir] [max_backups]
# Example: ./backup.sh /home/user/project /home/user/backups 7
# =============================================================================

set -euo pipefail

# ─── Configuration ──────────────────────────────────────────────────────────
SOURCE_DIR="${1:?Usage: $0 <source_dir> <backup_dir> [max_backups]}"
BACKUP_DIR="${2:?Usage: $0 <source_dir> <backup_dir> [max_backups]}"
MAX_BACKUPS="${3:-7}"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
BACKUP_NAME="backup_${TIMESTAMP}.tar.gz"
LOG_FILE="${BACKUP_DIR}/backup.log"

# ─── Color Codes ────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# ─── Functions ──────────────────────────────────────────────────────────────

log() {
    local message="[$(date '+%Y-%m-%d %H:%M:%S')] $1"
    echo -e "$message"
    echo "$message" >> "$LOG_FILE"
}

error_exit() {
    log "${RED}ERROR: $1${NC}"
    exit 1
}

# ─── Validation ─────────────────────────────────────────────────────────────

# Check if source directory exists
if [ ! -d "$SOURCE_DIR" ]; then
    error_exit "Source directory '$SOURCE_DIR' does not exist"
fi

# Create backup directory if it doesn't exist
mkdir -p "$BACKUP_DIR" || error_exit "Cannot create backup directory '$BACKUP_DIR'"

# ─── Create Backup ──────────────────────────────────────────────────────────

log "${GREEN}Starting backup of '$SOURCE_DIR'${NC}"
log "Backup file: $BACKUP_NAME"

# Create compressed archive
tar -czf "${BACKUP_DIR}/${BACKUP_NAME}" \
    -C "$(dirname "$SOURCE_DIR")" \
    "$(basename "$SOURCE_DIR")" \
    2>/dev/null || error_exit "Failed to create backup archive"

# Verify the archive
BACKUP_SIZE=$(du -h "${BACKUP_DIR}/${BACKUP_NAME}" | cut -f1)
log "Backup created successfully. Size: ${BACKUP_SIZE}"

# ─── Rotation ───────────────────────────────────────────────────────────────

log "${YELLOW}Checking backup rotation (keeping last $MAX_BACKUPS)${NC}"

# Count existing backups
BACKUP_COUNT=$(ls -1 "${BACKUP_DIR}"/backup_*.tar.gz 2>/dev/null | wc -l)

if [ "$BACKUP_COUNT" -gt "$MAX_BACKUPS" ]; then
    # Calculate how many to remove
    REMOVE_COUNT=$((BACKUP_COUNT - MAX_BACKUPS))
    log "Removing $REMOVE_COUNT old backup(s)..."

    # Remove oldest backups (ls sorts alphabetically, timestamps ensure order)
    ls -1t "${BACKUP_DIR}"/backup_*.tar.gz | tail -n "$REMOVE_COUNT" | while read -r old_backup; do
        rm -f "$old_backup"
        log "  Removed: $(basename "$old_backup")"
    done
fi

# ─── Summary ────────────────────────────────────────────────────────────────

REMAINING=$(ls -1 "${BACKUP_DIR}"/backup_*.tar.gz 2>/dev/null | wc -l)
log "${GREEN}Backup complete. $REMAINING backup(s) stored in '$BACKUP_DIR'${NC}"
log "---"
```

### SYNTAX

```
./backup.sh <source_directory> <backup_directory> [max_backups]
```

### FLAGS / ARGUMENTS

| Argument | Required | Description |
|----------|----------|-------------|
| `source_directory` | Yes | Path to directory to back up |
| `backup_directory` | Yes | Path where backups are stored |
| `max_backups` | No | Number of backups to keep (default: 7) |

### Testing the Script

```bash
# Make executable
chmod +x ~/lab-scripts/backup.sh

# Run it
./backup.sh ~/sample-project ~/backups 3

# Run multiple times to test rotation
./backup.sh ~/sample-project ~/backups 3
sleep 2
./backup.sh ~/sample-project ~/backups 3
sleep 2
./backup.sh ~/sample-project ~/backups 3
sleep 2
./backup.sh ~/sample-project ~/backups 3

# Check - should only have 3 backups
ls -la ~/backups/
```

### EXPECTED OUTPUT

```
[2026-03-19 10:00:01] Starting backup of '/home/user/sample-project'
[2026-03-19 10:00:01] Backup file: backup_20260319_100001.tar.gz
[2026-03-19 10:00:01] Backup created successfully. Size: 4.0K
[2026-03-19 10:00:01] Checking backup rotation (keeping last 3)
[2026-03-19 10:00:01] Removing 1 old backup(s)...
[2026-03-19 10:00:01]   Removed: backup_20260319_095801.tar.gz
[2026-03-19 10:00:01] Backup complete. 3 backup(s) stored in '/home/user/backups'
```

---

## Part 2: Health Check Script

### Goal
Write a script that checks system health (disk, memory, CPU, services) and sends alerts when thresholds are exceeded.

### The Health Check Script

Create `~/lab-scripts/health-check.sh`:

```bash
#!/bin/bash
# =============================================================================
# health-check.sh - System Health Check Script
# =============================================================================
# Usage: ./health-check.sh
# Configuration: Edit thresholds below
# =============================================================================

set -euo pipefail

# ─── Configuration ──────────────────────────────────────────────────────────
DISK_THRESHOLD=80          # Alert if disk usage exceeds this %
MEMORY_THRESHOLD=80        # Alert if memory usage exceeds this %
CPU_THRESHOLD=90           # Alert if CPU load exceeds this %
SERVICES=("nginx" "postgresql" "sshd")   # Services to check
LOG_FILE="/var/log/health-check.log"
ALERT_FILE="/tmp/health-alerts.txt"

# ─── Color Codes ────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# ─── Variables ──────────────────────────────────────────────────────────────
ALERTS=0
CHECKS_PASSED=0
TOTAL_CHECKS=0

# ─── Functions ──────────────────────────────────────────────────────────────

log() {
    echo -e "$1"
}

alert() {
    log "${RED}[ALERT] $1${NC}"
    echo "[ALERT] $(date '+%Y-%m-%d %H:%M:%S') $1" >> "$ALERT_FILE"
    ((ALERTS++))
}

pass() {
    log "${GREEN}[  OK ] $1${NC}"
    ((CHECKS_PASSED++))
}

header() {
    echo ""
    log "${BLUE}═══════════════════════════════════════════════════════${NC}"
    log "${BLUE}  $1${NC}"
    log "${BLUE}═══════════════════════════════════════════════════════${NC}"
}

# ─── Initialize ─────────────────────────────────────────────────────────────
> "$ALERT_FILE"   # Clear previous alerts

header "System Health Check - $(date '+%Y-%m-%d %H:%M:%S')"
echo ""
log "Hostname: $(hostname)"
log "Uptime:   $(uptime -p 2>/dev/null || uptime)"
log "Kernel:   $(uname -r)"

# ─── Check 1: Disk Usage ───────────────────────────────────────────────────
header "Disk Usage"
((TOTAL_CHECKS++))

disk_alert=false
while IFS= read -r line; do
    usage=$(echo "$line" | awk '{print $5}' | tr -d '%')
    mount=$(echo "$line" | awk '{print $6}')
    filesystem=$(echo "$line" | awk '{print $1}')

    if [ "$usage" -gt "$DISK_THRESHOLD" ]; then
        alert "Disk usage on $mount ($filesystem) is at ${usage}% (threshold: ${DISK_THRESHOLD}%)"
        disk_alert=true
    else
        log "  ${mount}: ${usage}% used (${filesystem})"
    fi
done < <(df -h | grep '^/' )

if [ "$disk_alert" = false ]; then
    pass "All disk partitions below ${DISK_THRESHOLD}% threshold"
fi

# ─── Check 2: Memory Usage ─────────────────────────────────────────────────
header "Memory Usage"
((TOTAL_CHECKS++))

# Parse memory info
TOTAL_MEM=$(free -m | awk '/^Mem:/ {print $2}')
USED_MEM=$(free -m | awk '/^Mem:/ {print $3}')
AVAILABLE_MEM=$(free -m | awk '/^Mem:/ {print $7}')
MEM_PERCENT=$((USED_MEM * 100 / TOTAL_MEM))

log "  Total:     ${TOTAL_MEM} MB"
log "  Used:      ${USED_MEM} MB (${MEM_PERCENT}%)"
log "  Available: ${AVAILABLE_MEM} MB"

if [ "$MEM_PERCENT" -gt "$MEMORY_THRESHOLD" ]; then
    alert "Memory usage is at ${MEM_PERCENT}% (threshold: ${MEMORY_THRESHOLD}%)"
else
    pass "Memory usage at ${MEM_PERCENT}% (threshold: ${MEMORY_THRESHOLD}%)"
fi

# Swap check
TOTAL_SWAP=$(free -m | awk '/^Swap:/ {print $2}')
if [ "$TOTAL_SWAP" -gt 0 ]; then
    USED_SWAP=$(free -m | awk '/^Swap:/ {print $3}')
    SWAP_PERCENT=$((USED_SWAP * 100 / TOTAL_SWAP))
    log "  Swap:      ${USED_SWAP}/${TOTAL_SWAP} MB (${SWAP_PERCENT}%)"
fi

# ─── Check 3: CPU Load ─────────────────────────────────────────────────────
header "CPU Load"
((TOTAL_CHECKS++))

# Get number of CPU cores
CPU_CORES=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 1)
LOAD_1=$(cat /proc/loadavg 2>/dev/null | awk '{print $1}' || uptime | awk -F'load average:' '{print $2}' | awk -F',' '{print $1}' | tr -d ' ')

# Calculate load percentage relative to cores
LOAD_PERCENT=$(echo "$LOAD_1 $CPU_CORES" | awk '{printf "%d", ($1 / $2) * 100}')

log "  CPU Cores: ${CPU_CORES}"
log "  Load Avg:  ${LOAD_1}"
log "  Load %:    ${LOAD_PERCENT}%"

if [ "$LOAD_PERCENT" -gt "$CPU_THRESHOLD" ]; then
    alert "CPU load at ${LOAD_PERCENT}% (threshold: ${CPU_THRESHOLD}%)"
else
    pass "CPU load at ${LOAD_PERCENT}% (threshold: ${CPU_THRESHOLD}%)"
fi

# ─── Check 4: Service Status ───────────────────────────────────────────────
header "Service Status"

for service in "${SERVICES[@]}"; do
    ((TOTAL_CHECKS++))

    if systemctl is-active --quiet "$service" 2>/dev/null; then
        pass "$service is running"
    elif pgrep -x "$service" > /dev/null 2>&1; then
        pass "$service is running (detected via pgrep)"
    else
        alert "Service '$service' is NOT running"
    fi
done

# ─── Check 5: Disk I/O Wait ────────────────────────────────────────────────
header "Additional Checks"
((TOTAL_CHECKS++))

# Check for zombie processes
ZOMBIES=$(ps aux | awk '$8 ~ /^Z/ {count++} END {print count+0}')
if [ "$ZOMBIES" -gt 0 ]; then
    alert "$ZOMBIES zombie process(es) detected"
else
    pass "No zombie processes"
fi

# Check open file descriptors
((TOTAL_CHECKS++))
OPEN_FILES=$(cat /proc/sys/fs/file-nr 2>/dev/null | awk '{print $1}' || echo "0")
MAX_FILES=$(cat /proc/sys/fs/file-nr 2>/dev/null | awk '{print $3}' || echo "1")
if [ "$MAX_FILES" -gt 0 ] && [ "$OPEN_FILES" -gt 0 ]; then
    FD_PERCENT=$((OPEN_FILES * 100 / MAX_FILES))
    log "  Open file descriptors: ${OPEN_FILES} / ${MAX_FILES} (${FD_PERCENT}%)"
    if [ "$FD_PERCENT" -gt 80 ]; then
        alert "File descriptor usage at ${FD_PERCENT}%"
    else
        pass "File descriptor usage normal (${FD_PERCENT}%)"
    fi
fi

# ─── Summary ────────────────────────────────────────────────────────────────
header "Summary"
echo ""
log "  Total checks:  ${TOTAL_CHECKS}"
log "  Passed:        ${GREEN}${CHECKS_PASSED}${NC}"
log "  Alerts:        ${RED}${ALERTS}${NC}"
echo ""

if [ "$ALERTS" -gt 0 ]; then
    log "${RED}⚠ ${ALERTS} alert(s) detected! Review ${ALERT_FILE}${NC}"
    exit 1
else
    log "${GREEN}All checks passed. System is healthy.${NC}"
    exit 0
fi
```

### SYNTAX

```
./health-check.sh
```

### Testing

```bash
chmod +x ~/lab-scripts/health-check.sh
sudo ./health-check.sh

# Check exit code
echo "Exit code: $?"

# View alerts if any
cat /tmp/health-alerts.txt
```

---

## Part 3: Log Cleanup Script

### Goal
Write a script that finds old log files, compresses recent ones, and deletes ancient ones.

### The Log Cleanup Script

Create `~/lab-scripts/log-cleanup.sh`:

```bash
#!/bin/bash
# =============================================================================
# log-cleanup.sh - Log File Cleanup and Rotation Script
# =============================================================================
# Usage: ./log-cleanup.sh [log_directory] [compress_days] [delete_days]
# Example: ./log-cleanup.sh /var/log 7 30
# =============================================================================

set -euo pipefail

# ─── Configuration ──────────────────────────────────────────────────────────
LOG_DIR="${1:-/var/log}"
COMPRESS_AFTER_DAYS="${2:-7}"      # Compress logs older than N days
DELETE_AFTER_DAYS="${3:-30}"        # Delete logs older than N days
DRY_RUN="${DRY_RUN:-false}"        # Set DRY_RUN=true for preview mode
REPORT_FILE="/tmp/log-cleanup-report.txt"

# File patterns to process
LOG_PATTERNS=("*.log" "*.log.[0-9]*" "*.out" "*.err")

# ─── Color Codes ────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

# ─── Counters ───────────────────────────────────────────────────────────────
FILES_COMPRESSED=0
FILES_DELETED=0
SPACE_FREED=0

# ─── Functions ──────────────────────────────────────────────────────────────

log() {
    local msg="[$(date '+%Y-%m-%d %H:%M:%S')] $1"
    echo -e "$msg"
    echo "$msg" >> "$REPORT_FILE"
}

get_size() {
    du -sb "$1" 2>/dev/null | awk '{print $1}'
}

human_size() {
    local bytes=$1
    if [ "$bytes" -gt 1073741824 ]; then
        echo "$(echo "$bytes" | awk '{printf "%.2f GB", $1/1073741824}')"
    elif [ "$bytes" -gt 1048576 ]; then
        echo "$(echo "$bytes" | awk '{printf "%.2f MB", $1/1048576}')"
    elif [ "$bytes" -gt 1024 ]; then
        echo "$(echo "$bytes" | awk '{printf "%.2f KB", $1/1024}')"
    else
        echo "${bytes} B"
    fi
}

# ─── Validation ─────────────────────────────────────────────────────────────

if [ ! -d "$LOG_DIR" ]; then
    log "${RED}ERROR: Directory '$LOG_DIR' does not exist${NC}"
    exit 1
fi

# ─── Start ──────────────────────────────────────────────────────────────────

> "$REPORT_FILE"

log "${CYAN}═══════════════════════════════════════════════════════${NC}"
log "${CYAN}  Log Cleanup Script${NC}"
log "${CYAN}═══════════════════════════════════════════════════════${NC}"
log ""
log "  Directory:     $LOG_DIR"
log "  Compress after: $COMPRESS_AFTER_DAYS days"
log "  Delete after:   $DELETE_AFTER_DAYS days"
log "  Dry run:        $DRY_RUN"
log ""

# Calculate initial disk usage
INITIAL_USAGE=$(du -sb "$LOG_DIR" 2>/dev/null | awk '{print $1}')

# ─── Step 1: Delete Old Compressed Logs ─────────────────────────────────────

log "${YELLOW}Step 1: Deleting logs older than $DELETE_AFTER_DAYS days...${NC}"

while IFS= read -r -d '' file; do
    file_size=$(get_size "$file")

    if [ "$DRY_RUN" = "true" ]; then
        log "  [DRY RUN] Would delete: $file ($(human_size "$file_size"))"
    else
        rm -f "$file"
        log "  Deleted: $file ($(human_size "$file_size"))"
    fi

    SPACE_FREED=$((SPACE_FREED + file_size))
    ((FILES_DELETED++))
done < <(find "$LOG_DIR" -maxdepth 2 \( -name "*.gz" -o -name "*.log" -o -name "*.out" \) -mtime +"$DELETE_AFTER_DAYS" -type f -print0 2>/dev/null)

log "  Files marked for deletion: $FILES_DELETED"
log ""

# ─── Step 2: Compress Old Uncompressed Logs ─────────────────────────────────

log "${YELLOW}Step 2: Compressing logs older than $COMPRESS_AFTER_DAYS days...${NC}"

for pattern in "${LOG_PATTERNS[@]}"; do
    while IFS= read -r -d '' file; do
        # Skip already compressed files
        if [[ "$file" == *.gz ]]; then
            continue
        fi

        file_size=$(get_size "$file")

        if [ "$DRY_RUN" = "true" ]; then
            log "  [DRY RUN] Would compress: $file ($(human_size "$file_size"))"
        else
            gzip "$file"
            compressed_size=$(get_size "${file}.gz")
            saved=$((file_size - compressed_size))
            log "  Compressed: $file ($(human_size "$file_size") -> $(human_size "$compressed_size"), saved $(human_size "$saved"))"
            SPACE_FREED=$((SPACE_FREED + saved))
        fi

        ((FILES_COMPRESSED++))
    done < <(find "$LOG_DIR" -maxdepth 2 -name "$pattern" -mtime +"$COMPRESS_AFTER_DAYS" -type f -not -name "*.gz" -print0 2>/dev/null)
done

log "  Files compressed: $FILES_COMPRESSED"
log ""

# ─── Step 3: Report Empty Log Files ─────────────────────────────────────────

log "${YELLOW}Step 3: Checking for empty log files...${NC}"

EMPTY_COUNT=0
while IFS= read -r -d '' file; do
    if [ ! -s "$file" ]; then
        log "  Empty file: $file"
        ((EMPTY_COUNT++))
    fi
done < <(find "$LOG_DIR" -maxdepth 2 -name "*.log" -type f -print0 2>/dev/null)

log "  Empty log files found: $EMPTY_COUNT"
log ""

# ─── Step 4: Show Current Disk Usage ────────────────────────────────────────

log "${YELLOW}Step 4: Current log directory status...${NC}"

# Top 10 largest files
log "  Largest log files:"
find "$LOG_DIR" -maxdepth 2 -type f \( -name "*.log*" -o -name "*.gz" \) -printf '%s %p\n' 2>/dev/null | \
    sort -rn | head -10 | while read -r size filepath; do
    log "    $(human_size "$size")  $filepath"
done

log ""

# ─── Summary ────────────────────────────────────────────────────────────────

FINAL_USAGE=$(du -sb "$LOG_DIR" 2>/dev/null | awk '{print $1}')

log "${GREEN}═══════════════════════════════════════════════════════${NC}"
log "${GREEN}  Cleanup Summary${NC}"
log "${GREEN}═══════════════════════════════════════════════════════${NC}"
log ""
log "  Files deleted:    $FILES_DELETED"
log "  Files compressed: $FILES_COMPRESSED"
log "  Space freed:      $(human_size $SPACE_FREED)"
log "  Initial usage:    $(human_size $INITIAL_USAGE)"
log "  Final usage:      $(human_size $FINAL_USAGE)"
log ""
log "  Full report: $REPORT_FILE"
```

### Testing

```bash
chmod +x ~/lab-scripts/log-cleanup.sh

# Create sample log files for testing
mkdir -p /tmp/test-logs
for i in $(seq 1 20); do
    dd if=/dev/urandom bs=1024 count=100 2>/dev/null | base64 > "/tmp/test-logs/app-$i.log"
    # Set modification time to various days ago
    touch -d "$i days ago" "/tmp/test-logs/app-$i.log"
done

# Dry run first
DRY_RUN=true ./log-cleanup.sh /tmp/test-logs 7 15

# Actual run
./log-cleanup.sh /tmp/test-logs 7 15
```

---

## Part 4: Scheduling with Cron

### Understanding Crontab Syntax

```mermaid
graph LR
    A["* * * * * command"] --> B["minute<br/>0-59"]
    A --> C["hour<br/>0-23"]
    A --> D["day of month<br/>1-31"]
    A --> E["month<br/>1-12"]
    A --> F["day of week<br/>0-7"]

    style A fill:#3498db,stroke:#2980b9,color:#fff
    style B fill:#e74c3c,stroke:#c0392b,color:#fff
    style C fill:#e67e22,stroke:#d35400,color:#fff
    style D fill:#2ecc71,stroke:#27ae60,color:#fff
    style E fill:#9b59b6,stroke:#8e44ad,color:#fff
    style F fill:#1abc9c,stroke:#16a085,color:#fff
```

### Crontab Syntax Reference

```
 ┌───────────── minute (0 - 59)
 │ ┌───────────── hour (0 - 23)
 │ │ ┌───────────── day of month (1 - 31)
 │ │ │ ┌───────────── month (1 - 12)
 │ │ │ │ ┌───────────── day of week (0 - 7, 0 and 7 = Sunday)
 │ │ │ │ │
 * * * * * command_to_execute
```

### Common Cron Patterns

| Pattern | Meaning |
|---------|---------|
| `0 * * * *` | Every hour, on the hour |
| `0 2 * * *` | Daily at 2:00 AM |
| `0 2 * * 0` | Every Sunday at 2:00 AM |
| `*/15 * * * *` | Every 15 minutes |
| `0 0 1 * *` | First day of every month at midnight |
| `0 9-17 * * 1-5` | Every hour from 9 AM to 5 PM, weekdays |
| `@reboot` | Once at startup |
| `@daily` | Once a day (same as `0 0 * * *`) |
| `@hourly` | Once an hour (same as `0 * * * *`) |

### Setting Up the Cron Schedule

```bash
# Edit crontab
crontab -e
```

Add these entries:

```cron
# =============================================================================
# DevOps Automation Scripts
# =============================================================================

# Backup: Daily at 2:00 AM
0 2 * * * /home/user/lab-scripts/backup.sh /home/user/project /home/user/backups 7 >> /var/log/backup-cron.log 2>&1

# Health Check: Every 15 minutes
*/15 * * * * /home/user/lab-scripts/health-check.sh >> /var/log/health-check-cron.log 2>&1

# Log Cleanup: Weekly on Sunday at 3:00 AM
0 3 * * 0 /home/user/lab-scripts/log-cleanup.sh /var/log 7 30 >> /var/log/log-cleanup-cron.log 2>&1

# =============================================================================
```

### SYNTAX

```
crontab -e          # Edit current user's crontab
crontab -l          # List current crontab
crontab -r          # Remove all cron jobs (careful!)
crontab -u user -l  # List another user's crontab (root only)
```

### FLAGS

| Flag | Description |
|------|-------------|
| `-e` | Edit the crontab using the default editor |
| `-l` | Display the current crontab |
| `-r` | Remove the current crontab entirely |
| `-u user` | Operate on a specific user's crontab |

### Verifying Cron Jobs

```bash
# List your cron jobs
crontab -l

# Check if cron service is running
systemctl status cron

# Watch cron logs
sudo tail -f /var/log/syslog | grep CRON

# Or on some systems
sudo journalctl -u cron -f
```

---

## Part 5: Cron Logging Wrapper

### A Better Way to Log Cron Jobs

Create `~/lab-scripts/cron-wrapper.sh`:

```bash
#!/bin/bash
# =============================================================================
# cron-wrapper.sh - Wrapper for cron jobs with logging and error handling
# =============================================================================
# Usage: cron-wrapper.sh <job_name> <command> [args...]
# =============================================================================

JOB_NAME="${1:?Usage: $0 <job_name> <command> [args...]}"
shift
COMMAND="$@"

LOG_DIR="/var/log/cron-jobs"
mkdir -p "$LOG_DIR"

LOG_FILE="${LOG_DIR}/${JOB_NAME}.log"
LOCK_FILE="/tmp/cron-${JOB_NAME}.lock"

# ─── Prevent Overlapping Runs ───────────────────────────────────────────────

if [ -f "$LOCK_FILE" ]; then
    LOCK_PID=$(cat "$LOCK_FILE")
    if kill -0 "$LOCK_PID" 2>/dev/null; then
        echo "[$(date)] Job '$JOB_NAME' is already running (PID: $LOCK_PID). Skipping." >> "$LOG_FILE"
        exit 0
    else
        echo "[$(date)] Removing stale lock file for '$JOB_NAME'" >> "$LOG_FILE"
        rm -f "$LOCK_FILE"
    fi
fi

# Create lock file
echo $$ > "$LOCK_FILE"

# ─── Run the Job ────────────────────────────────────────────────────────────

{
    echo "════════════════════════════════════════════════"
    echo "Job:     $JOB_NAME"
    echo "Command: $COMMAND"
    echo "Started: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "════════════════════════════════════════════════"

    START_TIME=$(date +%s)

    # Execute the command
    eval "$COMMAND"
    EXIT_CODE=$?

    END_TIME=$(date +%s)
    DURATION=$((END_TIME - START_TIME))

    echo ""
    echo "════════════════════════════════════════════════"
    echo "Finished: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Duration: ${DURATION} seconds"
    echo "Exit code: ${EXIT_CODE}"
    echo "════════════════════════════════════════════════"
    echo ""

} >> "$LOG_FILE" 2>&1

# ─── Cleanup ────────────────────────────────────────────────────────────────

rm -f "$LOCK_FILE"
exit ${EXIT_CODE:-0}
```

### Updated Crontab Using the Wrapper

```cron
# Backup with wrapper
0 2 * * * /home/user/lab-scripts/cron-wrapper.sh backup "/home/user/lab-scripts/backup.sh /home/user/project /home/user/backups 7"

# Health check with wrapper
*/15 * * * * /home/user/lab-scripts/cron-wrapper.sh health-check "/home/user/lab-scripts/health-check.sh"

# Log cleanup with wrapper
0 3 * * 0 /home/user/lab-scripts/cron-wrapper.sh log-cleanup "/home/user/lab-scripts/log-cleanup.sh /var/log 7 30"
```

---

## Lab Exercises

### Exercise 1: Enhance the Backup Script
Add email notification on failure. Hint: use `mail` command or write to a webhook.

```bash
# Add this function to backup.sh
send_alert() {
    local subject="$1"
    local body="$2"
    echo "$body" | mail -s "$subject" admin@example.com 2>/dev/null || \
    echo "[ALERT] $subject: $body" >> /tmp/backup-alerts.txt
}
```

### Exercise 2: Add Network Checks to Health Check
Check if important ports are open and if DNS resolution works.

```bash
# Add these checks to health-check.sh
# Check DNS
if nslookup google.com > /dev/null 2>&1; then
    pass "DNS resolution working"
else
    alert "DNS resolution failed"
fi

# Check port connectivity
for port in 80 443 5432; do
    if ss -tlnp | grep -q ":${port} "; then
        pass "Port $port is listening"
    else
        alert "Port $port is NOT listening"
    fi
done
```

### Exercise 3: Create a Database Backup Script
Extend the backup script to dump PostgreSQL before archiving.

```bash
# Database backup addition
pg_dump -U postgres mydb > /tmp/db_dump_${TIMESTAMP}.sql
# Include in the tar archive
```

---

## Automation Workflow

```mermaid
graph TD
    A[Cron Triggers Job] --> B[cron-wrapper.sh]
    B --> C{Lock File<br/>Exists?}
    C -->|Yes| D[Skip - Already Running]
    C -->|No| E[Create Lock File]
    E --> F[Run Script]
    F --> G{Exit Code?}
    G -->|0 - Success| H[Log Success]
    G -->|Non-zero| I[Log Error]
    I --> J[Send Alert]
    H --> K[Remove Lock File]
    J --> K

    style A fill:#3498db,stroke:#2980b9,color:#fff
    style F fill:#2ecc71,stroke:#27ae60,color:#fff
    style I fill:#e74c3c,stroke:#c0392b,color:#fff
    style J fill:#e74c3c,stroke:#c0392b,color:#fff
```

---

## Troubleshooting Cron Issues

| Problem | Cause | Fix |
|---------|-------|-----|
| Script works manually but not in cron | Missing PATH | Use full paths: `/usr/bin/tar` not `tar` |
| No output from cron job | STDOUT/STDERR not redirected | Add `>> /var/log/job.log 2>&1` |
| Permission denied | Script not executable | `chmod +x script.sh` |
| Job runs twice | Overlapping runs | Use lock file mechanism |
| Environment variables missing | Cron has minimal env | Define vars in script, not `.bashrc` |
| "command not found" in cron | PATH not set | Add `PATH=/usr/local/bin:/usr/bin:/bin` at top of crontab |

---

## Key Takeaways

1. **Always use `set -euo pipefail`** at the top of production scripts. It catches errors early and prevents silent failures.

2. **Validate inputs** before doing anything destructive. Check that directories exist, arguments are provided, and permissions are correct.

3. **Log everything**. When a cron job runs at 2 AM and fails, the only witness is the log file.

4. **Use lock files** to prevent overlapping runs. A backup script that runs twice simultaneously can corrupt data.

5. **Backup rotation is essential**. Without it, your backup disk fills up and the script you wrote to prevent data loss becomes the cause of data loss.

6. **Dry run mode** is not optional for cleanup scripts. One wrong `find ... -delete` can end your weekend.

7. **Cron has a minimal environment**. Always use absolute paths, define your own PATH, and never rely on shell aliases or `.bashrc` settings.

8. **Test manually first**, then schedule. A script that fails in cron but works in your terminal is almost always an environment issue.

9. **Monitor your automation**. An unmonitored cron job is worse than no cron job: it gives you false confidence that something is being done.

10. **Version control your scripts**. Store them in Git. When a script breaks after an edit, `git diff` tells you exactly what changed.
