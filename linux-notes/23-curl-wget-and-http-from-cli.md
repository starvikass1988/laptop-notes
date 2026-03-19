# Lesson 23: curl, wget, and HTTP from the Command Line

## Topic
Mastering HTTP requests from the terminal — curl for API interactions (GET, POST, headers, authentication), wget for file downloads, and understanding HTTP status codes that every DevOps engineer encounters daily.

---

## WHY THIS MATTERS

APIs are the backbone of modern infrastructure. You deploy with APIs, monitor with APIs, configure with APIs. When your CI/CD pipeline calls a webhook, when your health check pings an endpoint, when you debug why a microservice isn't responding — you need to speak HTTP from the command line. `curl` is the universal translator between you and any web service. `wget` is the reliable workhorse for downloading files. Together, they eliminate the need to open a browser, install Postman, or write a script just to make a simple request. In production incidents, speed matters, and these tools are already on every server.

---

## Story: The Telephone Operator

Before smartphones and direct-dial numbers, telephone calls went through a **switchboard operator**. You'd pick up the phone and say: "Operator, connect me to Dr. Patel's office." The operator would plug a cable into the right socket, ring the other end, and connect you.

**curl** is your telephone operator for the internet.

When you type `curl https://api.github.com`, you're saying: "Operator, connect me to GitHub's API, make a GET request, and read me back whatever they say."

But the operator can do more than just connect calls:

- **"Operator, tell them I'm sending a letter"** — that's a POST request with data
- **"Operator, tell them my name is John and here's my ID"** — that's sending headers and authentication
- **"Operator, just tell me if they picked up, don't read the message"** — that's a HEAD request
- **"Operator, tell them to delete my appointment"** — that's a DELETE request
- **"Operator, follow wherever they redirect me"** — that's the `-L` flag

The operator also reports back status codes: "They said **200** — everything's fine." Or "They said **404** — nobody home at that number." Or the dreaded "They said **500** — their phone system is broken."

**wget** is a different kind of service — it's the **mail-order catalog delivery**. You give it an address, and it reliably downloads and saves the file locally. It can even resume interrupted deliveries and follow redirects automatically. It's simpler than curl but perfect for its job: getting files from point A to point B.

Understanding HTTP status codes is like understanding the operator's responses. A good operator (DevOps engineer) knows immediately what 301, 403, 502, and 504 mean — and what to do about each one.

---

## HTTP Status Codes Reference

### Status Code Categories

```
1xx — Informational (request received, processing)
2xx — Success (request accepted, understood, completed)
3xx — Redirection (further action needed)
4xx — Client Error (your fault)
5xx — Server Error (their fault / your server's fault)
```

### The Codes You Must Memorize

| Code | Meaning | DevOps Context |
|------|---------|----------------|
| **200** | OK | Request succeeded. The standard happy response. |
| **201** | Created | Resource created successfully (after POST). |
| **204** | No Content | Success but no body (common for DELETE). |
| **301** | Moved Permanently | URL permanently changed. Update your links. |
| **302** | Found (Temporary Redirect) | Temporary redirect. Don't update links. |
| **304** | Not Modified | Cached version is still valid. |
| **400** | Bad Request | Malformed request — check your payload/syntax. |
| **401** | Unauthorized | No credentials or invalid credentials. |
| **403** | Forbidden | Valid credentials but insufficient permissions. |
| **404** | Not Found | Endpoint doesn't exist. Check the URL. |
| **405** | Method Not Allowed | Wrong HTTP method (e.g., GET instead of POST). |
| **408** | Request Timeout | Server tired of waiting for your request. |
| **429** | Too Many Requests | Rate limited. Back off and retry. |
| **500** | Internal Server Error | Server crashed. Check logs. |
| **502** | Bad Gateway | Reverse proxy can't reach backend. |
| **503** | Service Unavailable | Server overloaded or in maintenance. |
| **504** | Gateway Timeout | Reverse proxy timeout waiting for backend. |

### The DevOps Quick Decoder

```
Got 4xx? → The request is wrong. Fix the client side.
Got 5xx? → The server is wrong. Fix the server side.
Got 502? → Your backend (app server) is down or unreachable.
Got 503? → Your backend is overloaded or starting up.
Got 504? → Your backend is too slow to respond.
```

---

## Command: curl

### SYNTAX

```
curl [OPTIONS] URL
```

### KEY FLAGS

| Flag | Meaning | Example |
|------|---------|---------|
| `-X METHOD` | Set HTTP method | `curl -X POST url` |
| `-H "Header"` | Add a header | `curl -H "Content-Type: application/json" url` |
| `-d DATA` | Send data (POST body) | `curl -d '{"key":"val"}' url` |
| `-o FILE` | Save output to file | `curl -o page.html url` |
| `-O` | Save with remote filename | `curl -O url/file.tar.gz` |
| `-I` | HEAD request (headers only) | `curl -I url` |
| `-i` | Include response headers | `curl -i url` |
| `-s` | Silent (no progress bar) | `curl -s url` |
| `-S` | Show errors even in silent mode | `curl -sS url` |
| `-v` | Verbose (show full request/response) | `curl -v url` |
| `-L` | Follow redirects | `curl -L url` |
| `-u user:pass` | Basic authentication | `curl -u admin:secret url` |
| `-k` | Skip SSL verification | `curl -k https://self-signed.example` |
| `-w FORMAT` | Custom output format | `curl -w "%{http_code}" url` |
| `-b COOKIE` | Send cookie | `curl -b "session=abc123" url` |
| `-c FILE` | Save cookies to file | `curl -c cookies.txt url` |
| `--connect-timeout N` | Connection timeout (seconds) | `curl --connect-timeout 5 url` |
| `-m N` | Maximum time (seconds) | `curl -m 10 url` |
| `--retry N` | Retry on failure | `curl --retry 3 url` |
| `-f` | Fail silently on HTTP errors | `curl -f url` |
| `--compressed` | Request compressed response | `curl --compressed url` |

---

### GET Requests

```bash
# Simple GET
curl https://api.github.com

# GET with headers displayed
curl -i https://api.github.com

# GET with verbose output (see the full conversation)
curl -v https://api.github.com

# Output:
# > GET / HTTP/2
# > Host: api.github.com
# > User-Agent: curl/7.81.0
# > Accept: */*
# >
# < HTTP/2 200
# < content-type: application/json; charset=utf-8
# < x-ratelimit-limit: 60
# < x-ratelimit-remaining: 58
# ...
# { "current_user_url": "https://api.github.com/user", ... }
```

```bash
# GET with custom headers
curl -H "Accept: application/json" \
     -H "User-Agent: MyApp/1.0" \
     https://api.example.com/data

# GET with query parameters (just include them in the URL)
curl "https://api.example.com/search?q=linux&page=1&limit=10"

# Silent GET — just the body, no progress
curl -s https://api.github.com | python3 -m json.tool

# GET and extract just the HTTP status code
curl -s -o /dev/null -w "%{http_code}" https://google.com
# Output: 200
```

---

### POST Requests

```bash
# POST with JSON data
curl -X POST \
     -H "Content-Type: application/json" \
     -d '{"name": "server01", "environment": "production"}' \
     https://api.example.com/servers

# POST with form data
curl -X POST \
     -d "username=admin&password=secret" \
     https://example.com/login

# POST with data from a file
curl -X POST \
     -H "Content-Type: application/json" \
     -d @payload.json \
     https://api.example.com/deploy

# POST and see the response headers
curl -i -X POST \
     -H "Content-Type: application/json" \
     -d '{"message": "Deployment complete"}' \
     https://hooks.slack.com/services/T00/B00/xxx
```

---

### PUT and DELETE Requests

```bash
# PUT — update a resource
curl -X PUT \
     -H "Content-Type: application/json" \
     -d '{"status": "active", "replicas": 3}' \
     https://api.example.com/servers/server01

# PATCH — partial update
curl -X PATCH \
     -H "Content-Type: application/json" \
     -d '{"replicas": 5}' \
     https://api.example.com/servers/server01

# DELETE — remove a resource
curl -X DELETE \
     -H "Authorization: Bearer mytoken123" \
     https://api.example.com/servers/server01
```

---

### Authentication

```bash
# Basic Auth
curl -u username:password https://api.example.com/protected

# Bearer Token (most modern APIs)
curl -H "Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..." \
     https://api.example.com/data

# API Key in header
curl -H "X-API-Key: abc123def456" \
     https://api.example.com/data

# API Key in URL (less secure, but some APIs require it)
curl "https://api.example.com/data?api_key=abc123def456"
```

---

### File Downloads with curl

```bash
# Download and save with specific name
curl -o myfile.tar.gz https://example.com/file.tar.gz

# Download and save with original filename
curl -O https://example.com/file.tar.gz

# Download with progress bar
curl -# -O https://example.com/large-file.iso

# Resume an interrupted download
curl -C - -O https://example.com/large-file.iso

# Download multiple files
curl -O https://example.com/file1.tar.gz \
     -O https://example.com/file2.tar.gz
```

---

### Advanced curl Techniques

```bash
# Custom output format — perfect for monitoring scripts
curl -s -o /dev/null -w "\
HTTP Code: %{http_code}\n\
Time Total: %{time_total}s\n\
Time Connect: %{time_connect}s\n\
Time TTFB: %{time_starttransfer}s\n\
Size: %{size_download} bytes\n\
Speed: %{speed_download} bytes/sec\n" \
https://google.com

# Output:
# HTTP Code: 200
# Time Total: 0.234s
# Time Connect: 0.045s
# Time TTFB: 0.189s
# Size: 14726 bytes
# Speed: 62923 bytes/sec
```

```bash
# Health check script using curl
check_health() {
    local url=$1
    local code=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 5 -m 10 "$url")
    if [ "$code" = "200" ]; then
        echo "OK: $url ($code)"
    else
        echo "FAIL: $url ($code)"
    fi
}

check_health https://google.com
check_health https://api.github.com
check_health https://nonexistent.example.com
```

```bash
# Send a Slack/Discord webhook notification
curl -X POST \
     -H "Content-Type: application/json" \
     -d '{"text": "Deployment to production completed successfully!"}' \
     https://hooks.slack.com/services/YOUR/WEBHOOK/URL

# Upload a file
curl -X POST \
     -F "file=@/var/log/app.log" \
     -F "description=Application log" \
     https://api.example.com/upload

# Follow redirects (essential for most real URLs)
curl -L http://github.com
# Without -L, you get a 301 response body instead of the actual page

# Test with a specific HTTP version
curl --http2 https://example.com
curl --http1.1 https://example.com
```

---

## Command: wget

### SYNTAX

```
wget [OPTIONS] URL
```

### KEY FLAGS

| Flag | Meaning | Example |
|------|---------|---------|
| `-O FILE` | Save as specific filename | `wget -O output.tar.gz url` |
| `-P DIR` | Save to specific directory | `wget -P /tmp url` |
| `-c` | Continue/resume download | `wget -c url` |
| `-q` | Quiet (no output) | `wget -q url` |
| `-b` | Background download | `wget -b url` |
| `-r` | Recursive download | `wget -r url` |
| `-np` | No parent (don't go up) | `wget -r -np url/dir/` |
| `-l N` | Recursion depth limit | `wget -r -l 2 url` |
| `-N` | Timestamping (only newer) | `wget -N url` |
| `--limit-rate=N` | Limit download speed | `wget --limit-rate=500k url` |
| `--tries=N` | Number of retries | `wget --tries=5 url` |
| `--timeout=N` | Timeout in seconds | `wget --timeout=10 url` |
| `--spider` | Don't download, just check | `wget --spider url` |
| `--mirror` | Mirror a website | `wget --mirror url` |
| `-i FILE` | Read URLs from file | `wget -i urls.txt` |
| `--no-check-certificate` | Skip SSL verification | `wget --no-check-certificate url` |

### COMMON USAGE

```bash
# Simple file download
wget https://github.com/user/repo/releases/download/v1.0/app.tar.gz

# Output:
# --2024-01-15 10:30:00--  https://github.com/...
# Resolving github.com... 140.82.121.4
# Connecting to github.com... connected.
# HTTP request sent, awaiting response... 200 OK
# Length: 15234567 (14M) [application/octet-stream]
# Saving to: 'app.tar.gz'
# app.tar.gz    100%[====>]  14.53M  5.21MB/s  in 2.8s
# 2024-01-15 10:30:03 (5.21 MB/s) - 'app.tar.gz' saved [15234567/15234567]
```

```bash
# Download and rename
wget -O go1.21.tar.gz https://golang.org/dl/go1.21.linux-amd64.tar.gz

# Resume interrupted download
wget -c https://example.com/large-file.iso

# Download in background
wget -b https://example.com/large-file.iso
# Output: Continuing in background, pid 12345.
# Output will be written to 'wget-log'.
tail -f wget-log   # Monitor progress
```

```bash
# Download multiple files from a list
cat urls.txt
# https://example.com/file1.tar.gz
# https://example.com/file2.tar.gz
# https://example.com/file3.tar.gz

wget -i urls.txt

# Rate-limited download (be polite to servers)
wget --limit-rate=1m https://example.com/large-file.iso

# Check if URL exists without downloading
wget --spider https://example.com/file.tar.gz
# Spider mode enabled. Check if remote file exists.
# HTTP request sent, awaiting response... 200 OK
# Length: 15234567 (14M) [application/octet-stream]
# Remote file exists.
```

```bash
# Mirror a website for offline viewing
wget --mirror --convert-links --adjust-extension \
     --page-requisites --no-parent \
     https://docs.example.com/guide/

# Download all PDFs from a page
wget -r -l 1 -A "*.pdf" https://example.com/documents/
```

---

## curl vs wget — When to Use Which

| Task | curl | wget |
|------|------|------|
| API requests (REST) | Best choice | Not ideal |
| File download | Good | Best choice |
| Resume downloads | `curl -C -` | `wget -c` |
| Recursive download | No | `wget -r` |
| Mirror website | No | `wget --mirror` |
| Custom headers | Easy (`-H`) | Possible but awkward |
| POST/PUT/DELETE | Easy (`-X`) | Limited |
| Scripting/pipes | Excellent | Limited |
| Auth methods | Many options | Basic only |
| Progress display | Basic | Better |
| Background download | No | `wget -b` |
| Installed by default | Usually yes | Usually yes |

**Rule of Thumb:**
- **curl** for APIs, automation, scripting, and anything beyond simple downloads
- **wget** for downloading files, mirroring, and recursive retrieval

---

## Practical DevOps Scenarios

### Scenario 1: API Health Monitoring Script

```bash
#!/bin/bash
# health-check.sh — Monitor multiple endpoints

ENDPOINTS=(
    "https://api.example.com/health"
    "https://app.example.com/"
    "https://db-admin.example.com/status"
)

for url in "${ENDPOINTS[@]}"; do
    code=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 5 -m 10 "$url")
    latency=$(curl -s -o /dev/null -w "%{time_total}" --connect-timeout 5 -m 10 "$url")

    if [ "$code" = "200" ]; then
        echo "[OK]   $url — ${latency}s"
    else
        echo "[FAIL] $url — HTTP $code — ${latency}s"
        # Send alert here (Slack, email, PagerDuty)
    fi
done
```

### Scenario 2: Download and Verify Software

```bash
# Download with checksum verification
wget https://example.com/app-v2.0.tar.gz
wget https://example.com/app-v2.0.tar.gz.sha256

# Verify integrity
sha256sum -c app-v2.0.tar.gz.sha256
# app-v2.0.tar.gz: OK

# If verification fails — the download is corrupted or tampered with
```

### Scenario 3: CI/CD Webhook Trigger

```bash
# Trigger a Jenkins build
curl -X POST \
     -u "admin:api-token" \
     "https://jenkins.example.com/job/deploy-app/build"

# Trigger a GitHub Actions workflow
curl -X POST \
     -H "Authorization: token ghp_xxxx" \
     -H "Accept: application/vnd.github.v3+json" \
     -d '{"ref": "main"}' \
     "https://api.github.com/repos/owner/repo/actions/workflows/deploy.yml/dispatches"
```

### Scenario 4: Debug a Failing Request

```bash
# Step 1: See the full conversation
curl -v https://failing-api.example.com/endpoint

# Step 2: Check just the status
curl -s -o /dev/null -w "%{http_code}\n" https://failing-api.example.com/endpoint

# Step 3: Check if it's a redirect issue
curl -I https://failing-api.example.com/endpoint
# If 301/302 → add -L flag

# Step 4: Check response time breakdown
curl -s -o /dev/null -w "\
DNS Lookup:   %{time_namelookup}s\n\
TCP Connect:  %{time_connect}s\n\
TLS Handshake: %{time_appconnect}s\n\
First Byte:   %{time_starttransfer}s\n\
Total:        %{time_total}s\n" \
https://failing-api.example.com/endpoint

# This tells you WHERE the delay is:
# Slow DNS? → DNS server issue
# Slow Connect? → Network issue
# Slow TLS? → Certificate/crypto issue
# Slow First Byte? → Backend processing issue
```

### Scenario 5: Test Rate Limiting

```bash
# Rapid-fire requests to test rate limiting
for i in $(seq 1 20); do
    code=$(curl -s -o /dev/null -w "%{http_code}" https://api.example.com/data)
    echo "Request $i: HTTP $code"
done

# Watch for 429 (Too Many Requests) responses
```

---

## The curl Timing Breakdown

```mermaid
graph LR
    A["DNS Lookup<br/>time_namelookup"] --> B["TCP Connect<br/>time_connect"]
    B --> C["TLS Handshake<br/>time_appconnect"]
    C --> D["Request Sent<br/>time_pretransfer"]
    D --> E["First Byte<br/>time_starttransfer<br/>(TTFB)"]
    E --> F["Download<br/>time_total"]

    style A fill:#4CAF50,stroke:#333,color:#fff
    style B fill:#2196F3,stroke:#333,color:#fff
    style C fill:#FF9800,stroke:#333,color:#fff
    style D fill:#9C27B0,stroke:#333,color:#fff
    style E fill:#f44336,stroke:#333,color:#fff
    style F fill:#607D8B,stroke:#333,color:#fff
```

---

## Key Takeaways

1. **curl is your Swiss Army knife** for HTTP — learn it deeply. You'll use it for API calls, health checks, debugging, webhooks, and automation.

2. **wget is your download specialist** — simple, reliable, with resume and recursion built in. Use it for file downloads and mirroring.

3. **Memorize key status codes**: 200 (OK), 301 (redirect), 401 (auth needed), 403 (forbidden), 404 (not found), 500 (server error), 502 (bad gateway), 503 (unavailable), 504 (timeout).

4. **`curl -s -o /dev/null -w "%{http_code}"`** is the pattern for health check scripts. Memorize it.

5. **Always use `-L`** when fetching web pages — most URLs redirect at least once.

6. **The `-v` flag is your debugger** — it shows the complete HTTP conversation including headers, TLS info, and timing.

7. **curl timing breakdown** tells you exactly where latency lives: DNS, connect, TLS, or backend processing.

8. **`-H "Content-Type: application/json" -d '{...}'`** is the pattern for API POST requests. You'll type it hundreds of times.

9. **wget -c** for resuming downloads and **wget -b** for background downloads save you from restarting large downloads.

10. **Never hardcode credentials** in curl commands saved in scripts — use environment variables or config files instead.
