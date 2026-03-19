# Lesson 38: Log Management

## Topic
Managing system and application logs using journalctl, understanding /var/log/ directory structure, configuring logrotate for automatic log rotation, and working with syslog/rsyslog.

---

## WHY THIS MATTERS

Logs are the black box of your server. When something goes wrong -- and it will -- logs are the first place you look. A service crashed at 3 AM? The logs tell you why. A user reports an error? The logs show exactly what happened. A security breach is suspected? The logs reveal the attacker's trail.

But logs are also a ticking time bomb. Left unmanaged, they grow until they consume all available disk space. A full disk brings down not just logging but the entire server: databases cannot write, applications cannot function, even SSH can fail.

Log management is the discipline of collecting logs for debugging and auditing while preventing them from destroying your server. Every DevOps engineer must know how to read logs, search them efficiently, and configure automatic rotation and cleanup.

---

## Story: The Hospital Records System

Imagine a large hospital with thousands of patients. Every interaction is documented:

- **Patient charts** (application logs) - What happened to each patient: symptoms, diagnosis, treatment, medications
- **Nurse station logs** (access logs) - Who entered which room, when, and for how long
- **Emergency room log** (error logs) - Critical incidents, code blues, trauma arrivals
- **Pharmacy records** (audit logs) - Every medication dispensed, who authorized it

Now imagine if the hospital never archived old records. The filing rooms would overflow. Doctors could not find current patient charts buried under decades of old records. Critical information would be lost in the noise.

The hospital solves this with a records management system:
- **Current records** stay in active filing cabinets (current logs)
- **Recent records** are compressed and stored in a nearby archive (compressed logs)
- **Old records** are moved to offsite storage (log archival)
- **Ancient records** are destroyed per retention policy (log deletion)

That is exactly what logrotate does for your server. And journalctl is the search system that lets you find exactly the record you need, instantly.

---

## Log Sources Overview

```mermaid
graph TD
    A[System Logs] --> B[journalctl<br/>systemd journal]
    A --> C[/var/log/<br/>Traditional log files]

    B --> B1[All systemd service logs]
    B --> B2[Kernel messages]
    B --> B3[Boot messages]

    C --> C1[syslog / messages]
    C --> C2[auth.log]
    C --> C3[kern.log]
    C --> C4[nginx/access.log]
    C --> C5[postgresql/main.log]
    C --> C6[dpkg.log]
    C --> C7[fail2ban.log]

    D[logrotate] --> C
    D --> D1[Compress old logs]
    D --> D2[Delete ancient logs]
    D --> D3[Create new log files]

    style A fill:#3498db,stroke:#2980b9,color:#fff
    style B fill:#2ecc71,stroke:#27ae60,color:#fff
    style C fill:#e67e22,stroke:#d35400,color:#fff
    style D fill:#9b59b6,stroke:#8e44ad,color:#fff
```

---

## The /var/log/ Directory

```bash
ls -la /var/log/
```

### Key Log Files

| File/Directory | Content | Managed By |
|---------------|---------|------------|
| `/var/log/syslog` | General system messages | rsyslog |
| `/var/log/auth.log` | Authentication events (login, sudo, SSH) | rsyslog |
| `/var/log/kern.log` | Kernel messages | rsyslog |
| `/var/log/dpkg.log` | Package installation/removal | dpkg |
| `/var/log/apt/` | APT package manager logs | apt |
| `/var/log/nginx/` | Nginx access and error logs | nginx |
| `/var/log/postgresql/` | PostgreSQL logs | postgresql |
| `/var/log/fail2ban.log` | fail2ban activity | fail2ban |
| `/var/log/ufw.log` | UFW firewall logs | ufw |
| `/var/log/cron.log` | Cron job execution logs | cron |
| `/var/log/boot.log` | Boot process messages | systemd |
| `/var/log/dmesg` | Kernel ring buffer (hardware/driver) | kernel |
| `/var/log/wtmp` | Login history (binary, use `last`) | login |
| `/var/log/btmp` | Failed login attempts (binary, use `lastb`) | login |
| `/var/log/lastlog` | Last login for each user (binary, use `lastlog`) | login |

### Reading Log Files

```bash
# View the last 50 lines of syslog
sudo tail -50 /var/log/syslog

# Follow syslog in real time
sudo tail -f /var/log/syslog

# Search for errors in auth.log
sudo grep "Failed password" /var/log/auth.log

# View login history
last

# View failed login attempts
sudo lastb | head -20

# View kernel messages
dmesg | tail -30
```

---

## journalctl - The Modern Log Tool

journalctl is the command for querying the systemd journal. It provides powerful filtering, searching, and output formatting for all systemd-managed services.

### SYNTAX

```
journalctl [options] [matches]
```

### Basic Usage

```bash
# View all logs (newest at bottom)
journalctl

# View logs in reverse (newest first)
journalctl -r

# Follow logs in real time (like tail -f)
journalctl -f

# Show only the last 50 lines
journalctl -n 50

# View logs since last boot
journalctl -b

# View logs from previous boot
journalctl -b -1
```

### Filtering by Service

```bash
# Logs for a specific service
journalctl -u nginx
journalctl -u postgresql
journalctl -u sshd

# Follow a specific service
journalctl -u nginx -f

# Multiple services
journalctl -u nginx -u postgresql
```

### Filtering by Time

```bash
# Logs since a specific time
journalctl --since "2026-03-19 10:00:00"

# Logs in a time range
journalctl --since "2026-03-19 10:00" --until "2026-03-19 12:00"

# Logs from the last hour
journalctl --since "1 hour ago"

# Logs from today
journalctl --since today

# Logs from yesterday
journalctl --since yesterday --until today
```

### Filtering by Priority

```bash
# Only errors and above (0=emerg, 1=alert, 2=crit, 3=err, 4=warning, 5=notice, 6=info, 7=debug)
journalctl -p err

# Warnings and above
journalctl -p warning

# Critical only
journalctl -p crit

# Range
journalctl -p warning..err
```

### Priority Levels

| Level | Name | Description |
|-------|------|-------------|
| 0 | `emerg` | System is unusable |
| 1 | `alert` | Immediate action required |
| 2 | `crit` | Critical conditions |
| 3 | `err` | Error conditions |
| 4 | `warning` | Warning conditions |
| 5 | `notice` | Normal but significant |
| 6 | `info` | Informational messages |
| 7 | `debug` | Debug messages |

### Output Formats

```bash
# Short format (default)
journalctl -u nginx --no-pager

# Verbose format (all fields)
journalctl -u nginx -o verbose

# JSON format
journalctl -u nginx -o json

# JSON pretty-printed
journalctl -u nginx -o json-pretty

# Just the message text
journalctl -u nginx -o cat
```

### FLAGS Reference

| Flag | Description |
|------|-------------|
| `-u unit` | Filter by systemd unit (service) |
| `-f` | Follow in real time (like tail -f) |
| `-n N` | Show last N entries |
| `-r` | Reverse order (newest first) |
| `-b [N]` | Logs from boot N (0=current, -1=previous) |
| `-p priority` | Filter by priority level |
| `--since "time"` | Show entries since time |
| `--until "time"` | Show entries until time |
| `-o format` | Output format (short, verbose, json, cat) |
| `--no-pager` | Do not pipe through pager |
| `-k` | Kernel messages only (same as `dmesg`) |
| `--disk-usage` | Show journal disk usage |
| `--vacuum-size=500M` | Reduce journal to 500MB |
| `--vacuum-time=30d` | Remove entries older than 30 days |
| `_PID=1234` | Filter by process ID |
| `_UID=1000` | Filter by user ID |

### OUTPUT (journalctl -u nginx -n 5)

```
Mar 19 10:00:00 server systemd[1]: Starting A high performance web server and a reverse proxy server...
Mar 19 10:00:00 server systemd[1]: Started A high performance web server and a reverse proxy server.
Mar 19 10:15:30 server systemd[1]: Reloading A high performance web server and a reverse proxy server...
Mar 19 10:15:30 server systemd[1]: Reloaded A high performance web server and a reverse proxy server.
Mar 19 10:30:00 server nginx[1236]: 2026/03/19 10:30:00 [error] 1237#1237: *15 open() "/var/www/html/missing.html" failed
```

---

## Managing Journal Size

```bash
# Check how much disk space the journal uses
journalctl --disk-usage

# Reduce journal to 500MB
sudo journalctl --vacuum-size=500M

# Remove entries older than 2 weeks
sudo journalctl --vacuum-time=2weeks

# Configure permanent size limit
sudo nano /etc/systemd/journald.conf
```

```ini
[Journal]
SystemMaxUse=500M
SystemKeepFree=1G
MaxRetentionSec=1month
```

```bash
# Restart journald to apply
sudo systemctl restart systemd-journald
```

---

## logrotate

### What is logrotate?

logrotate is a utility that automates the rotation, compression, and deletion of log files. Without it, log files grow indefinitely until they fill your disk.

### How logrotate Works

```mermaid
graph LR
    A["app.log<br/>(current, 50MB)"] -->|rotate| B["app.log.1<br/>(previous)"]
    B -->|compress| C["app.log.2.gz<br/>(compressed)"]
    C -->|age out| D["app.log.3.gz"]
    D -->|delete| E["Deleted<br/>(past retention)"]

    style A fill:#2ecc71,stroke:#27ae60,color:#fff
    style B fill:#3498db,stroke:#2980b9,color:#fff
    style C fill:#f39c12,stroke:#e67e22,color:#fff
    style D fill:#e67e22,stroke:#d35400,color:#fff
    style E fill:#e74c3c,stroke:#c0392b,color:#fff
```

### Configuration Files

| File | Purpose |
|------|---------|
| `/etc/logrotate.conf` | Main configuration |
| `/etc/logrotate.d/` | Per-application configurations |

### Main Configuration

```bash
sudo cat /etc/logrotate.conf
```

```
# Rotate logs weekly
weekly

# Keep 4 weeks of old logs
rotate 4

# Create new log files after rotation
create

# Compress rotated logs
compress

# Don't rotate empty logs
notifempty

# Include per-application configs
include /etc/logrotate.d
```

### Creating a Custom logrotate Config

```bash
sudo nano /etc/logrotate.d/myapp
```

```
/var/log/myapp/*.log {
    daily                   # Rotate daily
    rotate 14               # Keep 14 rotated logs
    compress                # Compress rotated logs with gzip
    delaycompress           # Don't compress the most recent rotated log
    missingok               # Don't error if log file is missing
    notifempty              # Don't rotate if empty
    create 0640 www-data www-data   # Create new log with these permissions
    sharedscripts           # Run scripts once, not per log file

    postrotate
        # Reload the application to open new log file
        systemctl reload myapp > /dev/null 2>&1 || true
    endscript
}
```

### Nginx logrotate Configuration

```bash
sudo cat /etc/logrotate.d/nginx
```

```
/var/log/nginx/*.log {
    daily
    rotate 14
    compress
    delaycompress
    missingok
    notifempty
    create 0640 www-data adm
    sharedscripts

    postrotate
        if [ -d /run/systemd/system ]; then
            systemctl reload nginx > /dev/null 2>&1 || true
        else
            [ -f /var/run/nginx.pid ] && kill -USR1 $(cat /var/run/nginx.pid)
        fi
    endscript
}
```

### logrotate Directives

| Directive | Description |
|-----------|-------------|
| `daily` / `weekly` / `monthly` | Rotation frequency |
| `rotate N` | Keep N rotated files |
| `compress` | Compress rotated files (gzip) |
| `delaycompress` | Delay compression by one rotation |
| `missingok` | Ignore missing log files |
| `notifempty` | Skip rotation if log is empty |
| `create mode owner group` | Create new log file with specified attributes |
| `copytruncate` | Copy log then truncate (for apps that cannot reopen) |
| `sharedscripts` | Run postrotate/prerotate once for all matching files |
| `postrotate ... endscript` | Commands to run after rotation |
| `prerotate ... endscript` | Commands to run before rotation |
| `maxsize 100M` | Rotate if size exceeds this, regardless of schedule |
| `minsize 10M` | Only rotate if at least this size |
| `maxage 30` | Remove rotated logs older than N days |
| `dateext` | Use date extension instead of numbers |
| `dateformat -%Y%m%d` | Date format for dateext |

### Testing logrotate

```bash
# Dry run (see what would happen)
sudo logrotate -d /etc/logrotate.d/myapp

# Force rotation (for testing)
sudo logrotate -f /etc/logrotate.d/myapp

# Run all logrotate configs
sudo logrotate /etc/logrotate.conf

# Verbose output
sudo logrotate -v /etc/logrotate.conf
```

### SYNTAX

```
sudo logrotate [options] <config_file>
```

### FLAGS

| Flag | Description |
|------|-------------|
| `-d` | Debug/dry run (show what would happen) |
| `-f` | Force rotation |
| `-v` | Verbose output |
| `-s statefile` | Use alternate state file |

### OUTPUT (logrotate -d)

```
reading config file /etc/logrotate.d/myapp
Allocating hash table for state file, size 64 entries

Handling 1 logs

rotating pattern: /var/log/myapp/*.log  after 1 days (14 rotations)
empty log files are not rotated, old logs are removed
considering log /var/log/myapp/app.log
  log needs rotating
rotating log /var/log/myapp/app.log, log->rotateCount is 14
dateext suffix '-20260319'
...
```

---

## syslog and rsyslog

### What is syslog?

syslog is the standard logging protocol on Unix/Linux systems. rsyslog is the most common implementation on modern distributions.

### rsyslog Configuration

```bash
sudo nano /etc/rsyslog.conf
```

### Facility and Severity

```
facility.severity    action
```

### Facilities

| Facility | Description |
|----------|-------------|
| `auth` | Authentication (login, sudo) |
| `authpriv` | Private authentication messages |
| `cron` | Cron daemon |
| `daemon` | System daemons |
| `kern` | Kernel messages |
| `mail` | Mail system |
| `syslog` | Syslog internal |
| `user` | User-level messages |
| `local0-7` | Locally defined (for custom apps) |

### Severity Levels

| Level | Name | Description |
|-------|------|-------------|
| 0 | `emerg` | System is unusable |
| 1 | `alert` | Immediate action needed |
| 2 | `crit` | Critical condition |
| 3 | `err` | Error condition |
| 4 | `warning` | Warning |
| 5 | `notice` | Normal but significant |
| 6 | `info` | Informational |
| 7 | `debug` | Debug |

### rsyslog Rules Example

```
# Log all auth messages to auth.log
auth,authpriv.*          /var/log/auth.log

# Log all messages except auth to syslog
*.*;auth,authpriv.none   /var/log/syslog

# Log kernel messages
kern.*                   /var/log/kern.log

# Log emergency messages to all users
*.emerg                  :omusrmsg:*

# Custom application logging
local0.*                 /var/log/myapp.log
```

### Sending Application Logs to syslog

```bash
# From the command line
logger "This is a test message"
logger -p local0.info "Application started successfully"
logger -p local0.err "Database connection failed"
logger -t myapp "Custom tag message"

# Verify
sudo tail -1 /var/log/syslog
```

### SYNTAX

```
logger [options] "message"
```

### FLAGS

| Flag | Description |
|------|-------------|
| `-p facility.severity` | Set priority |
| `-t tag` | Set message tag |
| `-i` | Include PID in message |
| `-s` | Also log to stderr |

---

## Log Analysis Patterns

### Finding Failed SSH Attempts

```bash
# Count failed SSH attempts per IP
sudo grep "Failed password" /var/log/auth.log | \
    awk '{print $(NF-3)}' | sort | uniq -c | sort -rn | head -10
```

### Finding Nginx Errors

```bash
# Most common Nginx errors
sudo awk '{print $9}' /var/log/nginx/access.log | sort | uniq -c | sort -rn | head -10

# 404 errors
sudo grep '" 404 ' /var/log/nginx/access.log | awk '{print $7}' | sort | uniq -c | sort -rn | head -10
```

### Monitoring Disk Usage by Logs

```bash
# Total log directory size
sudo du -sh /var/log/

# Largest log files
sudo find /var/log -type f -name "*.log" -exec du -sh {} \; | sort -rh | head -10

# Files modified in the last hour (actively growing)
sudo find /var/log -type f -mmin -60 -exec ls -lh {} \;
```

---

## Key Takeaways

1. **Logs are your primary debugging tool.** When a service fails, `journalctl -u servicename` is always the first command you run.

2. **journalctl is more powerful than tail -f.** It supports filtering by service, time, priority, and output format. Learn its flags and use them daily.

3. **/var/log/ contains traditional log files** that many applications still write to directly. Know where each service logs.

4. **logrotate prevents disk exhaustion.** Without it, logs grow forever. Configure rotation for every application that writes log files.

5. **delaycompress is important.** It keeps the most recent rotated log uncompressed for easy debugging. The one before that gets compressed.

6. **postrotate scripts are essential** for applications that hold log file handles open. After rotation, the application must be signaled to open the new file.

7. **Use copytruncate** for applications that cannot be signaled to reopen their log file. It copies the log and then truncates the original.

8. **Set journal size limits** in journald.conf. The journal can grow large and consume significant disk space.

9. **syslog facilities** (local0-7) let you route custom application logs to dedicated files. Use them instead of writing directly to files.

10. **Regular log review is a security practice.** Check auth.log for failed logins, check application logs for errors, and check disk usage to ensure logrotate is working. Automate these checks with the health check script from Lesson 31.
