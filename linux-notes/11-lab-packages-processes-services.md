# File 11: Lab — Packages, Processes & Services (Hands-On)

**Topic:** Installing software, managing running processes, and creating custom systemd services

**WHY THIS MATTERS:** In production, you don't just write code — you deploy it. That means installing dependencies, monitoring what's running, and ensuring your applications start automatically after reboots. This lab gives you the muscle memory for all three.

---

## Story: The Restaurant Kitchen

Imagine you're the head chef of a busy restaurant in Bengaluru. Your kitchen has three critical responsibilities:

**Stocking ingredients (Package Management):** You don't grow your own tomatoes — you get them from trusted suppliers (repositories). Sometimes you need a specific brand of olive oil (a specific package version). You keep an inventory list (package database) and regularly check for fresher stock (updates). If a supplier sends spoiled goods, you remove them immediately (uninstall).

**Managing the cooking stations (Process Management):** During dinner rush, you have 15 burners going simultaneously. You need to know which dish is on which burner, how long it's been cooking, and whether any station is burning food (consuming too many resources). Sometimes you need to kill a dish that's gone wrong, or pause one to prioritize a VIP order.

**The opening and closing routine (Service Management):** Every morning, the ovens must preheat, the ventilation must start, and the POS system must boot up — all automatically, in the right order. If the ventilation fails, the kitchen can't operate. This is exactly what systemd does for your Linux server: it manages which services start, in what order, and what happens when they fail.

---

## Section 1: Package Management with APT (Debian/Ubuntu)

### Understanding the Package System

```
SYNTAX: apt [command] [options] [package-name]
```

### 1.1 Update the Package Index

Before installing anything, always refresh your local package database.

```bash
SYNTAX:
  sudo apt update

FLAGS:
  (none commonly used — just run it)

EXPECTED OUTPUT:
  Hit:1 http://archive.ubuntu.com/ubuntu jammy InRelease
  Hit:2 http://archive.ubuntu.com/ubuntu jammy-updates InRelease
  Hit:3 http://security.ubuntu.com/ubuntu jammy-security InRelease
  Reading package lists... Done
  Building dependency tree... Done
  Reading state information... Done
  15 packages can be upgraded. Run 'apt list --upgradable' to see them.
```

### 1.2 Search for Packages

```bash
SYNTAX:
  apt search <keyword>

EXAMPLE:
  apt search nginx

EXPECTED OUTPUT:
  Sorting... Done
  Full Text Search... Done
  nginx/jammy-updates 1.18.0-6ubuntu14.4 amd64
    small, powerful, scalable web/proxy server
  nginx-common/jammy-updates 1.18.0-6ubuntu14.4 all
    small, powerful, scalable web/proxy server - common files
  nginx-core/jammy-updates 1.18.0-6ubuntu14.4 amd64
    nginx web/proxy server (standard version)
```

### 1.3 Get Package Info (Before Installing)

```bash
SYNTAX:
  apt show <package-name>

EXAMPLE:
  apt show nginx

EXPECTED OUTPUT:
  Package: nginx
  Version: 1.18.0-6ubuntu14.4
  Priority: optional
  Section: web
  Origin: Ubuntu
  Maintainer: Ubuntu Developers <ubuntu-devel-discuss@lists.ubuntu.com>
  Installed-Size: 44.3 kB
  Depends: nginx-core (<< 1.18.0-6ubuntu14.4.1~) | nginx-full ...
  Description: small, powerful, scalable web/proxy server
```

### 1.4 Install a Package

```bash
SYNTAX:
  sudo apt install <package-name>
  sudo apt install <package1> <package2> <package3>

FLAGS:
  -y          Assume yes to all prompts (non-interactive)
  --no-install-recommends   Install only required deps, skip recommended

EXAMPLE:
  sudo apt install -y htop tree nginx

EXPECTED OUTPUT:
  Reading package lists... Done
  Building dependency tree... Done
  The following NEW packages will be installed:
    htop nginx nginx-common nginx-core tree
  0 upgraded, 5 newly installed, 0 to remove and 12 not upgraded.
  Need to get 1,245 kB of archives.
  After this operation, 4,567 kB of additional disk space will be used.
  Get:1 http://archive.ubuntu.com/ubuntu jammy/universe amd64 htop amd64 3.1.2 [134 kB]
  ...
  Setting up htop (3.1.2-1) ...
  Setting up nginx (1.18.0-6ubuntu14.4) ...
```

### 1.5 Remove a Package

```bash
SYNTAX:
  sudo apt remove <package-name>       # Remove but keep config files
  sudo apt purge <package-name>        # Remove everything including configs
  sudo apt autoremove                  # Remove orphaned dependencies

EXAMPLE:
  sudo apt purge -y nginx
  sudo apt autoremove -y

EXPECTED OUTPUT (purge):
  Reading package lists... Done
  Building dependency tree... Done
  The following packages will be REMOVED:
    nginx* nginx-common* nginx-core*
  0 upgraded, 0 newly installed, 3 to remove and 12 not upgraded.
  Removing nginx (1.18.0-6ubuntu14.4) ...
  Purging configuration files for nginx-common (1.18.0-6ubuntu14.4) ...
```

### 1.6 List Installed Packages

```bash
SYNTAX:
  apt list --installed
  apt list --installed | grep <keyword>
  dpkg -l | grep <keyword>

EXAMPLE:
  apt list --installed | grep htop

EXPECTED OUTPUT:
  htop/jammy,now 3.1.2-1 amd64 [installed]
```

### 1.7 Upgrade All Packages

```bash
SYNTAX:
  sudo apt upgrade -y              # Safe upgrade (won't remove packages)
  sudo apt full-upgrade -y         # May remove packages to resolve conflicts
  sudo apt dist-upgrade -y         # Alias for full-upgrade

EXPECTED OUTPUT:
  Reading package lists... Done
  Building dependency tree... Done
  Calculating upgrade... Done
  The following packages will be upgraded:
    base-files curl libcurl4 ...
  12 upgraded, 0 newly installed, 0 to remove and 0 not upgraded.
  Need to get 5,678 kB of archives.
  ...
```

---

## Section 2: Package Management with YUM/DNF (RHEL/CentOS/Fedora)

### Quick Reference (Same concepts, different commands)

```bash
# Update package index
sudo dnf check-update           # equivalent to apt update

# Search
sudo dnf search nginx

# Install
sudo dnf install -y nginx

# Remove
sudo dnf remove nginx

# List installed
dnf list installed | grep nginx

# Upgrade all
sudo dnf upgrade -y

# Get info
dnf info nginx
```

### Comparison Table

```
| Task                  | APT (Debian/Ubuntu)         | DNF (RHEL/Fedora)          |
|-----------------------|-----------------------------|----------------------------|
| Update package list   | sudo apt update             | sudo dnf check-update      |
| Install package       | sudo apt install nginx      | sudo dnf install nginx     |
| Remove package        | sudo apt remove nginx       | sudo dnf remove nginx      |
| Purge (with configs)  | sudo apt purge nginx        | sudo dnf remove nginx      |
| Search                | apt search nginx            | dnf search nginx           |
| List installed        | apt list --installed        | dnf list installed         |
| Upgrade all           | sudo apt upgrade            | sudo dnf upgrade           |
| Clean cache           | sudo apt clean              | sudo dnf clean all         |
```

---

## Section 3: Process Management

### 3.1 Viewing Running Processes

```bash
SYNTAX:
  ps [options]

FLAGS:
  aux         Show all processes with details (BSD style)
  -ef         Show all processes (System V style)
  -u <user>   Show processes for specific user
  --forest    Show process tree

EXAMPLE:
  ps aux

EXPECTED OUTPUT:
  USER       PID %CPU %MEM    VSZ   RSS TTY   STAT START   TIME COMMAND
  root         1  0.0  0.1 169584 13296 ?     Ss   Mar14   0:07 /sbin/init
  root         2  0.0  0.0      0     0 ?     S    Mar14   0:00 [kthreadd]
  www-data  1234  0.5  2.1 456789 87654 ?     S    10:30   1:23 nginx: worker
  devops    5678  0.0  0.3  23456  6789 pts/0 Ss   11:00   0:00 -bash
  devops    9012  0.0  0.1  12345  2345 pts/0 R+   11:45   0:00 ps aux

COLUMN MEANINGS:
  USER    — Process owner
  PID     — Process ID (unique number)
  %CPU    — CPU usage percentage
  %MEM    — Memory usage percentage
  VSZ     — Virtual memory size (KB)
  RSS     — Resident (actual physical) memory (KB)
  TTY     — Terminal associated (? = no terminal / daemon)
  STAT    — Process state (S=sleeping, R=running, Z=zombie, T=stopped)
  START   — When process started
  TIME    — Total CPU time consumed
  COMMAND — The command that launched this process
```

### 3.2 Real-Time Process Monitoring

```bash
SYNTAX:
  top
  htop          # Better visual interface (install with: sudo apt install htop)

FLAGS (top):
  -d <seconds>    Update interval
  -u <user>       Show only processes for a user
  -p <PID>        Monitor specific PID

INTERACTIVE KEYS (inside top):
  q       Quit
  k       Kill a process (prompts for PID)
  M       Sort by memory
  P       Sort by CPU
  1       Show individual CPU cores
  h       Help

EXPECTED OUTPUT (top):
  top - 11:45:32 up 5 days,  3:22,  2 users,  load average: 0.15, 0.20, 0.18
  Tasks: 234 total,   1 running, 232 sleeping,   0 stopped,   1 zombie
  %Cpu(s):  2.3 us,  1.1 sy,  0.0 ni, 96.1 id,  0.3 wa,  0.0 hi,  0.2 si
  MiB Mem :   7953.4 total,   2345.6 free,   3456.7 used,   2151.1 buff/cache
  MiB Swap:   2048.0 total,   2048.0 free,      0.0 used.   4123.5 avail Mem

    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   1234 www-data  20   0  456789  87654  12345 S   2.3   1.1   1:23.45 nginx
   5678 mongodb   20   0  987654 234567  45678 S   1.5   2.9   5:43.21 mongod
```

### 3.3 Finding Specific Processes

```bash
SYNTAX:
  ps aux | grep <process-name>
  pgrep <process-name>
  pgrep -a <process-name>         # Show full command line

EXAMPLE:
  pgrep -a nginx

EXPECTED OUTPUT:
  1230 nginx: master process /usr/sbin/nginx
  1231 nginx: worker process
  1232 nginx: worker process
```

### 3.4 Killing Processes

```bash
SYNTAX:
  kill <PID>                  # Send SIGTERM (graceful shutdown)
  kill -9 <PID>               # Send SIGKILL (force kill — last resort!)
  kill -STOP <PID>            # Pause a process
  kill -CONT <PID>            # Resume a paused process
  killall <process-name>      # Kill all processes by name
  pkill <pattern>             # Kill by pattern match

COMMON SIGNALS:
  SIGTERM (15) — "Please shut down gracefully" (default)
  SIGKILL (9)  — "Die immediately, no cleanup" (dangerous!)
  SIGHUP  (1)  — "Reload your configuration"
  SIGSTOP (19) — "Pause / freeze"
  SIGCONT (18) — "Resume"

EXAMPLE:
  kill 1234

EXPECTED OUTPUT:
  (no output = success)

  # If the process doesn't stop:
  kill -9 1234
```

### 3.5 Background and Foreground Processes

```bash
SYNTAX:
  <command> &            # Run command in background
  jobs                   # List background jobs
  fg %<job-number>       # Bring job to foreground
  bg %<job-number>       # Resume stopped job in background
  Ctrl+Z                 # Suspend current foreground process

EXAMPLE:
  sleep 300 &
  jobs

EXPECTED OUTPUT:
  [1]+  Running                 sleep 300 &

  fg %1                  # Brings sleep to foreground
  # Press Ctrl+Z
  [1]+  Stopped                 sleep 300
  bg %1                  # Resumes in background
  [1]+  sleep 300 &
```

### 3.6 Checking What's Using a Port

```bash
SYNTAX:
  sudo lsof -i :<port>
  sudo ss -tlnp | grep <port>
  sudo netstat -tlnp | grep <port>

EXAMPLE:
  sudo lsof -i :80

EXPECTED OUTPUT:
  COMMAND   PID     USER   FD   TYPE DEVICE SIZE/OFF NODE NAME
  nginx    1230     root    6u  IPv4  23456      0t0  TCP *:http (LISTEN)
  nginx    1231 www-data    6u  IPv4  23456      0t0  TCP *:http (LISTEN)
```

---

## Section 4: systemd Service Management

### 4.1 Understanding systemd

systemd is the init system (PID 1) on modern Linux. It manages:
- Starting/stopping services
- Boot order and dependencies
- Logging (via journald)
- Timers (cron replacement)

### 4.2 Basic Service Commands

```bash
SYNTAX:
  sudo systemctl <action> <service-name>

ACTIONS:
  start       Start a service now
  stop        Stop a service now
  restart     Stop then start
  reload      Reload config without full restart (not all services support this)
  status      Show current state, recent logs
  enable      Start automatically at boot
  disable     Don't start at boot
  is-active   Check if running (returns "active" or "inactive")
  is-enabled  Check if enabled at boot

EXAMPLE:
  sudo systemctl status nginx

EXPECTED OUTPUT:
  * nginx.service - A high performance web server and a reverse proxy server
       Loaded: loaded (/lib/systemd/system/nginx.service; enabled; vendor preset: enabled)
       Active: active (running) since Mon 2025-03-14 10:30:00 IST; 5 days ago
         Docs: man:nginx(8)
      Process: 1229 ExecStartPre=/usr/sbin/nginx -t -q -g daemon on; ... (code=exited, status=0/SUCCESS)
     Main PID: 1230 (nginx)
        Tasks: 3 (limit: 9457)
       Memory: 12.3M
          CPU: 2min 34.567s
       CGroup: /system.slice/nginx.service
               ├─1230 "nginx: master process /usr/sbin/nginx ..."
               ├─1231 "nginx: worker process" "" "" ...
               └─1232 "nginx: worker process" "" "" ...

  Mar 14 10:30:00 server01 systemd[1]: Starting A high performance web server...
  Mar 14 10:30:00 server01 systemd[1]: Started A high performance web server...
```

### 4.3 Listing All Services

```bash
SYNTAX:
  systemctl list-units --type=service
  systemctl list-units --type=service --state=running
  systemctl list-unit-files --type=service        # Shows enabled/disabled

EXPECTED OUTPUT (list-units):
  UNIT                       LOAD   ACTIVE SUB     DESCRIPTION
  cron.service               loaded active running Regular background program processing
  nginx.service              loaded active running A high performance web server
  ssh.service                loaded active running OpenBSD Secure Shell server
  mongod.service             loaded active running MongoDB Database Server
  ...
```

### 4.4 Viewing Service Logs with journalctl

```bash
SYNTAX:
  journalctl -u <service-name>

FLAGS:
  -u <service>     Show logs for specific service
  -f               Follow (like tail -f)
  -n <number>      Show last N lines
  --since "time"   Show logs since a time
  --no-pager       Don't use less/more
  -p err           Show only errors and above

EXAMPLE:
  journalctl -u nginx -n 20

EXPECTED OUTPUT:
  Mar 19 10:30:00 server01 systemd[1]: Starting A high performance web server...
  Mar 19 10:30:00 server01 nginx[1229]: nginx: the configuration file syntax is ok
  Mar 19 10:30:00 server01 nginx[1229]: nginx: configuration file test is successful
  Mar 19 10:30:00 server01 systemd[1]: Started A high performance web server.
```

---

## Section 5: HANDS-ON LAB — Creating a Custom systemd Service

### Lab Goal

We'll create a simple Node.js (or shell) application, then manage it as a proper systemd service that:
- Starts automatically on boot
- Restarts if it crashes
- Logs to journald

### Step 1: Create the Application

```bash
# Create a directory for our app
sudo mkdir -p /opt/myapp

# Create a simple health-check server script
sudo tee /opt/myapp/healthcheck.sh > /dev/null << 'SCRIPT'
#!/bin/bash
# Simple HTTP health check responder
LOG_FILE="/var/log/myapp.log"
PORT=8080

echo "$(date): MyApp starting on port $PORT" >> "$LOG_FILE"

while true; do
    RESPONSE="HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\n\r\nOK - MyApp is healthy at $(date)"
    echo -e "$RESPONSE" | nc -l -p "$PORT" -q 1 2>/dev/null || true
    echo "$(date): Served health check request" >> "$LOG_FILE"
done
SCRIPT

# Make it executable
sudo chmod +x /opt/myapp/healthcheck.sh

# Verify
ls -la /opt/myapp/healthcheck.sh

EXPECTED OUTPUT:
  -rwxr-xr-x 1 root root 412 Mar 19 11:00 /opt/myapp/healthcheck.sh
```

### Step 2: Create a Dedicated Service User

```bash
SYNTAX:
  sudo useradd --system --no-create-home --shell /usr/sbin/nologin <username>

EXAMPLE:
  sudo useradd --system --no-create-home --shell /usr/sbin/nologin myapp

FLAGS:
  --system           Create a system user (no aging, UID below 1000)
  --no-create-home   Don't create /home/myapp
  --shell /usr/sbin/nologin   Prevent interactive login (security!)

EXPECTED OUTPUT:
  (no output = success)

# Verify
id myapp

EXPECTED OUTPUT:
  uid=998(myapp) gid=998(myapp) groups=998(myapp)
```

### Step 3: Set Permissions

```bash
sudo chown -R myapp:myapp /opt/myapp
sudo touch /var/log/myapp.log
sudo chown myapp:myapp /var/log/myapp.log

ls -la /opt/myapp/
EXPECTED OUTPUT:
  drwxr-xr-x 2 myapp myapp 4096 Mar 19 11:00 .
  -rwxr-xr-x 1 myapp myapp  412 Mar 19 11:00 healthcheck.sh

ls -la /var/log/myapp.log
EXPECTED OUTPUT:
  -rw-r--r-- 1 myapp myapp 0 Mar 19 11:00 /var/log/myapp.log
```

### Step 4: Write the systemd Unit File

```bash
sudo tee /etc/systemd/system/myapp.service > /dev/null << 'UNIT'
[Unit]
Description=MyApp Health Check Service
Documentation=https://example.com/myapp
After=network.target
Wants=network.target

[Service]
Type=simple
User=myapp
Group=myapp
WorkingDirectory=/opt/myapp
ExecStart=/opt/myapp/healthcheck.sh
Restart=on-failure
RestartSec=5
StandardOutput=journal
StandardError=journal
SyslogIdentifier=myapp

# Security hardening
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=/var/log/myapp.log

[Install]
WantedBy=multi-user.target
UNIT

# Verify the file
cat /etc/systemd/system/myapp.service
```

### Understanding the Unit File

```
[Unit] Section:
  Description    — Human-readable name (shows in systemctl status)
  After          — Start AFTER these services (ordering)
  Wants          — Weak dependency (don't fail if network is missing)

[Service] Section:
  Type=simple    — The process started by ExecStart IS the service
  User/Group     — Run as this user (not root!)
  ExecStart      — The command to run
  Restart        — When to restart: on-failure, always, on-abnormal
  RestartSec     — Wait N seconds before restarting
  StandardOutput — Where stdout goes: journal = journald
  NoNewPrivileges — Security: can't escalate privileges
  ProtectSystem  — Security: mount / as read-only (strict = strongest)
  ProtectHome    — Security: /home is inaccessible
  ReadWritePaths — Exceptions to ProtectSystem

[Install] Section:
  WantedBy=multi-user.target — Enable at normal boot (runlevel 3)
```

### Step 5: Start and Enable the Service

```bash
# Reload systemd to pick up the new unit file
sudo systemctl daemon-reload

# Start the service
sudo systemctl start myapp

# Check status
sudo systemctl status myapp

EXPECTED OUTPUT:
  * myapp.service - MyApp Health Check Service
       Loaded: loaded (/etc/systemd/system/myapp.service; disabled; vendor preset: enabled)
       Active: active (running) since Thu 2025-03-19 11:05:00 IST; 5s ago
         Docs: https://example.com/myapp
     Main PID: 12345 (healthcheck.sh)
        Tasks: 2 (limit: 9457)
       Memory: 1.2M
          CPU: 10ms
       CGroup: /system.slice/myapp.service
               ├─12345 /bin/bash /opt/myapp/healthcheck.sh
               └─12346 nc -l -p 8080 -q 1

# Enable at boot
sudo systemctl enable myapp

EXPECTED OUTPUT:
  Created symlink /etc/systemd/system/multi-user.target.wants/myapp.service
    → /etc/systemd/system/myapp.service
```

### Step 6: Test the Service

```bash
# Test the health endpoint
curl http://localhost:8080

EXPECTED OUTPUT:
  OK - MyApp is healthy at Thu Mar 19 11:06:00 IST 2025

# Check logs
journalctl -u myapp -n 10

# Test crash recovery — kill the process and watch it restart
sudo kill $(pgrep -f healthcheck.sh | head -1)
sleep 6    # RestartSec=5, so wait a bit
sudo systemctl status myapp

EXPECTED OUTPUT:
  Active: active (running) since Thu 2025-03-19 11:06:06 IST; 1s ago
  # Notice the start time changed — it auto-restarted!
```

### Step 7: Clean Up (After Lab)

```bash
sudo systemctl stop myapp
sudo systemctl disable myapp
sudo rm /etc/systemd/system/myapp.service
sudo systemctl daemon-reload
sudo userdel myapp
sudo rm -rf /opt/myapp
sudo rm /var/log/myapp.log
echo "Cleanup complete"
```

---

## Section 6: Practice Exercises

### Exercise 1: Package Exploration

```bash
# 1. Update your package list
sudo apt update

# 2. Search for packages related to "monitoring"
apt search monitoring | head -20

# 3. Install 'nmon' (a monitoring tool)
sudo apt install -y nmon

# 4. Run it briefly
nmon    # Press 'c' for CPU, 'm' for memory, 'q' to quit

# 5. Find out what files the package installed
dpkg -L nmon

EXPECTED OUTPUT:
  /.
  /usr
  /usr/bin
  /usr/bin/nmon
  /usr/share
  /usr/share/doc
  /usr/share/doc/nmon
  /usr/share/doc/nmon/copyright
  /usr/share/man
  /usr/share/man/man1
  /usr/share/man/man1/nmon.1.gz

# 6. Remove nmon
sudo apt purge -y nmon && sudo apt autoremove -y
```

### Exercise 2: Process Detective

```bash
# 1. Start three background processes
sleep 1000 &
sleep 2000 &
sleep 3000 &

# 2. List your jobs
jobs

EXPECTED OUTPUT:
  [1]   Running                 sleep 1000 &
  [2]-  Running                 sleep 2000 &
  [3]+  Running                 sleep 3000 &

# 3. Find them with ps
ps aux | grep "sleep [0-9]"

# 4. Kill just the middle one by PID
kill %2

# 5. Verify it's gone
jobs

EXPECTED OUTPUT:
  [1]   Running                 sleep 1000 &
  [2]-  Terminated              sleep 2000
  [3]+  Running                 sleep 3000 &

# 6. Kill all remaining sleep processes
killall sleep
```

### Exercise 3: Service Investigation

```bash
# 1. List all running services
systemctl list-units --type=service --state=running

# 2. Pick SSH and investigate
systemctl status ssh

# 3. Check if it's enabled at boot
systemctl is-enabled ssh

# 4. View recent SSH logs
journalctl -u ssh -n 20 --no-pager

# 5. Find the unit file location
systemctl show ssh -p FragmentPath

EXPECTED OUTPUT:
  FragmentPath=/lib/systemd/system/ssh.service

# 6. Read the unit file
cat /lib/systemd/system/ssh.service
```

---

## Section 7: Combining It All — Real-World Scenario

### Scenario: Deploy and Manage a Web Application

```bash
# Step 1: Install the web server
sudo apt update && sudo apt install -y nginx

# Step 2: Verify the process is running
ps aux | grep nginx
sudo systemctl status nginx

# Step 3: Check what port it's using
sudo ss -tlnp | grep nginx

EXPECTED OUTPUT:
  LISTEN  0  511  0.0.0.0:80  0.0.0.0:*  users:(("nginx",pid=1230,fd=6))

# Step 4: Test the web server
curl -I http://localhost

EXPECTED OUTPUT:
  HTTP/1.1 200 OK
  Server: nginx/1.18.0 (Ubuntu)
  ...

# Step 5: View nginx logs
journalctl -u nginx -n 5
sudo tail -5 /var/log/nginx/access.log

# Step 6: Reload after config change (without downtime)
sudo nginx -t                  # Test config first!
sudo systemctl reload nginx    # Apply changes

# Step 7: Monitor resource usage
top -p $(pgrep -d',' nginx)    # Watch nginx processes in top
```

---

## Section 8: Quick Reference Cheat Sheet

```
╔══════════════════════════════════════════════════════════════╗
║                    PACKAGES                                  ║
╠══════════════════════════════════════════════════════════════╣
║  sudo apt update              Refresh package index          ║
║  sudo apt install -y <pkg>    Install package                ║
║  sudo apt remove <pkg>        Remove (keep configs)          ║
║  sudo apt purge <pkg>         Remove (delete configs)        ║
║  apt search <term>            Search packages                ║
║  dpkg -L <pkg>                List files in package          ║
╠══════════════════════════════════════════════════════════════╣
║                    PROCESSES                                  ║
╠══════════════════════════════════════════════════════════════╣
║  ps aux                       List all processes             ║
║  top / htop                   Real-time monitoring           ║
║  kill <PID>                   Graceful stop                  ║
║  kill -9 <PID>                Force kill                     ║
║  pgrep -a <name>              Find PID by name               ║
║  lsof -i :<port>              What's using this port?        ║
╠══════════════════════════════════════════════════════════════╣
║                    SERVICES                                   ║
╠══════════════════════════════════════════════════════════════╣
║  systemctl start <svc>        Start service                  ║
║  systemctl stop <svc>         Stop service                   ║
║  systemctl restart <svc>      Restart service                ║
║  systemctl status <svc>       Check status + recent logs     ║
║  systemctl enable <svc>       Auto-start at boot             ║
║  journalctl -u <svc> -f       Follow service logs            ║
╚══════════════════════════════════════════════════════════════╝
```

---

## Key Takeaways

1. **Always `apt update` before installing** — your local package index can be stale, leading to "package not found" errors that confuse beginners.
2. **Use `apt purge` over `apt remove`** when you want a clean uninstall — leftover config files are a common source of mysterious behavior.
3. **`ps aux` is your go-to for process snapshots**; `top`/`htop` for live monitoring — learn to read the STAT column (S, R, Z, T).
4. **Never jump to `kill -9`** — always try `kill` (SIGTERM) first; SIGKILL doesn't let the process clean up, which can corrupt data.
5. **`pgrep` and `pkill` are cleaner than `ps aux | grep`** — they avoid the grep-matching-itself problem.
6. **systemd is the backbone of modern Linux service management** — understanding unit files is essential for any DevOps role.
7. **Always create a dedicated service user** with `--system` and `nologin` — never run services as root.
8. **`systemctl daemon-reload`** is required after creating or modifying unit files — forgetting this is a classic mistake.
9. **Use `journalctl -u <service> -f`** to follow logs in real time — it's your first debugging tool when a service misbehaves.
10. **The `[Install]` section's `WantedBy` determines when your service starts** — `multi-user.target` is the standard for server applications.
