# Recording Guide: File 20 — DNS and Name Resolution

## Time Estimate: 45-55 minutes

---

## Pre-Recording Checklist

- [ ] Terminal with large font (18+)
- [ ] `dig` installed (`sudo apt install dnsutils`)
- [ ] `nslookup` available (comes with dnsutils)
- [ ] Working internet connection for live DNS queries
- [ ] Know your /etc/resolv.conf content
- [ ] A domain you own (optional, for live demo of DNS changes)

---

## Segment 1: Introduction and Telephone Directory Analogy (4-5 minutes)

**What to explain:**
- DNS is the internet's phone book — names to numbers
- The Yellow Pages / telephone directory analogy
- The distributed lookup chain: local resolver -> root -> TLD -> authoritative
- Show the mermaid sequence diagram

**Key moment:** Open a browser, type a URL, and say: "Between you pressing Enter and the page loading, your computer asked at least 4 different servers just to find the IP address. Let's understand that process."

---

## Segment 2: Local DNS Configuration (8-10 minutes)

**What to show:**
1. `cat /etc/resolv.conf` — show DNS server configuration
2. `grep "hosts:" /etc/nsswitch.conf` — show resolution order
3. `cat /etc/hosts` — show local overrides
4. Add a test entry: `echo "127.0.0.1 testapp.local" | sudo tee -a /etc/hosts`
5. `ping -c 1 testapp.local` — it resolves!
6. `dig testapp.local +short` — returns nothing (dig bypasses /etc/hosts)
7. `getent hosts testapp.local` — returns 127.0.0.1 (uses nsswitch order)
8. Clean up: remove the test entry

**Key moments:**
- The `dig` vs `getent` difference is CRITICAL — explain that this causes the "works on my machine" problem
- Show that /etc/hosts is checked BEFORE DNS
- Explain the `search` directive in resolv.conf

---

## Segment 3: dig — The DNS Power Tool (12-15 minutes)

**What to show:**
1. `dig google.com` — full output, walk through every section
2. `dig google.com +short` — just the IP
3. `dig google.com A` — explicit A record query
4. `dig google.com AAAA` — IPv6 address
5. `dig google.com NS` — nameservers
6. `dig google.com MX` — mail servers (explain priority numbers)
7. `dig google.com TXT` — text records (explain SPF)
8. `dig google.com SOA` — start of authority
9. `dig @1.1.1.1 google.com +short` — query specific server
10. `dig -x 8.8.8.8 +short` — reverse DNS

**Key moments:**
- Walk through the ANSWER SECTION slowly: domain, TTL, class, type, value
- Explain TTL: "300 means this answer is cached for 5 minutes — after that, it's looked up again"
- MX priority: "Lower number = higher priority. If server with priority 10 is down, try 20"
- TXT records: "Not just text — they carry critical security data like SPF and DKIM"

---

## Segment 4: dig +trace — Following the Chain (5-7 minutes)

**What to show:**
1. `dig +trace google.com`
2. Walk through each step:
   - Root servers (.)
   - .com TLD servers
   - google.com authoritative servers
   - Final answer
3. Explain what each hop returns

**Key moments:**
- "This is the ACTUAL path your DNS query takes — 4 levels of servers"
- Point out the timing at each step
- "In practice, most of this is cached, so you only hit the authoritative server"

---

## Segment 5: DNS Record Types Deep Dive (7-8 minutes)

**What to show:**
1. A vs AAAA: `dig github.com A` then `dig github.com AAAA`
2. CNAME: `dig www.github.com CNAME` — show the alias chain
3. MX: `dig gmail.com MX` — explain email routing
4. NS: `dig amazon.com NS` — show multiple nameservers
5. TXT: `dig google.com TXT` — find the SPF record
6. Reverse: `dig -x 8.8.8.8 +short` — IP to domain

**Key moments:**
- CNAME explanation: "www.github.com isn't a separate server — it's an alias pointing to github.com"
- Show the record types summary table
- MX priority: real-world email delivery explanation

---

## Segment 6: DNS Troubleshooting (8-10 minutes)

**What to show:**
1. Problem 1: Domain not resolving
   - Show the step-by-step diagnostic
   - Check if DNS works at all, try different servers
2. Problem 2: DNS changes not propagating
   - Check TTL, query multiple servers
   - Query authoritative server directly
3. The `getent` vs `dig` trick:
   - "dig says X, but the application sees Y — check /etc/hosts!"
4. DNS propagation check script (run it live if you have a domain)

**Key moments:**
- "90% of 'it works on my machine but not on the server' issues are DNS-related"
- Show querying the AUTHORITATIVE server: "This is the source of truth — if it has the right answer, just wait for propagation"
- Flush DNS cache demo: `sudo systemd-resolve --flush-caches`

---

## Segment 7: Practical DevOps Scenarios (5-7 minutes)

**What to show:**
1. The DNS health check script
2. SSL certificate verification: `dig _acme-challenge.domain.com TXT`
3. Checking SPF records: `dig domain.com TXT | grep spf`
4. Quick comparison across DNS providers

**Key moments:**
- "Before deploying a new service, always verify DNS is set up correctly"
- "SSL certificate issuance requires DNS verification — if the TXT record isn't there, you can't get a cert"
- "After a DNS migration, always check from multiple servers"

---

## Segment 8: Wrap-Up (2-3 minutes)

**What to explain:**
- Recap: DNS translates names to IPs through a hierarchical system
- /etc/hosts for local overrides, /etc/resolv.conf for DNS servers
- dig is your power tool, getent shows what the system actually uses
- "DNS problems are sneaky because they're intermittent and cache-dependent — now you know how to debug them"

**What to show:**
- Flash the DNS cheat sheet
- Quick one-liner: full DNS health check for a domain

---

## Common Mistakes to Address During Recording

1. Confusing `dig` results with what the system actually resolves (dig ignores /etc/hosts)
2. Forgetting about DNS caching when expecting changes to be immediate
3. Not checking TTL before making DNS changes (lower it first!)
4. Testing DNS from a machine with /etc/hosts overrides and getting confused
5. Not querying the authoritative server when debugging propagation

---

## B-Roll / Overlay Suggestions

- The mermaid sequence diagram of DNS resolution
- Animated packet traveling from resolver to root to TLD to authoritative
- Side-by-side: dig output vs nslookup output vs getent output
- DNS record type comparison table
- Timeline showing TTL expiry and cache refresh
