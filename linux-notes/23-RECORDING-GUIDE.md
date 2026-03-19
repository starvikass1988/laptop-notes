# Recording Guide: Lesson 23 — curl, wget, and HTTP from the CLI

## Total Estimated Time: 50-60 minutes

---

## Segment 1: Introduction and the Telephone Operator Story (5-6 minutes)

### What to Show
- A clean terminal on your VPS
- Optionally a slide or whiteboard with the telephone operator metaphor

### What to Explain
- Open with: "APIs run the modern internet. Every deployment, every health check, every webhook — it's all HTTP."
- Walk through the telephone operator story: curl as the operator connecting your calls
- Different request types as different instructions to the operator
- Introduce status codes as the operator's responses
- Preview: we'll master curl for APIs, wget for downloads, and HTTP codes for debugging

---

## Segment 2: HTTP Status Codes — The Language of the Web (5-7 minutes)

### What to Show
- The status code reference table from the lesson
- Live demos:
  - `curl -I https://google.com` (shows 301)
  - `curl -I -L https://google.com` (follows redirect to 200)
  - `curl -I https://google.com/nonexistent-page` (shows 404)
  - `curl -s -o /dev/null -w "%{http_code}" https://google.com` (just the code)

### What to Explain
- 2xx = success, 3xx = redirect, 4xx = your fault, 5xx = server's fault
- Walk through the must-memorize codes: 200, 301, 302, 400, 401, 403, 404, 500, 502, 503, 504
- The DevOps quick decoder: 502 = backend down, 503 = overloaded, 504 = backend slow
- These codes appear in logs, monitoring dashboards, and incident reports

### Key Points to Hit
- Status codes are the first thing you check during an incident
- 502/503/504 are the most common production incident codes

---

## Segment 3: curl GET Requests (8-10 minutes)

### What to Show
- `curl https://api.github.com` — basic GET
- `curl -i https://api.github.com` — with response headers
- `curl -v https://api.github.com` — verbose (explain EVERY line)
- `curl -s https://api.github.com | python3 -m json.tool` — pretty JSON
- `curl -H "Accept: application/json" https://api.github.com`
- `curl -s -o /dev/null -w "%{http_code}" https://google.com` — status only

### What to Explain
- Walk through GET as the default method — just fetching data
- The `-i` flag shows response headers — content-type, rate limits, caching
- The `-v` flag is your debugger — shows the FULL conversation both directions
- The `-s` flag for scripting — removes the progress bar
- Custom headers with `-H` — Accept, User-Agent, etc.
- The status-code-only pattern for health checks

### Key Points to Hit
- `-v` is the single most useful debugging flag
- `-s -o /dev/null -w "%{http_code}"` is the health check pattern
- JSON pretty-printing with python3 -m json.tool

---

## Segment 4: curl POST, PUT, DELETE (8-10 minutes)

### What to Show
- POST with JSON:
  ```
  curl -X POST -H "Content-Type: application/json" -d '{"test": true}' https://httpbin.org/post
  ```
- POST with form data:
  ```
  curl -X POST -d "key=value&name=test" https://httpbin.org/post
  ```
- POST with data from file:
  ```
  echo '{"name":"server01"}' > /tmp/payload.json
  curl -X POST -H "Content-Type: application/json" -d @/tmp/payload.json https://httpbin.org/post
  ```
- PUT request: `curl -X PUT -d '{"status":"updated"}' https://httpbin.org/put`
- DELETE request: `curl -X DELETE https://httpbin.org/delete`

### What to Explain
- `-X` sets the method, `-d` sends the body
- Content-Type header is critical — the server needs to know the format
- `@filename` reads data from a file (useful for large payloads)
- Form data vs JSON — when to use which
- PUT replaces, PATCH updates partially, DELETE removes
- httpbin.org echoes back what you send — great for testing

### Key Points to Hit
- Always set Content-Type for POST/PUT requests
- Use `@file` for complex payloads instead of inline JSON
- httpbin.org is your testing playground

---

## Segment 5: Authentication with curl (5-6 minutes)

### What to Show
- Basic auth: `curl -u user:pass https://httpbin.org/basic-auth/user/pass`
- Bearer token: `curl -H "Authorization: Bearer token123" https://httpbin.org/bearer`
- API key in header: `curl -H "X-API-Key: mykey" https://httpbin.org/headers`
- Show what happens without auth (401 response)

### What to Explain
- Basic auth (-u) base64 encodes credentials — not secure without HTTPS
- Bearer tokens are the modern standard (JWT, OAuth)
- API keys in headers vs query parameters — header is more secure
- Never hardcode tokens in scripts — use environment variables
- Show: `curl -H "Authorization: Bearer $API_TOKEN" url`

### Key Points to Hit
- Always use HTTPS when sending credentials
- Environment variables for tokens in scripts
- 401 = no auth, 403 = auth present but insufficient permissions

---

## Segment 6: Advanced curl — Timing and Debugging (6-8 minutes)

### What to Show
- The timing breakdown command:
  ```
  curl -s -o /dev/null -w "DNS: %{time_namelookup}s\nConnect: %{time_connect}s\nTLS: %{time_appconnect}s\nTTFB: %{time_starttransfer}s\nTotal: %{time_total}s\n" https://google.com
  ```
- Show the Mermaid diagram of the timing stages
- File download with curl: `curl -O url`, `curl -C - -O url`
- Following redirects: `curl -L http://github.com`

### What to Explain
- Each timing stage tells you where the problem is
- DNS slow? → DNS server issue
- Connect slow? → Network issue
- TLS slow? → Certificate/handshake issue
- TTFB slow? → Backend processing issue
- Total slow? → Large response or slow transfer
- This is how you diagnose "the API is slow" complaints

### Key Points to Hit
- Timing breakdown is invaluable for performance debugging
- TTFB (Time To First Byte) is the key metric for backend performance
- This is what senior engineers use during incidents

---

## Segment 7: wget — The Download Specialist (6-8 minutes)

### What to Show
- Simple download: `wget https://example.com/robots.txt`
- Save with custom name: `wget -O custom.txt https://example.com/robots.txt`
- Resume download: `wget -c url` (demo by interrupting a download with Ctrl+C then resuming)
- Background download: `wget -b url` then `tail -f wget-log`
- Spider mode: `wget --spider url`
- Rate limiting: `wget --limit-rate=100k url`
- Download from list: create a urls.txt and `wget -i urls.txt`

### What to Explain
- wget saves to a file by default (curl prints to stdout by default)
- Resume capability is wget's killer feature for large files
- Background mode for long downloads
- Spider mode to check if a URL exists without downloading
- Rate limiting to be polite to servers

### Key Points to Hit
- wget for downloads, curl for everything else
- Resume with -c is essential for large files over unreliable connections
- Spider mode for link checking in scripts

---

## Segment 8: curl vs wget and Practical Scenarios (5-7 minutes)

### What to Show
- Side-by-side comparison table
- Live demo of the health check script from the lesson
- Demo of the webhook scenario (use httpbin.org as the target)
- Debug a failing request step by step using -v

### What to Explain
- When to reach for curl vs wget — the decision tree
- Walk through the health check script line by line
- Show a realistic webhook call (Slack/Discord format)
- Demonstrate the debugging workflow: check status, check headers, check timing, check verbose

### Key Points to Hit
- curl for APIs and scripting, wget for file downloads
- Health check pattern is used in monitoring, CI/CD, and alerting
- Debugging workflow: status code → headers → timing → verbose

---

## Segment 9: Wrap-Up and Preview (2-3 minutes)

### What to Show
- Quick recap slide or terminal summary

### What to Explain
- Recap the three most important patterns:
  1. `curl -s -o /dev/null -w "%{http_code}" url` — health check
  2. `curl -X POST -H "Content-Type: application/json" -d '{...}' url` — API call
  3. `wget -c url` — reliable download
- Status codes: 2xx good, 4xx your fault, 5xx server's fault
- Preview: next lesson is SSH deep dive

---

## Technical Requirements
- VPS with curl and wget installed (usually pre-installed)
- Internet access for API calls
- httpbin.org should be accessible (used for POST/auth demos)
- A GitHub personal access token (optional, for authenticated API demo)

## Common Mistakes to Avoid During Recording
- Forgetting to explain what `-s -o /dev/null` does (students get confused by this pattern)
- Moving too fast through -v output — walk through each line
- Not emphasizing Content-Type header for POST requests
- Using real credentials on screen — always use dummy values
