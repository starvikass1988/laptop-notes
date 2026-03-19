# Recording Guide: Lesson 50 — Capstone Part 3: Monitoring and Hardening

## Total Estimated Time: 60–70 minutes

---

## Segment 1: Introduction (4 minutes)

### What to Show
- Production readiness mindmap on screen
- Title: "Capstone Part 3: Monitoring and Hardening"

### What to Explain
- "Part 1: built infrastructure. Part 2: automated deployment. Part 3: protecting it all."
- Deployed vs production-ready: "Would you trust this system at 3 AM on a Friday?"
- Walk through the mindmap branches: backups, monitoring, security, maintenance, documentation
- "By the end of this lesson, you will have a server you can confidently hand to a team"

### Key Talking Points
- "This is the final lesson of the course — everything comes together"
- "The skills in this lesson are what get you promoted from junior to mid-level"

---

## Segment 2: Automated Backups (12 minutes)

### What to Show
- Write the backup script from scratch on the VPS
- Execute it manually, show the output
- Show backup files created in /backups/
- Show database dump size and file backup size
- Set up cron job for daily execution at 2 AM
- Write the restore test script
- Execute the restore test — show it creating test DB, verifying, cleaning up
- Show cron entry for monthly restore test

### What to Explain
- `set -euo pipefail` — fail immediately on any error
- Database dump with pg_dump in custom format — compressed and flexible
- File backup excluding node_modules and .git — only source code
- Rotation: keep 7 daily, 4 weekly — prevents disk from filling up
- Restore testing: "The backup you never tested is the backup that will fail"
- Cron timing: 2 AM for backup, 4 AM for restore test (when traffic is lowest)

### Demo Commands
```bash
sudo nano /usr/local/bin/fullstack-backup.sh
sudo chmod +x /usr/local/bin/fullstack-backup.sh
sudo /usr/local/bin/fullstack-backup.sh
ls -la /backups/db/ /backups/daily/
sudo crontab -e
```

---

## Segment 3: Log Rotation (8 minutes)

### What to Show
- Show current log sizes: `ls -la /var/log/pm2/`
- Create logrotate config for the application
- Test with `logrotate --debug`
- Install PM2 logrotate module
- Configure PM2 logrotate settings
- Show the settings with `pm2 conf pm2-logrotate`

### What to Explain
- Without log rotation, logs grow forever and eventually fill the disk
- logrotate: daily rotation, keep 14 days, compress old files
- `postrotate` runs `pm2 reloadLogs` — tells PM2 to open new log files
- PM2's own logrotate module handles PM2-specific log management
- "I have seen servers crash because logs consumed 100% of disk space"

### Demo Commands
```bash
ls -lh /var/log/pm2/
sudo nano /etc/logrotate.d/fullstack-app
sudo logrotate --debug /etc/logrotate.d/fullstack-app
pm2 install pm2-logrotate
pm2 set pm2-logrotate:max_size 10M
pm2 set pm2-logrotate:retain 7
```

---

## Segment 4: Health Check Monitoring (8 minutes)

### What to Show
- Write the health check script
- Make it executable, run it manually
- Show it detecting a healthy app
- Stop PM2, run health check — show it detecting failure and auto-restarting
- Set up cron for every 5 minutes
- Mention external monitoring services (UptimeRobot, Better Uptime)
- Show setting up UptimeRobot in browser (brief)

### What to Explain
- Local health check: catches app crashes, auto-restarts
- Retry logic: do not alert on a single failed check (could be temporary)
- External monitoring: catches server-level failures (network, hardware)
- "Two layers: local catches app issues, external catches everything else"
- Slack/email alerts: uncomment the webhook line for production use

### Demo Commands
```bash
sudo nano /usr/local/bin/health-check.sh
sudo chmod +x /usr/local/bin/health-check.sh
/usr/local/bin/health-check.sh
pm2 stop fullstack-api
/usr/local/bin/health-check.sh  # Watch it detect and restart
pm2 status  # Back online!
```

---

## Segment 5: Server Status Dashboard (5 minutes)

### What to Show
- Write the server-status.sh script
- Run it — show the full output
- Walk through each section: services, resources, health, backups, SSL

### What to Explain
- One command to see everything about your server
- Use this when you SSH in to check on things
- Shows services, CPU/memory/disk, health check, backup age, SSL expiry
- "This is your morning dashboard — run it when you start your day"

---

## Segment 6: UFW Audit and SSH Hardening (10 minutes)

### What to Show
- `sudo ufw status verbose` — review each rule
- Walk through the audit checklist
- Open `/etc/ssh/sshd_config` — show and explain key settings
- Set PermitRootLogin no, PasswordAuthentication no, MaxAuthTries 3
- Test config: `sudo sshd -t`
- Restart SSH: `sudo systemctl restart sshd`
- Install fail2ban, create jail.local config
- `sudo fail2ban-client status sshd` — show banned IPs

### What to Explain
- UFW audit: verify only necessary ports are open, PostgreSQL is NOT exposed
- SSH hardening: disable root login and password auth — keys only
- "If password auth is enabled, bots will brute-force it 24/7"
- fail2ban: automatically bans IPs that fail login too many times
- "Three changes: no root, no passwords, fail2ban — blocks 99% of SSH attacks"

### Demo Commands
```bash
sudo ufw status verbose
sudo nano /etc/ssh/sshd_config
sudo sshd -t
sudo systemctl restart sshd
sudo apt install fail2ban -y
sudo nano /etc/fail2ban/jail.local
sudo systemctl enable fail2ban
sudo systemctl start fail2ban
sudo fail2ban-client status sshd
```

---

## Segment 7: Security Audit (8 minutes)

### What to Show
- Run `npm audit` in the backend directory
- Check security headers with curl
- Verify SSL certificate details
- Check file permissions on sensitive files
- Verify no .env files in the app directory
- Enable unattended-upgrades for automatic security updates

### What to Explain
- `npm audit`: checks for known vulnerabilities in dependencies
- Security headers: verified by curl — should see all 6 headers
- SSL: check expiry date, verify auto-renewal
- File permissions: environment file must be 640, SSH keys must be 600
- Unattended upgrades: automatic security patches — critical for production

### Demo Commands
```bash
cd /var/www/fullstack-app/backend && npm audit
curl -sI https://app.example.com | grep -i "x-frame\|x-content\|strict-transport"
sudo certbot certificates
ls -la /etc/fullstack-app/env
sudo apt install unattended-upgrades -y
```

---

## Segment 8: Production Checklist Review (5 minutes)

### What to Show
- Display the complete production checklist on screen
- Check off each item as you verify it
- Highlight any items that are critical vs nice-to-have

### What to Explain
- Walk through each section: Infrastructure, Firewall, SSH, Application, Database, Web Server, CI/CD, Backups, Monitoring, Maintenance
- "This checklist is your standard — review it before every deployment, after every incident"
- Share the disaster recovery runbook — "print this and tape it to your wall"

---

## Segment 9: Course Recap and What is Next (5 minutes)

### What to Show
- Summary of all three capstone parts
- Architecture diagram one final time

### What to Explain
- Part 1: Built infrastructure from a bare server
- Part 2: Automated deployment with CI/CD and rollback
- Part 3: Hardened with backups, monitoring, security, and documentation
- "You can now take ANY application and deploy it to production on Linux"
- Course journey recap: from basic commands to production-ready infrastructure
- Where to go from here: Docker deep dive, Kubernetes, Terraform, cloud providers
- "The Linux foundation you have built applies everywhere — cloud, containers, on-prem"

### Closing Statement
- "You started this course learning how to list files with ls. You are ending it with a production-grade, automatically deployed, monitored, backed up, and hardened application running on Linux. That is a DevOps engineer."

---

## Production Notes

- **Pre-recording prep**: VPS from Parts 1 and 2 fully working with CI/CD pipeline
- **Screen layout**: Terminal full screen for most segments, browser for UptimeRobot setup
- **Font size**: 18px minimum
- **Pause points**: After backup script runs, after health check catches a failure, after fail2ban shows banned IPs
- **Energy level**: This is the final lesson — end on a high note, especially in the recap
- **Common issues**: logrotate syntax, fail2ban not starting (check jail.local syntax), npm audit showing results that need manual review
- **Time management**: The checklist review can run long — keep it focused, do not re-demonstrate everything
- **Final moment**: Consider showing the server-status.sh output one last time as a "everything is green" moment before closing
