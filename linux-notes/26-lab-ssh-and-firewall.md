# Lesson 26: Lab — SSH and Firewall

## Topic
HANDS-ON LAB: Set up SSH key-based authentication, configure the SSH config file, harden your server with UFW, transfer files with rsync, and create an SSH tunnel — all on your own VPS.

---

## WHY THIS MATTERS

Reading about SSH and firewalls is one thing. Configuring them yourself, making mistakes, and fixing them builds the muscle memory that will save you during real incidents. This lab takes you through the complete workflow: generating keys, deploying them, creating shortcuts, locking down your server, and using advanced features. By the end, your VPS will be hardened and your SSH workflow will be effortless.

---

## Lab Prerequisites

```bash
# You need:
# 1. Your LOCAL machine (laptop/desktop) with a terminal
# 2. A VPS with root/sudo access (currently using password authentication)
# 3. SSH client installed on your local machine
# 4. Current password-based SSH access working

# On your VPS, ensure these are installed:
sudo apt update
sudo apt install -y ufw rsync
```

---

## Exercise 1: Generate SSH Key Pair

### Objective
Create a secure Ed25519 SSH key pair on your LOCAL machine.

### Steps (Run on YOUR LOCAL machine)

```bash
# Step 1: Check for existing keys
ls -la ~/.ssh/

# If you see id_ed25519 and id_ed25519.pub, you already have a key.
# You can use it or create a new one with a different name.
```

```bash
# Step 2: Generate a new key pair
ssh-keygen -t ed25519 -C "yourname@youremail.com"

# When prompted:
# File: Press Enter for default (~/.ssh/id_ed25519)
#   OR specify a custom path: ~/.ssh/devops_key
# Passphrase: Type a strong passphrase (RECOMMENDED)
# Confirm: Type it again
```

```bash
# Step 3: Verify the key was created
ls -la ~/.ssh/
# You should see:
# -rw-------  id_ed25519        (private key — 600 permissions)
# -rw-r--r--  id_ed25519.pub    (public key — 644 permissions)
```

```bash
# Step 4: View your public key
cat ~/.ssh/id_ed25519.pub
# Output: ssh-ed25519 AAAAC3... yourname@youremail.com

# This is what goes on the server. Copy this entire line.
```

```bash
# Step 5: Check the fingerprint
ssh-keygen -l -f ~/.ssh/id_ed25519.pub
```

### Verification
- You have two files: id_ed25519 (private) and id_ed25519.pub (public)
- Private key permissions are 600
- You can display your public key

---

## Exercise 2: Deploy Key to Server

### Objective
Copy your public key to the VPS and verify key-based authentication works.

### Steps (Run on YOUR LOCAL machine)

```bash
# Method 1: Using ssh-copy-id (easiest)
ssh-copy-id -i ~/.ssh/id_ed25519.pub user@YOUR_VPS_IP

# Enter your password when prompted — this is the LAST time you'll need it!
# Output: Number of key(s) added: 1
```

```bash
# Method 2: Manual method (if ssh-copy-id unavailable)
cat ~/.ssh/id_ed25519.pub | ssh user@YOUR_VPS_IP \
    "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
```

```bash
# Step 2: Test key-based login
ssh user@YOUR_VPS_IP
# Should connect WITHOUT asking for password
# (May ask for key passphrase if you set one)
```

```bash
# Step 3: Verify on the server
# While connected to your VPS:
cat ~/.ssh/authorized_keys
# You should see your public key listed

ls -la ~/.ssh/
# drwx------  .ssh               (700)
# -rw-------  authorized_keys    (600)
```

### Verification
- `ssh user@YOUR_VPS_IP` connects without a password prompt
- authorized_keys on the server contains your public key
- Permissions are correct (700 for .ssh, 600 for authorized_keys)

### Troubleshooting
```bash
# If key auth doesn't work:
ssh -v user@YOUR_VPS_IP 2>&1 | grep -i "auth\|key\|offer"
# Look for: "Offering public key" and "Server accepts key"

# Check permissions on server:
ls -la ~/.ssh/
ls -la ~/.ssh/authorized_keys
# Fix: chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys
```

---

## Exercise 3: Set Up SSH Config

### Objective
Create an SSH config file for quick, alias-based connections.

### Steps (Run on YOUR LOCAL machine)

```bash
# Step 1: Create or edit the config file
nano ~/.ssh/config
# Or use your preferred editor: vim, code, etc.
```

```bash
# Step 2: Add your VPS configuration
# Paste this (modify with your details):

Host my-vps
    HostName YOUR_VPS_IP
    User your_username
    IdentityFile ~/.ssh/id_ed25519
    ServerAliveInterval 60
    ServerAliveCountMax 3

# If you have a second server, add it:
Host staging
    HostName STAGING_IP
    User deploy
    IdentityFile ~/.ssh/id_ed25519

# Wildcard defaults for all connections:
Host *
    AddKeysToAgent yes
    ServerAliveInterval 60
```

```bash
# Step 3: Set correct permissions
chmod 600 ~/.ssh/config
```

```bash
# Step 4: Test the alias
ssh my-vps
# Should connect using all the settings from the config
```

```bash
# Step 5: Test that scp and rsync use the alias too
echo "Config test successful" > /tmp/test-config.txt
scp /tmp/test-config.txt my-vps:/tmp/
ssh my-vps "cat /tmp/test-config.txt"
# Should output: Config test successful
```

### Verification
- `ssh my-vps` connects to your server (no IP, no username, no flags needed)
- scp works with the alias
- Config file has 600 permissions

---

## Exercise 4: UFW Firewall Setup

### Objective
Configure a secure firewall on your VPS that allows only necessary services.

### Steps (Run on YOUR VPS)

```bash
# Step 1: Check current UFW status
sudo ufw status
# Should show: Status: inactive
```

```bash
# Step 2: Set default policies
sudo ufw default deny incoming
sudo ufw default allow outgoing
```

```bash
# CRITICAL STEP 3: Allow SSH with rate limiting BEFORE enabling
sudo ufw limit 22/tcp

# Verify SSH is allowed:
sudo ufw status
# Should show the SSH limit rule

# SAFETY: Keep your CURRENT SSH session open.
# Open a SECOND terminal to test after enabling.
```

```bash
# Step 4: Allow web traffic (if running a web server)
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
```

```bash
# Step 5: Enable the firewall
sudo ufw enable
# Type 'y' to confirm

# IMMEDIATELY test in your SECOND terminal:
ssh my-vps
# If this works, you're safe!
```

```bash
# Step 6: Verify the full configuration
sudo ufw status verbose

# Expected output:
# Status: active
# Logging: on (low)
# Default: deny (incoming), allow (outgoing), disabled (routed)
#
# To                         Action      From
# --                         ------      ----
# 22/tcp                     LIMIT       Anywhere
# 80/tcp                     ALLOW       Anywhere
# 443/tcp                    ALLOW       Anywhere
# 22/tcp (v6)                LIMIT       Anywhere (v6)
# 80/tcp (v6)                ALLOW       Anywhere (v6)
# 443/tcp (v6)               ALLOW       Anywhere (v6)
```

```bash
# Step 7: Enable logging
sudo ufw logging on
```

### Verification
- `sudo ufw status verbose` shows active with deny incoming / allow outgoing
- SSH is rate-limited (LIMIT, not just ALLOW)
- HTTP/HTTPS are allowed
- You can still SSH in from a new session

### Safety Check
```bash
# From a NEW terminal on your local machine:
ssh my-vps
# Must work! If not, you may need to use your VPS provider's console to fix it.
```

---

## Exercise 5: File Transfer with rsync

### Objective
Transfer files and directories between your local machine and VPS using rsync.

### Steps (Run on YOUR LOCAL machine)

```bash
# Step 1: Create a test project directory
mkdir -p /tmp/rsync-lab/project/{src,config,logs}
echo "main application" > /tmp/rsync-lab/project/src/app.py
echo "database config" > /tmp/rsync-lab/project/config/db.conf
echo "app config" > /tmp/rsync-lab/project/config/app.conf
echo "debug log content" > /tmp/rsync-lab/project/logs/debug.log
echo "error log content" > /tmp/rsync-lab/project/logs/error.log
echo "README" > /tmp/rsync-lab/project/README.md
```

```bash
# Step 2: Dry run first (see what WOULD happen)
rsync -avzn /tmp/rsync-lab/project/ my-vps:/tmp/rsync-test/

# Note the trailing slash on source!
# -n means dry run (no actual transfer)
# Review the output — does it look right?
```

```bash
# Step 3: Actual transfer
rsync -avzP /tmp/rsync-lab/project/ my-vps:/tmp/rsync-test/

# Output shows each file transferred with progress
```

```bash
# Step 4: Verify on server
ssh my-vps "ls -laR /tmp/rsync-test/"
```

```bash
# Step 5: Modify a single file and re-sync
echo "updated application code" > /tmp/rsync-lab/project/src/app.py
rsync -avzP /tmp/rsync-lab/project/ my-vps:/tmp/rsync-test/

# Notice: only the changed file is transferred!
# This is the delta sync in action.
```

```bash
# Step 6: Sync with exclusions
rsync -avzP --exclude='*.log' --exclude='README.md' \
    /tmp/rsync-lab/project/ my-vps:/tmp/rsync-test-clean/

# Verify no logs were copied:
ssh my-vps "ls /tmp/rsync-test-clean/logs/"
# Should be empty or directory not created
```

```bash
# Step 7: Sync from server to local (pull backup)
rsync -avzP my-vps:/etc/nginx/ /tmp/rsync-lab/nginx-backup/ 2>/dev/null || \
    echo "nginx not installed — that's OK, try another directory"

rsync -avzP my-vps:/etc/ssh/sshd_config /tmp/rsync-lab/sshd-backup/
```

```bash
# Step 8: Test the trailing slash difference
# WITH trailing slash: copies CONTENTS
rsync -avzn /tmp/rsync-lab/project/ my-vps:/tmp/test1/
# Creates: /tmp/test1/src/ /tmp/test1/config/ etc.

# WITHOUT trailing slash: copies DIRECTORY
rsync -avzn /tmp/rsync-lab/project my-vps:/tmp/test2/
# Creates: /tmp/test2/project/src/ /tmp/test2/project/config/ etc.
```

### Verification
- Files transferred successfully to VPS
- Delta sync only sends changed files
- Exclusions work correctly
- You understand the trailing slash difference

---

## Exercise 6: SSH Tunneling

### Objective
Create an SSH tunnel to access a remote service through your local machine.

### Steps

```bash
# Step 1: Start a simple HTTP server on the VPS (on a port NOT open in firewall)
ssh my-vps "python3 -m http.server 8888 --directory /tmp &"

# The firewall blocks port 8888 from outside — you can't access it directly
```

```bash
# Step 2: Verify the port is blocked from outside
curl --connect-timeout 3 http://YOUR_VPS_IP:8888
# Should timeout or refuse connection (firewall blocks it)
```

```bash
# Step 3: Create a local port forward (SSH tunnel)
ssh -L 9999:localhost:8888 my-vps

# This maps YOUR localhost:9999 → VPS localhost:8888
# Keep this session open!
```

```bash
# Step 4: In another terminal, access through the tunnel
curl http://localhost:9999
# Should return the directory listing from the Python server!
# You're accessing a firewalled port through the SSH tunnel.
```

```bash
# Step 5: Try a background tunnel
# First, exit the previous tunnel (Ctrl+C or exit)

ssh -fN -L 9999:localhost:8888 my-vps
# -f: background after authentication
# -N: no remote command

# Verify it's running
ps aux | grep "ssh -fN"

# Test it still works
curl http://localhost:9999
```

```bash
# Step 6: Clean up
# Find and kill the background tunnel
kill $(ps aux | grep "ssh -fN" | grep -v grep | awk '{print $2}')

# Clean up the Python server on VPS
ssh my-vps "pkill -f 'python3 -m http.server 8888'"
```

### Verification
- Direct access to VPS:8888 is blocked by firewall
- Through the SSH tunnel (localhost:9999), the service is accessible
- Background tunnels work with -fN flags

---

## Exercise 7: SSH Security Hardening

### Objective
Harden the SSH server configuration on your VPS.

### Steps (Run on YOUR VPS)

```bash
# SAFETY FIRST: Keep your current SSH session open.
# Open a SECOND session for testing.

# Step 1: Backup the SSH config
sudo cp /etc/ssh/sshd_config /etc/ssh/sshd_config.backup
```

```bash
# Step 2: Edit the SSH config
sudo nano /etc/ssh/sshd_config

# Make these changes (uncomment and modify as needed):

# Disable password authentication (keys only)
PasswordAuthentication no

# Disable root login
PermitRootLogin no

# Disable empty passwords
PermitEmptyPasswords no

# Set max authentication attempts
MaxAuthTries 3

# Set login grace time
LoginGraceTime 30

# Use only protocol 2
Protocol 2
```

```bash
# Step 3: Test the configuration (BEFORE restarting)
sudo sshd -t
# If no output → config is valid
# If errors → fix them before proceeding
```

```bash
# Step 4: Restart SSH
sudo systemctl restart sshd
```

```bash
# Step 5: TEST IMMEDIATELY in your SECOND terminal
ssh my-vps
# Must work!

# Test that password auth is disabled:
ssh -o PubkeyAuthentication=no user@YOUR_VPS_IP
# Should fail with: Permission denied (publickey)
# This confirms passwords are disabled!
```

```bash
# Step 6: If something went wrong, restore the backup
# In your STILL-OPEN original session:
sudo cp /etc/ssh/sshd_config.backup /etc/ssh/sshd_config
sudo systemctl restart sshd
```

### Verification
- SSH config test passes (`sshd -t` — no errors)
- Key-based login still works
- Password-based login is rejected
- Root login is disabled

---

## Exercise 8: Full Security Audit

### Objective
Combine all skills to audit and document your server's security posture.

### Steps (Run on YOUR VPS)

```bash
#!/bin/bash
# security-audit.sh

echo "============================================"
echo "   SECURITY AUDIT REPORT"
echo "   Date: $(date)"
echo "   Host: $(hostname)"
echo "============================================"
echo ""

echo "=== 1. SSH CONFIGURATION ==="
echo "PasswordAuthentication: $(grep -i 'PasswordAuthentication' /etc/ssh/sshd_config | grep -v '#' | tail -1)"
echo "PermitRootLogin: $(grep -i 'PermitRootLogin' /etc/ssh/sshd_config | grep -v '#' | tail -1)"
echo "SSH Port: $(grep -i '^Port' /etc/ssh/sshd_config 2>/dev/null || echo 'Default (22)')"
echo ""

echo "=== 2. FIREWALL STATUS ==="
sudo ufw status verbose
echo ""

echo "=== 3. LISTENING SERVICES ==="
echo "--- TCP ---"
sudo ss -tlnp
echo ""
echo "--- UDP ---"
sudo ss -ulnp
echo ""

echo "=== 4. AUTHORIZED SSH KEYS ==="
echo "Keys in authorized_keys: $(wc -l < ~/.ssh/authorized_keys 2>/dev/null || echo 'No file')"
cat ~/.ssh/authorized_keys 2>/dev/null | while read key; do
    echo "  - $(echo $key | awk '{print $NF}')"
done
echo ""

echo "=== 5. USERS WITH LOGIN SHELLS ==="
grep -v '/nologin\|/false' /etc/passwd | cut -d: -f1,7
echo ""

echo "=== 6. RECENT FAILED LOGIN ATTEMPTS ==="
sudo grep "Failed password" /var/log/auth.log 2>/dev/null | tail -5 || echo "No auth.log or no failures"
echo ""

echo "=== 7. RECENT SUCCESSFUL LOGINS ==="
last -5
echo ""

echo "============================================"
echo "   END OF SECURITY AUDIT"
echo "============================================"
```

```bash
# Run the audit
bash security-audit.sh | tee /tmp/security-audit-$(date +%Y%m%d).txt
```

### Verification
- Audit report generates without errors
- Password authentication is disabled
- Firewall is active with appropriate rules
- You can identify all listening services
- You know all authorized SSH keys on the server

---

## Lab Checklist

```
[ ] Exercise 1: Generated Ed25519 SSH key pair on local machine
[ ] Exercise 2: Deployed public key to VPS, passwordless login works
[ ] Exercise 3: SSH config file created with aliases, scp works with alias
[ ] Exercise 4: UFW enabled with deny-incoming, SSH rate-limited, HTTP/HTTPS allowed
[ ] Exercise 5: rsync file transfer works, delta sync demonstrated, exclusions tested
[ ] Exercise 6: SSH tunnel created, accessed firewalled service through tunnel
[ ] Exercise 7: SSH hardened (no passwords, no root login), verified both work/block
[ ] Exercise 8: Security audit script run, report generated
```

---

## Key Takeaways

1. **Key-based authentication is non-negotiable** — every production server should use keys, not passwords.

2. **The SSH config file transforms your workflow** — set it up once and every SSH-related tool benefits.

3. **Always test firewall changes from a second session** — never modify SSH/firewall with only one session open.

4. **UFW + SSH rate limiting is the minimum security baseline** — there is no excuse for a server without this.

5. **rsync's delta transfer saves bandwidth and time** — use it for deployments, backups, and file sync.

6. **SSH tunnels bypass firewalls by design** — use them to securely access internal services.

7. **Hardening is a process, not a one-time task** — run security audits regularly, review logs, update rules.

8. **Document your security configuration** — the audit script gives you a snapshot you can compare over time.
