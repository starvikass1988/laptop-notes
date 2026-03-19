# Lesson 43: Lab — Deploy an Express API

## Topic
HANDS-ON LAB: Install Node.js on Ubuntu, set up PM2 process manager, deploy a project from `projects/express-api/`, configure Nginx as a reverse proxy, and secure with SSL using Let's Encrypt.

---

## WHY THIS MATTERS

Knowing how to write code is one thing. Knowing how to put that code on the internet so real users can access it — that is DevOps. This lab takes you through the complete journey of deploying a Node.js application on a Linux VPS, the traditional way (no Docker, no cloud platforms).

Why learn this when Docker exists? Because:
1. You need to understand what Docker is abstracting away
2. Many production systems still run this way
3. Debugging deployment issues requires knowing each layer
4. Interview questions test this exact workflow

By the end of this lab, your Express API will be live on the internet with HTTPS.

---

## Deployment Architecture

```mermaid
graph LR
    A[Internet / Users] -->|HTTPS :443| B[Nginx]
    B -->|proxy_pass :3000| C[PM2]
    C --> D[Express API]
    D -->|queries| E[(Database)]

    B -->|SSL Termination| B
    C -->|Process Management| C

    style A fill:#fce4ec
    style B fill:#e3f2fd
    style C fill:#fff3e0
    style D fill:#e8f5e9
    style E fill:#f3e5f5
```

## Full Request Flow

```mermaid
sequenceDiagram
    participant User as Browser/Client
    participant DNS as DNS Server
    participant Nginx as Nginx :443
    participant PM2 as PM2 Process Manager
    participant Express as Express :3000
    participant DB as Database

    User->>DNS: Resolve api.example.com
    DNS->>User: Returns VPS IP
    User->>Nginx: HTTPS request
    Nginx->>Nginx: SSL termination
    Nginx->>PM2: Proxy to localhost:3000
    PM2->>Express: Forward to app
    Express->>DB: Query data
    DB->>Express: Return results
    Express->>PM2: JSON response
    PM2->>Nginx: Forward response
    Nginx->>User: HTTPS response
```

---

## Prerequisites

Before starting this lab, ensure you have:
- A VPS running Ubuntu 22.04 or later (DigitalOcean, Linode, AWS EC2, etc.)
- SSH access to the VPS as a non-root user with sudo
- A domain name pointed to your VPS IP (for SSL)
- The `projects/express-api/` project ready to deploy

---

## Step 1: Install Node.js via NVM

#### Why NVM?
The Ubuntu default Node.js is outdated. NVM (Node Version Manager) lets you install and switch between any version.

#### Commands
```bash
# Install NVM
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash

# Load NVM into current session
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"

# Install latest LTS version of Node.js
nvm install --lts

# Verify installation
node --version
npm --version
```

#### Expected Output
```
v20.11.0
10.2.4
```

#### Set Default Version
```bash
nvm alias default 20
```

---

## Step 2: Install PM2 Globally

#### What is PM2?
PM2 is a production process manager for Node.js. It keeps your app running, restarts it on crashes, manages logs, and starts your app on server reboot.

#### Commands
```bash
# Install PM2
npm install -g pm2

# Verify
pm2 --version
```

#### PM2 vs Running Node Directly

| Feature | `node server.js` | PM2 |
|---------|-------------------|-----|
| Runs in background | No (blocks terminal) | Yes |
| Auto-restart on crash | No | Yes |
| Starts on reboot | No | Yes (with startup) |
| Log management | Manual | Built-in |
| Cluster mode | No | Yes |
| Monitoring | No | Built-in |

---

## Step 3: Clone and Set Up the Project

```bash
# Create deployment directory
sudo mkdir -p /var/www
sudo chown $USER:$USER /var/www

# Clone the project (or copy from your repo)
cd /var/www
git clone git@github.com:yourusername/express-api.git
cd express-api

# Install dependencies
npm ci --production
```

#### Project Structure (projects/express-api/)
```
express-api/
  ├── server.js          # Main entry point
  ├── package.json       # Dependencies
  ├── routes/
  │   ├── index.js       # Route definitions
  │   └── api.js         # API endpoints
  ├── middleware/
  │   └── auth.js        # Authentication middleware
  ├── .env.example       # Environment template
  └── ecosystem.config.js # PM2 configuration
```

---

## Step 4: Configure Environment Variables

```bash
# Create .env file from template
cp .env.example .env

# Edit with your production values
nano .env
```

#### Example .env
```
NODE_ENV=production
PORT=3000
DATABASE_URL=postgres://user:password@localhost:5432/myapp
JWT_SECRET=your-long-random-secret-here
```

> **Security Note:** Never commit `.env` to Git. It should be in `.gitignore`.

---

## Step 5: Start with PM2

#### Option A: Simple Start
```bash
pm2 start server.js --name express-api
```

#### Option B: Using ecosystem.config.js (Recommended)
```bash
# Create ecosystem.config.js
cat > ecosystem.config.js << 'EOF'
module.exports = {
  apps: [{
    name: 'express-api',
    script: 'server.js',
    instances: 'max',        // Use all CPU cores
    exec_mode: 'cluster',    // Cluster mode for load balancing
    env_production: {
      NODE_ENV: 'production',
      PORT: 3000
    },
    max_memory_restart: '256M',
    log_date_format: 'YYYY-MM-DD HH:mm:ss Z',
    error_file: '/var/log/pm2/express-api-error.log',
    out_file: '/var/log/pm2/express-api-out.log',
    merge_logs: true
  }]
};
EOF

# Create log directory
sudo mkdir -p /var/log/pm2
sudo chown $USER:$USER /var/log/pm2

# Start with ecosystem file
pm2 start ecosystem.config.js --env production
```

#### Verify It Is Running
```bash
pm2 status
```

#### OUTPUT
```
┌─────┬──────────────┬─────────────┬─────────┬─────────┬──────────┬────────┬──────┬───────────┬──────────┬──────────┬──────────┬──────────┐
│ id  │ name         │ namespace   │ version │ mode    │ pid      │ uptime │ ↺    │ status    │ cpu      │ mem      │ user     │ watching │
├─────┼──────────────┼─────────────┼─────────┼─────────┼──────────┼────────┼──────┼───────────┼──────────┼──────────┼──────────┼──────────┤
│ 0   │ express-api  │ default     │ 1.0.0   │ cluster │ 1234     │ 5s     │ 0    │ online    │ 0%       │ 45.2mb   │ deploy   │ disabled │
│ 1   │ express-api  │ default     │ 1.0.0   │ cluster │ 1235     │ 5s     │ 0    │ online    │ 0%       │ 44.8mb   │ deploy   │ disabled │
└─────┴──────────────┴─────────────┴─────────┴─────────┴──────────┴────────┴──────┴───────────┴──────────┴──────────┴──────────┴──────────┘
```

#### Test Locally
```bash
curl http://localhost:3000
curl http://localhost:3000/api/health
```

---

## Step 6: PM2 Management Commands

```bash
# View status
pm2 status

# View logs (live)
pm2 logs express-api

# View last 100 lines of logs
pm2 logs express-api --lines 100

# Restart
pm2 restart express-api

# Reload (zero-downtime in cluster mode)
pm2 reload express-api

# Stop
pm2 stop express-api

# Delete from PM2
pm2 delete express-api

# Monitor (interactive dashboard)
pm2 monit

# Show detailed info
pm2 show express-api
```

---

## Step 7: PM2 Startup — Survive Reboots

```bash
# Generate startup script
pm2 startup

# PM2 will output a command like:
# sudo env PATH=$PATH:/home/deploy/.nvm/versions/node/v20.11.0/bin \
#   pm2 startup systemd -u deploy --hp /home/deploy

# Run that exact command (copy from terminal output)

# Save current process list
pm2 save
```

After this, PM2 and your app will automatically start when the server reboots.

---

## Step 8: Install and Configure Nginx

#### Install Nginx
```bash
sudo apt install nginx -y
sudo systemctl enable nginx
sudo systemctl start nginx
```

#### Create Reverse Proxy Configuration
```bash
sudo nano /etc/nginx/sites-available/express-api
```

#### Configuration
```nginx
server {
    listen 80;
    server_name api.example.com;    # Replace with your domain

    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;

    # Proxy settings
    location / {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;

        # Timeouts
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }

    # Health check endpoint (no logging)
    location /api/health {
        proxy_pass http://localhost:3000;
        access_log off;
    }
}
```

#### Enable the Site
```bash
# Create symlink to enable
sudo ln -s /etc/nginx/sites-available/express-api /etc/nginx/sites-enabled/

# Remove default site
sudo rm /etc/nginx/sites-enabled/default

# Test configuration
sudo nginx -t

# Reload Nginx
sudo systemctl reload nginx
```

#### Test Through Nginx
```bash
curl http://api.example.com
# Or from your local browser
```

---

## Step 9: SSL with Let's Encrypt (Certbot)

#### Install Certbot
```bash
sudo apt install certbot python3-certbot-nginx -y
```

#### Obtain SSL Certificate
```bash
sudo certbot --nginx -d api.example.com
```

Certbot will:
1. Verify you own the domain
2. Obtain a certificate
3. Automatically modify your Nginx config
4. Set up auto-renewal

#### Verify Auto-Renewal
```bash
sudo certbot renew --dry-run
```

#### What Certbot Adds to Nginx Config
```nginx
server {
    listen 443 ssl;
    server_name api.example.com;

    ssl_certificate /etc/letsencrypt/live/api.example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/api.example.com/privkey.pem;
    include /etc/letsencrypt/options-ssl-nginx.conf;
    ssl_dhparam /etc/letsencrypt/ssl-dhparams.pem;

    # ... your proxy settings remain the same
}

server {
    listen 80;
    server_name api.example.com;
    return 301 https://$server_name$request_uri;
}
```

---

## Step 10: Final Verification

```bash
# Check all services are running
systemctl status nginx
pm2 status

# Test HTTPS endpoint
curl -I https://api.example.com

# Check SSL certificate
echo | openssl s_client -servername api.example.com -connect api.example.com:443 2>/dev/null | openssl x509 -noout -dates

# Check from external — open in browser
# https://api.example.com/api/health
```

#### Expected curl Output
```
HTTP/2 200
server: nginx/1.24.0
content-type: application/json; charset=utf-8
x-frame-options: SAMEORIGIN
x-content-type-options: nosniff
strict-transport-security: max-age=31536000
```

---

## Troubleshooting Guide

### App Not Starting
```bash
# Check PM2 logs for errors
pm2 logs express-api --lines 50

# Check if port is already in use
sudo lsof -i :3000

# Check Node.js version compatibility
node --version
cat package.json | grep engines
```

### Nginx 502 Bad Gateway
```bash
# App is not running — check PM2
pm2 status

# App is running but on wrong port
curl http://localhost:3000    # Does this work?

# Check Nginx error log
sudo tail -20 /var/log/nginx/error.log
```

### SSL Certificate Issues
```bash
# Check certificate status
sudo certbot certificates

# Force renewal
sudo certbot renew --force-renewal

# Check Nginx config after certbot changes
sudo nginx -t
```

### Permission Issues
```bash
# Check file ownership
ls -la /var/www/express-api/

# Fix ownership
sudo chown -R $USER:$USER /var/www/express-api/

# Check PM2 log directory
ls -la /var/log/pm2/
```

---

## Complete Deployment Checklist

```
[ ] Node.js installed via NVM
[ ] PM2 installed globally
[ ] Project cloned to /var/www/express-api
[ ] Dependencies installed (npm ci --production)
[ ] .env file created with production values
[ ] App started with PM2 (cluster mode)
[ ] PM2 startup configured (survives reboot)
[ ] PM2 process list saved (pm2 save)
[ ] Nginx installed and configured
[ ] Reverse proxy pointing to localhost:3000
[ ] Default Nginx site removed
[ ] Nginx config tested (nginx -t)
[ ] SSL certificate obtained via Certbot
[ ] Auto-renewal verified (certbot renew --dry-run)
[ ] HTTPS working in browser
[ ] Security headers present
[ ] UFW allowing ports 80, 443, 22
```

---

## Key Takeaways

1. **NVM is the right way to install Node.js** — never use `sudo apt install nodejs` for production; it gives you an outdated version.

2. **PM2 is essential for production Node.js** — it handles crashes, clustering, logs, and system startup automatically.

3. **Nginx as a reverse proxy** adds SSL termination, security headers, static file serving, and load balancing — things Node.js should not handle directly.

4. **SSL is mandatory** — Let's Encrypt + Certbot makes it free and automatic. There is no excuse for HTTP in production.

5. **The flow is: Internet -> Nginx (443) -> PM2 -> Express (3000)** — each layer has a specific job and can be debugged independently.

6. **`pm2 startup` + `pm2 save`** ensures your app survives server reboots. Do not skip this step.

7. **Always test each layer independently** — `curl localhost:3000` (app works?), then `curl http://domain` (Nginx works?), then `curl https://domain` (SSL works?).

8. **This pattern scales** — the same Nginx + PM2 + Node.js stack serves millions of requests in production.
