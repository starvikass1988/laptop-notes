# Recording Guide: Lesson 31 - Lab: Scripting and Automation

## Total Estimated Time: 55-65 minutes

---

## Segment 1: Introduction and Lab Overview (5 minutes)

### What to Show
- Open the lesson file and display the lab overview diagram
- Show the "Night Watchman" story briefly on screen

### What to Explain
- Today is a hands-on lab: no theory slides, all terminal work
- We are building three production-ready scripts: backup, health check, log cleanup
- Then we schedule them all with cron so they run themselves
- Emphasize: these are scripts you will actually use on real servers

### Talking Points
- "If you do something more than twice, automate it"
- These three scripts cover 80% of routine sysadmin tasks
- By the end, you will have a reusable toolkit

---

## Segment 2: Building the Backup Script (15 minutes)

### What to Show
- Create the `~/lab-scripts/` directory
- Open a text editor (nano or vim) and write the backup script step by step
- Do NOT paste the whole script at once. Build it incrementally:
  1. Start with the shebang and `set -euo pipefail`
  2. Add argument parsing and validation
  3. Write the tar command
  4. Add the rotation logic
  5. Add logging and color output

### What to Explain
- Why `set -euo pipefail` is essential (demonstrate what happens without it)
- How `${1:?message}` provides required argument validation
- How `tar -czf` creates compressed archives
- The rotation logic: `ls -1t | tail -n $REMOVE_COUNT` gets the oldest files
- Why timestamps in filenames ensure proper sorting

### Demo Steps
1. Write the script incrementally
2. `chmod +x backup.sh`
3. Run it once, show the backup created
4. Run it 5 times with `sleep 2` between runs
5. Show that only MAX_BACKUPS files remain
6. Open and inspect a backup with `tar -tzf`
7. Show the log file

---

## Segment 3: Building the Health Check Script (12 minutes)

### What to Show
- Write the health check script, focusing on key sections:
  1. Disk check using `df` and parsing output
  2. Memory check using `free`
  3. Service status using `systemctl`
  4. The alert vs pass logic
- Run the script and walk through the output

### What to Explain
- How to parse `df -h` output with `awk`
- How to calculate memory percentage from `free -m`
- Why we check services both via `systemctl` and `pgrep` (fallback)
- The exit code convention: 0 = healthy, 1 = alerts found
- How this exit code can be used by monitoring systems

### Demo Steps
1. Run the script on the current server
2. Deliberately stop a service (e.g., nginx) and run again to show the alert
3. Start the service back and show it passes
4. Show the alerts file at `/tmp/health-alerts.txt`
5. Show how thresholds can be adjusted

---

## Segment 4: Building the Log Cleanup Script (10 minutes)

### What to Show
- Create sample log files with various ages for testing
- Write the cleanup script focusing on:
  1. Finding files by age with `find -mtime`
  2. Compressing with `gzip`
  3. The dry run mode
- Run in dry run mode first, then actual mode

### What to Explain
- Why dry run mode is critical for destructive operations
- How `find -mtime +7` means "modified more than 7 days ago"
- How `gzip` compression works and typical compression ratios for log files
- The difference between `-print0` and `-print` (handling spaces in filenames)
- Why we set `maxdepth 2` to avoid going too deep

### Demo Steps
1. Create 20 test log files with different ages using `touch -d`
2. Run with `DRY_RUN=true` first - show what would happen
3. Run for real - show files being compressed and deleted
4. Show before/after disk usage
5. Show the cleanup report file

---

## Segment 5: Scheduling with Cron (10 minutes)

### What to Show
- Display the crontab syntax diagram
- Open `crontab -e` and add entries
- Show the cron-wrapper script and explain lock files

### What to Explain
- Walk through each field of the cron syntax with examples
- Common patterns: `*/15` (every 15 min), `0 2 * * *` (daily 2 AM)
- Why cron has a minimal environment (no .bashrc, no aliases)
- The #1 cron debugging trick: redirect both stdout and stderr
- Why lock files prevent overlapping runs
- Demonstrate the `@reboot` shortcut

### Demo Steps
1. Show current crontab: `crontab -l`
2. Add the three scripts to crontab
3. Set health check to run every minute for demo purposes
4. Wait and watch the log file populate
5. Show `journalctl -u cron` or `/var/log/syslog` for cron execution
6. Reset the health check back to every 15 minutes

---

## Segment 6: Troubleshooting and Common Pitfalls (5 minutes)

### What to Show
- Display the troubleshooting table from the lesson
- Demonstrate the PATH problem live

### What to Explain
- The #1 issue: PATH not available in cron
- Demonstrate: create a script that uses `node` without full path, show it fail in cron
- Fix: use `/usr/bin/node` or set PATH at top of crontab
- Show how to debug: add `env > /tmp/cron-env.txt` as a cron job to see the environment
- Permission issues: cron runs as the user who owns the crontab

### Demo Steps
1. Create a simple script that calls `whoami` and `echo $PATH`
2. Run it manually vs via cron, compare the output
3. Show the fix: adding PATH to the crontab

---

## Segment 7: Wrap-Up and Exercises (3 minutes)

### What to Show
- Display the automation workflow diagram
- Show all three scripts running in the crontab
- Quick recap of what was built

### What to Explain
- Assign the exercises: email notification, network checks, database backup
- These scripts are a starting point - customize for your servers
- Next lesson: we move into VPS security hardening

### Homework
- Enhance the health check with network connectivity checks
- Add a database dump step to the backup script
- Set up all three scripts on a personal VPS

---

## Technical Setup Notes

- Have a Linux VM or VPS ready with nginx and PostgreSQL installed
- Pre-create sample data and log files if needed for time
- Keep a "cheat sheet" terminal open with the full scripts in case of typos
- Test all scripts before recording to ensure they work on your specific OS version
- Have `mail` or `mailutils` installed if demoing email alerts

## Common Recording Mistakes to Avoid

- Do not paste entire scripts at once - build them up piece by piece
- Always run scripts manually before adding to cron
- Remember to `chmod +x` before running
- Pause between cron job additions to explain each line
- Show the log output - students need to see the scripts actually working
