# Recording Guide: File 10 — Service Management with systemd

**Total Estimated Time:** 45-50 minutes

---

## Segment 1: Introduction and Story (4 minutes)

**What to show:**
- Terminal connected to VPS

**What to explain:**
- Walk through the Automated Factory analogy from `10-service-management-systemd.md`, Story section
- Map: factory control system = systemd, machines = services, startup order = dependencies, auto-restart = Restart=on-failure, log book = journal, control panel = systemctl

**Key moments:**
- "systemd is the single most important thing to learn for deploying applications in production"
- "Every Docker container, every Kubernetes node, every cloud server uses systemd under the hood"

---

## Segment 2: systemctl Basics — Start, Stop, Status (7 minutes)

**What to show:**
- `sudo systemctl status ssh` — walk through every field in the output
- `sudo systemctl stop ssh` (WARNING: do this carefully, maybe use nginx instead)
- `sudo systemctl start nginx`
- `sudo systemctl restart nginx`
- `sudo systemctl reload nginx`
- `systemctl is-active nginx`
- `systemctl is-enabled nginx`
- `sudo systemctl enable nginx`
- `sudo systemctl disable nginx`
- `sudo systemctl enable --now nginx` — enable and start in one command
- Show the Mermaid boot sequence diagram from the lesson file

**What to explain:**
- The status output in detail: Loaded, Active, Main PID, Memory, CGroup, log entries
- Difference between restart (stop+start) and reload (re-read config without stopping)
- enable vs start: enable = boot behavior, start = right now
- The `enable --now` shortcut

**Key moments:**
- "status is your diagnostic command — it shows you everything about a service in one view"
- "enable means boot time. start means right now. They are independent."

---

## Segment 3: Listing and Inspecting Services (4 minutes)

**What to show:**
- `systemctl list-units --type=service` — list all running services
- `systemctl list-units --type=service --state=failed` — find broken services
- `systemctl list-unit-files --type=service --state=enabled` — what starts at boot
- `systemctl cat nginx.service` — view the unit file
- `systemctl show nginx.service | head -20` — see all properties

**What to explain:**
- How to find all services on a system
- The difference between unit files (on disk) and units (loaded in memory)
- Where unit files live: /lib/systemd/system/ vs /etc/systemd/system/

**Key moments:**
- "On a new server, `systemctl list-units --type=service` tells you everything that is running"
- "systemctl cat shows you exactly how a service is configured"

---

## Segment 4: journalctl — Reading Logs (6 minutes)

**What to show:**
- `sudo journalctl -u nginx` — all logs for nginx
- `sudo journalctl -u nginx -n 20 --no-pager` — last 20 entries
- `sudo journalctl -u nginx -f` — follow in real time (open second terminal, restart nginx, show log entry appearing)
- `sudo journalctl -u nginx --since "1 hour ago"`
- `sudo journalctl -u nginx -p err` — errors only
- `sudo journalctl -b` — current boot logs
- `sudo journalctl --disk-usage` — journal size
- `sudo journalctl --vacuum-size=100M` — clean old logs

**What to explain:**
- journalctl is the central log viewer for everything managed by systemd
- The filtering options: by unit, time, priority
- Following logs in real time vs reviewing historical logs
- Journal maintenance: disk usage and cleanup

**Key moments:**
- "journalctl -u myservice -f is the command you will have open in a terminal at all times during deployments"
- "When troubleshooting, start with `-p err` to see only errors, then expand if needed"

---

## Segment 5: Understanding Unit Files (5 minutes)

**What to show:**
- `systemctl cat nginx.service` — walk through each section and option
- `systemctl cat ssh.service` — show a different service for comparison
- Explain the three sections: [Unit], [Service], [Install]

**What to explain:**
- [Unit]: Description, After, Wants, Requires — dependencies and ordering
- [Service]: Type, ExecStart, Restart, User — how to run the service
- [Install]: WantedBy — when to start the service
- Service types: simple, forking, oneshot, notify (refer to the table in the lesson)
- The difference between After (ordering) and Requires (dependency)

**Key moments:**
- "Understanding unit files is the difference between following tutorials and being able to deploy anything"
- Walk through the Type options with examples: simple for modern apps, forking for traditional daemons

---

## Segment 6: Creating a Custom Service — LIVE DEMO (10 minutes)

**What to show:**
- Follow the step-by-step guide from the lesson file, Part 6:
  1. Create /opt/myapp/server.py
  2. Create the myapp user
  3. Create the environment file
  4. Create the unit file at /etc/systemd/system/myapp.service
  5. `sudo systemctl daemon-reload`
  6. `sudo systemctl enable --now myapp`
  7. `sudo systemctl status myapp`
  8. `curl http://localhost:8080`
  9. Kill the process and show auto-restart

**What to explain:**
- Walk through each option in the unit file as you write it
- Why we create a dedicated service user (security)
- Why EnvironmentFile instead of Environment (secrets management)
- Restart=on-failure with RestartSec — automatic crash recovery
- The security hardening options: NoNewPrivileges, ProtectSystem, PrivateTmp

**Key moments:**
- When `curl localhost:8080` returns a response: "We just deployed our first application as a proper Linux service"
- When the process is killed and auto-restarts: "This is why systemd matters — your app recovers automatically"
- "In production, every application should be a systemd service, not a nohup process"

---

## Segment 7: Advanced Operations (4 minutes)

**What to show:**
- `sudo systemctl mask myapp` — show it cannot start
- `sudo systemctl unmask myapp`
- `sudo systemctl edit myapp` — create an override
- `systemctl show myapp | grep Restart` — verify the override
- `systemd-analyze security myapp` — security audit

**What to explain:**
- Masking prevents any start, even manual — use for dangerous services
- Edit creates an override file without modifying the original
- The security analysis tool scores your service configuration

**Key moments:**
- "systemctl edit is how you customize vendor-provided services without modifying the original file"

---

## Segment 8: systemd Timers (4 minutes)

**What to show:**
- Create the cleanup.service and cleanup.timer from the lesson file
- `sudo systemctl daemon-reload`
- `sudo systemctl enable --now cleanup.timer`
- `systemctl list-timers` — show the timer scheduled

**What to explain:**
- Timers are systemd's replacement for cron
- Advantages: better logging, dependency management, randomized delays
- OnCalendar syntax: daily, weekly, `*:0/15` for every 15 minutes
- Persistent=true means missed runs are caught up

**Key moments:**
- "systemd timers give you everything cron does plus integrated logging and dependency management"
- Show the timer calendar syntax table from the lesson

---

## Segment 9: Boot Analysis and Troubleshooting (4 minutes)

**What to show:**
- `systemd-analyze` — total boot time
- `systemd-analyze blame | head -10` — slowest services
- `systemd-analyze critical-chain` — boot dependency path
- Demonstrate troubleshooting a failing service:
  - Break myapp (wrong path or permissions)
  - Show `systemctl status` with error
  - Show `journalctl -u myapp` with error details
  - Fix the issue and restart

**What to explain:**
- How to identify slow boot services
- The critical chain shows which services block the boot
- The troubleshooting workflow: status, journalctl, fix, daemon-reload, restart

**Key moments:**
- "When a service fails, your workflow is always: status, then journalctl, then fix, then restart"
- The live troubleshooting demo is the most valuable part — show the real debugging process

---

## Segment 10: Cleanup and Course Recap (4 minutes)

**What to show:**
- Stop and disable the custom service: `sudo systemctl disable --now myapp`
- Remove the unit file: `sudo rm /etc/systemd/system/myapp.service`
- Remove the timer: `sudo rm /etc/systemd/system/cleanup.*`
- `sudo systemctl daemon-reload`
- Remove the app: `sudo rm -rf /opt/myapp && sudo userdel myapp`

**What to explain:**
- Proper cleanup: disable, remove unit file, daemon-reload, remove files, remove user
- Recap Key Takeaways from the lesson file
- Recap the entire course so far: VPS setup, filesystem, files, permissions, users, packages, processes, services
- What comes next (networking, shell scripting, Docker, CI/CD)

**Key moments:**
- "You now have the core Linux skills every DevOps engineer needs"
- "Practice these on your VPS every day — muscle memory is everything"
- "The next set of episodes will build on everything we have covered: networking, shell scripting, and containerization"

---

## Post-Recording Notes

- Install nginx before recording if demonstrating service commands with it
- The custom service demo is the highlight — make sure python3 is available
- If the auto-restart demo fails, check RestartSec and StartLimitBurst values
- Clean up ALL custom files and users after recording
- Total demo commands: approximately 50-55 commands
- Consider having two terminal windows: one for commands, one for `journalctl -f`
- This is the capstone episode of the first module — make it feel like an accomplishment
