# Lesson 40: Lab - Server Administration

## Topic
Hands-on lab combining security hardening, PostgreSQL setup, logrotate configuration, and monitoring into a complete server administration exercise.

---

## WHY THIS MATTERS

This is the final lab in this section. It brings together everything from Lessons 32 through 39 into a single, realistic exercise: setting up a production-ready Linux server from scratch.

In real DevOps work, you do not harden SSH in isolation, then configure databases separately, then set up logging another day. You do it all at once when provisioning a new server. This lab simulates that experience.

By the end, you will have a fully hardened, database-ready, monitored server with automated log management. This is the baseline configuration every production server needs before any application is deployed.

---

## Lab Overview

```mermaid
graph TD
    A[Lab: Server Administration] --> B[Part 1: Security Hardening]
    A --> C[Part 2: PostgreSQL Setup]
    A --> D[Part 3: Log Management]
    A --> E[Part 4: Monitoring Setup]

    B --> B1[SSH hardening]
    B --> B2[UFW firewall]
    B --> B3[fail2ban]
    B --> B4[Unattended upgrades]

    C --> C1[Install PostgreSQL]
    C --> C2[Create DB and users]
    C --> C3[Configure pg_hba.conf]
    C --> C4[Automated backups]

    D --> D1[Configure logrotate for apps]
    D --> D2[Set journal limits]
    D --> D3[Log analysis script]

    E --> E1[Health check script]
    E --> E2[Monitoring cron jobs]
    E --> E3[Baseline metrics]

    style A fill:#e74c3c,stroke:#c0392b,color:#fff
    style B fill:#3498db,stroke:#2980b9,color:#fff
    style C fill:#2ecc71,stroke:#27ae60,color:#fff
    style D fill:#f39c12,stroke:#e67e22,color:#fff
    style E fill:#9b59b6,stroke:#8e44ad,color:#fff
```

---

## Prerequisites

- A fresh Linux VPS (Ubuntu 22.04 or 24.04) or VM
- Root access or a user with sudo privileges
- SSH access from your local machine
- A domain name (optional, but recommended)

---

## Part 1: Security Hardening

### Step 1.1: System Update

```bash
# Update all packages
sudo apt update && sudo apt upgrade -y

# Install essential tools
sudo apt install -y \
    curl wget git vim nano \
    htop iotop \
    net-tools dnsutils \
    unzip zip \
    sysstat \
    ufw fail2ban \
    unattended-upgrades
```

### Step 1.2: Create a Non-Root User

```bash
# Create the devops user
sudo adduser devops

# Add to sudo group
sudo usermod -aG sudo devops

# Test sudo access
su - devops
sudo whoami    # Should output: root
exit
```

### Step 1.3: Set Up SSH Key Authentication

On your **local machine**:

```bash
# Generate SSH key (if you do not have one)
ssh-keygen -t ed25519 -C "your-email@example.com"

# Copy the key to the server
ssh-copy-id devops@your-server-ip

# Test key-based login
ssh devops@your-server-ip
```

### Step 1.4: Harden SSH Configuration

```bash
# Back up the original config
sudo cp /etc/ssh/sshd_config /etc/ssh/sshd_config.backup

# Edit SSH config
sudo nano /etc/ssh/sshd_config
```

Apply these settings:

```ini
Port 2222
PermitRootLogin no
PasswordAuthentication no
AllowUsers devops
MaxAuthTries 3
LoginGraceTime 30
X11Forwarding no
ClientAliveInterval 300
ClientAliveCountMax 2
```

```bash
# Test config
sudo sshd -t

# IMPORTANT: Open a NEW terminal and test before restarting
# ssh -p 2222 devops@your-server-ip

# Only after confirming the new connection works:
sudo systemctl restart sshd
```

### Step 1.5: Configure UFW Firewall

```bash
# Set defaults
sudo ufw default deny incoming
sudo ufw default allow outgoing

# Allow SSH on custom port
sudo ufw allow 2222/tcp comment "SSH"

# Allow HTTP and HTTPS
sudo ufw allow 80/tcp comment "HTTP"
sudo ufw allow 443/tcp comment "HTTPS"

# Allow PostgreSQL from localhost only (already default with deny incoming)
# If you need remote DB access:
# sudo ufw allow from 10.0.0.0/8 to any port 5432 comment "PostgreSQL"

# Enable firewall
sudo ufw enable

# Verify
sudo ufw status verbose
```

### Step 1.6: Configure fail2ban

```bash
# Create local config
sudo nano /etc/fail2ban/jail.local
```

```ini
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 3
banaction = ufw

[sshd]
enabled = true
port = 2222
logpath = /var/log/auth.log
maxretry = 3
bantime = 3600
```

```bash
# Start and enable
sudo systemctl enable fail2ban
sudo systemctl start fail2ban

# Verify
sudo fail2ban-client status
sudo fail2ban-client status sshd
```

### Step 1.7: Enable Unattended Upgrades

```bash
sudo dpkg-reconfigure -plow unattended-upgrades

# Test
sudo unattended-upgrades --dry-run
```

### Verification Checkpoint 1

```bash
echo "=== Security Hardening Verification ==="
echo ""
echo "SSH Config:"
sudo sshd -t && echo "  SSH config: VALID" || echo "  SSH config: INVALID"
echo "  SSH Port: $(grep '^Port' /etc/ssh/sshd_config)"
echo "  Root Login: $(grep '^PermitRootLogin' /etc/ssh/sshd_config)"
echo "  Password Auth: $(grep '^PasswordAuthentication' /etc/ssh/sshd_config)"
echo ""
echo "Firewall:"
sudo ufw status | head -5
echo ""
echo "fail2ban:"
sudo fail2ban-client status | head -5
echo ""
echo "Auto-updates:"
systemctl is-active unattended-upgrades && echo "  Unattended upgrades: ACTIVE" || echo "  Unattended upgrades: INACTIVE"
```

---

## Part 2: PostgreSQL Setup

### Step 2.1: Install PostgreSQL

```bash
# Install
sudo apt install postgresql postgresql-contrib -y

# Start and enable
sudo systemctl start postgresql
sudo systemctl enable postgresql

# Verify
sudo systemctl status postgresql
psql --version
```

### Step 2.2: Create Database and Users

```bash
# Switch to postgres user
sudo -u postgres psql
```

```sql
-- Create application user
CREATE USER appuser WITH PASSWORD 'app_secure_password_123';

-- Create read-only user for monitoring/reporting
CREATE USER readonly_user WITH PASSWORD 'readonly_password_456';

-- Create application database
CREATE DATABASE myapp OWNER appuser ENCODING 'UTF8';

-- Connect to the new database
\c myapp

-- Grant privileges to appuser
GRANT ALL PRIVILEGES ON SCHEMA public TO appuser;

-- Grant read-only access
GRANT CONNECT ON DATABASE myapp TO readonly_user;
GRANT USAGE ON SCHEMA public TO readonly_user;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO readonly_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO readonly_user;

-- Create sample tables
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE TABLE sessions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id),
    token VARCHAR(255) NOT NULL,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Insert sample data
INSERT INTO users (username, email) VALUES
    ('alice', 'alice@example.com'),
    ('bob', 'bob@example.com'),
    ('charlie', 'charlie@example.com'),
    ('diana', 'diana@example.com'),
    ('eve', 'eve@example.com');

-- Verify
SELECT * FROM users;

-- Exit psql
\q
```

### Step 2.3: Configure pg_hba.conf

```bash
sudo nano /etc/postgresql/16/main/pg_hba.conf
```

Add these rules (adjust the version number in the path if different):

```
# Local connections
local   all         postgres                    peer
local   myapp       appuser                     scram-sha-256
local   all         all                         scram-sha-256

# Localhost TCP connections
host    myapp       appuser     127.0.0.1/32    scram-sha-256
host    myapp       readonly_user 127.0.0.1/32  scram-sha-256

# Reject all other connections
host    all         all         0.0.0.0/0       reject
```

```bash
# Reload
sudo systemctl reload postgresql

# Test connections
psql -U appuser -d myapp -h 127.0.0.1 -c "SELECT current_user, current_database();"
# Enter password when prompted
```

### Step 2.4: Set Up Automated Database Backups

```bash
# Create backup directory
sudo mkdir -p /var/backups/postgresql
sudo chown postgres:postgres /var/backups/postgresql

# Create the backup script
sudo nano /usr/local/bin/pg-backup.sh
```

```bash
#!/bin/bash
# =============================================================================
# pg-backup.sh - Automated PostgreSQL Backup
# =============================================================================

set -euo pipefail

BACKUP_DIR="/var/backups/postgresql"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
RETENTION_DAYS=7
LOG_FILE="${BACKUP_DIR}/backup.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# Backup each database (except templates and postgres)
for DB in $(sudo -u postgres psql -t -c "SELECT datname FROM pg_database WHERE datistemplate = false AND datname != 'postgres';"); do
    DB=$(echo "$DB" | xargs)  # Trim whitespace
    if [ -z "$DB" ]; then continue; fi

    BACKUP_FILE="${BACKUP_DIR}/${DB}_${TIMESTAMP}.dump"
    log "Backing up database: $DB"

    sudo -u postgres pg_dump -F c "$DB" -f "$BACKUP_FILE" 2>> "$LOG_FILE"

    if [ $? -eq 0 ]; then
        SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
        log "  Success: $BACKUP_FILE ($SIZE)"
    else
        log "  ERROR: Failed to backup $DB"
    fi
done

# Also backup roles/globals
log "Backing up global objects (roles, tablespaces)..."
sudo -u postgres pg_dumpall --globals-only > "${BACKUP_DIR}/globals_${TIMESTAMP}.sql" 2>> "$LOG_FILE"
log "  Global backup complete"

# Cleanup old backups
log "Removing backups older than $RETENTION_DAYS days..."
find "$BACKUP_DIR" -name "*.dump" -mtime +"$RETENTION_DAYS" -delete
find "$BACKUP_DIR" -name "*.sql" -mtime +"$RETENTION_DAYS" -delete

REMAINING=$(find "$BACKUP_DIR" \( -name "*.dump" -o -name "*.sql" \) | wc -l)
log "Cleanup complete. $REMAINING backup files retained."
log "---"
```

```bash
# Make executable
sudo chmod +x /usr/local/bin/pg-backup.sh

# Test the backup
sudo /usr/local/bin/pg-backup.sh

# Verify
ls -la /var/backups/postgresql/

# Schedule daily at 2 AM
sudo crontab -e
```

Add:

```cron
# PostgreSQL backup - daily at 2 AM
0 2 * * * /usr/local/bin/pg-backup.sh >> /var/log/pg-backup-cron.log 2>&1
```

### Verification Checkpoint 2

```bash
echo "=== PostgreSQL Verification ==="
echo ""
echo "Service:"
systemctl is-active postgresql && echo "  PostgreSQL: RUNNING" || echo "  PostgreSQL: STOPPED"
echo ""
echo "Databases:"
sudo -u postgres psql -c "\l" | grep -E "myapp|Name"
echo ""
echo "Users:"
sudo -u postgres psql -c "\du" | grep -E "appuser|readonly|Role name"
echo ""
echo "Test connection:"
psql -U appuser -d myapp -h 127.0.0.1 -c "SELECT count(*) AS user_count FROM users;" 2>/dev/null || echo "  Connection test failed (enter password manually)"
echo ""
echo "Backups:"
ls -lh /var/backups/postgresql/*.dump 2>/dev/null || echo "  No backups found"
```

---

## Part 3: Log Management

### Step 3.1: Configure logrotate for Application Logs

```bash
# Create application log directory
sudo mkdir -p /var/log/myapp
sudo chown www-data:adm /var/log/myapp

# Create logrotate config for the application
sudo nano /etc/logrotate.d/myapp
```

```
/var/log/myapp/*.log {
    daily
    rotate 14
    compress
    delaycompress
    missingok
    notifempty
    create 0640 www-data adm
    sharedscripts
    dateext
    dateformat -%Y%m%d

    postrotate
        # Signal the application to reopen log files if needed
        # systemctl reload myapp > /dev/null 2>&1 || true
        true
    endscript
}
```

### Step 3.2: Configure logrotate for PostgreSQL

Check existing config and enhance:

```bash
# View existing PostgreSQL logrotate config
cat /etc/logrotate.d/postgresql-common

# Create a custom config if needed
sudo nano /etc/logrotate.d/postgresql-custom
```

```
/var/log/postgresql/*.log {
    weekly
    rotate 12
    compress
    delaycompress
    missingok
    notifempty
    create 0640 postgres adm
    sharedscripts

    postrotate
        /usr/lib/postgresql/16/bin/pg_ctl reload -D /var/lib/postgresql/16/main > /dev/null 2>&1 || true
    endscript
}
```

### Step 3.3: Set Journal Size Limits

```bash
sudo nano /etc/systemd/journald.conf
```

Add or uncomment:

```ini
[Journal]
SystemMaxUse=500M
SystemKeepFree=1G
MaxRetentionSec=1month
MaxFileSec=1week
```

```bash
# Restart journald
sudo systemctl restart systemd-journald

# Verify
journalctl --disk-usage
```

### Step 3.4: Create a Log Analysis Script

```bash
sudo nano /usr/local/bin/log-report.sh
```

```bash
#!/bin/bash
# =============================================================================
# log-report.sh - Daily Log Analysis Report
# =============================================================================

set -euo pipefail

echo "════════════════════════════════════════════════════════════"
echo "  Daily Log Report - $(date '+%Y-%m-%d %H:%M:%S')"
echo "  Server: $(hostname)"
echo "════════════════════════════════════════════════════════════"

# ─── Disk Usage by Logs ─────────────────────────────────────────────────────
echo ""
echo "── Log Disk Usage ──────────────────────────────────────────"
echo "  /var/log total:     $(sudo du -sh /var/log 2>/dev/null | awk '{print $1}')"
echo "  Journal:            $(journalctl --disk-usage 2>/dev/null | awk '{print $NF}')"
echo ""

echo "  Top 5 largest log files:"
sudo find /var/log -type f -name "*.log" -exec du -sh {} \; 2>/dev/null | \
    sort -rh | head -5 | while read size file; do
    echo "    $size  $file"
done

# ─── SSH Activity ────────────────────────────────────────────────────────────
echo ""
echo "── SSH Activity (Last 24h) ─────────────────────────────────"
FAILED_SSH=$(sudo grep "Failed password" /var/log/auth.log 2>/dev/null | \
    grep "$(date -d 'yesterday' '+%b %e' 2>/dev/null || date -v-1d '+%b %e' 2>/dev/null)" | wc -l || echo "0")
SUCCESS_SSH=$(sudo grep "Accepted" /var/log/auth.log 2>/dev/null | \
    grep "$(date -d 'yesterday' '+%b %e' 2>/dev/null || date -v-1d '+%b %e' 2>/dev/null)" | wc -l || echo "0")
echo "  Failed login attempts: $FAILED_SSH"
echo "  Successful logins:     $SUCCESS_SSH"

echo ""
echo "  Top 5 offending IPs (all time):"
sudo grep "Failed password" /var/log/auth.log 2>/dev/null | \
    awk '{print $(NF-3)}' | sort | uniq -c | sort -rn | head -5 | \
    while read count ip; do
    echo "    $count attempts from $ip"
done

# ─── fail2ban Status ─────────────────────────────────────────────────────────
echo ""
echo "── fail2ban Status ─────────────────────────────────────────"
if systemctl is-active --quiet fail2ban; then
    BANNED=$(sudo fail2ban-client status sshd 2>/dev/null | grep "Currently banned" | awk '{print $NF}')
    TOTAL_BANNED=$(sudo fail2ban-client status sshd 2>/dev/null | grep "Total banned" | awk '{print $NF}')
    echo "  Currently banned: $BANNED"
    echo "  Total banned:     $TOTAL_BANNED"
else
    echo "  fail2ban is not running!"
fi

# ─── PostgreSQL ──────────────────────────────────────────────────────────────
echo ""
echo "── PostgreSQL Status ───────────────────────────────────────"
if systemctl is-active --quiet postgresql; then
    echo "  Status: RUNNING"
    CONNECTIONS=$(sudo -u postgres psql -t -c "SELECT count(*) FROM pg_stat_activity;" 2>/dev/null | xargs)
    echo "  Active connections: $CONNECTIONS"

    echo "  Database sizes:"
    sudo -u postgres psql -t -c "SELECT datname, pg_size_pretty(pg_database_size(datname)) FROM pg_database WHERE datistemplate = false ORDER BY pg_database_size(datname) DESC;" 2>/dev/null | \
    while read line; do
        [ -n "$line" ] && echo "    $line"
    done

    LAST_BACKUP=$(ls -1t /var/backups/postgresql/*.dump 2>/dev/null | head -1)
    if [ -n "$LAST_BACKUP" ]; then
        echo "  Last backup: $(basename "$LAST_BACKUP") ($(du -h "$LAST_BACKUP" | cut -f1))"
    else
        echo "  Last backup: NONE FOUND - WARNING!"
    fi
else
    echo "  PostgreSQL is NOT running!"
fi

# ─── System Resources ───────────────────────────────────────────────────────
echo ""
echo "── System Resources ────────────────────────────────────────"
echo "  Uptime:    $(uptime -p 2>/dev/null || uptime)"
echo "  Load:      $(cat /proc/loadavg 2>/dev/null | awk '{print $1, $2, $3}' || uptime | awk -F'load average:' '{print $2}')"
echo "  Memory:    $(free -h | awk '/^Mem:/ {printf "%s used / %s total (%s available)", $3, $2, $7}')"
echo "  Swap:      $(free -h | awk '/^Swap:/ {printf "%s used / %s total", $3, $2}')"
echo "  Disk /:    $(df -h / | awk 'NR==2 {printf "%s used / %s total (%s)", $3, $2, $5}')"

echo ""
echo "════════════════════════════════════════════════════════════"
echo "  Report generated at $(date '+%Y-%m-%d %H:%M:%S')"
echo "════════════════════════════════════════════════════════════"
```

```bash
# Make executable
sudo chmod +x /usr/local/bin/log-report.sh

# Test
sudo /usr/local/bin/log-report.sh
```

### Test logrotate

```bash
# Create a sample log file
sudo bash -c 'for i in $(seq 1 10000); do echo "[$(date)] Log entry $i" >> /var/log/myapp/app.log; done'

# Check size
ls -lh /var/log/myapp/

# Dry run
sudo logrotate -d /etc/logrotate.d/myapp

# Force rotation
sudo logrotate -f /etc/logrotate.d/myapp

# Verify rotation happened
ls -lh /var/log/myapp/
```

### Verification Checkpoint 3

```bash
echo "=== Log Management Verification ==="
echo ""
echo "logrotate configs:"
ls /etc/logrotate.d/myapp /etc/logrotate.d/postgresql* 2>/dev/null
echo ""
echo "Journal limits:"
journalctl --disk-usage
echo ""
echo "Log report script:"
ls -la /usr/local/bin/log-report.sh
```

---

## Part 4: Monitoring Setup

### Step 4.1: Create a Comprehensive Health Check Script

```bash
sudo nano /usr/local/bin/server-health.sh
```

```bash
#!/bin/bash
# =============================================================================
# server-health.sh - Comprehensive Server Health Check
# =============================================================================

set -euo pipefail

# Configuration
DISK_THRESHOLD=80
MEMORY_THRESHOLD=80
LOAD_THRESHOLD=4        # Adjust to your core count
ALERT_FILE="/tmp/server-alerts.txt"
REPORT_DIR="/var/log/health-reports"

mkdir -p "$REPORT_DIR"
> "$ALERT_FILE"

ALERTS=0
CHECKS=0
PASSED=0
REPORT_FILE="${REPORT_DIR}/health-$(date +%Y%m%d_%H%M%S).txt"

check() {
    ((CHECKS++))
    if [ "$1" = "pass" ]; then
        ((PASSED++))
        echo "[  OK ] $2" | tee -a "$REPORT_FILE"
    else
        ((ALERTS++))
        echo "[ALERT] $2" | tee -a "$REPORT_FILE"
        echo "$2" >> "$ALERT_FILE"
    fi
}

echo "Server Health Check - $(date)" | tee "$REPORT_FILE"
echo "==========================================" | tee -a "$REPORT_FILE"

# ─── Check 1: Load Average ──────────────────────────────────────────────────
CORES=$(nproc 2>/dev/null || echo 1)
LOAD=$(cat /proc/loadavg 2>/dev/null | awk '{print $1}' || echo "0")
LOAD_INT=$(echo "$LOAD" | awk '{printf "%d", $1}')

if [ "$LOAD_INT" -gt "$LOAD_THRESHOLD" ]; then
    check "fail" "Load average is $LOAD (threshold: $LOAD_THRESHOLD, cores: $CORES)"
else
    check "pass" "Load average: $LOAD (threshold: $LOAD_THRESHOLD, cores: $CORES)"
fi

# ─── Check 2: Memory ────────────────────────────────────────────────────────
MEM_TOTAL=$(free -m | awk '/^Mem:/ {print $2}')
MEM_AVAILABLE=$(free -m | awk '/^Mem:/ {print $7}')
MEM_USED_PCT=$(( (MEM_TOTAL - MEM_AVAILABLE) * 100 / MEM_TOTAL ))

if [ "$MEM_USED_PCT" -gt "$MEMORY_THRESHOLD" ]; then
    check "fail" "Memory usage: ${MEM_USED_PCT}% (threshold: ${MEMORY_THRESHOLD}%)"
else
    check "pass" "Memory usage: ${MEM_USED_PCT}% (available: ${MEM_AVAILABLE}MB)"
fi

# ─── Check 3: Disk Space ────────────────────────────────────────────────────
while read -r line; do
    usage=$(echo "$line" | awk '{print $5}' | tr -d '%')
    mount=$(echo "$line" | awk '{print $6}')
    if [ "$usage" -gt "$DISK_THRESHOLD" ]; then
        check "fail" "Disk $mount at ${usage}% (threshold: ${DISK_THRESHOLD}%)"
    else
        check "pass" "Disk $mount: ${usage}% used"
    fi
done < <(df -h | grep '^/')

# ─── Check 4: Services ──────────────────────────────────────────────────────
for service in sshd postgresql nginx fail2ban; do
    if systemctl is-active --quiet "$service" 2>/dev/null; then
        check "pass" "Service $service: running"
    else
        check "fail" "Service $service: NOT running"
    fi
done

# ─── Check 5: PostgreSQL Connectivity ────────────────────────────────────────
if sudo -u postgres psql -c "SELECT 1;" > /dev/null 2>&1; then
    check "pass" "PostgreSQL: accepting connections"
else
    check "fail" "PostgreSQL: NOT accepting connections"
fi

# ─── Check 6: Swap Usage ────────────────────────────────────────────────────
SWAP_TOTAL=$(free -m | awk '/^Swap:/ {print $2}')
SWAP_USED=$(free -m | awk '/^Swap:/ {print $3}')
if [ "$SWAP_TOTAL" -gt 0 ]; then
    SWAP_PCT=$((SWAP_USED * 100 / SWAP_TOTAL))
    if [ "$SWAP_PCT" -gt 50 ]; then
        check "fail" "Swap usage: ${SWAP_PCT}% (${SWAP_USED}MB / ${SWAP_TOTAL}MB)"
    else
        check "pass" "Swap usage: ${SWAP_PCT}% (${SWAP_USED}MB / ${SWAP_TOTAL}MB)"
    fi
fi

# ─── Check 7: Database Backup ───────────────────────────────────────────────
LATEST_BACKUP=$(find /var/backups/postgresql -name "*.dump" -mtime -1 2>/dev/null | head -1)
if [ -n "$LATEST_BACKUP" ]; then
    check "pass" "Database backup: found from last 24h"
else
    check "fail" "Database backup: no recent backup found!"
fi

# ─── Check 8: fail2ban ──────────────────────────────────────────────────────
if systemctl is-active --quiet fail2ban; then
    BANNED=$(sudo fail2ban-client status sshd 2>/dev/null | grep "Currently banned" | awk '{print $NF}' || echo "0")
    check "pass" "fail2ban: active, $BANNED IPs currently banned"
fi

# ─── Summary ─────────────────────────────────────────────────────────────────
echo "" | tee -a "$REPORT_FILE"
echo "==========================================" | tee -a "$REPORT_FILE"
echo "Total checks: $CHECKS | Passed: $PASSED | Alerts: $ALERTS" | tee -a "$REPORT_FILE"

if [ "$ALERTS" -gt 0 ]; then
    echo "STATUS: ALERTS FOUND - Review $ALERT_FILE" | tee -a "$REPORT_FILE"
    exit 1
else
    echo "STATUS: ALL CHECKS PASSED" | tee -a "$REPORT_FILE"
    exit 0
fi
```

```bash
sudo chmod +x /usr/local/bin/server-health.sh
```

### Step 4.2: Record Baseline Metrics

```bash
# Create a baseline metrics script
sudo nano /usr/local/bin/record-baseline.sh
```

```bash
#!/bin/bash
# Record current system metrics as a baseline

BASELINE_DIR="/var/log/baseline"
mkdir -p "$BASELINE_DIR"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
FILE="${BASELINE_DIR}/baseline_${TIMESTAMP}.txt"

echo "=== Baseline Metrics: $(date) ===" > "$FILE"
echo "" >> "$FILE"

echo "--- uptime ---" >> "$FILE"
uptime >> "$FILE"
echo "" >> "$FILE"

echo "--- free -h ---" >> "$FILE"
free -h >> "$FILE"
echo "" >> "$FILE"

echo "--- df -h ---" >> "$FILE"
df -h >> "$FILE"
echo "" >> "$FILE"

echo "--- vmstat ---" >> "$FILE"
vmstat 1 5 >> "$FILE"
echo "" >> "$FILE"

echo "--- iostat ---" >> "$FILE"
iostat -x 1 3 >> "$FILE" 2>/dev/null
echo "" >> "$FILE"

echo "--- top processes (CPU) ---" >> "$FILE"
ps aux --sort=-%cpu | head -15 >> "$FILE"
echo "" >> "$FILE"

echo "--- top processes (Memory) ---" >> "$FILE"
ps aux --sort=-%mem | head -15 >> "$FILE"
echo "" >> "$FILE"

echo "--- ss connections ---" >> "$FILE"
ss -s >> "$FILE"
echo "" >> "$FILE"

echo "--- PostgreSQL stats ---" >> "$FILE"
sudo -u postgres psql -c "SELECT datname, numbackends, xact_commit, xact_rollback, blks_read, blks_hit FROM pg_stat_database WHERE datname NOT LIKE 'template%';" >> "$FILE" 2>/dev/null
echo "" >> "$FILE"

echo "Baseline saved to: $FILE"
```

```bash
sudo chmod +x /usr/local/bin/record-baseline.sh

# Record initial baseline
sudo /usr/local/bin/record-baseline.sh
```

### Step 4.3: Schedule Monitoring Cron Jobs

```bash
sudo crontab -e
```

Add these entries:

```cron
# =============================================================================
# Server Administration - Automated Tasks
# =============================================================================

# Health check every 15 minutes
*/15 * * * * /usr/local/bin/server-health.sh >> /var/log/health-check.log 2>&1

# Daily log report at 7 AM
0 7 * * * /usr/local/bin/log-report.sh >> /var/log/daily-report.log 2>&1

# PostgreSQL backup at 2 AM
0 2 * * * /usr/local/bin/pg-backup.sh >> /var/log/pg-backup-cron.log 2>&1

# Record baseline metrics at 6 AM and 6 PM
0 6,18 * * * /usr/local/bin/record-baseline.sh >> /var/log/baseline.log 2>&1

# Clean old health reports (keep 7 days)
0 3 * * * find /var/log/health-reports -name "*.txt" -mtime +7 -delete

# Clean old baselines (keep 30 days)
0 3 * * 0 find /var/log/baseline -name "*.txt" -mtime +30 -delete
# =============================================================================
```

### Step 4.4: Run Everything and Verify

```bash
# Run health check
sudo /usr/local/bin/server-health.sh

# Run log report
sudo /usr/local/bin/log-report.sh

# Run database backup
sudo /usr/local/bin/pg-backup.sh

# Record baseline
sudo /usr/local/bin/record-baseline.sh

# Verify cron jobs are scheduled
sudo crontab -l
```

---

## Final Verification

### Complete Server Audit

```bash
#!/bin/bash
echo "╔══════════════════════════════════════════════════════════╗"
echo "║           Server Administration - Final Audit           ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo ""

echo "1. SECURITY"
echo "   SSH Port:           $(grep '^Port' /etc/ssh/sshd_config 2>/dev/null || echo 'default (22)')"
echo "   Root Login:         $(grep '^PermitRootLogin' /etc/ssh/sshd_config 2>/dev/null || echo 'not set')"
echo "   Password Auth:      $(grep '^PasswordAuthentication' /etc/ssh/sshd_config 2>/dev/null || echo 'not set')"
echo "   Firewall:           $(sudo ufw status 2>/dev/null | head -1)"
echo "   fail2ban:           $(systemctl is-active fail2ban 2>/dev/null)"
echo "   Auto-updates:       $(systemctl is-active unattended-upgrades 2>/dev/null)"
echo ""

echo "2. DATABASE"
echo "   PostgreSQL:         $(systemctl is-active postgresql 2>/dev/null)"
echo "   Databases:          $(sudo -u postgres psql -t -c "SELECT count(*) FROM pg_database WHERE datistemplate = false;" 2>/dev/null | xargs)"
echo "   Latest backup:      $(ls -1t /var/backups/postgresql/*.dump 2>/dev/null | head -1 | xargs basename 2>/dev/null || echo 'none')"
echo ""

echo "3. LOG MANAGEMENT"
echo "   App logrotate:      $(test -f /etc/logrotate.d/myapp && echo 'configured' || echo 'missing')"
echo "   Journal size:       $(journalctl --disk-usage 2>/dev/null | awk '{print $NF}')"
echo "   /var/log size:      $(sudo du -sh /var/log 2>/dev/null | awk '{print $1}')"
echo ""

echo "4. MONITORING"
echo "   Health check:       $(test -f /usr/local/bin/server-health.sh && echo 'installed' || echo 'missing')"
echo "   Log report:         $(test -f /usr/local/bin/log-report.sh && echo 'installed' || echo 'missing')"
echo "   Baseline recorder:  $(test -f /usr/local/bin/record-baseline.sh && echo 'installed' || echo 'missing')"
echo "   Cron jobs:          $(sudo crontab -l 2>/dev/null | grep -v '^#' | grep -v '^$' | wc -l) scheduled"
echo ""

echo "5. SYSTEM RESOURCES"
echo "   Uptime:             $(uptime -p 2>/dev/null || uptime)"
echo "   Load:               $(cat /proc/loadavg 2>/dev/null | awk '{print $1, $2, $3}' || uptime | awk -F'load average:' '{print $2}')"
echo "   Memory:             $(free -h | awk '/^Mem:/ {print $3 " / " $2}')"
echo "   Disk /:             $(df -h / | awk 'NR==2 {print $3 " / " $2 " (" $5 ")"}')"
echo ""
echo "═══════════════════════════════════════════════════════════"
```

---

## Lab Checklist

Use this checklist to verify you have completed all tasks:

### Security
- [ ] Non-root user created with sudo access
- [ ] SSH key authentication configured
- [ ] Root SSH login disabled
- [ ] SSH port changed from 22
- [ ] Password authentication disabled
- [ ] UFW firewall enabled with correct rules
- [ ] fail2ban installed and monitoring SSH
- [ ] Unattended upgrades enabled

### PostgreSQL
- [ ] PostgreSQL installed and running
- [ ] Application database created
- [ ] Application user with proper privileges
- [ ] Read-only user for reporting
- [ ] pg_hba.conf configured with restrictive rules
- [ ] Automated backup script installed
- [ ] Backup cron job scheduled
- [ ] Backup tested (manual run successful)

### Log Management
- [ ] Application logrotate configured
- [ ] PostgreSQL logrotate verified
- [ ] Journal size limits set
- [ ] Log analysis/report script installed
- [ ] logrotate tested (dry run + forced)

### Monitoring
- [ ] Health check script installed
- [ ] Baseline metrics recorder installed
- [ ] All cron jobs scheduled
- [ ] Health check runs successfully
- [ ] Log report runs successfully
- [ ] Old report cleanup scheduled

---

## Key Takeaways

1. **Server provisioning is a repeatable process.** The steps in this lab should be performed on every new server. Consider automating them into a single setup script.

2. **Security first, always.** Before installing any application, harden SSH, enable the firewall, install fail2ban, and set up auto-updates. A compromised server cannot serve anyone.

3. **Least privilege for database users.** Your application should not connect as a superuser. Create specific users with only the privileges they need.

4. **Backups are non-negotiable.** A database without backups is a database waiting to be lost. Automate backups, schedule them with cron, and periodically test restores.

5. **Log management prevents disk disasters.** Configure logrotate for every application, set journal limits, and monitor disk usage. An unrotated log file can fill a disk in days.

6. **Monitoring is not optional.** A server without monitoring is a server where problems go unnoticed until users complain. Automated health checks catch issues before they become outages.

7. **Record baselines for comparison.** You cannot know if something is abnormal unless you know what normal looks like. Record metrics when the server is healthy.

8. **Cron is your automation engine.** Backups, health checks, log cleanup, and reporting all run on schedule without human intervention. Set it up once, verify it works, and let it run.

9. **Document your configuration.** When you change SSH ports, firewall rules, or database access, document it. The next person to manage this server (which may be future you) needs to know.

10. **Test everything.** Test SSH before closing your session. Test backups by restoring. Test health checks by stopping a service. Test logrotate with dry runs. Untested automation is unreliable automation.
