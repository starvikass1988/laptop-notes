# Recording Guide: Lesson 40 - Lab: Server Administration

## Total Estimated Time: 60-75 minutes

---

## Segment 1: Lab Introduction (3 minutes)

### What to Show
- Display the lab overview diagram
- Show the complete lab checklist

### What to Explain
- This is the capstone lab for this section: everything comes together
- We are provisioning a production-ready server from scratch
- Four parts: security, database, logs, monitoring
- In real work, you do all of this when setting up any new server

### Talking Points
- "This is what you do on Day 1 of every new server"
- "By the end, you will have a fully hardened, backed-up, monitored server"
- "This is the baseline before any application is deployed"

---

## Segment 2: Security Hardening (15 minutes)

### What to Show
- Start with a fresh VPS
- Walk through each hardening step
- Show the verification checkpoint at the end

### What to Explain
- System update first, always
- Creating the non-root user
- SSH key setup and hardening (quick recap from Lesson 32)
- UFW firewall with specific rules
- fail2ban for SSH protection
- Unattended upgrades

### Demo Steps
1. `sudo apt update && sudo apt upgrade -y`
2. Install essential tools in one command
3. `sudo adduser devops && sudo usermod -aG sudo devops`
4. Set up SSH key (show ssh-copy-id)
5. Edit sshd_config - go through each change quickly (this is a review)
6. `sudo sshd -t` - test before restarting
7. Open new terminal, test connection on port 2222
8. Configure UFW - show each rule
9. `sudo ufw enable && sudo ufw status verbose`
10. Configure fail2ban jail.local
11. Start and verify fail2ban
12. Enable unattended upgrades
13. Run verification checkpoint script

### Pacing Note
- Move quickly through this section since it is a review of Lesson 32
- Focus on the order of operations, not explaining each concept again

---

## Segment 3: PostgreSQL Setup (15 minutes)

### What to Show
- Install PostgreSQL
- Create database, users, and tables
- Configure pg_hba.conf
- Set up automated backups

### What to Explain
- Quick install and verification
- Creating users with appropriate privileges (appuser vs readonly)
- Grant statements: what each one does
- pg_hba.conf configuration with restrictive rules
- The backup script: how it iterates databases and handles retention
- Scheduling the backup with cron

### Demo Steps
1. `sudo apt install postgresql postgresql-contrib -y`
2. `sudo systemctl status postgresql`
3. Enter psql: `sudo -u postgres psql`
4. Create users and database (use SQL from the lesson)
5. Create tables and insert sample data
6. Exit psql, edit pg_hba.conf
7. Add restrictive rules
8. `sudo systemctl reload postgresql`
9. Test connection: `psql -U appuser -d myapp -h 127.0.0.1`
10. Create backup directory and script
11. Run backup: `sudo /usr/local/bin/pg-backup.sh`
12. Show backup file: `ls -la /var/backups/postgresql/`
13. Add to crontab
14. Run verification checkpoint

---

## Segment 4: Log Management (10 minutes)

### What to Show
- Create logrotate configs
- Set journal limits
- Create the log analysis script
- Test logrotate

### What to Explain
- Why we need custom logrotate for each application
- Journal size limits prevent disk exhaustion
- The log report script: what it checks and reports
- Testing logrotate before trusting it

### Demo Steps
1. Create /var/log/myapp/ directory
2. Write the myapp logrotate config
3. Edit journald.conf for size limits
4. Restart journald, verify with `journalctl --disk-usage`
5. Create the log-report.sh script
6. Run it: `sudo /usr/local/bin/log-report.sh`
7. Generate sample log data
8. Test logrotate dry run: `sudo logrotate -d /etc/logrotate.d/myapp`
9. Force rotation: `sudo logrotate -f /etc/logrotate.d/myapp`
10. Show rotated files

---

## Segment 5: Monitoring Setup (10 minutes)

### What to Show
- Create the health check script
- Create the baseline recorder
- Set up all cron jobs
- Run everything and show output

### What to Explain
- The health check covers: load, memory, disk, services, database, backups
- Exit codes: 0 = healthy, 1 = alerts found
- Baseline recording captures system state for comparison
- Cron schedule: health check every 15 min, daily report at 7 AM, backup at 2 AM

### Demo Steps
1. Create server-health.sh
2. Run it: `sudo /usr/local/bin/server-health.sh`
3. Show all checks passing
4. Stop nginx to trigger an alert: `sudo systemctl stop nginx`
5. Run health check again - show the alert
6. Start nginx back: `sudo systemctl start nginx`
7. Create baseline recorder script
8. Run it: `sudo /usr/local/bin/record-baseline.sh`
9. Show the baseline file
10. Set up all cron jobs
11. `sudo crontab -l` - show the complete schedule

---

## Segment 6: Final Verification and Wrap-Up (7 minutes)

### What to Show
- Run the final audit script
- Walk through the lab checklist
- Show a summary of everything that was set up

### What to Explain
- Walk through the final audit output
- Review the checklist: every box should be checked
- This is the baseline for any production server
- In practice, you would automate this with Ansible or a shell script

### Demo Steps
1. Run the final audit script
2. Go through each section of the output
3. Show the crontab with all scheduled jobs
4. Quick recap: "We have SSH hardened, firewall active, intrusion detection, auto-updates, database with backups, log rotation, and health monitoring"
5. Mention: this could be an Ansible playbook or a setup script for new servers

### Homework
- Set up a fresh VPS and complete this entire lab from memory
- Time yourself - aim to complete in under 30 minutes
- Add email notifications to the health check script
- Write a single setup script that automates all of these steps

---

## Technical Setup Notes

- Use a completely fresh Ubuntu VPS for this recording
- Have two terminal windows: one SSH session for work, one for verification/testing
- Pre-test all scripts before recording to avoid errors
- Keep the lesson file open for reference on SQL commands and config snippets
- Have the backup and monitoring scripts ready to paste (explain as you paste)
- Allow 75 minutes total - this is a dense lab

## Common Recording Mistakes to Avoid

- Do NOT close your SSH session before testing the new port and key
- Always `sshd -t` before restarting SSH
- Always allow the SSH port in UFW BEFORE enabling the firewall
- Remember to reload (not restart) after pg_hba.conf changes
- Test the database backup by actually running the script
- Run the health check with a service stopped to show it catches problems
- When editing crontab, pause to explain each cron schedule
- This is a long lab - maintain energy and pacing throughout

## Screen Layout Suggestion

- Left side: terminal for running commands
- Right side: lesson file for reference (or a notes window)
- Switch to a single full-screen terminal when showing output
