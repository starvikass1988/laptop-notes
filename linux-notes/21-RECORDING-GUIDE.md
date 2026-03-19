# Recording Guide: Lesson 21 — Ports and Listening Services

## Total Estimated Time: 45-55 minutes

---

## Segment 1: Introduction and the Bank Branch Story (5-7 minutes)

### What to Show
- A clean terminal connected to your VPS
- Optionally, a whiteboard or slide with the bank branch metaphor

### What to Explain
- Open with: "Every server is like a bank with 65,535 service counters"
- Walk through the bank branch story — counter 22 (SSH), counter 80 (HTTP), counter 443 (HTTPS)
- Explain that "listening" means a process is sitting at a counter waiting for customers
- Distinguish between permanently staffed counters (listening services) and temporarily occupied counters (ephemeral ports)
- Set up why this matters: security audits, debugging "address already in use," understanding what your server exposes

### Key Points to Hit
- Ports range from 0-65535
- Well-known ports (0-1023) need root privileges
- Registered ports (1024-49151) for applications
- Ephemeral ports (49152-65535) for client connections

---

## Segment 2: TCP vs UDP Concepts (4-5 minutes)

### What to Show
- The Mermaid sequence diagram of the TCP three-way handshake
- Draw or show the comparison between TCP (registered mail) and UDP (dropping letter in mailbox)

### What to Explain
- TCP: reliable, ordered, connection-oriented — the three-way handshake (SYN, SYN-ACK, ACK)
- UDP: fast, unordered, connectionless — just send and hope
- Which services use which: HTTP/SSH/databases use TCP, DNS/DHCP/streaming use UDP
- Why this matters for DevOps: different debugging approaches for TCP vs UDP issues

### Key Points to Hit
- TCP guarantees delivery; UDP does not
- TCP has connection states (we'll see them with ss)
- Most services you manage will be TCP

---

## Segment 3: Well-Known Ports Tour (3-4 minutes)

### What to Show
- The Mermaid diagram of common ports on a server
- The port reference table from the lesson
- `cat /etc/services | head -50` on the terminal
- `grep -w "3306" /etc/services`

### What to Explain
- Walk through the most critical ports every DevOps engineer must memorize: 22, 25, 53, 80, 443, 3306, 5432, 6379, 8080, 27017
- Explain the /etc/services file — the system's port-to-name mapping
- Mention that the `-n` flag in ss/netstat bypasses this file for speed

### Key Points to Hit
- Memorize at least the top 10 ports
- /etc/services is just a reference file, not a configuration

---

## Segment 4: The ss Command — Your Primary Tool (10-12 minutes)

### What to Show
- Run each command live on the VPS:
  - `ss -tlnp` (the money command)
  - `ss -ulnp` (UDP listeners)
  - `ss -tn state established` (active connections)
  - `ss -s` (summary)
  - `ss -tn dst :22` (filter by port)
  - `ss -tan | awk '{print $1}' | sort | uniq -c | sort -rn` (state counts)

### What to Explain
- Break down each flag: -t (TCP), -l (listening), -n (numeric), -p (process)
- Walk through the output column by column: State, Recv-Q, Send-Q, Local Address:Port, Peer Address:Port, Process
- Explain listening addresses: 0.0.0.0 vs 127.0.0.1 vs specific IP — this is CRITICAL for security
- Show filtering capabilities: by state, by port, by address
- Explain the Recv-Q and Send-Q columns — what non-zero values mean

### Key Points to Hit
- `ss -tlnp` is the command you'll use most in your career
- 0.0.0.0 means "accessible from anywhere" — security implication
- 127.0.0.1 means "localhost only" — safe from external access
- Process column shows exactly what's listening

---

## Segment 5: The netstat Command — Legacy but Relevant (4-5 minutes)

### What to Show
- `sudo apt install net-tools` (if not installed)
- `sudo netstat -tlnp` and compare output to `ss -tlnp`
- `netstat -i` for interface statistics
- `netstat -rn` for routing table

### What to Explain
- netstat is the older tool — same flags as ss for the most part
- It's slower because it reads /proc files differently
- Still found in many scripts, documentation, and older systems
- You need to know both, but prefer ss

### Key Points to Hit
- Same flags work: -tlnp, -ulnp, etc.
- Requires net-tools package on modern distros
- Still appears in interview questions and existing scripts

---

## Segment 6: The lsof Command — The Deep Inspector (6-8 minutes)

### What to Show
- `sudo lsof -i :22 -P -n` (who owns port 22?)
- `sudo lsof -i -P -n` (all network files)
- `sudo lsof -i :80` (if nginx/apache is running)
- `sudo lsof -p <PID>` (all files for a specific process)
- `sudo lsof -u root -i -P -n` (network files for root)

### What to Explain
- "Everything is a file" in Linux — network sockets are files too
- lsof shows the file descriptor, type, protocol, and state
- Walk through the output columns: COMMAND, PID, USER, FD, TYPE, DEVICE, SIZE/OFF, NODE, NAME
- Explain FD column: numbers with u (read/write), r (read), w (write)
- When to use lsof vs ss: lsof for "who owns this port?", ss for "what ports are open?"

### Key Points to Hit
- `lsof -i :PORT` is the fastest way to find who's using a port
- Always use -P -n for speed and clarity
- lsof can also show regular files, not just network sockets

---

## Segment 7: Practical Scenarios — Live Debugging (8-10 minutes)

### What to Show
- **Scenario 1: Address already in use**
  - Start a Python HTTP server: `python3 -m http.server 8080 &`
  - Try to start another: `python3 -m http.server 8080` — see the error
  - Use `ss -tlnp | grep 8080` to find the culprit
  - Use `lsof -i :8080` for more detail
  - Kill the process and retry

- **Scenario 2: Security audit**
  - Run `sudo ss -tulnp` to get the full picture
  - Identify each service and whether it should be there
  - Point out anything listening on 0.0.0.0 vs 127.0.0.1

- **Scenario 3: Connection count analysis**
  - `ss -tn state established | wc -l`
  - `ss -tan | awk '{print $1}' | sort | uniq -c | sort -rn`
  - Explain what each state means and what's normal vs concerning

### What to Explain
- Walk through the diagnostic thought process step by step
- This is the workflow you'll use in production incidents
- Combine ss + lsof + ps for complete picture

### Key Points to Hit
- Real debugging is methodical: find the port, find the process, understand the process, decide action
- Security auditing starts with knowing what's listening
- Connection state analysis reveals application health

---

## Segment 8: Socket States and Wrap-Up (3-4 minutes)

### What to Show
- The socket states reference from the lesson
- A quick diagram of the TCP state machine (optional)

### What to Explain
- Walk through the most important states: LISTEN, ESTABLISHED, TIME-WAIT, CLOSE-WAIT
- CLOSE-WAIT accumulation = application bug (not closing connections)
- TIME-WAIT is normal — the OS keeping the socket reserved briefly after close
- SYN-RECV flood could indicate a SYN flood attack

### What to Explain in Summary
- Recap: ss -tlnp is your daily driver
- lsof -i :PORT for "who owns this?"
- Always check listening addresses for security
- Practice these commands until they're muscle memory
- Preview: next lesson is a hands-on networking lab

---

## Technical Requirements
- A VPS with at least SSH, and ideally nginx or another web server running
- net-tools package installed for netstat demo
- lsof installed
- A few services running (SSH, web server, database if possible) to show real output
- Terminal with good font size for readability

## Common Mistakes to Avoid During Recording
- Forgetting `sudo` with -p flag (process info requires root)
- Not explaining the difference between 0.0.0.0 and 127.0.0.1 clearly enough
- Glossing over TCP states — students need to understand these for debugging
- Moving too fast through ss output — walk through each column
