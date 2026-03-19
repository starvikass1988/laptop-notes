# Lesson 21: Ports and Listening Services

## Topic
Understanding network ports, listening services, and the tools to inspect them — ss, netstat, lsof, and the landscape of well-known ports that every DevOps engineer must know by heart.

---

## WHY THIS MATTERS

Every application you deploy communicates over the network through ports. When your web server won't start because "address already in use," when your database refuses connections, when a security audit demands you identify all open ports on a production server — you need to understand ports and know how to inspect them. A single forgotten open port can become the entry point for a breach. A misconfigured listening address can expose internal services to the public internet. This lesson gives you the tools to see exactly what your server is doing on the network.

---

## Story: The Multi-Counter Bank Branch

Imagine a large bank branch with dozens of service counters, each numbered from 1 to 65535.

Counter 22 is always reserved for the **Security Vault Access** desk — only authorized personnel with special keys can use it (SSH). Counter 80 is the **General Enquiry** desk where anyone can walk in and ask questions (HTTP). Counter 443 is the **Private Consultation Room** where conversations happen behind soundproof glass (HTTPS).

Some counters are **permanently staffed** — the bank manager has assigned employees to sit there all day, waiting for customers. These are your **listening services**. Other counters are **temporarily occupied** — a customer walks up, conducts business, and leaves. These are **ephemeral ports** used by outgoing connections.

The bank's **floor manager** (that's you, the DevOps engineer) needs to walk the floor regularly. Which counters are staffed? Who is sitting there? Are any unauthorized people occupying counters they shouldn't be? Is someone running a side business from counter 8080 that nobody approved?

The `ss` command is your modern security camera system — fast, detailed, and always available. The older `netstat` command is like the retired guard who still knows the building but moves a bit slowly. And `lsof` is your master key that can open any door and tell you exactly who is inside and what they're doing.

**TCP counters** require a formal handshake — the customer approaches, the teller acknowledges, and they agree to begin a transaction. Every message is tracked, confirmed, and delivered in order. **UDP counters** are like the suggestion box — you drop your message in and hope someone reads it. Fast, but no guarantees.

When counter 80 is occupied but the web server claims it isn't running, the floor manager knows: someone else has taken that seat. Time to investigate.

---

## Diagram: Common Ports on a Server

```mermaid
graph TB
    subgraph "Server: 203.0.113.50"
        direction TB

        subgraph "Well-Known Ports (0-1023)"
            P22["Port 22<br/>SSH<br/>TCP"]
            P25["Port 25<br/>SMTP<br/>TCP"]
            P53["Port 53<br/>DNS<br/>TCP/UDP"]
            P80["Port 80<br/>HTTP<br/>TCP"]
            P443["Port 443<br/>HTTPS<br/>TCP"]
        end

        subgraph "Registered Ports (1024-49151)"
            P3306["Port 3306<br/>MySQL<br/>TCP"]
            P5432["Port 5432<br/>PostgreSQL<br/>TCP"]
            P6379["Port 6379<br/>Redis<br/>TCP"]
            P8080["Port 8080<br/>HTTP-Alt<br/>TCP"]
            P27017["Port 27017<br/>MongoDB<br/>TCP"]
        end

        subgraph "Ephemeral Ports (49152-65535)"
            EP1["Port 49200<br/>Client Connection"]
            EP2["Port 51433<br/>Client Connection"]
            EP3["Port 60122<br/>Client Connection"]
        end
    end

    CLIENT1["Client A<br/>Browser"] -->|"dst:443"| P443
    CLIENT2["Client B<br/>SSH Session"] -->|"dst:22"| P22
    CLIENT3["Client C<br/>App Server"] -->|"dst:3306"| P3306

    style P22 fill:#4CAF50,stroke:#333,color:#fff
    style P80 fill:#2196F3,stroke:#333,color:#fff
    style P443 fill:#2196F3,stroke:#333,color:#fff
    style P3306 fill:#FF9800,stroke:#333,color:#fff
    style P5432 fill:#FF9800,stroke:#333,color:#fff
    style P6379 fill:#f44336,stroke:#333,color:#fff
    style P27017 fill:#FF9800,stroke:#333,color:#fff
```

```mermaid
sequenceDiagram
    participant C as Client
    participant S as Server (Port 80)

    Note over C,S: TCP Three-Way Handshake
    C->>S: SYN (I want to connect)
    S->>C: SYN-ACK (OK, I acknowledge)
    C->>S: ACK (Connection established)

    Note over C,S: Data Transfer
    C->>S: HTTP GET /index.html
    S->>C: HTTP 200 OK + page content

    Note over C,S: Connection Teardown
    C->>S: FIN (I'm done)
    S->>C: FIN-ACK (OK, me too)
    C->>S: ACK (Goodbye)
```

---

## Well-Known Port Reference

| Port | Service | Protocol | Description |
|------|---------|----------|-------------|
| 20 | FTP Data | TCP | File transfer data channel |
| 21 | FTP Control | TCP | File transfer command channel |
| 22 | SSH | TCP | Secure shell, SCP, SFTP |
| 23 | Telnet | TCP | Unencrypted remote login (avoid!) |
| 25 | SMTP | TCP | Email sending |
| 53 | DNS | TCP/UDP | Domain name resolution |
| 67/68 | DHCP | UDP | Dynamic IP assignment |
| 80 | HTTP | TCP | Web traffic (unencrypted) |
| 110 | POP3 | TCP | Email retrieval |
| 143 | IMAP | TCP | Email retrieval (advanced) |
| 443 | HTTPS | TCP | Web traffic (encrypted) |
| 465 | SMTPS | TCP | Secure SMTP |
| 587 | SMTP Submission | TCP | Email submission |
| 993 | IMAPS | TCP | Secure IMAP |
| 995 | POP3S | TCP | Secure POP3 |
| 3306 | MySQL | TCP | MySQL database |
| 5432 | PostgreSQL | TCP | PostgreSQL database |
| 6379 | Redis | TCP | Redis cache/store |
| 8080 | HTTP-Alt | TCP | Alternative HTTP |
| 8443 | HTTPS-Alt | TCP | Alternative HTTPS |
| 9090 | Prometheus | TCP | Monitoring |
| 27017 | MongoDB | TCP | MongoDB database |

---

## TCP vs UDP

### TCP (Transmission Control Protocol)

```
Reliable, ordered, connection-oriented.
Think: Registered mail with tracking and delivery confirmation.

- Three-way handshake before data flows
- Every packet acknowledged
- Retransmission on packet loss
- Ordered delivery guaranteed
- Used by: HTTP, SSH, FTP, SMTP, databases
```

### UDP (User Datagram Protocol)

```
Fast, unordered, connectionless.
Think: Dropping a letter in a mailbox — no tracking, no confirmation.

- No handshake — just send
- No acknowledgment
- No retransmission
- No ordering guarantee
- Used by: DNS, DHCP, streaming, gaming, VoIP
```

---

## Command: ss (Socket Statistics)

The modern replacement for netstat. Faster, more informative, and always available on modern Linux systems.

### SYNTAX

```
ss [OPTIONS] [FILTER]
```

### KEY FLAGS

| Flag | Meaning | Example |
|------|---------|---------|
| `-t` | Show TCP sockets | `ss -t` |
| `-u` | Show UDP sockets | `ss -u` |
| `-l` | Show only listening sockets | `ss -l` |
| `-n` | Show numeric ports (don't resolve names) | `ss -n` |
| `-p` | Show process using the socket | `ss -p` |
| `-a` | Show all sockets (listening + established) | `ss -a` |
| `-4` | Show IPv4 only | `ss -4` |
| `-6` | Show IPv6 only | `ss -6` |
| `-s` | Show summary statistics | `ss -s` |
| `-o` | Show timer information | `ss -o` |
| `-e` | Show extended info | `ss -e` |
| `-i` | Show internal TCP info | `ss -i` |

### COMMON COMBINATIONS

```bash
# The DevOps Swiss Army knife — show all listening TCP ports with process info
ss -tlnp

# Output:
# State   Recv-Q  Send-Q  Local Address:Port   Peer Address:Port  Process
# LISTEN  0       128     0.0.0.0:22            0.0.0.0:*          users:(("sshd",pid=1234,fd=3))
# LISTEN  0       511     0.0.0.0:80            0.0.0.0:*          users:(("nginx",pid=5678,fd=6))
# LISTEN  0       128     127.0.0.1:3306        0.0.0.0:*          users:(("mysqld",pid=9012,fd=22))
# LISTEN  0       511     0.0.0.0:443           0.0.0.0:*          users:(("nginx",pid=5678,fd=7))
```

```bash
# Show all established connections
ss -tn state established

# Output:
# Recv-Q  Send-Q  Local Address:Port   Peer Address:Port
# 0       0       203.0.113.50:22      198.51.100.10:54321
# 0       0       203.0.113.50:443     192.0.2.15:49876
# 0       36      203.0.113.50:22      198.51.100.20:60001
```

```bash
# Show all UDP listening sockets
ss -ulnp

# Output:
# State   Recv-Q  Send-Q  Local Address:Port   Peer Address:Port  Process
# UNCONN  0       0       127.0.0.53%lo:53      0.0.0.0:*         users:(("systemd-resolve",pid=567,fd=12))
# UNCONN  0       0       0.0.0.0:68            0.0.0.0:*         users:(("dhclient",pid=890,fd=6))
```

```bash
# Show socket summary
ss -s

# Output:
# Total: 187
# TCP:   15 (estab 4, closed 2, orphaned 0, timewait 2)
# Transport  Total   IP    IPv6
# RAW        1       0     1
# UDP        4       3     1
# TCP        13      9     4
# INET       18      12    6
# FRAG       0       0     0
```

### FILTERING WITH ss

```bash
# Show connections to a specific port
ss -tn dst :443

# Show connections from a specific IP
ss -tn src 198.51.100.10

# Show connections to a specific destination
ss -tn dst 10.0.0.5

# Show sockets with a specific state
ss -t state time-wait
ss -t state established
ss -t state close-wait

# Combine filters
ss -tn '( dport = :443 or dport = :80 )'

# Show connections with send queue > 0 (potential issues)
ss -tn 'send-q > 0'
```

### UNDERSTANDING THE OUTPUT

```
State    Recv-Q  Send-Q  Local Address:Port     Peer Address:Port   Process
─────    ──────  ──────  ──────────────────     ──────────────────  ───────
LISTEN   0       128     0.0.0.0:22             0.0.0.0:*          sshd
│        │       │       │       │              │       │
│        │       │       │       └─ Port        │       └─ Any port
│        │       │       └─ All interfaces      └─ Any address
│        │       └─ Backlog (max pending)
│        └─ Pending connections
└─ Socket state

ESTAB    0       0       203.0.113.50:22        198.51.100.10:54321
│        │       │       │            │         │              │
│        │       │       │            └─ Local  │              └─ Remote
│        │       │       └─ Server IP   port    └─ Client IP      port
│        │       └─ Bytes in send buffer
│        └─ Bytes in receive buffer
└─ Established connection
```

### LISTENING ADDRESSES EXPLAINED

```
0.0.0.0:80      → Listening on ALL IPv4 interfaces (public + private)
:::80           → Listening on ALL IPv6 interfaces
127.0.0.1:3306  → Listening ONLY on localhost (not accessible externally)
::1:3306        → Listening ONLY on IPv6 localhost
10.0.0.5:8080   → Listening ONLY on the 10.0.0.5 interface
```

---

## Command: netstat (Network Statistics) — Legacy

Still found on many systems, but `ss` is preferred on modern Linux.

### SYNTAX

```
netstat [OPTIONS]
```

### KEY FLAGS

| Flag | Meaning | Example |
|------|---------|---------|
| `-t` | TCP connections | `netstat -t` |
| `-u` | UDP connections | `netstat -u` |
| `-l` | Listening sockets only | `netstat -l` |
| `-n` | Numeric output | `netstat -n` |
| `-p` | Show PID/program name | `netstat -p` |
| `-r` | Show routing table | `netstat -r` |
| `-s` | Show protocol statistics | `netstat -s` |
| `-i` | Show interface statistics | `netstat -i` |
| `-c` | Continuous output | `netstat -c` |

### COMMON USAGE

```bash
# Equivalent of ss -tlnp
sudo netstat -tlnp

# Output:
# Proto  Recv-Q  Send-Q  Local Address     Foreign Address   State     PID/Program name
# tcp    0       0       0.0.0.0:22        0.0.0.0:*         LISTEN    1234/sshd
# tcp    0       0       0.0.0.0:80        0.0.0.0:*         LISTEN    5678/nginx
# tcp    0       0       127.0.0.1:3306    0.0.0.0:*         LISTEN    9012/mysqld
```

```bash
# Show all connections with program names
sudo netstat -tanp

# Show interface statistics
netstat -i

# Output:
# Kernel Interface table
# Iface   MTU   RX-OK  RX-ERR  RX-DRP  TX-OK  TX-ERR  TX-DRP  Flg
# eth0    1500  98234   0       0       76543   0       0       BMRU
# lo      65536 12045   0       0       12045   0       0       LRU
```

```bash
# Show routing table
netstat -rn
# (equivalent to 'ip route' or 'route -n')
```

### INSTALLING netstat

```bash
# netstat is part of net-tools (not installed by default on modern distros)
sudo apt install net-tools      # Debian/Ubuntu
sudo yum install net-tools      # CentOS/RHEL
```

---

## Command: lsof (List Open Files)

Since everything in Linux is a file — including network sockets — `lsof` can show you which processes have which ports open.

### SYNTAX

```
lsof [OPTIONS]
```

### KEY FLAGS FOR NETWORKING

| Flag | Meaning | Example |
|------|---------|---------|
| `-i` | Show network connections | `lsof -i` |
| `-i :PORT` | Show specific port | `lsof -i :80` |
| `-i TCP` | Show only TCP | `lsof -i TCP` |
| `-i UDP` | Show only UDP | `lsof -i UDP` |
| `-P` | Don't resolve port names | `lsof -P` |
| `-n` | Don't resolve hostnames | `lsof -n` |
| `-p PID` | Show files for a PID | `lsof -p 1234` |
| `-u USER` | Show files for a user | `lsof -u www-data` |
| `+L1` | Show files with link count < 1 (deleted but open) | `lsof +L1` |

### COMMON USAGE

```bash
# What process is using port 80?
sudo lsof -i :80

# Output:
# COMMAND  PID     USER  FD   TYPE   DEVICE SIZE/OFF NODE NAME
# nginx    5678    root  6u   IPv4   12345  0t0      TCP  *:http (LISTEN)
# nginx    5679    www   7u   IPv4   12346  0t0      TCP  *:http (LISTEN)
# nginx    5679    www   3u   IPv4   23456  0t0      TCP  203.0.113.50:http->192.0.2.15:49876 (ESTABLISHED)
```

```bash
# Show all network connections with numeric output
sudo lsof -i -P -n

# Output:
# COMMAND    PID     USER   FD   TYPE   DEVICE SIZE/OFF NODE NAME
# sshd       1234    root   3u   IPv4   11111  0t0      TCP  *:22 (LISTEN)
# nginx      5678    root   6u   IPv4   22222  0t0      TCP  *:80 (LISTEN)
# nginx      5678    root   7u   IPv4   33333  0t0      TCP  *:443 (LISTEN)
# mysqld     9012    mysql  22u  IPv4   44444  0t0      TCP  127.0.0.1:3306 (LISTEN)
# redis      3456    redis  6u   IPv4   55555  0t0      TCP  127.0.0.1:6379 (LISTEN)
# sshd       7890    root   3u   IPv4   66666  0t0      TCP  203.0.113.50:22->198.51.100.10:54321 (ESTABLISHED)
```

```bash
# Who is using port 3306?
sudo lsof -i :3306 -P -n

# What ports does nginx have open?
sudo lsof -i -P -n | grep nginx

# Show all files open by a specific process
sudo lsof -p 5678

# Show deleted files still held open (disk space issue debugging)
sudo lsof +L1
```

### UNDERSTANDING lsof OUTPUT

```
COMMAND  PID   USER   FD    TYPE   DEVICE  SIZE/OFF  NODE  NAME
nginx    5678  root   6u    IPv4   12345   0t0       TCP   *:80 (LISTEN)
│        │     │      │     │      │       │         │     │     │
│        │     │      │     │      │       │         │     │     └─ State
│        │     │      │     │      │       │         │     └─ Address:Port
│        │     │      │     │      │       │         └─ Protocol
│        │     │      │     │      │       └─ File offset
│        │     │      │     │      └─ Device number
│        │     │      │     └─ File type (IPv4/IPv6)
│        │     │      └─ File descriptor (u=read/write)
│        │     └─ Running as user
│        └─ Process ID
└─ Process name
```

---

## Practical Scenarios

### Scenario 1: "Address Already in Use"

```bash
# Your app won't start — port 8080 is taken
# Step 1: Find what's using the port
sudo ss -tlnp | grep 8080
# LISTEN  0  128  *:8080  *:*  users:(("java",pid=4567,fd=12))

# Step 2: Identify the process
ps aux | grep 4567
# tomcat  4567  2.1  5.4 2345678 123456 ?  Sl  10:30  1:23 /usr/bin/java -jar app.jar

# Step 3: Decide — kill it or use a different port
sudo kill 4567        # Stop the process
# or
# Change your app to use port 8081
```

### Scenario 2: Security Audit — What's Listening?

```bash
# Get a complete picture of all listening services
sudo ss -tlnp    # TCP listeners
sudo ss -ulnp    # UDP listeners

# Combine for full report
sudo ss -tulnp | sort -k5

# Check for services listening on all interfaces (potential risk)
sudo ss -tlnp | grep '0.0.0.0\|:::'
# These are accessible from the network — verify each one is intentional
```

### Scenario 3: Connection Debugging

```bash
# Is the database accepting connections?
ss -tn dst :3306
# No output? No connections to MySQL.

# Is the service even listening?
ss -tln | grep 3306
# No output? MySQL isn't running or is on a different port.

# Check established connections to your web server
ss -tn state established dst :443 | wc -l
# 47  ← 47 active HTTPS connections
```

### Scenario 4: Find Processes with Most Connections

```bash
# Count connections per process
sudo ss -tnp state established | awk '{print $NF}' | sort | uniq -c | sort -rn | head
#  142 users:(("nginx",pid=5678,fd=...))
#   38 users:(("node",pid=3456,fd=...))
#    5 users:(("sshd",pid=1234,fd=...))
```

### Scenario 5: Monitor Connection States

```bash
# Check for connection issues
ss -tan | awk '{print $1}' | sort | uniq -c | sort -rn
#  47 ESTAB
#  12 TIME-WAIT
#   3 CLOSE-WAIT    ← watch for many CLOSE-WAIT (app not closing connections)
#   2 LISTEN
#   1 SYN-SENT
#   1 State

# Many TIME-WAIT: usually normal, connections recently closed
# Many CLOSE-WAIT: application bug — not closing connections properly
# Many SYN-SENT: outbound connection issues
# Many SYN-RECV: possible SYN flood attack
```

---

## Socket States Explained

```
LISTEN      → Waiting for incoming connections
SYN-SENT    → Connection request sent, waiting for response
SYN-RECV    → Connection request received, sent back SYN-ACK
ESTABLISHED → Active connection, data flowing
FIN-WAIT-1  → Started closing, sent FIN
FIN-WAIT-2  → Got ACK for our FIN, waiting for their FIN
CLOSE-WAIT  → Received FIN, need to close our side
CLOSING     → Both sides sent FIN simultaneously
LAST-ACK    → Sent our FIN after receiving theirs
TIME-WAIT   → Closed, waiting for stale packets to expire (2*MSL)
CLOSED      → Connection fully terminated
```

---

## Quick Reference: ss vs netstat vs lsof

| Task | ss | netstat | lsof |
|------|-----|---------|------|
| All TCP listeners | `ss -tlnp` | `netstat -tlnp` | `lsof -i TCP -P -n` |
| All UDP listeners | `ss -ulnp` | `netstat -ulnp` | `lsof -i UDP -P -n` |
| Who uses port 80? | `ss -tlnp \| grep :80` | `netstat -tlnp \| grep :80` | `lsof -i :80` |
| Active connections | `ss -tn` | `netstat -tn` | `lsof -i -P -n` |
| Speed | Fast | Slow | Medium |
| Default installed | Yes | No (net-tools) | Sometimes |

---

## The /etc/services File

```bash
# Linux maintains a mapping of port numbers to service names
cat /etc/services | head -30

# Search for a specific service
grep -w "3306" /etc/services
# mysql   3306/tcp

# This is what ss and netstat use when you DON'T use the -n flag
# Without -n: shows "http" instead of "80"
# With -n: shows "80" (faster, more precise)
```

---

## Key Takeaways

1. **Ports are numbered doors** (0-65535) through which network services communicate. Well-known ports (0-1023) require root to bind.

2. **TCP is reliable and ordered** (handshake, acknowledgment, retransmission). **UDP is fast and fire-and-forget** (no handshake, no guarantees).

3. **`ss -tlnp` is your go-to command** for seeing what's listening on your server. Memorize it — you'll use it daily.

4. **`lsof -i :PORT`** is the fastest way to find which process owns a specific port.

5. **Listening address matters**: `0.0.0.0` means accessible from everywhere, `127.0.0.1` means localhost only. Always verify your services bind to the correct address.

6. **Connection states tell stories**: many CLOSE-WAIT means your app has a connection leak. Many TIME-WAIT is usually normal. Many SYN-RECV could signal an attack.

7. **Always use `-n` flag** to prevent DNS lookups that slow down output and can be misleading.

8. **Regular port audits** are essential security hygiene — know every service that's listening and why it's there.

9. **`netstat` is legacy** but still useful on older systems. Prefer `ss` on modern Linux.

10. **Combine tools**: use `ss` to find the port, `lsof` to find the process, `ps` to understand the process, and `kill` to stop it if needed.
