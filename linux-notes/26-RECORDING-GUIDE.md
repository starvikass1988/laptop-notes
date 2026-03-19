# Recording Guide: Lesson 26 — Lab: SSH and Firewall

## Total Estimated Time: 60-75 minutes

---

## Segment 1: Lab Introduction and Prerequisites (3-4 minutes)

### What to Show
- Two terminals open: one for local machine, one already connected to VPS
- Verify prerequisites: SSH access, ufw installed, rsync installed

### What to Explain
- This lab covers everything from lessons 24 and 25 hands-on
- Students need: local machine terminal, VPS with password access (we'll switch to keys)
- Emphasize: keep a backup SSH session open when modifying SSH/firewall
- Walk through what we'll build: keys, config, firewall, rsync, tunnels, hardening

---

## Segment 2: Exercise 1 — Generate SSH Key Pair (5-7 minutes)

### What to Show
- `ls -la ~/.ssh/` — check existing keys
- `ssh-keygen -t ed25519 -C "demo@example.com"` — walk through every prompt
- Show both generated files
- `cat ~/.ssh/id_ed25519.pub` — display the public key
- `ssh-keygen -l -f ~/.ssh/id_ed25519.pub` — fingerprint

### What to Explain
- Ed25519 is the modern standard
- Passphrase adds security to the key file itself
- The public key is one line — this goes on servers
- The private key stays on YOUR machine ONLY
- Verify permissions are correct (600 for private, 644 for public)

### Key Points to Hit
- Students should generate their own key NOW
- Passphrase is recommended but we'll address convenience with ssh-agent later

---

## Segment 3: Exercise 2 — Deploy Key to Server (5-7 minutes)

### What to Show
- `ssh-copy-id -i ~/.ssh/id_ed25519.pub user@VPS_IP` — type password one last time
- `ssh user@VPS_IP` — demonstrate passwordless login
- On server: `cat ~/.ssh/authorized_keys` — show the key is there
- On server: `ls -la ~/.ssh/` — verify permissions
- `ssh -v user@VPS_IP` — show verbose output confirming key auth

### What to Explain
- ssh-copy-id automates the process of adding your key to authorized_keys
- This is the last time you'll type a password for this server
- Walk through what ssh-copy-id does behind the scenes
- If it doesn't work: check permissions (most common issue)
- The verbose flag shows exactly what key is being offered

### Key Points to Hit
- If key auth fails, check permissions first
- Show the manual method too (cat | ssh ... >> authorized_keys)

---

## Segment 4: Exercise 3 — SSH Config File (6-8 minutes)

### What to Show
- Create `~/.ssh/config` live in the terminal
- Add the Host entry for the VPS with all settings
- `chmod 600 ~/.ssh/config`
- `ssh my-vps` — demonstrate the alias works
- `scp /tmp/test.txt my-vps:/tmp/` — show scp uses the alias
- Add the wildcard Host * with ServerAliveInterval

### What to Explain
- The config file maps short aliases to full connection details
- Walk through each directive: Host, HostName, User, IdentityFile
- ServerAliveInterval prevents disconnections on idle sessions
- All SSH-based tools (scp, rsync, git) use this config
- This is a productivity multiplier — set it up on day one

### Key Points to Hit
- Permissions must be 600
- The wildcard Host * applies to all connections
- Demonstrate that scp works with the alias

---

## Segment 5: Exercise 4 — UFW Firewall Setup (8-10 minutes)

### What to Show
- `sudo ufw status` — inactive
- `sudo ufw default deny incoming` and `sudo ufw default allow outgoing`
- **CRITICAL**: `sudo ufw limit 22/tcp` — BEFORE enabling
- `sudo ufw allow 80/tcp` and `sudo ufw allow 443/tcp`
- `sudo ufw enable` — enable the firewall
- IMMEDIATELY: open second terminal, `ssh my-vps` — verify access
- `sudo ufw status verbose` — show the complete picture
- `sudo ufw logging on`

### What to Explain
- EMPHASIZE 3 TIMES: allow SSH BEFORE enabling
- Walk through each step and why
- Default deny incoming = closed by default (secure baseline)
- Rate limiting SSH = 6 connections per 30 seconds (stops brute force)
- Always test from a SECOND terminal after enabling
- If locked out: use VPS provider's web console to fix it

### Key Points to Hit
- Say "allow SSH before enable" multiple times
- Demonstrate the second-terminal safety practice
- Show verbose status to confirm everything

---

## Segment 6: Exercise 5 — rsync File Transfer (8-10 minutes)

### What to Show
- Create the test directory structure from the exercise
- `rsync -avzn` — dry run first
- `rsync -avzP` — actual transfer with progress
- Modify one file, re-sync — show delta transfer
- `rsync -avzP --exclude='*.log'` — exclusions
- Trailing slash demonstration: with and without

### What to Explain
- Dry run (-n) shows what WOULD happen without doing it
- Progress (-P) shows transfer progress and enables resume
- Delta transfer: only changed bytes are sent — huge time saver
- Exclude patterns for logs, .git, node_modules, etc.
- THE TRAILING SLASH: most common rsync mistake. Demo it clearly.
- rsync uses your SSH config aliases automatically

### Key Points to Hit
- Always dry run before actual transfer (especially with --delete)
- Delta sync is why rsync beats scp for repeated transfers
- Trailing slash behavior — show both cases clearly

---

## Segment 7: Exercise 6 — SSH Tunneling (8-10 minutes)

### What to Show
- Start Python HTTP server on VPS: `python3 -m http.server 8888`
- Show that port 8888 is blocked by firewall: `curl --connect-timeout 3 http://VPS_IP:8888`
- Create tunnel: `ssh -L 9999:localhost:8888 my-vps`
- In another terminal: `curl http://localhost:9999` — it works!
- Kill the tunnel, create a background tunnel: `ssh -fN -L 9999:localhost:8888 my-vps`
- `ps aux | grep ssh` — find the background tunnel
- Clean up: kill the tunnel and the Python server

### What to Explain
- The service on port 8888 is NOT accessible from outside (firewall blocks it)
- The SSH tunnel creates an encrypted passage through the firewall
- Local port 9999 on YOUR machine maps to VPS localhost:8888
- This is how you access databases, admin panels, and internal services
- Background tunnels (-fN) for persistent access
- Real-world use: `ssh -L 5432:localhost:5432 db-server` for database access

### Key Points to Hit
- The tunnel bypasses the firewall through the allowed SSH port
- -fN for background tunnels is the production pattern
- Clean up tunnels when done

---

## Segment 8: Exercise 7 — SSH Hardening (8-10 minutes)

### What to Show
- `sudo cp /etc/ssh/sshd_config /etc/ssh/sshd_config.backup` — backup first!
- Edit sshd_config: disable PasswordAuthentication, disable PermitRootLogin
- `sudo sshd -t` — test the config
- `sudo systemctl restart sshd`
- IMMEDIATELY test in second terminal: `ssh my-vps` — works!
- Test password auth is disabled: `ssh -o PubkeyAuthentication=no user@VPS_IP` — fails!

### What to Explain
- ALWAYS backup the config before editing
- ALWAYS test config before restarting (`sshd -t`)
- ALWAYS keep a session open when restarting sshd
- PasswordAuthentication no = keys only (bots can't brute force)
- PermitRootLogin no = must use regular user + sudo
- If something goes wrong: restore backup from your open session

### Key Points to Hit
- Three safety rules: backup, test, keep session open
- Show that password auth is actually rejected after hardening
- If locked out, the backup file is your lifeline

---

## Segment 9: Exercise 8 — Security Audit and Wrap-Up (5-7 minutes)

### What to Show
- Create or paste the security audit script
- Run it and walk through each section of output
- Highlight: SSH config, firewall rules, listening services, authorized keys
- Save the report

### What to Explain
- This script automates the security checks you'd do manually
- Run it periodically or after any security-related changes
- Review each section: Is anything unexpected?
- This is your security baseline — save it for comparison

### Key Points to Hit
- Automation beats manual checking
- Regular audits catch configuration drift
- Preview: next lesson introduces bash scripting fundamentals

---

## Technical Requirements
- Local machine with terminal and SSH
- VPS with root/sudo access and password auth currently working
- At least one backup method to access VPS (provider web console) in case of lockout
- ufw, rsync installed on VPS
- Two terminal windows open simultaneously

## Common Mistakes to Avoid During Recording
- Actually getting locked out of the VPS — always keep a backup session
- Rushing through firewall enable without emphasizing the SSH-first rule
- Not showing the trailing slash rsync difference clearly
- Not demonstrating that password auth is actually disabled after hardening
- Forgetting to clean up the Python HTTP server and tunnel after Exercise 6
