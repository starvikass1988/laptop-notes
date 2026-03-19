# Recording Guide: Lesson 34 - Nginx Reverse Proxy

## Total Estimated Time: 50-60 minutes

---

## Segment 1: Introduction and Story (5 minutes)

### What to Show
- Display the reverse proxy flow diagram (Client -> Nginx -> Backend)
- Show the Hotel Reception Desk story points on screen

### What to Explain
- What a reverse proxy is vs a forward proxy
- Why applications do not face the internet directly in production
- Tell the Hotel Reception Desk story (Taj Mahal Palace analogy)
- Benefits: security, SSL termination, load balancing, static serving

### Talking Points
- "Your Node.js or Python app should never be directly exposed to the internet"
- "Nginx is the receptionist; your app is the kitchen"
- Every major company uses this architecture

---

## Segment 2: Basic proxy_pass (10 minutes)

### What to Show
- Start a simple Node.js/Python app on port 3000
- Configure a basic Nginx reverse proxy
- Show requests flowing through Nginx to the backend
- Demonstrate the trailing slash difference

### What to Explain
- The `proxy_pass` directive and how it forwards requests
- How Nginx receives the request and creates a new request to the backend
- The critical trailing slash behavior (show both with and without)
- Why we proxy to localhost (backend only listens on 127.0.0.1)

### Demo Steps
1. Start a simple backend: `node -e "require('http').createServer((req,res)=>{res.end('Hello from port 3000, path: '+req.url)}).listen(3000)"`
2. Create minimal Nginx proxy config
3. `sudo nginx -t && sudo systemctl reload nginx`
4. `curl http://localhost` - show response from backend through Nginx
5. Show with trailing slash: `proxy_pass http://localhost:3000/` vs without
6. Hit `/api/users` and show the URL the backend receives in each case

---

## Segment 3: Proxy Headers (10 minutes)

### What to Show
- Show what the backend sees WITHOUT proxy headers (127.0.0.1)
- Add all standard proxy headers
- Show what the backend sees WITH proxy headers (real client IP)

### What to Explain
- Why the backend sees 127.0.0.1 as the client IP without headers
- Each header and its purpose:
  - Host: preserves the original domain
  - X-Real-IP: the actual client IP
  - X-Forwarded-For: the chain of proxies
  - X-Forwarded-Proto: HTTP vs HTTPS
- Why these headers matter for logging, rate limiting, and security

### Demo Steps
1. Create a backend endpoint that dumps all request headers
2. Request without proxy headers - show backend sees 127.0.0.1
3. Add proxy_set_header directives one by one
4. Request again - show backend now sees real client info
5. Show the difference in backend application logs

---

## Segment 4: Upstream and Load Balancing (12 minutes)

### What to Show
- Start 3 instances of a backend app on different ports
- Configure an upstream block
- Show requests being distributed across backends
- Demonstrate different load balancing methods
- Show failover when one backend goes down

### What to Explain
- What upstream blocks are and how they define backend groups
- Round robin (default): each request goes to the next server
- Least connections: goes to the server with fewest active connections
- IP hash: same client always goes to the same server
- Weighted distribution: give more traffic to more powerful servers
- max_fails and fail_timeout for automatic failover
- The backup directive for emergency servers

### Demo Steps
1. Start 3 backend instances, each returning its port number:
   - Port 3000, 3001, 3002
2. Configure upstream block with all three
3. Make 10 requests, show round-robin distribution
4. Change to `least_conn`, make 10 requests
5. Change to `ip_hash`, make 10 requests (same server each time)
6. Add `weight=3` to one server, show uneven distribution
7. Kill one backend, show Nginx automatically routes to remaining ones
8. Start it back up, show it re-enters the pool

---

## Segment 5: WebSocket Proxying (8 minutes)

### What to Show
- Display the WebSocket handshake sequence diagram
- Configure WebSocket proxying
- Show a WebSocket connection working through Nginx

### What to Explain
- How WebSocket differs from HTTP (persistent, bidirectional)
- The HTTP Upgrade mechanism
- Why `proxy_http_version 1.1` is required (HTTP/1.0 cannot upgrade)
- The `map` block for handling Upgrade and Connection headers
- Why `proxy_read_timeout` must be increased for WebSocket
- The Socket.IO pattern (many apps use this library)

### Demo Steps
1. Show a simple WebSocket server (Node.js ws library or Python)
2. Configure the `map` block and WebSocket location
3. Connect with a WebSocket client through Nginx
4. Send messages back and forth
5. Show the connection stays alive
6. Show what happens without the Upgrade headers (it fails)

---

## Segment 6: Multiple Applications and Rate Limiting (8 minutes)

### What to Show
- Configure multiple upstream blocks for different apps
- Route different paths to different backends
- Add rate limiting zones
- Demonstrate rate limiting in action

### What to Explain
- How to route /api/ to one backend and / to another
- Why static files should be served directly by Nginx
- Rate limiting zones: definition and application
- The burst parameter and nodelay
- Why login endpoints need stricter rate limits than general API

### Demo Steps
1. Configure three location blocks: /, /api/, /static/
2. Show each routing to the correct backend or directory
3. Add rate limiting to /api/
4. Use `ab` (Apache Bench) or a loop to hit the API rapidly
5. Show some requests getting 429 Too Many Requests
6. Show the Nginx error log with rate limit messages

---

## Segment 7: Debugging and Production Config (5 minutes)

### What to Show
- Common error scenarios: 502, 504, 413
- Display the troubleshooting table
- Show the complete production configuration briefly

### What to Explain
- 502 Bad Gateway: backend is not running
- 504 Gateway Timeout: backend is too slow
- 413 Request Entity Too Large: increase client_max_body_size
- How to use `curl -v` for debugging
- Walk through the production config highlighting key decisions

### Demo Steps
1. Stop the backend, show 502 error
2. Start it back, make a slow request, show 504 (adjust timeout)
3. Try a large upload, show 413 (fix with client_max_body_size)
4. Quick walk through the complete production config file

---

## Segment 8: Wrap-Up (2 minutes)

### What to Show
- Summary of key directives on screen
- Recap the architecture diagram

### What to Explain
- Reverse proxy is the standard production architecture
- Always forward headers, always set timeouts, always serve static files directly
- Next lesson: hands-on lab deploying a static site with Nginx

---

## Technical Setup Notes

- Have Node.js installed for quick backend demos
- Prepare three terminal windows: one for Nginx config, one for backend(s), one for curl testing
- Pre-write backend scripts to avoid wasting recording time
- Install `wscat` for WebSocket testing: `npm install -g wscat`
- Have Apache Bench (`ab`) installed for rate limiting demo
- Keep backend scripts simple - they only need to return the port number and request headers

## Common Recording Mistakes to Avoid

- Do not forget the trailing slash distinction - demo it explicitly
- Always `nginx -t` before reloading
- When demonstrating load balancing, make enough requests to show the pattern clearly
- Remember to restart Nginx after configuration changes (reload, not restart for zero downtime)
- When killing a backend for failover demo, give Nginx a moment to detect the failure
