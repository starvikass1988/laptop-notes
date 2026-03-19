# Lesson 35: Lab - Deploy a Static Site with Nginx

## Topic
Hands-on lab: Deploying a static website from `projects/static-site/` using Nginx with proper file permissions, server block configuration, gzip compression, caching, and security headers.

---

## WHY THIS MATTERS

Deploying a static site is the simplest and most common web deployment task. Every DevOps engineer does it. Portfolio sites, landing pages, documentation sites, single-page applications built with React or Vue -- they all produce static HTML, CSS, and JavaScript that needs to be served to browsers.

This lab puts together everything you learned about Nginx in the previous two lessons. You will deploy a real static site from scratch, following production best practices. By the end, you will have a repeatable process you can use for any static site deployment.

---

## Lab Overview

```mermaid
graph TD
    A[Lab: Deploy Static Site] --> B[Step 1: Prepare Files]
    A --> C[Step 2: Configure Nginx]
    A --> D[Step 3: Set Permissions]
    A --> E[Step 4: Enable & Test]
    A --> F[Step 5: Optimize]

    B --> B1[Copy projects/static-site/]
    B --> B2[Verify file structure]

    C --> C1[Create server block]
    C --> C2[Set root and index]
    C --> C3[Add location blocks]

    D --> D1[chown www-data]
    D --> D2[chmod 755 directories]
    D --> D3[chmod 644 files]

    E --> E1[Enable site symlink]
    E --> E2[nginx -t]
    E --> E3[Reload and test]

    F --> F1[Gzip compression]
    F --> F2[Cache headers]
    F --> F3[Security headers]
    F --> F4[Custom error pages]

    style A fill:#e74c3c,stroke:#c0392b,color:#fff
    style B fill:#3498db,stroke:#2980b9,color:#fff
    style C fill:#e67e22,stroke:#d35400,color:#fff
    style D fill:#2ecc71,stroke:#27ae60,color:#fff
    style E fill:#9b59b6,stroke:#8e44ad,color:#fff
    style F fill:#1abc9c,stroke:#16a085,color:#fff
```

---

## Prerequisites

Before starting this lab, ensure you have:

- A Linux server (VPS or VM) with Nginx installed (Lesson 33)
- SSH access to the server
- The `projects/static-site/` directory available (provided with the course)

---

## Step 1: Prepare the Static Site Files

### Create the Project (if you don't have projects/static-site/)

```bash
# Create the project structure
mkdir -p ~/projects/static-site/{css,js,images}
```

Create `~/projects/static-site/index.html`:

```html
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>DevOps Portfolio</title>
    <link rel="stylesheet" href="/css/style.css">
</head>
<body>
    <header>
        <nav>
            <a href="/" class="logo">DevOps Engineer</a>
            <ul>
                <li><a href="/">Home</a></li>
                <li><a href="/about.html">About</a></li>
                <li><a href="/projects.html">Projects</a></li>
                <li><a href="/contact.html">Contact</a></li>
            </ul>
        </nav>
    </header>

    <main>
        <section class="hero">
            <h1>Linux. Containers. Cloud.</h1>
            <p>Building reliable infrastructure, one server at a time.</p>
        </section>

        <section class="skills">
            <div class="skill-card">
                <h3>Linux Administration</h3>
                <p>Server setup, hardening, monitoring, and automation.</p>
            </div>
            <div class="skill-card">
                <h3>Web Servers</h3>
                <p>Nginx configuration, reverse proxying, load balancing.</p>
            </div>
            <div class="skill-card">
                <h3>Databases</h3>
                <p>PostgreSQL, MongoDB - installation, backup, tuning.</p>
            </div>
        </section>
    </main>

    <footer>
        <p>Deployed with Nginx on Linux</p>
    </footer>

    <script src="/js/main.js"></script>
</body>
</html>
```

Create `~/projects/static-site/about.html`:

```html
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>About - DevOps Portfolio</title>
    <link rel="stylesheet" href="/css/style.css">
</head>
<body>
    <header>
        <nav>
            <a href="/" class="logo">DevOps Engineer</a>
            <ul>
                <li><a href="/">Home</a></li>
                <li><a href="/about.html">About</a></li>
                <li><a href="/projects.html">Projects</a></li>
                <li><a href="/contact.html">Contact</a></li>
            </ul>
        </nav>
    </header>

    <main>
        <h1>About Me</h1>
        <p>A passionate DevOps engineer who believes in automation,
        infrastructure as code, and continuous learning.</p>
    </main>

    <footer>
        <p>Deployed with Nginx on Linux</p>
    </footer>
</body>
</html>
```

Create `~/projects/static-site/css/style.css`:

```css
/* Reset */
* { margin: 0; padding: 0; box-sizing: border-box; }

body {
    font-family: system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif;
    line-height: 1.6;
    color: #333;
    background: #f5f5f5;
}

/* Navigation */
nav {
    display: flex;
    justify-content: space-between;
    align-items: center;
    padding: 1rem 2rem;
    background: #2c3e50;
    color: white;
}

nav .logo {
    font-size: 1.4rem;
    font-weight: bold;
    color: white;
    text-decoration: none;
}

nav ul {
    display: flex;
    list-style: none;
    gap: 1.5rem;
}

nav a {
    color: #ecf0f1;
    text-decoration: none;
    transition: color 0.2s;
}

nav a:hover { color: #3498db; }

/* Hero */
.hero {
    text-align: center;
    padding: 4rem 2rem;
    background: linear-gradient(135deg, #2c3e50, #3498db);
    color: white;
}

.hero h1 { font-size: 2.5rem; margin-bottom: 1rem; }
.hero p { font-size: 1.2rem; opacity: 0.9; }

/* Skills */
.skills {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(250px, 1fr));
    gap: 1.5rem;
    padding: 3rem 2rem;
    max-width: 1200px;
    margin: 0 auto;
}

.skill-card {
    background: white;
    padding: 2rem;
    border-radius: 8px;
    box-shadow: 0 2px 4px rgba(0,0,0,0.1);
}

.skill-card h3 {
    color: #2c3e50;
    margin-bottom: 0.5rem;
}

/* Main content */
main { min-height: calc(100vh - 150px); }
main > h1 { padding: 2rem; text-align: center; }
main > p { padding: 0 2rem; max-width: 800px; margin: 0 auto; }

/* Footer */
footer {
    text-align: center;
    padding: 1.5rem;
    background: #2c3e50;
    color: #ecf0f1;
    font-size: 0.9rem;
}
```

Create `~/projects/static-site/js/main.js`:

```javascript
// Simple page load timestamp
document.addEventListener('DOMContentLoaded', () => {
    console.log('Site loaded at:', new Date().toISOString());
});
```

### Verify the File Structure

```bash
# Check the structure
find ~/projects/static-site -type f | sort
```

#### EXPECTED OUTPUT

```
/home/user/projects/static-site/about.html
/home/user/projects/static-site/css/style.css
/home/user/projects/static-site/index.html
/home/user/projects/static-site/js/main.js
```

---

## Step 2: Copy Files to the Web Root

```bash
# Create the web root directory
sudo mkdir -p /var/www/portfolio

# Copy the static site files
sudo cp -r ~/projects/static-site/* /var/www/portfolio/

# Verify the copy
ls -la /var/www/portfolio/
```

---

## Step 3: Set Proper Permissions

This is where most beginners make mistakes. Nginx runs as the `www-data` user and needs to read your files.

```bash
# Set ownership to www-data
sudo chown -R www-data:www-data /var/www/portfolio

# Set directory permissions (755 = owner rwx, group rx, others rx)
sudo find /var/www/portfolio -type d -exec chmod 755 {} \;

# Set file permissions (644 = owner rw, group r, others r)
sudo find /var/www/portfolio -type f -exec chmod 644 {} \;

# Verify permissions
ls -laR /var/www/portfolio/
```

### SYNTAX

```
chmod <mode> <file>
chown <user>:<group> <file>
find <path> -type <d|f> -exec <command> {} \;
```

### Permission Reference

| Permission | Numeric | Who | Meaning |
|------------|---------|-----|---------|
| `755` | `rwxr-xr-x` | Directories | Owner full, others read+traverse |
| `644` | `rw-r--r--` | Files | Owner read+write, others read only |
| `www-data` | - | User/Group | The user Nginx runs as |

### Why These Permissions?

- **Directories need execute (x)** to allow entering/listing them
- **Files need read (r)** for Nginx to serve them
- **Files do NOT need execute (x)** unless they are scripts
- **Others need read (r)** because Nginx worker runs as www-data
- **Only the owner needs write (w)** for security

---

## Step 4: Create the Nginx Server Block

```bash
sudo nano /etc/nginx/sites-available/portfolio
```

### Basic Server Block

```nginx
server {
    listen 80;
    listen [::]:80;
    server_name your-domain.com www.your-domain.com;

    # ─── Document Root ───────────────────────────────────────────────────────
    root /var/www/portfolio;
    index index.html;

    # ─── Logs ────────────────────────────────────────────────────────────────
    access_log /var/log/nginx/portfolio.access.log;
    error_log /var/log/nginx/portfolio.error.log;

    # ─── Main Location ──────────────────────────────────────────────────────
    location / {
        try_files $uri $uri/ =404;
    }

    # ─── Static Assets with Caching ──────────────────────────────────────────
    location ~* \.(css|js|jpg|jpeg|png|gif|ico|svg|woff|woff2|ttf|eot)$ {
        expires 30d;
        add_header Cache-Control "public, immutable";
        access_log off;
    }

    # ─── Deny Hidden Files ──────────────────────────────────────────────────
    location ~ /\. {
        deny all;
        access_log off;
        log_not_found off;
    }

    # ─── Custom Error Pages ──────────────────────────────────────────────────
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

---

## Step 5: Create Custom Error Pages

```bash
# Create 404 page
sudo tee /var/www/portfolio/404.html > /dev/null << 'ERROREOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>404 - Page Not Found</title>
    <link rel="stylesheet" href="/css/style.css">
    <style>
        .error-page {
            text-align: center;
            padding: 4rem 2rem;
        }
        .error-code {
            font-size: 6rem;
            font-weight: bold;
            color: #e74c3c;
            margin: 0;
        }
        .error-message {
            font-size: 1.5rem;
            color: #666;
            margin: 1rem 0;
        }
        .error-link {
            display: inline-block;
            margin-top: 1rem;
            padding: 0.8rem 2rem;
            background: #3498db;
            color: white;
            text-decoration: none;
            border-radius: 5px;
        }
        .error-link:hover { background: #2980b9; }
    </style>
</head>
<body>
    <header>
        <nav>
            <a href="/" class="logo">DevOps Engineer</a>
            <ul>
                <li><a href="/">Home</a></li>
            </ul>
        </nav>
    </header>
    <main>
        <div class="error-page">
            <p class="error-code">404</p>
            <p class="error-message">The page you are looking for does not exist.</p>
            <a href="/" class="error-link">Back to Home</a>
        </div>
    </main>
    <footer>
        <p>Deployed with Nginx on Linux</p>
    </footer>
</body>
</html>
ERROREOF

# Set permissions on new file
sudo chown www-data:www-data /var/www/portfolio/404.html
sudo chmod 644 /var/www/portfolio/404.html
```

---

## Step 6: Enable the Site

```bash
# Create the symlink
sudo ln -s /etc/nginx/sites-available/portfolio /etc/nginx/sites-enabled/

# Optionally remove the default site
sudo rm -f /etc/nginx/sites-enabled/default

# TEST the configuration FIRST
sudo nginx -t
```

#### EXPECTED OUTPUT

```
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful
```

```bash
# Reload Nginx (no downtime)
sudo systemctl reload nginx
```

---

## Step 7: Test the Deployment

### Basic Tests

```bash
# Test the homepage
curl -s http://localhost | head -20

# Test with full headers
curl -I http://localhost

# Test a static asset
curl -I http://localhost/css/style.css

# Test the 404 page
curl -I http://localhost/nonexistent-page

# Test that hidden files are blocked
curl -I http://localhost/.env
```

#### EXPECTED OUTPUT (curl -I http://localhost)

```
HTTP/1.1 200 OK
Server: nginx
Date: Wed, 19 Mar 2026 10:00:00 GMT
Content-Type: text/html
Content-Length: 1523
Last-Modified: Wed, 19 Mar 2026 09:00:00 GMT
Connection: keep-alive
ETag: "65f8a1b2-5f3"
Accept-Ranges: bytes
```

#### EXPECTED OUTPUT (curl -I http://localhost/css/style.css)

```
HTTP/1.1 200 OK
Server: nginx
Content-Type: text/css
Cache-Control: public, immutable
Expires: Fri, 18 Apr 2026 10:00:00 GMT
```

#### EXPECTED OUTPUT (curl -I http://localhost/.env)

```
HTTP/1.1 403 Forbidden
Server: nginx
```

---

## Step 8: Add Production Optimizations

Edit the server block to add gzip and security headers:

```bash
sudo nano /etc/nginx/sites-available/portfolio
```

### Full Production Configuration

```nginx
server {
    listen 80;
    listen [::]:80;
    server_name your-domain.com www.your-domain.com;

    # ─── Document Root ───────────────────────────────────────────────────────
    root /var/www/portfolio;
    index index.html;

    # ─── Logs ────────────────────────────────────────────────────────────────
    access_log /var/log/nginx/portfolio.access.log;
    error_log /var/log/nginx/portfolio.error.log;

    # ─── Gzip Compression ───────────────────────────────────────────────────
    gzip on;
    gzip_vary on;
    gzip_min_length 256;
    gzip_comp_level 6;
    gzip_types
        text/plain
        text/css
        text/javascript
        application/javascript
        application/json
        application/xml
        image/svg+xml
        font/woff2;

    # ─── Security Headers ───────────────────────────────────────────────────
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    add_header Permissions-Policy "camera=(), microphone=(), geolocation=()" always;

    # Hide Nginx version
    server_tokens off;

    # ─── Main Location ──────────────────────────────────────────────────────
    location / {
        try_files $uri $uri/ =404;
    }

    # ─── Static Assets ──────────────────────────────────────────────────────
    location ~* \.(css|js)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        access_log off;
    }

    location ~* \.(jpg|jpeg|png|gif|ico|svg|webp)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        access_log off;
    }

    location ~* \.(woff|woff2|ttf|eot|otf)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        add_header Access-Control-Allow-Origin "*";
        access_log off;
    }

    # ─── Deny Hidden Files ──────────────────────────────────────────────────
    location ~ /\. {
        deny all;
        access_log off;
        log_not_found off;
    }

    # ─── Custom Error Pages ──────────────────────────────────────────────────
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

```bash
# Test and reload
sudo nginx -t && sudo systemctl reload nginx
```

---

## Step 9: Verify Optimizations

### Check Gzip

```bash
# Request with Accept-Encoding to see gzip
curl -H "Accept-Encoding: gzip" -I http://localhost/css/style.css
```

#### EXPECTED OUTPUT

```
HTTP/1.1 200 OK
Content-Type: text/css
Content-Encoding: gzip
Cache-Control: public, immutable
```

### Check Security Headers

```bash
curl -I http://localhost
```

#### EXPECTED OUTPUT (should include)

```
X-Frame-Options: SAMEORIGIN
X-Content-Type-Options: nosniff
X-XSS-Protection: 1; mode=block
Referrer-Policy: strict-origin-when-cross-origin
```

### Check Caching

```bash
# Request a CSS file - should have long cache expiry
curl -I http://localhost/css/style.css | grep -E "(Expires|Cache-Control)"
```

---

## Step 10: Deployment Script

Create a reusable deployment script for future updates:

```bash
nano ~/deploy-portfolio.sh
```

```bash
#!/bin/bash
# =============================================================================
# deploy-portfolio.sh - Deploy static site to Nginx
# =============================================================================

set -euo pipefail

SOURCE_DIR="${1:-$HOME/projects/static-site}"
DEPLOY_DIR="/var/www/portfolio"

echo "Deploying from: $SOURCE_DIR"
echo "Deploying to:   $DEPLOY_DIR"

# Validate source
if [ ! -f "$SOURCE_DIR/index.html" ]; then
    echo "ERROR: index.html not found in $SOURCE_DIR"
    exit 1
fi

# Backup current deployment
if [ -d "$DEPLOY_DIR" ]; then
    BACKUP_DIR="/var/www/portfolio-backup-$(date +%Y%m%d_%H%M%S)"
    echo "Backing up current site to: $BACKUP_DIR"
    sudo cp -r "$DEPLOY_DIR" "$BACKUP_DIR"
fi

# Deploy new files
echo "Copying files..."
sudo rsync -av --delete "$SOURCE_DIR/" "$DEPLOY_DIR/"

# Set permissions
echo "Setting permissions..."
sudo chown -R www-data:www-data "$DEPLOY_DIR"
sudo find "$DEPLOY_DIR" -type d -exec chmod 755 {} \;
sudo find "$DEPLOY_DIR" -type f -exec chmod 644 {} \;

# Test Nginx config
echo "Testing Nginx configuration..."
sudo nginx -t

# Reload Nginx
echo "Reloading Nginx..."
sudo systemctl reload nginx

echo "Deployment complete!"
echo "Site is live at: http://$(hostname -I | awk '{print $1}')"
```

```bash
chmod +x ~/deploy-portfolio.sh
```

### SYNTAX

```
./deploy-portfolio.sh [source_directory]
```

---

## Deployment Checklist

```mermaid
graph TD
    A[Deployment Checklist] --> B{Files copied?}
    B -->|Yes| C{Permissions correct?}
    B -->|No| B1[rsync or cp files]
    B1 --> B

    C -->|Yes| D{Nginx config valid?}
    C -->|No| C1[chown + chmod]
    C1 --> C

    D -->|Yes| E{Site accessible?}
    D -->|No| D1[Fix config syntax]
    D1 --> D

    E -->|Yes| F{Gzip working?}
    E -->|No| E1[Check logs + firewall]
    E1 --> E

    F -->|Yes| G{Security headers?}
    F -->|No| F1[Add gzip directives]
    F1 --> F

    G -->|Yes| H{Error pages work?}
    G -->|No| G1[Add security headers]
    G1 --> G

    H -->|Yes| I[Deployment Complete]
    H -->|No| H1[Create error pages + config]
    H1 --> H

    style I fill:#2ecc71,stroke:#27ae60,color:#fff
    style A fill:#3498db,stroke:#2980b9,color:#fff
```

---

## Troubleshooting

| Problem | Command to Debug | Fix |
|---------|-----------------|-----|
| 403 Forbidden | `ls -la /var/www/portfolio/` | Fix permissions: `chown -R www-data:www-data` |
| 404 Not Found | `ls /var/www/portfolio/index.html` | Check root path in server block |
| Site not loading | `sudo nginx -t` | Fix configuration syntax errors |
| Old content showing | `curl -I http://localhost` | `sudo systemctl reload nginx` and clear browser cache |
| CSS/JS not loading | Check browser console (F12) | Verify file paths match location on disk |
| Gzip not working | `curl -H "Accept-Encoding: gzip" -I URL` | Check gzip_types includes the file type |

---

## Key Takeaways

1. **File permissions are the number one deployment issue**. Always set `www-data:www-data` ownership and `755` for directories, `644` for files.

2. **Always test Nginx config before reloading** with `nginx -t`. A syntax error in the config will prevent Nginx from reloading.

3. **Gzip compression reduces transfer size by 60-80%** for text-based files. Always enable it for CSS, JS, HTML, JSON, and SVG.

4. **Cache headers for static assets save bandwidth** and make your site faster. Use long expiry (1 year) for versioned assets.

5. **Security headers are free protection**. X-Frame-Options, X-Content-Type-Options, and CSP headers prevent common attacks.

6. **Block hidden files** (dotfiles) with a location block. Files like `.env`, `.git`, `.htaccess` should never be served.

7. **Custom error pages** improve user experience. A styled 404 page is far more professional than the default Nginx error.

8. **Create a deployment script** for repeatable deployments. Manual steps lead to mistakes. A script ensures consistency.

9. **Back up before deploying**. One bad deployment can take your site offline. Always keep the previous version available for quick rollback.

10. **Use rsync for deployments** instead of `cp`. It only copies changed files, making updates faster and preserving file attributes.
