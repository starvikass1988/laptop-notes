# Lesson 34: Nginx Reverse Proxy

## Topic
Configuring Nginx as a reverse proxy using proxy_pass, upstream blocks, header forwarding, WebSocket proxying, and load balancing across multiple backend servers.

---

## WHY THIS MATTERS

In production, your application does not face the internet directly. Node.js, Python, Go, Ruby, or Java applications run on internal ports (3000, 8080, 5000), and Nginx sits in front of them as a reverse proxy. This architecture is not optional for serious deployments. It provides:

- **Security**: Your application is not directly exposed to the internet
- **SSL termination**: Nginx handles HTTPS, your app does not need to
- **Load balancing**: Distribute traffic across multiple application instances
- **Static file serving**: Nginx serves static assets far more efficiently than your app
- **Caching and compression**: Reduce load on your backend
- **WebSocket support**: Nginx can proxy WebSocket connections seamlessly

Every major production deployment uses this pattern. Understanding how to configure it is a core DevOps skill.

---

## Story: The Hotel Reception Desk

Imagine you walk into a large luxury hotel, like the Taj Mahal Palace in Mumbai. You do not walk directly to the kitchen to order food, or wander into the laundry room to get your clothes cleaned, or knock on the manager's office door to complain about your room.

Instead, you go to the **reception desk**. The receptionist is the single point of contact for all guests:

- "I need dinner" - The receptionist calls the restaurant and makes a reservation for you
- "I need my laundry done" - The receptionist sends a message to housekeeping
- "I need a taxi" - The receptionist calls the concierge
- "I need to see the manager" - The receptionist checks if the manager is available

The guests never see the kitchen, the laundry room, or the back offices. They do not need to know how many chefs are working, or that the laundry is actually outsourced to a facility across town. The receptionist handles all the routing, and if one chef is busy, the receptionist directs the order to another one.

**Nginx is the reception desk. Your backend applications are the hotel departments.**

The guests (clients) only interact with the receptionist (Nginx). The receptionist (Nginx) forwards their requests to the right department (backend server) and returns the response. If one department is overloaded, the receptionist can route to another (load balancing). If a department is closed for maintenance, the receptionist can inform the guest gracefully (error handling).

---

## Reverse Proxy Flow

```mermaid
graph LR
    A[Client<br/>Browser] -->|HTTPS request| B[Nginx<br/>Reverse Proxy<br/>:443]
    B -->|proxy_pass| C[Node.js App<br/>:3000]
    B -->|proxy_pass| D[Python API<br/>:8000]
    B -->|proxy_pass| E[Go Service<br/>:8080]

    C -->|Response| B
    D -->|Response| B
    E -->|Response| B
    B -->|HTTPS response| A

    style A fill:#3498db,stroke:#2980b9,color:#fff
    style B fill:#e67e22,stroke:#d35400,color:#fff
    style C fill:#2ecc71,stroke:#27ae60,color:#fff
    style D fill:#9b59b6,stroke:#8e44ad,color:#fff
    style E fill:#1abc9c,stroke:#16a085,color:#fff
```

---

## Basic Reverse Proxy

### The Simplest Configuration

```nginx
server {
    listen 80;
    server_name app.example.com;

    location / {
        proxy_pass http://localhost:3000;
    }
}
```

This tells Nginx: "Any request to app.example.com should be forwarded to the application running on port 3000."

### SYNTAX

```
proxy_pass <protocol>://<address>:<port>[/path];
```

### Trailing Slash Matters

```nginx
# No trailing slash - passes the full URI
location /api/ {
    proxy_pass http://localhost:3000;
    # Request to /api/users -> backend receives /api/users
}

# Trailing slash - strips the location prefix
location /api/ {
    proxy_pass http://localhost:3000/;
    # Request to /api/users -> backend receives /users
}
```

This is a common source of bugs. Pay attention to the trailing slash.

---

## Production Reverse Proxy Configuration

### Complete Configuration with Headers

```nginx
server {
    listen 80;
    server_name app.example.com;

    # ─── Proxy Settings ─────────────────────────────────────────────────────
    location / {
        proxy_pass http://localhost:3000;

        # ─── Forward Real Client Information ─────────────────────────────────
        proxy_set_header Host              $host;
        proxy_set_header X-Real-IP         $remote_addr;
        proxy_set_header X-Forwarded-For   $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Forwarded-Host  $host;
        proxy_set_header X-Forwarded-Port  $server_port;

        # ─── Timeouts ───────────────────────────────────────────────────────
        proxy_connect_timeout 60s;
        proxy_send_timeout    60s;
        proxy_read_timeout    60s;

        # ─── Buffering ──────────────────────────────────────────────────────
        proxy_buffering on;
        proxy_buffer_size 4k;
        proxy_buffers 8 4k;

        # ─── Error Handling ──────────────────────────────────────────────────
        proxy_intercept_errors on;
        error_page 502 503 504 /50x.html;
    }

    # ─── Serve Static Assets Directly ────────────────────────────────────────
    location /static/ {
        alias /var/www/app/static/;
        expires 30d;
        add_header Cache-Control "public, immutable";
        access_log off;
    }

    # ─── Error Pages ─────────────────────────────────────────────────────────
    location = /50x.html {
        root /var/www/html;
        internal;
    }
}
```

### Proxy Headers Explained

| Header | Value | Purpose |
|--------|-------|---------|
| `Host` | `$host` | Preserves the original Host header from the client |
| `X-Real-IP` | `$remote_addr` | Passes the real client IP to the backend |
| `X-Forwarded-For` | `$proxy_add_x_forwarded_for` | Chain of all proxy IPs the request passed through |
| `X-Forwarded-Proto` | `$scheme` | Whether the original request was HTTP or HTTPS |
| `X-Forwarded-Host` | `$host` | The original hostname requested |
| `X-Forwarded-Port` | `$server_port` | The original port requested |

### Why Headers Matter

Without these headers, your backend application sees all requests as coming from `127.0.0.1` (the Nginx server itself). It has no way to know:

- The real client IP (needed for rate limiting, logging, geolocation)
- Whether the request was HTTPS (needed for secure cookie flags)
- The original hostname (needed for generating URLs)

---

## Upstream Blocks

An upstream block defines a group of backend servers. This is essential for load balancing and failover.

### SYNTAX

```nginx
upstream <name> {
    [load_balancing_method];
    server <address>:<port> [parameters];
    server <address>:<port> [parameters];
}
```

### Basic Upstream Configuration

```nginx
# Define the backend server group
upstream nodejs_backend {
    server 127.0.0.1:3000;
    server 127.0.0.1:3001;
    server 127.0.0.1:3002;
}

server {
    listen 80;
    server_name app.example.com;

    location / {
        proxy_pass http://nodejs_backend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    }
}
```

### Server Parameters

| Parameter | Description | Example |
|-----------|-------------|---------|
| `weight=N` | Relative weight for load balancing | `server 127.0.0.1:3000 weight=3;` |
| `max_fails=N` | Failures before marking unavailable | `server 127.0.0.1:3000 max_fails=3;` |
| `fail_timeout=Ns` | Time to consider server unavailable | `server 127.0.0.1:3000 fail_timeout=30s;` |
| `backup` | Only used when primary servers are down | `server 127.0.0.1:3003 backup;` |
| `down` | Permanently marks server as unavailable | `server 127.0.0.1:3004 down;` |
| `max_conns=N` | Limit concurrent connections | `server 127.0.0.1:3000 max_conns=100;` |

---

## Load Balancing Methods

```mermaid
graph TD
    A[Load Balancing Methods] --> B[Round Robin<br/>Default]
    A --> C[Least Connections<br/>least_conn]
    A --> D[IP Hash<br/>ip_hash]
    A --> E[Random<br/>random]

    B --> B1["Request 1 -> Server A<br/>Request 2 -> Server B<br/>Request 3 -> Server C<br/>Request 4 -> Server A"]

    C --> C1["New request goes to<br/>server with fewest<br/>active connections"]

    D --> D1["Same client IP<br/>always goes to<br/>same server"]

    E --> E1["Random server<br/>selection with<br/>optional weighting"]

    style A fill:#3498db,stroke:#2980b9,color:#fff
    style B fill:#2ecc71,stroke:#27ae60,color:#fff
    style C fill:#e67e22,stroke:#d35400,color:#fff
    style D fill:#9b59b6,stroke:#8e44ad,color:#fff
    style E fill:#1abc9c,stroke:#16a085,color:#fff
```

### Round Robin (Default)

```nginx
upstream backend {
    # Requests distributed evenly in order
    server 127.0.0.1:3000;
    server 127.0.0.1:3001;
    server 127.0.0.1:3002;
}
```

### Weighted Round Robin

```nginx
upstream backend {
    # Server A gets 3x more traffic than B or C
    server 127.0.0.1:3000 weight=3;
    server 127.0.0.1:3001 weight=1;
    server 127.0.0.1:3002 weight=1;
}
```

### Least Connections

```nginx
upstream backend {
    least_conn;
    server 127.0.0.1:3000;
    server 127.0.0.1:3001;
    server 127.0.0.1:3002;
}
```

Best for requests with varying processing times. The server with the fewest active connections gets the next request.

### IP Hash (Session Persistence)

```nginx
upstream backend {
    ip_hash;
    server 127.0.0.1:3000;
    server 127.0.0.1:3001;
    server 127.0.0.1:3002;
}
```

Same client IP always routes to the same backend. Useful for session-based applications without shared session storage.

### With Health Checks and Failover

```nginx
upstream backend {
    least_conn;

    server 127.0.0.1:3000 weight=3 max_fails=3 fail_timeout=30s;
    server 127.0.0.1:3001 weight=2 max_fails=3 fail_timeout=30s;
    server 127.0.0.1:3002 weight=1 max_fails=3 fail_timeout=30s;

    # Backup server - only used when all primary servers are down
    server 127.0.0.1:3003 backup;
}
```

---

## WebSocket Proxying

### Why WebSocket Needs Special Config

WebSocket connections start as HTTP requests and then "upgrade" to a persistent, bidirectional connection. Nginx needs to be told to handle this upgrade.

```mermaid
sequenceDiagram
    participant Client
    participant Nginx
    participant Backend

    Client->>Nginx: HTTP GET /ws (Upgrade: websocket)
    Nginx->>Backend: HTTP GET /ws (Upgrade: websocket)
    Backend-->>Nginx: 101 Switching Protocols
    Nginx-->>Client: 101 Switching Protocols

    Note over Client,Backend: WebSocket Connection Established

    Client->>Nginx: WebSocket frame
    Nginx->>Backend: WebSocket frame
    Backend->>Nginx: WebSocket frame
    Nginx->>Client: WebSocket frame
```

### WebSocket Configuration

```nginx
# Map block to handle the Upgrade header
map $http_upgrade $connection_upgrade {
    default upgrade;
    ''      close;
}

server {
    listen 80;
    server_name app.example.com;

    # ─── Regular HTTP Proxy ──────────────────────────────────────────────────
    location / {
        proxy_pass http://localhost:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    }

    # ─── WebSocket Proxy ────────────────────────────────────────────────────
    location /ws {
        proxy_pass http://localhost:3000;

        # Required for WebSocket
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $connection_upgrade;

        # Standard headers
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;

        # WebSocket connections are long-lived
        proxy_read_timeout 3600s;
        proxy_send_timeout 3600s;
    }

    # ─── Socket.IO (common pattern) ─────────────────────────────────────────
    location /socket.io/ {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $connection_upgrade;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_read_timeout 3600s;
    }
}
```

### Key WebSocket Directives

| Directive | Value | Purpose |
|-----------|-------|---------|
| `proxy_http_version` | `1.1` | Required for WebSocket (HTTP/1.0 does not support Upgrade) |
| `proxy_set_header Upgrade` | `$http_upgrade` | Passes the Upgrade header to the backend |
| `proxy_set_header Connection` | `$connection_upgrade` | Sets Connection header based on the map block |
| `proxy_read_timeout` | `3600s` | Keep the connection alive for long-lived WebSockets |

---

## Multiple Applications on One Server

A common pattern: one server running multiple applications on different paths.

```nginx
upstream frontend {
    server 127.0.0.1:3000;
}

upstream api {
    server 127.0.0.1:4000;
    server 127.0.0.1:4001;
}

upstream admin {
    server 127.0.0.1:5000;
}

server {
    listen 80;
    server_name example.com;

    # Frontend application
    location / {
        proxy_pass http://frontend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    }

    # API endpoints
    location /api/ {
        proxy_pass http://api/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;

        # API-specific timeouts (might need longer for heavy operations)
        proxy_read_timeout 120s;
    }

    # Admin panel
    location /admin/ {
        proxy_pass http://admin/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;

        # Restrict admin access to specific IPs
        allow 10.0.0.0/8;
        allow 192.168.1.0/24;
        deny all;
    }

    # Static assets served directly by Nginx
    location /static/ {
        alias /var/www/static/;
        expires 30d;
        access_log off;
    }
}
```

---

## Proxy Buffering and Performance

### Buffering Configuration

```nginx
location / {
    proxy_pass http://backend;

    # ─── Buffering ───────────────────────────────────────────────────────────
    # When on: Nginx stores the entire response from the backend before
    # sending to the client. Frees up the backend faster.
    proxy_buffering on;

    # Size of the buffer for the first part of the response (headers)
    proxy_buffer_size 4k;

    # Number and size of buffers for the response body
    proxy_buffers 8 4k;

    # Maximum size the response can be before writing to disk
    proxy_max_temp_file_size 1024m;

    # ─── When to turn buffering OFF ─────────────────────────────────────────
    # For streaming responses, server-sent events, or long-polling:
    # proxy_buffering off;
}
```

### Request Size Limits

```nginx
# Maximum upload size (default is 1MB)
client_max_body_size 100m;

# For file upload endpoints
location /upload/ {
    proxy_pass http://backend;
    client_max_body_size 500m;
    proxy_request_buffering off;  # Stream uploads directly to backend
}
```

---

## Rate Limiting

```nginx
# Define a rate limit zone (in http context)
limit_req_zone $binary_remote_addr zone=api_limit:10m rate=10r/s;
limit_req_zone $binary_remote_addr zone=login_limit:10m rate=1r/s;

server {
    listen 80;
    server_name api.example.com;

    # API with rate limiting
    location /api/ {
        limit_req zone=api_limit burst=20 nodelay;
        proxy_pass http://api_backend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }

    # Login with strict rate limiting
    location /api/login {
        limit_req zone=login_limit burst=5;
        proxy_pass http://api_backend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
```

### Rate Limit Parameters

| Parameter | Description |
|-----------|-------------|
| `zone=name:size` | Zone name and shared memory size |
| `rate=Nr/s` | Requests per second |
| `rate=Nr/m` | Requests per minute |
| `burst=N` | Allow N extra requests in a burst |
| `nodelay` | Process burst requests immediately, do not queue |

---

## Health Check and Failover Example

```nginx
upstream webapp {
    least_conn;

    server 10.0.0.1:3000 max_fails=3 fail_timeout=30s;
    server 10.0.0.2:3000 max_fails=3 fail_timeout=30s;
    server 10.0.0.3:3000 backup;
}

server {
    listen 80;
    server_name app.example.com;

    location / {
        proxy_pass http://webapp;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;

        # If backend returns these errors, try the next server
        proxy_next_upstream error timeout http_502 http_503 http_504;
        proxy_next_upstream_timeout 10s;
        proxy_next_upstream_tries 3;
    }
}
```

---

## Testing Reverse Proxy

### Verify Headers Are Forwarded

In your backend application (Node.js example):

```javascript
app.get('/debug', (req, res) => {
    res.json({
        'x-real-ip': req.headers['x-real-ip'],
        'x-forwarded-for': req.headers['x-forwarded-for'],
        'x-forwarded-proto': req.headers['x-forwarded-proto'],
        'host': req.headers['host'],
    });
});
```

```bash
# Test with curl
curl -v http://app.example.com/debug
```

### Test Load Balancing

```bash
# Run multiple requests and check which backend responds
for i in $(seq 1 10); do
    curl -s http://app.example.com/health | jq .server
done
```

---

## Debugging Proxy Issues

### Common Problems and Solutions

| Problem | Symptom | Fix |
|---------|---------|-----|
| 502 Bad Gateway | Backend not running | Start the backend application |
| 504 Gateway Timeout | Backend too slow | Increase `proxy_read_timeout` |
| Wrong IP in logs | Backend sees 127.0.0.1 | Add `X-Real-IP` and `X-Forwarded-For` headers |
| WebSocket disconnects | Connection drops after 60s | Increase `proxy_read_timeout` for WS |
| CORS errors | Cross-origin blocked | Add CORS headers in Nginx or backend |
| Large uploads fail | 413 Request Entity Too Large | Increase `client_max_body_size` |
| Mixed content warnings | HTTPS site loads HTTP resources | Set `X-Forwarded-Proto` header |

### Useful Debug Commands

```bash
# Test Nginx configuration
sudo nginx -t

# Watch Nginx error log
sudo tail -f /var/log/nginx/error.log

# Check if backend is reachable
curl -v http://localhost:3000

# Check upstream connections
ss -tlnp | grep -E '3000|80|443'

# Full request/response headers
curl -vvv http://app.example.com 2>&1
```

---

## Complete Production Example

```nginx
# /etc/nginx/sites-available/production-app

# Rate limiting zones
limit_req_zone $binary_remote_addr zone=general:10m rate=30r/s;
limit_req_zone $binary_remote_addr zone=api:10m rate=10r/s;

# Backend upstream
upstream app_backend {
    least_conn;
    server 127.0.0.1:3000 weight=3 max_fails=3 fail_timeout=30s;
    server 127.0.0.1:3001 weight=2 max_fails=3 fail_timeout=30s;
    server 127.0.0.1:3002 backup;
}

# WebSocket map
map $http_upgrade $connection_upgrade {
    default upgrade;
    ''      close;
}

server {
    listen 80;
    server_name app.example.com;

    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;

    # Request size
    client_max_body_size 50m;

    # Logs
    access_log /var/log/nginx/app.access.log;
    error_log /var/log/nginx/app.error.log;

    # Static files
    location /static/ {
        alias /var/www/app/static/;
        expires 1y;
        add_header Cache-Control "public, immutable";
        access_log off;
    }

    # WebSocket endpoint
    location /ws {
        limit_req zone=general burst=10 nodelay;
        proxy_pass http://app_backend;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $connection_upgrade;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_read_timeout 3600s;
    }

    # API endpoints
    location /api/ {
        limit_req zone=api burst=20 nodelay;
        proxy_pass http://app_backend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 120s;
        proxy_next_upstream error timeout http_502 http_503;
    }

    # All other requests
    location / {
        limit_req zone=general burst=30 nodelay;
        proxy_pass http://app_backend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Error pages
    error_page 502 503 504 /maintenance.html;
    location = /maintenance.html {
        root /var/www/html;
        internal;
    }
}
```

---

## Key Takeaways

1. **A reverse proxy sits between clients and your application**. Clients talk to Nginx, Nginx talks to your backend. Your backend is never directly exposed to the internet.

2. **proxy_pass is the core directive**. It tells Nginx where to forward the request. Pay attention to trailing slashes -- they change the URI that the backend receives.

3. **Always forward proxy headers** (Host, X-Real-IP, X-Forwarded-For, X-Forwarded-Proto). Without them, your backend cannot determine the real client IP or whether the original request was HTTPS.

4. **Upstream blocks enable load balancing**. Round-robin, least_conn, and ip_hash are the three most common strategies. Choose based on your application's needs.

5. **WebSocket proxying requires specific directives**: `proxy_http_version 1.1`, `Upgrade` and `Connection` headers, and increased `proxy_read_timeout`.

6. **Serve static files directly through Nginx**, not through your backend. Nginx is far more efficient at file serving.

7. **Rate limiting protects your backend** from abuse. Define zones and apply them to specific locations. Always use `burst` and `nodelay` for smooth traffic handling.

8. **max_fails and fail_timeout** provide automatic failover. If a backend fails three times in 30 seconds, Nginx stops sending traffic to it.

9. **proxy_next_upstream** tells Nginx to try the next server when errors occur. This makes your application resilient to individual server failures.

10. **Test with curl -v** to see the full request/response cycle. Check headers, status codes, and response times. This is your primary debugging tool for proxy issues.
