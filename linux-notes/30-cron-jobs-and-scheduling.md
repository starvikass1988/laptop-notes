# Lesson 30: Cron Jobs and Scheduling

## Topic
Automating recurring tasks with cron — crontab syntax, special schedules like @reboot, the `at` command for one-time jobs, systemd timers as the modern alternative, and the best practices that prevent cron disasters.

---

## WHY THIS MATTERS

The scripts from the previous lesson are powerful, but they're useless if someone has to remember to run them manually. Cron is the heartbeat of Linux automation — it runs your backup at 2 AM, your health check every 5 minutes, your log rotation every night, and your disk alert every 15 minutes. Without cron, your servers require constant babysitting. With cron, they take care of themselves while you sleep. Every production server in the world runs cron jobs. Understanding scheduling is not optional — it's what separates manual operations from true DevOps.

---

## Story: The Temple Bell Schedule

In an ancient temple, a large bell must be rung at precise times throughout the day. The bell schedule has been followed for centuries, and missing a ring is unacceptable.

The **crontab** is the bell schedule — a document that says exactly when each bell should ring:
- "Ring the morning bell at 5:00 AM every day" → `0 5 * * *`
- "Ring the prayer bell every 3 hours" → `0 */3 * * *`
- "Ring the festival bell at noon on the 1st of every month" → `0 12 1 * *`
- "Ring the Sunday bell at 6 PM every Sunday" → `0 18 * * 0`

The **five-field format** represents the schedule with surgical precision: minute, hour, day-of-month, month, and day-of-week. The bell ringer (cron daemon) reads this schedule and never misses a time.

**@reboot** is the special instruction: "Ring the welcome bell once when the temple opens for the day" — it runs once at system boot.

The **at** command is for one-time events: "Ring the celebration bell at 3 PM today only, for the visiting dignitary." It fires once and is forgotten.

**systemd timers** are the modern electronic bell system — more features, better logging, and integration with the temple's management system (systemd). They can do everything cron does, plus track whether a ring was missed and catch up.

The bell ringer has one critical rule: **the bell rings whether anyone is watching or not**. Your cron jobs are the same — they run in the background, without a terminal, without your shell's environment. If a job fails silently, nobody knows until the consequences appear. That's why logging, error handling, and monitoring are essential.

---

## Diagram: Cron Fields

```mermaid
graph LR
    subgraph "Cron Expression: 30 2 * * 1-5"
        M["30<br/>─────<br/>Minute<br/>(0-59)"]
        H["2<br/>─────<br/>Hour<br/>(0-23)"]
        DOM["*<br/>─────<br/>Day of Month<br/>(1-31)"]
        MO["*<br/>─────<br/>Month<br/>(1-12)"]
        DOW["1-5<br/>─────<br/>Day of Week<br/>(0-7, 0&7=Sun)"]
    end

    M --- H --- DOM --- MO --- DOW

    RESULT["Runs at 2:30 AM<br/>Monday through Friday"]

    DOW --> RESULT

    style M fill:#4CAF50,stroke:#333,color:#fff
    style H fill:#2196F3,stroke:#333,color:#fff
    style DOM fill:#FF9800,stroke:#333,color:#fff
    style MO fill:#9C27B0,stroke:#333,color:#fff
    style DOW fill:#f44336,stroke:#333,color:#fff
    style RESULT fill:#607D8B,stroke:#333,color:#fff
```

```mermaid
graph TB
    subgraph "Cron Field Values"

        subgraph "Minute (0-59)"
            MV["0 = top of hour<br/>30 = half past<br/>*/5 = every 5 min<br/>0,15,30,45 = quarterly"]
        end

        subgraph "Hour (0-23)"
            HV["0 = midnight<br/>12 = noon<br/>*/6 = every 6 hours<br/>9-17 = business hours"]
        end

        subgraph "Day of Month (1-31)"
            DV["1 = first of month<br/>15 = mid-month<br/>*/2 = every other day<br/>1,15 = 1st and 15th"]
        end

        subgraph "Month (1-12)"
            MOV["1 = January<br/>*/3 = quarterly<br/>1,4,7,10 = quarterly<br/>6-8 = summer"]
        end

        subgraph "Day of Week (0-7)"
            DWV["0 or 7 = Sunday<br/>1 = Monday<br/>1-5 = weekdays<br/>0,6 = weekends"]
        end
    end
```

---

## The crontab Command

### SYNTAX

```
crontab [OPTIONS]
```

### KEY FLAGS

| Flag | Meaning | Example |
|------|---------|---------|
| `-e` | Edit current user's crontab | `crontab -e` |
| `-l` | List current user's crontab | `crontab -l` |
| `-r` | Remove current user's crontab | `crontab -r` |
| `-u USER` | Operate on another user's crontab | `sudo crontab -u deploy -e` |

### EDITING THE CRONTAB

```bash
# Edit your crontab (opens in default editor)
crontab -e

# List current cron jobs
crontab -l

# List another user's cron jobs
sudo crontab -u www-data -l

# Remove your crontab (DANGEROUS — removes ALL jobs)
crontab -r

# Remove with confirmation
crontab -ri
```

---

## Cron Expression Syntax

### The Five Fields

```
* * * * * command_to_run
│ │ │ │ │
│ │ │ │ └── Day of Week   (0-7, where 0 and 7 = Sunday)
│ │ │ └──── Month         (1-12)
│ │ └────── Day of Month   (1-31)
│ └──────── Hour           (0-23)
└────────── Minute         (0-59)
```

### Special Characters

| Character | Meaning | Example |
|-----------|---------|---------|
| `*` | Any/every value | `* * * * *` = every minute |
| `,` | List of values | `0,15,30,45` = at 0, 15, 30, 45 |
| `-` | Range | `1-5` = 1 through 5 |
| `/` | Step/interval | `*/5` = every 5 units |
| `*/N` | Every N units | `*/10 * * * *` = every 10 minutes |

### Common Cron Schedules

```bash
# Every minute
* * * * * /opt/scripts/monitor.sh

# Every 5 minutes
*/5 * * * * /opt/scripts/health-check.sh

# Every 15 minutes
*/15 * * * * /opt/scripts/disk-alert.sh

# Every hour (at minute 0)
0 * * * * /opt/scripts/hourly-report.sh

# Every 6 hours
0 */6 * * * /opt/scripts/sync-data.sh

# Every day at 2:30 AM
30 2 * * * /opt/scripts/backup.sh

# Every day at midnight
0 0 * * * /opt/scripts/daily-cleanup.sh

# Every Monday at 9 AM
0 9 * * 1 /opt/scripts/weekly-report.sh

# Every weekday at 8 AM
0 8 * * 1-5 /opt/scripts/workday-tasks.sh

# First day of every month at midnight
0 0 1 * * /opt/scripts/monthly-backup.sh

# Every 1st and 15th at noon
0 12 1,15 * * /opt/scripts/bimonthly-report.sh

# Every Sunday at 3 AM
0 3 * * 0 /opt/scripts/weekly-maintenance.sh

# Quarterly (Jan, Apr, Jul, Oct) on the 1st at midnight
0 0 1 1,4,7,10 * /opt/scripts/quarterly-audit.sh

# Every 30 minutes during business hours on weekdays
*/30 9-17 * * 1-5 /opt/scripts/business-check.sh

# Twice a day at 6 AM and 6 PM
0 6,18 * * * /opt/scripts/twice-daily.sh
```

### Special Strings

```bash
# These are shortcuts supported by most cron implementations

@reboot     # Run once at startup
@yearly     # 0 0 1 1 *   (once a year, Jan 1 at midnight)
@annually   # Same as @yearly
@monthly    # 0 0 1 * *   (first day of each month at midnight)
@weekly     # 0 0 * * 0   (every Sunday at midnight)
@daily      # 0 0 * * *   (every day at midnight)
@midnight   # Same as @daily
@hourly     # 0 * * * *   (every hour at minute 0)

# Examples:
@reboot /opt/scripts/startup-init.sh
@daily /opt/scripts/backup.sh
@hourly /opt/scripts/health-check.sh
```

---

## Writing Proper Cron Jobs

### The Critical Rules

```bash
# Rule 1: Use FULL PATHS for everything
# WRONG:
* * * * * backup.sh
* * * * * cd /opt && ./backup.sh

# RIGHT:
* * * * * /opt/scripts/backup.sh
* * * * * /usr/bin/python3 /opt/scripts/report.py

# Rule 2: Set the PATH explicitly (cron has minimal PATH)
PATH=/usr/local/bin:/usr/bin:/bin

# Rule 3: Redirect output (or cron sends email for every job)
* * * * * /opt/scripts/job.sh >> /var/log/job.log 2>&1

# Rule 4: Lock file to prevent overlapping runs
* * * * * /usr/bin/flock -n /tmp/job.lock /opt/scripts/job.sh
```

### Output Handling

```bash
# Send both stdout and stderr to a log file
*/5 * * * * /opt/scripts/health-check.sh >> /var/log/health-check.log 2>&1

# Discard all output (truly silent)
*/5 * * * * /opt/scripts/health-check.sh > /dev/null 2>&1

# Log stdout, email stderr (errors go to email)
*/5 * * * * /opt/scripts/health-check.sh >> /var/log/hc.log 2| mail admin@example.com

# Separate log files for stdout and stderr
*/5 * * * * /opt/scripts/job.sh >> /var/log/job.log 2>> /var/log/job-errors.log

# With timestamps in the log
*/5 * * * * /opt/scripts/job.sh 2>&1 | ts '[%Y-%m-%d %H:%M:%S]' >> /var/log/job.log
```

### Environment Variables in Crontab

```bash
# Set at the top of crontab — applies to all jobs below
SHELL=/bin/bash
PATH=/usr/local/bin:/usr/bin:/bin:/usr/local/sbin:/usr/sbin:/sbin
MAILTO=admin@example.com
HOME=/root

# Job-specific environment
* * * * * DB_HOST=10.0.0.100 /opt/scripts/db-check.sh

# Or source an environment file
* * * * * . /etc/environment && /opt/scripts/job.sh
```

---

## Complete Crontab Example

```bash
# ┌────── Edit with: crontab -e ──────┐

# Environment
SHELL=/bin/bash
PATH=/usr/local/bin:/usr/bin:/bin:/sbin:/usr/sbin
MAILTO=devops@company.com

# ---- Health & Monitoring ----
# Health check every 5 minutes
*/5 * * * * /opt/scripts/health-check.sh >> /var/log/health-check.log 2>&1

# Disk space alert every 15 minutes
*/15 * * * * /opt/scripts/disk-alert.sh 80 90 >> /var/log/disk-alert.log 2>&1

# ---- Backups ----
# Daily backup at 2:30 AM
30 2 * * * /usr/bin/flock -n /tmp/backup.lock /opt/scripts/backup.sh 30 >> /var/log/backup.log 2>&1

# Weekly full backup on Sunday at 3 AM
0 3 * * 0 /opt/scripts/full-backup.sh >> /var/log/full-backup.log 2>&1

# ---- Maintenance ----
# Log rotation daily at 4 AM
0 4 * * * /opt/scripts/log-rotate.sh >> /var/log/log-rotate.log 2>&1

# Clear temp files daily at 5 AM
0 5 * * * /usr/bin/find /tmp -type f -mtime +7 -delete 2>/dev/null

# ---- Reports ----
# Daily summary at 7 AM
0 7 * * * /opt/scripts/daily-report.sh 2>&1 | mail -s "Daily Report" devops@company.com

# Weekly report Monday at 9 AM
0 9 * * 1 /opt/scripts/weekly-report.sh 2>&1 | mail -s "Weekly Report" devops@company.com

# ---- SSL Certificate Check ----
# Check SSL expiry daily at 6 AM
0 6 * * * /opt/scripts/ssl-check.sh >> /var/log/ssl-check.log 2>&1

# ---- On Boot ----
@reboot /opt/scripts/startup-init.sh >> /var/log/startup.log 2>&1
```

---

## The at Command — One-Time Scheduling

### SYNTAX

```
at TIME
```

### USAGE

```bash
# Schedule a command at a specific time
at 3:00 PM
at> /opt/scripts/one-time-migration.sh
at> <Ctrl+D>

# Schedule for a specific date
at 10:00 AM Dec 25
at> echo "Merry Christmas" | mail -s "Holiday" all@company.com
at> <Ctrl+D>

# Relative time
at now + 30 minutes
at> /opt/scripts/delayed-restart.sh
at> <Ctrl+D>

at now + 2 hours
at now + 1 day
at now + 1 week

# One-liner
echo "/opt/scripts/cleanup.sh" | at midnight

# Using a file
at -f /opt/scripts/migration.sh 2:00 AM tomorrow
```

### Managing at Jobs

```bash
# List pending jobs
atq
# Output:
# 3    Mon Jan 15 15:00:00 2025 a deploy
# 5    Tue Jan 16 02:00:00 2025 a deploy

# View a specific job's commands
at -c 3

# Remove a pending job
atrm 3

# Check if atd service is running
sudo systemctl status atd
```

### at vs cron

```
cron: Recurring jobs (every day, every hour, every Monday)
at:   One-time jobs (run this once at 3 PM today)

Use cron for: backups, monitoring, log rotation, reports
Use at for: migrations, one-time maintenance, delayed restarts
```

---

## systemd Timers — The Modern Alternative

systemd timers offer better logging, dependency management, and accuracy than cron.

### Creating a systemd Timer

```bash
# Step 1: Create a service unit (what to run)
sudo nano /etc/systemd/system/backup.service
```

```ini
# /etc/systemd/system/backup.service
[Unit]
Description=Daily Backup Script
After=network.target

[Service]
Type=oneshot
ExecStart=/opt/scripts/backup.sh 30
User=root
StandardOutput=append:/var/log/backup.log
StandardError=append:/var/log/backup.log

[Install]
WantedBy=multi-user.target
```

```bash
# Step 2: Create a timer unit (when to run)
sudo nano /etc/systemd/system/backup.timer
```

```ini
# /etc/systemd/system/backup.timer
[Unit]
Description=Run backup daily at 2:30 AM

[Timer]
OnCalendar=*-*-* 02:30:00
Persistent=true
RandomizedDelaySec=300

[Install]
WantedBy=timers.target
```

```bash
# Step 3: Enable and start the timer
sudo systemctl daemon-reload
sudo systemctl enable backup.timer
sudo systemctl start backup.timer
```

### Timer Schedule Syntax

```bash
# systemd OnCalendar syntax is more readable than cron

# Daily at 2:30 AM
OnCalendar=*-*-* 02:30:00

# Every Monday at 9 AM
OnCalendar=Mon *-*-* 09:00:00

# First of every month at midnight
OnCalendar=*-*-01 00:00:00

# Every 15 minutes
OnCalendar=*:0/15

# Every hour
OnCalendar=hourly

# Every day
OnCalendar=daily

# Every week
OnCalendar=weekly

# Weekdays at 8 AM
OnCalendar=Mon..Fri *-*-* 08:00:00
```

### Monotonic Timers (Relative)

```bash
# Run 5 minutes after boot
[Timer]
OnBootSec=5min

# Run 10 minutes after the timer is activated
[Timer]
OnActiveSec=10min

# Run every 30 minutes after the last run completed
[Timer]
OnUnitActiveSec=30min

# Combine: 5 min after boot, then every hour
[Timer]
OnBootSec=5min
OnUnitActiveSec=1h
```

### Managing systemd Timers

```bash
# List all timers
systemctl list-timers --all

# Output:
# NEXT                          LEFT       LAST                          PASSED    UNIT
# Mon 2025-01-15 02:30:00 UTC   8h left    Sun 2025-01-14 02:30:00 UTC   15h ago   backup.timer
# Mon 2025-01-15 04:00:00 UTC   9h left    Sun 2025-01-14 04:00:00 UTC   14h ago   logrotate.timer

# Check timer status
systemctl status backup.timer

# Check service status (last run details)
systemctl status backup.service

# View logs for the service
journalctl -u backup.service --since today

# Run the service manually (test without waiting)
sudo systemctl start backup.service

# Disable a timer
sudo systemctl stop backup.timer
sudo systemctl disable backup.timer
```

### Advantages Over cron

| Feature | cron | systemd timer |
|---------|------|---------------|
| Logging | Must redirect output | Automatic (journalctl) |
| Dependencies | None | After=network.target etc. |
| Missed runs | Lost | Persistent=true catches up |
| Random delay | None | RandomizedDelaySec |
| Resource control | None | CPUQuota, MemoryLimit etc. |
| Monitoring | Check syslog | systemctl status |
| User timers | crontab -e | systemctl --user |
| Precision | 1 minute | 1 second |
| Boot trigger | @reboot (basic) | OnBootSec (precise delay) |

---

## Cron Best Practices

### 1. Always Use flock for Long-Running Jobs

```bash
# Prevent overlapping runs with flock
*/5 * * * * /usr/bin/flock -n /tmp/health.lock /opt/scripts/health-check.sh >> /var/log/hc.log 2>&1

# -n: non-blocking (skip if already locked)
# Without this, a slow-running job can pile up multiple instances
```

### 2. Log Everything

```bash
# Good: timestamped log
*/5 * * * * /opt/scripts/job.sh >> /var/log/job.log 2>&1

# Better: separate error log
*/5 * * * * /opt/scripts/job.sh >> /var/log/job.log 2>> /var/log/job-errors.log

# Best: script handles its own logging (like our practical scripts)
*/5 * * * * /opt/scripts/health-check.sh
# (script writes to /var/log/health-check.log internally)
```

### 3. Set PATH in Crontab

```bash
# Cron's default PATH is very limited: /usr/bin:/bin
# Many commands you use daily aren't in this path

# Solution: set PATH at the top of crontab
PATH=/usr/local/bin:/usr/bin:/bin:/usr/local/sbin:/usr/sbin:/sbin

# Or use absolute paths in commands
0 2 * * * /usr/local/bin/node /opt/scripts/report.js
```

### 4. Test Before Scheduling

```bash
# Test the EXACT command that cron will run
# Simulate cron's environment:
env -i PATH=/usr/bin:/bin HOME=/root SHELL=/bin/bash /opt/scripts/job.sh

# If it works with minimal environment, it will work in cron
```

### 5. Monitor Cron Itself

```bash
# Check cron daemon is running
systemctl status cron

# View cron's own log
grep CRON /var/log/syslog | tail -20

# Or on some systems:
journalctl -u cron --since today
```

### 6. Never Edit /etc/crontab for User Jobs

```bash
# /etc/crontab is the SYSTEM crontab — has an extra field (user)
# Use 'crontab -e' for user-level jobs

# System crontab format (notice the 'root' field):
# * * * * * root /opt/scripts/system-job.sh

# User crontab format (NO user field):
# * * * * * /opt/scripts/user-job.sh
```

---

## Debugging Cron Jobs

### When a Cron Job Doesn't Run

```bash
# Step 1: Is cron running?
systemctl status cron

# Step 2: Is the job in the crontab?
crontab -l | grep "job-name"

# Step 3: Check cron logs
grep CRON /var/log/syslog | tail -20

# Step 4: Test the command manually
/opt/scripts/job.sh

# Step 5: Test with cron's environment
env -i PATH=/usr/bin:/bin HOME=/root /opt/scripts/job.sh

# Step 6: Check permissions
ls -la /opt/scripts/job.sh
# Must be executable: -rwxr-xr-x

# Step 7: Check the script's shebang
head -1 /opt/scripts/job.sh
# Must be: #!/bin/bash

# Step 8: Add debug logging
* * * * * /opt/scripts/job.sh >> /tmp/cron-debug.log 2>&1
# Check /tmp/cron-debug.log after a minute
```

### Common Cron Failures

```
PROBLEM: Script works manually but not in cron
CAUSE:   Environment differences (PATH, variables)
FIX:     Use full paths, set PATH in crontab

PROBLEM: "Permission denied"
CAUSE:   Script not executable or wrong owner
FIX:     chmod +x /opt/scripts/job.sh

PROBLEM: Job runs but produces no output
CAUSE:   Output not redirected
FIX:     Add >> /var/log/job.log 2>&1

PROBLEM: Job runs multiple times simultaneously
CAUSE:   Previous run hasn't finished
FIX:     Use flock: flock -n /tmp/job.lock /opt/scripts/job.sh

PROBLEM: Job doesn't run on specific days
CAUSE:   Day-of-month AND day-of-week create OR logic
FIX:     Use only one or the other, not both (or accept OR behavior)

PROBLEM: Email flood from cron
CAUSE:   Every job with output sends mail
FIX:     Redirect output to log: >> /var/log/job.log 2>&1
```

---

## The /etc/cron.d/ and Periodic Directories

```bash
# System-wide cron jobs can also be placed in:
/etc/cron.d/          # Custom system cron files (crontab format with user field)
/etc/cron.daily/      # Scripts run once a day
/etc/cron.hourly/     # Scripts run once an hour
/etc/cron.weekly/     # Scripts run once a week
/etc/cron.monthly/    # Scripts run once a month

# Scripts in daily/hourly/weekly/monthly:
# - Must be executable (chmod +x)
# - Must NOT have a file extension (no .sh!)
# - Run by run-parts, which skips files with dots in the name

# Example: place a daily cleanup script
sudo cp cleanup-script /etc/cron.daily/cleanup-script
sudo chmod +x /etc/cron.daily/cleanup-script

# Verify what will run:
run-parts --test /etc/cron.daily/
```

---

## Scheduling Our Practical Scripts

```bash
# Here's how to schedule all scripts from Lesson 29:

crontab -e

# Paste this complete schedule:

SHELL=/bin/bash
PATH=/usr/local/bin:/usr/bin:/bin:/sbin:/usr/sbin
MAILTO=devops@company.com

# Health check — every 5 minutes
*/5 * * * * /usr/bin/flock -n /tmp/health.lock /opt/scripts/health-check.sh >> /var/log/health-check.log 2>&1

# Disk alert — every 15 minutes
*/15 * * * * /opt/scripts/disk-alert.sh 80 90 >> /var/log/disk-alert.log 2>&1

# Log rotation — daily at 4 AM
0 4 * * * /usr/bin/flock -n /tmp/logrotate.lock /opt/scripts/log-rotate.sh >> /var/log/log-rotate.log 2>&1

# Backup — daily at 2:30 AM
30 2 * * * /usr/bin/flock -n /tmp/backup.lock /opt/scripts/backup.sh 30 >> /var/log/backup.log 2>&1

# Startup tasks — on every boot
@reboot /opt/scripts/startup-init.sh >> /var/log/startup.log 2>&1
```

---

## Quick Reference

```bash
# Edit crontab
crontab -e

# List crontab
crontab -l

# View cron log
grep CRON /var/log/syslog | tail

# List systemd timers
systemctl list-timers

# One-time job
echo "command" | at 3pm

# List at jobs
atq

# Remove at job
atrm JOB_ID

# Test cron environment
env -i PATH=/usr/bin:/bin /opt/scripts/job.sh

# Prevent overlap
flock -n /tmp/job.lock /opt/scripts/job.sh
```

---

## Key Takeaways

1. **Cron is the scheduler of Linux** — five fields (minute, hour, day, month, weekday) define when a job runs. Memorize the field order.

2. **Always use full paths in cron** — cron's environment is minimal. `/opt/scripts/backup.sh` not `backup.sh`. `/usr/bin/python3` not `python3`.

3. **Redirect output or drown in email** — every cron job with output sends mail. Always use `>> /var/log/job.log 2>&1`.

4. **Use flock to prevent overlap** — if a job takes longer than the interval, flock prevents a second instance from starting.

5. **Test with cron's environment** — `env -i PATH=/usr/bin:/bin command` simulates what cron sees. If it fails here, it fails in cron.

6. **@reboot runs once at boot** — perfect for startup initialization, service recovery, and one-time setup.

7. **`at` is for one-time jobs** — migrations, delayed restarts, scheduled maintenance. Use it instead of `sleep` in scripts.

8. **systemd timers are the modern alternative** — better logging (journalctl), missed-run recovery (Persistent=true), and resource limits. Use them for new setups.

9. **Never put sensitive data in crontab** — passwords, API keys, and tokens should be in files or environment variables, not the crontab.

10. **Schedule our practical scripts** — the backup, health check, log rotation, and disk alert scripts from Lesson 29 should all be in your crontab. That's the complete automation loop.
