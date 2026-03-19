# Recording Guide: Lesson 46 — Backup Strategies

## Total Estimated Time: 50–55 minutes

---

## Segment 1: Introduction and Story (5 minutes)

### What to Show
- Title: "Backup Strategies"
- 3-2-1 rule diagram on screen

### What to Explain
- Tell the Joint Family Gold Locker story
- Why backups are the DevOps engineer's most critical responsibility
- "Nobody cares about backups until they need one"
- Show the 3-2-1 rule visually: 3 copies, 2 media, 1 offsite

### Key Talking Points
- "A backup you have never tested is not a backup — it is a hope"
- "By end of this lesson, you will have automated, tested, offsite backups"

---

## Segment 2: File Backups with tar (8 minutes)

### What to Show
- Create a backup with `tar -czf`
- Show file size before and after compression
- List archive contents with `tar -tzf`
- Extract to a test directory with `tar -xzf -C`
- Show `--exclude` for node_modules and .git
- Demonstrate backup of multiple directories (app + nginx config)

### What to Explain
- `-czf` = create, gzip compress, filename
- Date in filename: `$(date +%Y%m%d-%H%M%S)` for unique names
- Exclude large/regenerable directories to save space
- tar preserves permissions, ownership, timestamps

### Demo Commands
```bash
tar -czf /backups/app-$(date +%Y%m%d).tar.gz --exclude='node_modules' /var/www/myapp/
tar -tzf /backups/app-*.tar.gz | head -20
mkdir /tmp/test-restore
tar -xzf /backups/app-*.tar.gz -C /tmp/test-restore/
ls -la /tmp/test-restore/var/www/myapp/
```

---

## Segment 3: rsync for Incremental Backups (7 minutes)

### What to Show
- `rsync -avz` from app directory to backup directory
- Run it twice — show that the second run transfers almost nothing (incremental)
- Show `--dry-run` to preview what would be synced
- Demonstrate remote rsync over SSH
- Show `--delete` flag and explain the danger

### What to Explain
- rsync only transfers changed files — much faster than tar for daily use
- `-a` archive mode preserves everything
- `-z` compresses during transfer (useful over network)
- First run: copies everything. Subsequent runs: only changes
- `--delete`: removes files from destination that were removed from source — be careful

---

## Segment 4: Database Backups (10 minutes)

### What to Show
- `pg_dump` for PostgreSQL — SQL format and custom format
- Show the size difference between formats
- Restore to a test database with `pg_restore`
- Verify data by querying both databases
- `mongodump` and `mongorestore` for MongoDB (brief)
- Compressed database dumps with gzip

### What to Explain
- Custom format (`-Fc`) is preferred: compressed, supports selective restore
- Always test restore — a corrupt dump is worthless
- Use a dedicated backup user with read-only access
- Database + files = complete backup; one without the other is incomplete

### Demo Commands
```bash
# PostgreSQL
pg_dump -U postgres -Fc myapp > /backups/db/myapp-$(date +%Y%m%d).dump
createdb -U postgres restore_test
pg_restore -U postgres -d restore_test /backups/db/myapp-*.dump
psql -U postgres -d restore_test -c "SELECT count(*) FROM users;"
dropdb -U postgres restore_test
```

---

## Segment 5: Automated Backup Script (8 minutes)

### What to Show
- Write the complete backup.sh script from scratch
- Explain each section: config, database, files, rotation, logging
- Make it executable
- Run it manually to verify
- Show the log output
- Set up cron job for daily execution at 2 AM

### What to Explain
- `set -euo pipefail` — stop on any error, do not continue with partial backup
- Logging: timestamp every action for debugging
- Rotation with `find -mtime +7 -delete` — keep 7 days of dailies
- Cron syntax: minute, hour, day, month, weekday
- Redirect stderr to log: `2>&1`

### Demo Commands
```bash
sudo nano /usr/local/bin/backup.sh
sudo chmod +x /usr/local/bin/backup.sh
sudo /usr/local/bin/backup.sh
cat /var/log/backup.log
sudo crontab -e
# Add: 0 2 * * * /usr/local/bin/backup.sh >> /var/log/backup.log 2>&1
```

---

## Segment 6: Offsite Backup with rclone (7 minutes)

### What to Show
- Install rclone
- Configure with `rclone config` (use Backblaze B2 or S3 as example)
- Upload backups: `rclone copy /backups remote:bucket/`
- List remote files: `rclone ls remote:bucket/`
- Add the rclone command to the backup script
- Show bandwidth limiting with `--bwlimit`

### What to Explain
- Local backups protect against software failure; offsite protects against hardware failure
- rclone supports 40+ cloud providers — S3, B2, Google Drive, etc.
- Backblaze B2 is cheapest for pure backup storage
- Run rclone after local backup completes — it is the last step in the script
- Bandwidth limiting prevents backup from saturating your network

---

## Segment 7: Restore Testing (5 minutes)

### What to Show
- Run the automated restore test script
- Show it creating a test database, restoring, verifying, cleaning up
- Compare row counts between live and restored databases
- Compare file counts between live and restored directories

### What to Explain
- "Schedule a monthly restore test — put it in your calendar"
- Test both file and database restores
- Verify data integrity, not just that the command runs without errors
- Document the restore procedure as a runbook
- "The person restoring at 3 AM might not be you — make the docs clear"

---

## Segment 8: Recap and Disaster Recovery (3 minutes)

### What to Show
- The disaster recovery runbook on screen
- Summary: daily backups, weekly full, monthly archive, all offsite, tested monthly

### What to Explain
- 3-2-1 rule recap
- Automate + rotate + test = reliable backups
- Next lesson: hands-on CI/CD pipeline lab — putting together Actions, deploy, and verify
- "Your backup strategy is only as good as your last successful restore test"

---

## Production Notes

- **Pre-recording prep**: Have a VPS with PostgreSQL data, application files, rclone configured
- **Screen layout**: Terminal full screen
- **Font size**: 18px minimum
- **Pause points**: After first tar backup, after pg_dump restore verification, after rclone upload
- **Common student issues**: Permission denied on /backups, cron not running (wrong crontab), rclone config complexity
- **Important**: Use a test database with sample data — do not demo with real production data
