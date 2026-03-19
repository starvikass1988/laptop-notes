# Lesson 50: Capstone Part 3 — Monitoring and Hardening

## Topic
Completing the production setup with automated backups, log rotation, health check monitoring, UFW audit, security hardening, and a comprehensive production readiness checklist.

---

## WHY THIS MATTERS

Your application is deployed and your CI/CD pipeline is working. But deployed is not the same as production-ready. A production system must be:

- **Resilient**: it recovers from failures automatically
- **Observable**: you know what is happening at all times
- **Secure**: every attack surface is minimized
- **Maintainable**: logs do not fill disks, backups exist and work, updates are applied

This final capstone lesson takes your deployed application and hardens it into a system you can confidently hand over to a team and sleep soundly at night knowing it will be fine.

This is the difference between "it works" and "it is production-ready."

---

## Production Readiness Mindmap

```mermaid
mindmap
  root((Production Ready))
    Backups
      Database dumps
      File backups
      Offsite storage
      Restore testing
      Rotation policy
    Monitoring
      Health checks
      Uptime monitoring
      Resource alerts
      Log aggregation
      Error tracking
    Security
      UFW audit
      SSH hardening
      SSL verification
      Security headers
      Dependency audit
      Fail2ban
    Maintenance
      Log rotation
      Disk monitoring
      Package updates
      Certificate renewal
      PM2 log management
    Documentation
      Runbooks
      Architecture diagrams
      Secret locations
      Contact information
      Incident procedures
```

---

## Step 1: Automated Backups

### 1.1 Create Backup Script

```bash
sudo nano /usr/local/bin/fullstack-backup.sh
```

```bash
#!/bin/bash
set -euo pipefail

# ============================================
# Configuration
# ============================================
BACKUP_DIR="/backups"
DATE=$(date +%Y%m%d-%H%M%S)
APP_DIR="/var/www/fullstack-app"
FRONTEND_DIR="/var/www/frontend"
DB_NAME="fullstackapp"
DB_USER="appuser"
RETENTION_DAILY=7
RETENTION_WEEKLY=28
LOG_FILE="/var/log/fullstack-backup.log"

# ============================================
# Logging
# ============================================
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

log "========================================="
log "BACKUP STARTED"
log "========================================="

# ============================================
# Create directories
# ============================================
mkdir -p "$BACKUP_DIR"/{daily,weekly,db}

# ============================================
# Database Backup
# ============================================
log "Backing up PostgreSQL database..."
PGPASSWORD=$(grep DATABASE_URL /etc/fullstack-app/env | sed 's/.*:\/\/[^:]*:\([^@]*\)@.*/\1/') \
    pg_dump -U "$DB_USER" -h localhost -Fc "$DB_NAME" \
    > "$BACKUP_DIR/db/${DB_NAME}-${DATE}.dump"
DB_SIZE=$(du -sh "$BACKUP_DIR/db/${DB_NAME}-${DATE}.dump" | cut -f1)
log "Database backup complete: ${DB_SIZE}"

# ============================================
# Application Backup
# ============================================
log "Backing up application files..."
tar -czf "$BACKUP_DIR/daily/app-${DATE}.tar.gz" \
    --exclude='node_modules' \
    --exclude='.git' \
    --exclude='*.log' \
    "$APP_DIR"
APP_SIZE=$(du -sh "$BACKUP_DIR/daily/app-${DATE}.tar.gz" | cut -f1)
log "Application backup complete: ${APP_SIZE}"

# ============================================
# Frontend Backup
# ============================================
log "Backing up frontend files..."
tar -czf "$BACKUP_DIR/daily/frontend-${DATE}.tar.gz" "$FRONTEND_DIR"
log "Frontend backup complete"

# ============================================
# Nginx Config Backup
# ============================================
log "Backing up Nginx configuration..."
tar -czf "$BACKUP_DIR/daily/nginx-${DATE}.tar.gz" /etc/nginx/
log "Nginx backup complete"

# ============================================
# Environment File Backup
# ============================================
log "Backing up environment files..."
sudo tar -czf "$BACKUP_DIR/daily/env-${DATE}.tar.gz" /etc/fullstack-app/
log "Environment backup complete"

# ============================================
# Weekly backup (on Sundays)
# ============================================
if [ "$(date +%u)" = "7" ]; then
    log "Creating weekly backup..."
    cp "$BACKUP_DIR/daily/app-${DATE}.tar.gz" "$BACKUP_DIR/weekly/"
    cp "$BACKUP_DIR/db/${DB_NAME}-${DATE}.dump" "$BACKUP_DIR/weekly/"
    log "Weekly backup created"
fi

# ============================================
# Rotation
# ============================================
log "Rotating old backups..."
find "$BACKUP_DIR/daily" -type f -mtime +$RETENTION_DAILY -delete
find "$BACKUP_DIR/db" -type f -mtime +$RETENTION_DAILY -delete
find "$BACKUP_DIR/weekly" -type f -mtime +$RETENTION_WEEKLY -delete
log "Rotation complete"

# ============================================
# Summary
# ============================================
TOTAL_SIZE=$(du -sh "$BACKUP_DIR" | cut -f1)
log "Total backup storage: $TOTAL_SIZE"
log "========================================="
log "BACKUP COMPLETED SUCCESSFULLY"
log "========================================="
```

```bash
sudo chmod +x /usr/local/bin/fullstack-backup.sh
```

### 1.2 Schedule with Cron

```bash
sudo crontab -e
```

```
# Daily backup at 2:00 AM
0 2 * * * /usr/local/bin/fullstack-backup.sh >> /var/log/fullstack-backup.log 2>&1

# Monthly restore test on the 1st at 4:00 AM
0 4 1 * * /usr/local/bin/restore-test.sh >> /var/log/restore-test.log 2>&1
```

### 1.3 Restore Test Script

```bash
sudo nano /usr/local/bin/restore-test.sh
```

```bash
#!/bin/bash
set -euo pipefail

LOG="/var/log/restore-test.log"
log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG"; }

log "Starting monthly restore test..."

# Find latest backup
LATEST_DB=$(ls -t /backups/db/*.dump 2>/dev/null | head -1)
LATEST_APP=$(ls -t /backups/daily/app-*.tar.gz 2>/dev/null | head -1)

if [ -z "$LATEST_DB" ] || [ -z "$LATEST_APP" ]; then
    log "ERROR: No backups found!"
    exit 1
fi

# Test database restore
log "Testing database restore: $LATEST_DB"
sudo -u postgres createdb restore_test 2>/dev/null || true
sudo -u postgres pg_restore -d restore_test "$LATEST_DB" 2>> "$LOG"
TABLE_COUNT=$(sudo -u postgres psql -t -d restore_test -c "SELECT count(*) FROM information_schema.tables WHERE table_schema='public';")
sudo -u postgres dropdb restore_test

# Test file restore
log "Testing file restore: $LATEST_APP"
mkdir -p /tmp/restore-test
tar -xzf "$LATEST_APP" -C /tmp/restore-test/ 2>> "$LOG"
FILE_COUNT=$(find /tmp/restore-test -type f | wc -l)
rm -rf /tmp/restore-test

log "Restore test PASSED: $TABLE_COUNT tables, $FILE_COUNT files"
```

```bash
sudo chmod +x /usr/local/bin/restore-test.sh
```

---

## Step 2: Log Rotation

### 2.1 Configure logrotate for Application Logs

```bash
sudo nano /etc/logrotate.d/fullstack-app
```

```
/var/log/pm2/*.log {
    daily
    missingok
    rotate 14
    compress
    delaycompress
    notifempty
    create 0640 deploy deploy
    sharedscripts
    postrotate
        pm2 reloadLogs
    endscript
}

/var/log/fullstack-backup.log {
    weekly
    missingok
    rotate 8
    compress
    delaycompress
    notifempty
    create 0640 root root
}

/var/log/restore-test.log {
    monthly
    missingok
    rotate 12
    compress
    notifempty
    create 0640 root root
}
```

### 2.2 PM2 Built-in Log Management

```bash
# Install PM2 log rotation module
pm2 install pm2-logrotate

# Configure
pm2 set pm2-logrotate:max_size 10M
pm2 set pm2-logrotate:retain 7
pm2 set pm2-logrotate:compress true
pm2 set pm2-logrotate:dateFormat YYYY-MM-DD_HH-mm-ss
pm2 set pm2-logrotate:workerInterval 30
pm2 set pm2-logrotate:rotateInterval '0 0 * * *'

# Verify settings
pm2 conf pm2-logrotate
```

### 2.3 Verify logrotate Configuration

```bash
# Test without actually rotating
sudo logrotate --debug /etc/logrotate.d/fullstack-app

# Force rotation (for testing)
sudo logrotate --force /etc/logrotate.d/fullstack-app
```

---

## Step 3: Health Check Monitoring

### 3.1 Local Health Check Script

```bash
sudo nano /usr/local/bin/health-check.sh
```

```bash
#!/bin/bash
set -euo pipefail

# Configuration
APP_URL="http://localhost:3000/api/health"
APP_NAME="fullstack-api"
LOG="/var/log/health-check.log"
MAX_RETRIES=3
RETRY_DELAY=5

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG"
}

check_health() {
    local status
    status=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "$APP_URL" 2>/dev/null || echo "000")
    echo "$status"
}

# Check health with retries
for i in $(seq 1 $MAX_RETRIES); do
    STATUS=$(check_health)

    if [ "$STATUS" = "200" ]; then
        # Healthy — log only every hour to avoid noise
        MINUTE=$(date +%M)
        if [ "$MINUTE" = "00" ]; then
            log "OK: $APP_NAME is healthy (HTTP $STATUS)"
        fi
        exit 0
    fi

    log "WARNING: $APP_NAME health check failed (HTTP $STATUS), attempt $i/$MAX_RETRIES"

    if [ "$i" -lt "$MAX_RETRIES" ]; then
        sleep $RETRY_DELAY
    fi
done

# All retries failed — take action
log "CRITICAL: $APP_NAME is DOWN after $MAX_RETRIES attempts!"

# Try to restart
log "Attempting restart..."
pm2 reload "$APP_NAME"
sleep 10

# Check again
FINAL_STATUS=$(check_health)
if [ "$FINAL_STATUS" = "200" ]; then
    log "RECOVERED: $APP_NAME restarted successfully"
else
    log "STILL DOWN: $APP_NAME failed to recover (HTTP $FINAL_STATUS)"
    # Send alert (uncomment and configure)
    # curl -X POST -H 'Content-type: application/json' \
    #   --data '{"text":"ALERT: fullstack-api is DOWN on production!"}' \
    #   "$SLACK_WEBHOOK_URL"
fi
```

```bash
sudo chmod +x /usr/local/bin/health-check.sh
```

### 3.2 Schedule Health Checks

```bash
sudo crontab -e
```

```
# Health check every 5 minutes
*/5 * * * * /usr/local/bin/health-check.sh
```

### 3.3 External Uptime Monitoring

In addition to local health checks, use an external service:

| Service | Free Tier | Check Interval |
|---------|-----------|----------------|
| UptimeRobot | 50 monitors | 5 minutes |
| Better Uptime | 10 monitors | 3 minutes |
| Cronitor | 5 monitors | 1 minute |
| Healthchecks.io | 20 monitors | Cron-based |

Set up an external monitor for `https://app.example.com/api/health` that alerts you via email or Slack when the endpoint is unreachable.

---

## Step 4: Resource Monitoring

### 4.1 Disk Space Monitor

```bash
sudo nano /usr/local/bin/disk-check.sh
```

```bash
#!/bin/bash
THRESHOLD=85
LOG="/var/log/disk-check.log"

USAGE=$(df / | tail -1 | awk '{print $5}' | sed 's/%//')

if [ "$USAGE" -gt "$THRESHOLD" ]; then
    echo "[$(date)] WARNING: Disk usage at ${USAGE}% (threshold: ${THRESHOLD}%)" >> "$LOG"

    # Show what is using space
    echo "Top space consumers:" >> "$LOG"
    du -sh /var/log/* 2>/dev/null | sort -rh | head -5 >> "$LOG"
    du -sh /backups/* 2>/dev/null | sort -rh | head -5 >> "$LOG"

    # Auto-cleanup old logs
    find /var/log -name "*.gz" -mtime +30 -delete
    docker system prune -f 2>/dev/null || true
fi
```

```bash
sudo chmod +x /usr/local/bin/disk-check.sh
```

### 4.2 Add to Cron

```
# Disk check every hour
0 * * * * /usr/local/bin/disk-check.sh
```

### 4.3 Quick Status Dashboard Script

```bash
sudo nano /usr/local/bin/server-status.sh
```

```bash
#!/bin/bash
echo "============================================"
echo "  SERVER STATUS — $(hostname)"
echo "  $(date '+%Y-%m-%d %H:%M:%S %Z')"
echo "============================================"

echo ""
echo "--- SERVICES ---"
echo "Nginx:      $(systemctl is-active nginx)"
echo "PostgreSQL: $(systemctl is-active postgresql)"
echo "PM2 Apps:"
pm2 jlist 2>/dev/null | jq -r '.[] | "  \(.name): \(.pm2_env.status) (restarts: \(.pm2_env.restart_time), uptime: \(.pm2_env.pm_uptime // 0 | . / 1000 | floor)s)"' 2>/dev/null || echo "  (pm2 not running)"

echo ""
echo "--- RESOURCES ---"
echo "CPU Load:  $(cat /proc/loadavg | awk '{print $1, $2, $3}')"
echo "Memory:    $(free -h | awk '/^Mem:/ {printf "%s used / %s total (%s free)", $3, $2, $4}')"
echo "Disk:      $(df -h / | awk 'NR==2 {printf "%s used / %s total (%s available, %s)", $3, $2, $4, $5}')"
echo "Swap:      $(free -h | awk '/^Swap:/ {printf "%s used / %s total", $3, $2}')"

echo ""
echo "--- NETWORK ---"
echo "Ports Listening:"
sudo ss -tlnp | grep -E ':(22|80|443|3000|5432)\s' | awk '{print "  " $4 " -> " $6}'

echo ""
echo "--- HEALTH CHECK ---"
HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" --max-time 5 http://localhost:3000/api/health 2>/dev/null || echo "000")
if [ "$HTTP_STATUS" = "200" ]; then
    echo "API Health: OK (HTTP $HTTP_STATUS)"
else
    echo "API Health: FAILED (HTTP $HTTP_STATUS)"
fi

echo ""
echo "--- BACKUPS ---"
LATEST_BACKUP=$(ls -t /backups/db/*.dump 2>/dev/null | head -1)
if [ -n "$LATEST_BACKUP" ]; then
    BACKUP_AGE=$(( ($(date +%s) - $(stat -c %Y "$LATEST_BACKUP" 2>/dev/null || echo 0)) / 3600 ))
    echo "Latest DB backup: $(basename $LATEST_BACKUP) (${BACKUP_AGE}h ago)"
else
    echo "Latest DB backup: NONE FOUND!"
fi
BACKUP_SIZE=$(du -sh /backups 2>/dev/null | cut -f1 || echo "N/A")
echo "Backup storage:   $BACKUP_SIZE"

echo ""
echo "--- SSL ---"
CERT_EXPIRY=$(echo | openssl s_client -servername app.example.com -connect localhost:443 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
if [ -n "$CERT_EXPIRY" ]; then
    echo "SSL Expires: $CERT_EXPIRY"
else
    echo "SSL: Could not check"
fi

echo ""
echo "============================================"
```

```bash
sudo chmod +x /usr/local/bin/server-status.sh
```

Usage:
```bash
server-status.sh
```

---

## Step 5: UFW Audit

### 5.1 Review Current Rules

```bash
sudo ufw status verbose
```

#### Expected Output
```
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), disabled (routed)

To                         Action      From
--                         ------      ----
22/tcp                     ALLOW IN    Anywhere
80/tcp                     ALLOW IN    Anywhere
443/tcp                    ALLOW IN    Anywhere
22/tcp (v6)                ALLOW IN    Anywhere (v6)
80/tcp (v6)                ALLOW IN    Anywhere (v6)
443/tcp (v6)               ALLOW IN    Anywhere (v6)
```

### 5.2 Audit Checklist

```
[ ] Only ports 22, 80, 443 are allowed incoming
[ ] Default incoming policy is DENY
[ ] Default outgoing policy is ALLOW
[ ] PostgreSQL port (5432) is NOT open
[ ] No unnecessary ports are open
[ ] Logging is enabled
```

### 5.3 Restrict SSH to Specific IPs (Optional)

```bash
# If you have a static IP
sudo ufw delete allow 22/tcp
sudo ufw allow from YOUR_IP to any port 22

# CAREFUL: Do this only if you have a static IP
# Otherwise you will lock yourself out
```

---

## Step 6: SSH Hardening

### 6.1 Harden SSH Configuration

```bash
sudo nano /etc/ssh/sshd_config
```

Key settings to verify or change:
```
# Disable root login
PermitRootLogin no

# Disable password authentication (use keys only)
PasswordAuthentication no

# Disable empty passwords
PermitEmptyPasswords no

# Use only SSH Protocol 2
Protocol 2

# Limit authentication attempts
MaxAuthTries 3

# Set login grace time
LoginGraceTime 60

# Disable X11 forwarding
X11Forwarding no
```

```bash
# Test config before restarting
sudo sshd -t

# Restart SSH
sudo systemctl restart sshd
```

### 6.2 Install Fail2ban

```bash
sudo apt install fail2ban -y

# Create local config
sudo nano /etc/fail2ban/jail.local
```

```ini
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 5
banaction = ufw

[sshd]
enabled = true
port = 22
filter = sshd
logpath = /var/log/auth.log
maxretry = 3
bantime = 3600
```

```bash
sudo systemctl enable fail2ban
sudo systemctl start fail2ban

# Check status
sudo fail2ban-client status sshd
```

#### OUTPUT
```
Status for the jail: sshd
|- Filter
|  |- Currently failed: 0
|  |- Total failed:     12
|  `- File list:        /var/log/auth.log
`- Actions
   |- Currently banned: 1
   |- Total banned:     3
   `- Banned IP list:   203.0.113.99
```

---

## Step 7: Security Audit

### 7.1 Check for Dependency Vulnerabilities

```bash
cd /var/www/fullstack-app/backend
npm audit
```

If vulnerabilities are found:
```bash
npm audit fix
# For breaking changes:
npm audit fix --force  # CAREFUL — may update major versions
```

### 7.2 Verify Security Headers

```bash
curl -sI https://app.example.com | grep -iE "x-frame|x-content|x-xss|strict-transport|content-security|referrer"
```

#### Expected Output
```
x-frame-options: SAMEORIGIN
x-content-type-options: nosniff
x-xss-protection: 1; mode=block
strict-transport-security: max-age=31536000
content-security-policy: default-src 'self'; ...
referrer-policy: strict-origin-when-cross-origin
```

### 7.3 Verify SSL Configuration

```bash
# Check certificate details
echo | openssl s_client -servername app.example.com -connect app.example.com:443 2>/dev/null | openssl x509 -noout -text | grep -E "Not Before|Not After|Subject:|Issuer:"

# Check SSL grade (use online tool)
# https://www.ssllabs.com/ssltest/analyze.html?d=app.example.com
```

### 7.4 Check File Permissions

```bash
# Application files
ls -la /var/www/fullstack-app/
ls -la /var/www/fullstack-app/backend/.env 2>/dev/null  # Should not exist in production
ls -la /etc/fullstack-app/env  # Should be 640

# SSH keys
ls -la ~/.ssh/
# Private keys should be 600
# Public keys should be 644
# .ssh directory should be 700
```

### 7.5 Check for Exposed Secrets

```bash
# Ensure .env is NOT in the deployed code
find /var/www/fullstack-app -name ".env" -not -path "*/node_modules/*"

# Check Git history for secrets
cd /var/www/fullstack-app
git log --all --diff-filter=A -- '*.env' '.env*'
```

---

## Step 8: Automatic Security Updates

```bash
# Install unattended-upgrades
sudo apt install unattended-upgrades -y

# Enable
sudo dpkg-reconfigure -plow unattended-upgrades

# Verify configuration
cat /etc/apt/apt.conf.d/20auto-upgrades
```

Expected content:
```
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
```

---

## Complete Production Checklist

```
INFRASTRUCTURE
==============
[ ] Ubuntu LTS (22.04 or 24.04)
[ ] System updated and upgraded
[ ] Timezone set to UTC
[ ] Hostname configured

FIREWALL
========
[ ] UFW enabled
[ ] Default deny incoming
[ ] Only ports 22, 80, 443 allowed
[ ] PostgreSQL NOT publicly accessible
[ ] No unnecessary ports open

SSH
===
[ ] Key-based authentication only
[ ] Password authentication disabled
[ ] Root login disabled
[ ] Fail2ban installed and running
[ ] MaxAuthTries set to 3

APPLICATION
===========
[ ] Node.js installed via NVM (LTS)
[ ] PM2 running in cluster mode
[ ] PM2 startup configured (survives reboot)
[ ] PM2 process list saved
[ ] Health check endpoint working
[ ] Environment variables in /etc/fullstack-app/env (640)
[ ] No .env files in application directory
[ ] No secrets in Git history

DATABASE
========
[ ] PostgreSQL running and enabled
[ ] Dedicated app user (not postgres superuser)
[ ] Listening on localhost only
[ ] Strong passwords
[ ] Regular backups configured

WEB SERVER
==========
[ ] Nginx running and enabled
[ ] HTTPS with Let's Encrypt
[ ] HTTP redirects to HTTPS
[ ] Security headers configured
[ ] Gzip compression enabled
[ ] Static file caching configured
[ ] Auto-renewal verified (certbot renew --dry-run)

CI/CD
=====
[ ] GitHub Actions workflow working
[ ] All secrets configured in GitHub
[ ] Lint and test run on every push
[ ] Deploy only on push to main
[ ] Health check after deploy
[ ] Automatic rollback on failure
[ ] Pipeline tested with intentional failures

BACKUPS
=======
[ ] Database backup daily at 2 AM
[ ] File backup daily at 2 AM
[ ] Backup rotation (7 daily, 4 weekly)
[ ] Offsite backup configured
[ ] Restore test scheduled monthly
[ ] Restore test passing

MONITORING
==========
[ ] Health check script running every 5 minutes
[ ] Auto-restart on failure
[ ] External uptime monitor configured
[ ] Disk space check running hourly
[ ] Log rotation configured
[ ] PM2 log rotation configured

MAINTENANCE
===========
[ ] Unattended security upgrades enabled
[ ] npm audit clean (or known issues documented)
[ ] Server status script available
[ ] Disaster recovery runbook documented
```

---

## Disaster Recovery Runbook

```
INCIDENT RESPONSE PROCEDURE
============================

1. IDENTIFY
   - What is the symptom? (Site down, slow, errors, data loss)
   - When did it start?
   - What changed recently? (Check deploy history)

2. ASSESS
   - Is it the app, database, Nginx, or server itself?
   - ssh deploy@vps-ip
   - Run: server-status.sh

3. QUICK FIXES
   - App down:      pm2 reload fullstack-api
   - Nginx down:    sudo systemctl restart nginx
   - Database down: sudo systemctl restart postgresql
   - Disk full:     Check /var/log, /backups, docker prune

4. RESTORE FROM BACKUP (if data loss)
   a. Find the latest good backup:
      ls -lt /backups/db/
   b. Create backup of current (possibly corrupted) state
   c. Restore: pg_restore -U postgres -d fullstackapp /backups/db/LATEST.dump
   d. Verify: psql -U appuser -d fullstackapp -c "SELECT count(*) FROM users;"

5. ROLLBACK DEPLOYMENT (if bad code)
   a. cd /var/www/fullstack-app
   b. git log --oneline -10 (find the last good commit)
   c. git checkout GOOD_COMMIT
   d. cd backend && npm ci --production
   e. pm2 reload fullstack-api
   f. Verify: curl http://localhost:3000/api/health

6. DOCUMENT
   - What happened?
   - What was the root cause?
   - How was it fixed?
   - How do we prevent it next time?
```

---

## Key Takeaways

1. **Deployed is not production-ready** — backups, monitoring, security hardening, and log management are what make a system truly production-grade.

2. **Automate everything that runs regularly** — backups, health checks, disk monitoring, log rotation. Manual processes get forgotten.

3. **Test your backups monthly** — an untested backup is a prayer, not a strategy. Schedule automated restore tests.

4. **Multiple layers of monitoring** — local health checks (cron), PM2 monitoring, external uptime services. If one fails, others catch it.

5. **SSH hardening is non-negotiable** — disable password auth, disable root login, install fail2ban. These three changes block most attacks.

6. **Log rotation prevents disk disasters** — unchecked logs will fill your disk and crash your server. Configure logrotate and PM2 log rotation.

7. **Keep a production checklist** — review it before every new deployment, after every incident, and during monthly audits.

8. **Document your runbooks** — when the server is down at 3 AM, you want a step-by-step guide, not a problem to solve from scratch. The person fixing it might not be you.
