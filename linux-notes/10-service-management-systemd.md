# File 10: Service Management with systemd

**Topic:** systemctl, journalctl, unit files, creating custom services, and understanding the systemd boot sequence

**WHY THIS MATTERS:** Every application you deploy in production — web servers, databases, monitoring agents, your own applications — runs as a systemd service. Understanding systemd is what separates a developer who can run code on their laptop from a DevOps engineer who can run services reliably in production. Systemd handles starting services at boot, restarting them when they crash, managing dependencies between services, and providing centralized logging. If you cannot create and manage systemd services, you cannot deploy anything properly.

---

## Story: The Automated Factory

Think of systemd like the central control system of a modern automated factory — say, a Tata Motors assembly plant. In the old days (SysVinit), the factory foreman had to manually start each machine in a specific order, written on a paper checklist. Machine A starts first, then Machine B, then Machine C. If Machine B broke down, the foreman had to notice, walk over, and restart it manually. If the power went out and came back, the foreman had to run through the entire checklist again.

Now imagine the factory upgraded to a fully automated control system (systemd). The system knows the startup order automatically — it knows Machine C depends on Machine B, and Machine B depends on Machine A. When the power comes on, the system starts everything in the right order, in parallel where possible. If Machine B crashes, the system automatically detects it and restarts it within seconds. The system also keeps a detailed log (journal) of every event: when each machine started, when it stopped, any error messages.

You, as the factory manager (DevOps engineer), interact with this system through a control panel (`systemctl`). You can start, stop, restart, and check the status of any machine. You can read the logs (`journalctl`). You can even design new machines and tell the system how to manage them (unit files). The system handles the rest — startup order, crash recovery, logging — automatically.

---

## systemd Boot Sequence

```mermaid
graph TD
    BIOS["BIOS/UEFI"] --> BOOT["Bootloader<br/>(GRUB)"]
    BOOT --> KERNEL["Linux Kernel<br/>Loaded into memory"]
    KERNEL --> INITRD["initrd/initramfs<br/>Minimal filesystem"]
    INITRD --> SYSTEMD["systemd (PID 1)<br/>Takes over as init"]

    SYSTEMD --> DEFAULT["default.target<br/>(Usually multi-user.target<br/>or graphical.target)"]

    DEFAULT --> BASIC["basic.target<br/>(Basic system)"]
    DEFAULT --> NETWORK["network.target<br/>(Networking ready)"]
    DEFAULT --> MULTI["multi-user.target<br/>(Full multi-user system)"]

    BASIC --> SYSINIT["sysinit.target<br/>(Mount filesystems, swap, etc.)"]
    BASIC --> TIMERS["timers.target<br/>(Timer units)"]
    BASIC --> SOCKETS["sockets.target<br/>(Socket activation)"]

    NETWORK --> NGINX["nginx.service"]
    NETWORK --> SSHD["sshd.service"]
    NETWORK --> POSTGRES["postgresql.service"]

    MULTI --> CRON["cron.service"]
    MULTI --> CUSTOM["your-app.service"]

    style SYSTEMD fill:#c8e6c9
    style DEFAULT fill:#fff9c4
    style NGINX fill:#b3e5fc
    style SSHD fill:#b3e5fc
    style CUSTOM fill:#ffcdd2
```

---

## Part 1: Understanding systemd

### What is systemd?

systemd is the init system and service manager for modern Linux distributions. It is the first process started by the kernel (PID 1) and manages everything else.

### Key concepts:

| Concept | Description |
|---------|-------------|
| **Unit** | A resource systemd manages (service, timer, mount, etc.) |
| **Service** | A daemon/background process managed by systemd |
| **Target** | A group of units (like a milestone in the boot process) |
| **Socket** | A network or IPC socket for socket-based activation |
| **Timer** | A timer that triggers a service (replacement for cron) |
| **Journal** | Centralized logging system for all units |

### Unit types:

| Suffix | Type | Example |
|--------|------|---------|
| `.service` | A daemon/service | `nginx.service` |
| `.target` | A group of units | `multi-user.target` |
| `.socket` | A socket for activation | `sshd.socket` |
| `.timer` | A scheduled timer | `apt-daily.timer` |
| `.mount` | A filesystem mount | `home.mount` |
| `.path` | A filesystem path monitor | `cups.path` |
| `.device` | A device | `dev-sda1.device` |
| `.slice` | A resource group | `user.slice` |

---

## Part 2: Managing Services with `systemctl`

### Command: `systemctl`

The primary command for interacting with systemd.

**SYNTAX:**
```bash
systemctl [command] [unit]
```

### Starting and stopping services:

```bash
# Start a service
sudo systemctl start nginx
```

**EXPECTED OUTPUT:**
```
(no output means success)
```

```bash
# Stop a service
sudo systemctl stop nginx
```

```bash
# Restart a service (stop + start)
sudo systemctl restart nginx
```

```bash
# Reload configuration without restarting
sudo systemctl reload nginx
```

```bash
# Reload if possible, otherwise restart
sudo systemctl reload-or-restart nginx
```

### Checking service status:

```bash
sudo systemctl status nginx
```

**EXPECTED OUTPUT:**
```
● nginx.service - A high performance web server and a reverse proxy server
     Loaded: loaded (/lib/systemd/system/nginx.service; enabled; vendor preset: enabled)
     Active: active (running) since Thu 2026-03-19 10:00:00 UTC; 30min ago
       Docs: man:nginx(8)
   Main PID: 1234 (nginx)
      Tasks: 3 (limit: 1131)
     Memory: 5.2M
        CPU: 32ms
     CGroup: /system.slice/nginx.service
             ├─1234 "nginx: master process /usr/sbin/nginx -g daemon on; master_process on;"
             ├─1235 "nginx: worker process" "" "" "" "" "" "" "" "" "" "" "" "" "" "" "" "" ""
             └─1236 "nginx: worker process" "" "" "" "" "" "" "" "" "" "" "" "" "" "" "" "" ""

Mar 19 10:00:00 devops-lab systemd[1]: Starting A high performance web server...
Mar 19 10:00:00 devops-lab systemd[1]: Started A high performance web server and a reverse proxy server.
```

### Understanding the status output:

| Field | Meaning |
|-------|---------|
| `Loaded` | Whether the unit file is loaded and the path to it |
| `enabled` | Whether it starts at boot |
| `Active` | Current state (active/inactive/failed) and since when |
| `Main PID` | The main process ID |
| `Tasks` | Number of tasks/threads |
| `Memory` | Memory consumption |
| `CGroup` | Control group and child processes |
| Log lines | Recent journal entries |

### Enable and disable services at boot:

```bash
# Enable (start automatically at boot)
sudo systemctl enable nginx
```

**EXPECTED OUTPUT:**
```
Synchronizing state of nginx.service with SysV service script with /lib/systemd/systemd-sysv-install.
Executing: /lib/systemd/systemd-sysv-install enable nginx
Created symlink /etc/systemd/system/multi-user.target.wants/nginx.service → /lib/systemd/system/nginx.service.
```

```bash
# Disable (do not start at boot)
sudo systemctl disable nginx
```

```bash
# Enable AND start immediately
sudo systemctl enable --now nginx
```

```bash
# Check if a service is enabled
systemctl is-enabled nginx
```

**EXPECTED OUTPUT:**
```
enabled
```

```bash
# Check if a service is active
systemctl is-active nginx
```

**EXPECTED OUTPUT:**
```
active
```

```bash
# Check if a service has failed
systemctl is-failed nginx
```

**EXPECTED OUTPUT:**
```
active
```

---

## Part 3: Listing and Inspecting Services

### List all services:

```bash
systemctl list-units --type=service
```

**EXPECTED OUTPUT:**
```
  UNIT                        LOAD   ACTIVE SUB     DESCRIPTION
  cron.service                loaded active running Regular background program processing
  dbus.service                loaded active running D-Bus System Message Bus
  getty@tty1.service           loaded active running Getty on tty1
  networkd-dispatcher.service loaded active running Dispatcher daemon for systemd-networkd
  nginx.service               loaded active running A high performance web server
  rsyslog.service             loaded active running System Logging Service
  ssh.service                 loaded active running OpenBSD Secure Shell server
  systemd-journald.service    loaded active running Journal Service
  systemd-logind.service      loaded active running User Login Management
  systemd-resolved.service    loaded active running Network Name Resolution
  systemd-udevd.service       loaded active running Rule-based Manager for Device Events
```

### List failed services:

```bash
systemctl list-units --type=service --state=failed
```

**EXPECTED OUTPUT:**
```
  UNIT                LOAD   ACTIVE SUB    DESCRIPTION
0 loaded units listed.
```

### List all enabled services:

```bash
systemctl list-unit-files --type=service --state=enabled
```

**EXPECTED OUTPUT:**
```
UNIT FILE                  STATE   VENDOR PRESET
cron.service               enabled enabled
getty@.service              enabled enabled
networking.service         enabled enabled
nginx.service              enabled enabled
rsyslog.service            enabled enabled
ssh.service                enabled enabled
systemd-resolved.service   enabled enabled
unattended-upgrades.service enabled enabled
```

### Show a unit file:

```bash
systemctl cat nginx.service
```

**EXPECTED OUTPUT:**
```
# /lib/systemd/system/nginx.service
[Unit]
Description=A high performance web server and a reverse proxy server
Documentation=man:nginx(8)
After=network.target

[Service]
Type=forking
PIDFile=/run/nginx.pid
ExecStartPre=/usr/sbin/nginx -t -q -g 'daemon on; master_process on;'
ExecStart=/usr/sbin/nginx -g 'daemon on; master_process on;'
ExecReload=/bin/kill -s HUP $MAINPID
ExecStop=-/sbin/start-stop-daemon --quiet --stop --retry QUIT/5 --pidfile /run/nginx.pid
TimeoutStopSec=5
KillMode=mixed

[Install]
WantedBy=multi-user.target
```

### Show service properties:

```bash
systemctl show nginx.service | head -20
```

---

## Part 4: Reading Logs with `journalctl`

### Command: `journalctl`

The centralized logging tool for systemd. All service logs go to the journal.

**SYNTAX:**
```bash
journalctl [options]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-u UNIT` | Show logs for a specific unit |
| `-f` | Follow (like `tail -f`) — show new entries in real time |
| `-n N` | Show last N entries |
| `--since "TIME"` | Show entries since a specific time |
| `--until "TIME"` | Show entries until a specific time |
| `-p PRIORITY` | Filter by priority (emerg, alert, crit, err, warning, notice, info, debug) |
| `-b` | Show entries from current boot only |
| `-b -1` | Show entries from previous boot |
| `--no-pager` | Do not pipe through pager |
| `-o json` | Output in JSON format |
| `--disk-usage` | Show journal disk usage |

### Example — View logs for a specific service:

```bash
sudo journalctl -u nginx
```

**EXPECTED OUTPUT:**
```
-- Journal begins at Thu 2026-03-19 09:00:00 UTC, ends at Thu 2026-03-19 10:30:00 UTC. --
Mar 19 10:00:00 devops-lab systemd[1]: Starting A high performance web server and a reverse proxy server...
Mar 19 10:00:00 devops-lab systemd[1]: Started A high performance web server and a reverse proxy server.
```

### Example — Follow logs in real time:

```bash
sudo journalctl -u nginx -f
```

### Example — Last 20 log entries:

```bash
sudo journalctl -u ssh -n 20 --no-pager
```

### Example — Logs since a specific time:

```bash
sudo journalctl -u nginx --since "2026-03-19 10:00:00"
sudo journalctl -u nginx --since "1 hour ago"
sudo journalctl -u nginx --since today
```

### Example — Only error messages:

```bash
sudo journalctl -u nginx -p err
```

### Example — Kernel messages:

```bash
sudo journalctl -k
```

### Example — Boot log:

```bash
sudo journalctl -b --no-pager | head -30
```

### Example — Check journal disk usage:

```bash
sudo journalctl --disk-usage
```

**EXPECTED OUTPUT:**
```
Archived and active journals take up 24.0M in the file system.
```

### Example — Clean old logs:

```bash
# Keep only the last 2 weeks
sudo journalctl --vacuum-time=2weeks

# Keep only 100MB of logs
sudo journalctl --vacuum-size=100M
```

---

## Part 5: Understanding Unit Files

Unit files define how systemd manages a service. They live in:

| Directory | Purpose |
|-----------|---------|
| `/lib/systemd/system/` | Vendor-provided unit files (installed by packages) |
| `/etc/systemd/system/` | Admin-created/modified unit files (overrides vendor) |
| `/run/systemd/system/` | Runtime unit files (temporary) |

> **Priority:** `/etc/systemd/system/` overrides `/lib/systemd/system/`

### Unit file structure:

A unit file has three main sections:

```ini
[Unit]
# Metadata and dependencies

[Service]
# How to run the service

[Install]
# How to enable the service
```

### [Unit] Section Options:

| Option | Purpose |
|--------|---------|
| `Description=` | Human-readable description |
| `Documentation=` | URLs for documentation |
| `After=` | Start after these units |
| `Before=` | Start before these units |
| `Requires=` | Hard dependency — if dependency fails, this fails too |
| `Wants=` | Soft dependency — if dependency fails, this still starts |
| `Conflicts=` | Cannot run alongside these units |

### [Service] Section Options:

| Option | Purpose |
|--------|---------|
| `Type=` | How the service starts (simple, forking, oneshot, notify) |
| `ExecStart=` | Command to start the service |
| `ExecStop=` | Command to stop the service |
| `ExecReload=` | Command to reload configuration |
| `ExecStartPre=` | Command to run before starting |
| `ExecStartPost=` | Command to run after starting |
| `Restart=` | When to restart (no, always, on-failure, on-abnormal) |
| `RestartSec=` | Time to wait before restarting |
| `User=` | Run as this user |
| `Group=` | Run as this group |
| `WorkingDirectory=` | Working directory for the process |
| `Environment=` | Environment variables |
| `EnvironmentFile=` | File containing environment variables |
| `StandardOutput=` | Where to send stdout (journal, file, etc.) |
| `StandardError=` | Where to send stderr |
| `TimeoutStartSec=` | Max time to wait for start |
| `TimeoutStopSec=` | Max time to wait for stop |
| `KillMode=` | How to kill the process (control-group, process, mixed) |

### [Install] Section Options:

| Option | Purpose |
|--------|---------|
| `WantedBy=` | Which target includes this service |
| `RequiredBy=` | Which target requires this service |
| `Alias=` | Alternative names for this unit |

### Service Types:

| Type | Behavior |
|------|----------|
| `simple` | Default. The process started by ExecStart IS the main process. |
| `forking` | The process forks and the parent exits. systemd tracks the child via PIDFile. |
| `oneshot` | The process runs once and exits. Use with `RemainAfterExit=yes` to stay "active". |
| `notify` | The process sends a notification to systemd when it is ready. |
| `idle` | Like simple but waits until other jobs finish. |

---

## Part 6: Creating a Custom Service

### Step 1: Create the application

```bash
sudo mkdir -p /opt/myapp
sudo tee /opt/myapp/server.py << 'EOF'
#!/usr/bin/env python3
"""Simple HTTP server for demonstration."""
import http.server
import socketserver
import os
import signal
import sys

PORT = int(os.environ.get('PORT', 8080))

def signal_handler(sig, frame):
    print(f"Received signal {sig}, shutting down gracefully...")
    sys.exit(0)

signal.signal(signal.SIGTERM, signal_handler)
signal.signal(signal.SIGINT, signal_handler)

Handler = http.server.SimpleHTTPRequestHandler

with socketserver.TCPServer(("", PORT), Handler) as httpd:
    print(f"Server running on port {PORT}")
    httpd.serve_forever()
EOF

sudo chmod +x /opt/myapp/server.py
```

### Step 2: Create the service user

```bash
sudo useradd -r -s /usr/sbin/nologin -d /opt/myapp -c "MyApp Service" myapp
sudo chown -R myapp:myapp /opt/myapp
```

### Step 3: Create the environment file

```bash
sudo tee /opt/myapp/.env << 'EOF'
PORT=8080
EOF
sudo chown myapp:myapp /opt/myapp/.env
sudo chmod 600 /opt/myapp/.env
```

### Step 4: Create the unit file

```bash
sudo tee /etc/systemd/system/myapp.service << 'EOF'
[Unit]
Description=My Custom Application Server
Documentation=https://example.com/myapp/docs
After=network.target
Wants=network-online.target

[Service]
Type=simple
User=myapp
Group=myapp
WorkingDirectory=/opt/myapp
EnvironmentFile=/opt/myapp/.env
ExecStart=/usr/bin/python3 /opt/myapp/server.py
ExecReload=/bin/kill -HUP $MAINPID

# Restart on failure
Restart=on-failure
RestartSec=5
StartLimitIntervalSec=60
StartLimitBurst=3

# Security hardening
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
ReadWritePaths=/opt/myapp

# Logging
StandardOutput=journal
StandardError=journal
SyslogIdentifier=myapp

[Install]
WantedBy=multi-user.target
EOF
```

### Step 5: Enable and start the service

```bash
# Reload systemd to pick up the new unit file
sudo systemctl daemon-reload

# Enable the service (start at boot)
sudo systemctl enable myapp

# Start the service
sudo systemctl start myapp

# Check status
sudo systemctl status myapp
```

**EXPECTED OUTPUT:**
```
● myapp.service - My Custom Application Server
     Loaded: loaded (/etc/systemd/system/myapp.service; enabled; vendor preset: enabled)
     Active: active (running) since Thu 2026-03-19 10:30:00 UTC; 5s ago
       Docs: https://example.com/myapp/docs
   Main PID: 5678 (python3)
      Tasks: 1 (limit: 1131)
     Memory: 9.8M
        CPU: 85ms
     CGroup: /system.slice/myapp.service
             └─5678 /usr/bin/python3 /opt/myapp/server.py

Mar 19 10:30:00 devops-lab systemd[1]: Started My Custom Application Server.
Mar 19 10:30:00 devops-lab myapp[5678]: Server running on port 8080
```

### Step 6: Test the service

```bash
curl http://localhost:8080
```

**EXPECTED OUTPUT:**
```
<!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 4.01//EN" ...>
<html>
<head><title>Directory listing for /</title></head>
...
```

### Step 7: Test auto-restart

```bash
# Kill the process
sudo kill $(pgrep -f "server.py")

# Wait a few seconds, then check — it should have restarted
sleep 6
sudo systemctl status myapp
```

**EXPECTED OUTPUT:**
```
● myapp.service - My Custom Application Server
     Loaded: loaded (/etc/systemd/system/myapp.service; enabled; vendor preset: enabled)
     Active: active (running) since Thu 2026-03-19 10:30:10 UTC; 2s ago
   Main PID: 5690 (python3)
...
```

> **Notice:** The PID changed — systemd detected the crash and restarted the service automatically.

---

## Part 7: Advanced systemctl Operations

### Masking services (prevent any start):

```bash
# Mask a service — cannot be started even manually
sudo systemctl mask myapp
sudo systemctl start myapp
```

**EXPECTED OUTPUT:**
```
Failed to start myapp.service: Unit myapp.service is masked.
```

```bash
# Unmask
sudo systemctl unmask myapp
```

### Editing unit files:

```bash
# Create an override without modifying the original
sudo systemctl edit myapp
```

This opens an editor to create `/etc/systemd/system/myapp.service.d/override.conf`. You only need to include the sections/options you want to change:

```ini
[Service]
Environment=PORT=9090
RestartSec=10
```

```bash
# After editing, reload and restart
sudo systemctl daemon-reload
sudo systemctl restart myapp
```

### Viewing the full effective configuration:

```bash
systemctl show myapp.service
```

### List all active targets:

```bash
systemctl list-units --type=target
```

**EXPECTED OUTPUT:**
```
  UNIT                   LOAD   ACTIVE SUB    DESCRIPTION
  basic.target           loaded active active Basic System
  cryptsetup.target      loaded active active Local Encrypted Volumes
  getty.target           loaded active active Login Prompts
  multi-user.target      loaded active active Multi-User System
  network-online.target  loaded active active Network is Online
  network.target         loaded active active Network
  paths.target           loaded active active Paths
  remote-fs.target       loaded active active Remote File Systems
  slices.target          loaded active active Slices
  sockets.target         loaded active active Sockets
  sysinit.target         loaded active active System Initialization
  timers.target          loaded active active Timers
```

---

## Part 8: systemd Timers (Cron Replacement)

### Example — Create a timer for periodic tasks:

**The service (what to run):**
```bash
sudo tee /etc/systemd/system/cleanup.service << 'EOF'
[Unit]
Description=Clean up temporary files

[Service]
Type=oneshot
ExecStart=/usr/bin/find /tmp -type f -mtime +7 -delete
EOF
```

**The timer (when to run):**
```bash
sudo tee /etc/systemd/system/cleanup.timer << 'EOF'
[Unit]
Description=Run cleanup daily

[Timer]
OnCalendar=daily
Persistent=true
RandomizedDelaySec=3600

[Install]
WantedBy=timers.target
EOF
```

```bash
# Enable and start the timer
sudo systemctl daemon-reload
sudo systemctl enable --now cleanup.timer

# Check timer status
systemctl list-timers
```

**EXPECTED OUTPUT:**
```
NEXT                         LEFT          LAST                         PASSED       UNIT            ACTIVATES
Thu 2026-03-20 00:00:00 UTC  13h left      Wed 2026-03-19 00:00:00 UTC 10h ago      cleanup.timer   cleanup.service
Thu 2026-03-20 06:00:00 UTC  19h left      Thu 2026-03-19 06:00:00 UTC 4h ago       apt-daily.timer apt-daily.service
```

### Timer Calendar Syntax:

| Expression | Meaning |
|------------|---------|
| `daily` | Every day at midnight |
| `weekly` | Every Monday at midnight |
| `hourly` | Every hour |
| `*:0/15` | Every 15 minutes |
| `Mon-Fri *-*-* 09:00:00` | Weekdays at 9 AM |
| `*-*-01 00:00:00` | First of every month |

---

## Part 9: Analyzing Boot Performance

### Check boot time:

```bash
systemd-analyze
```

**EXPECTED OUTPUT:**
```
Startup finished in 2.345s (kernel) + 8.123s (userspace) = 10.468s
graphical.target reached after 8.100s in userspace.
```

### See which services took the longest:

```bash
systemd-analyze blame | head -10
```

**EXPECTED OUTPUT:**
```
4.123s cloud-init-local.service
2.456s cloud-init.service
1.234s snapd.service
0.567s networkd-dispatcher.service
0.345s systemd-logind.service
0.234s ssh.service
0.123s nginx.service
0.098s cron.service
0.087s systemd-udevd.service
0.065s systemd-journald.service
```

### Critical chain (boot dependency path):

```bash
systemd-analyze critical-chain
```

**EXPECTED OUTPUT:**
```
The time when unit became active or started is printed after the "@" character.
The time the unit took to start is printed after the "+" character.

multi-user.target @8.100s
└─nginx.service @7.900s +0.123s
  └─network.target @7.890s
    └─networkd-dispatcher.service @7.320s +0.567s
      └─systemd-networkd.service @7.200s +0.110s
        └─systemd-udevd.service @1.100s +0.087s
          └─systemd-tmpfiles-setup-dev.service @1.050s +0.045s
            └─...
```

---

## Part 10: Troubleshooting systemd Services

### Common issues and solutions:

**Service fails to start:**
```bash
# Check status for error messages
sudo systemctl status myapp

# Check the full logs
sudo journalctl -u myapp -n 50 --no-pager

# Check for syntax errors in the unit file
sudo systemd-analyze verify /etc/systemd/system/myapp.service
```

**Service keeps restarting (crash loop):**
```bash
# Check the restart configuration
systemctl show myapp | grep -E "Restart|StartLimit"

# Check logs for the crash reason
sudo journalctl -u myapp --since "10 minutes ago"
```

**Changes to unit file not taking effect:**
```bash
# You must reload the daemon after editing unit files
sudo systemctl daemon-reload
sudo systemctl restart myapp
```

**Permission denied errors:**
```bash
# Check the User/Group in the unit file
systemctl show myapp | grep -E "User=|Group="

# Check file permissions
ls -la /opt/myapp/
namei -l /opt/myapp/server.py
```

**Port already in use:**
```bash
# Find what is using the port
sudo lsof -i :8080
sudo ss -tlnp | grep 8080
```

---

## Part 11: Security Hardening in Unit Files

systemd provides built-in security features:

| Option | Purpose |
|--------|---------|
| `NoNewPrivileges=yes` | Prevent privilege escalation |
| `ProtectSystem=strict` | Mount /usr, /boot, /etc as read-only |
| `ProtectHome=yes` | Make /home, /root, /run/user inaccessible |
| `PrivateTmp=yes` | Use a private /tmp directory |
| `ReadWritePaths=` | Whitelist writable directories |
| `ProtectKernelTunables=yes` | Prevent /proc/sys modification |
| `ProtectKernelModules=yes` | Prevent kernel module loading |
| `ProtectControlGroups=yes` | Prevent cgroup modification |
| `RestrictRealtime=yes` | Prevent realtime scheduling |
| `MemoryLimit=` | Set memory limit |
| `CPUQuota=` | Set CPU usage limit (e.g., 50%) |

### Analyze security of a service:

```bash
systemd-analyze security myapp
```

**EXPECTED OUTPUT:**
```
  NAME                            DESCRIPTION                               EXPOSURE
✓ NoNewPrivileges=                Prevents privilege escalation              0.0
✓ ProtectSystem=                  Mounts /usr, /boot, /efi read-only        0.0
✓ ProtectHome=                    Homes are not accessible                   0.0
✓ PrivateTmp=                     Uses private /tmp                          0.0
...
→ Overall exposure level for myapp.service: 2.5 OK
```

---

## Part 12: Practical Service Management Scenarios

### Scenario 1: Deploy a Node.js application

```bash
sudo tee /etc/systemd/system/nodeapp.service << 'EOF'
[Unit]
Description=Node.js Application
After=network.target

[Service]
Type=simple
User=nodeapp
WorkingDirectory=/opt/nodeapp
ExecStart=/usr/bin/node /opt/nodeapp/index.js
Restart=on-failure
RestartSec=5
Environment=NODE_ENV=production
Environment=PORT=3000

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now nodeapp
```

### Scenario 2: Check all failed services and fix them

```bash
# Find failed services
systemctl list-units --type=service --state=failed

# Check why each failed
sudo journalctl -u failed-service-name -n 30 --no-pager

# Fix the issue and restart
sudo systemctl restart failed-service-name
```

### Scenario 3: View all services consuming resources

```bash
systemd-cgtop
```

---

## Key Takeaways

1. systemd is the init system (PID 1) on modern Linux; it manages services, sockets, timers, mounts, and the entire boot process.
2. `systemctl start/stop/restart/status` are the four commands you will use most — learn them by heart.
3. `systemctl enable` makes a service start at boot; `systemctl enable --now` enables AND starts immediately.
4. `journalctl -u service -f` follows logs in real time; add `--since` and `-p err` to filter by time and severity.
5. Unit files live in `/etc/systemd/system/` (admin-created) and `/lib/systemd/system/` (vendor-provided); the former overrides the latter.
6. Always run `sudo systemctl daemon-reload` after creating or modifying unit files — systemd caches them in memory.
7. `Restart=on-failure` with `RestartSec=5` provides automatic crash recovery; `StartLimitBurst` prevents infinite restart loops.
8. Create dedicated service accounts (`useradd -r -s /usr/sbin/nologin`) for each service — never run services as root.
9. systemd timers are the modern replacement for cron with better logging, dependency management, and randomized delays.
10. Use systemd security options (`NoNewPrivileges`, `ProtectSystem`, `PrivateTmp`) to harden services — analyze with `systemd-analyze security`.
