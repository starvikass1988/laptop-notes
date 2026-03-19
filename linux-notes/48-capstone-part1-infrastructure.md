# Lesson 48: Capstone Part 1 — Infrastructure Setup

## Topic
Setting up complete full-stack infrastructure on a Linux VPS: Node.js backend, PostgreSQL database, Nginx web server, PM2 process manager, and DNS configuration. This references the `projects/fullstack-app/` project.

---

## WHY THIS MATTERS

This is the capstone. Everything you have learned — users, permissions, packages, services, firewalls, Nginx, PM2, Git, SSH, environment variables — comes together here. You are building the infrastructure for a real full-stack application from a bare Ubuntu server to a production-ready system.

This is the exact workflow you will follow at a job. A product team hands you an application and says "make it live." You need to provision the server, install the runtime, set up the database, configure the web server, secure it, point the domain to it, and hand back a working URL.

No hand-holding. No managed platforms. Just you, a terminal, and a Linux server.

---

## Story: Grand Opening — Opening a Restaurant

You have decided to open a restaurant. The food (your application code) is perfected. The recipes are ready. But you cannot serve customers without infrastructure.

First, you need a **building** (VPS) — four walls, a roof, electricity, running water. Then you need a **kitchen** (Node.js + PM2) — where the food is actually prepared. You need a **pantry** (PostgreSQL) — where ingredients are stored, organized, and retrieved. You need a **front door and reception** (Nginx) — the public entrance that greets customers, checks reservations, and directs them to their table. You need a **street address** (DNS) — so customers can find you. And finally, you need a **health inspector's approval** (SSL + security) — proving your restaurant meets safety standards.

Opening day is not when you write the first recipe. Opening day is when ALL of this infrastructure is in place and working together. That is what we build today.

---

## Full Architecture

```mermaid
graph TD
    A[User Browser] -->|DNS Lookup| B[DNS: app.example.com]
    B -->|Resolves to| C[VPS IP: 203.0.113.50]
    C -->|HTTPS :443| D[Nginx]

    D -->|/api/*| E[PM2 Cluster]
    D -->|/* static| F[Frontend: /var/www/frontend]

    E --> G[Express API :3000]
    G --> H[(PostgreSQL :5432)]

    D -->|SSL| I[Let's Encrypt Certificate]

    subgraph "VPS - Ubuntu 22.04"
        D
        E
        F
        G
        H
        I
        J[UFW Firewall]
        K[systemd Services]
    end

    J -->|Allow 22, 80, 443| C
    K -->|Manages| D
    K -->|Manages| H

    style A fill:#fce4ec
    style D fill:#e3f2fd
    style G fill:#e8f5e9
    style H fill:#f3e5f5
    style J fill:#fff3e0
```

## Request Flow Detail

```mermaid
sequenceDiagram
    participant User as User Browser
    participant DNS as DNS Server
    participant UFW as UFW Firewall
    participant Nginx as Nginx :443
    participant PM2 as PM2 Cluster
    participant API as Express :3000
    participant DB as PostgreSQL :5432

    User->>DNS: Where is app.example.com?
    DNS->>User: 203.0.113.50

    User->>UFW: HTTPS request to :443
    UFW->>Nginx: Allowed (port 443 open)

    alt Static file request (/, /about, /login)
        Nginx->>User: Serve from /var/www/frontend
    else API request (/api/*)
        Nginx->>PM2: proxy_pass to :3000
        PM2->>API: Route to Express instance
        API->>DB: SQL Query
        DB->>API: Query Result
        API->>PM2: JSON Response
        PM2->>Nginx: Forward Response
        Nginx->>User: HTTPS Response
    end
```

---

## Prerequisites

- A fresh Ubuntu 22.04 VPS (DigitalOcean, Linode, Vultr, AWS EC2)
- A domain name with DNS access
- SSH access as a non-root user with sudo
- The `projects/fullstack-app/` repository

---

## Project Structure — projects/fullstack-app/

```
fullstack-app/
  ├── backend/
  │   ├── server.js
  │   ├── package.json
  │   ├── routes/
  │   │   ├── auth.js
  │   │   ├── api.js
  │   │   └── health.js
  │   ├── models/
  │   │   └── User.js
  │   ├── middleware/
  │   │   └── auth.js
  │   ├── db/
  │   │   ├── index.js
  │   │   └── migrations/
  │   ├── ecosystem.config.js
  │   └── .env.example
  ├── frontend/
  │   ├── index.html
  │   ├── css/
  │   ├── js/
  │   └── assets/
  ├── nginx/
  │   └── fullstack-app.conf
  └── README.md
```

---

## Step 1: Initial Server Setup

### 1.1 Connect and Update
```bash
ssh deploy@your-vps-ip

# Update system
sudo apt update && sudo apt upgrade -y

# Set timezone
sudo timedatectl set-timezone UTC

# Verify
date
hostname
```

### 1.2 Configure UFW Firewall
```bash
# Enable UFW with default deny
sudo ufw default deny incoming
sudo ufw default allow outgoing

# Allow essential ports
sudo ufw allow 22/tcp comment 'SSH'
sudo ufw allow 80/tcp comment 'HTTP'
sudo ufw allow 443/tcp comment 'HTTPS'

# Enable firewall
sudo ufw enable

# Verify
sudo ufw status verbose
```

### 1.3 Install Essential Tools
```bash
sudo apt install -y \
    curl \
    wget \
    git \
    vim \
    htop \
    unzip \
    build-essential
```

---

## Step 2: Install Node.js

```bash
# Install NVM
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash

# Load NVM
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"

# Install Node.js LTS
nvm install --lts
nvm alias default 20

# Verify
node --version    # v20.x.x
npm --version     # 10.x.x

# Install PM2 globally
npm install -g pm2
```

---

## Step 3: Install and Configure PostgreSQL

### 3.1 Install PostgreSQL
```bash
# Install PostgreSQL
sudo apt install -y postgresql postgresql-contrib

# Verify service is running
sudo systemctl status postgresql

# Enable on boot
sudo systemctl enable postgresql
```

### 3.2 Create Database and User
```bash
# Switch to postgres user
sudo -u postgres psql

-- Inside PostgreSQL shell:
CREATE USER appuser WITH PASSWORD 'strong-random-password';
CREATE DATABASE fullstackapp OWNER appuser;
GRANT ALL PRIVILEGES ON DATABASE fullstackapp TO appuser;

-- Verify
\l          -- List databases
\du         -- List users
\q          -- Exit
```

### 3.3 Configure PostgreSQL Authentication
```bash
# Edit pg_hba.conf to allow local connections
sudo nano /etc/postgresql/16/main/pg_hba.conf

# Find the line:
# local   all   all   peer
# Change to:
# local   all   all   md5
```

```bash
# Restart PostgreSQL
sudo systemctl restart postgresql

# Test connection
psql -U appuser -d fullstackapp -c "SELECT version();"
```

### 3.4 PostgreSQL Security
```bash
# Listen only on localhost (default, verify)
sudo grep listen_addresses /etc/postgresql/16/main/postgresql.conf
# Should show: listen_addresses = 'localhost'

# Do NOT open port 5432 in UFW — database should never be publicly accessible
```

---

## Step 4: Deploy the Application

### 4.1 Clone the Repository
```bash
# Create web directory
sudo mkdir -p /var/www
sudo chown $USER:$USER /var/www

# Clone project
cd /var/www
git clone git@github.com:yourusername/fullstack-app.git
cd fullstack-app
```

### 4.2 Set Up Backend
```bash
cd /var/www/fullstack-app/backend

# Install dependencies
npm ci --production

# Create environment file
cp .env.example .env
nano .env
```

#### Production .env
```
NODE_ENV=production
PORT=3000
DATABASE_URL=postgres://appuser:strong-random-password@localhost:5432/fullstackapp
JWT_SECRET=generate-a-long-random-string-here
CORS_ORIGIN=https://app.example.com
```

### 4.3 Run Database Migrations
```bash
# If using a migration tool
npm run migrate

# Or manual SQL
psql -U appuser -d fullstackapp -f db/migrations/001_create_users.sql
```

### 4.4 Test the Backend Locally
```bash
node server.js
# In another terminal:
curl http://localhost:3000/api/health
# Should return {"status":"ok"}
# Ctrl+C to stop
```

### 4.5 Start with PM2
```bash
# Create ecosystem config
cat > ecosystem.config.js << 'EOF'
module.exports = {
  apps: [{
    name: 'fullstack-api',
    script: 'server.js',
    cwd: '/var/www/fullstack-app/backend',
    instances: 'max',
    exec_mode: 'cluster',
    env_production: {
      NODE_ENV: 'production',
      PORT: 3000
    },
    max_memory_restart: '256M',
    log_date_format: 'YYYY-MM-DD HH:mm:ss Z',
    error_file: '/var/log/pm2/fullstack-error.log',
    out_file: '/var/log/pm2/fullstack-out.log',
    merge_logs: true
  }]
};
EOF

# Create log directory
sudo mkdir -p /var/log/pm2
sudo chown $USER:$USER /var/log/pm2

# Start
pm2 start ecosystem.config.js --env production

# Verify
pm2 status
curl http://localhost:3000/api/health

# Save and set up startup
pm2 startup
# Run the generated command
pm2 save
```

### 4.6 Deploy Frontend
```bash
# Frontend is static files — just copy to the right place
sudo mkdir -p /var/www/frontend
sudo cp -r /var/www/fullstack-app/frontend/* /var/www/frontend/
sudo chown -R www-data:www-data /var/www/frontend
```

---

## Step 5: Configure Nginx

### 5.1 Install Nginx
```bash
sudo apt install nginx -y
sudo systemctl enable nginx
```

### 5.2 Create Site Configuration
```bash
sudo nano /etc/nginx/sites-available/fullstack-app
```

```nginx
# Redirect HTTP to HTTPS
server {
    listen 80;
    server_name app.example.com;
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name app.example.com;

    # SSL (will be configured by Certbot)
    # ssl_certificate /etc/letsencrypt/live/app.example.com/fullchain.pem;
    # ssl_certificate_key /etc/letsencrypt/live/app.example.com/privkey.pem;

    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    add_header Content-Security-Policy "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; font-src 'self';" always;

    # Frontend — static files
    root /var/www/frontend;
    index index.html;

    # SPA routing — try file, then directory, then fallback to index.html
    location / {
        try_files $uri $uri/ /index.html;
    }

    # API reverse proxy
    location /api/ {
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

    # Health check (no logging)
    location /api/health {
        proxy_pass http://localhost:3000;
        access_log off;
    }

    # Static file caching
    location ~* \.(js|css|png|jpg|jpeg|gif|svg|ico|woff|woff2|ttf|eot)$ {
        expires 30d;
        add_header Cache-Control "public, immutable";
    }

    # Block access to hidden files
    location ~ /\. {
        deny all;
        access_log off;
        log_not_found off;
    }

    # Gzip compression
    gzip on;
    gzip_vary on;
    gzip_proxied any;
    gzip_comp_level 6;
    gzip_types text/plain text/css application/json application/javascript text/xml application/xml text/javascript image/svg+xml;
}
```

### 5.3 Enable and Test
```bash
# Enable the site
sudo ln -s /etc/nginx/sites-available/fullstack-app /etc/nginx/sites-enabled/

# Remove default
sudo rm -f /etc/nginx/sites-enabled/default

# Test configuration
sudo nginx -t

# Reload
sudo systemctl reload nginx
```

---

## Step 6: DNS Configuration

### 6.1 Add DNS Records

At your domain registrar or DNS provider, add:

| Type | Name | Value | TTL |
|------|------|-------|-----|
| A | app | 203.0.113.50 (your VPS IP) | 300 |
| A | @ | 203.0.113.50 | 300 |
| CNAME | www | app.example.com | 300 |

### 6.2 Verify DNS
```bash
# Check DNS resolution
dig app.example.com +short
# Should return your VPS IP

nslookup app.example.com
# Should show your VPS IP

# Check from VPS
curl -I http://app.example.com
```

---

## Step 7: SSL with Let's Encrypt

```bash
# Install Certbot
sudo apt install certbot python3-certbot-nginx -y

# Obtain certificate (comment out the SSL lines in nginx config first,
# or use the HTTP-only server block)
sudo certbot --nginx -d app.example.com

# Verify auto-renewal
sudo certbot renew --dry-run

# Test HTTPS
curl -I https://app.example.com
```

---

## Step 8: Production Environment File

### 8.1 Secure Environment Storage
```bash
# Create secure directory
sudo mkdir -p /etc/fullstack-app
sudo chmod 750 /etc/fullstack-app

# Create environment file
sudo nano /etc/fullstack-app/env
```

```
NODE_ENV=production
PORT=3000
DATABASE_URL=postgres://appuser:strong-password@localhost:5432/fullstackapp
JWT_SECRET=64-character-random-string-here
CORS_ORIGIN=https://app.example.com
```

```bash
# Secure permissions
sudo chown root:deploy /etc/fullstack-app/env
sudo chmod 640 /etc/fullstack-app/env
```

---

## Step 9: Final Verification

```bash
echo "=== System Status ==="
# Node.js
node --version

# PM2
pm2 status

# PostgreSQL
sudo systemctl status postgresql --no-pager

# Nginx
sudo systemctl status nginx --no-pager
sudo nginx -t

# UFW
sudo ufw status

# SSL
sudo certbot certificates

echo ""
echo "=== Endpoint Tests ==="
# Frontend
curl -sI https://app.example.com | head -5

# API health
curl -s https://app.example.com/api/health

# API endpoint
curl -s https://app.example.com/api/users | head -5

echo ""
echo "=== Disk and Memory ==="
df -h /
free -h
```

---

## Infrastructure Checklist

```
Server Foundation
[ ] Ubuntu updated and upgraded
[ ] Timezone set to UTC
[ ] UFW configured (22, 80, 443 only)
[ ] Essential tools installed

Runtime
[ ] Node.js installed via NVM (LTS)
[ ] PM2 installed globally
[ ] PM2 startup configured
[ ] PM2 process list saved

Database
[ ] PostgreSQL installed and running
[ ] Application database created
[ ] Application user created with limited privileges
[ ] Authentication configured (md5)
[ ] Listening on localhost only
[ ] Migrations run

Application
[ ] Backend cloned and dependencies installed
[ ] Environment variables configured securely
[ ] Backend running via PM2 in cluster mode
[ ] Frontend deployed to /var/www/frontend

Web Server
[ ] Nginx installed and running
[ ] Site configuration created
[ ] Frontend served as static files
[ ] API reverse proxy configured
[ ] Security headers added
[ ] Gzip compression enabled
[ ] Default site removed

DNS and SSL
[ ] A record pointing to VPS IP
[ ] DNS propagated (dig confirms)
[ ] SSL certificate obtained via Certbot
[ ] Auto-renewal verified
[ ] HTTP redirects to HTTPS

Security
[ ] UFW active with minimal ports
[ ] PostgreSQL not exposed publicly
[ ] Environment file has restricted permissions
[ ] No secrets in Git
[ ] Security headers in Nginx
```

---

## Key Takeaways

1. **Infrastructure is the foundation** — no amount of good code compensates for bad infrastructure. Set it up right from the start.

2. **Each layer has one job** — Nginx handles HTTP/SSL, PM2 handles process management, Express handles application logic, PostgreSQL handles data. Keep responsibilities clear.

3. **Security is not a feature, it is a requirement** — UFW, SSL, restricted permissions, localhost-only database, security headers. Every layer adds protection.

4. **DNS must propagate before SSL works** — point your domain first, verify with `dig`, then run Certbot.

5. **PM2 startup + save ensures survival** — without these two commands, a reboot kills your application.

6. **Environment files belong outside the application** — `/etc/fullstack-app/env` with root:deploy ownership and 640 permissions.

7. **Test every layer independently** — `curl localhost:3000` (app), `curl http://domain` (Nginx), `curl https://domain` (SSL). Debug from the inside out.

8. **This is the real job** — what you just built is what DevOps engineers do every day. The capstone continues with deployment automation and monitoring.
