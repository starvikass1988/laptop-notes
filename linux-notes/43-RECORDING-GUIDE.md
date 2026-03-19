# Recording Guide: Lesson 43 — Lab: Deploy an Express API

## Total Estimated Time: 55–65 minutes

---

## Segment 1: Introduction and Architecture Overview (5 minutes)

### What to Show
- Architecture diagram: Internet -> Nginx -> PM2 -> Express
- Terminal connected to a fresh VPS via SSH

### What to Explain
- This is a hands-on lab — follow along step by step
- By the end, a real API will be live on the internet with HTTPS
- Walk through the architecture: why each layer exists
- "Nginx handles SSL and security, PM2 handles process management, Express handles your code"

### Key Talking Points
- "No Docker today — we are learning what Docker abstracts away"
- "This exact setup runs millions of real production apps"

---

## Segment 2: Install Node.js via NVM (5 minutes)

### What to Show
- Install NVM with curl command
- Source the NVM script
- `nvm install --lts`
- `node --version` and `npm --version`
- Explain `nvm alias default`

### What to Explain
- Why NVM over apt: version control, no sudo needed, easy upgrades
- LTS = Long Term Support (production-safe)
- NVM works per-user, not system-wide

### Demo Commands
```bash
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
nvm install --lts
node --version
```

---

## Segment 3: Install PM2 and Clone Project (8 minutes)

### What to Show
- `npm install -g pm2`
- Create `/var/www` with proper ownership
- Clone the express-api project
- `npm ci --production`
- Create `.env` from template
- Show project structure

### What to Explain
- PM2 is like systemd for Node.js apps
- `npm ci` vs `npm install`: ci is deterministic, uses lock file
- `--production` skips devDependencies (smaller install)
- Environment variables for secrets — never hardcode

### Demo Commands
```bash
npm install -g pm2
sudo mkdir -p /var/www && sudo chown $USER:$USER /var/www
cd /var/www
git clone git@github.com:username/express-api.git
cd express-api
npm ci --production
cp .env.example .env
nano .env
```

---

## Segment 4: Start with PM2 (10 minutes)

### What to Show
- Create ecosystem.config.js — explain each field
- `pm2 start ecosystem.config.js --env production`
- `pm2 status` — walk through the table
- `curl localhost:3000` — verify app is working
- `pm2 logs` — show log output
- `pm2 monit` — show the monitoring dashboard
- `pm2 startup` and `pm2 save` — emphasize this step

### What to Explain
- Cluster mode: PM2 runs one instance per CPU core
- max_memory_restart: automatic restart if memory leaks
- `pm2 startup` generates a systemd service — app survives reboot
- `pm2 save` saves which processes to restore
- "Without pm2 startup and pm2 save, your app dies on reboot"

### Demo Commands
```bash
pm2 start ecosystem.config.js --env production
pm2 status
curl http://localhost:3000
curl http://localhost:3000/api/health
pm2 logs express-api --lines 20
pm2 monit
pm2 startup
# Run the generated command
pm2 save
```

---

## Segment 5: Configure Nginx Reverse Proxy (10 minutes)

### What to Show
- `sudo apt install nginx -y`
- Create the site config file in `/etc/nginx/sites-available/`
- Walk through each line of the config
- Symlink to sites-enabled
- Remove default site
- `sudo nginx -t` — test config
- `sudo systemctl reload nginx`
- `curl http://your-domain.com` — show it working through Nginx

### What to Explain
- Why reverse proxy: SSL, security headers, static files, load balancing
- `proxy_pass http://localhost:3000` — the core directive
- proxy_set_header lines: pass real client info to your app
- X-Real-IP and X-Forwarded-For: without these, your app sees 127.0.0.1 for all requests
- sites-available vs sites-enabled: available = all configs, enabled = symlinks to active ones

### Demo Commands
```bash
sudo apt install nginx -y
sudo nano /etc/nginx/sites-available/express-api
sudo ln -s /etc/nginx/sites-available/express-api /etc/nginx/sites-enabled/
sudo rm /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl reload nginx
curl http://your-domain.com
```

---

## Segment 6: SSL with Certbot (8 minutes)

### What to Show
- `sudo apt install certbot python3-certbot-nginx -y`
- `sudo certbot --nginx -d api.example.com`
- Walk through the interactive prompts
- Show the modified Nginx config (the ssl directives certbot added)
- `sudo certbot renew --dry-run`
- Open HTTPS URL in browser — show the lock icon
- `curl -I https://api.example.com` — show headers

### What to Explain
- Let's Encrypt = free SSL certificates, trusted by all browsers
- Certbot automates everything: obtains cert, modifies Nginx, sets up renewal
- Certificates expire every 90 days — Certbot auto-renews via a systemd timer
- `--dry-run` verifies renewal will work without actually renewing
- "There is zero excuse for not using HTTPS — it is free"

### Demo Commands
```bash
sudo apt install certbot python3-certbot-nginx -y
sudo certbot --nginx -d api.example.com
sudo certbot renew --dry-run
curl -I https://api.example.com
```

---

## Segment 7: Final Verification and Troubleshooting (7 minutes)

### What to Show
- Run through the deployment checklist on screen
- Show `systemctl status nginx` and `pm2 status` side by side
- Demonstrate troubleshooting: stop PM2, show 502 error, restart PM2
- Show how to check logs at each layer (Nginx logs, PM2 logs)
- Simulate a reboot: `sudo reboot`, reconnect, verify everything came back

### What to Explain
- Debug from the inside out: app first, then Nginx, then SSL
- 502 Bad Gateway = Nginx cannot reach your app (PM2 is down or wrong port)
- 504 Gateway Timeout = app is too slow to respond
- Always check `pm2 logs` first — most issues are application errors

### Demo Commands
```bash
# Verify everything
systemctl status nginx
pm2 status
curl -I https://api.example.com

# Troubleshooting demo
pm2 stop express-api
curl https://api.example.com  # 502!
pm2 start express-api
curl https://api.example.com  # 200!

# Reboot test
sudo reboot
# Reconnect after 30 seconds
pm2 status  # Should be running!
```

---

## Segment 8: Recap (2 minutes)

### What to Show
- Architecture diagram one more time

### What to Explain
- Recap the full flow: Node.js (NVM) -> PM2 (process manager) -> Nginx (reverse proxy) -> SSL (Certbot)
- "You just deployed a production application — the same way real companies do it"
- Next lesson: CI/CD with GitHub Actions — automating this deployment

---

## Production Notes

- **Pre-recording**: Have a VPS ready with SSH access, domain pointed to VPS IP, DNS propagated
- **Screen layout**: Terminal full screen, split with browser for SSL verification
- **Font size**: 18px minimum
- **Pause points**: After PM2 start (verify curl works), after Nginx config (verify domain works), after SSL (verify HTTPS)
- **Backup plan**: Have a pre-deployed version ready in case install issues arise during recording
- **Common issues**: DNS not propagated (Certbot will fail), port 80/443 blocked by UFW, NVM not loaded in new shell
