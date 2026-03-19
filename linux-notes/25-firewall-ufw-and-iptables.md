# Lesson 25: Firewall — UFW and iptables

## Topic
Securing your server with firewalls — UFW for simple, human-friendly rules, iptables for granular control, rate limiting to prevent abuse, and the security mindset of denying by default.

---

## WHY THIS MATTERS

A server without a firewall is a house with no doors — anyone can walk in. Every port your server exposes is a potential entry point for attackers. Automated bots scan the entire internet constantly, looking for open ports, default credentials, and unpatched services. A properly configured firewall is your first and most critical line of defense. UFW (Uncomplicated Firewall) makes this accessible, while iptables gives you surgical precision when you need it. Rate limiting protects against brute-force attacks and denial of service. This isn't advanced security — it's the bare minimum.

---

## Story: The Society Gate Security

Imagine a gated residential society with a single main entrance and a guard stationed there 24/7.

The **default policy** is the guard's standing order. In a strict society, the order is: **"Deny everyone unless they're on the list."** This is the "deny by default" policy — the foundation of firewall security.

The **allow list** is like the register of authorized visitors:
- "Allow anyone delivering mail" → `ufw allow 25/tcp` (SMTP)
- "Allow anyone visiting the community website" → `ufw allow 80/tcp` (HTTP)
- "Allow the maintenance team from Company X" → `ufw allow from 10.0.0.0/24 to any port 22` (SSH from specific network)

The **deny list** handles explicit rejections:
- "Never let that door-to-door salesman in again" → `ufw deny from 198.51.100.5`
- "Block all visitors after midnight" → time-based rules in iptables

**Rate limiting** is the guard saying: "You can knock on the gate 6 times per minute. After that, I'm not answering." This stops someone from hammering the gate with a battering ram (brute-force attacks).

The guard processes visitors in order — checking rules from top to bottom. The **first matching rule wins**. If rule 3 says "allow" and rule 7 says "deny" for the same visitor, rule 3 takes effect and rule 7 is never checked.

**iptables** is the master security blueprint — it defines exactly how every packet is inspected, routed, transformed, or dropped. It's powerful but complex. **UFW** is the friendly front-desk interface that translates your simple instructions into the iptables blueprint behind the scenes.

When the society's residents complain that a service isn't accessible, the guard checks the rulebook. When an intruder gets in, the guard reviews the logs. The guard never sleeps, never forgets, and processes thousands of visitors per second.

---

## Diagram: Packet Through Firewall Rules

```mermaid
flowchart TD
    PACKET["Incoming Packet<br/>Source: 198.51.100.10<br/>Dest Port: 22 (SSH)"]

    PACKET --> DEFAULT{"Default Policy?"}
    DEFAULT -->|"Check Rules First"| R1

    R1{"Rule 1:<br/>Allow 80/tcp from any"}
    R1 -->|"No match<br/>(port is 22, not 80)"| R2

    R2{"Rule 2:<br/>Allow 443/tcp from any"}
    R2 -->|"No match<br/>(port is 22, not 443)"| R3

    R3{"Rule 3:<br/>Allow 22/tcp from<br/>10.0.0.0/24"}
    R3 -->|"No match<br/>(source is 198.51.100.10)"| R4

    R4{"Rule 4:<br/>Limit 22/tcp from any"}
    R4 -->|"MATCH!<br/>(port 22, from any)"| RATELIMIT

    RATELIMIT{"Rate limit check:<br/>< 6 connections in 30s?"}
    RATELIMIT -->|"Yes, under limit"| ACCEPT["ACCEPT<br/>Packet allowed through"]
    RATELIMIT -->|"No, over limit"| DROP_RATE["DROP<br/>Too many attempts"]

    R4 -->|"If no match"| POLICY{"Default Policy:<br/>DROP"}
    POLICY --> DROP["DROP<br/>Packet silently discarded"]

    style PACKET fill:#2196F3,stroke:#333,color:#fff
    style ACCEPT fill:#4CAF50,stroke:#333,color:#fff
    style DROP fill:#f44336,stroke:#333,color:#fff
    style DROP_RATE fill:#f44336,stroke:#333,color:#fff
    style RATELIMIT fill:#FF9800,stroke:#333,color:#fff
```

```mermaid
flowchart LR
    subgraph "iptables Chains"
        direction TB
        PREROUTE["PREROUTING<br/>(before routing decision)"]
        INPUT["INPUT<br/>(destined for this server)"]
        FORWARD["FORWARD<br/>(passing through server)"]
        OUTPUT["OUTPUT<br/>(from this server)"]
        POSTROUTE["POSTROUTING<br/>(after routing decision)"]
    end

    INTERNET["Internet"] --> PREROUTE
    PREROUTE -->|"For me"| INPUT
    PREROUTE -->|"Not for me"| FORWARD
    INPUT --> SERVER["Server Process<br/>(nginx, sshd, etc.)"]
    SERVER --> OUTPUT
    FORWARD --> POSTROUTE
    OUTPUT --> POSTROUTE
    POSTROUTE --> INTERNET2["Internet"]

    style INPUT fill:#4CAF50,stroke:#333,color:#fff
    style OUTPUT fill:#2196F3,stroke:#333,color:#fff
    style FORWARD fill:#FF9800,stroke:#333,color:#fff
```

---

## UFW (Uncomplicated Firewall)

UFW is a user-friendly frontend for iptables. It translates simple commands into complex iptables rules.

### Basic UFW Commands

```bash
# Check status
sudo ufw status
# Status: inactive

# Check status with more detail
sudo ufw status verbose
sudo ufw status numbered    # Shows rule numbers (needed for deletion)
```

### Enabling UFW

```bash
# CRITICAL: Allow SSH BEFORE enabling, or you'll lock yourself out!
sudo ufw allow 22/tcp

# Now enable the firewall
sudo ufw enable
# Command may disrupt existing ssh connections. Proceed with operation (y|n)? y
# Firewall is active and enabled on system startup

# WARNING: If you enable UFW without allowing SSH,
# you will be LOCKED OUT of your server.
# Always allow SSH first!
```

### Allow Rules

```bash
# Allow a specific port (TCP)
sudo ufw allow 80/tcp        # HTTP
sudo ufw allow 443/tcp       # HTTPS
sudo ufw allow 22/tcp        # SSH

# Allow a port on both TCP and UDP
sudo ufw allow 53            # DNS (both protocols)

# Allow by service name (checks /etc/services)
sudo ufw allow ssh
sudo ufw allow http
sudo ufw allow https

# Allow from a specific IP
sudo ufw allow from 198.51.100.10

# Allow from a specific IP to a specific port
sudo ufw allow from 198.51.100.10 to any port 22

# Allow from a subnet
sudo ufw allow from 10.0.0.0/24 to any port 3306

# Allow from a subnet to a specific port with protocol
sudo ufw allow from 10.0.0.0/24 to any port 5432 proto tcp

# Allow a port range
sudo ufw allow 8000:8100/tcp
```

### Deny Rules

```bash
# Deny a specific port
sudo ufw deny 23/tcp         # Block Telnet

# Deny from a specific IP
sudo ufw deny from 198.51.100.5

# Deny from a specific IP to a specific port
sudo ufw deny from 198.51.100.5 to any port 22

# Deny a subnet
sudo ufw deny from 203.0.113.0/24
```

### Reject vs Deny

```bash
# DENY: Silently drop the packet (attacker doesn't know if port exists)
sudo ufw deny 23/tcp

# REJECT: Send back "connection refused" (attacker knows port exists but is blocked)
sudo ufw reject 23/tcp

# Best practice: Use DENY for external-facing rules (gives less information to attackers)
```

### Rate Limiting

```bash
# Rate limit SSH — allows 6 connections in 30 seconds from a single IP
sudo ufw limit 22/tcp

# This is the BEST practice for SSH — allows normal use but blocks brute-force
# If someone tries more than 6 connections in 30 seconds, they're temporarily blocked

# Rate limit with specific source
sudo ufw limit from 0.0.0.0/0 to any port 22 proto tcp
```

### Delete Rules

```bash
# Delete by rule
sudo ufw delete allow 80/tcp

# Delete by rule number (recommended)
sudo ufw status numbered
# Output:
# Status: active
#      To                         Action      From
#      --                         ------      ----
# [ 1] 22/tcp                     LIMIT       Anywhere
# [ 2] 80/tcp                     ALLOW       Anywhere
# [ 3] 443/tcp                    ALLOW       Anywhere
# [ 4] 22/tcp (v6)                LIMIT       Anywhere (v6)

sudo ufw delete 2    # Deletes rule allowing port 80
```

### Insert Rules (Order Matters!)

```bash
# Insert a rule at a specific position
# Rules are checked top to bottom — first match wins

# Insert a deny rule BEFORE the general allow
sudo ufw insert 1 deny from 198.51.100.5 to any port 80

# Now rule 1 blocks that IP, even though a later rule allows port 80 from anywhere
```

### Default Policies

```bash
# Set default policies (applied when no rules match)
sudo ufw default deny incoming     # Block all incoming (RECOMMENDED)
sudo ufw default allow outgoing    # Allow all outgoing (usually fine)
sudo ufw default deny routed       # Block forwarded traffic

# The secure baseline:
# Deny incoming + Allow outgoing + Explicit allow rules for needed services
```

### Managing UFW

```bash
# Disable firewall
sudo ufw disable

# Reset ALL rules
sudo ufw reset

# Reload rules (after manual config changes)
sudo ufw reload

# Show raw iptables rules UFW generated
sudo iptables -L -n --line-numbers

# Check UFW logs
sudo tail -f /var/log/ufw.log
```

### COMPLETE UFW SETUP EXAMPLE

```bash
# Step 1: Set secure defaults
sudo ufw default deny incoming
sudo ufw default allow outgoing

# Step 2: Allow essential services
sudo ufw limit 22/tcp                              # SSH with rate limiting
sudo ufw allow 80/tcp                              # HTTP
sudo ufw allow 443/tcp                             # HTTPS

# Step 3: Allow internal services from specific sources
sudo ufw allow from 10.0.0.0/24 to any port 3306   # MySQL from internal network
sudo ufw allow from 10.0.0.0/24 to any port 6379   # Redis from internal network

# Step 4: Allow monitoring
sudo ufw allow from 10.0.0.50 to any port 9090     # Prometheus from monitoring server

# Step 5: Enable the firewall
sudo ufw enable

# Step 6: Verify
sudo ufw status verbose

# Output:
# Status: active
# Logging: on (low)
# Default: deny (incoming), allow (outgoing), disabled (routed)
# New profiles: skip
#
# To                         Action      From
# --                         ------      ----
# 22/tcp                     LIMIT       Anywhere
# 80/tcp                     ALLOW       Anywhere
# 443/tcp                    ALLOW       Anywhere
# 3306/tcp                   ALLOW       10.0.0.0/24
# 6379/tcp                   ALLOW       10.0.0.0/24
# 9090/tcp                   ALLOW       10.0.0.50
```

---

## iptables Basics

iptables is the underlying firewall system. UFW generates iptables rules, but sometimes you need direct control.

### Concepts

```
TABLE:   filter (default), nat, mangle, raw
CHAIN:   INPUT, OUTPUT, FORWARD, PREROUTING, POSTROUTING
TARGET:  ACCEPT, DROP, REJECT, LOG, RETURN
MATCH:   -s (source), -d (dest), --dport (dest port), -p (protocol), -i (interface)
```

### SYNTAX

```
iptables -A CHAIN [MATCH CONDITIONS] -j TARGET
```

### Viewing Rules

```bash
# List all rules (default filter table)
sudo iptables -L -n --line-numbers

# Output:
# Chain INPUT (policy ACCEPT)
# num  target     prot opt source               destination
# 1    ACCEPT     all  --  0.0.0.0/0            0.0.0.0/0            state RELATED,ESTABLISHED
# 2    DROP       all  --  0.0.0.0/0            0.0.0.0/0            state INVALID
# 3    ACCEPT     tcp  --  0.0.0.0/0            0.0.0.0/0            tcp dpt:22
# 4    ACCEPT     tcp  --  0.0.0.0/0            0.0.0.0/0            tcp dpt:80
# 5    ACCEPT     tcp  --  0.0.0.0/0            0.0.0.0/0            tcp dpt:443

# List with packet counts
sudo iptables -L -n -v

# List specific chain
sudo iptables -L INPUT -n --line-numbers

# List NAT rules
sudo iptables -t nat -L -n
```

### Adding Rules

```bash
# Allow SSH
sudo iptables -A INPUT -p tcp --dport 22 -j ACCEPT

# Allow HTTP and HTTPS
sudo iptables -A INPUT -p tcp --dport 80 -j ACCEPT
sudo iptables -A INPUT -p tcp --dport 443 -j ACCEPT

# Allow established connections (CRITICAL — without this, responses are blocked)
sudo iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# Allow loopback
sudo iptables -A INPUT -i lo -j ACCEPT

# Allow from specific IP
sudo iptables -A INPUT -s 10.0.0.50 -p tcp --dport 3306 -j ACCEPT

# Allow from subnet
sudo iptables -A INPUT -s 10.0.0.0/24 -p tcp --dport 5432 -j ACCEPT

# Allow ICMP (ping)
sudo iptables -A INPUT -p icmp --icmp-type echo-request -j ACCEPT

# Drop everything else (set as default policy)
sudo iptables -P INPUT DROP
sudo iptables -P FORWARD DROP
sudo iptables -P OUTPUT ACCEPT
```

### Rate Limiting with iptables

```bash
# Limit SSH to 6 connections per 30 seconds per IP
sudo iptables -A INPUT -p tcp --dport 22 \
    -m conntrack --ctstate NEW \
    -m recent --set --name SSH

sudo iptables -A INPUT -p tcp --dport 22 \
    -m conntrack --ctstate NEW \
    -m recent --update --seconds 30 --hitcount 6 --name SSH \
    -j DROP

# Using the limit module
sudo iptables -A INPUT -p tcp --dport 80 \
    -m limit --limit 25/minute --limit-burst 100 \
    -j ACCEPT

# Log then drop
sudo iptables -A INPUT -p tcp --dport 22 \
    -m recent --update --seconds 30 --hitcount 6 --name SSH \
    -j LOG --log-prefix "SSH-BRUTE-FORCE: "

sudo iptables -A INPUT -p tcp --dport 22 \
    -m recent --update --seconds 30 --hitcount 6 --name SSH \
    -j DROP
```

### Deleting Rules

```bash
# Delete by rule number
sudo iptables -D INPUT 3

# Delete by specification
sudo iptables -D INPUT -p tcp --dport 23 -j ACCEPT

# Flush all rules (DANGEROUS — removes everything)
sudo iptables -F

# Flush a specific chain
sudo iptables -F INPUT
```

### Inserting Rules at a Position

```bash
# Insert at position 1 (top of chain)
sudo iptables -I INPUT 1 -s 198.51.100.5 -j DROP
```

### Saving and Restoring Rules

```bash
# iptables rules are LOST on reboot unless saved!

# Debian/Ubuntu:
sudo apt install iptables-persistent
sudo netfilter-persistent save
sudo netfilter-persistent reload

# Or manually:
sudo iptables-save > /etc/iptables/rules.v4
sudo ip6tables-save > /etc/iptables/rules.v6

# Restore manually:
sudo iptables-restore < /etc/iptables/rules.v4
```

### COMPLETE iptables SETUP

```bash
#!/bin/bash
# Secure iptables setup

# Flush existing rules
sudo iptables -F
sudo iptables -X

# Set default policies
sudo iptables -P INPUT DROP
sudo iptables -P FORWARD DROP
sudo iptables -P OUTPUT ACCEPT

# Allow loopback
sudo iptables -A INPUT -i lo -j ACCEPT

# Allow established connections
sudo iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# Drop invalid packets
sudo iptables -A INPUT -m state --state INVALID -j DROP

# Allow SSH with rate limiting
sudo iptables -A INPUT -p tcp --dport 22 -m conntrack --ctstate NEW \
    -m recent --set --name SSH
sudo iptables -A INPUT -p tcp --dport 22 -m conntrack --ctstate NEW \
    -m recent --update --seconds 30 --hitcount 6 --name SSH -j DROP
sudo iptables -A INPUT -p tcp --dport 22 -j ACCEPT

# Allow HTTP and HTTPS
sudo iptables -A INPUT -p tcp --dport 80 -j ACCEPT
sudo iptables -A INPUT -p tcp --dport 443 -j ACCEPT

# Allow ICMP (ping)
sudo iptables -A INPUT -p icmp --icmp-type echo-request -j ACCEPT

# Allow internal network access to MySQL
sudo iptables -A INPUT -s 10.0.0.0/24 -p tcp --dport 3306 -j ACCEPT

# Log dropped packets (optional — can be noisy)
sudo iptables -A INPUT -j LOG --log-prefix "IPTABLES-DROP: " --log-level 4

# Save rules
sudo netfilter-persistent save

echo "Firewall configured successfully."
sudo iptables -L -n --line-numbers
```

---

## UFW vs iptables — When to Use Which

| Aspect | UFW | iptables |
|--------|-----|----------|
| Complexity | Simple | Complex |
| Learning curve | Low | Steep |
| Use case | Most servers | Custom requirements |
| Rate limiting | Basic (`limit`) | Advanced (recent, conntrack) |
| NAT/routing | Limited | Full control |
| Logging | Basic | Granular |
| Docker compatibility | Can conflict | Better control |
| Persistence | Automatic | Manual (need to save) |
| Best for | Web servers, VPSes | Load balancers, routers, complex setups |

**Rule of Thumb:** Start with UFW. Move to iptables only when UFW can't do what you need.

---

## Practical Scenarios

### Scenario 1: Secure a Web Server

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw limit 22/tcp
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw enable
```

### Scenario 2: Database Server (Internal Only)

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw limit 22/tcp
sudo ufw allow from 10.0.0.0/24 to any port 5432
sudo ufw enable
# Database only accessible from internal network
```

### Scenario 3: Block a Specific Attacker

```bash
# You see brute-force attempts from 198.51.100.5 in your logs
sudo ufw insert 1 deny from 198.51.100.5

# Block an entire subnet
sudo ufw insert 1 deny from 203.0.113.0/24
```

### Scenario 4: Temporary Access for Debugging

```bash
# Open a port temporarily
sudo ufw allow 8080/tcp

# Debug your issue...

# Close it when done
sudo ufw delete allow 8080/tcp
```

---

## Firewall Logging

```bash
# Enable UFW logging
sudo ufw logging on
sudo ufw logging medium    # Options: off, low, medium, high, full

# View firewall logs
sudo tail -f /var/log/ufw.log

# Sample log entry:
# [UFW BLOCK] IN=eth0 OUT= MAC=... SRC=198.51.100.5 DST=203.0.113.50
#   LEN=60 TOS=0x00 PREC=0x00 TTL=49 ID=12345 DF PROTO=TCP SPT=54321
#   DPT=22 WINDOW=65535 RES=0x00 SYN URGP=0

# Key fields:
# SRC=198.51.100.5   → Attacker's IP
# DST=203.0.113.50   → Your server
# DPT=22             → Target port (SSH)
# SYN                → Connection attempt
# [UFW BLOCK]        → Action taken
```

---

## Common Firewall Mistakes

```
MISTAKE 1: Enabling firewall without allowing SSH
RESULT:    Locked out of your server
FIX:       Always: ufw allow 22/tcp BEFORE ufw enable

MISTAKE 2: Forgetting ESTABLISHED,RELATED rule (iptables)
RESULT:    Server can't receive responses to its own requests
FIX:       Always include: -m state --state ESTABLISHED,RELATED -j ACCEPT

MISTAKE 3: Not saving iptables rules
RESULT:    Rules lost on reboot
FIX:       Install iptables-persistent, run netfilter-persistent save

MISTAKE 4: Using REJECT instead of DROP for external
RESULT:    Attacker gets confirmation the port exists
FIX:       Use DROP for external-facing rules

MISTAKE 5: Allowing too-wide access (0.0.0.0/0 for databases)
RESULT:    Database exposed to the internet
FIX:       Restrict to specific IPs or subnets

MISTAKE 6: Forgetting cloud provider firewall
RESULT:    Traffic blocked even though UFW allows it
FIX:       Check AWS Security Groups / DO Firewall / GCP Firewall Rules too
```

---

## Key Takeaways

1. **Deny by default, allow by exception** — set `ufw default deny incoming` and only open what you need. This is the golden rule of firewall security.

2. **ALWAYS allow SSH before enabling the firewall** — or you will lock yourself out. No exceptions. No excuses.

3. **Use `ufw limit` on SSH** — it rate-limits connections, blocking brute-force attacks while allowing legitimate access.

4. **UFW is enough for 90% of servers** — web servers, app servers, databases. Only reach for iptables when you need NAT, complex routing, or Docker-specific rules.

5. **Rule order matters** — first match wins. Use `ufw status numbered` to see order, and `ufw insert` to place rules at specific positions.

6. **iptables rules vanish on reboot** unless you save them. Install `iptables-persistent` and save after every change.

7. **DROP is better than REJECT** for external-facing rules — it gives attackers less information about your server.

8. **Restrict database ports to internal IPs only** — MySQL (3306), PostgreSQL (5432), Redis (6379) should NEVER be open to the world.

9. **Enable logging** to detect and respond to attacks. Review `/var/log/ufw.log` regularly.

10. **Cloud firewalls are separate** — AWS Security Groups, DigitalOcean Firewalls, and GCP Firewall Rules operate independently from UFW/iptables. You need both configured correctly.
