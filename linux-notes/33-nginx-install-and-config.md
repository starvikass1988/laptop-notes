# Lesson 33: Nginx Installation and Configuration

## Topic
Installing Nginx, understanding nginx.conf structure, configuring server blocks (virtual hosts), serving static files, and setting up custom error pages.

---

## WHY THIS MATTERS

Nearly every web application you deploy will sit behind Nginx. Whether you are serving a React app, a Node.js API, a Python Django site, or a simple HTML page, Nginx is the industry standard for serving web content, handling SSL, and routing traffic.

Understanding Nginx is not optional for DevOps. It is the gateway between the internet and your application. Misconfigure it, and your site is down. Configure it well, and it handles thousands of concurrent connections with minimal resource usage.

This lesson teaches you Nginx from installation to production-ready configuration.

---

## Story: Traffic Police at a Busy Intersection

Picture the busiest intersection in Mumbai during rush hour. Thousands of vehicles are trying to get to different destinations. Without a traffic police officer, it would be complete chaos: collisions, gridlock, nobody moving.

Now place a skilled traffic officer at the center. They see a bus heading to Andheri - they direct it to the left lane. An auto-rickshaw going to Bandra - right lane. A delivery truck for the market - straight ahead. An unauthorized vehicle trying to enter a restricted zone - blocked and turned away.

Nginx is that traffic officer for your server:

- **Requests come in** from the internet (vehicles arriving at the intersection)
- **Server blocks** determine which website handles the request (which lane/route)
- **Location blocks** route the request to the right files or backend (final destination)
- **Error pages** handle wrong turns gracefully (redirect lost drivers)

The officer does not drive the vehicles. They do not deliver the packages. They simply ensure every request reaches its correct destination as efficiently as possible.

---

## Nginx Request Routing

```mermaid
graph TD
    A[Client Request<br/>example.com/about] --> B[Nginx Receives Request]
    B --> C{Which Server Block?<br/>Match server_name}
    C -->|example.com| D[Server Block 1]
    C -->|api.example.com| E[Server Block 2]
    C -->|No match| F[Default Server Block]

    D --> G{Which Location?}
    G -->|/| H[Serve index.html]
    G -->|/about| I[Serve about.html]
    G -->|/images/| J[Serve static files]
    G -->|/api/| K[Proxy to backend]

    E --> L[Proxy all to<br/>Node.js app]
    F --> M[Return 444<br/>or default page]

    H --> N[Response to Client]
    I --> N
    J --> N
    K --> N
    L --> N
    M --> N

    style A fill:#3498db,stroke:#2980b9,color:#fff
    style B fill:#e67e22,stroke:#d35400,color:#fff
    style N fill:#2ecc71,stroke:#27ae60,color:#fff
    style M fill:#e74c3c,stroke:#c0392b,color:#fff
```

---

## Installing Nginx

### On Ubuntu/Debian

```bash
# Update package list
sudo apt update

# Install Nginx
sudo apt install nginx -y

# Start and enable Nginx
sudo systemctl start nginx
sudo systemctl enable nginx

# Verify it is running
sudo systemctl status nginx

# Check the version
nginx -v
```

### Verify Installation

```bash
# Test in browser or with curl
curl http://localhost

# You should see the Nginx welcome page
```

#### OUTPUT (nginx -v)

```
nginx version: nginx/1.24.0 (Ubuntu)
```

#### OUTPUT (systemctl status nginx)

```
● nginx.service - A high performance web server and a reverse proxy server
     Loaded: loaded (/lib/systemd/system/nginx.service; enabled; preset: enabled)
     Active: active (running) since Wed 2026-03-19 10:00:00 UTC; 5s ago
       Docs: man:nginx(8)
    Process: 1234 ExecStartPre=/usr/sbin/nginx -t -q -g daemon on; (code=exited, status=0/SUCCESS)
    Process: 1235 ExecStart=/usr/sbin/nginx -g daemon on; (code=exited, status=0/SUCCESS)
   Main PID: 1236 (nginx)
      Tasks: 3 (limit: 2345)
     Memory: 5.2M
        CPU: 35ms
     CGroup: /system.slice/nginx.service
             ├─1236 "nginx: master process /usr/sbin/nginx -g daemon on;"
             ├─1237 "nginx: worker process"
             └─1238 "nginx: worker process"
```

---

## Nginx File Structure

```mermaid
graph TD
    A["/etc/nginx/"] --> B["nginx.conf<br/>(main config)"]
    A --> C["sites-available/<br/>(all site configs)"]
    A --> D["sites-enabled/<br/>(active site configs)"]
    A --> E["conf.d/<br/>(additional configs)"]
    A --> F["snippets/<br/>(reusable fragments)"]
    A --> G["mime.types<br/>(file type mappings)"]

    C --> C1["default"]
    C --> C2["example.com"]
    C --> C3["api.example.com"]

    D --> D1["default -> ../sites-available/default"]
    D --> D2["example.com -> ../sites-available/example.com"]

    H["/var/log/nginx/"] --> H1["access.log"]
    H --> H2["error.log"]

    I["/var/www/"] --> I1["html/<br/>(default web root)"]
    I --> I2["example.com/<br/>(site files)"]

    style A fill:#3498db,stroke:#2980b9,color:#fff
    style B fill:#e74c3c,stroke:#c0392b,color:#fff
    style C fill:#2ecc71,stroke:#27ae60,color:#fff
    style D fill:#2ecc71,stroke:#27ae60,color:#fff
    style H fill:#f39c12,stroke:#e67e22,color:#fff
    style I fill:#9b59b6,stroke:#8e44ad,color:#fff
```

### Key Directories

| Path | Purpose |
|------|---------|
| `/etc/nginx/nginx.conf` | Main configuration file |
| `/etc/nginx/sites-available/` | All virtual host configurations |
| `/etc/nginx/sites-enabled/` | Symlinks to active sites |
| `/etc/nginx/conf.d/` | Additional configuration files |
| `/etc/nginx/snippets/` | Reusable configuration snippets |
| `/var/www/html/` | Default document root |
| `/var/log/nginx/access.log` | Request log |
| `/var/log/nginx/error.log` | Error log |

---

## Understanding nginx.conf

### The Main Configuration File

```bash
sudo nano /etc/nginx/nginx.conf
```

```nginx
# ─── Main Context ────────────────────────────────────────────────────────────
# Global settings that affect the entire Nginx process

user www-data;                          # User that worker processes run as
worker_processes auto;                  # Number of worker processes (auto = one per CPU core)
pid /run/nginx.pid;                     # File storing the master process ID
error_log /var/log/nginx/error.log;     # Global error log

# Maximum number of open files per worker
worker_rlimit_nofile 65535;

# ─── Events Context ─────────────────────────────────────────────────────────
# Connection processing settings

events {
    worker_connections 1024;            # Max simultaneous connections per worker
    multi_accept on;                    # Accept multiple connections at once
    use epoll;                          # Use epoll event model (Linux)
}

# ─── HTTP Context ────────────────────────────────────────────────────────────
# All HTTP/HTTPS settings

http {
    # ─── Basic Settings ──────────────────────────────────────────────────────
    sendfile on;                        # Efficient file transfer
    tcp_nopush on;                      # Optimize TCP packet sending
    tcp_nodelay on;                     # Disable Nagle's algorithm
    keepalive_timeout 65;               # How long to keep connections alive
    types_hash_max_size 2048;           # Hash table size for MIME types
    server_tokens off;                  # Hide Nginx version in headers

    # ─── MIME Types ──────────────────────────────────────────────────────────
    include /etc/nginx/mime.types;
    default_type application/octet-stream;

    # ─── Logging ─────────────────────────────────────────────────────────────
    access_log /var/log/nginx/access.log;
    error_log /var/log/nginx/error.log;

    # ─── Gzip Compression ───────────────────────────────────────────────────
    gzip on;
    gzip_vary on;
    gzip_proxied any;
    gzip_comp_level 6;
    gzip_types text/plain text/css application/json application/javascript
               text/xml application/xml application/xml+rss text/javascript
               image/svg+xml;

    # ─── Include Site Configurations ─────────────────────────────────────────
    include /etc/nginx/conf.d/*.conf;
    include /etc/nginx/sites-enabled/*;
}
```

### Configuration Hierarchy

```
Main Context (nginx.conf)
├── Events Context
│   └── worker_connections, use epoll
├── HTTP Context
│   ├── Server Block 1 (virtual host)
│   │   ├── Location Block /
│   │   ├── Location Block /images
│   │   └── Location Block /api
│   ├── Server Block 2 (virtual host)
│   │   └── Location Block /
│   └── Upstream Block (backend servers)
```

---

## Server Blocks (Virtual Hosts)

A server block lets you host multiple websites on a single server. Each server block responds to a different domain name.

### Creating a Server Block

```bash
# Create the site configuration
sudo nano /etc/nginx/sites-available/example.com
```

```nginx
server {
    # ─── Listen Directive ────────────────────────────────────────────────────
    listen 80;                          # Listen on port 80 (HTTP)
    listen [::]:80;                     # Listen on IPv6 port 80

    # ─── Server Name ─────────────────────────────────────────────────────────
    server_name example.com www.example.com;

    # ─── Document Root ───────────────────────────────────────────────────────
    root /var/www/example.com/html;
    index index.html index.htm;

    # ─── Access and Error Logs ───────────────────────────────────────────────
    access_log /var/log/nginx/example.com.access.log;
    error_log /var/log/nginx/example.com.error.log;

    # ─── Location Blocks ────────────────────────────────────────────────────

    # Root location - serves static files
    location / {
        try_files $uri $uri/ =404;
    }

    # Static assets with caching
    location ~* \.(jpg|jpeg|png|gif|ico|css|js|svg|woff2)$ {
        expires 30d;
        add_header Cache-Control "public, immutable";
    }

    # Deny access to hidden files
    location ~ /\. {
        deny all;
        access_log off;
        log_not_found off;
    }

    # Custom error pages
    error_page 404 /404.html;
    location = /404.html {
        internal;
    }

    error_page 500 502 503 504 /50x.html;
    location = /50x.html {
        internal;
    }
}
```

### Enable the Server Block

```bash
# Create the document root
sudo mkdir -p /var/www/example.com/html

# Set ownership
sudo chown -R www-data:www-data /var/www/example.com

# Set permissions
sudo chmod -R 755 /var/www/example.com

# Create a symlink to enable the site
sudo ln -s /etc/nginx/sites-available/example.com /etc/nginx/sites-enabled/

# Remove the default site (optional)
sudo rm /etc/nginx/sites-enabled/default

# Test configuration
sudo nginx -t

# Reload Nginx
sudo systemctl reload nginx
```

---

## Location Block Matching

Location blocks determine how Nginx handles requests to different URLs. The matching priority is important:

### Location Match Types

```nginx
# 1. Exact match (highest priority)
location = /about {
    # Only matches /about exactly
}

# 2. Preferential prefix match
location ^~ /images/ {
    # Prefix match, stops searching if matched
}

# 3. Regular expression match (case-sensitive)
location ~ \.php$ {
    # Matches URLs ending in .php
}

# 4. Regular expression match (case-insensitive)
location ~* \.(jpg|png|gif)$ {
    # Matches image files regardless of case
}

# 5. Prefix match (lowest priority)
location /docs/ {
    # Matches anything starting with /docs/
}

# 6. Default catch-all
location / {
    # Matches everything (lowest priority)
}
```

### Match Priority Order

| Priority | Modifier | Type | Example |
|----------|----------|------|---------|
| 1 (highest) | `=` | Exact match | `location = /about` |
| 2 | `^~` | Preferential prefix | `location ^~ /static/` |
| 3 | `~` | Regex (case-sensitive) | `location ~ \.php$` |
| 4 | `~*` | Regex (case-insensitive) | `location ~* \.(jpg\|png)$` |
| 5 | none | Prefix | `location /docs/` |
| 6 (lowest) | `/` | Default | `location /` |

---

## Serving Static Files

### Create a Sample Static Site

```bash
# Create directory structure
sudo mkdir -p /var/www/example.com/html/{css,js,images}

# Create index.html
sudo tee /var/www/example.com/html/index.html > /dev/null << 'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>My Site</title>
    <link rel="stylesheet" href="/css/style.css">
</head>
<body>
    <h1>Welcome to My Site</h1>
    <p>Served by Nginx on Linux.</p>
    <img src="/images/logo.png" alt="Logo">
</body>
</html>
EOF

# Create CSS
sudo tee /var/www/example.com/html/css/style.css > /dev/null << 'EOF'
body {
    font-family: system-ui, -apple-system, sans-serif;
    max-width: 800px;
    margin: 50px auto;
    padding: 0 20px;
    color: #333;
}
h1 { color: #2c3e50; }
EOF
```

### Optimized Static File Configuration

```nginx
server {
    listen 80;
    server_name example.com;
    root /var/www/example.com/html;
    index index.html;

    # ─── Gzip for text-based files ──────────────────────────────────────────
    gzip on;
    gzip_types text/plain text/css application/json application/javascript
               text/xml application/xml image/svg+xml;
    gzip_min_length 256;

    # ─── Static assets ──────────────────────────────────────────────────────
    location / {
        try_files $uri $uri/ /index.html;
    }

    # ─── Cache static assets ────────────────────────────────────────────────
    location ~* \.(css|js|jpg|jpeg|png|gif|ico|svg|woff|woff2|ttf|eot)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        access_log off;
    }

    # ─── Security headers ───────────────────────────────────────────────────
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
}
```

---

## Custom Error Pages

### Creating Error Pages

```bash
# Create error pages directory
sudo mkdir -p /var/www/example.com/html/errors

# Create 404 page
sudo tee /var/www/example.com/html/404.html > /dev/null << 'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>404 - Page Not Found</title>
    <style>
        body {
            font-family: system-ui, sans-serif;
            text-align: center;
            padding: 100px 20px;
            background: #f5f5f5;
            color: #333;
        }
        h1 { font-size: 72px; margin: 0; color: #e74c3c; }
        p { font-size: 18px; color: #666; }
        a { color: #3498db; text-decoration: none; }
        a:hover { text-decoration: underline; }
    </style>
</head>
<body>
    <h1>404</h1>
    <p>The page you are looking for does not exist.</p>
    <p><a href="/">Go back home</a></p>
</body>
</html>
EOF

# Create 50x page
sudo tee /var/www/example.com/html/50x.html > /dev/null << 'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Server Error</title>
    <style>
        body {
            font-family: system-ui, sans-serif;
            text-align: center;
            padding: 100px 20px;
            background: #f5f5f5;
            color: #333;
        }
        h1 { font-size: 72px; margin: 0; color: #e67e22; }
        p { font-size: 18px; color: #666; }
    </style>
</head>
<body>
    <h1>500</h1>
    <p>Something went wrong on our end. Please try again later.</p>
</body>
</html>
EOF
```

### Error Page Configuration

```nginx
server {
    # ... other directives ...

    # Custom error pages
    error_page 400 /errors/400.html;
    error_page 403 /errors/403.html;
    error_page 404 /404.html;
    error_page 500 502 503 504 /50x.html;

    # Serve error pages internally (users cannot request them directly)
    location = /404.html {
        internal;
    }

    location = /50x.html {
        internal;
    }

    location /errors/ {
        internal;
    }
}
```

---

## Essential Nginx Commands

### SYNTAX

```
sudo nginx [options]
sudo systemctl <action> nginx
```

### FLAGS / Commands

| Command | Description |
|---------|-------------|
| `nginx -t` | Test configuration for syntax errors |
| `nginx -T` | Test and dump entire configuration |
| `nginx -s reload` | Reload configuration without downtime |
| `nginx -s stop` | Stop Nginx immediately |
| `nginx -s quit` | Graceful shutdown (finish current requests) |
| `nginx -v` | Show version |
| `nginx -V` | Show version, compiler options, and modules |
| `systemctl start nginx` | Start Nginx |
| `systemctl stop nginx` | Stop Nginx |
| `systemctl restart nginx` | Restart Nginx (brief downtime) |
| `systemctl reload nginx` | Reload config (no downtime) |
| `systemctl status nginx` | Check status |
| `systemctl enable nginx` | Start on boot |

### OUTPUT (nginx -t)

```
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful
```

### OUTPUT (nginx -T, partial)

```
# configuration file /etc/nginx/nginx.conf:
user www-data;
worker_processes auto;
pid /run/nginx.pid;
...
# configuration file /etc/nginx/sites-enabled/example.com:
server {
    listen 80;
    server_name example.com;
    ...
}
```

---

## Common Nginx Directives Reference

### Server Context Directives

| Directive | Description | Example |
|-----------|-------------|---------|
| `listen` | Port and options | `listen 80;` `listen 443 ssl;` |
| `server_name` | Domain names | `server_name example.com www.example.com;` |
| `root` | Document root path | `root /var/www/example.com/html;` |
| `index` | Default file names | `index index.html index.htm;` |
| `access_log` | Access log path | `access_log /var/log/nginx/site.access.log;` |
| `error_log` | Error log path | `error_log /var/log/nginx/site.error.log;` |
| `error_page` | Custom error pages | `error_page 404 /404.html;` |

### Location Context Directives

| Directive | Description | Example |
|-----------|-------------|---------|
| `try_files` | Try files in order | `try_files $uri $uri/ =404;` |
| `proxy_pass` | Forward to backend | `proxy_pass http://localhost:3000;` |
| `expires` | Cache expiration | `expires 30d;` |
| `add_header` | Add response header | `add_header X-Frame-Options SAMEORIGIN;` |
| `deny` | Block access | `deny all;` |
| `allow` | Allow access | `allow 10.0.0.0/8;` |
| `return` | Return status/redirect | `return 301 https://$host$request_uri;` |
| `rewrite` | URL rewriting | `rewrite ^/old /new permanent;` |
| `alias` | Map location to path | `alias /opt/files/;` |
| `internal` | Only internal requests | Used with error_page |

---

## Testing and Debugging

### Testing Configuration

```bash
# Always test before reloading
sudo nginx -t

# If the test passes, reload
sudo systemctl reload nginx
```

### Checking Logs

```bash
# Watch access log in real time
sudo tail -f /var/log/nginx/access.log

# Watch error log
sudo tail -f /var/log/nginx/error.log

# Check for specific errors
sudo grep "error" /var/log/nginx/error.log | tail -20

# Check which sites are enabled
ls -la /etc/nginx/sites-enabled/
```

### Common Error Messages

| Error | Meaning | Fix |
|-------|---------|-----|
| `conflicting server name` | Duplicate server_name | Remove duplicate from sites-enabled |
| `could not build server_names_hash` | server_name too long | Increase `server_names_hash_bucket_size` |
| `open() failed (13: Permission denied)` | Wrong file permissions | `chown -R www-data:www-data /var/www/` |
| `connect() failed (111: Connection refused)` | Backend not running | Start the backend application |
| `no live upstreams` | All backends down | Check backend server health |

---

## Multiple Sites Configuration

### Site 1: Main Website

```nginx
# /etc/nginx/sites-available/example.com
server {
    listen 80;
    server_name example.com www.example.com;
    root /var/www/example.com/html;
    index index.html;

    location / {
        try_files $uri $uri/ =404;
    }
}
```

### Site 2: Blog

```nginx
# /etc/nginx/sites-available/blog.example.com
server {
    listen 80;
    server_name blog.example.com;
    root /var/www/blog.example.com/html;
    index index.html;

    location / {
        try_files $uri $uri/ =404;
    }
}
```

### Site 3: API (Reverse Proxy)

```nginx
# /etc/nginx/sites-available/api.example.com
server {
    listen 80;
    server_name api.example.com;

    location / {
        proxy_pass http://localhost:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
```

### Enable All Sites

```bash
sudo ln -s /etc/nginx/sites-available/example.com /etc/nginx/sites-enabled/
sudo ln -s /etc/nginx/sites-available/blog.example.com /etc/nginx/sites-enabled/
sudo ln -s /etc/nginx/sites-available/api.example.com /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx
```

---

## Default Server Block (Catch-All)

```nginx
# /etc/nginx/sites-available/default
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    # Option 1: Return 444 (drop connection)
    return 444;

    # Option 2: Redirect to main site
    # return 301 https://example.com$request_uri;

    # Option 3: Show a default page
    # root /var/www/html;
    # index index.html;
}
```

---

## Key Takeaways

1. **Nginx is an event-driven web server** that handles thousands of concurrent connections with low memory usage. It is the de facto standard for serving web content.

2. **nginx.conf is hierarchical**: Main context contains Events and HTTP contexts. HTTP contains Server blocks. Server blocks contain Location blocks.

3. **Server blocks are virtual hosts**. They let you run multiple websites on one server, each with its own domain, root directory, and configuration.

4. **Location blocks route requests** within a server block. Understanding match priority (exact > preferential prefix > regex > prefix) is essential.

5. **Always test before reloading**: `nginx -t` catches syntax errors before they take your site offline.

6. **sites-available vs sites-enabled**: Store all configurations in sites-available, symlink active ones to sites-enabled. This makes enabling/disabling sites clean and reversible.

7. **Set proper file permissions**. The www-data user must be able to read your web files. Use `chown -R www-data:www-data` and `chmod -R 755`.

8. **Custom error pages** improve user experience. A styled 404 page is far better than a generic "Not Found" message.

9. **`try_files` is your friend**. The directive `try_files $uri $uri/ =404` tries the exact file, then a directory, then returns 404. For SPAs, use `try_files $uri /index.html`.

10. **Security headers** like X-Frame-Options, X-Content-Type-Options, and server_tokens off should be in every production configuration.
