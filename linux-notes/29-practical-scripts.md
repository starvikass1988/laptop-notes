# Lesson 29: Practical Scripts

## Topic
Real-world bash scripts every DevOps engineer needs — automated backups, server health checks, log rotation, deployment automation, and disk space alerts. Complete, production-ready scripts you can use immediately.

---

## WHY THIS MATTERS

Knowing bash syntax is like knowing how to hold a hammer. This lesson is about building houses. These are the scripts that run on every production server, in every CI/CD pipeline, and in every DevOps engineer's toolkit. A backup script that runs at 2 AM prevents data loss. A health check script that runs every minute catches outages before customers notice. A deployment script that runs the same steps every time eliminates the "I forgot to restart the service" class of errors. These scripts are not exercises — they are the foundation of reliable operations.

---

## Story: The Night Watchman's Routine

Picture a night watchman responsible for a large building.

Every night at exactly 2 AM, the watchman performs his **backup round**: he photographs every important document in the building and stores the copies in a fireproof safe. If there's a flood or fire, nothing is lost. He also checks old copies — anything older than 30 days gets shredded to save space. This is the **backup script**.

Every 5 minutes, the watchman walks a circuit, checking each floor. Is the temperature normal? Are the lights working? Is the water pressure steady? Are any doors that should be locked actually locked? He records everything in a logbook. If something is wrong, he calls the building manager immediately. This is the **health check script**.

Every morning, the watchman reviews the security camera footage. Tapes older than 7 days are recycled — you keep enough history to investigate incidents, but not so much that storage overflows. He compresses older tapes to save room. This is the **log rotation script**.

When new furniture arrives (a deployment), the watchman follows a precise checklist: check the delivery manifest, photograph the existing furniture (backup), move the old furniture to storage, place the new furniture, verify everything is in the right position, and report success. If anything goes wrong at any step, he stops and calls for help instead of making things worse. This is the **deployment script**.

And the watchman checks the building's storage rooms every hour. If any room is more than 80% full, he sends a warning. If it's more than 90% full, he sends an urgent alert. Nobody wants to discover that storage is full when there's a delivery to accept. This is the **disk alert script**.

The watchman never forgets, never gets tired, and never skips steps. Your scripts are the same.

---

## Script 1: Automated Backup

```bash
#!/bin/bash
#=============================================================================
# backup.sh — Automated backup with rotation
#
# Usage:  ./backup.sh [retention_days]
# Example: ./backup.sh 30
#
# Backs up specified directories, compresses them, and removes old backups.
# Designed to run via cron: 0 2 * * * /opt/scripts/backup.sh 30
#=============================================================================
set -euo pipefail

# ---- Configuration ----
BACKUP_DIR="/var/backups/automated"
LOG_FILE="/var/log/backup.log"
RETENTION_DAYS=${1:-30}
TIMESTAMP=$(date +%Y%m%d-%H%M%S)
HOSTNAME=$(hostname)

# Directories to back up
BACKUP_TARGETS=(
    "/etc/nginx"
    "/etc/ssh"
    "/var/www"
    "/opt/app/config"
    "/home"
)

# Optional: MySQL database backup
DB_BACKUP=false
DB_USER="backup"
DB_PASS_FILE="/root/.db_backup_pass"    # Store password in a file, not the script
DB_NAMES=("myapp_production" "myapp_analytics")

# ---- Functions ----
log() {
    local MESSAGE="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    echo "$MESSAGE"
    echo "$MESSAGE" >> "$LOG_FILE"
}

log_error() {
    local MESSAGE="[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: $*"
    echo "$MESSAGE" >&2
    echo "$MESSAGE" >> "$LOG_FILE"
}

cleanup_old_backups() {
    local count
    count=$(find "$BACKUP_DIR" -name "*.tar.gz" -mtime +"$RETENTION_DAYS" 2>/dev/null | wc -l)

    if [ "$count" -gt 0 ]; then
        log "Cleaning up $count backup(s) older than $RETENTION_DAYS days"
        find "$BACKUP_DIR" -name "*.tar.gz" -mtime +"$RETENTION_DAYS" -delete
    else
        log "No old backups to clean up"
    fi
}

backup_directory() {
    local source_dir=$1
    local dir_name
    dir_name=$(basename "$source_dir")
    local backup_file="$BACKUP_DIR/${HOSTNAME}_${dir_name}_${TIMESTAMP}.tar.gz"

    if [ ! -d "$source_dir" ]; then
        log "SKIP: $source_dir does not exist"
        return 0
    fi

    log "Backing up: $source_dir"
    tar czf "$backup_file" -C "$(dirname "$source_dir")" "$dir_name" 2>/dev/null

    local size
    size=$(du -h "$backup_file" | cut -f1)
    log "  Created: $backup_file ($size)"
}

backup_database() {
    local db_name=$1
    local backup_file="$BACKUP_DIR/${HOSTNAME}_db_${db_name}_${TIMESTAMP}.sql.gz"

    if [ ! -f "$DB_PASS_FILE" ]; then
        log_error "Database password file not found: $DB_PASS_FILE"
        return 1
    fi

    log "Backing up database: $db_name"
    mysqldump -u "$DB_USER" -p"$(cat "$DB_PASS_FILE")" "$db_name" 2>/dev/null | gzip > "$backup_file"

    local size
    size=$(du -h "$backup_file" | cut -f1)
    log "  Created: $backup_file ($size)"
}

get_total_size() {
    du -sh "$BACKUP_DIR" 2>/dev/null | cut -f1
}

# ---- Main ----
log "=========================================="
log "BACKUP STARTED"
log "Host: $HOSTNAME"
log "Retention: $RETENTION_DAYS days"
log "=========================================="

# Create backup directory
mkdir -p "$BACKUP_DIR"

# Step 1: Clean up old backups
cleanup_old_backups

# Step 2: Backup directories
FAILED=0
for TARGET in "${BACKUP_TARGETS[@]}"; do
    if ! backup_directory "$TARGET"; then
        log_error "Failed to backup: $TARGET"
        ((FAILED++))
    fi
done

# Step 3: Backup databases (if enabled)
if [ "$DB_BACKUP" = true ]; then
    for DB in "${DB_NAMES[@]}"; do
        if ! backup_database "$DB"; then
            log_error "Failed to backup database: $DB"
            ((FAILED++))
        fi
    done
fi

# Step 4: Report
TOTAL_SIZE=$(get_total_size)
log ""
log "=========================================="
log "BACKUP COMPLETED"
log "Total backup size: $TOTAL_SIZE"
log "Failures: $FAILED"
log "=========================================="

if [ $FAILED -gt 0 ]; then
    log_error "Backup completed with $FAILED error(s)"
    exit 1
fi

exit 0
```

---

## Script 2: Server Health Check

```bash
#!/bin/bash
#=============================================================================
# health-check.sh — Comprehensive server health check
#
# Usage:  ./health-check.sh [--json] [--alert]
#
# Checks: CPU, memory, disk, services, ports, connectivity
# Returns: exit 0 (all OK), exit 1 (warnings), exit 2 (critical)
#=============================================================================
set -uo pipefail

# ---- Configuration ----
DISK_WARN_THRESHOLD=80
DISK_CRIT_THRESHOLD=90
MEM_WARN_THRESHOLD=80
MEM_CRIT_THRESHOLD=95
LOAD_WARN_MULTIPLIER=2    # Warning if load > 2x CPU cores
LOAD_CRIT_MULTIPLIER=4    # Critical if load > 4x CPU cores

REQUIRED_SERVICES=("ssh" "nginx")
REQUIRED_PORTS=(22 80 443)
CONNECTIVITY_TARGETS=("8.8.8.8" "1.1.1.1")

# ---- State Tracking ----
WARNINGS=0
CRITICALS=0
OUTPUT=""

# ---- Functions ----
ok() {
    OUTPUT+="[  OK  ] $*\n"
}

warn() {
    OUTPUT+="[ WARN ] $*\n"
    ((WARNINGS++))
}

crit() {
    OUTPUT+="[ CRIT ] $*\n"
    ((CRITICALS++))
}

check_disk() {
    local mount usage
    while read -r mount usage; do
        usage=${usage%\%}
        if [ "$usage" -ge "$DISK_CRIT_THRESHOLD" ]; then
            crit "Disk $mount at ${usage}% (threshold: ${DISK_CRIT_THRESHOLD}%)"
        elif [ "$usage" -ge "$DISK_WARN_THRESHOLD" ]; then
            warn "Disk $mount at ${usage}% (threshold: ${DISK_WARN_THRESHOLD}%)"
        else
            ok "Disk $mount at ${usage}%"
        fi
    done < <(df -h --output=target,pcent | tail -n +2 | awk '{print $1, $2}')
}

check_memory() {
    local total used percentage
    read -r total used <<< $(free -m | awk 'NR==2 {print $2, $3}')
    percentage=$((used * 100 / total))

    if [ "$percentage" -ge "$MEM_CRIT_THRESHOLD" ]; then
        crit "Memory at ${percentage}% (${used}MB / ${total}MB)"
    elif [ "$percentage" -ge "$MEM_WARN_THRESHOLD" ]; then
        warn "Memory at ${percentage}% (${used}MB / ${total}MB)"
    else
        ok "Memory at ${percentage}% (${used}MB / ${total}MB)"
    fi
}

check_load() {
    local cores load_1m load_int warn_threshold crit_threshold
    cores=$(nproc)
    load_1m=$(cat /proc/loadavg | awk '{print $1}')
    load_int=${load_1m%.*}
    warn_threshold=$((cores * LOAD_WARN_MULTIPLIER))
    crit_threshold=$((cores * LOAD_CRIT_MULTIPLIER))

    if [ "$load_int" -ge "$crit_threshold" ]; then
        crit "Load average ${load_1m} (${cores} cores, threshold: ${crit_threshold})"
    elif [ "$load_int" -ge "$warn_threshold" ]; then
        warn "Load average ${load_1m} (${cores} cores, threshold: ${warn_threshold})"
    else
        ok "Load average ${load_1m} (${cores} cores)"
    fi
}

check_services() {
    for service in "${REQUIRED_SERVICES[@]}"; do
        if systemctl is-active --quiet "$service" 2>/dev/null; then
            ok "Service $service is running"
        else
            crit "Service $service is NOT running"
        fi
    done
}

check_ports() {
    for port in "${REQUIRED_PORTS[@]}"; do
        if ss -tln | grep -q ":${port} "; then
            ok "Port $port is listening"
        else
            crit "Port $port is NOT listening"
        fi
    done
}

check_connectivity() {
    for target in "${CONNECTIVITY_TARGETS[@]}"; do
        if ping -c 1 -W 3 "$target" > /dev/null 2>&1; then
            ok "Connectivity to $target"
        else
            warn "Cannot reach $target"
        fi
    done
}

check_uptime() {
    local uptime_seconds
    uptime_seconds=$(cat /proc/uptime | awk '{print int($1)}')

    if [ "$uptime_seconds" -lt 300 ]; then
        warn "Server rebooted recently (uptime: $(uptime -p))"
    else
        ok "Uptime: $(uptime -p)"
    fi
}

# ---- Main ----
echo "=== Server Health Check ==="
echo "Host: $(hostname)"
echo "Date: $(date)"
echo ""

check_disk
check_memory
check_load
check_uptime
check_services
check_ports
check_connectivity

echo -e "$OUTPUT"
echo ""
echo "--- Summary ---"
echo "Criticals: $CRITICALS"
echo "Warnings:  $WARNINGS"

if [ "$CRITICALS" -gt 0 ]; then
    echo "Status: CRITICAL"
    exit 2
elif [ "$WARNINGS" -gt 0 ]; then
    echo "Status: WARNING"
    exit 1
else
    echo "Status: OK"
    exit 0
fi
```

---

## Script 3: Log Rotation

```bash
#!/bin/bash
#=============================================================================
# log-rotate.sh — Custom log rotation script
#
# Usage:  ./log-rotate.sh
#
# Rotates application logs, compresses old logs, removes expired ones.
# Designed for apps that don't use logrotate or need custom handling.
#=============================================================================
set -euo pipefail

# ---- Configuration ----
LOG_DIRS=(
    "/var/log/myapp"
    "/var/www/app/logs"
    "/opt/services/api/logs"
)
MAX_SIZE_MB=100              # Rotate logs larger than this
COMPRESS_AFTER_DAYS=1        # Compress logs older than this
DELETE_AFTER_DAYS=30         # Delete logs older than this
KEEP_ROTATIONS=10            # Keep this many rotated versions
LOG_FILE="/var/log/log-rotate.log"
TIMESTAMP=$(date +%Y%m%d-%H%M%S)

# ---- Functions ----
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

get_size_mb() {
    local file=$1
    local size_bytes
    size_bytes=$(stat -f%z "$file" 2>/dev/null || stat -c%s "$file" 2>/dev/null)
    echo $((size_bytes / 1024 / 1024))
}

rotate_log() {
    local log_file=$1
    local rotated="${log_file}.${TIMESTAMP}"

    log "Rotating: $log_file → $rotated"

    # Copy and truncate (safer than move for running processes)
    cp "$log_file" "$rotated"
    truncate -s 0 "$log_file"

    # Compress the rotated file
    gzip "$rotated"
    log "  Compressed: ${rotated}.gz"
}

cleanup_old_rotations() {
    local log_dir=$1
    local pattern=$2

    # Remove very old compressed logs
    find "$log_dir" -name "${pattern}*.gz" -mtime +"$DELETE_AFTER_DAYS" -delete 2>/dev/null

    # Keep only KEEP_ROTATIONS of each log
    for base_log in $(find "$log_dir" -maxdepth 1 -name "${pattern}" -type f 2>/dev/null); do
        local base_name
        base_name=$(basename "$base_log")
        local count
        count=$(find "$log_dir" -name "${base_name}.*" -type f 2>/dev/null | wc -l)

        if [ "$count" -gt "$KEEP_ROTATIONS" ]; then
            local excess=$((count - KEEP_ROTATIONS))
            log "  Removing $excess old rotation(s) for $base_name"
            find "$log_dir" -name "${base_name}.*" -type f -printf '%T@ %p\n' 2>/dev/null \
                | sort -n | head -"$excess" | cut -d' ' -f2- | xargs -r rm -f
        fi
    done
}

compress_uncompressed() {
    local log_dir=$1

    find "$log_dir" -name "*.log.*" ! -name "*.gz" -mtime +"$COMPRESS_AFTER_DAYS" -type f 2>/dev/null \
        | while read -r file; do
            log "  Compressing: $file"
            gzip "$file"
        done
}

# ---- Main ----
log "=========================================="
log "LOG ROTATION STARTED"
log "=========================================="

ROTATED=0
COMPRESSED=0

for DIR in "${LOG_DIRS[@]}"; do
    if [ ! -d "$DIR" ]; then
        log "SKIP: $DIR does not exist"
        continue
    fi

    log "Processing: $DIR"

    # Rotate large logs
    find "$DIR" -maxdepth 1 -name "*.log" -type f 2>/dev/null | while read -r LOG; do
        SIZE=$(get_size_mb "$LOG")
        if [ "$SIZE" -ge "$MAX_SIZE_MB" ]; then
            rotate_log "$LOG"
            ((ROTATED++)) || true
        fi
    done

    # Compress old uncompressed rotated logs
    compress_uncompressed "$DIR"

    # Clean up old rotations
    cleanup_old_rotations "$DIR" "*.log"
done

log ""
log "=========================================="
log "LOG ROTATION COMPLETED"
log "Logs rotated: $ROTATED"
log "=========================================="

exit 0
```

---

## Script 4: Deployment Script

```bash
#!/bin/bash
#=============================================================================
# deploy.sh — Application deployment script
#
# Usage:  ./deploy.sh <environment> <version>
# Example: ./deploy.sh production v2.1.0
#          ./deploy.sh staging latest
#
# Steps: validate → backup → deploy → verify → report
#=============================================================================
set -euo pipefail

# ---- Configuration ----
APP_NAME="myapp"
APP_DIR="/var/www/${APP_NAME}"
BACKUP_DIR="/var/backups/deployments"
REPO_URL="https://github.com/company/${APP_NAME}.git"
HEALTH_URL="http://localhost/health"
HEALTH_TIMEOUT=30
ROLLBACK_ON_FAIL=true
SERVICE_NAME="${APP_NAME}"

# ---- Argument Validation ----
if [ $# -ne 2 ]; then
    echo "Usage: $0 <environment> <version>"
    echo ""
    echo "Environments: production, staging, development"
    echo "Version: tag name (e.g., v2.1.0) or 'latest'"
    echo ""
    echo "Examples:"
    echo "  $0 staging v2.1.0"
    echo "  $0 production v2.0.5"
    exit 1
fi

ENVIRONMENT=$1
VERSION=$2
TIMESTAMP=$(date +%Y%m%d-%H%M%S)
DEPLOY_LOG="/var/log/deploy-${TIMESTAMP}.log"

# ---- Functions ----
log() {
    local msg="[$(date '+%H:%M:%S')] $*"
    echo "$msg"
    echo "$msg" >> "$DEPLOY_LOG"
}

log_error() {
    local msg="[$(date '+%H:%M:%S')] ERROR: $*"
    echo "$msg" >&2
    echo "$msg" >> "$DEPLOY_LOG"
}

step() {
    local step_num=$1
    shift
    log ""
    log "--- Step $step_num: $* ---"
}

validate_environment() {
    case "$ENVIRONMENT" in
        production|staging|development)
            return 0
            ;;
        *)
            log_error "Invalid environment: $ENVIRONMENT"
            log_error "Valid options: production, staging, development"
            exit 1
            ;;
    esac
}

confirm_production() {
    if [ "$ENVIRONMENT" = "production" ]; then
        echo ""
        echo "======================================"
        echo "  WARNING: PRODUCTION DEPLOYMENT"
        echo "  Version: $VERSION"
        echo "======================================"
        echo ""
        read -p "Type 'yes-deploy' to confirm: " CONFIRM
        if [ "$CONFIRM" != "yes-deploy" ]; then
            log "Deployment cancelled by user"
            exit 0
        fi
    fi
}

create_backup() {
    mkdir -p "$BACKUP_DIR"

    if [ -d "$APP_DIR" ]; then
        local backup_file="$BACKUP_DIR/${APP_NAME}-${TIMESTAMP}.tar.gz"
        tar czf "$backup_file" -C "$(dirname "$APP_DIR")" "$(basename "$APP_DIR")"
        log "Backup created: $backup_file"
        echo "$backup_file"
    else
        log "No existing deployment to backup"
        echo ""
    fi
}

deploy_code() {
    if [ ! -d "$APP_DIR" ]; then
        log "Cloning repository..."
        git clone "$REPO_URL" "$APP_DIR"
    fi

    cd "$APP_DIR"

    log "Fetching latest code..."
    git fetch --all --tags

    if [ "$VERSION" = "latest" ]; then
        git checkout main
        git pull origin main
    else
        git checkout "$VERSION"
    fi

    log "Deployed version: $(git describe --tags --always)"
}

install_dependencies() {
    cd "$APP_DIR"

    if [ -f "package.json" ]; then
        log "Installing Node.js dependencies..."
        npm ci --production 2>/dev/null || npm install --production
    elif [ -f "requirements.txt" ]; then
        log "Installing Python dependencies..."
        pip install -r requirements.txt
    elif [ -f "Gemfile" ]; then
        log "Installing Ruby dependencies..."
        bundle install --deployment
    fi
}

restart_service() {
    log "Restarting $SERVICE_NAME..."

    if systemctl is-active --quiet "$SERVICE_NAME" 2>/dev/null; then
        sudo systemctl restart "$SERVICE_NAME"
    else
        sudo systemctl start "$SERVICE_NAME"
    fi

    sleep 2

    if systemctl is-active --quiet "$SERVICE_NAME"; then
        log "Service $SERVICE_NAME is running"
    else
        log_error "Service $SERVICE_NAME failed to start"
        return 1
    fi
}

health_check() {
    log "Running health check (timeout: ${HEALTH_TIMEOUT}s)..."

    local elapsed=0
    while [ $elapsed -lt $HEALTH_TIMEOUT ]; do
        if curl -sf "$HEALTH_URL" > /dev/null 2>&1; then
            log "Health check passed!"
            return 0
        fi

        sleep 2
        elapsed=$((elapsed + 2))
        log "  Waiting... (${elapsed}s)"
    done

    log_error "Health check failed after ${HEALTH_TIMEOUT}s"
    return 1
}

rollback() {
    local backup_file=$1

    if [ -z "$backup_file" ] || [ ! -f "$backup_file" ]; then
        log_error "No backup available for rollback"
        return 1
    fi

    log "ROLLING BACK to previous version..."

    rm -rf "$APP_DIR"
    mkdir -p "$APP_DIR"
    tar xzf "$backup_file" -C "$(dirname "$APP_DIR")"

    restart_service
    log "Rollback complete"
}

# ---- Main ----
log "=========================================="
log "DEPLOYMENT: $APP_NAME"
log "Environment: $ENVIRONMENT"
log "Version: $VERSION"
log "Host: $(hostname)"
log "=========================================="

step 1 "Validate"
validate_environment
confirm_production
log "Validation passed"

step 2 "Backup"
BACKUP_FILE=$(create_backup)

step 3 "Deploy"
deploy_code

step 4 "Dependencies"
install_dependencies

step 5 "Restart"
if ! restart_service; then
    if [ "$ROLLBACK_ON_FAIL" = true ] && [ -n "$BACKUP_FILE" ]; then
        step "R" "Rollback"
        rollback "$BACKUP_FILE"
    fi
    exit 1
fi

step 6 "Verify"
if ! health_check; then
    if [ "$ROLLBACK_ON_FAIL" = true ] && [ -n "$BACKUP_FILE" ]; then
        step "R" "Rollback"
        rollback "$BACKUP_FILE"
    fi
    exit 1
fi

log ""
log "=========================================="
log "DEPLOYMENT SUCCESSFUL"
log "Environment: $ENVIRONMENT"
log "Version: $VERSION"
log "Duration: ${SECONDS}s"
log "Log: $DEPLOY_LOG"
log "=========================================="

exit 0
```

---

## Script 5: Disk Space Alert

```bash
#!/bin/bash
#=============================================================================
# disk-alert.sh — Disk space monitoring and alerting
#
# Usage:  ./disk-alert.sh [warn_threshold] [crit_threshold]
# Example: ./disk-alert.sh 80 90
#
# Checks all mounted filesystems and reports status.
# Designed for cron: */15 * * * * /opt/scripts/disk-alert.sh 80 90
#=============================================================================
set -uo pipefail

# ---- Configuration ----
WARN_THRESHOLD=${1:-80}
CRIT_THRESHOLD=${2:-90}
ALERT_LOG="/var/log/disk-alert.log"
HOSTNAME=$(hostname)
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

# Alert method: log, email, slack, or all
ALERT_METHOD="log"
# SLACK_WEBHOOK="https://hooks.slack.com/services/YOUR/WEBHOOK/URL"
# ALERT_EMAIL="devops@company.com"

# ---- Functions ----
log_alert() {
    local level=$1
    local message=$2
    echo "[$TIMESTAMP] [$level] $message" >> "$ALERT_LOG"
}

send_slack() {
    local message=$1
    if [ -n "${SLACK_WEBHOOK:-}" ]; then
        curl -sf -X POST -H "Content-Type: application/json" \
            -d "{\"text\": \"$message\"}" \
            "$SLACK_WEBHOOK" > /dev/null 2>&1 || true
    fi
}

send_email() {
    local subject=$1
    local body=$2
    if [ -n "${ALERT_EMAIL:-}" ]; then
        echo "$body" | mail -s "$subject" "$ALERT_EMAIL" 2>/dev/null || true
    fi
}

alert() {
    local level=$1
    local message=$2

    log_alert "$level" "$message"

    case "$ALERT_METHOD" in
        slack)
            send_slack ":warning: [$level] $HOSTNAME: $message"
            ;;
        email)
            send_email "[$level] Disk Alert on $HOSTNAME" "$message"
            ;;
        all)
            send_slack ":warning: [$level] $HOSTNAME: $message"
            send_email "[$level] Disk Alert on $HOSTNAME" "$message"
            ;;
    esac
}

check_filesystem() {
    local mount=$1
    local usage=$2
    local avail=$3
    local total=$4

    if [ "$usage" -ge "$CRIT_THRESHOLD" ]; then
        echo "CRITICAL"
        alert "CRITICAL" "Disk $mount at ${usage}% (${avail} available of ${total})"
    elif [ "$usage" -ge "$WARN_THRESHOLD" ]; then
        echo "WARNING"
        alert "WARNING" "Disk $mount at ${usage}% (${avail} available of ${total})"
    else
        echo "OK"
    fi
}

show_top_directories() {
    local mount=$1
    echo "  Top 5 largest directories in $mount:"
    du -sh "${mount}"/*/ 2>/dev/null | sort -rh | head -5 | while read -r size dir; do
        echo "    $size  $dir"
    done
}

# ---- Main ----
echo "=== Disk Space Report ==="
echo "Host: $HOSTNAME"
echo "Date: $TIMESTAMP"
echo "Thresholds: Warning=${WARN_THRESHOLD}% Critical=${CRIT_THRESHOLD}%"
echo ""

EXIT_CODE=0
HAS_WARNING=false
HAS_CRITICAL=false

# Check each filesystem
while read -r filesystem total used avail usage mount; do
    usage=${usage%\%}

    # Skip pseudo-filesystems
    case "$filesystem" in
        tmpfs|devtmpfs|overlay|shm) continue ;;
    esac

    RESULT=$(check_filesystem "$mount" "$usage" "$avail" "$total")

    case "$RESULT" in
        CRITICAL)
            printf "[ CRIT ] %-20s %4s%% used  (%s available)\n" "$mount" "$usage" "$avail"
            show_top_directories "$mount"
            HAS_CRITICAL=true
            ;;
        WARNING)
            printf "[ WARN ] %-20s %4s%% used  (%s available)\n" "$mount" "$usage" "$avail"
            show_top_directories "$mount"
            HAS_WARNING=true
            ;;
        OK)
            printf "[  OK  ] %-20s %4s%% used  (%s available)\n" "$mount" "$usage" "$avail"
            ;;
    esac

done < <(df -h --output=source,size,used,avail,pcent,target | tail -n +2)

echo ""

# Inode check
echo "--- Inode Usage ---"
while read -r filesystem itotal iused iavail iusage mount; do
    iusage=${iusage%\%}
    case "$filesystem" in
        tmpfs|devtmpfs|overlay|shm) continue ;;
    esac

    if [ "$iusage" -ge "$CRIT_THRESHOLD" ] 2>/dev/null; then
        printf "[ CRIT ] %-20s %4s%% inodes used\n" "$mount" "$iusage"
        HAS_CRITICAL=true
    elif [ "$iusage" -ge "$WARN_THRESHOLD" ] 2>/dev/null; then
        printf "[ WARN ] %-20s %4s%% inodes used\n" "$mount" "$iusage"
        HAS_WARNING=true
    else
        printf "[  OK  ] %-20s %4s%% inodes used\n" "$mount" "$iusage"
    fi
done < <(df -i --output=source,itotal,iused,iavail,ipcent,target 2>/dev/null | tail -n +2)

echo ""

# Summary
if [ "$HAS_CRITICAL" = true ]; then
    echo "Status: CRITICAL — Immediate action required!"
    exit 2
elif [ "$HAS_WARNING" = true ]; then
    echo "Status: WARNING — Monitor closely"
    exit 1
else
    echo "Status: OK — All filesystems healthy"
    exit 0
fi
```

---

## Making Scripts Production-Ready

### Best Practices Checklist

```bash
#!/bin/bash
# PRODUCTION SCRIPT TEMPLATE

# 1. Strict mode
set -euo pipefail

# 2. Constants at the top
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_NAME="$(basename "$0")"
readonly LOG_FILE="/var/log/${SCRIPT_NAME}.log"

# 3. Cleanup trap (runs on exit, error, or interrupt)
cleanup() {
    local exit_code=$?
    # Remove temp files, release locks, etc.
    rm -f "/tmp/${SCRIPT_NAME}.lock" 2>/dev/null
    exit $exit_code
}
trap cleanup EXIT INT TERM

# 4. Lock file (prevent multiple instances)
LOCK_FILE="/tmp/${SCRIPT_NAME}.lock"
if [ -f "$LOCK_FILE" ]; then
    echo "ERROR: Script already running (lock: $LOCK_FILE)"
    exit 1
fi
echo $$ > "$LOCK_FILE"

# 5. Logging function
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$SCRIPT_NAME] $*" | tee -a "$LOG_FILE"
}

# 6. Root check (if needed)
if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: This script must be run as root"
    exit 1
fi

# 7. Dependency check
for CMD in curl jq tar; do
    if ! command -v "$CMD" > /dev/null 2>&1; then
        echo "ERROR: Required command '$CMD' not found"
        exit 1
    fi
done

# 8. Your script logic here
log "Starting..."

# 9. Duration tracking
log "Completed in ${SECONDS}s"
```

---

## Key Takeaways

1. **The backup script runs every night** — cron triggers it, it backs up directories and databases, rotates old backups, and logs everything. Data loss prevention is non-negotiable.

2. **The health check script is your monitoring foundation** — check disk, memory, CPU, services, and ports. Return exit codes that monitoring tools can act on (0=OK, 1=WARN, 2=CRIT).

3. **Log rotation prevents disk full emergencies** — rotate by size, compress old logs, delete expired ones. Every application that writes logs needs rotation.

4. **The deployment script follows a strict sequence** — validate, backup, deploy, restart, verify. If verification fails, rollback automatically. This prevents half-deployed broken states.

5. **The disk alert script catches problems before outages** — check both space and inodes. Show the largest directories when thresholds are exceeded.

6. **Lock files prevent overlapping runs** — if a script takes longer than its cron interval, a lock file prevents a second instance from starting.

7. **Trap handlers ensure cleanup** — `trap cleanup EXIT` guarantees that temp files and locks are removed even if the script crashes.

8. **Dependency checks prevent mysterious failures** — verify required commands exist before running complex logic.

9. **`set -euo pipefail` is non-negotiable** — exit on error, error on undefined variables, catch pipe failures.

10. **Log everything, return meaningful exit codes** — your scripts talk to cron, monitoring systems, and other scripts through exit codes and log files.
