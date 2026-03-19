# File 09: Process Management

**Topic:** ps, top, htop, kill, signals, nice, bg/fg, nohup, and understanding the Linux process lifecycle

**WHY THIS MATTERS:** Every application, service, and command you run on a Linux server is a process. As a DevOps engineer, you need to know what is running, how much resources it is consuming, how to stop runaway processes, and how to manage long-running tasks. When a server is slow, the first thing you do is check processes. When a deployment is stuck, you need to identify and kill the blocking process. Process management is the heartbeat monitoring of your server.

---

## Story: The Railway Control Room

Imagine the process management system in Linux as a Railway Control Room — like the one at New Delhi Railway Station, one of the busiest in India. Every train (process) on the network has a unique train number (PID — Process ID). The control room has a massive display board (like `top` or `htop`) showing every train: which platform it is on, where it is headed, how fast it is going, and whether it is on time or delayed.

Some trains are express trains (high priority/nice value) that get preferential track access. Some are passenger trains (normal priority) that wait when express trains pass. And some trains are goods trains (low priority/high nice value) that only run when the tracks are free. The station master (the kernel scheduler) decides which train gets the track next.

Sometimes a train breaks down on the track (zombie process) — it is not going anywhere, but it is still occupying a slot on the display board. The control room needs to clear it. Sometimes a train needs to be stopped immediately for safety (SIGKILL) — no warning, just halt. Other times, the control room sends a polite signal to the driver to stop at the next station (SIGTERM). And sometimes you need a train to keep running even after the control room operator goes home for the night — that is `nohup`.

---

## Process State Diagram

```mermaid
stateDiagram-v2
    [*] --> Created: fork()/exec()

    Created --> Ready: Admitted to<br/>run queue

    Ready --> Running: Scheduler<br/>picks process
    Running --> Ready: Time slice<br/>expired / preempted

    Running --> Sleeping: Waiting for<br/>I/O or event
    Sleeping --> Ready: I/O complete /<br/>event received

    Running --> Stopped: SIGSTOP /<br/>SIGTSTP (Ctrl+Z)
    Stopped --> Ready: SIGCONT<br/>(fg / bg)

    Running --> Zombie: Process exits<br/>but parent has<br/>not read status
    Zombie --> [*]: Parent calls<br/>wait() / waitpid()

    Running --> [*]: Normal exit /<br/>SIGKILL

    state Running {
        [*] --> UserMode
        UserMode --> KernelMode: System call
        KernelMode --> UserMode: Return
    }
```

---

## Part 1: Understanding Processes

### What is a process?

A process is a running instance of a program. When you type `ls`, the shell creates a new process that runs the `ls` binary, produces output, and then exits.

### Key process attributes:

| Attribute | Description |
|-----------|-------------|
| PID | Process ID — unique number for each process |
| PPID | Parent Process ID — the process that created this one |
| UID | User ID — who owns the process |
| State | Running, Sleeping, Stopped, Zombie |
| Nice | Priority value (-20 to 19, lower = higher priority) |
| %CPU | CPU usage percentage |
| %MEM | Memory usage percentage |
| TTY | Terminal associated with the process |
| CMD | The command that started the process |

### The process hierarchy:

```bash
# PID 1 is always the init system (systemd on modern Linux)
ps -p 1
```

**EXPECTED OUTPUT:**
```
    PID TTY          TIME CMD
      1 ?        00:00:02 systemd
```

Every process is a child of another process. The entire process tree starts from PID 1.

---

## Part 2: Viewing Processes — `ps`

### Command: `ps`

**SYNTAX:**
```bash
ps [options]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `aux` | All processes, user-oriented format, include those without a TTY |
| `-e` or `-A` | All processes |
| `-f` | Full format (shows PPID, etc.) |
| `-u user` | Processes owned by a specific user |
| `-p PID` | Show specific process |
| `--sort=-%mem` | Sort by memory usage (descending) |
| `--sort=-%cpu` | Sort by CPU usage (descending) |
| `--forest` | Show process tree |

### Example — All processes:
```bash
ps aux | head -15
```

**EXPECTED OUTPUT:**
```
USER         PID %CPU %MEM    VSZ   RSS TTY      STAT START   TIME COMMAND
root           1  0.0  0.5 167316 11732 ?        Ss   09:00   0:02 /sbin/init
root           2  0.0  0.0      0     0 ?        S    09:00   0:00 [kthreadd]
root           3  0.0  0.0      0     0 ?        I<   09:00   0:00 [rcu_gp]
root          14  0.0  0.0      0     0 ?        I    09:00   0:00 [rcu_sched]
root          15  0.0  0.0      0     0 ?        S    09:00   0:00 [migration/0]
root         233  0.0  0.3  33760  6892 ?        Ss   09:00   0:00 /lib/systemd/systemd-journald
root         262  0.0  0.2  22420  5136 ?        Ss   09:00   0:00 /lib/systemd/systemd-udevd
systemd+     401  0.0  0.3  19168  6428 ?        Ss   09:00   0:00 /lib/systemd/systemd-resolved
root         456  0.0  0.1   6952  3024 ?        Ss   09:00   0:00 /usr/sbin/cron -f
message+     458  0.0  0.2   8668  4564 ?        Ss   09:00   0:00 /usr/bin/dbus-daemon --system
root         462  0.0  0.5  30112  9936 ?        Ss   09:00   0:00 /usr/bin/python3 /usr/bin/networkd
root         464  0.0  0.3  15420  6296 ?        Ss   09:00   0:00 /lib/systemd/systemd-logind
root         468  0.0  0.3  13796  6440 ?        Ss   09:00   0:00 sshd: /usr/sbin/sshd -D
devops       678  0.0  0.2   8884  5124 pts/0    Ss   10:00   0:00 -bash
```

### Understanding the STAT column:

| Code | Meaning |
|------|---------|
| `S` | Sleeping (waiting for event) |
| `R` | Running |
| `D` | Uninterruptible sleep (usually I/O) |
| `T` | Stopped |
| `Z` | Zombie |
| `s` | Session leader |
| `+` | Foreground process group |
| `l` | Multi-threaded |
| `<` | High priority (negative nice) |
| `N` | Low priority (positive nice) |

### Example — Process tree:
```bash
ps -ef --forest | head -25
```

**EXPECTED OUTPUT:**
```
UID          PID    PPID  C STIME TTY          TIME CMD
root           1       0  0 09:00 ?        00:00:02 /sbin/init
root         233       1  0 09:00 ?        00:00:00  \_ /lib/systemd/systemd-journald
root         262       1  0 09:00 ?        00:00:00  \_ /lib/systemd/systemd-udevd
root         456       1  0 09:00 ?        00:00:00  \_ /usr/sbin/cron -f
root         468       1  0 09:00 ?        00:00:00  \_ sshd: /usr/sbin/sshd -D
root         670     468  0 10:00 ?        00:00:00      \_ sshd: devops [priv]
devops       677     670  0 10:00 ?        00:00:00          \_ sshd: devops@pts/0
devops       678     677  0 10:00 pts/0    00:00:00              \_ -bash
devops       712     678  0 10:00 pts/0    00:00:00                  \_ ps -ef --forest
```

### Example — Top memory-consuming processes:
```bash
ps aux --sort=-%mem | head -10
```

### Example — Top CPU-consuming processes:
```bash
ps aux --sort=-%cpu | head -10
```

### Example — Processes by a specific user:
```bash
ps -u devops -f
```

**EXPECTED OUTPUT:**
```
UID          PID    PPID  C STIME TTY          TIME CMD
devops       677     670  0 10:00 ?        00:00:00 sshd: devops@pts/0
devops       678     677  0 10:00 pts/0    00:00:00 -bash
```

---

## Part 3: Real-Time Monitoring — `top`

### Command: `top`

Interactive real-time process viewer.

**SYNTAX:**
```bash
top [options]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-d N` | Refresh every N seconds |
| `-u user` | Show only processes for a user |
| `-p PID` | Monitor specific PID(s) |
| `-n N` | Exit after N iterations |
| `-b` | Batch mode (for scripting) |

### Example:
```bash
top
```

**EXPECTED OUTPUT:**
```
top - 10:30:00 up  1:30,  1 user,  load average: 0.08, 0.03, 0.01
Tasks:  92 total,   1 running,  91 sleeping,   0 stopped,   0 zombie
%Cpu(s):  0.3 us,  0.2 sy,  0.0 ni, 99.3 id,  0.0 wa,  0.0 hi,  0.2 si,  0.0 st
MiB Mem :    976.4 total,    412.3 free,    152.8 used,    411.3 buff/cache
MiB Swap:      0.0 total,      0.0 free,      0.0 used.    672.5 avail Mem

    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
      1 root      20   0  167316  11732   8164 S   0.0   1.2   0:02.10 systemd
    233 root      20   0   33760   6892   5916 S   0.0   0.7   0:00.45 systemd-journal
    262 root      20   0   22420   5136   3272 S   0.0   0.5   0:00.30 systemd-udevd
    468 root      20   0   13796   6440   5512 S   0.0   0.6   0:00.05 sshd
    678 devops    20   0    8884   5124   3360 S   0.0   0.5   0:00.20 bash
```

### Understanding the header:

| Line | What it shows |
|------|--------------|
| Line 1 | Uptime, users, load averages (1min, 5min, 15min) |
| Line 2 | Task counts by state |
| Line 3 | CPU usage breakdown (us=user, sy=system, id=idle, wa=I/O wait) |
| Line 4 | Memory usage |
| Line 5 | Swap usage |

### Interactive keys in `top`:

| Key | Action |
|-----|--------|
| `q` | Quit |
| `M` | Sort by memory |
| `P` | Sort by CPU |
| `k` | Kill a process (enter PID) |
| `r` | Renice a process |
| `u` | Filter by user |
| `1` | Toggle individual CPU cores |
| `c` | Show full command path |
| `f` | Select display fields |
| `h` | Help |

### Example — Batch mode for scripting:
```bash
top -bn1 | head -20
```

---

## Part 4: Better Monitoring — `htop`

### Command: `htop`

An improved, colorful, interactive process viewer.

**Installation:**
```bash
sudo apt install htop -y
```

**SYNTAX:**
```bash
htop [options]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-u user` | Show only processes for a user |
| `-p PID` | Monitor specific PIDs |
| `-t` | Tree view |
| `-d N` | Update every N tenths of a second |

### Key advantages over `top`:

| Feature | top | htop |
|---------|-----|------|
| Color | Limited | Full color |
| Scroll | No | Yes (mouse + arrow keys) |
| Tree view | Limited | Built-in (F5) |
| Search | No | Yes (F3) |
| Filter | Limited | Yes (F4) |
| Mouse support | No | Yes |
| Kill without PID | No | Select + F9 |
| Setup | Not configurable | F2 to customize |

### Interactive keys in `htop`:

| Key | Action |
|-----|--------|
| `F1` | Help |
| `F2` | Setup/Configure |
| `F3` | Search by name |
| `F4` | Filter |
| `F5` | Tree view |
| `F6` | Sort by column |
| `F9` | Kill selected process |
| `F10` | Quit |
| `u` | Filter by user |
| `t` | Toggle tree view |
| `Space` | Tag/untag process |

---

## Part 5: Sending Signals — `kill`, `killall`, `pkill`

### Understanding Signals

Signals are messages sent to processes. They are the primary mechanism for process control.

### Important signals:

| Signal | Number | Action | Description |
|--------|--------|--------|-------------|
| `SIGHUP` | 1 | Terminate/Reload | Hangup — often used to reload configuration |
| `SIGINT` | 2 | Terminate | Interrupt — same as pressing Ctrl+C |
| `SIGQUIT` | 3 | Core dump | Quit — generates a core dump |
| `SIGKILL` | 9 | Terminate | CANNOT be caught or ignored — forceful kill |
| `SIGTERM` | 15 | Terminate | Graceful termination (DEFAULT signal) |
| `SIGSTOP` | 19 | Stop | CANNOT be caught — pauses process |
| `SIGTSTP` | 20 | Stop | Terminal stop — same as Ctrl+Z |
| `SIGCONT` | 18 | Continue | Resume a stopped process |
| `SIGUSR1` | 10 | User-defined | Application-specific |
| `SIGUSR2` | 12 | User-defined | Application-specific |

### Command: `kill`

Sends a signal to a process by PID.

**SYNTAX:**
```bash
kill [signal] PID
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-l` | List all signals |
| `-s SIGNAL` | Send specific signal |
| `-9` | Send SIGKILL (force kill) |
| `-15` | Send SIGTERM (graceful, default) |

### Example — Graceful termination:
```bash
kill 1234        # Sends SIGTERM (default)
kill -15 1234    # Same as above, explicit
kill -SIGTERM 1234  # Same, using signal name
```

### Example — Force kill:
```bash
kill -9 1234     # SIGKILL — process cannot ignore this
kill -SIGKILL 1234  # Same, using signal name
```

### Example — Reload configuration:
```bash
kill -HUP 1234   # Sends SIGHUP — many daemons reload config on this signal
```

### The proper kill sequence:
```bash
# Step 1: Try graceful termination first
kill PID

# Step 2: Wait a few seconds
sleep 2

# Step 3: Check if process is still running
ps -p PID

# Step 4: If still running, force kill
kill -9 PID
```

### Command: `killall`

Kills processes by NAME (not PID).

**SYNTAX:**
```bash
killall [options] process_name
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-i` | Interactive (confirm each kill) |
| `-u user` | Kill only processes owned by user |
| `-s SIGNAL` | Specify signal |
| `-w` | Wait for processes to die |

### Example:
```bash
killall nginx
killall -9 python3
killall -u bob     # Kill all of bob's processes
```

### Command: `pkill`

Kill processes by pattern matching on the name.

**SYNTAX:**
```bash
pkill [options] pattern
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-u user` | Match processes by user |
| `-f` | Match against full command line |
| `-signal` | Specify signal |

### Example:
```bash
pkill -f "python3 app.py"   # Kill process matching full command
pkill -u devops python3      # Kill devops's python3 processes
```

### Command: `pgrep`

Like pkill but shows PIDs instead of killing.

```bash
pgrep -la nginx
```

**EXPECTED OUTPUT:**
```
468 nginx: master process /usr/sbin/nginx
469 nginx: worker process
470 nginx: worker process
```

---

## Part 6: Process Priority — `nice` and `renice`

### Command: `nice`

Start a process with a modified priority.

**Nice values:** -20 (highest priority) to 19 (lowest priority). Default is 0. Only root can set negative nice values.

**SYNTAX:**
```bash
nice -n VALUE command
```

### Example — Run a backup at low priority:
```bash
nice -n 15 tar -czf /tmp/backup.tar.gz /home/devops/
```

### Example — Run a critical task at high priority (root only):
```bash
sudo nice -n -10 /opt/critical-job.sh
```

### Command: `renice`

Change the priority of a running process.

**SYNTAX:**
```bash
renice [-n] VALUE -p PID
```

### Example:
```bash
# Find the PID
pgrep -la tar
```

**EXPECTED OUTPUT:**
```
1234 tar -czf /tmp/backup.tar.gz /home/devops/
```

```bash
# Lower its priority (higher nice value = lower priority)
renice -n 19 -p 1234
```

**EXPECTED OUTPUT:**
```
1234 (process ID) old priority 15, new priority 19
```

---

## Part 7: Background and Foreground Jobs — `bg`, `fg`, `jobs`

### Running processes in the background:

```bash
# Start a command in the background with &
sleep 100 &
```

**EXPECTED OUTPUT:**
```
[1] 1234
```

The `[1]` is the job number, `1234` is the PID.

### Suspending and resuming:

```bash
# Start a long-running command in the foreground
ping google.com

# Press Ctrl+Z to suspend it
^Z
```

**EXPECTED OUTPUT:**
```
[1]+  Stopped                 ping google.com
```

### Command: `jobs`

List background and stopped jobs.

```bash
jobs
```

**EXPECTED OUTPUT:**
```
[1]+  Stopped                 ping google.com
[2]-  Running                 sleep 100 &
```

### Command: `fg`

Bring a job to the foreground.

```bash
fg %1      # Bring job 1 to foreground
fg         # Bring most recent job to foreground
```

### Command: `bg`

Resume a stopped job in the background.

```bash
bg %1      # Resume job 1 in background
```

### Practical workflow:

```bash
# Start a long compile
make -j4

# It is taking too long, but you need the terminal
# Press Ctrl+Z to suspend
^Z

# Resume it in the background
bg

# Check it is running
jobs

# Continue with other work...
# When ready, bring it back
fg
```

---

## Part 8: Keeping Processes Alive — `nohup` and `disown`

### Command: `nohup`

Run a command that survives after you log out (immune to SIGHUP).

**SYNTAX:**
```bash
nohup command [arguments] &
```

### Example:
```bash
nohup python3 /opt/data-processor.py &
```

**EXPECTED OUTPUT:**
```
[1] 5678
nohup: ignoring input and appending output to 'nohup.out'
```

The output goes to `nohup.out` in the current directory.

### Example — With custom output file:
```bash
nohup python3 /opt/data-processor.py > /var/log/processor.log 2>&1 &
```

### Command: `disown`

Remove a job from the shell's job table (so it survives logout).

```bash
# Start a process
python3 long-script.py &

# Remove it from the job table
disown %1

# Now even if you log out, the process continues
```

### When to use each:

| Method | Use Case |
|--------|----------|
| `nohup` | Starting a process you know will need to survive logout |
| `disown` | A process is already running and you realize you need to log out |
| `screen/tmux` | Interactive sessions that need to persist (covered later) |
| `systemd service` | Permanent background services (next episode) |

---

## Part 9: Other Useful Process Commands

### Command: `pstree`

Show processes as a tree.

```bash
pstree -p | head -20
```

**EXPECTED OUTPUT:**
```
systemd(1)─┬─accounts-daemon(401)─┬─{accounts-daemon}(403)
            │                      └─{accounts-daemon}(410)
            ├─cron(456)
            ├─dbus-daemon(458)
            ├─networkd-dispat(462)
            ├─rsyslogd(463)─┬─{rsyslogd}(475)
            │                ├─{rsyslogd}(476)
            │                └─{rsyslogd}(477)
            ├─sshd(468)───sshd(670)───sshd(677)───bash(678)───pstree(720)
            ├─systemd-journal(233)
            ├─systemd-logind(464)
            ├─systemd-resolve(401)
            └─systemd-udevd(262)
```

### Command: `lsof`

List open files (and network connections) by processes.

```bash
# See what files a process has open
sudo lsof -p 468 | head -10
```

```bash
# See what process is using a port
sudo lsof -i :22
```

**EXPECTED OUTPUT:**
```
COMMAND PID    USER   FD   TYPE DEVICE SIZE/OFF NODE NAME
sshd    468    root    3u  IPv4  16895      0t0  TCP *:ssh (LISTEN)
sshd    468    root    4u  IPv6  16897      0t0  TCP *:ssh (LISTEN)
```

```bash
# See all network connections
sudo lsof -i -P -n | head -15
```

### Command: `watch`

Repeat a command at regular intervals.

```bash
# Monitor process count every 2 seconds
watch -n 2 "ps aux | wc -l"
```

### Command: `time`

Measure how long a command takes.

```bash
time find / -name "*.conf" 2>/dev/null | wc -l
```

**EXPECTED OUTPUT:**
```
342

real    0m0.845s
user    0m0.125s
sys     0m0.312s
```

---

## Part 10: Monitoring System Resources

### Command: `uptime`

```bash
uptime
```

**EXPECTED OUTPUT:**
```
 10:30:00 up  1:30,  1 user,  load average: 0.08, 0.03, 0.01
```

### Understanding load average:

Load averages show system load over 1, 5, and 15 minutes.

| Load Average | Meaning (1 CPU system) |
|-------------|----------------------|
| `0.0 - 0.7` | System is idle/light load |
| `0.7 - 1.0` | System is well utilized |
| `1.0` | System is at capacity |
| `> 1.0` | Processes are waiting (overloaded) |

> **Rule of thumb:** Load average should be less than the number of CPU cores. On a 4-core system, load average 3.5 is fine.

### Command: `vmstat`

Virtual memory statistics.

```bash
vmstat 1 5    # Print every 1 second, 5 times
```

**EXPECTED OUTPUT:**
```
procs -----------memory---------- ---swap-- -----io---- -system-- ------cpu-----
 r  b   swpd   free   buff  cache   si   so    bi    bo   in   cs us sy id wa st
 0  0      0 422180  34560 241672    0    0    42    18   68  132  0  0 99  0  0
 0  0      0 422180  34560 241672    0    0     0     0   52  105  0  0 100 0  0
 0  0      0 422180  34560 241672    0    0     0     0   48   98  0  0 100 0  0
 0  0      0 422180  34560 241672    0    0     0     0   55  110  0  0 100 0  0
 0  0      0 422180  34560 241672    0    0     0    16   60  115  0  0 100 0  0
```

### Command: `iostat`

I/O statistics (install with `sudo apt install sysstat`).

```bash
iostat -x 1 3
```

---

## Part 11: Practical Process Management Scenarios

### Scenario 1: Finding what is consuming all the CPU

```bash
# Quick check
ps aux --sort=-%cpu | head -5

# Continuous monitoring
top -d 1
```

### Scenario 2: Finding what is consuming all the memory

```bash
ps aux --sort=-%mem | head -5
free -h
```

### Scenario 3: Killing a runaway process

```bash
# Find it
ps aux | grep "runaway-script"

# Try graceful kill first
kill PID

# If it does not stop
kill -9 PID
```

### Scenario 4: Running a long task and logging out

```bash
# Method 1: nohup
nohup ./long-migration.sh > migration.log 2>&1 &
echo $!    # Save the PID
# Now safe to log out

# Method 2: Using screen (if available)
screen -S migration
./long-migration.sh
# Press Ctrl+A, then D to detach
# Log back in later: screen -r migration
```

### Scenario 5: Check which process is using a port

```bash
sudo lsof -i :80
# or
sudo ss -tlnp | grep :80
```

**EXPECTED OUTPUT:**
```
LISTEN  0  511  0.0.0.0:80  0.0.0.0:*  users:(("nginx",pid=1234,fd=6))
```

---

## Key Takeaways

1. Every running program is a process with a unique PID; all processes form a tree starting from PID 1 (systemd).
2. `ps aux` shows all processes; add `--sort=-%cpu` or `--sort=-%mem` to find resource hogs quickly.
3. `top` provides real-time monitoring; `htop` is the enhanced version with color, scrolling, and mouse support.
4. Always try `kill PID` (SIGTERM, graceful) before resorting to `kill -9 PID` (SIGKILL, forceful) — SIGTERM lets processes clean up.
5. Common signals: SIGTERM (15) for graceful stop, SIGKILL (9) for force stop, SIGHUP (1) for configuration reload.
6. `nice` sets priority when starting a process; `renice` changes priority of a running process — lower nice value means higher priority.
7. Ctrl+Z suspends a process, `bg` resumes it in the background, `fg` brings it to the foreground, and `jobs` lists all.
8. `nohup` makes a process survive logout; `disown` does the same for already-running processes.
9. `lsof -i :PORT` shows which process is using a specific port — essential for debugging "address already in use" errors.
10. Load average should be less than your CPU core count; consistently high load average indicates the server needs more resources or optimization.
