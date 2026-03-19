# Recording Guide: Lesson 22 — Lab: Networking Basics

## Total Estimated Time: 55-70 minutes

---

## Segment 1: Lab Introduction (3-4 minutes)

### What to Show
- Terminal connected to VPS
- Quick overview of what tools should be installed

### What to Explain
- This is a hands-on lab — students should follow along on their own VPS
- We'll build a complete network profile of the server
- Run the prerequisite install command: `sudo apt install -y dnsutils traceroute net-tools curl whois mtr nmap`
- Emphasize: "This is what you do on Day 1 with a new server"

---

## Segment 2: Exercise 1 — Map Network Interfaces (6-8 minutes)

### What to Show
- `ip addr show` — walk through every line of output
- `ip -br addr show` — the clean summary version
- `curl -s ifconfig.me` — public IP
- `curl -s ipinfo.io/json | python3 -m json.tool` — geolocation and ISP info

### What to Explain
- Identify each interface: lo (loopback), eth0 (primary), any others
- Explain the subnet notation (e.g., /20 means a range of IPs)
- Why public IP might differ from interface IP (NAT in cloud environments)
- Point out the MAC address and where it appears

### Key Points to Hit
- Students should write down their interface name, IP, and subnet
- Explain that cloud VPSes often use private IPs with public NAT

---

## Segment 3: Exercise 2 — Routing Table (5-6 minutes)

### What to Show
- `ip route show` — annotate each line
- `ip route show default` — the gateway
- `ping -c 3 <gateway-ip>` — verify gateway reachability
- `ip neigh show` — ARP table

### What to Explain
- The default route is where ALL traffic goes unless there's a more specific route
- Local subnet routes mean "this network is directly connected"
- The 169.254.169.254 route (if present) is the cloud metadata service
- ARP table shows IP-to-MAC mappings of recently contacted hosts

### Key Points to Hit
- Default gateway is the most important routing concept
- If default gateway is unreachable, nothing works

---

## Segment 4: Exercise 3 — DNS Deep Dive (8-10 minutes)

### What to Show
- `cat /etc/resolv.conf`
- `dig google.com` — full output, explain each section
- `dig google.com A`, `dig google.com MX`, `dig google.com NS`, `dig google.com TXT`
- `dig +short google.com` — scripting-friendly output
- `dig +trace google.com` — full resolution chain
- `dig -x 8.8.8.8` — reverse lookup
- `time dig google.com` — show caching effect

### What to Explain
- The resolv.conf file tells the system which DNS servers to use
- Walk through dig output sections: QUESTION, ANSWER, AUTHORITY, ADDITIONAL
- Different record types and when you'd query each
- The +trace flag shows the entire delegation chain from root servers
- Reverse DNS maps IPs back to hostnames
- DNS caching makes second queries faster

### Key Points to Hit
- `dig +short` is what you use in scripts
- MX records for mail troubleshooting
- NS records to find authoritative servers
- Reverse DNS is important for mail servers and security

---

## Segment 5: Exercise 4 — Port Inventory (8-10 minutes)

### What to Show
- `sudo ss -tlnp` — walk through every listening service
- `sudo ss -ulnp` — UDP services
- `sudo lsof -i -P -n | grep LISTEN` — cross-reference
- Filter for security concerns: services on 0.0.0.0 vs 127.0.0.1
- The investigation loop for each service

### What to Explain
- Go through each listening service one by one and explain what it is
- Highlight which services are on all interfaces vs localhost only
- Discuss whether each service needs to be publicly accessible
- Show how to cross-reference ss with lsof for more detail
- This is a security audit exercise — know every open port

### Key Points to Hit
- Every open port is a potential attack surface
- Services on 0.0.0.0 need firewall protection or should be bound to 127.0.0.1
- Students should be able to explain every listening port on their server

---

## Segment 6: Exercise 5 — Trace Routes (6-8 minutes)

### What to Show
- `traceroute google.com` — explain each hop
- `traceroute -I google.com` vs `traceroute -T google.com`
- `mtr --report --report-cycles 10 google.com` — the superior tool
- Compare routes to different destinations

### What to Explain
- Each hop is a router between you and the destination
- Stars (* * *) mean the router doesn't respond to probes (not necessarily a problem)
- ICMP vs TCP traceroute — TCP works better through firewalls
- mtr combines ping and traceroute — shows packet loss per hop
- First few hops are your provider's network, then internet backbone, then destination's network

### Key Points to Hit
- mtr is the superior tool for network path analysis
- High packet loss at a specific hop indicates where the problem is
- Traceroute through firewalls may need TCP mode

---

## Segment 7: Exercise 6 — Port Testing (5-7 minutes)

### What to Show
- Bash /dev/tcp method: `echo > /dev/tcp/google.com/443`
- `curl -Is https://google.com | head -5`
- Self-testing: `curl localhost:80`
- `sudo nmap -sT localhost` — quick local scan
- Connection count: `ss -tn state established | wc -l`

### What to Explain
- Multiple ways to test if a port is open
- The /dev/tcp trick is useful when no tools are installed
- nmap should only be used on servers you own
- Self-testing helps verify services are responding correctly

### Key Points to Hit
- NEVER scan ports on servers you don't own
- Multiple tools confirm each other — use at least two methods

---

## Segment 8: Exercise 7 — The Network Profile Script (8-10 minutes)

### What to Show
- Create the profile script live or paste it from the lesson
- Run it and walk through the output section by section
- Show the saved report file
- Explain how this becomes your server baseline

### What to Explain
- This script automates everything we did manually
- Save it — run it when you first set up a server
- Run it again periodically or after changes to compare
- This is your "known good" baseline

### Key Points to Hit
- Automation saves time and ensures consistency
- Baseline documentation is essential for incident response
- Students should save this script in their toolbox

---

## Segment 9: Troubleshooting Scenarios and Wrap-Up (5-7 minutes)

### What to Show
- Walk through at least one troubleshooting scenario live
- Scenario A is the most practical: simulate "website not reachable" and debug step by step
- Show the systematic approach: DNS -> Route -> Firewall -> Service -> Application

### What to Explain
- Real-world troubleshooting follows a logical chain
- Don't skip steps — each layer can be the problem
- The commands from this lab ARE your debugging toolkit
- Preview the next lesson: curl, wget, and making HTTP requests from the command line

### Key Points to Hit
- Practice the systematic approach — it works for 90% of network issues
- Save the lab checklist and review it
- These skills will be used in every subsequent lesson

---

## Technical Requirements
- VPS with root access and internet connectivity
- Packages: dnsutils, traceroute, net-tools, curl, whois, mtr, nmap
- Ideally a web server running (nginx or apache) for port/service exercises
- Good terminal font size for readability during recording

## Common Mistakes to Avoid During Recording
- Moving too fast through command output — pause and explain each line
- Forgetting to explain what the student should see vs what you see (VPS-specific output)
- Not emphasizing the security implications of open ports
- Skipping the "why" — always explain why each command matters, not just what it does
