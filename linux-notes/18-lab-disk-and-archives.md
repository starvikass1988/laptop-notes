# File 18: Lab — Disk Management and Archives (Hands-On)

**Topic:** Audit disk usage, create backup strategies, manage mounts, extract and verify archives

**WHY THIS MATTERS:** Production servers don't maintain themselves. Disks fill up, backups must be created and verified, new storage must be attached, and old data must be archived. This lab simulates the real tasks you'll perform as a DevOps engineer — often under pressure when a "disk full" alert fires at 3 AM.

---

## Story: The Annual Warehouse Audit

Every year, the Flipkart warehouse manager conducts a comprehensive audit. She walks every aisle, checks every shelf, identifies expired stock, creates an inventory report, moves seasonal items to long-term storage containers, and verifies that the storage containers can actually be opened when needed. If she skipped the verification step and the container was corrupted, the goods would be lost.

This lab is your warehouse audit. You'll survey every filesystem, identify space hogs, create backups, verify them, practice mounting storage, and clean up — exactly the operations you'd perform during a scheduled maintenance window.

---

## Lab Setup

```bash
# Create a realistic directory structure for our lab
mkdir -p /tmp/lab18/{app,logs,data,config,backups}

# Create some application files
cat > /tmp/lab18/app/server.js << 'EOF'
const express = require('express');
const app = express();

app.get('/health', (req, res) => {
    res.json({ status: 'healthy', uptime: process.uptime() });
});

app.get('/api/users', (req, res) => {
    res.json([
        { id: 1, name: 'Amit', role: 'admin' },
        { id: 2, name: 'Priya', role: 'user' },
        { id: 3, name: 'Rahul', role: 'user' }
    ]);
});

app.listen(3000, () => console.log('Server running on port 3000'));
EOF

cat > /tmp/lab18/app/package.json << 'EOF'
{
  "name": "myapp",
  "version": "2.1.0",
  "description": "Production Application",
  "main": "server.js",
  "scripts": {
    "start": "node server.js",
    "test": "jest"
  },
  "dependencies": {
    "express": "^4.18.2",
    "mongoose": "^7.6.0"
  }
}
EOF

# Create config files
cat > /tmp/lab18/config/database.yml << 'EOF'
production:
  host: db-prod.internal
  port: 27017
  name: myapp_production
  replica_set: rs0
  read_preference: secondaryPreferred

staging:
  host: db-staging.internal
  port: 27017
  name: myapp_staging
EOF

cat > /tmp/lab18/config/nginx.conf << 'EOF'
server {
    listen 80;
    server_name myapp.example.com;

    location / {
        proxy_pass http://localhost:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }

    location /static {
        alias /var/www/myapp/static;
        expires 30d;
    }
}
EOF

# Create simulated log files of various sizes
for i in $(seq 1 500); do
    echo "$(date -d "2025-03-$((RANDOM % 19 + 1))" +%Y-%m-%d 2>/dev/null || date +%Y-%m-%d) $(printf '%02d:%02d:%02d' $((RANDOM%24)) $((RANDOM%60)) $((RANDOM%60))) INFO Request processed in $((RANDOM % 500 + 10))ms" >> /tmp/lab18/logs/app.log
done

for i in $(seq 1 200); do
    echo "$(date +%Y-%m-%d) $(printf '%02d:%02d:%02d' $((RANDOM%24)) $((RANDOM%60)) $((RANDOM%60))) ERROR Connection timeout after $((RANDOM % 30 + 5))s" >> /tmp/lab18/logs/error.log
done

# Create some "old" log files
cp /tmp/lab18/logs/app.log /tmp/lab18/logs/app.log.1
cp /tmp/lab18/logs/app.log /tmp/lab18/logs/app.log.2
gzip /tmp/lab18/logs/app.log.2

# Create data files
dd if=/dev/urandom of=/tmp/lab18/data/database.dump bs=1K count=500 2>/dev/null
dd if=/dev/urandom of=/tmp/lab18/data/cache.rdb bs=1K count=200 2>/dev/null

# Create a hidden file that shouldn't be backed up
echo "AWS_SECRET_KEY=AKIAIOSFODNN7EXAMPLE" > /tmp/lab18/config/.env

echo "Lab setup complete! Files created in /tmp/lab18/"
ls -la /tmp/lab18/
```

---

## Exercise 1: Disk Space Audit

### Task 1.1: System-Wide Disk Overview

```bash
# Get a clean view of all real filesystems
df -hT -x tmpfs -x devtmpfs -x squashfs

EXPECTED OUTPUT:
  Filesystem     Type  Size  Used Avail Use% Mounted on
  /dev/sda2      ext4   98G   23G   70G  25% /
  /dev/sda1      ext4  488M  128M  325M  29% /boot
  ...
```

### Task 1.2: Find Top Space Consumers

```bash
# Level 1: Top-level directories
sudo du -sh /* 2>/dev/null | sort -rh | head -10

EXPECTED OUTPUT (varies by system):
  5.2G    /usr
  2.1G    /var
  1.5G    /home
  567M    /opt
  234M    /boot
  ...

# Level 2: Drill into the largest
sudo du -sh /var/* 2>/dev/null | sort -rh | head -10

# Level 3: Keep drilling
sudo du -sh /var/log/* 2>/dev/null | sort -rh | head -10
```

### Task 1.3: Find Files Over a Certain Size

```bash
# Find all files larger than 50MB
sudo find / -xdev -type f -size +50M -exec ls -lh {} + 2>/dev/null | sort -k5 -rh | head -15

EXPECTED OUTPUT:
  -rw-r--r-- 1 root root 234M Mar 14 /var/log/journal/...
  -rw-r--r-- 1 root root  89M Mar 19 /var/cache/apt/...
  ...

# Find files not accessed in 90 days (candidates for archival)
sudo find /var -xdev -type f -atime +90 -exec ls -lh {} + 2>/dev/null | sort -k5 -rh | head -10
```

### Task 1.4: Check Inode Usage

```bash
df -hi

EXPECTED OUTPUT:
  Filesystem     Inodes IUsed IFree IUse% Mounted on
  /dev/sda2        6.3M  245K  6.0M    4% /
  ...

# If inode usage is high, find which directory has the most files
sudo find / -xdev -type d -exec sh -c 'echo "$(find "$1" -maxdepth 1 | wc -l) $1"' _ {} \; 2>/dev/null | sort -rn | head -10
```

### Task 1.5: Generate a Disk Audit Report

```bash
{
  echo "====================================="
  echo "  DISK AUDIT REPORT"
  echo "  Host: $(hostname)"
  echo "  Date: $(date)"
  echo "====================================="
  echo ""

  echo "--- Filesystem Usage ---"
  df -hT -x tmpfs -x devtmpfs -x squashfs
  echo ""

  echo "--- Inode Usage ---"
  df -hi -x tmpfs -x devtmpfs -x squashfs
  echo ""

  echo "--- Top 10 Space Consumers (/var) ---"
  sudo du -sh /var/* 2>/dev/null | sort -rh | head -10
  echo ""

  echo "--- Files Over 100MB ---"
  sudo find / -xdev -type f -size +100M -exec ls -lh {} + 2>/dev/null | sort -k5 -rh | head -10
  echo ""

  echo "--- Disk Warnings ---"
  df -h | awk 'NR>1 && +$5 > 80 { printf "  ALERT: %s is %s full!\n", $6, $5 }'
  ALERT_COUNT=$(df -h | awk 'NR>1 && +$5 > 80' | wc -l)
  if [ "$ALERT_COUNT" -eq 0 ]; then
    echo "  All filesystems below 80%. No action needed."
  fi
  echo ""

  echo "====================================="
} | tee /tmp/lab18/disk-audit-report.txt

echo "Report saved to /tmp/lab18/disk-audit-report.txt"
```

---

## Exercise 2: Creating Backups

### Task 2.1: Create a Full Application Backup

```bash
# Create a timestamped backup
DATE=$(date +%Y%m%d-%H%M%S)

tar -czvf /tmp/lab18/backups/app-full-$DATE.tar.gz \
  --exclude='.env' \
  --exclude='node_modules' \
  --exclude='*.log*' \
  /tmp/lab18/app/ \
  /tmp/lab18/config/

EXPECTED OUTPUT:
  /tmp/lab18/app/
  /tmp/lab18/app/server.js
  /tmp/lab18/app/package.json
  /tmp/lab18/config/
  /tmp/lab18/config/database.yml
  /tmp/lab18/config/nginx.conf

ls -lh /tmp/lab18/backups/

EXPECTED OUTPUT:
  -rw-r--r-- 1 devops devops 1.5K app-full-20250319-113000.tar.gz
```

### Task 2.2: Create a Logs-Only Backup

```bash
DATE=$(date +%Y%m%d-%H%M%S)

tar -czvf /tmp/lab18/backups/logs-$DATE.tar.gz /tmp/lab18/logs/

EXPECTED OUTPUT:
  /tmp/lab18/logs/
  /tmp/lab18/logs/app.log
  /tmp/lab18/logs/error.log
  /tmp/lab18/logs/app.log.1
  /tmp/lab18/logs/app.log.2.gz

ls -lh /tmp/lab18/backups/logs-*.tar.gz
```

### Task 2.3: Create Backups in Different Formats and Compare

```bash
DATE=$(date +%Y%m%d)

# gzip
time tar -czvf /tmp/lab18/backups/data-$DATE.tar.gz /tmp/lab18/data/ 2>/dev/null

# bzip2
time tar -cjvf /tmp/lab18/backups/data-$DATE.tar.bz2 /tmp/lab18/data/ 2>/dev/null

# xz
time tar -cJvf /tmp/lab18/backups/data-$DATE.tar.xz /tmp/lab18/data/ 2>/dev/null

# zip
time zip -r /tmp/lab18/backups/data-$DATE.zip /tmp/lab18/data/ 2>/dev/null

# Compare sizes
echo ""
echo "=== Backup Size Comparison ==="
ls -lhS /tmp/lab18/backups/data-$DATE.*

EXPECTED OUTPUT:
  === Backup Size Comparison ===
  -rw-r--r-- 1 devops devops 702K data-20250319.zip
  -rw-r--r-- 1 devops devops 700K data-20250319.tar.gz
  -rw-r--r-- 1 devops devops 698K data-20250319.tar.bz2
  -rw-r--r-- 1 devops devops 695K data-20250319.tar.xz
  (Random data compresses poorly — differences are small)
```

### Task 2.4: Create an Incremental-Style Backup

```bash
# Simulate: only back up files modified in the last day
DATE=$(date +%Y%m%d-%H%M%S)

# Find recently modified files and create a backup
find /tmp/lab18 -type f -mtime -1 -not -path "*/backups/*" > /tmp/lab18/backups/recent-files.txt

echo "Files to back up:"
cat /tmp/lab18/backups/recent-files.txt | wc -l

# Create backup from the file list
tar -czvf /tmp/lab18/backups/incremental-$DATE.tar.gz \
  -T /tmp/lab18/backups/recent-files.txt 2>/dev/null

ls -lh /tmp/lab18/backups/incremental-*.tar.gz

echo "Backup manifest:"
cat /tmp/lab18/backups/recent-files.txt
```

---

## Exercise 3: Verifying and Restoring Backups

### Task 3.1: Verify Archive Integrity

```bash
# List contents of each backup
echo "=== Full App Backup Contents ==="
tar -tzvf /tmp/lab18/backups/app-full-*.tar.gz

echo ""
echo "=== File Count ==="
tar -tzf /tmp/lab18/backups/app-full-*.tar.gz | wc -l

# Test zip integrity
unzip -t /tmp/lab18/backups/data-*.zip

EXPECTED OUTPUT:
  testing: tmp/lab18/data/database.dump    OK
  testing: tmp/lab18/data/cache.rdb        OK
  No errors detected in compressed data of ...
```

### Task 3.2: Verify .env Was Excluded

```bash
# CRITICAL: Make sure secrets weren't included in the backup!
tar -tzf /tmp/lab18/backups/app-full-*.tar.gz | grep ".env"

EXPECTED OUTPUT:
  (no output — .env was correctly excluded!)

# If it shows .env, the backup contains secrets and should be deleted!
```

### Task 3.3: Restore to a Different Location

```bash
# Create a restore directory
mkdir -p /tmp/lab18/restore

# Extract the full backup
tar -xzvf /tmp/lab18/backups/app-full-*.tar.gz -C /tmp/lab18/restore/

# Verify the restore
echo "=== Original ==="
ls -la /tmp/lab18/app/

echo ""
echo "=== Restored ==="
ls -la /tmp/lab18/restore/tmp/lab18/app/

# Compare original and restored
diff -r /tmp/lab18/app/ /tmp/lab18/restore/tmp/lab18/app/

EXPECTED OUTPUT:
  (no output = files are identical)

echo "Restore verification: PASSED"
```

### Task 3.4: Extract a Single File from Backup

```bash
# Scenario: "I accidentally deleted database.yml, can I get it from the backup?"

# Step 1: Find the file in the archive
tar -tzf /tmp/lab18/backups/app-full-*.tar.gz | grep "database"

EXPECTED OUTPUT:
  tmp/lab18/config/database.yml

# Step 2: Extract just that file
mkdir -p /tmp/lab18/single-restore
tar -xzvf /tmp/lab18/backups/app-full-*.tar.gz \
  -C /tmp/lab18/single-restore/ \
  tmp/lab18/config/database.yml

# Step 3: Verify
cat /tmp/lab18/single-restore/tmp/lab18/config/database.yml

EXPECTED OUTPUT:
  production:
    host: db-prod.internal
    port: 27017
    ...
```

---

## Exercise 4: Disk Cleanup Operations

### Task 4.1: Identify Cleanup Candidates

```bash
# Find old compressed logs
find /tmp/lab18/logs -name "*.gz" -type f
find /tmp/lab18/logs -name "*.log.[0-9]*" -type f

EXPECTED OUTPUT:
  /tmp/lab18/logs/app.log.2.gz
  /tmp/lab18/logs/app.log.1

# Calculate space that would be freed
du -ch /tmp/lab18/logs/app.log.1 /tmp/lab18/logs/app.log.2.gz | tail -1

EXPECTED OUTPUT:
  52K     total
```

### Task 4.2: Archive Old Logs Before Deleting

```bash
DATE=$(date +%Y%m%d)

# Archive old logs
tar -czvf /tmp/lab18/backups/old-logs-$DATE.tar.gz \
  /tmp/lab18/logs/app.log.1 \
  /tmp/lab18/logs/app.log.2.gz

# Verify the archive
tar -tzf /tmp/lab18/backups/old-logs-$DATE.tar.gz

# Now safe to delete
rm /tmp/lab18/logs/app.log.1 /tmp/lab18/logs/app.log.2.gz

echo "Old logs archived and cleaned up"
ls -la /tmp/lab18/logs/

EXPECTED OUTPUT:
  -rw-r--r-- 1 devops devops 38K app.log
  -rw-r--r-- 1 devops devops 15K error.log
```

### Task 4.3: Truncate Active Logs (Without Deleting)

```bash
# Check current log sizes
ls -lh /tmp/lab18/logs/app.log /tmp/lab18/logs/error.log

EXPECTED OUTPUT:
  -rw-r--r-- 1 devops devops 38K /tmp/lab18/logs/app.log
  -rw-r--r-- 1 devops devops 15K /tmp/lab18/logs/error.log

# Truncate (empty) the logs without deleting them
# This is safe for running applications — the file handle stays valid
> /tmp/lab18/logs/app.log
> /tmp/lab18/logs/error.log

# Verify they're empty but still exist
ls -lh /tmp/lab18/logs/app.log /tmp/lab18/logs/error.log

EXPECTED OUTPUT:
  -rw-r--r-- 1 devops devops 0 /tmp/lab18/logs/app.log
  -rw-r--r-- 1 devops devops 0 /tmp/lab18/logs/error.log
```

---

## Exercise 5: Working with Loop Devices (Simulated Disk)

This exercise simulates adding a new disk — safely on any system using loop devices.

### Task 5.1: Create a Virtual Disk Image

```bash
# Create a 100MB disk image file
dd if=/dev/zero of=/tmp/lab18/virtual-disk.img bs=1M count=100

EXPECTED OUTPUT:
  100+0 records in
  100+0 records out
  104857600 bytes (105 MB, 100 MiB) copied, 0.0876543 s, 1.2 GB/s

ls -lh /tmp/lab18/virtual-disk.img

EXPECTED OUTPUT:
  -rw-r--r-- 1 devops devops 100M /tmp/lab18/virtual-disk.img
```

### Task 5.2: Create a Filesystem on It

```bash
# Format with ext4
mkfs.ext4 /tmp/lab18/virtual-disk.img

EXPECTED OUTPUT:
  mke2fs 1.46.5 (30-Dec-2021)
  Discarding device blocks: done
  Creating filesystem with 25600 4k blocks and 25600 inodes
  ...
  Writing superblocks and filesystem accounting information: done
```

### Task 5.3: Mount the Virtual Disk

```bash
# Create mount point
sudo mkdir -p /mnt/lab18-disk

# Mount using loop device
sudo mount -o loop /tmp/lab18/virtual-disk.img /mnt/lab18-disk

# Verify
df -h /mnt/lab18-disk

EXPECTED OUTPUT:
  Filesystem      Size  Used Avail Use% Mounted on
  /dev/loop0       93M   24K   86M   1% /mnt/lab18-disk

mount | grep lab18

EXPECTED OUTPUT:
  /tmp/lab18/virtual-disk.img on /mnt/lab18-disk type ext4 (rw,relatime)
```

### Task 5.4: Use the Mounted Disk

```bash
# Create files on the mounted disk
sudo cp -r /tmp/lab18/app/* /mnt/lab18-disk/
sudo cp -r /tmp/lab18/config/database.yml /mnt/lab18-disk/

ls -la /mnt/lab18-disk/

EXPECTED OUTPUT:
  drwxr-xr-x 3 root root  1024 Mar 19 12:00 .
  drwxr-xr-x 3 root root  4096 Mar 19 12:00 ..
  -rw-r--r-- 1 root root   567 Mar 19 12:00 database.yml
  drwx------ 2 root root 12288 Mar 19 12:00 lost+found
  -rw-r--r-- 1 root root   345 Mar 19 12:00 package.json
  -rw-r--r-- 1 root root   678 Mar 19 12:00 server.js

# Check usage
df -h /mnt/lab18-disk

EXPECTED OUTPUT:
  Filesystem      Size  Used Avail Use% Mounted on
  /dev/loop0       93M   28K   86M   1% /mnt/lab18-disk
```

### Task 5.5: Unmount and Verify Data Persistence

```bash
# Unmount
sudo umount /mnt/lab18-disk

# Verify it's unmounted
df -h | grep lab18
# (no output = unmounted)

# Remount and verify data is still there
sudo mount -o loop /tmp/lab18/virtual-disk.img /mnt/lab18-disk
ls -la /mnt/lab18-disk/

EXPECTED OUTPUT:
  (same files as before — data persisted!)

# Clean up
sudo umount /mnt/lab18-disk
sudo rmdir /mnt/lab18-disk
```

---

## Exercise 6: Backup Rotation Script

### Task 6.1: Create a Backup Rotation Strategy

```bash
#!/bin/bash
# backup-rotate.sh — Keep only the last N backups

BACKUP_DIR="/tmp/lab18/backups"
MAX_BACKUPS=3
PREFIX="app-full"

# Create some test backups with different timestamps
for i in 1 2 3 4 5; do
  FAKE_DATE="2025031${i}-120000"
  tar -czf "$BACKUP_DIR/${PREFIX}-${FAKE_DATE}.tar.gz" /tmp/lab18/app/ 2>/dev/null
done

echo "Before rotation:"
ls -lt "$BACKUP_DIR"/${PREFIX}-*.tar.gz

# Count current backups
CURRENT=$(ls -1 "$BACKUP_DIR"/${PREFIX}-*.tar.gz 2>/dev/null | wc -l)
echo "Current backups: $CURRENT"
echo "Max allowed: $MAX_BACKUPS"

# Remove oldest if over limit
if [ "$CURRENT" -gt "$MAX_BACKUPS" ]; then
  REMOVE_COUNT=$((CURRENT - MAX_BACKUPS))
  echo "Removing $REMOVE_COUNT oldest backup(s)..."

  ls -1t "$BACKUP_DIR"/${PREFIX}-*.tar.gz | tail -$REMOVE_COUNT | while read file; do
    echo "  Deleting: $(basename $file)"
    rm "$file"
  done
fi

echo ""
echo "After rotation:"
ls -lt "$BACKUP_DIR"/${PREFIX}-*.tar.gz

EXPECTED OUTPUT:
  Before rotation:
  ... app-full-20250315-120000.tar.gz
  ... app-full-20250314-120000.tar.gz
  ... app-full-20250313-120000.tar.gz
  ... app-full-20250312-120000.tar.gz
  ... app-full-20250311-120000.tar.gz
  Current backups: 5
  Max allowed: 3
  Removing 2 oldest backup(s)...
    Deleting: app-full-20250311-120000.tar.gz
    Deleting: app-full-20250312-120000.tar.gz

  After rotation:
  ... app-full-20250315-120000.tar.gz
  ... app-full-20250314-120000.tar.gz
  ... app-full-20250313-120000.tar.gz
```

---

## Exercise 7: Complete Maintenance Workflow

### Task 7.1: Full Server Maintenance Simulation

```bash
echo "============================================"
echo "  SERVER MAINTENANCE PROCEDURE"
echo "  Started: $(date)"
echo "============================================"
echo ""

# Step 1: Pre-maintenance disk check
echo "STEP 1: Pre-maintenance disk status"
echo "-------------------------------------"
df -h -x tmpfs -x devtmpfs -x squashfs 2>/dev/null || df -h
echo ""

# Step 2: Create backup before any changes
echo "STEP 2: Creating pre-maintenance backup"
echo "-------------------------------------"
DATE=$(date +%Y%m%d-%H%M%S)
tar -czf /tmp/lab18/backups/pre-maintenance-$DATE.tar.gz \
  --exclude='.env' \
  --exclude='backups' \
  /tmp/lab18/ 2>/dev/null
ls -lh /tmp/lab18/backups/pre-maintenance-$DATE.tar.gz
echo ""

# Step 3: Verify backup
echo "STEP 3: Verifying backup integrity"
echo "-------------------------------------"
tar -tzf /tmp/lab18/backups/pre-maintenance-$DATE.tar.gz > /dev/null 2>&1
if [ $? -eq 0 ]; then
  echo "  Backup integrity: PASSED"
  echo "  Files in backup: $(tar -tzf /tmp/lab18/backups/pre-maintenance-$DATE.tar.gz | wc -l)"
else
  echo "  Backup integrity: FAILED — ABORTING MAINTENANCE"
  exit 1
fi
echo ""

# Step 4: Clean up old logs
echo "STEP 4: Cleaning old log files"
echo "-------------------------------------"
BEFORE=$(du -sh /tmp/lab18/logs/ | awk '{print $1}')
find /tmp/lab18/logs -name "*.gz" -delete 2>/dev/null
find /tmp/lab18/logs -name "*.log.[0-9]*" -delete 2>/dev/null
AFTER=$(du -sh /tmp/lab18/logs/ | awk '{print $1}')
echo "  Logs before cleanup: $BEFORE"
echo "  Logs after cleanup:  $AFTER"
echo ""

# Step 5: Post-maintenance disk check
echo "STEP 5: Post-maintenance disk status"
echo "-------------------------------------"
df -h -x tmpfs -x devtmpfs -x squashfs 2>/dev/null || df -h
echo ""

# Step 6: Summary
echo "STEP 6: Maintenance Summary"
echo "-------------------------------------"
echo "  Backup created: pre-maintenance-$DATE.tar.gz"
echo "  Backup verified: YES"
echo "  Logs cleaned: YES"
echo "  Completed: $(date)"
echo ""
echo "============================================"
echo "  MAINTENANCE COMPLETE"
echo "============================================"
```

---

## Cleanup

```bash
# Remove all lab files
sudo umount /mnt/lab18-disk 2>/dev/null
sudo rmdir /mnt/lab18-disk 2>/dev/null
rm -rf /tmp/lab18
echo "Lab 18 cleanup complete!"
```

---

## Key Takeaways

1. **Always audit disk BEFORE it becomes an emergency** — schedule regular `df -h` and `du` checks; set alerts at 80% capacity so you have time to act.
2. **The drill-down workflow is essential** — `df` (which filesystem?) -> `du` (which directory?) -> `find` (which files?) -> decide (clean, archive, or expand).
3. **Always back up BEFORE making changes** — the pre-maintenance backup saved many engineers at 3 AM when a cleanup script went wrong.
4. **Verify every backup immediately after creation** — `tar -t` and `unzip -t` confirm integrity; an unverified backup might be corrupted.
5. **Exclude secrets from backups** — always use `--exclude='.env'` and verify with `tar -t | grep .env` that no credentials leaked into the archive.
6. **Truncate logs, don't delete them** — `> logfile` empties the file while keeping the file handle valid for running applications; `rm` can cause applications to lose their log target.
7. **Use loop devices for safe practice** — `dd` + `mkfs` + `mount -o loop` lets you simulate disk operations without touching real hardware.
8. **Implement backup rotation** — keep only the last N backups; without rotation, backups themselves become the space problem.
9. **Document your maintenance procedures** — the maintenance script from Exercise 7 is a template; real runbooks save critical minutes during incidents.
10. **Test your restore process, not just your backup process** — a backup you can't restore is worthless; regularly practice `tar -x` to a test directory and `diff` against the original.
