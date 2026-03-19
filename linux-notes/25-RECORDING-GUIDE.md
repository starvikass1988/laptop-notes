# Recording Guide: Lesson 25 — Firewall: UFW and iptables

## Total Estimated Time: 50-60 minutes

---

## Segment 1: Introduction and the Society Gate Security Story (5-6 minutes)

### What to Show
- Terminal connected to VPS
- Optionally a whiteboard or slide with the gated society metaphor

### What to Explain
- "A server without a firewall is a house without doors."
- Walk through the Society Gate Security story: the guard (firewall), the register (rules), the standing order (default policy)
- Explain allow vs deny, and why "deny by default" is the only safe approach
- Rate limiting as "you can knock 6 times per minute"
- First matching rule wins — rule order matters
- Set expectations: by the end, students will secure their VPS with a proper firewall

---

## Segment 2: UFW Basics — Status, Defaults, and Allow Rules (10-12 minutes)

### What to Show
- `sudo ufw status` — show it's inactive
- `sudo ufw default deny incoming` — set the default
- `sudo ufw default allow outgoing`
- **CRITICAL**: `sudo ufw allow 22/tcp` — BEFORE enabling
- `sudo ufw enable` — activate the firewall
- `sudo ufw status verbose` — show the result
- `sudo ufw allow 80/tcp` and `sudo ufw allow 443/tcp`
- `sudo ufw status numbered` — show rule numbers
- Show the Mermaid packet flowchart

### What to Explain
- EMPHASIZE: allow SSH BEFORE enabling, or you're locked out forever
- Walk through default policies: deny incoming means "closed by default"
- Allow outgoing means the server can still reach the internet
- Each allow rule punches a specific hole in the wall
- Service names vs port numbers: `allow ssh` vs `allow 22/tcp`
- `status numbered` is essential for managing rules later

### Key Points to Hit
- NEVER enable UFW without allowing SSH first — say this multiple times
- Deny incoming + allow outgoing is the standard baseline
- Show verbose mode for full picture

---

## Segment 3: Advanced UFW — Sources, Rate Limiting, Deletion (8-10 minutes)

### What to Show
- `sudo ufw allow from 10.0.0.0/24 to any port 3306` — subnet restriction
- `sudo ufw allow from <specific-IP> to any port 22` — IP restriction
- `sudo ufw limit 22/tcp` — rate limiting (delete previous SSH rule first)
- `sudo ufw deny from <some-IP>` — block an IP
- `sudo ufw insert 1 deny from <IP>` — insert at position
- `sudo ufw status numbered` — verify order
- `sudo ufw delete 3` — delete by number
- `sudo ufw delete allow 80/tcp` — delete by rule

### What to Explain
- Restricting by source IP/subnet is crucial for databases and internal services
- Rate limiting: 6 connections in 30 seconds from the same IP — perfect for SSH
- Why `limit` is better than just `allow` for SSH — stops brute force
- Rule insertion: when you need a deny rule to take priority over an allow rule
- First match wins — demonstrate with an example: if rule 1 allows port 80 from anywhere and you insert a deny for a specific IP at position 1, that IP is now blocked

### Key Points to Hit
- Databases should NEVER be open to 0.0.0.0/0
- Rate limiting SSH is a best practice for every server
- Use numbered status and delete by number for precision

---

## Segment 4: Complete UFW Setup Walk-Through (5-7 minutes)

### What to Show
- Reset the firewall: `sudo ufw reset`
- Build the complete setup from the lesson, step by step:
  1. Set defaults
  2. Rate limit SSH
  3. Allow HTTP/HTTPS
  4. Allow internal database access
  5. Enable
  6. Verify with `sudo ufw status verbose`

### What to Explain
- Walk through the thought process: "What services do I run? Who needs to access them?"
- Web server: public needs 80 and 443
- SSH: limited access, rate limited
- Database: only internal network
- This is the template students should use for every server they set up
- Mention cloud provider firewalls as an additional layer

### Key Points to Hit
- Think about each service and its audience before writing rules
- This setup covers 90% of web server scenarios

---

## Segment 5: iptables Basics — Understanding the Engine (8-10 minutes)

### What to Show
- Show the Mermaid diagram of iptables chains (INPUT, OUTPUT, FORWARD)
- `sudo iptables -L -n --line-numbers` — view current rules (these are what UFW generated)
- Explain the anatomy of a rule:
  - `sudo iptables -A INPUT -p tcp --dport 80 -j ACCEPT`
- Show key flags: -A (append), -I (insert), -D (delete), -P (policy), -F (flush)
- `sudo iptables -L -n -v` — show packet counts

### What to Explain
- iptables is what's actually running — UFW is just a frontend
- Tables: filter (default), nat, mangle — we focus on filter
- Chains: INPUT (incoming to server), OUTPUT (from server), FORWARD (through server)
- Targets: ACCEPT (allow), DROP (silently discard), REJECT (refuse with message), LOG
- Walk through rule anatomy: protocol, destination port, source, target
- The ESTABLISHED,RELATED rule — why it's essential (allows response packets)

### Key Points to Hit
- iptables is the underlying engine; UFW writes iptables rules
- ESTABLISHED,RELATED is the most important rule — without it, nothing works properly
- Rules are checked top to bottom; first match wins

---

## Segment 6: iptables Rate Limiting and Saving (6-8 minutes)

### What to Show
- The rate limiting iptables rules from the lesson (SSH example)
- `sudo iptables -A INPUT -p tcp --dport 22 -m recent --set --name SSH`
- The LOG target: `sudo iptables -A INPUT -j LOG --log-prefix "DROP: "`
- Saving: `sudo apt install iptables-persistent`
- `sudo netfilter-persistent save`
- Show the saved file: `cat /etc/iptables/rules.v4`

### What to Explain
- Rate limiting with the recent module — how it tracks connection attempts per IP
- The limit module for general rate limiting (requests per minute)
- LOG target for auditing — sends to syslog
- CRITICAL: iptables rules are lost on reboot unless saved
- iptables-persistent package automates save/restore on boot
- Always save after any change

### Key Points to Hit
- iptables rules vanish on reboot — save them!
- Rate limiting is more granular in iptables than UFW
- Logging helps you detect and investigate attacks

---

## Segment 7: Reject vs Drop and Common Mistakes (4-5 minutes)

### What to Show
- The common mistakes table from the lesson
- Demonstrate: what happens when you enable UFW without SSH (describe, don't actually do it!)
- Show UFW logs: `sudo tail /var/log/ufw.log`
- Walk through a sample log entry

### What to Explain
- DROP vs REJECT: DROP gives attacker no information, REJECT tells them "you're blocked"
- Use DROP for external-facing rules
- Walk through each common mistake and its fix
- Cloud provider firewalls are SEPARATE — you need both configured
- Logging: how to read UFW log entries (SRC, DST, DPT, PROTO)

### Key Points to Hit
- DROP > REJECT for external security
- Cloud firewall + OS firewall = two layers
- Always check logs when investigating attacks

---

## Segment 8: Practical Scenarios and Wrap-Up (5-7 minutes)

### What to Show
- Walk through Scenario 1 (web server) and Scenario 2 (database server) from the lesson
- Quick demo of blocking an attacker: `sudo ufw insert 1 deny from <IP>`
- Temporary access pattern: allow, debug, delete
- Final status check: `sudo ufw status verbose`

### What to Explain
- Different server roles need different firewall profiles
- Web server: public HTTP/HTTPS, limited SSH
- Database: internal only, limited SSH
- Blocking attackers: check logs, block IP, done
- Temporary rules for debugging — always clean up after
- Preview: next lesson is a hands-on SSH and firewall lab

### Key Points to Hit
- Different roles = different firewall profiles
- Security is ongoing — review rules and logs regularly
- Preview the lab: students will build all of this hands-on

---

## Technical Requirements
- VPS with root/sudo access
- UFW installed (usually pre-installed on Ubuntu)
- iptables available (always present on Linux)
- SSH access (obviously)
- Second terminal/session open as a safety net when modifying firewall

## Common Mistakes to Avoid During Recording
- Actually locking yourself out by enabling UFW without SSH rule — always have a backup session
- Moving too fast through iptables syntax — it's intimidating for beginners
- Not emphasizing the SSH-before-enable rule enough (say it at least 3 times)
- Forgetting to mention cloud provider firewalls as a separate layer
- Not showing how to read firewall logs — this is a practical skill students need
