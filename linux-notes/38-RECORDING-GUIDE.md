# Recording Guide: Lesson 38 - Log Management

## Total Estimated Time: 45-55 minutes

---

## Segment 1: Introduction and Story (5 minutes)

### What to Show
- Show the log sources overview diagram
- Display the Hospital Records System story

### What to Explain
- Why logs matter: debugging, auditing, security
- The dual problem: need logs for debugging, but unmanaged logs kill servers
- Tell the Hospital Records System story
- Map the analogy: patient charts=app logs, nurse station=access logs, ER log=error logs

### Talking Points
- "Logs are the black box of your server"
- "A full disk from unmanaged logs can bring down your entire server"
- "Two skills: reading logs efficiently and managing log lifecycle"

---

## Segment 2: The /var/log/ Directory (8 minutes)

### What to Show
- `ls -la /var/log/` - show all the log files
- Open key log files: syslog, auth.log, kern.log
- Show application-specific log directories (nginx, postgresql)

### What to Explain
- Walk through each important log file and what it contains
- The difference between text logs and binary logs (wtmp, btmp, lastlog)
- How to read binary logs: `last`, `lastb`, `lastlog`
- Show rotated logs: auth.log.1, auth.log.2.gz

### Demo Steps
1. `ls -la /var/log/`
2. `sudo tail -20 /var/log/syslog`
3. `sudo tail -20 /var/log/auth.log` - show SSH login entries
4. `sudo grep "Failed password" /var/log/auth.log | tail -5`
5. `last | head -10` - show login history
6. `dmesg | tail -10` - show kernel messages
7. Show rotated logs: `ls -la /var/log/auth.log*`

---

## Segment 3: journalctl Deep Dive (15 minutes)

### What to Show
- Basic journalctl usage
- Filtering by service, time, and priority
- Output formats
- Managing journal size

### What to Explain
- journalctl is the modern replacement for reading log files directly
- How systemd journal works vs traditional syslog
- Each filter option with practical examples
- When to use journalctl vs reading /var/log files directly

### Demo Steps
1. `journalctl -r -n 20` - recent logs
2. `journalctl -u nginx -n 20` - Nginx logs
3. `journalctl -u sshd --since "1 hour ago"` - SSH logs
4. `journalctl -p err --since today` - today's errors
5. `journalctl -u nginx -o json-pretty -n 1` - JSON output
6. `journalctl -f` - follow in real time (make a request, see it appear)
7. `journalctl -b -1` - previous boot logs
8. `journalctl --disk-usage` - show journal size
9. `sudo journalctl --vacuum-size=200M` - clean up

### Important Demo: Finding Why a Service Failed
1. Stop nginx deliberately (introduce a config error)
2. `sudo systemctl restart nginx` - it fails
3. `journalctl -u nginx -n 20` - show the error message
4. Fix the error and restart
5. "This is the pattern you will use every time a service fails"

---

## Segment 4: logrotate Configuration (12 minutes)

### What to Show
- Main logrotate.conf
- Per-application configs in /etc/logrotate.d/
- Create a custom logrotate config
- Test with dry run and force rotation

### What to Explain
- What logrotate does: rotate, compress, delete on a schedule
- Show the rotation diagram from the lesson
- Walk through each directive: daily, rotate, compress, delaycompress
- The postrotate script: why applications need to be signaled
- copytruncate vs create: when to use each
- The difference between dry run (-d) and force (-f)

### Demo Steps
1. `sudo cat /etc/logrotate.conf` - main config
2. `sudo cat /etc/logrotate.d/nginx` - Nginx rotation config
3. `ls -la /var/log/nginx/` - show rotated files
4. Create a custom config: `sudo nano /etc/logrotate.d/myapp`
5. Write the config step by step, explaining each line
6. `sudo logrotate -d /etc/logrotate.d/myapp` - dry run
7. Create a sample log file to test with
8. `sudo logrotate -f /etc/logrotate.d/myapp` - force rotation
9. Show the rotated file: `ls -la /var/log/myapp/`
10. Run force again to show the compression: .gz file created

---

## Segment 5: syslog and logger (5 minutes)

### What to Show
- The rsyslog configuration
- Using the `logger` command
- Custom facility routing

### What to Explain
- How syslog protocol works: facility + severity
- The facility.severity syntax in rsyslog.conf
- Using local0-7 facilities for custom applications
- The `logger` command for sending messages from scripts

### Demo Steps
1. `sudo cat /etc/rsyslog.conf | head -40` - show config
2. `logger "Test message from terminal"`
3. `sudo tail -1 /var/log/syslog` - show the message
4. `logger -p local0.err -t myapp "Database connection failed"`
5. Show how to route local0 to a custom file

---

## Segment 6: Log Analysis Patterns (5 minutes)

### What to Show
- Find failed SSH attempts with grep and awk
- Analyze Nginx status codes
- Check disk usage from logs

### What to Explain
- Common one-liners for log analysis
- How to combine grep, awk, sort, uniq for log parsing
- Monitoring log directory sizes to catch runaway growth

### Demo Steps
1. Count failed SSH attempts by IP: the grep + awk pipeline
2. Top Nginx status codes: awk + sort + uniq
3. `sudo du -sh /var/log/` - total log usage
4. Find largest log files: find + du + sort

---

## Segment 7: Wrap-Up (3 minutes)

### What to Show
- Summary of key commands on screen
- Quick reference table

### What to Explain
- The three tools: journalctl (systemd), /var/log (files), logrotate (management)
- Daily practice: always check logs when something fails
- Next lesson: monitoring basics with htop, vmstat, iostat

### Quick Reference
```bash
journalctl -u nginx -n 50          # Service logs
journalctl -p err --since today    # Today's errors
sudo logrotate -d /etc/logrotate.d/myapp  # Test rotation
sudo du -sh /var/log/              # Log disk usage
```

---

## Technical Setup Notes

- Have multiple services running (nginx, postgresql, sshd) to show various log sources
- Generate some log activity before recording (failed SSH attempts, web requests)
- Create sample application logs in /var/log/myapp/ for logrotate demo
- Ensure logrotate is installed and running
- Have a large-ish log file for the logrotate compression demo

## Common Recording Mistakes to Avoid

- Do not forget `sudo` when reading log files (most are root-owned)
- When demonstrating journalctl, use --no-pager or -n to avoid getting stuck in a pager
- Show the output of every command - do not just type and move on
- When creating logrotate configs, explain each directive as you write it
- The most impactful demo: service fails -> journalctl shows why -> fix -> restart. Do this live.
