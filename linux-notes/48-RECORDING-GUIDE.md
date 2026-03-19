# Recording Guide: Lesson 48 — Capstone Part 1: Infrastructure Setup

## Total Estimated Time: 60–70 minutes

---

## Segment 1: Introduction and Story (5 minutes)

### What to Show
- Full architecture diagram: User → DNS → Nginx → Frontend + API → PostgreSQL
- Title: "Capstone Part 1: Infrastructure Setup"
- Terminal connected to a FRESH VPS (nothing installed yet)

### What to Explain
- Tell the Grand Opening / Restaurant story
- "This is the capstone — everything comes together"
- Walk through the architecture diagram — explain each component's role
- "By the end of today, this blank server will be serving a full-stack app over HTTPS"
- Reference `projects/fullstack-app/`

### Key Talking Points
- "This is what you will do on day one of a DevOps job"
- "We start from nothing — a bare Ubuntu server"

---

## Segment 2: Server Foundation (8 minutes)

### What to Show
- SSH into fresh VPS
- `sudo apt update && sudo apt upgrade -y`
- Set timezone: `sudo timedatectl set-timezone UTC`
- Configure UFW: default deny, allow 22/80/443, enable
- Install essential tools (curl, git, vim, htop, build-essential)
- Show `ufw status verbose`

### What to Explain
- Always update first — security patches
- UTC timezone for consistent logging
- UFW: deny by default, whitelist only what is needed
- "Three ports: SSH to manage, HTTP and HTTPS to serve"
- build-essential: needed for npm packages with native addons

---

## Segment 3: Install Node.js and PM2 (5 minutes)

### What to Show
- Install NVM, load it, install LTS
- `node --version`, `npm --version`
- `npm install -g pm2`

### What to Explain
- NVM vs apt: version control, no sudo for node
- LTS = Long Term Support, production-safe
- PM2 installed globally — it manages ALL your Node.js apps

---

## Segment 4: PostgreSQL Setup (12 minutes)

### What to Show
- `sudo apt install postgresql postgresql-contrib`
- `sudo systemctl status postgresql`
- Switch to postgres user, create database and user
- Edit pg_hba.conf for md5 authentication
- Restart PostgreSQL
- Test connection: `psql -U appuser -d fullstackapp`
- Verify it listens only on localhost

### What to Explain
- PostgreSQL runs as its own system user
- Creating a dedicated app user with limited privileges (not postgres superuser)
- pg_hba.conf: controls who can connect and how they authenticate
- peer = OS user must match DB user; md5 = password authentication
- CRITICAL: PostgreSQL should NEVER be publicly accessible
- "Port 5432 is NOT in our UFW rules — intentionally"

### Demo Commands
```bash
sudo apt install postgresql postgresql-contrib -y
sudo -u postgres psql
# CREATE USER, CREATE DATABASE
sudo nano /etc/postgresql/16/main/pg_hba.conf
sudo systemctl restart postgresql
psql -U appuser -d fullstackapp -c "SELECT version();"
```

---

## Segment 5: Deploy Backend (10 minutes)

### What to Show
- Clone the project to /var/www/
- cd into backend, `npm ci --production`
- Create .env file with production values
- Run migrations
- Test with `node server.js` and `curl localhost:3000/api/health`
- Create ecosystem.config.js for PM2
- Start with PM2, show `pm2 status`
- Run `pm2 startup` and `pm2 save`

### What to Explain
- /var/www is the standard web content directory on Linux
- `npm ci --production` = no devDependencies, deterministic
- .env has the database connection string — the app connects to PostgreSQL
- Migrations create the database tables
- PM2 cluster mode: one process per CPU core for load balancing
- "pm2 startup + pm2 save: tattoo this on your arm"

---

## Segment 6: Deploy Frontend (3 minutes)

### What to Show
- Copy frontend files to /var/www/frontend
- Set ownership to www-data
- Show the file structure

### What to Explain
- Frontend is just HTML/CSS/JS — static files served by Nginx
- www-data is the Nginx user — needs read access
- No build step needed for plain HTML (if using a framework, you would run build first)

---

## Segment 7: Nginx Configuration (10 minutes)

### What to Show
- Install Nginx
- Create the site config file — type it out, explaining each block
- Frontend: `root /var/www/frontend` with `try_files` for SPA routing
- API: `location /api/` with `proxy_pass`
- Security headers, gzip, static file caching
- Enable site, remove default, test, reload
- Test: `curl http://app.example.com` (or VPS IP)

### What to Explain
- Two types of traffic: static files (frontend) and API requests
- `location /api/` routes API requests to PM2/Express
- `try_files $uri $uri/ /index.html` — SPA fallback routing
- Security headers: XSS protection, frame options, content type sniffing
- Gzip: compress responses to save bandwidth
- "Nginx is the traffic cop — it decides where each request goes"

---

## Segment 8: DNS and SSL (8 minutes)

### What to Show
- Switch to browser: DNS provider (DigitalOcean/Cloudflare/Namecheap)
- Add A record pointing to VPS IP
- Wait/verify with `dig app.example.com +short`
- Install Certbot
- Run `sudo certbot --nginx -d app.example.com`
- Show the modified Nginx config (SSL directives added)
- Verify: `sudo certbot renew --dry-run`
- Open https://app.example.com in browser — show the lock icon

### What to Explain
- DNS A record = "this domain points to this IP"
- DNS propagation can take minutes to hours
- Certbot automates SSL: obtains cert, modifies Nginx, sets up renewal
- After Certbot: HTTP automatically redirects to HTTPS
- "Free SSL with Let's Encrypt — there is no excuse for HTTP in 2024"

---

## Segment 9: Final Verification (5 minutes)

### What to Show
- Run through the verification checklist
- `pm2 status`, `systemctl status postgresql`, `systemctl status nginx`
- `sudo ufw status`
- `curl https://app.example.com` — frontend loads
- `curl https://app.example.com/api/health` — API responds
- Open in browser, click around the app
- Show the secure environment file at `/etc/fullstack-app/env`

### What to Explain
- Walk through every checkbox in the infrastructure checklist
- "Every component is running, secured, and accessible"
- Show `df -h` and `free -h` — resource usage

---

## Segment 10: Recap and Next Steps (2 minutes)

### What to Show
- Architecture diagram one final time

### What to Explain
- "From blank server to full-stack production app in one session"
- Part 2 (next lesson): GitHub Actions CI/CD, automated deployment, rollback
- Part 3 (lesson after): monitoring, backups, hardening, production checklist
- "The infrastructure is ready. Now we automate and protect it."

---

## Production Notes

- **Pre-recording prep**: Fresh VPS provisioned, domain name ready, DNS provider accessible
- **Screen layout**: Terminal full screen, browser tab ready for DNS and SSL verification
- **Font size**: 18px minimum
- **Critical path**: DNS propagation is the bottleneck — if possible, set up DNS records before recording starts and verify propagation
- **Backup plan**: If DNS is not propagated, demonstrate SSL setup conceptually and show a pre-recorded clip of the Certbot process
- **Total steps**: ~50 commands — practice the sequence to avoid stumbles
- **Common issues**: pg_hba.conf syntax, Nginx config typos (always run nginx -t), NVM not loaded in new SSH session
