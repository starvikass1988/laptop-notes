# Recording Guide: Lesson 29 — Practical Scripts

## Total Estimated Time: 55-65 minutes

---

## Segment 1: Introduction and the Night Watchman Story (4-5 minutes)

### What to Show
- Terminal on VPS, ready for script creation and execution

### What to Explain
- "These aren't exercises. These are real scripts that run on production servers."
- Walk through the Night Watchman story: backup round (2 AM), health check circuit (every 5 min), tape management (log rotation), furniture delivery checklist (deployment), storage room checks (disk alerts)
- These scripts combine everything from lessons 27 and 28
- By end of lesson: students will have 5 production-ready scripts

---

## Segment 2: Script 1 — Automated Backup (10-12 minutes)

### What to Show
- Create the backup script (type key sections, paste others for time)
- Walk through configuration section: directories, retention days, database toggle
- Walk through functions: log(), backup_directory(), cleanup_old_backups()
- Run the script live: `sudo bash backup.sh 7`
- Show the created backup files: `ls -la /var/backups/automated/`
- Show the log: `cat /var/log/backup.log`

### What to Explain
- The script structure: configuration at top, functions in middle, main logic at bottom
- Backup targets as an array — easy to add/remove directories
- copy-and-truncate pattern: safer than move for running processes
- Retention-based cleanup: `find -mtime +30 -delete`
- Database backup with mysqldump (optional, toggled by config)
- Exit codes: 0 for success, 1 if any backup failed
- This script + cron = automated nightly backups

### Key Points to Hit
- Never store database passwords in the script — use a password file
- The retention cleanup prevents disk-full from accumulated backups
- This runs via cron in production (we'll cover cron in the next lesson)

---

## Segment 3: Script 2 — Server Health Check (10-12 minutes)

### What to Show
- Walk through the health check script section by section
- Show each check function: check_disk, check_memory, check_load, check_services, check_ports
- Run the script live: `bash health-check.sh`
- Show the colored output with OK/WARN/CRIT
- Demonstrate exit code: `echo $?` — 0, 1, or 2 depending on status
- Modify thresholds to trigger a warning for demo purposes

### What to Explain
- Each function checks one aspect of server health
- Thresholds are configurable at the top — tune for your environment
- OK/WARN/CRIT follows monitoring industry conventions (Nagios, Prometheus)
- Exit codes: 0=OK, 1=WARNING, 2=CRITICAL — monitoring tools read these
- The check functions don't exit early — they check everything and report all issues
- This is the foundation of custom monitoring

### Key Points to Hit
- Exit codes are how monitoring systems determine alert level
- Check everything, report everything — don't stop at first failure
- This script can be extended with any custom check

---

## Segment 4: Script 3 — Log Rotation (6-8 minutes)

### What to Show
- Walk through the log rotation script (faster pace — concepts are familiar)
- Key parts: size-based rotation, compression of old logs, deletion of expired logs
- Demonstrate the copy-and-truncate technique
- Show how it handles multiple log directories

### What to Explain
- Why custom log rotation: some apps don't use logrotate, or need special handling
- Rotate when size exceeds threshold — not just by time
- Copy then truncate: the running process keeps writing to the same file descriptor
- Compress after 1 day, delete after 30 — configurable retention
- The keep_rotations limit prevents accumulating too many versions
- Linux has logrotate built in, but understanding the mechanics matters

### Key Points to Hit
- Copy and truncate is safer than move for running processes
- Always compress old logs — saves significant disk space
- This complements the system's logrotate for custom applications

---

## Segment 5: Script 4 — Deployment Script (10-12 minutes)

### What to Show
- Walk through the deployment script step by step:
  1. Argument validation and environment check
  2. Production confirmation prompt
  3. Backup creation
  4. Code deployment (git checkout)
  5. Dependency installation
  6. Service restart
  7. Health check
  8. Automatic rollback on failure
- Demo the production confirmation: type something other than "yes-deploy"
- Show the step-by-step output format
- Highlight the rollback logic

### What to Explain
- The sequence matters: validate → backup → deploy → verify
- Production deployments require explicit confirmation — prevent accidents
- Automatic rollback: if health check fails, restore the backup automatically
- The SECONDS variable tracks script duration — built into bash
- Case statement for environment validation
- Health check with retry loop: wait up to 30 seconds for the app to start
- This is a simplified version of what tools like Capistrano and Ansible do

### Key Points to Hit
- ALWAYS backup before deploying
- ALWAYS verify after deploying
- Automatic rollback prevents extended outages
- Production requires explicit confirmation — not just "y"

---

## Segment 6: Script 5 — Disk Space Alert (6-8 minutes)

### What to Show
- Walk through the disk alert script
- Run it live: `bash disk-alert.sh 80 90`
- Show both disk space and inode checks
- Point out the top-directories feature for warning/critical filesystems
- Show the alert logging and optional Slack/email integration

### What to Explain
- Checks both disk space AND inodes (many people forget inodes)
- When threshold is exceeded, shows the largest directories — actionable information
- Pseudo-filesystems (tmpfs) are skipped automatically
- Alert methods: log only, email, Slack, or all — configurable
- Exit codes follow the same convention: 0=OK, 1=WARN, 2=CRIT
- This runs every 15 minutes via cron

### Key Points to Hit
- Inode exhaustion is a real production issue — always check both space and inodes
- Showing top directories makes alerts actionable ("70% is app logs")
- The script is ready for Slack/email alerts with minimal configuration

---

## Segment 7: Production-Ready Patterns (5-7 minutes)

### What to Show
- The production script template from the lesson
- Walk through each pattern:
  - `set -euo pipefail`
  - Lock files
  - Trap handlers
  - Dependency checks
  - Root checks
  - Duration tracking with $SECONDS

### What to Explain
- Lock files prevent two instances from running simultaneously (cron can overlap)
- Trap handlers clean up on ANY exit — success, error, or Ctrl+C
- Dependency checks prevent confusing errors when a tool isn't installed
- SCRIPT_DIR pattern: find where the script lives regardless of working directory
- $SECONDS is a built-in bash variable that tracks elapsed time
- These patterns are the difference between "script" and "production automation"

### Key Points to Hit
- Lock files are essential for cron-triggered scripts
- Trap handlers ensure cleanup — no leftover temp files or stale locks
- Every production script should include these patterns

---

## Segment 8: Wrap-Up and Preview (3-4 minutes)

### What to Show
- Quick summary of all 5 scripts
- Show how they'd be organized: `/opt/scripts/` directory

### What to Explain
- Recap: backup (data safety), health check (monitoring), log rotation (disk management), deployment (reliable releases), disk alert (capacity planning)
- These 5 scripts cover the most common DevOps automation needs
- Each can be customized and extended for specific requirements
- Preview: next lesson covers cron jobs to schedule these scripts

### Key Points to Hit
- These scripts are starting points — customize for your environment
- They all follow the same patterns: config at top, functions, main logic, exit codes
- Next lesson brings it all together with cron scheduling

---

## Technical Requirements
- VPS with bash, standard Linux tools
- Some directories to back up (at least /etc/ssh, /etc/nginx if present)
- Some services running for health check demo
- Enough disk space context for the disk alert demo
- Write access to /var/log and /var/backups (or /tmp for demo)

## Common Mistakes to Avoid During Recording
- Spending too much time on any one script — keep pace moving
- Not running the scripts live — students need to see actual output
- Not explaining the exit code convention (0/1/2) — it's crucial for monitoring integration
- Not showing how lock files prevent overlap — demo this
- Glossing over the trap handler — explain why it matters
