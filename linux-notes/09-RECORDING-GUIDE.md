# Recording Guide: File 09 — Process Management

**Total Estimated Time:** 40-45 minutes

---

## Segment 1: Introduction and Story (4 minutes)

**What to show:**
- Terminal connected to VPS

**What to explain:**
- Walk through the Railway Control Room analogy from `09-process-management.md`, Story section
- Map: train = process, train number = PID, display board = top/htop, express train = high priority, station master = kernel scheduler, broken train = zombie

**Key moments:**
- "When your production server is slow at 2 AM, process management is the first thing you use to diagnose the problem"
- "By the end of this episode, you will be able to find and fix any resource problem on a server"

---

## Segment 2: Understanding Processes and ps (7 minutes)

**What to show:**
- `ps aux | head -15` — walk through the columns
- `ps -ef --forest | head -25` — show the process tree
- `ps aux --sort=-%mem | head -10` — sort by memory
- `ps aux --sort=-%cpu | head -10` — sort by CPU
- `ps -u devops -f` — filter by user
- Show the Mermaid process state diagram from the lesson file

**What to explain:**
- What each column means in ps aux output: USER, PID, %CPU, %MEM, STAT, COMMAND
- The STAT codes: S (sleeping), R (running), Z (zombie), T (stopped)
- The process tree: everything is a child of PID 1
- How to read the forest output

**Key moments:**
- "ps aux is the command you run first when troubleshooting any server issue"
- Walk through STAT column codes with the table from the lesson

---

## Segment 3: Real-Time Monitoring — top and htop (6 minutes)

**What to show:**
- `top` — run live, walk through the header (load averages, CPU, memory)
- Demonstrate interactive keys: M (sort by memory), P (sort by CPU), 1 (show cores), c (full command), q (quit)
- `htop` — run live, show the visual improvements
- Use F5 (tree view), F3 (search), F4 (filter), F9 (kill)

**What to explain:**
- The header in top: load averages, task states, CPU breakdown (us, sy, id, wa)
- What load average means (refer to the table in the lesson)
- Why htop is preferred over top for interactive use
- When to use top (available everywhere) vs htop (needs installation)

**Key moments:**
- "The load average is your server's vital sign — learn to read it at a glance"
- "wa (I/O wait) being high means your disk is the bottleneck, not CPU"
- Show the CPU breakdown: "99% idle means the server is barely working"

---

## Segment 4: Signals and kill (6 minutes)

**What to show:**
- Start a long-running process: `sleep 3600 &`
- `kill -l` — list all signals
- `kill PID` — send SIGTERM (explain grace period)
- Start another: `sleep 3600 &`
- `kill -9 PID` — force kill
- Start nginx (if installed), then `kill -HUP PID` to reload config
- `pgrep -la sleep` — find processes by name
- `pkill sleep` — kill by name

**What to explain:**
- The signal hierarchy: SIGTERM (polite), SIGKILL (force)
- Why SIGTERM first: allows the process to clean up (close files, release locks, save state)
- SIGKILL cannot be caught — the process has no chance to clean up
- SIGHUP for reloading configuration (used with nginx, Apache, etc.)
- The proper kill sequence from the lesson file

**Key moments:**
- "ALWAYS try SIGTERM first. SIGKILL should be your last resort."
- "Killing a database with -9 can corrupt data. SIGTERM lets it flush writes."

---

## Segment 5: killall and pkill (3 minutes)

**What to show:**
- Start multiple sleep processes: `sleep 100 & sleep 200 & sleep 300 &`
- `jobs` — show them running
- `killall sleep` — kill all by name
- `pgrep -la sleep` — verify they are gone
- Start processes again, use `pkill -f "sleep 2"` to kill by pattern

**What to explain:**
- killall kills by exact process name
- pkill kills by pattern matching (more flexible)
- pgrep is the search companion to pkill (find without killing)
- Use `-f` with pkill to match the full command line

**Key moments:**
- "pkill -f is what you use when the process name alone is not specific enough"

---

## Segment 6: Process Priority — nice and renice (4 minutes)

**What to show:**
- Start a CPU-intensive process: `nice -n 15 dd if=/dev/zero of=/dev/null &`
- `top` — show the NI column showing 15
- `renice -n 19 -p PID` — change priority
- `top` — show the changed priority
- Kill the dd process

**What to explain:**
- Nice values: -20 (highest) to 19 (lowest), default 0
- Only root can set negative nice values
- Use cases: low-priority for backups, high-priority for critical jobs
- "Nice" means "how nice to other processes" — higher nice = lower priority

**Key moments:**
- "Run backups with nice 15 so they don't slow down your application"
- "On a shared server, nice prevents one user's job from starving everyone else"

---

## Segment 7: Background/Foreground Jobs (5 minutes)

**What to show:**
- Start `ping google.com` in foreground
- Press Ctrl+Z to suspend
- `jobs` — show stopped job
- `bg %1` — resume in background
- `jobs` — show running in background
- `fg %1` — bring back to foreground
- Ctrl+C to stop
- Start a process with `&`: `sleep 300 &`
- `jobs` — show background job

**What to explain:**
- Ctrl+Z suspends (SIGTSTP), does not kill
- bg resumes in background, fg brings to foreground
- The `&` at the end starts a process in the background from the beginning
- jobs lists all background and stopped jobs for the current shell

**Key moments:**
- "This is how you multitask in a single terminal session"
- Demonstrate the practical workflow from the lesson: start long task, Ctrl+Z, bg, do other work, fg

---

## Segment 8: nohup and disown (4 minutes)

**What to show:**
- `nohup sleep 3600 &` — show the nohup.out message
- `cat nohup.out`
- `nohup python3 -c "import time; time.sleep(3600)" > /tmp/test.log 2>&1 &`
- Show that the process would survive logout
- Start `sleep 500 &`, then `disown %1`
- `jobs` — show it is gone from the job list but still running (`ps aux | grep sleep`)

**What to explain:**
- nohup makes a process immune to SIGHUP (hangup signal sent on logout)
- disown removes a process from the shell's job table after the fact
- When to use each (refer to the table in the lesson)
- For production: use systemd services (next episode) instead of nohup

**Key moments:**
- "nohup is a quick hack. For real services, use systemd — that is next episode."
- "disown is your emergency tool: the process is already running and you need to log out"

---

## Segment 9: Practical Troubleshooting (5 minutes)

**What to show:**
- `sudo lsof -i :22` — show what is using port 22
- `sudo ss -tlnp | grep :22` — alternative way
- `pstree -p | head -20` — show process tree
- `watch -n 2 "ps aux | wc -l"` — monitor process count
- `time find / -name "*.conf" 2>/dev/null | wc -l` — measure command time
- `uptime` — explain load averages
- `vmstat 1 5` — show system stats

**What to explain:**
- `lsof -i :PORT` answers "what is using this port?" — crucial for "address already in use" errors
- `ss` is the modern replacement for netstat
- watch is useful for monitoring any command over time
- Load averages and their relationship to CPU cores

**Key moments:**
- "When deploying an app and it says 'port already in use', lsof tells you what is blocking it"
- "Load average of 4.0 on a 4-core system means you are at 100% — time to optimize or scale"

---

## Segment 10: Recap and Preview (2 minutes)

**What to show:**
- Quick summary of key commands

**What to explain:**
- Recap Key Takeaways from the lesson file
- Preview next episode: "Service management with systemd — turning processes into permanent, managed services"

**Key moments:**
- "Processes are temporary, services are permanent. Next we learn how to make any process a service."
- Clean up any background processes started during the demo

---

## Post-Recording Notes

- Install htop before recording: `sudo apt install htop -y`
- Be careful with CPU-intensive demo processes — they can slow the server
- Kill all demo processes at the end: `killall sleep`, etc.
- Total demo commands: approximately 40-45 commands
- Consider using split terminal: htop on one side, command execution on the other
