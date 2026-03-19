# Lesson 32: VPS Security Hardening

## Topic
Securing a Linux VPS by disabling root SSH access, changing the default SSH port, installing and configuring fail2ban, and setting up unattended security upgrades.

---

## WHY THIS MATTERS

The moment you deploy a VPS with a public IP address, you are under attack. This is not an exaggeration. Within minutes of provisioning a new server, automated bots will begin probing your SSH port, trying thousands of username-password combinations per hour. Check any fresh server's auth log and you will see it: failed login attempts from IPs scattered across the globe.

Security hardening is not something you do after your application is "ready." It is the first thing you do when you get access to a server. A compromised server can be used to mine cryptocurrency, send spam, launch attacks on other servers, or steal data. Your reputation, your clients' data, and potentially your legal liability are all at stake.

This lesson covers the essential hardening steps that every DevOps engineer must perform on every server, every time.

---

## Story: Fort Defense - The Lessons of Golconda and Jaisalmer

In the Deccan plateau of India stands the Golconda Fort, once home to the famous Kohinoor diamond. For centuries, this fort was considered impregnable. Its defenses were layered:

- **Outer wall** with 87 semicircular bastions (like a firewall)
- **Acoustic warning system** where a clap at the main gate could be heard at the hilltop palace (like fail2ban alerting)
- **Multiple inner gates** with sharp turns to slow invaders (like SSH port changing and key authentication)
- **Secret water supply** that kept the fort self-sufficient during sieges (like unattended upgrades keeping defenses current)

Similarly, Jaisalmer Fort in Rajasthan, the "Golden Fort," was never conquered by direct assault. Its layered defenses -- the desert itself, the massive sandstone walls, the narrow winding approaches, and the vigilant sentries -- meant that attackers had to breach multiple layers to succeed.

Your VPS security works the same way. No single measure is enough. But layered together, SSH hardening, firewall rules, intrusion detection, and automatic updates create a defense that stops the vast majority of attacks cold.

Golconda eventually fell not because its walls were breached, but because a traitor opened a gate from inside. The lesson: even the best external defenses fail if you neglect internal security practices like strong passwords and principle of least privilege.

---

## Security Layers Overview

```mermaid
graph TD
    A[Internet / Attackers] --> B[SSH Hardening]
    B --> C[UFW Firewall]
    C --> D[fail2ban]
    D --> E[Unattended Upgrades]
    E --> F[Your Application / Data]

    B --> B1[Disable root login]
    B --> B2[Change SSH port]
    B --> B3[Key-only authentication]
    B --> B4[Connection timeouts]

    C --> C1[Allow only needed ports]
    C --> C2[Deny all other traffic]
    C --> C3[Rate limiting]

    D --> D1[Monitor auth logs]
    D --> D2[Ban repeat offenders]
    D --> D3[Email notifications]

    E --> E1[Auto-install security patches]
    E --> E2[Automatic reboot if needed]
    E --> E3[Email on updates]

    style A fill:#e74c3c,stroke:#c0392b,color:#fff
    style B fill:#3498db,stroke:#2980b9,color:#fff
    style C fill:#e67e22,stroke:#d35400,color:#fff
    style D fill:#9b59b6,stroke:#8e44ad,color:#fff
    style E fill:#2ecc71,stroke:#27ae60,color:#fff
    style F fill:#1abc9c,stroke:#16a085,color:#fff
```

---

## Layer 1: SSH Hardening

### Step 1: Create a Non-Root User with Sudo Access

```bash
# Log in as root (first and last time)
ssh root@your-server-ip

# Create a new user
adduser devops

# Add to sudo group
usermod -aG sudo devops

# Test sudo access (in another terminal)
ssh devops@your-server-ip
sudo whoami    # Should output: root
```

### Step 2: Set Up SSH Key Authentication

On your **local machine**:

```bash
# Generate SSH key pair (if you don't have one)
ssh-keygen -t ed25519 -C "your-email@example.com"
```

#### SYNTAX

```
ssh-keygen -t <algorithm> -C <comment> -f <output_file>
```

#### FLAGS

| Flag | Description |
|------|-------------|
| `-t ed25519` | Use Ed25519 algorithm (modern, fast, secure) |
| `-t rsa -b 4096` | Use RSA with 4096-bit key (compatible fallback) |
| `-C "comment"` | Attach a comment (usually your email) |
| `-f /path/to/key` | Specify output file path |
| `-N "passphrase"` | Set passphrase non-interactively |

Copy the key to the server:

```bash
# Copy your public key to the server
ssh-copy-id devops@your-server-ip

# Or manually:
cat ~/.ssh/id_ed25519.pub | ssh devops@your-server-ip "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys"
```

### Step 3: Harden the SSH Configuration

Edit `/etc/ssh/sshd_config`:

```bash
sudo nano /etc/ssh/sshd_config
```

Make these changes:

```ini
# ─── Change the default SSH port ─────────────────────────────────────────────
Port 2222

# ─── Disable root login ─────────────────────────────────────────────────────
PermitRootLogin no

# ─── Disable password authentication ─────────────────────────────────────────
PasswordAuthentication no

# ─── Only allow specific users ───────────────────────────────────────────────
AllowUsers devops

# ─── Disable empty passwords ─────────────────────────────────────────────────
PermitEmptyPasswords no

# ─── Set maximum authentication attempts ─────────────────────────────────────
MaxAuthTries 3

# ─── Set login grace time (seconds to authenticate) ──────────────────────────
LoginGraceTime 30

# ─── Disable X11 forwarding (not needed on servers) ──────────────────────────
X11Forwarding no

# ─── Disable TCP forwarding unless needed ─────────────────────────────────────
AllowTcpForwarding no

# ─── Set idle timeout ────────────────────────────────────────────────────────
ClientAliveInterval 300
ClientAliveCountMax 2
```

### Validate and Restart SSH

```bash
# CRITICAL: Test the config BEFORE restarting
sudo sshd -t

# If no errors, restart SSH
sudo systemctl restart sshd

# IMPORTANT: Test the new connection in a NEW terminal before closing this one!
ssh -p 2222 devops@your-server-ip
```

#### SYNTAX

```
sudo sshd -t                     # Test SSH config syntax
sudo systemctl restart sshd      # Restart SSH daemon
ssh -p <port> user@host          # Connect on non-default port
```

### OUTPUT (sshd -t with no errors)

```
# No output means the configuration is valid
# If there are errors, you will see something like:
# /etc/ssh/sshd_config: line 42: Bad configuration option: InvalidOption
```

---

## Layer 2: UFW Firewall

### Install and Configure UFW

```bash
# Install UFW (usually pre-installed on Ubuntu)
sudo apt install ufw -y

# Set default policies
sudo ufw default deny incoming
sudo ufw default allow outgoing

# Allow your custom SSH port BEFORE enabling the firewall!
sudo ufw allow 2222/tcp comment "SSH"

# Allow HTTP and HTTPS for web servers
sudo ufw allow 80/tcp comment "HTTP"
sudo ufw allow 443/tcp comment "HTTPS"

# Enable the firewall
sudo ufw enable

# Check status
sudo ufw status verbose
```

#### SYNTAX

```
sudo ufw <action> <rule>
```

#### FLAGS / Actions

| Command | Description |
|---------|-------------|
| `ufw enable` | Activate the firewall |
| `ufw disable` | Deactivate the firewall |
| `ufw status` | Show current rules |
| `ufw status verbose` | Show rules with extra detail |
| `ufw status numbered` | Show rules with numbers (for deletion) |
| `ufw allow 80/tcp` | Allow TCP traffic on port 80 |
| `ufw deny 23/tcp` | Block TCP traffic on port 23 |
| `ufw delete 3` | Delete rule number 3 |
| `ufw reset` | Remove all rules and disable |
| `ufw allow from 10.0.0.0/8` | Allow traffic from a subnet |
| `ufw limit 2222/tcp` | Rate-limit connections (6 per 30 seconds) |

### OUTPUT (ufw status verbose)

```
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), disabled (routed)
New profiles: skip

To                         Action      From
--                         ------      ----
2222/tcp                   ALLOW IN    Anywhere                   # SSH
80/tcp                     ALLOW IN    Anywhere                   # HTTP
443/tcp                    ALLOW IN    Anywhere                   # HTTPS
2222/tcp (v6)              ALLOW IN    Anywhere (v6)              # SSH
80/tcp (v6)                ALLOW IN    Anywhere (v6)              # HTTP
443/tcp (v6)               ALLOW IN    Anywhere (v6)              # HTTPS
```

### Rate Limiting SSH

```bash
# Instead of just allowing SSH, use rate limiting
sudo ufw delete allow 2222/tcp
sudo ufw limit 2222/tcp comment "SSH rate-limited"

# This blocks an IP after 6 connection attempts in 30 seconds
```

---

## Layer 3: fail2ban

### What is fail2ban?

fail2ban monitors log files for suspicious activity (like repeated failed login attempts) and automatically bans the offending IP addresses using the firewall.

```mermaid
graph LR
    A[Attacker tries<br/>SSH login] --> B[Auth Log<br/>/var/log/auth.log]
    B --> C[fail2ban<br/>monitors logs]
    C --> D{Failed attempts<br/>> threshold?}
    D -->|No| E[Allow - continue<br/>monitoring]
    D -->|Yes| F[BAN IP address]
    F --> G[Add iptables/<br/>UFW rule]
    G --> H[Attacker<br/>blocked]
    H --> I{Ban time<br/>expired?}
    I -->|No| H
    I -->|Yes| J[Unban IP]
    J --> C

    style A fill:#e74c3c,stroke:#c0392b,color:#fff
    style F fill:#e74c3c,stroke:#c0392b,color:#fff
    style H fill:#e74c3c,stroke:#c0392b,color:#fff
    style C fill:#3498db,stroke:#2980b9,color:#fff
    style J fill:#2ecc71,stroke:#27ae60,color:#fff
```

### Install fail2ban

```bash
sudo apt install fail2ban -y
```

### Configure fail2ban

Never edit `/etc/fail2ban/jail.conf` directly. Create a local override:

```bash
sudo nano /etc/fail2ban/jail.local
```

```ini
[DEFAULT]
# Ban duration (in seconds). -1 = permanent ban
bantime  = 3600

# Time window to count failures (in seconds)
findtime = 600

# Number of failures before banning
maxretry = 3

# Action to take when banning
banaction = ufw

# Email notifications (optional)
# destemail = admin@example.com
# sender = fail2ban@example.com
# action = %(action_mwl)s

# ─── SSH Jail ────────────────────────────────────────────────────────────────
[sshd]
enabled  = true
port     = 2222
filter   = sshd
logpath  = /var/log/auth.log
maxretry = 3
bantime  = 3600
findtime = 600

# ─── SSH DDoS Protection ────────────────────────────────────────────────────
[sshd-ddos]
enabled  = true
port     = 2222
filter   = sshd-ddos
logpath  = /var/log/auth.log
maxretry = 6
bantime  = 7200
findtime = 60

# ─── Nginx HTTP Auth ────────────────────────────────────────────────────────
[nginx-http-auth]
enabled  = true
port     = http,https
filter   = nginx-http-auth
logpath  = /var/log/nginx/error.log
maxretry = 3
bantime  = 3600

# ─── Nginx Rate Limiting ────────────────────────────────────────────────────
[nginx-limit-req]
enabled  = true
port     = http,https
filter   = nginx-limit-req
logpath  = /var/log/nginx/error.log
maxretry = 5
bantime  = 7200
```

### Start and Enable fail2ban

```bash
# Start fail2ban
sudo systemctl start fail2ban
sudo systemctl enable fail2ban

# Check status
sudo systemctl status fail2ban
```

### fail2ban-client Commands

#### SYNTAX

```
sudo fail2ban-client <command>
```

#### FLAGS / Commands

| Command | Description |
|---------|-------------|
| `status` | Show overall status and active jails |
| `status sshd` | Show status of the SSH jail |
| `set sshd banip 1.2.3.4` | Manually ban an IP |
| `set sshd unbanip 1.2.3.4` | Manually unban an IP |
| `get sshd bantime` | Show current ban duration |
| `get sshd maxretry` | Show current max retries |
| `reload` | Reload configuration |
| `restart` | Restart fail2ban |

### OUTPUT (fail2ban-client status sshd)

```
Status for the jail: sshd
|- Filter
|  |- Currently failed: 2
|  |- Total failed:     147
|  `- File list:        /var/log/auth.log
`- Actions
   |- Currently banned: 3
   |- Total banned:     28
   `- Banned IP list:   45.33.32.156 185.220.101.35 92.118.160.1
```

---

## Layer 4: Unattended Upgrades

### Why Automatic Updates?

Most server compromises exploit known vulnerabilities that already have patches available. The server was simply not updated. Unattended upgrades ensure critical security patches are installed automatically.

### Install and Configure

```bash
# Install
sudo apt install unattended-upgrades apt-listchanges -y

# Enable
sudo dpkg-reconfigure -plow unattended-upgrades
```

### Configure `/etc/apt/apt.conf.d/50unattended-upgrades`

```bash
sudo nano /etc/apt/apt.conf.d/50unattended-upgrades
```

Key settings:

```
// What to automatically upgrade
Unattended-Upgrade::Allowed-Origins {
    "${distro_id}:${distro_codename}";
    "${distro_id}:${distro_codename}-security";
    "${distro_id}ESMApps:${distro_codename}-apps-security";
    "${distro_id}ESM:${distro_codename}-infra-security";
};

// Packages to NOT auto-update (be careful here)
Unattended-Upgrade::Package-Blacklist {
    // "nginx";
    // "postgresql*";
};

// Send email notification
Unattended-Upgrade::Mail "admin@example.com";
Unattended-Upgrade::MailReport "on-change";

// Remove unused dependencies
Unattended-Upgrade::Remove-Unused-Dependencies "true";

// Automatic reboot if required (e.g., kernel updates)
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "03:00";

// Enable logging
Unattended-Upgrade::SyslogEnable "true";
```

### Configure `/etc/apt/apt.conf.d/20auto-upgrades`

```bash
sudo nano /etc/apt/apt.conf.d/20auto-upgrades
```

```
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::Download-Upgradeable-Packages "1";
APT::Periodic::AutocleanInterval "7";
```

### Test Unattended Upgrades

```bash
# Dry run
sudo unattended-upgrades --dry-run --debug

# Check logs
sudo cat /var/log/unattended-upgrades/unattended-upgrades.log
```

#### SYNTAX

```
sudo unattended-upgrades [options]
```

#### FLAGS

| Flag | Description |
|------|-------------|
| `--dry-run` | Simulate without installing |
| `--debug` | Show detailed output |
| `-d` | Same as `--debug` |
| `-v` | Verbose output |

---

## Additional Hardening Steps

### Disable Unused Services

```bash
# List running services
systemctl list-units --type=service --state=running

# Disable services you don't need
sudo systemctl disable --now avahi-daemon   # mDNS (not needed on servers)
sudo systemctl disable --now cups           # Printing (not needed on servers)
sudo systemctl disable --now bluetooth      # Bluetooth (not needed on servers)
```

### Set File Permissions on Sensitive Files

```bash
# SSH configuration
sudo chmod 600 /etc/ssh/sshd_config
sudo chmod 700 ~/.ssh
sudo chmod 600 ~/.ssh/authorized_keys

# Crontabs
sudo chmod 600 /etc/crontab
```

### Configure Kernel Security Parameters

```bash
sudo nano /etc/sysctl.d/99-security.conf
```

```ini
# Prevent IP spoofing
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1

# Disable source routing
net.ipv4.conf.all.accept_source_route = 0
net.ipv6.conf.all.accept_source_route = 0

# Disable ICMP redirects
net.ipv4.conf.all.accept_redirects = 0
net.ipv6.conf.all.accept_redirects = 0

# Enable TCP SYN cookies (protection against SYN flood attacks)
net.ipv4.tcp_syncookies = 1

# Log Martian packets
net.ipv4.conf.all.log_martians = 1

# Ignore ICMP broadcast requests
net.ipv4.icmp_echo_ignore_broadcasts = 1

# Disable IPv6 if not used
# net.ipv6.conf.all.disable_ipv6 = 1
```

Apply:

```bash
sudo sysctl --system
```

### Set Up a Login Banner

```bash
sudo nano /etc/issue.net
```

```
*******************************************************************
*  WARNING: Unauthorized access to this system is prohibited.     *
*  All activity is monitored and logged. Disconnect immediately   *
*  if you are not an authorized user.                             *
*******************************************************************
```

Enable in SSH config:

```ini
Banner /etc/issue.net
```

---

## Security Audit Checklist

```mermaid
graph TD
    A[Security Hardening Checklist] --> B[SSH]
    A --> C[Firewall]
    A --> D[Intrusion Detection]
    A --> E[Updates]
    A --> F[General]

    B --> B1["Root login disabled?"]
    B --> B2["Key-only auth?"]
    B --> B3["Custom port?"]
    B --> B4["Idle timeout set?"]

    C --> C1["UFW enabled?"]
    C --> C2["Default deny incoming?"]
    C --> C3["Only needed ports open?"]
    C --> C4["Rate limiting on SSH?"]

    D --> D1["fail2ban installed?"]
    D --> D2["SSH jail active?"]
    D --> D3["Ban settings configured?"]

    E --> E1["Unattended upgrades?"]
    E --> E2["Auto-reboot configured?"]
    E --> E3["Blacklist reviewed?"]

    F --> F1["Unused services disabled?"]
    F --> F2["Kernel params hardened?"]
    F --> F3["File permissions correct?"]
    F --> F4["Login banner set?"]

    style A fill:#e74c3c,stroke:#c0392b,color:#fff
    style B fill:#3498db,stroke:#2980b9,color:#fff
    style C fill:#e67e22,stroke:#d35400,color:#fff
    style D fill:#9b59b6,stroke:#8e44ad,color:#fff
    style E fill:#2ecc71,stroke:#27ae60,color:#fff
    style F fill:#1abc9c,stroke:#16a085,color:#fff
```

---

## Complete Hardening Script

For reference, here is a script that automates most of the above steps:

```bash
#!/bin/bash
# =============================================================================
# harden-server.sh - Automated Server Hardening
# =============================================================================
# RUN AS ROOT on a fresh Ubuntu/Debian server
# Usage: sudo ./harden-server.sh <username> <ssh_port>
# =============================================================================

set -euo pipefail

USERNAME="${1:?Usage: $0 <username> <ssh_port>}"
SSH_PORT="${2:-2222}"

echo "═══════════════════════════════════════════════"
echo "  Server Hardening Script"
echo "  User: $USERNAME | SSH Port: $SSH_PORT"
echo "═══════════════════════════════════════════════"

# Update system
echo "[1/8] Updating system..."
apt update && apt upgrade -y

# Create user
echo "[2/8] Creating user '$USERNAME'..."
if ! id "$USERNAME" &>/dev/null; then
    adduser --gecos "" "$USERNAME"
    usermod -aG sudo "$USERNAME"
fi

# Configure SSH
echo "[3/8] Hardening SSH..."
cp /etc/ssh/sshd_config /etc/ssh/sshd_config.backup

sed -i "s/^#\?Port .*/Port $SSH_PORT/" /etc/ssh/sshd_config
sed -i "s/^#\?PermitRootLogin .*/PermitRootLogin no/" /etc/ssh/sshd_config
sed -i "s/^#\?PasswordAuthentication .*/PasswordAuthentication no/" /etc/ssh/sshd_config
sed -i "s/^#\?MaxAuthTries .*/MaxAuthTries 3/" /etc/ssh/sshd_config
sed -i "s/^#\?X11Forwarding .*/X11Forwarding no/" /etc/ssh/sshd_config

echo "AllowUsers $USERNAME" >> /etc/ssh/sshd_config
echo "ClientAliveInterval 300" >> /etc/ssh/sshd_config
echo "ClientAliveCountMax 2" >> /etc/ssh/sshd_config

sshd -t && systemctl restart sshd

# Configure UFW
echo "[4/8] Configuring firewall..."
apt install ufw -y
ufw default deny incoming
ufw default allow outgoing
ufw allow "$SSH_PORT/tcp" comment "SSH"
ufw allow 80/tcp comment "HTTP"
ufw allow 443/tcp comment "HTTPS"
echo "y" | ufw enable

# Install fail2ban
echo "[5/8] Installing fail2ban..."
apt install fail2ban -y

cat > /etc/fail2ban/jail.local << JAILEOF
[DEFAULT]
bantime  = 3600
findtime = 600
maxretry = 3
banaction = ufw

[sshd]
enabled  = true
port     = $SSH_PORT
logpath  = /var/log/auth.log
maxretry = 3
JAILEOF

systemctl enable fail2ban
systemctl restart fail2ban

# Unattended upgrades
echo "[6/8] Configuring unattended upgrades..."
apt install unattended-upgrades -y
dpkg-reconfigure -plow unattended-upgrades

# Kernel hardening
echo "[7/8] Hardening kernel parameters..."
cat > /etc/sysctl.d/99-security.conf << SYSEOF
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_source_route = 0
net.ipv6.conf.all.accept_source_route = 0
net.ipv4.conf.all.accept_redirects = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv4.tcp_syncookies = 1
net.ipv4.conf.all.log_martians = 1
net.ipv4.icmp_echo_ignore_broadcasts = 1
SYSEOF

sysctl --system

# Summary
echo "[8/8] Hardening complete!"
echo ""
echo "═══════════════════════════════════════════════"
echo "  SSH Port:     $SSH_PORT"
echo "  User:         $USERNAME"
echo "  Firewall:     $(ufw status | head -1)"
echo "  fail2ban:     $(systemctl is-active fail2ban)"
echo "  Auto-updates: $(systemctl is-active unattended-upgrades)"
echo "═══════════════════════════════════════════════"
echo ""
echo "IMPORTANT: Test SSH on port $SSH_PORT in a NEW terminal"
echo "           before closing this session!"
```

---

## Key Takeaways

1. **Security is layered**. No single measure is sufficient. SSH hardening, firewall, fail2ban, and automatic updates work together to create defense in depth.

2. **Disable root SSH access immediately**. Root is the most targeted username. Create a regular user with sudo access and lock root out of SSH.

3. **Use SSH keys, not passwords**. Password brute-force attacks are the number one attack vector. Key authentication eliminates this entire category of attack.

4. **Change the default SSH port**. This is not real security (security through obscurity), but it eliminates 99% of automated bot traffic, reducing noise in your logs dramatically.

5. **Always test before you lock yourself out**. Before restarting SSH with new settings, validate the config with `sshd -t`. Keep your current session open and test the new connection in a separate terminal.

6. **fail2ban is essential, not optional**. Even with key authentication, fail2ban reduces log noise and blocks persistent scanners.

7. **Automatic security updates save lives**. The majority of breaches exploit known vulnerabilities with available patches. Automate the patching.

8. **Default deny on the firewall**. Only open the ports you need. If you are not running a service on a port, that port should be closed.

9. **Monitor your defenses**. Check `fail2ban-client status sshd` regularly. Review auth logs. Ensure unattended upgrades are actually running.

10. **Document your security configuration**. When you change the SSH port, update your team's documentation. When you add firewall rules, note why. Future-you will thank present-you.
