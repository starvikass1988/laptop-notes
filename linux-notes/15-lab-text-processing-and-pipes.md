# File 15: Lab — Text Processing and Pipes (Hands-On)

**Topic:** Analyzing auth.log, building pipe chains, awk CSV processing, sed transformations — putting text tools to work

**WHY THIS MATTERS:** Theory without practice is like reading a driving manual without ever touching a steering wheel. This lab takes every tool from Files 12-14 and puts them through real-world scenarios you'll face as a DevOps engineer: analyzing security logs, transforming configuration files, processing CSV data, and building automated reporting pipelines.

---

## Story: The Crime Scene Investigator

Think of a CSI officer in a Bollywood crime thriller. She arrives at a scene with a room full of evidence — scattered papers, phone records, bank statements, CCTV footage. She doesn't read every page front-to-back. Instead, she uses specific techniques: fingerprint dusting (`grep` — find matching patterns), magnifying glass (`awk` — extract specific fields), evidence tagging and sorting (`sort | uniq`), cross-referencing documents (`diff`), and assembling the timeline into a case file (`>`, `>>`, `tee`).

By the end of this lab, you'll have the same investigative skills for your server's "crime scenes" — log files that tell you exactly what happened, when, and by whom.

---

## Lab Setup: Create Practice Files

Before we begin, let's create realistic sample data files.

### Create a Simulated auth.log

```bash
# Create a realistic auth.log with various scenarios
cat > /tmp/auth.log << 'EOF'
Mar 19 06:15:01 server01 CRON[1234]: pam_unix(cron:session): session opened for user root(uid=0) by (uid=0)
Mar 19 06:15:01 server01 CRON[1234]: pam_unix(cron:session): session closed for user root
Mar 19 06:22:33 server01 sshd[2001]: Failed password for invalid user admin from 103.45.67.89 port 45678 ssh2
Mar 19 06:22:35 server01 sshd[2002]: Failed password for invalid user admin from 103.45.67.89 port 45679 ssh2
Mar 19 06:22:37 server01 sshd[2003]: Failed password for invalid user root from 103.45.67.89 port 45680 ssh2
Mar 19 06:22:39 server01 sshd[2004]: Failed password for invalid user test from 103.45.67.89 port 45681 ssh2
Mar 19 06:22:41 server01 sshd[2005]: Failed password for invalid user admin from 103.45.67.89 port 45682 ssh2
Mar 19 06:30:00 server01 sshd[2100]: Accepted publickey for devops from 192.168.1.50 port 54321 ssh2
Mar 19 06:30:00 server01 sshd[2100]: pam_unix(sshd:session): session opened for user devops(uid=1001) by (uid=0)
Mar 19 06:30:01 server01 systemd-logind[567]: New session 45 of user devops.
Mar 19 07:00:01 server01 CRON[2200]: pam_unix(cron:session): session opened for user root(uid=0) by (uid=0)
Mar 19 07:00:01 server01 CRON[2200]: pam_unix(cron:session): session closed for user root
Mar 19 07:45:12 server01 sshd[2301]: Failed password for invalid user ubuntu from 45.33.22.11 port 33456 ssh2
Mar 19 07:45:14 server01 sshd[2302]: Failed password for invalid user admin from 45.33.22.11 port 33457 ssh2
Mar 19 07:45:16 server01 sshd[2303]: Failed password for invalid user root from 45.33.22.11 port 33458 ssh2
Mar 19 07:45:18 server01 sshd[2304]: Failed password for invalid user pi from 45.33.22.11 port 33459 ssh2
Mar 19 07:45:20 server01 sshd[2305]: Failed password for invalid user test from 45.33.22.11 port 33460 ssh2
Mar 19 07:45:22 server01 sshd[2306]: Failed password for invalid user admin from 45.33.22.11 port 33461 ssh2
Mar 19 07:45:24 server01 sshd[2307]: Failed password for invalid user oracle from 45.33.22.11 port 33462 ssh2
Mar 19 08:00:01 server01 CRON[2400]: pam_unix(cron:session): session opened for user root(uid=0) by (uid=0)
Mar 19 08:00:01 server01 CRON[2400]: pam_unix(cron:session): session closed for user root
Mar 19 08:12:00 server01 sshd[2500]: Accepted password for deploy from 10.0.0.5 port 22345 ssh2
Mar 19 08:12:00 server01 sshd[2500]: pam_unix(sshd:session): session opened for user deploy(uid=1002) by (uid=0)
Mar 19 08:12:01 server01 systemd-logind[567]: New session 46 of user deploy.
Mar 19 08:30:00 server01 sudo: deploy : TTY=pts/1 ; PWD=/home/deploy ; USER=root ; COMMAND=/bin/systemctl restart nginx
Mar 19 08:30:00 server01 sudo: pam_unix(sudo:session): session opened for user root(uid=0) by deploy(uid=1002)
Mar 19 08:30:01 server01 sudo: pam_unix(sudo:session): session closed for user root
Mar 19 09:15:33 server01 sshd[2601]: Failed password for invalid user admin from 198.51.100.23 port 11234 ssh2
Mar 19 09:15:35 server01 sshd[2602]: Failed password for invalid user root from 198.51.100.23 port 11235 ssh2
Mar 19 09:15:37 server01 sshd[2603]: Failed password for invalid user admin from 198.51.100.23 port 11236 ssh2
Mar 19 09:45:00 server01 sshd[2700]: Accepted publickey for devops from 192.168.1.50 port 54400 ssh2
Mar 19 09:45:00 server01 sshd[2700]: pam_unix(sshd:session): session opened for user devops(uid=1001) by (uid=0)
Mar 19 10:00:01 server01 CRON[2800]: pam_unix(cron:session): session opened for user root(uid=0) by (uid=0)
Mar 19 10:00:01 server01 CRON[2800]: pam_unix(cron:session): session closed for user root
Mar 19 10:22:15 server01 sshd[2901]: Failed password for invalid user admin from 103.45.67.89 port 55001 ssh2
Mar 19 10:22:17 server01 sshd[2902]: Failed password for invalid user root from 103.45.67.89 port 55002 ssh2
Mar 19 10:22:19 server01 sshd[2903]: Failed password for invalid user test from 103.45.67.89 port 55003 ssh2
Mar 19 10:30:00 server01 sshd[2950]: Disconnected from user devops 192.168.1.50 port 54321
Mar 19 10:30:00 server01 sshd[2950]: pam_unix(sshd:session): session closed for user devops
EOF
```

### Create a Sample CSV Dataset

```bash
cat > /tmp/servers.csv << 'EOF'
hostname,ip_address,region,role,cpu_cores,ram_gb,disk_gb,status,uptime_days
web-01,10.0.1.10,us-east,webserver,4,8,100,running,45
web-02,10.0.1.11,us-east,webserver,4,8,100,running,45
web-03,10.0.2.10,us-west,webserver,4,8,100,running,30
api-01,10.0.1.20,us-east,apiserver,8,16,200,running,60
api-02,10.0.2.20,us-west,apiserver,8,16,200,running,60
db-01,10.0.1.30,us-east,database,16,64,1000,running,90
db-02,10.0.2.30,us-west,database,16,64,1000,running,90
db-03,10.0.3.30,eu-west,database,16,64,1000,stopped,0
cache-01,10.0.1.40,us-east,cache,8,32,50,running,120
cache-02,10.0.2.40,us-west,cache,8,32,50,running,120
monitor-01,10.0.1.50,us-east,monitoring,4,16,500,running,180
ci-01,10.0.1.60,us-east,cicd,8,32,500,running,15
ci-02,10.0.1.61,us-east,cicd,8,32,500,degraded,15
bastion-01,10.0.1.5,us-east,bastion,2,4,50,running,200
EOF
```

### Create a Sample Nginx Access Log

```bash
cat > /tmp/access.log << 'EOF'
192.168.1.100 - - [19/Mar/2025:10:00:01 +0530] "GET / HTTP/1.1" 200 5432 "-" "Mozilla/5.0"
192.168.1.100 - - [19/Mar/2025:10:00:02 +0530] "GET /css/style.css HTTP/1.1" 200 1234 "http://example.com/" "Mozilla/5.0"
192.168.1.100 - - [19/Mar/2025:10:00:02 +0530] "GET /js/app.js HTTP/1.1" 200 8765 "http://example.com/" "Mozilla/5.0"
10.0.0.45 - - [19/Mar/2025:10:00:05 +0530] "GET /api/users HTTP/1.1" 200 2345 "-" "curl/7.68.0"
10.0.0.45 - - [19/Mar/2025:10:00:06 +0530] "POST /api/login HTTP/1.1" 200 567 "-" "curl/7.68.0"
203.0.113.50 - - [19/Mar/2025:10:01:00 +0530] "GET /admin HTTP/1.1" 403 234 "-" "Python-urllib/3.8"
203.0.113.50 - - [19/Mar/2025:10:01:01 +0530] "GET /admin/config HTTP/1.1" 403 234 "-" "Python-urllib/3.8"
203.0.113.50 - - [19/Mar/2025:10:01:02 +0530] "GET /.env HTTP/1.1" 404 123 "-" "Python-urllib/3.8"
203.0.113.50 - - [19/Mar/2025:10:01:03 +0530] "GET /wp-admin HTTP/1.1" 404 123 "-" "Python-urllib/3.8"
203.0.113.50 - - [19/Mar/2025:10:01:04 +0530] "GET /phpmyadmin HTTP/1.1" 404 123 "-" "Python-urllib/3.8"
192.168.1.101 - - [19/Mar/2025:10:02:00 +0530] "GET / HTTP/1.1" 200 5432 "-" "Mozilla/5.0"
192.168.1.101 - - [19/Mar/2025:10:02:01 +0530] "GET /about HTTP/1.1" 200 3456 "http://example.com/" "Mozilla/5.0"
10.0.0.45 - - [19/Mar/2025:10:05:00 +0530] "GET /api/health HTTP/1.1" 200 45 "-" "ELB-HealthChecker/2.0"
10.0.0.45 - - [19/Mar/2025:10:05:01 +0530] "GET /api/users/123 HTTP/1.1" 200 789 "-" "curl/7.68.0"
10.0.0.45 - - [19/Mar/2025:10:05:02 +0530] "DELETE /api/users/456 HTTP/1.1" 500 234 "-" "curl/7.68.0"
192.168.1.102 - - [19/Mar/2025:10:06:00 +0530] "GET / HTTP/1.1" 200 5432 "-" "Chrome/120.0"
192.168.1.102 - - [19/Mar/2025:10:06:01 +0530] "GET /products HTTP/1.1" 200 8900 "http://example.com/" "Chrome/120.0"
192.168.1.102 - - [19/Mar/2025:10:06:02 +0530] "GET /products/42 HTTP/1.1" 200 4567 "http://example.com/products" "Chrome/120.0"
203.0.113.50 - - [19/Mar/2025:10:07:00 +0530] "POST /api/login HTTP/1.1" 401 123 "-" "Python-urllib/3.8"
203.0.113.50 - - [19/Mar/2025:10:07:01 +0530] "POST /api/login HTTP/1.1" 401 123 "-" "Python-urllib/3.8"
203.0.113.50 - - [19/Mar/2025:10:07:02 +0530] "POST /api/login HTTP/1.1" 401 123 "-" "Python-urllib/3.8"
10.0.0.45 - - [19/Mar/2025:10:10:00 +0530] "GET /api/health HTTP/1.1" 200 45 "-" "ELB-HealthChecker/2.0"
192.168.1.100 - - [19/Mar/2025:10:10:01 +0530] "GET / HTTP/1.1" 200 5432 "-" "Mozilla/5.0"
192.168.1.103 - - [19/Mar/2025:10:11:00 +0530] "GET / HTTP/1.1" 200 5432 "-" "Safari/17.2"
198.51.100.99 - - [19/Mar/2025:10:12:00 +0530] "GET /api/users HTTP/1.1" 429 89 "-" "Go-http-client/2.0"
EOF
```

---

## Lab Exercise 1: Security Log Analysis (auth.log)

### Task 1.1: Find All Failed Login Attempts

```bash
grep "Failed password" /tmp/auth.log

EXPECTED OUTPUT:
  Mar 19 06:22:33 server01 sshd[2001]: Failed password for invalid user admin from 103.45.67.89 port 45678 ssh2
  Mar 19 06:22:35 server01 sshd[2002]: Failed password for invalid user admin from 103.45.67.89 port 45679 ssh2
  Mar 19 06:22:37 server01 sshd[2003]: Failed password for invalid user root from 103.45.67.89 port 45680 ssh2
  ... (and more)
```

### Task 1.2: Count Failed Login Attempts

```bash
grep -c "Failed password" /tmp/auth.log

EXPECTED OUTPUT:
  15
```

### Task 1.3: Extract Attacker IP Addresses

```bash
grep "Failed password" /tmp/auth.log | awk '{print $(NF-3)}'

EXPECTED OUTPUT:
  103.45.67.89
  103.45.67.89
  103.45.67.89
  103.45.67.89
  103.45.67.89
  45.33.22.11
  45.33.22.11
  45.33.22.11
  45.33.22.11
  45.33.22.11
  45.33.22.11
  45.33.22.11
  198.51.100.23
  198.51.100.23
  198.51.100.23
```

### Task 1.4: Rank Attackers by Number of Attempts

```bash
grep "Failed password" /tmp/auth.log \
  | awk '{print $(NF-3)}' \
  | sort \
  | uniq -c \
  | sort -rn

EXPECTED OUTPUT:
       7 45.33.22.11
       5 103.45.67.89
       3 198.51.100.23
```

### Task 1.5: Extract Usernames Being Targeted

```bash
grep "Failed password" /tmp/auth.log \
  | awk '{for(i=1;i<=NF;i++) if($i=="user") print $(i+1)}' \
  | sort \
  | uniq -c \
  | sort -rn

EXPECTED OUTPUT:
       6 admin
       4 root
       2 test
       1 ubuntu
       1 pi
       1 oracle
```

### Task 1.6: Find Successful Logins

```bash
grep "Accepted" /tmp/auth.log

EXPECTED OUTPUT:
  Mar 19 06:30:00 server01 sshd[2100]: Accepted publickey for devops from 192.168.1.50 port 54321 ssh2
  Mar 19 08:12:00 server01 sshd[2500]: Accepted password for deploy from 10.0.0.5 port 22345 ssh2
  Mar 19 09:45:00 server01 sshd[2700]: Accepted publickey for devops from 192.168.1.50 port 54400 ssh2
```

### Task 1.7: Who Used sudo and What Did They Run?

```bash
grep "sudo:" /tmp/auth.log | grep "COMMAND"

EXPECTED OUTPUT:
  Mar 19 08:30:00 server01 sudo: deploy : TTY=pts/1 ; PWD=/home/deploy ; USER=root ; COMMAND=/bin/systemctl restart nginx
```

```bash
# Extract just the user and command
grep "sudo:" /tmp/auth.log | grep "COMMAND" \
  | awk -F':' '{print $4}' \
  | awk '{print $1, "ran:", $NF}'

EXPECTED OUTPUT:
  deploy ran: nginx
```

### Task 1.8: Generate a Complete Security Summary

```bash
{
  echo "======================================"
  echo "  SECURITY REPORT - $(date +%Y-%m-%d)"
  echo "======================================"
  echo ""
  echo "--- Failed Login Attempts ---"
  echo "Total: $(grep -c 'Failed password' /tmp/auth.log)"
  echo ""
  echo "By IP Address:"
  grep "Failed password" /tmp/auth.log | awk '{print $(NF-3)}' | sort | uniq -c | sort -rn
  echo ""
  echo "By Username Targeted:"
  grep "Failed password" /tmp/auth.log | awk '{for(i=1;i<=NF;i++) if($i=="user") print $(i+1)}' | sort | uniq -c | sort -rn
  echo ""
  echo "--- Successful Logins ---"
  grep "Accepted" /tmp/auth.log | awk '{print $9, "from", $11, "via", $7}'
  echo ""
  echo "--- Sudo Commands ---"
  grep "sudo:" /tmp/auth.log | grep "COMMAND" | awk -F'COMMAND=' '{print $2}'
  echo ""
  echo "======================================"
} | tee /tmp/security-report.txt

EXPECTED OUTPUT:
  ======================================
    SECURITY REPORT - 2025-03-19
  ======================================

  --- Failed Login Attempts ---
  Total: 15

  By IP Address:
        7 45.33.22.11
        5 103.45.67.89
        3 198.51.100.23

  By Username Targeted:
        6 admin
        4 root
        2 test
        1 ubuntu
        1 pi
        1 oracle

  --- Successful Logins ---
  devops from 192.168.1.50 via publickey
  deploy from 10.0.0.5 via password
  devops from 192.168.1.50 via publickey

  --- Sudo Commands ---
  /bin/systemctl restart nginx

  ======================================
```

---

## Lab Exercise 2: CSV Data Processing with awk

### Task 2.1: Display Server Inventory (Formatted)

```bash
awk -F',' 'NR == 1 { next } { printf "%-14s %-14s %-10s %-12s %s\n", $1, $2, $3, $4, $8 }' /tmp/servers.csv

EXPECTED OUTPUT:
  web-01         10.0.1.10      us-east    webserver    running
  web-02         10.0.1.11      us-east    webserver    running
  web-03         10.0.2.10      us-west    webserver    running
  api-01         10.0.1.20      us-east    apiserver    running
  api-02         10.0.2.20      us-west    apiserver    running
  db-01          10.0.1.30      us-east    database     running
  db-02          10.0.2.30      us-west    database     running
  db-03          10.0.3.30      eu-west    database     stopped
  cache-01       10.0.1.40      us-east    cache        running
  cache-02       10.0.2.40      us-west    cache        running
  monitor-01     10.0.1.50      us-east    monitoring   running
  ci-01          10.0.1.60      us-east    cicd         running
  ci-02          10.0.1.61      us-east    cicd         degraded
  bastion-01     10.0.1.5       us-east    bastion      running
```

### Task 2.2: Count Servers by Region

```bash
awk -F',' 'NR > 1 { region[$3]++ } END { for (r in region) printf "%-10s %d servers\n", r, region[r] }' /tmp/servers.csv

EXPECTED OUTPUT:
  us-east    9 servers
  us-west    4 servers
  eu-west    1 servers
```

### Task 2.3: Total Resources by Role

```bash
awk -F',' 'NR > 1 {
    cpu[$4] += $5
    ram[$4] += $6
    disk[$4] += $7
    count[$4]++
}
END {
    printf "%-14s %6s %8s %8s %6s\n", "Role", "CPUs", "RAM(GB)", "Disk(GB)", "Count"
    printf "%-14s %6s %8s %8s %6s\n", "----", "----", "-------", "--------", "-----"
    for (r in cpu)
        printf "%-14s %6d %8d %8d %6d\n", r, cpu[r], ram[r], disk[r], count[r]
}' /tmp/servers.csv

EXPECTED OUTPUT:
  Role             CPUs  RAM(GB) Disk(GB)  Count
  ----             ----  -------  --------  -----
  webserver          12       24      300      3
  apiserver          16       32      400      2
  database           48      192     3000      3
  cache              16       64      100      2
  monitoring          4       16      500      1
  cicd               16       64     1000      2
  bastion             2        4       50      1
```

### Task 2.4: Find Problematic Servers

```bash
# Servers that are NOT running
awk -F',' 'NR > 1 && $8 != "running" { print $1, $8 }' /tmp/servers.csv

EXPECTED OUTPUT:
  db-03 stopped
  ci-02 degraded
```

### Task 2.5: Generate a Markdown Report

```bash
{
  echo "# Server Inventory Report"
  echo ""
  echo "Generated: $(date)"
  echo ""
  echo "## Summary"
  echo ""
  echo "| Metric | Value |"
  echo "|--------|-------|"
  echo "| Total Servers | $(awk -F',' 'NR > 1' /tmp/servers.csv | wc -l) |"
  echo "| Running | $(awk -F',' '$8 == "running"' /tmp/servers.csv | wc -l) |"
  echo "| Not Running | $(awk -F',' 'NR > 1 && $8 != "running"' /tmp/servers.csv | wc -l) |"
  echo "| Total CPU Cores | $(awk -F',' 'NR > 1 { sum += $5 } END { print sum }' /tmp/servers.csv) |"
  echo "| Total RAM (GB) | $(awk -F',' 'NR > 1 { sum += $6 } END { print sum }' /tmp/servers.csv) |"
  echo ""
  echo "## Alerts"
  echo ""
  awk -F',' 'NR > 1 && $8 != "running" { printf "- **%s** is %s\n", $1, $8 }' /tmp/servers.csv
} > /tmp/server-report.md

cat /tmp/server-report.md

EXPECTED OUTPUT:
  # Server Inventory Report

  Generated: Wed Mar 19 11:30:00 IST 2025

  ## Summary

  | Metric | Value |
  |--------|-------|
  | Total Servers | 14 |
  | Running | 12 |
  | Not Running | 2 |
  | Total CPU Cores | 114 |
  | Total RAM (GB) | 396 |

  ## Alerts

  - **db-03** is stopped
  - **ci-02** is degraded
```

---

## Lab Exercise 3: Nginx Access Log Analysis

### Task 3.1: Top Requesting IPs

```bash
awk '{ print $1 }' /tmp/access.log | sort | uniq -c | sort -rn

EXPECTED OUTPUT:
       7 10.0.0.45
       6 203.0.113.50
       5 192.168.1.100
       3 192.168.1.102
       2 192.168.1.101
       1 198.51.100.99
       1 192.168.1.103
```

### Task 3.2: HTTP Status Code Distribution

```bash
awk '{ print $9 }' /tmp/access.log | sort | uniq -c | sort -rn

EXPECTED OUTPUT:
      14 200
       5 404
       3 401
       2 403
       1 500
       1 429
```

### Task 3.3: Find All Non-200 Requests

```bash
awk '$9 != 200 { printf "%-18s %s %s %s\n", $1, $9, $6, $7 }' /tmp/access.log

EXPECTED OUTPUT:
  203.0.113.50       403 "GET /admin
  203.0.113.50       403 "GET /admin/config
  203.0.113.50       404 "GET /.env
  203.0.113.50       404 "GET /wp-admin
  203.0.113.50       404 "GET /phpmyadmin
  10.0.0.45          500 "DELETE /api/users/456
  203.0.113.50       401 "POST /api/login
  203.0.113.50       401 "POST /api/login
  203.0.113.50       401 "POST /api/login
  198.51.100.99      429 "GET /api/users
```

### Task 3.4: Detect Suspicious Activity (Scanning/Brute-Force)

```bash
# IPs with high error rates
echo "=== Potential Attackers ==="
awk '$9 >= 400 { ips[$1]++ } END { for (ip in ips) if (ips[ip] >= 3) printf "%-18s %d bad requests\n", ip, ips[ip] }' /tmp/access.log

EXPECTED OUTPUT:
  === Potential Attackers ===
  203.0.113.50       8 bad requests
```

### Task 3.5: Most Requested Pages

```bash
awk '{ print $7 }' /tmp/access.log | sort | uniq -c | sort -rn | head -10

EXPECTED OUTPUT:
       4 /
       3 /api/login
       2 /api/users
       2 /api/health
       1 /products/42
       1 /products
       1 /phpmyadmin
       1 /js/app.js
       1 /css/style.css
       1 /admin/config
```

---

## Lab Exercise 4: sed Transformations

### Task 4.1: Convert Config from Dev to Production

```bash
cat > /tmp/app-config.yaml << 'EOF'
# Application Configuration
app:
  name: myapp
  environment: development
  debug: true
  log_level: verbose

database:
  host: localhost
  port: 27017
  name: myapp_dev
  pool_size: 5

redis:
  host: localhost
  port: 6379

api:
  base_url: http://localhost:3000
  rate_limit: 1000
  cors_origin: http://localhost:5173
EOF
```

```bash
# Transform to production config
sed -e 's/environment: development/environment: production/' \
    -e 's/debug: true/debug: false/' \
    -e 's/log_level: verbose/log_level: error/' \
    -e 's/host: localhost/host: prod-db.internal/' \
    -e 's/name: myapp_dev/name: myapp_prod/' \
    -e 's/pool_size: 5/pool_size: 50/' \
    -e 's|http://localhost:3000|https://api.myapp.com|' \
    -e 's/rate_limit: 1000/rate_limit: 100/' \
    -e 's|http://localhost:5173|https://myapp.com|' \
    /tmp/app-config.yaml | tee /tmp/app-config-prod.yaml

EXPECTED OUTPUT:
  # Application Configuration
  app:
    name: myapp
    environment: production
    debug: false
    log_level: error

  database:
    host: prod-db.internal
    port: 27017
    name: myapp_prod
    pool_size: 50

  redis:
    host: prod-db.internal
    port: 6379

  api:
    base_url: https://api.myapp.com
    rate_limit: 100
    cors_origin: https://myapp.com
```

### Task 4.2: Verify the Diff

```bash
diff -u /tmp/app-config.yaml /tmp/app-config-prod.yaml

EXPECTED OUTPUT:
  --- /tmp/app-config.yaml
  +++ /tmp/app-config-prod.yaml
  @@ -2,8 +2,8 @@
   app:
     name: myapp
  -  environment: development
  -  debug: true
  -  log_level: verbose
  +  environment: production
  +  debug: false
  +  log_level: error
   ...
```

### Task 4.3: Add Line Numbers to a File

```bash
# Using sed
sed '=' /tmp/app-config.yaml | sed 'N; s/\n/\t/'

# Or more simply with awk
awk '{ printf "%3d  %s\n", NR, $0 }' /tmp/app-config.yaml
```

### Task 4.4: Remove Comments and Empty Lines

```bash
sed '/^#/d; /^$/d; /^[[:space:]]*$/d' /tmp/app-config.yaml

EXPECTED OUTPUT:
  app:
    name: myapp
    environment: development
    debug: true
    log_level: verbose
  database:
    host: localhost
    port: 27017
    name: myapp_dev
    pool_size: 5
  redis:
    host: localhost
    port: 6379
  api:
    base_url: http://localhost:3000
    rate_limit: 1000
    cors_origin: http://localhost:5173
```

---

## Lab Exercise 5: Building Complex Pipe Chains

### Task 5.1: One-Liner System Dashboard

```bash
echo "=== SYSTEM DASHBOARD $(date) ===" && \
echo "Uptime: $(uptime -p 2>/dev/null || uptime)" && \
echo "Load: $(cat /proc/loadavg 2>/dev/null | cut -d' ' -f1-3 || echo 'N/A')" && \
echo "Memory: $(free -h 2>/dev/null | awk '/Mem:/{print $3"/"$2}' || echo 'N/A')" && \
echo "Disk: $(df -h / 2>/dev/null | awk 'NR==2{print $3"/"$2, $5}' || echo 'N/A')" && \
echo "Processes: $(ps aux 2>/dev/null | wc -l)"
```

### Task 5.2: Find the Busiest Hour in Access Logs

```bash
awk '{
    split($4, time, ":")
    hour = time[2]
    count[hour]++
}
END {
    for (h in count)
        printf "%s:00 - %d requests\n", h, count[h]
}' /tmp/access.log | sort

EXPECTED OUTPUT:
  10:00 - 25 requests
```

### Task 5.3: Cross-Reference Attackers

```bash
# Find IPs that appear in BOTH auth.log (failed) and access.log (suspicious)
comm -12 \
  <(grep "Failed password" /tmp/auth.log | awk '{print $(NF-3)}' | sort -u) \
  <(awk '$9 >= 400 {print $1}' /tmp/access.log | sort -u)

EXPECTED OUTPUT:
  198.51.100.23
```

### Task 5.4: Pipeline with Error Handling

```bash
# Analyze auth.log and fall back gracefully if file is missing
{
  if [ -f /tmp/auth.log ]; then
    echo "Failed login attempts by hour:"
    grep "Failed password" /tmp/auth.log \
      | awk '{ print $3 }' \
      | cut -d: -f1 \
      | sort \
      | uniq -c \
      | sort -rn \
      | awk '{ printf "  %s:00 - %d attempts\n", $2, $1 }'
  else
    echo "WARNING: auth.log not found"
  fi
} | tee /tmp/hourly-attacks.txt

EXPECTED OUTPUT:
  Failed login attempts by hour:
    10:00 - 3 attempts
    09:00 - 3 attempts
    07:00 - 7 attempts
    06:00 - 5 attempts
```

---

## Lab Exercise 6: Challenge Problems

### Challenge 1: Build a Fail2Ban-Style Report

```bash
# Find IPs with more than 3 failed attempts and generate a block list
echo "# Auto-generated block list - $(date)" > /tmp/blocklist.txt
grep "Failed password" /tmp/auth.log \
  | awk '{print $(NF-3)}' \
  | sort \
  | uniq -c \
  | sort -rn \
  | awk '$1 >= 3 { printf "iptables -A INPUT -s %s -j DROP  # %d attempts\n", $2, $1 }' \
  | tee -a /tmp/blocklist.txt

cat /tmp/blocklist.txt

EXPECTED OUTPUT:
  # Auto-generated block list - Wed Mar 19 11:45:00 IST 2025
  iptables -A INPUT -s 45.33.22.11 -j DROP  # 7 attempts
  iptables -A INPUT -s 103.45.67.89 -j DROP  # 5 attempts
  iptables -A INPUT -s 198.51.100.23 -j DROP  # 3 attempts
```

### Challenge 2: CSV to HTML Table

```bash
awk -F',' '
BEGIN {
    print "<table border=\"1\">"
}
NR == 1 {
    print "  <tr>"
    for (i=1; i<=NF; i++) printf "    <th>%s</th>\n", $i
    print "  </tr>"
    next
}
{
    print "  <tr>"
    for (i=1; i<=NF; i++) printf "    <td>%s</td>\n", $i
    print "  </tr>"
}
END {
    print "</table>"
}' /tmp/servers.csv > /tmp/servers.html

head -15 /tmp/servers.html

EXPECTED OUTPUT:
  <table border="1">
    <tr>
      <th>hostname</th>
      <th>ip_address</th>
      <th>region</th>
      <th>role</th>
      <th>cpu_cores</th>
      <th>ram_gb</th>
      <th>disk_gb</th>
      <th>status</th>
      <th>uptime_days</th>
    </tr>
    <tr>
      <td>web-01</td>
      <td>10.0.1.10</td>
```

### Challenge 3: Complete Monitoring Pipeline

```bash
{
  echo "============================================"
  echo "  INFRASTRUCTURE MONITORING REPORT"
  echo "  Generated: $(date)"
  echo "============================================"
  echo ""

  echo "1. SECURITY ALERTS"
  echo "   Failed SSH attempts: $(grep -c 'Failed password' /tmp/auth.log)"
  echo "   Unique attacker IPs: $(grep 'Failed password' /tmp/auth.log | awk '{print $(NF-3)}' | sort -u | wc -l)"
  echo ""

  echo "2. WEB TRAFFIC SUMMARY"
  echo "   Total requests: $(wc -l < /tmp/access.log)"
  echo "   Unique visitors: $(awk '{print $1}' /tmp/access.log | sort -u | wc -l)"
  echo "   Error rate: $(awk '$9 >= 400 {e++} END {printf "%.1f%%", (e/NR)*100}' /tmp/access.log)"
  echo ""

  echo "3. SERVER FLEET STATUS"
  awk -F',' 'NR > 1 {
      status[$8]++
  } END {
      for (s in status) printf "   %-12s %d servers\n", s, status[s]
  }' /tmp/servers.csv
  echo ""

  echo "4. ACTION ITEMS"
  echo "   [ ] Block IPs with 5+ failed attempts:"
  grep "Failed password" /tmp/auth.log | awk '{print $(NF-3)}' | sort | uniq -c | awk '$1>=5 {printf "       - %s (%d attempts)\n", $2, $1}'
  echo "   [ ] Investigate stopped/degraded servers:"
  awk -F',' 'NR>1 && $8!="running" {printf "       - %s (%s)\n", $1, $8}' /tmp/servers.csv
  echo ""
  echo "============================================"
} | tee /tmp/monitoring-report.txt
```

---

## Cleanup

```bash
rm -f /tmp/auth.log /tmp/servers.csv /tmp/access.log
rm -f /tmp/security-report.txt /tmp/server-report.md
rm -f /tmp/app-config.yaml /tmp/app-config-prod.yaml
rm -f /tmp/blocklist.txt /tmp/servers.html
rm -f /tmp/monitoring-report.txt /tmp/hourly-attacks.txt
echo "Lab cleanup complete!"
```

---

## Key Takeaways

1. **`grep "Failed password" auth.log` is your first security check** — learning to extract attacker IPs and targeted usernames is a real-world skill you'll use immediately.
2. **The `awk '{print $X}' | sort | uniq -c | sort -rn` pattern is universal** — it works for IPs, usernames, URLs, status codes, error types, and any categorical data.
3. **awk is your CSV Swiss Army knife** — `-F','` turns awk into a powerful CSV processor with math, grouping, and formatting capabilities.
4. **sed can transform configs between environments** — chaining multiple `-e` substitutions lets you convert dev configs to production in one command.
5. **Brace groups `{ }` combine multiple commands into a single output stream** — perfect for building reports that mix text and command output.
6. **`tee` lets you save AND view at the same time** — always use it when generating reports so you can verify the output instantly.
7. **`diff -u` verifies your transformations** — after any sed transformation, diff the before and after to confirm only the intended changes were made.
8. **Process substitution `<()` enables cross-file analysis** — `comm -12 <(cmd1) <(cmd2)` finds common elements between two command outputs without temporary files.
9. **Build pipelines incrementally, not all at once** — add one pipe at a time, verify each stage works, then add the next.
10. **Real monitoring combines multiple data sources** — the best reports pull from logs, system stats, and inventory data to give a complete picture.
