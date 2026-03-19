# File 19: Networking Fundamentals

**Topic:** ip addr, ip route, ping, traceroute, public vs private IPs, network interfaces, and basic connectivity troubleshooting

**WHY THIS MATTERS:** Every server you deploy, every container you run, every API you call — it all runs over a network. When "the website is down," the first question is always "Is it a network issue?" DevOps engineers must be able to diagnose connectivity problems, understand IP addressing, trace packet paths, and configure network interfaces. Networking knowledge separates script-runners from real engineers.

---

## Story: The Postal System

Think of India's vast postal system — India Post, one of the largest postal networks in the world with over 150,000 post offices.

**IP Addresses are like Postal Addresses:** Every house has a unique address. Your home address (private IP: 192.168.1.100) only works within your colony (local network). To receive a letter from abroad, you need the colony's main gate address that the outside world knows (public IP: 203.0.113.45). The colony watchman (NAT/router) translates between the two.

**Routing is like the Postal Sorting System:** When you drop a letter in the post box, you don't specify which trucks, trains, and delivery persons should carry it. The postal system figures out the path. Each post office (router) looks at the destination pincode (IP) and decides: "This goes to the Delhi sorting center next." Similarly, your server doesn't know the full path to Google — it just sends the packet to its **gateway** (the first router), and each router along the way decides the next hop.

**Ping is like the Speed Post Tracking System:** You send a packet and wait for confirmation. "Has my letter reached Mumbai?" If you get a reply, the route is working. If not, the connection is broken somewhere.

**Traceroute is like following the letter's journey:** You can see every post office (router) your letter passed through — Delhi sorting center, Jaipur hub, Mumbai hub, final delivery. If the letter is stuck at the Jaipur hub, you know exactly where the problem is.

---

## Network Path Diagram

```mermaid
graph LR
    A["Your Server<br/>192.168.1.100<br/>(Private IP)"] --> B["Router/Gateway<br/>192.168.1.1<br/>(NAT)"]
    B --> C["ISP Router<br/>"]
    C --> D["Internet<br/>Backbone"]
    D --> E["Destination ISP"]
    E --> F["Target Server<br/>142.250.195.68<br/>(google.com)"]

    G["Your Laptop<br/>192.168.1.50"] --> B

    subgraph "Local Network (192.168.1.0/24)"
        A
        G
        B
    end

    style A fill:#bbf,stroke:#333
    style G fill:#bbf,stroke:#333
    style B fill:#fbb,stroke:#333
    style D fill:#ddd,stroke:#333
    style F fill:#bfb,stroke:#333
```

---

## Section 1: Understanding IP Addresses

### IPv4 Basics

```
An IPv4 address has 4 octets (numbers), each 0-255:
  192.168.1.100

Combined with a subnet mask, it tells you:
  - Which part identifies the NETWORK
  - Which part identifies the HOST (specific device)

Common subnet masks:
  /24 = 255.255.255.0   → 256 addresses (254 usable)
       Network: first 3 octets | Host: last octet
       Example: 192.168.1.0/24 → hosts 192.168.1.1 to 192.168.1.254

  /16 = 255.255.0.0     → 65,536 addresses
       Example: 10.0.0.0/16 → hosts 10.0.0.1 to 10.0.255.254

  /32 = 255.255.255.255 → 1 address (a single host)
```

### Private vs Public IP Addresses

```
PRIVATE IP RANGES (used inside your network, not routable on the internet):
  10.0.0.0     – 10.255.255.255    (10.0.0.0/8)      → Large enterprises, cloud VPCs
  172.16.0.0   – 172.31.255.255    (172.16.0.0/12)    → Medium networks, Docker default
  192.168.0.0  – 192.168.255.255   (192.168.0.0/16)   → Home/office networks

PUBLIC IP RANGES:
  Everything else — assigned by ISPs, cloud providers
  Examples: 203.0.113.45, 142.250.195.68 (Google), 52.1.2.3 (AWS)

SPECIAL ADDRESSES:
  127.0.0.1     → Localhost (loopback — always refers to THIS machine)
  0.0.0.0       → "All interfaces" or "any address" (used in server bindings)
  255.255.255.255 → Broadcast (send to everyone on the local network)
  169.254.x.x   → Link-local (DHCP failed — no address assigned)
```

### Real-World Context

```bash
# Your VPS on AWS:
#   Private IP: 10.0.1.45    (inside the VPC — other AWS services use this)
#   Public IP:  54.210.12.34  (the internet uses this to reach your server)
#   Elastic IP: 3.84.56.78   (permanent public IP that survives reboots)

# Docker container:
#   Container IP: 172.17.0.2  (Docker's internal network)
#   Host IP: 192.168.1.100    (the server running Docker)
#   The container is reachable from outside via port mapping:
#     -p 8080:3000 maps host:8080 → container:3000
```

---

## Section 2: ip addr — View Network Interfaces

The `ip` command replaces the older `ifconfig` (deprecated but still found on many systems).

### Viewing IP Addresses

```bash
SYNTAX:
  ip addr                    # Full listing
  ip addr show               # Same as above
  ip a                       # Shorthand
  ip addr show <interface>   # Specific interface
  ip -4 addr                 # IPv4 only
  ip -6 addr                 # IPv6 only

EXAMPLE:
  ip addr show

EXPECTED OUTPUT:
  1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 qdisc noqueue state UNKNOWN group default qlen 1000
      link/loopback 00:00:00:00:00:00 brd 00:00:00:00:00:00
      inet 127.0.0.1/8 scope host lo
         valid_lft forever preferred_lft forever
      inet6 ::1/128 scope host
         valid_lft forever preferred_lft forever

  2: eth0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP group default qlen 1000
      link/ether 02:42:ac:11:00:02 brd ff:ff:ff:ff:ff:ff
      inet 10.0.1.45/24 brd 10.0.1.255 scope global dynamic eth0
         valid_lft 86399sec preferred_lft 86399sec
      inet6 fe80::42:acff:fe11:2/64 scope link
         valid_lft forever preferred_lft forever

  3: docker0: <NO-CARRIER,BROADCAST,MULTICAST,UP> mtu 1500 qdisc noqueue state DOWN group default
      link/ether 02:42:ab:cd:ef:01 brd ff:ff:ff:ff:ff:ff
      inet 172.17.0.1/16 brd 172.17.255.255 scope global docker0
         valid_lft forever preferred_lft forever

FIELD MEANINGS:
  lo           — Loopback interface (127.0.0.1, always present)
  eth0/ens5    — Primary network interface (name varies by system)
  docker0      — Docker bridge network
  state UP     — Interface is active
  state DOWN   — Interface is inactive
  inet         — IPv4 address
  inet6        — IPv6 address
  /24          — Subnet mask (CIDR notation)
  brd          — Broadcast address
  link/ether   — MAC address (hardware address)
  mtu          — Maximum Transmission Unit (packet size limit)
  dynamic      — Address was assigned by DHCP
```

### Quick IP Extraction

```bash
# Get just your primary IP address
ip -4 addr show eth0 | grep -oP '(?<=inet\s)\d+(\.\d+){3}'

EXPECTED OUTPUT:
  10.0.1.45

# Or more portably:
hostname -I | awk '{print $1}'

EXPECTED OUTPUT:
  10.0.1.45

# Get your public IP (from the internet's perspective)
curl -s ifconfig.me

EXPECTED OUTPUT:
  54.210.12.34

# Alternative public IP services
curl -s icanhazip.com
curl -s ipinfo.io/ip
curl -s api.ipify.org
```

### Listing Interfaces

```bash
# Show just interface names and status
ip link show

EXPECTED OUTPUT:
  1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 qdisc noqueue state UNKNOWN mode DEFAULT
  2: eth0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP mode DEFAULT
  3: docker0: <NO-CARRIER,BROADCAST,MULTICAST,UP> mtu 1500 qdisc noqueue state DOWN mode DEFAULT

# Compact summary
ip -br addr

EXPECTED OUTPUT:
  lo        UNKNOWN  127.0.0.1/8 ::1/128
  eth0      UP       10.0.1.45/24 fe80::42:acff:fe11:2/64
  docker0   DOWN     172.17.0.1/16
```

---

## Section 3: ip route — Understanding Routing

### Viewing the Routing Table

```bash
SYNTAX:
  ip route                   # Show routing table
  ip route show              # Same
  ip r                       # Shorthand
  ip route get <ip>          # Show which route would be used for a destination

EXAMPLE:
  ip route

EXPECTED OUTPUT:
  default via 10.0.1.1 dev eth0 proto dhcp src 10.0.1.45 metric 100
  10.0.1.0/24 dev eth0 proto kernel scope link src 10.0.1.45 metric 100
  172.17.0.0/16 dev docker0 proto kernel scope link src 172.17.0.1 linkdown

LINE-BY-LINE MEANING:
  default via 10.0.1.1 dev eth0
    → "For any destination not in the table, send to 10.0.1.1 via eth0"
    → This is the DEFAULT GATEWAY (your router)

  10.0.1.0/24 dev eth0
    → "For destinations in 10.0.1.0/24, use eth0 directly (local network)"
    → No gateway needed — these machines are on the same network

  172.17.0.0/16 dev docker0
    → "For Docker containers (172.17.x.x), use the docker0 bridge"
```

### Where Would a Packet Go?

```bash
# Check route to Google
ip route get 8.8.8.8

EXPECTED OUTPUT:
  8.8.8.8 via 10.0.1.1 dev eth0 src 10.0.1.45 uid 1001
      cache

# This tells you:
# - Destination: 8.8.8.8
# - Via gateway: 10.0.1.1
# - Using interface: eth0
# - Source IP: 10.0.1.45

# Check route to a local machine
ip route get 10.0.1.50

EXPECTED OUTPUT:
  10.0.1.50 dev eth0 src 10.0.1.45 uid 1001
      cache
# No "via" — it's on the same network, direct connection
```

---

## Section 4: ping — Test Connectivity

### Basic Usage

```bash
SYNTAX:
  ping [options] <host>

FLAGS:
  -c <N>        Send N packets then stop (Linux default: infinite)
  -i <seconds>  Interval between packets (default: 1)
  -W <seconds>  Timeout for each reply
  -s <bytes>    Packet size
  -4            Force IPv4
  -6            Force IPv6

EXAMPLE:
  ping -c 4 google.com

EXPECTED OUTPUT:
  PING google.com (142.250.195.68) 56(84) bytes of data.
  64 bytes from del12s09-in-f4.1e100.net (142.250.195.68): icmp_seq=1 ttl=117 time=2.34 ms
  64 bytes from del12s09-in-f4.1e100.net (142.250.195.68): icmp_seq=2 ttl=117 time=2.21 ms
  64 bytes from del12s09-in-f4.1e100.net (142.250.195.68): icmp_seq=3 ttl=117 time=2.45 ms
  64 bytes from del12s09-in-f4.1e100.net (142.250.195.68): icmp_seq=4 ttl=117 time=2.18 ms

  --- google.com ping statistics ---
  4 packets transmitted, 4 received, 0% packet loss, time 3005ms
  rtt min/avg/max/mdev = 2.180/2.295/2.450/0.104 ms

OUTPUT MEANINGS:
  64 bytes       — Reply packet size
  icmp_seq=1     — Sequence number (should increment by 1)
  ttl=117        — Time To Live (max router hops remaining)
  time=2.34 ms   — Round-trip time (lower = faster)
  0% packet loss — All packets returned (100% = complete failure)
  rtt min/avg/max — Round-trip time statistics
```

### Diagnosing with ping

```bash
# Test 1: Can I reach my own machine?
ping -c 2 127.0.0.1

# If this FAILS → TCP/IP stack is broken (very rare, very serious)

# Test 2: Can I reach my gateway?
ping -c 2 $(ip route | awk '/default/ {print $3}')

# If this FAILS → Local network issue (cable, WiFi, interface down)

# Test 3: Can I reach a public IP?
ping -c 2 8.8.8.8

# If this FAILS → Internet connectivity issue (ISP, firewall, routing)

# Test 4: Can I reach a domain name?
ping -c 2 google.com

# If Test 3 works but Test 4 FAILS → DNS issue (can't resolve names)

# Test 5: Can I reach a specific server?
ping -c 2 myapp.example.com

# If this FAILS but google.com works → Server-specific issue (server down, firewall)
```

### When Ping Fails — It's Not Always a Problem

```bash
# Many servers block ICMP (ping) for security:
ping -c 2 microsoft.com

# Might show 100% packet loss — but the website still works!
# Use curl to test HTTP connectivity instead:
curl -sI https://microsoft.com | head -5

EXPECTED OUTPUT:
  HTTP/2 200
  content-type: text/html
  ...
```

---

## Section 5: traceroute — Trace the Packet Path

```bash
SYNTAX:
  traceroute [options] <host>
  tracepath <host>              # Simpler alternative (no root needed)

FLAGS:
  -n          Don't resolve hostnames (faster)
  -m <N>      Maximum hops (default: 30)
  -w <seconds>  Wait time per hop
  -I          Use ICMP instead of UDP (may need sudo)

EXAMPLE:
  traceroute google.com

EXPECTED OUTPUT:
  traceroute to google.com (142.250.195.68), 30 hops max, 60 byte packets
   1  _gateway (10.0.1.1)  0.456 ms  0.412 ms  0.389 ms
   2  isp-router.example.com (203.0.113.1)  3.234 ms  3.156 ms  3.098 ms
   3  core-router-del.isp.net (198.51.100.1)  5.678 ms  5.543 ms  5.432 ms
   4  google-peer.isp.net (198.51.100.50)  6.789 ms  6.654 ms  6.543 ms
   5  108.170.245.1 (108.170.245.1)  7.234 ms  7.123 ms  7.012 ms
   6  del12s09-in-f4.1e100.net (142.250.195.68)  7.890 ms  7.654 ms  7.543 ms

READING THE OUTPUT:
  Hop 1: Your local gateway/router (10.0.1.1) — ~0.4ms (very fast, local)
  Hop 2: Your ISP's first router — ~3ms
  Hop 3: ISP core network — ~5ms
  Hop 4: ISP peering point with Google — ~6ms
  Hop 5: Google's network — ~7ms
  Hop 6: Destination reached — ~7.8ms total

  * * * means: That hop didn't respond (common — many routers block traceroute)
  !H means: Host unreachable
  !N means: Network unreachable
```

### Diagnosing with traceroute

```bash
# If you see latency spike at a specific hop:
traceroute -n example.com

EXPECTED OUTPUT (problem at hop 3):
   1  10.0.1.1       0.5 ms   0.4 ms   0.4 ms
   2  203.0.113.1    3.2 ms   3.1 ms   3.0 ms
   3  198.51.100.1  150.2 ms 148.5 ms 152.3 ms   ← HUGE jump!
   4  72.14.237.1   151.0 ms 149.2 ms 150.8 ms   ← Stays high
   5  142.250.195.68 152.3 ms 150.1 ms 151.5 ms

# Interpretation: The latency jumps at hop 3 (ISP core router)
# Everything after stays high → Problem is at hop 3
# This is your ISP's problem — contact them with this evidence
```

---

## Section 6: Other Essential Network Commands

### ss — Socket Statistics (replaces netstat)

```bash
SYNTAX:
  ss [options]

FLAGS:
  -t          TCP sockets
  -u          UDP sockets
  -l          Listening sockets only
  -n          Don't resolve names (show numbers)
  -p          Show process using the socket
  -a          Show all sockets (listening + established)

EXAMPLE:
  ss -tlnp

EXPECTED OUTPUT:
  State    Recv-Q Send-Q Local Address:Port  Peer Address:Port Process
  LISTEN   0      511    0.0.0.0:80          0.0.0.0:*         users:(("nginx",pid=1230,fd=6))
  LISTEN   0      128    0.0.0.0:22          0.0.0.0:*         users:(("sshd",pid=890,fd=3))
  LISTEN   0      128    127.0.0.1:27017     0.0.0.0:*         users:(("mongod",pid=1456,fd=12))
  LISTEN   0      128    0.0.0.0:3000        0.0.0.0:*         users:(("node",pid=2345,fd=18))

READING THE OUTPUT:
  0.0.0.0:80    → Listening on ALL interfaces, port 80 (public-facing)
  127.0.0.1:27017 → Listening ONLY on localhost (not reachable from outside)
  0.0.0.0:22    → SSH listening on all interfaces
  users:((...))  → Which process owns this socket

# Show established connections
ss -tnp

EXPECTED OUTPUT:
  State    Recv-Q Send-Q  Local Address:Port   Peer Address:Port  Process
  ESTAB    0      0       10.0.1.45:22        192.168.1.50:54321  users:(("sshd",pid=3456,fd=4))
  ESTAB    0      0       10.0.1.45:3000      10.0.2.20:45678    users:(("node",pid=2345,fd=22))
```

### curl — Test HTTP Connectivity

```bash
SYNTAX:
  curl [options] <url>

FLAGS:
  -I              HEAD request only (headers)
  -s              Silent (no progress bar)
  -o /dev/null    Discard body (just test connectivity)
  -w "%{info}"    Custom output format
  -v              Verbose (show full request/response)
  -k              Ignore SSL certificate errors
  --connect-timeout <sec>  Connection timeout
  -L              Follow redirects

EXAMPLES:
  # Check if a website is up
  curl -sI https://myapp.example.com | head -5

  EXPECTED OUTPUT:
    HTTP/2 200
    content-type: text/html; charset=utf-8
    date: Wed, 19 Mar 2025 06:00:00 GMT

  # Measure response time
  curl -s -o /dev/null -w "HTTP %{http_code} | Time: %{time_total}s | DNS: %{time_namelookup}s\n" https://google.com

  EXPECTED OUTPUT:
    HTTP 200 | Time: 0.234567s | DNS: 0.012345s

  # Test an API endpoint
  curl -s http://localhost:3000/api/health | jq .

  EXPECTED OUTPUT:
    {
      "status": "healthy",
      "uptime": 12345.678
    }
```

### wget — Download Files

```bash
SYNTAX:
  wget [options] <url>

FLAGS:
  -O <file>      Save as specific filename
  -q             Quiet mode
  -c             Continue/resume interrupted download
  --spider       Don't download, just check if URL exists

EXAMPLE:
  wget -q -O /tmp/node.tar.xz https://nodejs.org/dist/v20.11.0/node-v20.11.0-linux-x64.tar.xz

  wget --spider https://example.com/file.zip

  EXPECTED OUTPUT:
    Spider mode enabled. Check if remote file exists.
    HTTP request sent, awaiting response... 200 OK
    Length: 12345678 (12M) [application/zip]
    Remote file exists.
```

---

## Section 7: Network Troubleshooting Workflow

```
Step 1: Can I reach myself?
  ping 127.0.0.1
  → Fails? TCP/IP stack broken

Step 2: Do I have an IP address?
  ip addr show
  → No IP? DHCP issue or interface down

Step 3: Can I reach my gateway?
  ping $(ip route | awk '/default/{print $3}')
  → Fails? Local network issue

Step 4: Can I reach the internet by IP?
  ping 8.8.8.8
  → Fails? Routing or ISP issue

Step 5: Can I resolve DNS?
  ping google.com
  → Fails? DNS issue (check /etc/resolv.conf)

Step 6: Can I reach the specific host?
  ping target-server.com
  curl -sI https://target-server.com
  → Fails? Server or firewall issue

Step 7: Is the specific port open?
  ss -tlnp | grep :80
  curl -v http://target:80
  → Fails? Service not running or firewall blocking port
```

---

## Section 8: Practice Exercises

### Exercise 1: Network Discovery

```bash
# 1. Find your private IP address
ip -4 addr show | grep "inet " | grep -v 127.0.0.1

# 2. Find your public IP address
curl -s ifconfig.me && echo

# 3. Find your default gateway
ip route | grep default

# 4. Find your DNS servers
cat /etc/resolv.conf

# 5. List all listening ports
sudo ss -tlnp
```

### Exercise 2: Connectivity Testing

```bash
# 1. Ping your gateway (3 packets)
ping -c 3 $(ip route | awk '/default/{print $3}')

# 2. Ping Google's DNS
ping -c 3 8.8.8.8

# 3. Trace the path to a website
traceroute -n google.com

# 4. Measure HTTP response time to 3 different sites
for site in google.com github.com amazon.com; do
  TIME=$(curl -s -o /dev/null -w "%{time_total}" https://$site)
  echo "$site: ${TIME}s"
done
```

### Exercise 3: Port Investigation

```bash
# 1. Find what's listening on port 22
sudo ss -tlnp | grep :22

# 2. Find ALL listening services
sudo ss -tlnp

# 3. Check if a remote port is open (without nmap)
# Method 1: Using /dev/tcp (bash only)
timeout 3 bash -c '</dev/tcp/google.com/443 && echo "Port 443 OPEN" || echo "Port 443 CLOSED"'

# Method 2: Using curl
curl -s --connect-timeout 3 http://google.com:80 > /dev/null && echo "Port 80 OPEN" || echo "Port 80 CLOSED"
```

---

## Section 9: Network Commands Cheat Sheet

```
╔═══════════════════════════════════════════════════════════════════╗
║                    IP & INTERFACES                                ║
╠═══════════════════════════════════════════════════════════════════╣
║  ip addr show             Show all IP addresses                   ║
║  ip -br addr              Compact IP summary                     ║
║  ip link show             Show interface status                   ║
║  ip route                 Show routing table                      ║
║  ip route get <IP>        How would a packet reach this IP?       ║
║  hostname -I              Quick: show all IPs                     ║
║  curl -s ifconfig.me      Show public IP                         ║
╠═══════════════════════════════════════════════════════════════════╣
║                    CONNECTIVITY TESTING                           ║
╠═══════════════════════════════════════════════════════════════════╣
║  ping -c 4 <host>         Test reachability (4 packets)          ║
║  traceroute <host>        Trace packet path                      ║
║  traceroute -n <host>     Trace path (no DNS, faster)            ║
║  curl -sI <url>           Test HTTP (headers only)               ║
║  curl -s -o /dev/null -w "%{http_code}" <url>  Get status code  ║
╠═══════════════════════════════════════════════════════════════════╣
║                    PORTS & SOCKETS                                ║
╠═══════════════════════════════════════════════════════════════════╣
║  ss -tlnp                 List listening TCP ports + processes    ║
║  ss -ulnp                 List listening UDP ports + processes    ║
║  ss -tnp                  Show established connections            ║
║  sudo lsof -i :80         What's using port 80?                  ║
╚═══════════════════════════════════════════════════════════════════╝
```

---

## Key Takeaways

1. **Every machine has at least two IPs** — the loopback (127.0.0.1) and a network interface IP; cloud servers often have a private IP (VPC) AND a public IP (internet-facing).
2. **Private IPs (10.x, 172.16-31.x, 192.168.x) aren't routable on the internet** — your router uses NAT to translate between private and public addresses.
3. **`ip addr show` replaces `ifconfig`** — learn the `ip` command family; `ifconfig` is deprecated on modern Linux distributions.
4. **The default gateway is your first hop to the internet** — `ip route` shows it; if you can ping your gateway but not the internet, the problem is upstream.
5. **Ping tests reachability, not service availability** — a server can respond to ping but have its web service down; always test the specific port/service.
6. **Many servers block ICMP (ping)** — don't assume a server is down just because ping fails; use `curl` to test HTTP connectivity.
7. **`traceroute` pinpoints WHERE the problem is** — if latency spikes at hop 3, you know exactly which router is the bottleneck.
8. **`ss -tlnp` is your "what's listening" command** — it shows every open port and which process owns it; essential for debugging "port already in use" errors.
9. **The troubleshooting workflow is systematic: localhost -> gateway -> internet -> DNS -> target** — follow this order every time and you'll find the problem quickly.
10. **`curl -w` gives you precise timing data** — DNS lookup time, connection time, total time; this is how you measure and prove where latency comes from.
