# Recording Guide: Lesson 32 - VPS Security Hardening

## Total Estimated Time: 50-60 minutes

---

## Segment 1: Introduction - Why Security Matters (5 minutes)

### What to Show
- Open a fresh VPS and immediately run: `cat /var/log/auth.log | tail -50`
- Show the failed login attempts that are already happening on a new server
- Display the security layers diagram from the lesson

### What to Explain
- Every public-facing server is under constant automated attack
- Show real numbers: how many failed attempts per hour on an average VPS
- Tell the Golconda/Jaisalmer Fort story - layered defense
- Preview the four layers we will build today

### Talking Points
- "Within minutes of deploying a VPS, bots are already knocking on your door"
- Security is not a feature you add later; it is the foundation you start with
- Each layer makes the attacker's job exponentially harder

---

## Segment 2: SSH Hardening (15 minutes)

### What to Show
- Create a new user with sudo access
- Generate SSH keys on local machine
- Copy keys to server with `ssh-copy-id`
- Edit `/etc/ssh/sshd_config` line by line
- Test config with `sshd -t`
- Restart SSH and test new connection

### What to Explain
- Why root login must be disabled (it is the #1 targeted username)
- How SSH key authentication works vs passwords
- Why Ed25519 is preferred over RSA
- Walk through each sshd_config change and explain WHY
- The critical importance of testing before closing your session

### Demo Steps
1. SSH into fresh VPS as root
2. `adduser devops` and `usermod -aG sudo devops`
3. On local machine: `ssh-keygen -t ed25519`
4. `ssh-copy-id devops@server`
5. Test `ssh devops@server` works
6. Edit sshd_config - go through each line
7. `sudo sshd -t` to validate
8. Open a NEW terminal, test SSH on new port
9. Only after confirming, close the root session
10. Try SSH as root - show it is denied

### CRITICAL WARNING
- Demonstrate: "If I restart SSH and close this terminal before testing, I could lock myself out permanently"
- Always keep one session open while testing changes

---

## Segment 3: UFW Firewall (10 minutes)

### What to Show
- Install and configure UFW
- Set default deny/allow policies
- Add rules for SSH (custom port), HTTP, HTTPS
- Enable the firewall
- Show `ufw status verbose`

### What to Explain
- Default deny incoming = whitelist approach (safest)
- Why you MUST allow your SSH port BEFORE enabling the firewall
- The difference between `allow` and `limit`
- Rate limiting on SSH port for extra protection
- How to delete rules if you make a mistake

### Demo Steps
1. `sudo ufw default deny incoming`
2. `sudo ufw default allow outgoing`
3. `sudo ufw allow 2222/tcp` (SSH port)
4. `sudo ufw allow 80/tcp` and `443/tcp`
5. `sudo ufw enable`
6. Show status with `sudo ufw status verbose`
7. Try connecting on the old port 22 - show it is blocked
8. Show `sudo ufw limit 2222/tcp` for rate limiting

---

## Segment 4: fail2ban (12 minutes)

### What to Show
- Install fail2ban
- Create `/etc/fail2ban/jail.local` (never edit jail.conf)
- Configure the SSH jail with custom port
- Start and enable the service
- Show fail2ban-client commands

### What to Explain
- How fail2ban works: monitors logs, detects patterns, bans IPs
- Show the Mermaid diagram of the fail2ban workflow
- Walk through each configuration option: bantime, findtime, maxretry
- Why we use `banaction = ufw` to integrate with our firewall
- The difference between jail.conf (defaults) and jail.local (overrides)

### Demo Steps
1. `sudo apt install fail2ban -y`
2. Create jail.local with SSH jail configuration
3. `sudo systemctl start fail2ban && sudo systemctl enable fail2ban`
4. `sudo fail2ban-client status` - show active jails
5. `sudo fail2ban-client status sshd` - show SSH jail details
6. Demonstrate: try to SSH with wrong password 3 times from another IP
7. Show the ban in `fail2ban-client status sshd`
8. Unban with `sudo fail2ban-client set sshd unbanip <ip>`

---

## Segment 5: Unattended Upgrades (8 minutes)

### What to Show
- Install unattended-upgrades
- Edit the configuration files
- Run a dry run
- Show the logs

### What to Explain
- Most breaches exploit KNOWN vulnerabilities with available patches
- The server was simply never updated
- What "unattended" means: security patches auto-install
- The auto-reboot option: why it matters for kernel updates
- Package blacklist: when you might NOT want auto-updates (database servers)

### Demo Steps
1. `sudo apt install unattended-upgrades apt-listchanges -y`
2. `sudo dpkg-reconfigure -plow unattended-upgrades`
3. Edit 50unattended-upgrades - show key settings
4. Edit 20auto-upgrades - show frequency settings
5. Run `sudo unattended-upgrades --dry-run --debug`
6. Show the log: `cat /var/log/unattended-upgrades/unattended-upgrades.log`

---

## Segment 6: Additional Hardening and Audit (7 minutes)

### What to Show
- Disable unused services
- Set kernel security parameters
- Show the security audit checklist
- Run the automated hardening script (briefly)

### What to Explain
- Principle of least privilege: disable what you do not use
- Kernel parameters that prevent common network attacks
- The login banner: legal and psychological deterrent
- The automated script: how to codify security practices

### Demo Steps
1. List running services: `systemctl list-units --type=service --state=running`
2. Identify and disable unused ones
3. Show the sysctl security parameters
4. Apply with `sudo sysctl --system`
5. Briefly show the automated hardening script

---

## Segment 7: Wrap-Up and Verification (3 minutes)

### What to Show
- Final security status overview
- Run through the audit checklist on screen

### What to Explain
- Recap all four layers: SSH, Firewall, fail2ban, Auto-updates
- Remind students: test before you lock yourself out
- Next lesson: we install and configure Nginx

### Quick Verification Commands
```bash
sudo sshd -t                           # SSH config valid
sudo ufw status                         # Firewall active
sudo fail2ban-client status             # fail2ban running
sudo unattended-upgrades --dry-run      # Auto-updates working
```

---

## Technical Setup Notes

- Use a fresh VPS (DigitalOcean, Linode, or AWS) for this demo
- Have two terminals open: one for making changes, one for testing
- Keep the root session open until the very end as a safety net
- Have the server's console access ready in case of lockout
- Test all commands before recording

## Common Recording Mistakes to Avoid

- Never close your SSH session before testing the new connection
- Always run `sshd -t` before restarting SSH
- Do not forget to allow the new SSH port in UFW before enabling it
- Speak slowly when editing config files - students need to follow along
- Show the "wrong way" first (default config) then the "right way" (hardened)
