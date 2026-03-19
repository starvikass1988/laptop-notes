# Recording Guide: Lesson 30 — Cron Jobs and Scheduling

## Total Estimated Time: 50-60 minutes

---

## Segment 1: Introduction and the Temple Bell Schedule Story (4-5 minutes)

### What to Show
- Terminal on VPS
- Optionally a whiteboard or slide with the temple bell metaphor

### What to Explain
- "All those scripts we wrote are useless if someone has to remember to run them."
- Walk through the Temple Bell story: the schedule (crontab), the five-field format, @reboot (opening bell), at (one-time event), systemd timers (modern electronic system)
- The key principle: cron runs whether anyone is watching or not
- By end of lesson: all scripts from Lesson 29 will be automated

---

## Segment 2: Cron Expression Syntax (10-12 minutes)

### What to Show
- Show both Mermaid diagrams: the five fields and the field values
- Draw or display the five fields: minute, hour, day-of-month, month, day-of-week
- Walk through examples one at a time:
  - `0 2 * * *` — daily at 2 AM
  - `*/5 * * * *` — every 5 minutes
  - `0 9 * * 1-5` — weekdays at 9 AM
  - `30 2 1 * *` — 1st of month at 2:30 AM
  - `0 */6 * * *` — every 6 hours
- Show special strings: @daily, @hourly, @reboot, @weekly
- Use an online cron expression tool (like crontab.guru) to verify expressions

### What to Explain
- The five fields: minute (0-59), hour (0-23), day (1-31), month (1-12), weekday (0-7)
- * means "every" — `* * * * *` is every minute
- */N means "every N" — `*/5` is every 5 units
- Ranges with dash: 1-5 is Monday through Friday
- Lists with comma: 0,15,30,45 is four times an hour
- Special strings are readable shortcuts (@daily = 0 0 * * *)
- DAY-OF-MONTH and DAY-OF-WEEK use OR logic when both are set (gotcha!)

### Key Points to Hit
- `*/5 * * * *` (every 5 min) and `0 2 * * *` (daily at 2 AM) are the most common
- The field order: minute first, not hour first — easy to mess up
- Recommend crontab.guru for validating expressions

---

## Segment 3: crontab Command and Basic Usage (8-10 minutes)

### What to Show
- `crontab -l` — show current crontab (probably empty)
- `crontab -e` — open editor, add a simple test job:
  ```
  * * * * * echo "$(date) — cron is working" >> /tmp/cron-test.log
  ```
- Wait 1-2 minutes, then `cat /tmp/cron-test.log` — show it worked
- Add a real job with proper output redirection
- Show `crontab -l` to verify
- `grep CRON /var/log/syslog | tail -5` — show cron's own log

### What to Explain
- `crontab -e` opens in the default editor (usually nano or vim)
- Each line is one job: schedule + command
- The test job proves cron is working before adding real jobs
- Always verify with `crontab -l` after editing
- Cron logs to syslog — you can see when jobs ran
- `crontab -r` removes ALL jobs — be careful

### Key Points to Hit
- The test job is your sanity check — always verify cron works first
- `crontab -l` to verify, `grep CRON syslog` to monitor
- `crontab -r` is dangerous — removes everything with no confirmation

---

## Segment 4: Writing Production Cron Jobs (8-10 minutes)

### What to Show
- Full paths: demonstrate what happens without them
  ```
  env -i PATH=/usr/bin:/bin which node    # probably not found
  env -i PATH=/usr/bin:/bin which python3  # might not be found
  ```
- Output redirection: `>> /var/log/job.log 2>&1`
- Environment variables at the top of crontab: PATH, SHELL, MAILTO
- flock for preventing overlap: `flock -n /tmp/job.lock /opt/scripts/job.sh`
- The complete crontab example from the lesson
- Show separating jobs into sections with comments

### What to Explain
- Cron's PATH is extremely limited — commands that work in your shell may fail in cron
- ALWAYS use full paths: `/usr/bin/python3` not `python3`
- ALWAYS redirect output or you'll get email floods (or silent failures)
- flock creates a lock file — if the lock already exists, the new run skips
- Comments and sections make crontabs maintainable
- MAILTO sends email for any job output — useful but can be noisy

### Key Points to Hit
- Three rules: full paths, redirect output, use flock
- `env -i` demonstrates why full paths are necessary
- The organized crontab with sections is a professional setup

---

## Segment 5: The at Command — One-Time Jobs (5-6 minutes)

### What to Show
- `echo "echo 'hello from at' >> /tmp/at-test.log" | at now + 1 minute`
- `atq` — show the pending job
- Wait, then `cat /tmp/at-test.log` — show it ran
- `at 3:00 PM` interactive mode
- `at -f /opt/scripts/job.sh midnight`
- `atq` and `atrm` to manage jobs
- `systemctl status atd` — verify the at daemon is running

### What to Explain
- at is for one-time jobs — run once and done
- Common uses: delayed restarts, scheduled migrations, one-off maintenance
- Interactive mode vs piped input vs -f flag
- atq shows pending, atrm removes pending
- Relative times: `now + 30 minutes`, `now + 2 hours`, `tomorrow`
- at requires the atd service to be running

### Key Points to Hit
- cron for recurring, at for one-time
- Perfect for: "restart the service at 2 AM tonight"
- Always check atq to verify pending jobs

---

## Segment 6: systemd Timers (8-10 minutes)

### What to Show
- `systemctl list-timers` — show existing system timers
- Create a timer from the lesson:
  - Create backup.service
  - Create backup.timer
  - `sudo systemctl daemon-reload`
  - `sudo systemctl enable --now backup.timer`
  - `systemctl list-timers | grep backup`
  - `systemctl status backup.timer`
  - `sudo systemctl start backup.service` — manual trigger
  - `journalctl -u backup.service --since today` — view logs

### What to Explain
- Two files: .service (what to run) and .timer (when to run)
- OnCalendar syntax is more readable than cron: `Mon..Fri *-*-* 08:00`
- Persistent=true: if the system was off when the timer should have fired, it catches up
- RandomizedDelaySec: spreads load when multiple timers fire at the same time
- Advantages: automatic logging via journalctl, dependency management, resource control
- Manual trigger with `systemctl start service` — great for testing

### Key Points to Hit
- Two files required: .service and .timer
- Persistent=true catches missed runs — cron can't do this
- journalctl integration means automatic logging
- For new setups, prefer systemd timers over cron

---

## Segment 7: Scheduling Our Practical Scripts (5-7 minutes)

### What to Show
- Open `crontab -e` and add the complete schedule from the lesson
- Walk through each line:
  - Health check every 5 minutes with flock
  - Disk alert every 15 minutes
  - Log rotation daily at 4 AM with flock
  - Backup daily at 2:30 AM with flock
  - Startup tasks with @reboot
- `crontab -l` — show the complete schedule
- Verify cron is running: `systemctl status cron`

### What to Explain
- This is the payoff — all scripts from Lesson 29 are now automated
- Walk through each job and why the schedule was chosen
- flock on long-running jobs (backup, rotation) but not on quick ones (disk alert)
- The PATH and MAILTO at the top apply to all jobs
- This is a real production server crontab

### Key Points to Hit
- This is what a professional server crontab looks like
- Every script has proper logging and output redirection
- Long-running jobs use flock to prevent overlap

---

## Segment 8: Debugging and Wrap-Up (5-7 minutes)

### What to Show
- Walk through the debugging checklist from the lesson
- Demo: create a deliberately broken cron job (wrong path) and debug it
  - Check cron log: `grep CRON /var/log/syslog`
  - Check the output log
  - Fix and verify
- Show the common failures table
- Clean up test cron entries

### What to Explain
- When cron fails silently, follow the debugging steps in order
- Most common issue: PATH differences between your shell and cron
- `env -i` test simulates cron's environment — if it fails there, fix the PATH
- Permissions: script must be executable, shebang must be correct
- Always check /var/log/syslog for CRON entries

### Key Points to Hit
- The debugging checklist saves hours of frustration
- `env -i` is the single best debugging technique for cron issues
- Summary: cron for recurring, at for one-time, systemd timers for modern setups
- This completes the scripting module — students now have tools, scripts, AND automation

---

## Technical Requirements
- VPS with cron installed and running
- atd service installed and running (`apt install at`)
- The scripts from Lesson 29 available (or create simple test scripts)
- Write access to /var/log and /opt/scripts (or adjust paths)
- systemd (standard on modern Linux)

## Common Mistakes to Avoid During Recording
- Not testing the cron job actually fires (wait the minute for the test job)
- Moving too fast through the five-field syntax — draw it out
- Not explaining the PATH issue clearly enough — this causes most cron failures
- Forgetting to show the syslog verification
- Not cleaning up test cron entries at the end
- Skipping the flock explanation — it's a critical production practice
