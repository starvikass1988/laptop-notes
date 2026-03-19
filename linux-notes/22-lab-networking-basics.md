# Lesson 22: Lab — Networking Basics

## Topic
HANDS-ON LAB: Map your VPS network configuration, perform DNS queries, list all open ports, trace routes to destinations, and build a comprehensive network profile of your server.

---

## WHY THIS MATTERS

Theory without practice is just trivia. In this lab, you will actually run every networking command from the previous lessons on a real server. By the end, you'll have a complete network map of your VPS — its interfaces, addresses, routes, DNS resolution, open ports, and connectivity paths. This is exactly what you'd do on Day 1 when handed access to an unfamiliar production server. Building this muscle memory now means you won't freeze during an outage at 3 AM.

---

## Lab Prerequisites

```bash
# You need:
# 1. A VPS with root/sudo access (DigitalOcean, Linode, AWS, etc.)
# 2. SSH access to the VPS
# 3. These packages installed:
sudo apt update
sudo apt install -y dnsutils traceroute net-tools curl whois mtr nmap
```

---

## Exercise 1: Map Your Network Interfaces

### Objective
Document every network interface on your VPS, its IP address, subnet, and state.

### Steps

```bash
# Step 1: List all interfaces with ip
ip addr show

# Record the following for each interface:
# - Interface name (eth0, lo, etc.)
# - State (UP/DOWN)
# - IPv4 address and subnet mask
# - IPv6 address (if any)
# - MAC address
```

```bash
# Step 2: Show only brief information
ip -br addr show

# Expected output format:
# lo        UNKNOWN  127.0.0.1/8 ::1/128
# eth0      UP       203.0.113.50/20 fe80::1:2:3:4/64
```

```bash
# Step 3: Check your public IP (it may differ from ip addr on cloud VPSes)
curl -s ifconfig.me
curl -s ipinfo.io
curl -s ipinfo.io/json | python3 -m json.tool
```

```bash
# Step 4: Document your findings
echo "=== NETWORK INTERFACE MAP ==="
echo "Date: $(date)"
echo "Hostname: $(hostname)"
echo ""
echo "--- Interfaces ---"
ip -br addr show
echo ""
echo "--- Public IP ---"
curl -s ifconfig.me
echo ""
```

### Expected Outcome
You should have a clear picture: your loopback (127.0.0.1), your primary interface (eth0 or similar) with its private or public IP, and your actual public IP.

### Challenge
- Why might `ip addr show` display a different IP than `curl ifconfig.me`?
- Answer: Cloud providers often use NAT — your VPS has a private IP, and the provider maps a public IP to it.

---

## Exercise 2: Examine Your Routing Table

### Objective
Understand how your server decides where to send network traffic.

### Steps

```bash
# Step 1: View the routing table
ip route show

# Expected output:
# default via 10.0.0.1 dev eth0 proto dhcp src 10.0.0.5 metric 100
# 10.0.0.0/20 dev eth0 proto kernel scope link src 10.0.0.5
# 169.254.169.254 via 10.0.0.1 dev eth0 proto dhcp

# Interpret each line:
# Line 1: Default gateway — all unknown traffic goes to 10.0.0.1
# Line 2: Local subnet — 10.0.0.0/20 is directly reachable via eth0
# Line 3: Cloud metadata service (common on AWS, DO, GCP)
```

```bash
# Step 2: Find your default gateway
ip route show default

# Step 3: Can you reach the gateway?
ping -c 3 $(ip route show default | awk '{print $3}')
```

```bash
# Step 4: Check the ARP table — who have you talked to recently?
ip neigh show

# Output shows IP-to-MAC mappings of recently contacted hosts
```

### Expected Outcome
You should understand your default gateway, local subnet, and how traffic is routed.

---

## Exercise 3: DNS Resolution Deep Dive

### Objective
Perform various DNS queries and understand how your server resolves domain names.

### Steps

```bash
# Step 1: Check your DNS configuration
cat /etc/resolv.conf

# Note the nameserver entries — these are the DNS servers your VPS uses
```

```bash
# Step 2: Basic DNS lookup
dig google.com

# Focus on:
# ;; ANSWER SECTION:
# google.com.  218  IN  A  142.250.80.46
#
# ;; Query time: 2 msec
# ;; SERVER: 127.0.0.53#53(127.0.0.53)
```

```bash
# Step 3: Query specific record types
dig google.com A          # IPv4 address
dig google.com AAAA       # IPv6 address
dig google.com MX         # Mail servers
dig google.com NS         # Name servers
dig google.com TXT        # Text records (SPF, DKIM, etc.)
dig google.com SOA        # Start of Authority
```

```bash
# Step 4: Short output for scripting
dig +short google.com
dig +short google.com MX
dig +short google.com NS
```

```bash
# Step 5: Trace the full DNS resolution path
dig +trace google.com

# This shows the complete chain: root servers → .com TLD → google.com authoritative
```

```bash
# Step 6: Reverse DNS lookup
dig -x 8.8.8.8
# Should return: dns.google

# Look up your own server's reverse DNS
dig -x $(curl -s ifconfig.me)
```

```bash
# Step 7: Use nslookup for comparison
nslookup google.com
nslookup -type=MX google.com
```

```bash
# Step 8: Test DNS resolution speed
time dig google.com > /dev/null      # First query (may hit network)
time dig google.com > /dev/null      # Second query (may be cached)
```

### Expected Outcome
You should be comfortable with dig, understand different record types, and know which DNS servers your VPS uses.

### Challenge
- Query the TXT records for `google.com` — what SPF record do you find?
- Use `dig +short` to get just the IP for `github.com`
- Do a reverse lookup on that IP — does it resolve back to github.com?

---

## Exercise 4: List All Open Ports and Services

### Objective
Create a complete inventory of every listening service on your server.

### Steps

```bash
# Step 1: List all TCP listening ports with process info
sudo ss -tlnp

# Record every line — each is a service accepting connections
```

```bash
# Step 2: List all UDP listening ports
sudo ss -ulnp
```

```bash
# Step 3: Combined view
sudo ss -tulnp

# Create a formatted report:
echo "=== LISTENING SERVICES REPORT ==="
echo "Date: $(date)"
echo "Host: $(hostname)"
echo ""
echo "--- TCP Services ---"
sudo ss -tlnp
echo ""
echo "--- UDP Services ---"
sudo ss -ulnp
```

```bash
# Step 4: Cross-reference with lsof
sudo lsof -i -P -n | grep LISTEN

# Compare this output with ss — they should match
```

```bash
# Step 5: Check for services on all interfaces (security concern)
echo "--- Services on ALL interfaces (potential security concern) ---"
sudo ss -tlnp | grep '0.0.0.0\|:::'
echo ""
echo "--- Services on localhost only (safe) ---"
sudo ss -tlnp | grep '127.0.0'
```

```bash
# Step 6: Identify each service
# For each listening port, determine:
# - What process is it?
# - Should it be listening?
# - Is it on the right interface?
# - Is it necessary?

# Example investigation:
sudo ss -tlnp | awk 'NR>1 {print $5, $NF}' | while read addr proc; do
    echo "Address: $addr → Process: $proc"
done
```

### Expected Outcome
A complete inventory of listening services, categorized by TCP/UDP, with process names and listening addresses.

### Challenge
- Are any services listening on 0.0.0.0 that should be on 127.0.0.1?
- Is there anything listening that you don't recognize? Investigate it.

---

## Exercise 5: Trace Routes to Destinations

### Objective
Map the network path from your VPS to various destinations.

### Steps

```bash
# Step 1: Traceroute to a well-known destination
traceroute google.com

# Each line is a router hop:
# 1  gateway (10.0.0.1)  0.5ms  0.4ms  0.3ms
# 2  * * *               (no response — filtered)
# 3  isp-router (...)    1.2ms  1.1ms  1.3ms
# ...
```

```bash
# Step 2: Traceroute with different methods
traceroute -I google.com    # ICMP (like ping)
traceroute -T google.com    # TCP (better through firewalls)
traceroute -p 443 google.com  # Specific port
```

```bash
# Step 3: Use mtr for continuous trace (best of ping + traceroute)
# Press 'q' to quit
mtr --report --report-cycles 10 google.com

# This shows packet loss and latency at each hop
# Look for hops with high packet loss — that's where problems live
```

```bash
# Step 4: Compare routes to different destinations
traceroute -I 8.8.8.8          # Google DNS
traceroute -I 1.1.1.1          # Cloudflare DNS
traceroute -I github.com       # GitHub

# Do they share the same first few hops? (Your ISP/provider's network)
```

```bash
# Step 5: Check connectivity to common services
echo "=== CONNECTIVITY TEST ==="
for host in google.com github.com cloudflare.com aws.amazon.com; do
    printf "%-25s" "$host"
    ping -c 1 -W 2 $host > /dev/null 2>&1 && echo "OK ($(ping -c 1 -W 2 $host | grep time= | awk -F'time=' '{print $2}'))" || echo "FAIL"
done
```

### Expected Outcome
Understanding of the network path from your VPS, typical hop count, and where latency occurs.

---

## Exercise 6: Test Connectivity and Ports

### Objective
Verify that specific ports are reachable on remote hosts and that your own ports respond.

### Steps

```bash
# Step 1: Test if a remote port is open (without nmap)
# Using bash built-in:
echo > /dev/tcp/google.com/443 && echo "Port 443 OPEN" || echo "Port 443 CLOSED"
echo > /dev/tcp/google.com/22 && echo "Port 22 OPEN" || echo "Port 22 CLOSED"
```

```bash
# Step 2: Using curl to test HTTP/HTTPS ports
curl -Is https://google.com | head -5
curl -Is http://github.com | head -5
```

```bash
# Step 3: Test your own server's ports from the server itself
# Test localhost
curl -s localhost:80 > /dev/null && echo "HTTP on 80: OK" || echo "HTTP on 80: Not running"
curl -s localhost:443 > /dev/null && echo "HTTPS on 443: OK" || echo "HTTPS on 443: Not running"
```

```bash
# Step 4: Quick port scan of your own server (educational purposes only)
# Scan the most common ports
sudo nmap -sT localhost

# Scan specific port range
sudo nmap -sT -p 1-1024 localhost

# NOTE: Never scan ports on servers you don't own — it's potentially illegal
```

```bash
# Step 5: Check established connections
echo "=== ESTABLISHED CONNECTIONS ==="
ss -tn state established
echo ""
echo "Total established connections: $(ss -tn state established | tail -n +2 | wc -l)"
```

### Expected Outcome
Ability to verify port accessibility both locally and remotely.

---

## Exercise 7: Build Your VPS Network Profile

### Objective
Combine everything into a comprehensive network profile document.

### Steps

```bash
#!/bin/bash
# VPS Network Profile Generator
# Run this script to create a complete network profile

REPORT_FILE="/tmp/network-profile-$(date +%Y%m%d-%H%M%S).txt"

{
echo "============================================"
echo "   VPS NETWORK PROFILE"
echo "   Generated: $(date)"
echo "   Hostname: $(hostname)"
echo "============================================"
echo ""

echo "=== 1. SYSTEM INFORMATION ==="
echo "Hostname: $(hostname)"
echo "Kernel: $(uname -r)"
echo "OS: $(cat /etc/os-release | grep PRETTY_NAME | cut -d'"' -f2)"
echo ""

echo "=== 2. NETWORK INTERFACES ==="
ip -br addr show
echo ""
echo "Detailed:"
ip addr show
echo ""

echo "=== 3. PUBLIC IP INFORMATION ==="
echo "Public IP: $(curl -s ifconfig.me)"
curl -s ipinfo.io/json 2>/dev/null | python3 -m json.tool 2>/dev/null || echo "(ipinfo.io unavailable)"
echo ""

echo "=== 4. ROUTING TABLE ==="
ip route show
echo ""
echo "Default Gateway: $(ip route show default | awk '{print $3}')"
echo ""

echo "=== 5. DNS CONFIGURATION ==="
echo "--- /etc/resolv.conf ---"
cat /etc/resolv.conf
echo ""
echo "--- DNS Test ---"
dig +short google.com
echo ""

echo "=== 6. LISTENING SERVICES (TCP) ==="
sudo ss -tlnp
echo ""

echo "=== 7. LISTENING SERVICES (UDP) ==="
sudo ss -ulnp
echo ""

echo "=== 8. ESTABLISHED CONNECTIONS ==="
ss -tn state established
echo ""
echo "Total: $(ss -tn state established | tail -n +2 | wc -l) connections"
echo ""

echo "=== 9. CONNECTION STATE SUMMARY ==="
ss -tan | awk 'NR>1 {print $1}' | sort | uniq -c | sort -rn
echo ""

echo "=== 10. ARP/NEIGHBOR TABLE ==="
ip neigh show
echo ""

echo "=== 11. FIREWALL STATUS ==="
sudo ufw status 2>/dev/null || echo "UFW not installed"
echo ""
sudo iptables -L -n --line-numbers 2>/dev/null | head -30 || echo "iptables not available"
echo ""

echo "============================================"
echo "   END OF NETWORK PROFILE"
echo "============================================"

} | tee "$REPORT_FILE"

echo ""
echo "Report saved to: $REPORT_FILE"
```

### Expected Outcome
A comprehensive text file documenting your server's complete network configuration that you can reference and compare over time.

---

## Exercise 8: Network Troubleshooting Scenarios

### Objective
Practice the diagnostic workflow for common network issues.

### Scenario A: "I can't reach the website"

```bash
# Step 1: Is the service running?
sudo ss -tlnp | grep ':80\|:443'

# Step 2: Can you reach it locally?
curl -I localhost:80

# Step 3: Is DNS working?
dig yourdomain.com

# Step 4: Is the firewall blocking?
sudo ufw status
sudo iptables -L -n | grep -E '80|443'

# Step 5: Is the route correct?
traceroute yourdomain.com
```

### Scenario B: "DNS resolution is slow"

```bash
# Step 1: Check current DNS servers
cat /etc/resolv.conf

# Step 2: Time the resolution
time dig google.com

# Step 3: Test alternative DNS
time dig @8.8.8.8 google.com
time dig @1.1.1.1 google.com

# Step 4: Compare — if external DNS is faster, consider changing resolvers
```

### Scenario C: "Port appears closed from outside"

```bash
# Step 1: Is the service listening?
sudo ss -tlnp | grep :8080

# Step 2: On what address?
# If 127.0.0.1:8080 — it's localhost only, not reachable externally
# If 0.0.0.0:8080 — should be reachable

# Step 3: Check firewall
sudo ufw status | grep 8080

# Step 4: Check cloud provider's security group / firewall
# (This is outside Linux — check AWS/DO/GCP console)
```

---

## Lab Checklist

Use this checklist to verify you've completed all exercises:

```
[ ] Exercise 1: Documented all network interfaces and IPs
[ ] Exercise 2: Identified default gateway and routing rules
[ ] Exercise 3: Performed DNS queries (A, AAAA, MX, NS, TXT, reverse)
[ ] Exercise 4: Listed all listening TCP and UDP services
[ ] Exercise 5: Traced routes to at least 3 destinations
[ ] Exercise 6: Tested port connectivity locally and remotely
[ ] Exercise 7: Generated complete VPS network profile
[ ] Exercise 8: Walked through at least one troubleshooting scenario
```

---

## Key Takeaways

1. **Know your server's network identity** — interfaces, IPs (private and public), gateway, DNS servers. This is your starting point for any debugging.

2. **DNS is always the first suspect** — when things don't connect, check resolution first with `dig +short`.

3. **Port inventory is security** — run `ss -tulnp` regularly and know every listening service by name.

4. **Traceroute reveals the path** — when latency or packet loss occurs, mtr shows exactly where.

5. **Build profiles, keep records** — the network profile script gives you a baseline to compare against when things change.

6. **Systematic debugging wins** — follow the chain: DNS -> routing -> firewall -> service -> application. Don't skip steps.

7. **Test from multiple angles** — localhost vs public IP vs external test can each reveal different issues.

8. **Document everything** — save your network profile reports. When something changes unexpectedly, you'll want the comparison.
