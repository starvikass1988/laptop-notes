# Recording Guide: File 19 — Networking Fundamentals

## Time Estimate: 45-55 minutes

---

## Pre-Recording Checklist

- [ ] Server/VM with working internet connectivity
- [ ] Terminal with large font (18+)
- [ ] `traceroute` installed (`sudo apt install traceroute`)
- [ ] `curl` and `wget` installed
- [ ] At least one service running (nginx, node, ssh) for port demos
- [ ] Know your public and private IPs beforehand

---

## Segment 1: Introduction and Postal System Analogy (4-5 minutes)

**What to explain:**
- Networking is the foundation of EVERYTHING in DevOps
- The Indian postal system analogy: addresses, sorting offices, tracking, tracing
- Show the mermaid diagram of the network path

**Key moment:** "When someone says 'the website is down,' your first job is to figure out WHERE the connection breaks. By the end of this lesson, you'll have a systematic approach."

---

## Segment 2: IP Addresses — Private vs Public (8-10 minutes)

**What to show:**
1. `ip addr show` — walk through the full output
2. `ip -br addr` — compact view
3. Point out the loopback (lo), primary interface (eth0/ens5), and docker0
4. `hostname -I` — quick IP extraction
5. `curl -s ifconfig.me` — public IP (explain how this differs from private IP)
6. Show the private IP ranges (10.x, 172.16.x, 192.168.x) on a whiteboard or overlay

**Key moments:**
- Explain the difference: "192.168.1.100 is like your apartment number inside the building; 54.210.12.34 is the building's street address"
- Point out `127.0.0.1`: "Localhost — your machine talking to itself. If this fails, something is very wrong."
- Show `0.0.0.0` vs `127.0.0.1` in service bindings: "0.0.0.0 means listen on ALL interfaces; 127.0.0.1 means only local connections"

---

## Segment 3: Routing (5-7 minutes)

**What to show:**
1. `ip route` — explain each line
2. Point out the `default via` line: "This is your door to the internet"
3. `ip route get 8.8.8.8` — "How would a packet reach Google?"
4. `ip route get 10.0.1.50` — "This is on the same network, no gateway needed"
5. If Docker is running, show the Docker route entry

**Key moments:**
- "The default gateway is the MOST important entry — without it, you can't reach the internet"
- Explain: "Packets to your local network go directly; everything else goes through the gateway"

---

## Segment 4: ping — Testing Connectivity (8-10 minutes)

**What to show:**
1. `ping -c 4 127.0.0.1` — loopback test
2. `ping -c 4 <gateway>` — local network test
3. `ping -c 4 8.8.8.8` — internet test (by IP)
4. `ping -c 4 google.com` — DNS test (by name)
5. Show a failing ping: `ping -c 2 192.168.99.99` (unreachable host)
6. Show a blocked ping: `ping -c 2 microsoft.com` (might be blocked)
7. Then `curl -sI https://microsoft.com` — "Server is fine, they just block ping"

**Key moments:**
- The 4-step diagnostic sequence is the core teaching: loopback -> gateway -> IP -> DNS
- Explain TTL: "Each router decrements by 1; when it hits 0, the packet is discarded"
- Explain packet loss: "0% is perfect, 1-5% is concerning, >10% is a serious problem"
- Show what `time=` means: "Lower is better; under 5ms is local, under 50ms is good, over 200ms is laggy"

---

## Segment 5: traceroute — Finding WHERE the Problem Is (7-8 minutes)

**What to show:**
1. `traceroute google.com` — full trace with hostname resolution
2. `traceroute -n google.com` — numeric only (faster)
3. Walk through each hop: "Hop 1 is my router, hop 2 is my ISP, hop 3 is..."
4. Point out the three timing values per hop
5. Explain `* * *` hops: "The router exists but doesn't respond to traceroute — this is normal"
6. Show latency interpretation: "Consistent times = healthy; sudden jump = bottleneck"

**Key moments:**
- Draw attention to where latency increases significantly
- "If hop 1 is slow (>5ms), it's YOUR network. If hop 3 is slow, it's your ISP. If the last hop is slow, it's the destination."
- Real-world: "When you call your ISP about slow internet, having traceroute output is PROOF"

---

## Segment 6: ss, curl, and Port Investigation (8-10 minutes)

**What to show:**
1. `sudo ss -tlnp` — list all listening ports
2. Walk through the output: identify SSH (22), nginx (80), node (3000), mongo (27017)
3. Point out `0.0.0.0` vs `127.0.0.1` listening addresses
4. `ss -tnp` — show established connections
5. `curl -sI http://localhost` — test a local web server
6. `curl -s -o /dev/null -w "HTTP %{http_code} | Time: %{time_total}s\n" https://google.com` — measure response time
7. The port check trick: `timeout 3 bash -c '</dev/tcp/google.com/443'`

**Key moments:**
- `0.0.0.0:80` vs `127.0.0.1:27017`: "nginx is public, MongoDB is local-only — this is correct for security"
- `curl -w` timing: "This is how you prove to your team that the API is slow, not the frontend"
- Show `sudo lsof -i :80` as an alternative for port investigation

---

## Segment 7: Troubleshooting Workflow Demo (5-7 minutes)

**What to show:**
1. Walk through the full 7-step troubleshooting workflow
2. Run each step live, narrating what you're checking
3. Simulate a failure (if possible): "What if DNS was broken?" — show `ping 8.8.8.8` works but `ping google.com` fails

**Key moments:**
- "This systematic approach saves you from guessing. Follow the steps in order, and you'll find the problem every time."
- "Step 4 vs Step 5 tells you if it's a DNS problem or a connectivity problem — this distinction matters"

---

## Segment 8: Wrap-Up (2-3 minutes)

**What to explain:**
- Recap: IP addresses, routing, ping, traceroute, ss, curl
- Flash the cheat sheet
- Preview: File 20 covers DNS and name resolution in depth

**What to show:**
- Quick diagnostic one-liner that combines multiple tests

---

## Common Mistakes to Address During Recording

1. Assuming "ping fails = server is down" — many servers block ICMP
2. Not using `-c` with ping on Linux — it runs forever
3. Confusing private and public IPs — "You can't SSH to a private IP from outside the network"
4. Forgetting to check DNS separately from connectivity
5. Using deprecated `ifconfig` and `netstat` instead of `ip` and `ss`

---

## B-Roll / Overlay Suggestions

- The network path mermaid diagram
- Overlay showing packet traveling through routers (animated)
- Side-by-side: private IP vs public IP
- Highlight the traceroute output where latency jumps
- Terminal zoom on the ss output showing process names
