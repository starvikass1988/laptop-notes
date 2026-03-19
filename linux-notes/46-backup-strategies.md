# Lesson 46: Backup Strategies

## Topic
Implementing the 3-2-1 backup rule, creating file and database backups, rotation policies, offsite storage, and restore testing on Linux servers.

---

## WHY THIS MATTERS

Hardware fails. Humans make mistakes. Ransomware encrypts everything. Databases corrupt. Disks fill up and crash. In every one of these scenarios, your backups are the only thing standing between "minor inconvenience" and "company-ending disaster."

The scary truth: most people think they have backups until they need to restore one. Then they discover the backup was corrupted, outdated, incomplete, or stored on the same disk that failed.

As a DevOps engineer, backups are YOUR responsibility. Not the developer's, not the project manager's — yours. You design the backup strategy, automate it, test it regularly, and when disaster strikes at 3 AM, you are the one who restores everything.

This lesson teaches you how to build a backup system that actually works when you need it.

---

## Story: The Joint Family Gold Locker

In Indian joint families, gold is generational wealth — accumulated over decades, passed down through weddings and festivals. Every family has a system for protecting it.

The wise family follows three rules:

1. **Multiple copies**: The main gold stays in a bank locker. Detailed photographs and insurance documents stay at home. A list of every piece is kept with a trusted relative. (Multiple copies of important data)

2. **Different locations**: The bank locker is in the city. The documents are at home. The relative lives in another state. A flood or theft at one location does not destroy everything. (Geographic redundancy)

3. **Regular verification**: Every Diwali, the family visits the bank, opens the locker, and verifies everything is there. They do not wait for a wedding emergency to discover the locker was burgled six months ago. (Restore testing)

One branch of the family ignores these rules. They keep all their gold in a cupboard at home. One night, there is a break-in. Everything is gone. No bank copy, no insurance, no recovery.

Your data is digital gold. The 3-2-1 rule is your family's wisdom applied to servers.

---

## The 3-2-1 Backup Rule

```mermaid
graph TD
    A[Your Data] --> B[3 Copies Total]
    B --> C[Copy 1: Production Server]
    B --> D[Copy 2: Local Backup Drive]
    B --> E[Copy 3: Offsite / Cloud]

    C --> F[2 Different Media Types]
    F --> G[SSD on Server]
    F --> H[Object Storage - S3/B2]

    E --> I[1 Copy Offsite]
    I --> J[Different Data Center]
    I --> K[Different Geographic Region]

    style A fill:#fff3e0
    style C fill:#e8f5e9
    style D fill:#e3f2fd
    style E fill:#fce4ec
    style B fill:#f3e5f5
```

### What 3-2-1 Means

| Rule | Meaning | Example |
|------|---------|---------|
| **3** copies | Keep at least 3 copies of your data | Production + local backup + offsite |
| **2** media types | Store on at least 2 different types of media | SSD + cloud object storage |
| **1** offsite | At least 1 copy in a different physical location | AWS S3, Backblaze B2, another data center |

---

## Backup Strategy Overview

```mermaid
graph LR
    subgraph "Daily"
        A[Daily DB Dump] --> B[Compress]
        C[Daily File Backup] --> B
    end

    subgraph "Weekly"
        B --> D[Weekly Full Backup]
    end

    subgraph "Monthly"
        D --> E[Monthly Archive]
    end

    subgraph "Offsite"
        E --> F[Upload to S3/B2]
        D --> F
        B --> F
    end

    F --> G[Retention: 7 daily, 4 weekly, 6 monthly]

    style A fill:#e8f5e9
    style C fill:#e8f5e9
    style D fill:#e3f2fd
    style E fill:#fff3e0
    style F fill:#fce4ec
```

---

## Command Reference

### File Backups with tar

#### SYNTAX
```bash
tar -czf ARCHIVE_NAME.tar.gz DIRECTORY_OR_FILES
```

#### FLAGS
| Flag | Description |
|------|-------------|
| `-c` | Create a new archive |
| `-z` | Compress with gzip |
| `-j` | Compress with bzip2 (smaller but slower) |
| `-f FILE` | Specify archive filename |
| `-v` | Verbose — show files being archived |
| `-x` | Extract (for restoring) |
| `-t` | List contents without extracting |
| `--exclude=PATTERN` | Exclude files matching pattern |
| `-C DIRECTORY` | Change to directory before operation |

#### Create a Backup
```bash
# Backup entire web directory
tar -czf /backups/www-$(date +%Y%m%d-%H%M%S).tar.gz /var/www/

# Backup with exclusions
tar -czf /backups/app-$(date +%Y%m%d).tar.gz \
    --exclude='node_modules' \
    --exclude='.git' \
    --exclude='*.log' \
    /var/www/myapp/

# Backup multiple directories
tar -czf /backups/full-$(date +%Y%m%d).tar.gz \
    /var/www/ \
    /etc/nginx/ \
    /etc/myapp/
```

#### OUTPUT
```
tar: Removing leading '/' from member names
/var/www/myapp/
/var/www/myapp/server.js
/var/www/myapp/package.json
/var/www/myapp/routes/
...
```

#### List Archive Contents
```bash
tar -tzf /backups/www-20240115-120000.tar.gz
```

#### Extract (Restore) a Backup
```bash
# Extract to current directory
tar -xzf /backups/www-20240115-120000.tar.gz

# Extract to specific directory
tar -xzf /backups/www-20240115-120000.tar.gz -C /var/www/

# Extract a single file
tar -xzf /backups/www-20240115-120000.tar.gz var/www/myapp/server.js
```

---

### rsync — Incremental Backups

#### SYNTAX
```bash
rsync [OPTIONS] SOURCE DESTINATION
```

#### FLAGS
| Flag | Description |
|------|-------------|
| `-a` | Archive mode (preserves permissions, timestamps, symlinks) |
| `-v` | Verbose output |
| `-z` | Compress during transfer |
| `--delete` | Delete files in destination not in source |
| `--exclude=PATTERN` | Exclude files matching pattern |
| `--dry-run` or `-n` | Show what would be done without doing it |
| `--progress` | Show transfer progress |
| `-e "ssh -p PORT"` | Specify SSH command/port |
| `--backup --backup-dir=DIR` | Keep old versions in backup directory |

#### Local Backup
```bash
# Sync app directory to backup location
rsync -avz --exclude='node_modules' --exclude='.git' \
    /var/www/myapp/ /backups/myapp-latest/
```

#### Remote Backup (to another server)
```bash
# Send backup to remote server
rsync -avz -e "ssh -p 22" \
    /backups/ backup-user@remote-server:/offsite-backups/vps1/

# Pull backup from remote server
rsync -avz -e "ssh -p 22" \
    backup-user@remote-server:/var/www/myapp/ /local-backups/myapp/
```

#### OUTPUT
```
sending incremental file list
server.js
routes/api.js
package-lock.json

sent 15,234 bytes  received 456 bytes  10,460.00 bytes/sec
total size is 1,234,567  speedup is 78.65
```

---

### PostgreSQL Backups

#### pg_dump — Single Database
```bash
# Basic dump (SQL format)
pg_dump -U postgres myapp > /backups/db/myapp-$(date +%Y%m%d).sql

# Compressed dump (custom format — most flexible)
pg_dump -U postgres -Fc myapp > /backups/db/myapp-$(date +%Y%m%d).dump

# Compressed SQL
pg_dump -U postgres myapp | gzip > /backups/db/myapp-$(date +%Y%m%d).sql.gz
```

#### pg_dump FLAGS
| Flag | Description |
|------|-------------|
| `-U USER` | Database user |
| `-h HOST` | Database host |
| `-p PORT` | Database port |
| `-Fc` | Custom format (compressed, flexible restore) |
| `-Fp` | Plain SQL format (human-readable) |
| `-Fd` | Directory format (parallel dump) |
| `-T TABLE` | Exclude specific table |
| `-t TABLE` | Dump only specific table |
| `--schema-only` | Structure only, no data |
| `--data-only` | Data only, no structure |

#### pg_dumpall — All Databases
```bash
pg_dumpall -U postgres | gzip > /backups/db/all-databases-$(date +%Y%m%d).sql.gz
```

#### Restore PostgreSQL
```bash
# Restore from SQL dump
psql -U postgres myapp < /backups/db/myapp-20240115.sql

# Restore from custom format
pg_restore -U postgres -d myapp /backups/db/myapp-20240115.dump

# Restore to a new database
createdb -U postgres myapp_restored
pg_restore -U postgres -d myapp_restored /backups/db/myapp-20240115.dump
```

---

### MongoDB Backups

```bash
# Dump all databases
mongodump --out /backups/mongo/$(date +%Y%m%d)/

# Dump specific database
mongodump --db myapp --out /backups/mongo/$(date +%Y%m%d)/

# Dump with authentication
mongodump --uri="mongodb://user:pass@localhost:27017/myapp" \
    --out /backups/mongo/$(date +%Y%m%d)/

# Compressed dump
mongodump --db myapp --gzip --out /backups/mongo/$(date +%Y%m%d)/

# Restore
mongorestore /backups/mongo/20240115/

# Restore specific database
mongorestore --db myapp /backups/mongo/20240115/myapp/

# Restore compressed
mongorestore --gzip /backups/mongo/20240115/
```

---

### Automated Backup Script

#### SYNTAX — `/usr/local/bin/backup.sh`
```bash
#!/bin/bash
set -euo pipefail

# ============================================
# Configuration
# ============================================
BACKUP_DIR="/backups"
DATE=$(date +%Y%m%d-%H%M%S)
RETENTION_DAYS=7
APP_DIR="/var/www/myapp"
DB_NAME="myapp"
DB_USER="postgres"
LOG_FILE="/var/log/backup.log"

# ============================================
# Functions
# ============================================
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# ============================================
# Create backup directories
# ============================================
mkdir -p "$BACKUP_DIR/daily"
mkdir -p "$BACKUP_DIR/db"

log "Starting backup..."

# ============================================
# Database Backup
# ============================================
log "Backing up PostgreSQL database: $DB_NAME"
pg_dump -U "$DB_USER" -Fc "$DB_NAME" > "$BACKUP_DIR/db/${DB_NAME}-${DATE}.dump"
log "Database backup complete: ${DB_NAME}-${DATE}.dump"

# ============================================
# File Backup
# ============================================
log "Backing up application files..."
tar -czf "$BACKUP_DIR/daily/app-${DATE}.tar.gz" \
    --exclude='node_modules' \
    --exclude='.git' \
    --exclude='*.log' \
    "$APP_DIR"
log "File backup complete: app-${DATE}.tar.gz"

# ============================================
# Nginx Config Backup
# ============================================
log "Backing up Nginx configuration..."
tar -czf "$BACKUP_DIR/daily/nginx-${DATE}.tar.gz" /etc/nginx/
log "Nginx backup complete"

# ============================================
# Rotation — Delete old backups
# ============================================
log "Cleaning up backups older than $RETENTION_DAYS days..."
find "$BACKUP_DIR/daily" -name "*.tar.gz" -mtime +$RETENTION_DAYS -delete
find "$BACKUP_DIR/db" -name "*.dump" -mtime +$RETENTION_DAYS -delete
log "Cleanup complete"

# ============================================
# Calculate sizes
# ============================================
TOTAL_SIZE=$(du -sh "$BACKUP_DIR" | cut -f1)
log "Total backup size: $TOTAL_SIZE"
log "Backup completed successfully!"
```

#### Make Executable and Test
```bash
sudo chmod +x /usr/local/bin/backup.sh
sudo /usr/local/bin/backup.sh
```

---

### Scheduling with Cron

```bash
# Edit crontab
sudo crontab -e

# Daily backup at 2 AM
0 2 * * * /usr/local/bin/backup.sh >> /var/log/backup.log 2>&1

# Weekly full backup on Sunday at 3 AM
0 3 * * 0 /usr/local/bin/weekly-backup.sh >> /var/log/backup.log 2>&1

# Monthly archive on the 1st at 4 AM
0 4 1 * * /usr/local/bin/monthly-backup.sh >> /var/log/backup.log 2>&1
```

#### Cron Time Format
```
MIN HOUR DAY MONTH WEEKDAY COMMAND
 0    2    *    *      *    /usr/local/bin/backup.sh
 │    │    │    │      │
 │    │    │    │      └── Day of week (0=Sun, 6=Sat)
 │    │    │    └── Month (1-12)
 │    │    └── Day of month (1-31)
 │    └── Hour (0-23)
 └── Minute (0-59)
```

---

### Offsite Backup with rclone

rclone syncs files to cloud storage (S3, Backblaze B2, Google Drive, etc.).

#### Install rclone
```bash
curl https://rclone.org/install.sh | sudo bash
```

#### Configure
```bash
rclone config
# Follow interactive prompts to set up your cloud provider
```

#### Upload Backups to Cloud
```bash
# Sync backups to S3
rclone sync /backups remote:my-backup-bucket/vps1/

# Copy only (do not delete from remote)
rclone copy /backups/daily remote:my-backup-bucket/vps1/daily/

# With bandwidth limit
rclone copy --bwlimit 10M /backups remote:my-backup-bucket/vps1/

# List remote contents
rclone ls remote:my-backup-bucket/vps1/
```

#### Add to Backup Script
```bash
# At the end of backup.sh
log "Uploading to offsite storage..."
rclone copy "$BACKUP_DIR/daily" remote:my-backup-bucket/vps1/daily/ \
    --log-file="$LOG_FILE" --log-level INFO
rclone copy "$BACKUP_DIR/db" remote:my-backup-bucket/vps1/db/ \
    --log-file="$LOG_FILE" --log-level INFO
log "Offsite upload complete"
```

---

### Backup Rotation Strategy

#### SYNTAX — Rotation Script
```bash
#!/bin/bash
BACKUP_DIR="/backups"

# Keep 7 daily backups
find "$BACKUP_DIR/daily" -name "*.tar.gz" -mtime +7 -delete
find "$BACKUP_DIR/db" -name "*.dump" -mtime +7 -delete

# Keep 4 weekly backups (in weekly/ directory)
find "$BACKUP_DIR/weekly" -name "*.tar.gz" -mtime +28 -delete

# Keep 6 monthly backups (in monthly/ directory)
find "$BACKUP_DIR/monthly" -name "*.tar.gz" -mtime +180 -delete
```

#### Retention Summary

| Tier | Frequency | Retention | Copies |
|------|-----------|-----------|--------|
| Daily | Every night | 7 days | 7 |
| Weekly | Sunday night | 4 weeks | 4 |
| Monthly | 1st of month | 6 months | 6 |
| Offsite | Daily sync | Matches local | All |

---

### Restore Testing

The most important part of backups is knowing they work. Test regularly.

#### File Restore Test
```bash
# Create a test directory
mkdir -p /tmp/restore-test

# Extract backup to test directory
tar -xzf /backups/daily/app-20240115-020000.tar.gz -C /tmp/restore-test/

# Verify file count
find /tmp/restore-test -type f | wc -l

# Compare with live
diff -rq /var/www/myapp/ /tmp/restore-test/var/www/myapp/ \
    --exclude=node_modules --exclude=.git --exclude='*.log'

# Clean up
rm -rf /tmp/restore-test
```

#### Database Restore Test
```bash
# Create a test database
createdb -U postgres myapp_restore_test

# Restore the backup
pg_restore -U postgres -d myapp_restore_test /backups/db/myapp-20240115.dump

# Verify table counts
psql -U postgres -d myapp_restore_test -c "SELECT count(*) FROM users;"
psql -U postgres -d myapp -c "SELECT count(*) FROM users;"
# Compare the counts

# Clean up
dropdb -U postgres myapp_restore_test
```

#### Automated Restore Test Script
```bash
#!/bin/bash
set -euo pipefail
LOG="/var/log/restore-test.log"

echo "[$(date)] Starting restore test..." >> "$LOG"

# Find latest backup
LATEST_DB=$(ls -t /backups/db/*.dump | head -1)
LATEST_FILES=$(ls -t /backups/daily/app-*.tar.gz | head -1)

# Test database restore
createdb -U postgres restore_test 2>> "$LOG"
pg_restore -U postgres -d restore_test "$LATEST_DB" 2>> "$LOG"
TABLES=$(psql -U postgres -d restore_test -t -c "SELECT count(*) FROM information_schema.tables WHERE table_schema='public';")
dropdb -U postgres restore_test 2>> "$LOG"

# Test file restore
mkdir -p /tmp/restore-test
tar -xzf "$LATEST_FILES" -C /tmp/restore-test/ 2>> "$LOG"
FILES=$(find /tmp/restore-test -type f | wc -l)
rm -rf /tmp/restore-test

echo "[$(date)] Restore test passed: $TABLES tables, $FILES files" >> "$LOG"
```

---

### Monitoring Backup Health

```bash
# Check latest backup age
LATEST=$(ls -t /backups/daily/*.tar.gz | head -1)
AGE_HOURS=$(( ($(date +%s) - $(stat -c %Y "$LATEST")) / 3600 ))

if [ "$AGE_HOURS" -gt 25 ]; then
    echo "WARNING: Latest backup is $AGE_HOURS hours old!"
    # Send alert (email, Slack, etc.)
fi

# Check backup size (detect empty/corrupt backups)
SIZE=$(stat -c %s "$LATEST")
if [ "$SIZE" -lt 1000 ]; then
    echo "WARNING: Latest backup is suspiciously small: $SIZE bytes"
fi
```

---

## Disaster Recovery Runbook

```
EMERGENCY RESTORE PROCEDURE
============================

1. ASSESS the situation
   - What was lost? (files, database, everything)
   - When did the failure happen?
   - Which backup do we need?

2. LOCATE the backup
   - Check local: /backups/daily/, /backups/db/
   - Check offsite: rclone ls remote:my-backup-bucket/vps1/
   - Pick the most recent backup BEFORE the failure

3. RESTORE database first
   pg_restore -U postgres -d myapp /backups/db/myapp-YYYYMMDD.dump

4. RESTORE files
   tar -xzf /backups/daily/app-YYYYMMDD.tar.gz -C /

5. VERIFY
   - Check app is running: pm2 status / systemctl status
   - Check database: psql -c "SELECT count(*) FROM users;"
   - Check website: curl https://your-domain.com

6. INVESTIGATE root cause
   - Check /var/log/syslog
   - Check application logs
   - Check disk space: df -h
```

---

## Key Takeaways

1. **Follow the 3-2-1 rule** — 3 copies, 2 media types, 1 offsite. No exceptions.

2. **Automate everything** — backups should run via cron, not manually. Human memory is not a backup strategy.

3. **Back up both files AND databases** — application code without data is useless, and data without the application is inaccessible.

4. **Rotate old backups** — keep 7 daily, 4 weekly, 6 monthly. Without rotation, your disk fills up and backups stop silently.

5. **Test restores regularly** — an untested backup is not a backup. Schedule monthly restore tests.

6. **Store offsite** — use rclone with S3, Backblaze B2, or another cloud provider. Local backups do not survive a hardware failure.

7. **Monitor backup health** — check backup age and size automatically. Alert if a backup is missing or suspiciously small.

8. **Have a disaster recovery runbook** — when disaster strikes at 3 AM, you do not want to think. You want to follow documented steps.
