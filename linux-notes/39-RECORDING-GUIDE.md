# Recording Guide: Lesson 39 - Monitoring Basics

## Total Estimated Time: 50-55 minutes

---

## Segment 1: Introduction and Story (5 minutes)

### What to Show
- Display the key metrics overview diagram (CPU, Memory, Disk I/O, Network)
- Show the Car Dashboard story on screen

### What to Explain
- Why monitoring matters: "You cannot fix what you cannot see"
- Tell the Car Dashboard story: speedometer=CPU, temp=memory, fuel=disk, RPM=load
- A running server is not necessarily a healthy server
- The goal: within 30 seconds, assess any server's health

### Talking Points
- "Every DevOps engineer should be able to diagnose a server in under a minute"
- "The tools we learn today are the first things you run when something is wrong"
- "These are the commands interviewers ask about"

---

## Segment 2: uptime and Load Average (8 minutes)

### What to Show
- Run `uptime` and explain every field
- Run `nproc` to show CPU cores
- Calculate load relative to cores

### What to Explain
- What load average actually measures (processes wanting CPU time)
- The three numbers: 1-min, 5-min, 15-min averages
- How to interpret relative to CPU core count
- The trend analysis table: what different patterns mean
- Rule of thumb: load < nproc = healthy

### Demo Steps
1. `uptime` - explain each field
2. `nproc` - show core count
3. "On this 4-core server, a load of 2.0 means 50% capacity"
4. Show the trend analysis: "1-min high, 15-min low = recent spike"
5. Generate load: `stress --cpu 4 --timeout 30` (install stress first)
6. Watch load climb: `watch -n 1 uptime`
7. After stress finishes, watch load recover

---

## Segment 3: free - Memory Analysis (8 minutes)

### What to Show
- Run `free -h` and explain every column
- Show the difference between free and available
- Demonstrate that low "free" is not always bad

### What to Explain
- Total, used, free, shared, buff/cache, available
- The key insight: Linux uses free memory for disk caching (this is good)
- Why "available" matters more than "free"
- When to worry: available < 10% of total, or swap growing
- Buff/cache is reclaimable memory

### Demo Steps
1. `free -h` - walk through each column
2. `free -hw` - wide output, separate buffers and cache
3. "Notice free is low but available is high - this is normal and healthy"
4. "Linux is using free RAM to cache disk reads - makes everything faster"
5. `free -h -s 2 -c 5` - watch memory over time
6. Create memory pressure: allocate a large amount of memory
7. Watch available decrease and swap increase

---

## Segment 4: htop Deep Dive (10 minutes)

### What to Show
- Launch htop and walk through the entire interface
- Show keyboard shortcuts
- Sort by CPU, sort by memory
- Filter processes, kill a process
- Tree view

### What to Explain
- The header: CPU bars, memory bars, tasks, load, uptime
- CPU bar colors: green=user, red=kernel, blue=low priority
- The process list: PID, USER, CPU%, MEM%, command
- Process states: R (running), S (sleeping), D (disk wait), Z (zombie)
- Keyboard shortcuts: P, M, T, F5, F9
- How to identify the problem process

### Demo Steps
1. Launch `htop`
2. Walk through the header section (CPU bars, memory, load)
3. Press `P` - sort by CPU
4. Press `M` - sort by memory
5. Press `F5` - tree view (show parent-child relationships)
6. Press `/` - search for a process (e.g., "nginx")
7. Press `u` - filter by user
8. Select a process, press `F9` - show kill options (do not actually kill)
9. Press `H` - toggle threads
10. Exit with `q`

---

## Segment 5: vmstat - The Big Picture (8 minutes)

### What to Show
- Run vmstat with interval
- Explain each column
- Show what happens under different types of load

### What to Explain
- vmstat gives CPU, memory, swap, and I/O in one view
- The procs section: r (run queue) and b (blocked)
- The memory section: swpd, free, buff, cache
- The swap section: si/so (swap in/out)
- The CPU section: us, sy, id, wa, st
- Key rules: r > cores = CPU bottleneck, si/so > 0 = memory pressure, wa > 10 = I/O issue

### Demo Steps
1. `vmstat 2 10` - run for 20 seconds
2. Explain first line (averages since boot - ignore it)
3. Walk through columns on subsequent lines
4. Generate CPU load: `stress --cpu 4 --timeout 20 &`
5. Watch r column climb and us% increase
6. Generate I/O load: `dd if=/dev/zero of=/tmp/testfile bs=1M count=1000 &`
7. Watch wa% increase and bo column spike
8. Clean up: `rm /tmp/testfile`

---

## Segment 6: iostat - Disk I/O (5 minutes)

### What to Show
- Run iostat with extended stats
- Explain the key columns
- Show disk utilization during I/O load

### What to Explain
- iostat shows disk read/write rates, latency, and utilization
- Key columns: r/s, w/s, await, %util
- High %util = disk is saturated
- High await = requests are waiting too long
- How to identify which disk is the bottleneck

### Demo Steps
1. `sudo apt install sysstat -y` (if not installed)
2. `iostat -x 2 5`
3. Walk through the columns
4. Generate disk I/O: `dd if=/dev/zero of=/tmp/iotest bs=1M count=500 &`
5. Run iostat again, show %util and await increase
6. Clean up: `rm /tmp/iotest`

---

## Segment 7: sar - Historical Data (5 minutes)

### What to Show
- Run sar for CPU, memory, and network
- Show historical data from earlier today

### What to Explain
- sar keeps historical data (other tools show only current state)
- How to look at CPU, memory, disk, network
- How to specify time ranges
- Where sar data is stored: /var/log/sysstat/
- Use case: "Something was slow at 3 AM" - sar tells you what happened

### Demo Steps
1. `sar -u 2 3` - CPU
2. `sar -r 2 3` - memory
3. `sar -n DEV 2 3` - network
4. `sar -u` - today's historical CPU data
5. `sar -u -s 10:00 -e 10:30` - specific time range

---

## Segment 8: The 30-Second Health Check and Wrap-Up (5 minutes)

### What to Show
- Run the quick health check commands in sequence
- Show the monitoring decision tree
- One-line health dashboard command

### What to Explain
- The systematic approach: uptime -> free -> df -> top -> iostat -> ss
- How to follow the decision tree when something is wrong
- These tools are for reactive debugging; next steps would be proactive monitoring (Prometheus, Grafana)

### Demo Steps
1. Run the 30-second health check sequence rapidly
2. Show the one-liner dashboard command
3. Walk through the decision tree diagram
4. "Server slow? Start here and follow the arrows"
5. Quick recap of all tools covered

### Homework
- Practice the 30-second health check on your VPS
- Use `stress` to simulate CPU, memory, and disk pressure
- Run each monitoring tool during the stress test
- Write down what each tool showed during the stress

---

## Technical Setup Notes

- Install sysstat, stress, and htop before recording
- Make sure sar has at least a few hours of data collected
- Have a server with some running services (nginx, postgresql) for realistic htop output
- Prepare the stress commands in advance
- Have two terminal windows: one for monitoring, one for generating load

## Common Recording Mistakes to Avoid

- Do not rush through vmstat columns - there are many and students need time
- When showing htop, pause on each section before moving to the next
- Always explain what "healthy" looks like before showing "unhealthy"
- Run vmstat with an interval (vmstat 2 5), never just `vmstat` alone (first line is averages)
- Remember to clean up test files created with dd
- Kill stress processes if they do not timeout properly
