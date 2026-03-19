# Lesson 39: Monitoring Basics

## Topic
Using htop, vmstat, iostat, free, uptime, load average, and sar to monitor system performance. Understanding CPU, memory, disk I/O, and network metrics.

---

## WHY THIS MATTERS

A server that is running is not necessarily a server that is running well. Your application might be responding, but if CPU is at 95%, memory is nearly exhausted, or disk I/O is saturated, you are one small spike away from a complete outage.

Monitoring is how you see inside your server. Without it, you are flying blind. You do not know if your recent deployment increased memory usage, if a runaway process is consuming all CPU, or if your disk is about to fill up.

Every DevOps engineer must be able to look at a server and within 30 seconds answer: Is this server healthy? What resource is under pressure? What is causing the problem? The tools in this lesson give you that ability.

---

## Story: The Car Dashboard

When you drive a car, you have a dashboard right in front of you. It shows:

- **Speedometer** (CPU usage) - How hard the engine is working
- **Temperature gauge** (memory usage) - Is the engine overheating?
- **Fuel gauge** (disk space) - How much capacity is left?
- **RPM meter** (load average) - Is the engine being pushed too hard?
- **Oil pressure light** (disk I/O) - Is the engine getting what it needs?
- **Check engine light** (error rates) - Something is wrong internally

A skilled driver glances at the dashboard regularly. They notice the temperature creeping up before the engine overheats. They see the fuel gauge dropping and plan a stop. They hear the RPMs climbing and shift gears.

A DevOps engineer reads their monitoring tools the same way. The goal is not to wait for the crash but to see the warning signs and act before the crash happens.

The tools in this lesson are your dashboard. Learn to read them at a glance.

---

## Key Metrics Overview

```mermaid
graph TD
    A[Server Health Metrics] --> B[CPU]
    A --> C[Memory]
    A --> D[Disk I/O]
    A --> E[Network]

    B --> B1[Usage %]
    B --> B2[Load Average]
    B --> B3[User vs System]
    B --> B4[I/O Wait]

    C --> C1[Total / Used / Free]
    C --> C2[Buffers / Cache]
    C --> C3[Swap Usage]
    C --> C4[Available Memory]

    D --> D1[Read/Write IOPS]
    D --> D2[Throughput MB/s]
    D --> D3[I/O Wait %]
    D --> D4[Disk Space %]

    E --> E1[Bandwidth In/Out]
    E --> E2[Connections]
    E --> E3[Errors/Drops]
    E --> E4[Latency]

    style A fill:#3498db,stroke:#2980b9,color:#fff
    style B fill:#e74c3c,stroke:#c0392b,color:#fff
    style C fill:#2ecc71,stroke:#27ae60,color:#fff
    style D fill:#f39c12,stroke:#e67e22,color:#fff
    style E fill:#9b59b6,stroke:#8e44ad,color:#fff
```

---

## uptime and Load Average

### SYNTAX

```
uptime
```

### OUTPUT

```
 10:30:00 up 45 days, 3:22,  2 users,  load average: 0.52, 0.78, 0.65
```

### Reading the Output

| Field | Meaning |
|-------|---------|
| `10:30:00` | Current time |
| `up 45 days, 3:22` | How long since last reboot |
| `2 users` | Currently logged in users |
| `load average: 0.52, 0.78, 0.65` | 1-min, 5-min, 15-min CPU load |

### Understanding Load Average

Load average represents the average number of processes waiting for CPU time.

```
Load Average Interpretation (for a 4-core CPU):

0.00 - 1.00  →  Light load (under 25% capacity)
1.00 - 4.00  →  Moderate load (25-100% capacity)
4.00 - 8.00  →  Heavy load (over capacity, processes waiting)
8.00+        →  Critical (severe CPU contention)

Rule of thumb: Load average should be less than the number of CPU cores.
```

```bash
# Check number of CPU cores
nproc

# Quick health check
# If load average / nproc > 1.0, the server is overloaded
```

### Trend Analysis

| 1-min | 5-min | 15-min | Interpretation |
|-------|-------|--------|----------------|
| 0.5 | 0.5 | 0.5 | Stable, light load |
| 4.0 | 1.0 | 0.5 | Recent spike, recovering |
| 0.5 | 2.0 | 4.0 | Load decreasing (good) |
| 4.0 | 4.0 | 4.0 | Sustained high load |
| 8.0 | 4.0 | 2.0 | Load increasing rapidly |

---

## free - Memory Usage

### SYNTAX

```
free [options]
```

### FLAGS

| Flag | Description |
|------|-------------|
| `-h` | Human-readable sizes |
| `-m` | Display in megabytes |
| `-g` | Display in gigabytes |
| `-s N` | Repeat every N seconds |
| `-c N` | Repeat N times |
| `-t` | Show total row |
| `-w` | Wide output (separate buffers and cache) |

### Usage

```bash
# Human-readable
free -h

# Wide output (recommended)
free -hw

# Repeat every 2 seconds, 5 times
free -h -s 2 -c 5
```

### OUTPUT (free -h)

```
               total        used        free      shared  buff/cache   available
Mem:           3.8Gi       1.2Gi       512Mi        64Mi       2.1Gi       2.3Gi
Swap:          2.0Gi       128Mi       1.9Gi
```

### Reading the Output

| Column | Description |
|--------|-------------|
| `total` | Total physical RAM |
| `used` | RAM in use by applications |
| `free` | Completely unused RAM |
| `shared` | Shared memory (tmpfs) |
| `buff/cache` | RAM used for disk cache and buffers |
| `available` | RAM available for new applications (free + reclaimable cache) |

### The Key Insight: Available, Not Free

**Do not panic if `free` is low.** Linux uses free memory for disk caching, which dramatically speeds up file operations. This cache is automatically released when applications need memory.

**The number that matters is `available`**, not `free`. Available memory is what your server can actually give to a new application.

```
If available < 10% of total → Memory pressure, investigate
If swap used > 0 and growing → Memory pressure, investigate
If available > 25% of total → Healthy
```

---

## htop - Interactive Process Monitor

### SYNTAX

```
htop [options]
```

### FLAGS

| Flag | Description |
|------|-------------|
| `-d N` | Refresh delay in tenths of seconds |
| `-u user` | Show only processes for user |
| `-p pid1,pid2` | Show only specific PIDs |
| `-t` | Tree view |
| `-s column` | Sort by column |

### htop Interface

```
  CPU[||||||||||||||||||||        42.3%]   Tasks: 128, 412 thr, 1 running
  CPU[||||||||||                  22.1%]   Load average: 0.52 0.78 0.65
  Mem[|||||||||||||||||||| 1.2G/3.8G  ]   Uptime: 45 days, 03:22:15
  Swp[||                   128M/2.0G  ]

    PID USER     PRI  NI  VIRT   RES   SHR S  CPU%  MEM%  TIME+  Command
   1234 postgres  20   0 256M   180M    8M S  12.3   4.7   2:30.45 postgres: writer process
   5678 www-data  20   0 128M    64M   32M S   8.1   1.7   1:15.22 nginx: worker process
   9012 node      20   0 512M   350M   12M S   5.6   9.2   0:45.33 node /app/server.js
   3456 root      20   0  10M     4M    3M S   0.1   0.1   0:00.05 /usr/sbin/sshd
```

### htop Keyboard Shortcuts

| Key | Action |
|-----|--------|
| `F1` or `h` | Help |
| `F2` or `S` | Setup (customize display) |
| `F3` or `/` | Search for process |
| `F4` or `\` | Filter processes |
| `F5` or `t` | Tree view |
| `F6` or `>` | Sort by column |
| `F9` or `k` | Kill process |
| `F10` or `q` | Quit |
| `Space` | Tag a process |
| `u` | Filter by user |
| `M` | Sort by memory |
| `P` | Sort by CPU |
| `T` | Sort by time |
| `I` | Invert sort order |
| `H` | Toggle user threads |

### What to Look For in htop

| Indicator | Healthy | Investigate |
|-----------|---------|-------------|
| CPU bars | Green (user), blue (low priority) | Red (kernel) or sustained 100% |
| Memory bar | Good mix of green and blue (cache) | All green (no cache room) |
| Swap | Empty or very low | Growing swap usage |
| Load average | Below core count | Above core count |
| Process state | S (sleeping) | D (uninterruptible, I/O wait) |

### Process States

| State | Meaning |
|-------|---------|
| `R` | Running (on CPU) |
| `S` | Sleeping (waiting for event) |
| `D` | Uninterruptible sleep (waiting for I/O) |
| `Z` | Zombie (finished, parent not cleaned up) |
| `T` | Stopped (by signal or debugger) |

---

## vmstat - Virtual Memory Statistics

### SYNTAX

```
vmstat [options] [delay [count]]
```

### FLAGS

| Flag | Description |
|------|-------------|
| `-w` | Wide output |
| `-t` | Add timestamp |
| `-S M` | Display sizes in megabytes |
| `-d` | Disk statistics |
| `-p partition` | Partition statistics |

### Usage

```bash
# Single snapshot
vmstat

# Update every 2 seconds, 10 times
vmstat 2 10

# Wide output with timestamps
vmstat -w -t 2 5
```

### OUTPUT (vmstat 2 5)

```
procs -----------memory---------- ---swap-- -----io---- -system-- ------cpu-----
 r  b   swpd   free   buff  cache   si   so    bi    bo   in   cs us sy id wa st
 1  0 131072 524288  65536 2097152    0    0    12    45  150  300 15  5 78  2  0
 0  0 131072 520192  65536 2101248    0    0     0    20  145  290 12  3 84  1  0
 2  1 131072 516096  65536 2101248    0    0     4   120  280  520 35 10 50  5  0
 0  0 131072 518144  65536 2101248    0    0     0    15  140  280  8  2 89  1  0
 1  0 131072 522240  65536 2099200    0    0     0    30  155  310 14  4 80  2  0
```

### Reading vmstat Output

| Section | Column | Description |
|---------|--------|-------------|
| **procs** | `r` | Processes waiting for CPU (run queue) |
| | `b` | Processes in uninterruptible sleep (blocked on I/O) |
| **memory** | `swpd` | Swap used (KB) |
| | `free` | Free memory (KB) |
| | `buff` | Buffer memory (KB) |
| | `cache` | Cache memory (KB) |
| **swap** | `si` | Swap in (KB/s) - reading from swap |
| | `so` | Swap out (KB/s) - writing to swap |
| **io** | `bi` | Blocks read from disk (blocks/s) |
| | `bo` | Blocks written to disk (blocks/s) |
| **system** | `in` | Interrupts per second |
| | `cs` | Context switches per second |
| **cpu** | `us` | User time % |
| | `sy` | System/kernel time % |
| | `id` | Idle time % |
| | `wa` | I/O wait time % |
| | `st` | Steal time % (virtualization overhead) |

### Key Indicators

```
r  > number of CPUs     → CPU bottleneck
b  > 0 (consistently)   → I/O bottleneck
si > 0 or so > 0        → Memory pressure (swapping)
wa > 10%                 → I/O bottleneck
us + sy > 80%            → CPU bottleneck
st > 5%                  → VM host is overloaded
```

---

## iostat - Disk I/O Statistics

### SYNTAX

```
iostat [options] [delay [count]]
```

### FLAGS

| Flag | Description |
|------|-------------|
| `-x` | Extended statistics |
| `-h` | Human-readable |
| `-d` | Disk only (no CPU) |
| `-p` | Per-partition stats |
| `-k` | Display in kilobytes |
| `-m` | Display in megabytes |

### Usage

```bash
# Install if not present
sudo apt install sysstat -y

# Basic output
iostat

# Extended stats, every 2 seconds
iostat -x 2 5

# Disk only, extended, human-readable
iostat -dxh 2 5
```

### OUTPUT (iostat -x)

```
Device     r/s     w/s   rkB/s   wkB/s  rrqm/s  wrqm/s  %rrqm  %wrqm  r_await  w_await  aqu-sz  rareq-sz  wareq-sz  svctm  %util
sda       15.20   42.30  240.5   680.2    2.30    18.50  13.14  30.43     1.20     2.50    0.12     15.82     16.08   0.35   2.01
sdb        0.50    1.20    8.0    48.0    0.00     0.80   0.00  40.00     0.80     1.00    0.00     16.00     40.00   0.80   0.14
```

### Key iostat Columns

| Column | Description | Healthy | Concerning |
|--------|-------------|---------|------------|
| `r/s` | Reads per second | - | - |
| `w/s` | Writes per second | - | - |
| `rkB/s` | Read throughput | - | - |
| `wkB/s` | Write throughput | - | - |
| `r_await` | Average read latency (ms) | < 10ms | > 20ms |
| `w_await` | Average write latency (ms) | < 10ms | > 20ms |
| `aqu-sz` | Average queue size | < 1 | > 5 |
| `%util` | Device utilization | < 60% | > 80% |

---

## sar - System Activity Reporter

sar collects and reports system activity data. It is the most comprehensive monitoring tool, with historical data.

### SYNTAX

```
sar [options] [interval [count]]
```

### FLAGS

| Flag | Description |
|------|-------------|
| `-u` | CPU utilization |
| `-r` | Memory utilization |
| `-b` | I/O and transfer rate |
| `-d` | Block device activity |
| `-n DEV` | Network device statistics |
| `-n SOCK` | Socket statistics |
| `-q` | Queue length and load averages |
| `-A` | All available reports |
| `-f file` | Read from a saved file |
| `-s HH:MM` | Start time |
| `-e HH:MM` | End time |

### Usage

```bash
# CPU usage every 2 seconds, 5 times
sar -u 2 5

# Memory usage
sar -r 2 5

# Network statistics
sar -n DEV 2 5

# Disk I/O
sar -d 2 5

# Historical data (today's)
sar -u

# Historical data from a specific date
sar -u -f /var/log/sysstat/sa19

# CPU from 10:00 to 12:00
sar -u -s 10:00 -e 12:00
```

### OUTPUT (sar -u 2 5)

```
Linux 5.15.0-94-generic (server)   03/19/2026   _x86_64_  (4 CPU)

10:30:00 AM     CPU     %user     %nice   %system   %iowait    %steal     %idle
10:30:02 AM     all     12.50      0.00      3.75      1.25      0.00     82.50
10:30:04 AM     all     15.00      0.00      5.00      2.50      0.00     77.50
10:30:06 AM     all      8.75      0.00      2.50      0.50      0.00     88.25
10:30:08 AM     all     22.50      0.00      7.50      3.75      0.00     66.25
10:30:10 AM     all     10.00      0.00      3.00      1.00      0.00     86.00
Average:        all     13.75      0.00      4.35      1.80      0.00     80.10
```

### OUTPUT (sar -r 2 3)

```
10:30:00 AM kbmemfree kbmemused  %memused kbbuffers  kbcached  kbcommit   %commit
10:30:02 AM    524288   3473408     86.87     65536   2097152   4194304     62.50
10:30:04 AM    520192   3477504     86.97     65536   2101248   4198400     62.56
10:30:06 AM    528384   3469312     86.77     65536   2099200   4190208     62.44
Average:       524288   3473408     86.87     65536   2099200   4194304     62.50
```

---

## Quick Health Check Commands

### The 30-Second Server Check

```bash
# 1. Load and uptime
uptime

# 2. Memory
free -h

# 3. Disk space
df -h

# 4. CPU and process overview
top -bn1 | head -20

# 5. Disk I/O
iostat -x 1 2 | tail -10

# 6. Network connections
ss -s

# 7. Top processes by CPU
ps aux --sort=-%cpu | head -10

# 8. Top processes by memory
ps aux --sort=-%mem | head -10
```

### One-Line Health Dashboard

```bash
echo "=== $(hostname) ===" && uptime && echo "---" && free -h | grep Mem && echo "---" && df -h / | tail -1 && echo "---" && echo "Top CPU:" && ps aux --sort=-%cpu | head -3
```

---

## Monitoring Decision Tree

```mermaid
graph TD
    A[Server Slow/Unresponsive] --> B{Check Load Average<br/>uptime}
    B -->|High Load| C{Check CPU<br/>htop / vmstat}
    B -->|Normal Load| D{Check Memory<br/>free -h}

    C -->|High User %| E[Application Issue<br/>Profile the app]
    C -->|High System %| F[Kernel Issue<br/>Check drivers, syscalls]
    C -->|High I/O Wait| G{Check Disk I/O<br/>iostat -x}

    D -->|Low Available| H[Memory Pressure<br/>Find memory hog]
    D -->|Normal| I{Check Disk Space<br/>df -h}

    G -->|High Utilization| J[Disk Bottleneck<br/>Check queries, optimize]
    G -->|Normal| K[Network Issue<br/>Check connections]

    H --> H1[ps aux --sort=-%mem]
    I -->|Disk Full| L[Clean up logs<br/>logrotate]
    I -->|Normal| M[Check application<br/>logs for errors]

    style A fill:#e74c3c,stroke:#c0392b,color:#fff
    style E fill:#f39c12,stroke:#e67e22,color:#fff
    style F fill:#f39c12,stroke:#e67e22,color:#fff
    style J fill:#f39c12,stroke:#e67e22,color:#fff
    style H fill:#f39c12,stroke:#e67e22,color:#fff
    style L fill:#f39c12,stroke:#e67e22,color:#fff
```

---

## Practical Scenarios

### Scenario 1: High CPU

```bash
# Identify the process
htop    # Sort by CPU (press P)

# Or
ps aux --sort=-%cpu | head -10

# Check if it is I/O wait
vmstat 1 5    # Look at wa column

# If user time is high, profile the application
# If system time is high, check strace
strace -p <PID> -c -S time    # System call analysis
```

### Scenario 2: Running Out of Memory

```bash
# Check memory
free -h

# Find the memory hog
ps aux --sort=-%mem | head -10

# Check for memory leaks (growing RSS over time)
watch -n 5 'ps aux --sort=-%mem | head -5'

# Check if swapping
vmstat 1 5    # Look at si/so columns
```

### Scenario 3: Slow Disk I/O

```bash
# Check disk utilization
iostat -x 1 5

# Find which processes are doing I/O
iotop    # If installed: sudo apt install iotop

# Check disk space
df -h
df -ih    # Check inode usage too
```

---

## Key Takeaways

1. **The first three commands on any server**: `uptime`, `free -h`, `df -h`. They tell you load, memory, and disk in seconds.

2. **Load average measures demand, not usage.** A load of 4.0 on a 4-core server means all cores are busy. A load of 8.0 means processes are waiting. Compare to `nproc` output.

3. **Available memory is what matters, not free memory.** Linux uses free RAM for caching. High buff/cache with low available is fine. Low available is a problem.

4. **htop is your interactive dashboard.** It shows CPU, memory, processes, and more in real time. Press P for CPU sort, M for memory sort, F5 for tree view.

5. **vmstat shows the big picture.** CPU, memory, swap, and I/O in one view. Run `vmstat 2 10` and look for patterns: high r (CPU queue), non-zero si/so (swapping), high wa (I/O wait).

6. **iostat reveals disk bottlenecks.** High `%util` means the disk is saturated. High `await` means requests are waiting too long. Both indicate disk I/O problems.

7. **I/O wait is the hidden killer.** It shows as CPU time, but the CPU is actually idle, waiting for disk. High wa% in vmstat or top means your bottleneck is the disk, not the CPU.

8. **sar provides historical data.** Unlike other tools that show current state, sar keeps records. Use it to compare today's performance with yesterday's or last week's.

9. **Follow the decision tree.** Server slow? Check load. High load? Check CPU vs I/O wait. Low memory? Find the hog. Full disk? Clean logs. Systematic debugging beats guessing.

10. **Monitor trends, not snapshots.** A single reading means little. Watch values over time. Is CPU increasing? Is available memory shrinking? Trends tell you where problems are heading.
