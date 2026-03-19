# Lesson 24: SSH Deep Dive

## Topic
Mastering SSH — key generation, key-based authentication, the SSH config file, port tunneling, file transfer with SCP and rsync, agent forwarding, and the security practices that keep your servers safe.

---

## WHY THIS MATTERS

SSH is the front door to every Linux server you will ever manage. Every deployment, every configuration change, every emergency fix happens through SSH. If your SSH setup is weak, your servers are vulnerable. If your SSH workflow is slow (typing passwords, remembering IPs, long commands), you waste hours every week. Mastering SSH means secure access with zero passwords, connecting to any server with a short alias, transferring files reliably, and tunneling through firewalls. This is not optional knowledge — it's the foundation of everything in DevOps.

---

## Story: The Diplomatic Courier System

Imagine two embassies that need to exchange top-secret messages across a hostile territory.

The old way (password authentication) is like sending a courier who shouts the secret passphrase at the gate. Anyone listening can hear it. If the passphrase is guessed, the enemy walks right in.

The new way (key-based authentication) uses the **Diplomatic Pouch System**:

1. **Key Generation** (`ssh-keygen`): The ambassador creates a special lock (public key) and a unique key (private key). The key never leaves the ambassador's safe.

2. **Key Distribution** (`ssh-copy-id`): The ambassador sends copies of the lock to every embassy that should grant them access. The embassies install these locks on their gates.

3. **Authentication**: When the ambassador arrives at a foreign embassy, the guard presents a challenge that can only be answered by someone possessing the matching key. The ambassador's key answers the challenge without ever being shown or transmitted.

4. **The SSH Config File** (`~/.ssh/config`): The ambassador's personal directory of all embassies — their addresses, which key to use, which door to enter. Instead of reciting the full address every time, the ambassador just says "Take me to Embassy Tokyo."

5. **Tunneling** (port forwarding): Sometimes the ambassador needs to access a restricted room inside a foreign embassy. They set up a **secret passage** (SSH tunnel) that lets them reach the room as if they were standing right there.

6. **SCP and rsync**: The diplomatic pouch for sending documents. SCP is the simple sealed envelope — put the document in, send it. rsync is the smart courier who checks what has already been delivered and only sends what's new or changed.

7. **Agent Forwarding**: The ambassador visits Embassy A, and from there needs to visit Embassy B. Instead of carrying their key through hostile territory, they keep the key at home and the authentication extends through the chain — like a phone call back to headquarters to verify identity.

The private key is the crown jewel. It never leaves the ambassador's safe. It never crosses the wire. It never gets copied to remote servers. Protect it with your life (and a passphrase).

---

## Diagram: SSH Key Authentication Flow

```mermaid
sequenceDiagram
    participant U as Your Machine<br/>(Private Key)
    participant S as Server<br/>(Public Key in authorized_keys)

    Note over U: ssh user@server

    U->>S: 1. Connection request
    S->>U: 2. Server sends its host key fingerprint
    Note over U: First time? "Are you sure?"<br/>Stored in ~/.ssh/known_hosts

    U->>S: 3. "I want to authenticate with key"
    S->>U: 4. Server sends a random challenge<br/>(encrypted with your public key)

    Note over U: Private key decrypts<br/>the challenge

    U->>S: 5. Sends back the decrypted response
    S->>S: 6. Server verifies response<br/>matches the challenge

    Note over S: Match! Access granted.
    S->>U: 7. Shell session opened

    Note over U,S: Private key NEVER sent to server.<br/>Only proof of possession is transmitted.
```

```mermaid
graph TB
    subgraph "Your Machine (~/.ssh/)"
        PK["id_ed25519<br/>(Private Key)<br/>NEVER SHARE"]
        PUB["id_ed25519.pub<br/>(Public Key)<br/>Share freely"]
        CONFIG["config<br/>(SSH aliases)"]
        KNOWN["known_hosts<br/>(Server fingerprints)"]
    end

    subgraph "Remote Server (~/.ssh/)"
        AUTH["authorized_keys<br/>(Contains your public key)"]
        HOSTKEY["Host Key Pair<br/>(Server identity)"]
    end

    PUB -->|"ssh-copy-id"| AUTH
    KNOWN ---|"Verifies"| HOSTKEY

    style PK fill:#f44336,stroke:#333,color:#fff
    style PUB fill:#4CAF50,stroke:#333,color:#fff
    style AUTH fill:#4CAF50,stroke:#333,color:#fff
    style CONFIG fill:#2196F3,stroke:#333,color:#fff
```

---

## Command: ssh-keygen

### SYNTAX

```
ssh-keygen [OPTIONS]
```

### KEY FLAGS

| Flag | Meaning | Example |
|------|---------|---------|
| `-t TYPE` | Key type (ed25519, rsa, ecdsa) | `ssh-keygen -t ed25519` |
| `-C "comment"` | Add a comment (usually email) | `ssh-keygen -C "you@company.com"` |
| `-f FILE` | Output file path | `ssh-keygen -f ~/.ssh/work_key` |
| `-b BITS` | Key size (RSA only) | `ssh-keygen -t rsa -b 4096` |
| `-p` | Change passphrase | `ssh-keygen -p -f ~/.ssh/id_ed25519` |
| `-N ""` | Set passphrase (empty = none) | `ssh-keygen -N "" -f ~/.ssh/id_ed25519` |
| `-l` | Show fingerprint | `ssh-keygen -l -f ~/.ssh/id_ed25519.pub` |
| `-R HOST` | Remove host from known_hosts | `ssh-keygen -R 10.0.0.5` |

### GENERATING A KEY PAIR

```bash
# The recommended way — Ed25519 (modern, fast, secure)
ssh-keygen -t ed25519 -C "yourname@company.com"

# Output:
# Generating public/private ed25519 key pair.
# Enter file in which to save the key (/home/user/.ssh/id_ed25519):  [Press Enter]
# Enter passphrase (empty for no passphrase):  [Type a passphrase]
# Enter same passphrase again:  [Repeat]
# Your identification has been saved in /home/user/.ssh/id_ed25519
# Your public key has been saved in /home/user/.ssh/id_ed25519.pub
# The key fingerprint is:
# SHA256:abcdef1234567890... yourname@company.com
```

```bash
# Generate with a specific filename (for multiple keys)
ssh-keygen -t ed25519 -C "work laptop" -f ~/.ssh/work_key
ssh-keygen -t ed25519 -C "personal projects" -f ~/.ssh/personal_key
ssh-keygen -t ed25519 -C "client-acme" -f ~/.ssh/acme_key

# RSA (if Ed25519 not supported — rare today)
ssh-keygen -t rsa -b 4096 -C "yourname@company.com"
```

### KEY TYPES COMPARED

```
Ed25519  → RECOMMENDED. Small, fast, secure. 256-bit.
RSA      → Legacy compatible. Use 4096-bit minimum.
ECDSA    → Good but Ed25519 preferred.
DSA      → DEPRECATED. Never use.
```

### VIEWING KEY FINGERPRINTS

```bash
# Show your public key fingerprint
ssh-keygen -l -f ~/.ssh/id_ed25519.pub
# 256 SHA256:abcdef1234... yourname@company.com (ED25519)

# Show in different hash format
ssh-keygen -l -E md5 -f ~/.ssh/id_ed25519.pub

# View your public key (this is what you paste into servers/GitHub)
cat ~/.ssh/id_ed25519.pub
# ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI... yourname@company.com
```

---

## Command: ssh-copy-id

### SYNTAX

```
ssh-copy-id [OPTIONS] user@host
```

### USAGE

```bash
# Copy your default public key to a remote server
ssh-copy-id user@203.0.113.50

# Output:
# /usr/bin/ssh-copy-id: INFO: Source of key(s) to be installed: "/home/user/.ssh/id_ed25519.pub"
# user@203.0.113.50's password:  [Type password - last time you'll need it!]
# Number of key(s) added: 1
# Now try logging into the machine, with: "ssh 'user@203.0.113.50'"

# Copy a specific key
ssh-copy-id -i ~/.ssh/work_key.pub user@work-server.com

# Copy to a server on a non-standard port
ssh-copy-id -p 2222 user@203.0.113.50
```

### WHAT IT DOES BEHIND THE SCENES

```bash
# ssh-copy-id is equivalent to:
cat ~/.ssh/id_ed25519.pub | ssh user@server "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
```

---

## The SSH Config File: ~/.ssh/config

This file transforms your SSH workflow. Instead of typing long commands, you create short aliases.

### SYNTAX

```
Host ALIAS
    HostName ADDRESS
    User USERNAME
    Port PORT
    IdentityFile KEY_PATH
    [Other Options]
```

### EXAMPLES

```bash
# ~/.ssh/config

# Production web server
Host prod-web
    HostName 203.0.113.50
    User deploy
    Port 22
    IdentityFile ~/.ssh/work_key

# Staging server
Host staging
    HostName 198.51.100.25
    User deploy
    Port 2222
    IdentityFile ~/.ssh/work_key
    ForwardAgent yes

# Database server (only accessible via jump host)
Host prod-db
    HostName 10.0.0.100
    User dbadmin
    IdentityFile ~/.ssh/work_key
    ProxyJump prod-web

# Personal VPS
Host my-vps
    HostName 192.0.2.50
    User root
    IdentityFile ~/.ssh/personal_key

# GitHub (use specific key)
Host github.com
    HostName github.com
    User git
    IdentityFile ~/.ssh/github_key

# Wildcard — apply to all connections
Host *
    ServerAliveInterval 60
    ServerAliveCountMax 3
    AddKeysToAgent yes
    IdentityFile ~/.ssh/id_ed25519
```

### USING THE CONFIG

```bash
# Before config:
ssh -i ~/.ssh/work_key -p 2222 deploy@198.51.100.25

# After config:
ssh staging

# SCP also uses the config:
scp file.txt staging:/home/deploy/

# rsync too:
rsync -avz ./app/ staging:/var/www/app/
```

### USEFUL CONFIG OPTIONS

| Option | Purpose | Example |
|--------|---------|---------|
| `HostName` | Real address | `HostName 203.0.113.50` |
| `User` | Login username | `User deploy` |
| `Port` | SSH port | `Port 2222` |
| `IdentityFile` | Private key path | `IdentityFile ~/.ssh/work_key` |
| `ForwardAgent` | Forward SSH agent | `ForwardAgent yes` |
| `ProxyJump` | Jump through host | `ProxyJump bastion` |
| `LocalForward` | Local port forward | `LocalForward 5432 localhost:5432` |
| `ServerAliveInterval` | Keepalive interval | `ServerAliveInterval 60` |
| `ServerAliveCountMax` | Max missed keepalives | `ServerAliveCountMax 3` |
| `StrictHostKeyChecking` | Host key verification | `StrictHostKeyChecking ask` |
| `Compression` | Enable compression | `Compression yes` |
| `LogLevel` | Verbosity | `LogLevel QUIET` |

---

## SSH Tunneling (Port Forwarding)

### Local Port Forwarding

Access a remote service through your local machine.

```bash
# Access remote PostgreSQL (port 5432) through local port 5432
ssh -L 5432:localhost:5432 prod-db

# Now connect to PostgreSQL as if it were local:
# psql -h localhost -p 5432 -U dbuser mydb

# Access a remote web app (port 8080) through local port 9090
ssh -L 9090:localhost:8080 staging

# Now open http://localhost:9090 in your browser

# Access a service that's only on the remote network
# Remote server can reach 10.0.0.200:3306, you can't
ssh -L 3306:10.0.0.200:3306 bastion-server
# Now connect to localhost:3306 → reaches 10.0.0.200:3306
```

```mermaid
graph LR
    subgraph "Your Machine"
        LOCAL["localhost:5432"]
    end

    subgraph "SSH Tunnel"
        TUNNEL["Encrypted Connection"]
    end

    subgraph "Remote Server"
        REMOTE["localhost:5432<br/>(PostgreSQL)"]
    end

    LOCAL -->|"Your app connects here"| TUNNEL
    TUNNEL -->|"Traffic forwarded"| REMOTE

    style TUNNEL fill:#4CAF50,stroke:#333,color:#fff
```

### Remote Port Forwarding

Expose a local service to the remote server.

```bash
# Make your local app (port 3000) accessible on the server's port 8080
ssh -R 8080:localhost:3000 remote-server

# Now anyone on the remote server can access localhost:8080
# and it reaches your local port 3000
```

### Dynamic Port Forwarding (SOCKS Proxy)

```bash
# Create a SOCKS proxy through the SSH tunnel
ssh -D 1080 remote-server

# Configure your browser to use localhost:1080 as SOCKS proxy
# All browser traffic now goes through the remote server
```

### Tunnel Flags

```bash
# Run tunnel in background (no shell)
ssh -fN -L 5432:localhost:5432 prod-db

# -f  → Background after authentication
# -N  → No remote command (just the tunnel)

# Kill a background tunnel
ps aux | grep "ssh -fN"
kill <PID>
```

---

## Command: scp (Secure Copy)

### SYNTAX

```
scp [OPTIONS] SOURCE DESTINATION
```

### KEY FLAGS

| Flag | Meaning | Example |
|------|---------|---------|
| `-r` | Recursive (directories) | `scp -r dir/ server:/path/` |
| `-P PORT` | Specify port (capital P!) | `scp -P 2222 file server:/path/` |
| `-i KEY` | Specify identity file | `scp -i ~/.ssh/key file server:/path/` |
| `-p` | Preserve timestamps | `scp -p file server:/path/` |
| `-C` | Enable compression | `scp -C file server:/path/` |
| `-l LIMIT` | Bandwidth limit (Kbit/s) | `scp -l 1000 file server:/path/` |
| `-q` | Quiet (no progress) | `scp -q file server:/path/` |

### USAGE

```bash
# Copy local file to remote server
scp app.tar.gz deploy@prod-web:/tmp/

# Copy remote file to local machine
scp prod-web:/var/log/nginx/error.log ./

# Copy directory recursively
scp -r ./config/ prod-web:/etc/myapp/

# Copy between two remote servers (through your machine)
scp server1:/backup/db.sql server2:/restore/

# Using SSH config aliases
scp deploy.sh staging:/home/deploy/
scp staging:/var/log/app.log ./logs/
```

---

## Command: rsync (Remote Sync)

The superior file transfer tool. Only sends differences, supports compression, can resume.

### SYNTAX

```
rsync [OPTIONS] SOURCE DESTINATION
```

### KEY FLAGS

| Flag | Meaning | Example |
|------|---------|---------|
| `-a` | Archive mode (recursive + preserve everything) | `rsync -a src/ dst/` |
| `-v` | Verbose output | `rsync -av src/ dst/` |
| `-z` | Compress during transfer | `rsync -avz src/ dst/` |
| `-P` | Progress + partial (resume) | `rsync -avzP src/ dst/` |
| `--delete` | Delete files at dest not in src | `rsync -av --delete src/ dst/` |
| `-n` | Dry run (show what would happen) | `rsync -avn src/ dst/` |
| `-e "ssh -p PORT"` | Specify SSH command | `rsync -avz -e "ssh -p 2222" src/ dst/` |
| `--exclude` | Exclude pattern | `rsync -av --exclude='*.log' src/ dst/` |
| `--include` | Include pattern | `rsync -av --include='*.conf' src/ dst/` |
| `--bwlimit=N` | Bandwidth limit (KB/s) | `rsync -avz --bwlimit=1000 src/ dst/` |
| `-h` | Human-readable sizes | `rsync -avh src/ dst/` |

### CRITICAL: Trailing Slash Behavior

```bash
# WITH trailing slash on source: copy CONTENTS of dir
rsync -av /home/user/app/ server:/var/www/app/
# Result: files from app/ appear directly in /var/www/app/

# WITHOUT trailing slash on source: copy DIR ITSELF
rsync -av /home/user/app server:/var/www/
# Result: creates /var/www/app/ with files inside

# This is the #1 rsync gotcha. Always test with -n (dry run) first!
```

### COMMON USAGE

```bash
# Deploy application code
rsync -avz --exclude='.git' --exclude='node_modules' \
      ./app/ prod-web:/var/www/app/

# Backup with progress
rsync -avzP /important/data/ backup-server:/backups/daily/

# Mirror (exact copy — deletes files not in source!)
rsync -avz --delete /var/www/app/ backup-server:/mirror/app/

# Dry run first (ALWAYS do this with --delete)
rsync -avzn --delete /var/www/app/ backup-server:/mirror/app/

# Sync only specific file types
rsync -av --include='*.conf' --include='*/' --exclude='*' \
      /etc/ backup-server:/config-backup/

# Resume an interrupted large transfer
rsync -avzP large-file.iso server:/backups/
# If interrupted, run the same command again — it picks up where it left off
```

### rsync vs scp

| Feature | rsync | scp |
|---------|-------|-----|
| Delta transfer | Yes (only changes) | No (full file) |
| Resume | Yes | No |
| Compression | Built-in (-z) | Built-in (-C) |
| Delete sync | Yes (--delete) | No |
| Exclude patterns | Yes | No |
| Bandwidth limit | Yes | Yes |
| Speed (first transfer) | Similar | Similar |
| Speed (subsequent) | Much faster | Same as first |
| Dry run | Yes (-n) | No |

**Rule:** Use `scp` for quick one-off file copies. Use `rsync` for everything else.

---

## SSH Agent

The SSH agent holds your decrypted private keys in memory so you don't type your passphrase for every connection.

```bash
# Start the SSH agent
eval $(ssh-agent)
# Output: Agent pid 12345

# Add your key to the agent
ssh-add ~/.ssh/id_ed25519
# Enter passphrase: [Type once]
# Identity added: /home/user/.ssh/id_ed25519 (yourname@company.com)

# Add a specific key
ssh-add ~/.ssh/work_key

# List loaded keys
ssh-add -l
# 256 SHA256:abc... yourname@company.com (ED25519)
# 256 SHA256:def... work laptop (ED25519)

# Remove all keys
ssh-add -D

# On macOS, add to Keychain permanently
ssh-add --apple-use-keychain ~/.ssh/id_ed25519
```

### Agent Forwarding

```bash
# Connect to server A, then from A connect to server B
# WITHOUT agent forwarding:
#   You'd need your private key ON server A (bad!)
# WITH agent forwarding:
#   Server A asks your local agent to authenticate (key stays local)

# Enable in SSH config:
Host bastion
    HostName 203.0.113.10
    ForwardAgent yes

# Or on the command line:
ssh -A bastion

# Now from bastion:
ssh internal-server   # Works! Uses your local key via agent forwarding

# SECURITY WARNING: Only enable ForwardAgent for trusted servers
# A compromised server with ForwardAgent can use your key
```

---

## SSH Security Hardening

### Server-Side Configuration (/etc/ssh/sshd_config)

```bash
# Key settings to change:

# Disable password authentication (keys only)
PasswordAuthentication no

# Disable root login
PermitRootLogin no

# Change default port (security through obscurity — helps with bots)
Port 2222

# Allow only specific users
AllowUsers deploy admin

# Disable X11 forwarding (if not needed)
X11Forwarding no

# Set idle timeout
ClientAliveInterval 300
ClientAliveCountMax 2

# Use only strong algorithms
KexAlgorithms curve25519-sha256@libssh.org
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com
MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com

# After changes:
sudo sshd -t          # Test config syntax
sudo systemctl restart sshd
```

### File Permissions (CRITICAL)

```bash
# SSH is very strict about permissions. Wrong permissions = access denied.

chmod 700 ~/.ssh                    # Directory: owner only
chmod 600 ~/.ssh/id_ed25519         # Private key: owner read/write only
chmod 644 ~/.ssh/id_ed25519.pub     # Public key: readable by all
chmod 600 ~/.ssh/authorized_keys    # Auth keys: owner only
chmod 600 ~/.ssh/config             # Config: owner only
chmod 644 ~/.ssh/known_hosts        # Known hosts: readable by all
```

---

## Troubleshooting SSH

```bash
# Verbose connection (shows every step)
ssh -v user@server         # Level 1 verbosity
ssh -vv user@server        # Level 2
ssh -vvv user@server       # Level 3 (maximum detail)

# Common issues and fixes:

# "Permission denied (publickey)"
# → Key not on server, wrong key, wrong permissions
ssh-copy-id user@server    # Re-copy key
chmod 600 ~/.ssh/id_ed25519   # Fix local permissions
# On server: chmod 600 ~/.ssh/authorized_keys

# "WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED"
# → Server was reinstalled or IP reassigned
ssh-keygen -R server-ip    # Remove old fingerprint
ssh user@server            # Accept new fingerprint

# "Connection refused"
# → SSH not running or wrong port
sudo systemctl status sshd   # Check on server
sudo ss -tlnp | grep ssh     # Check port

# "Connection timed out"
# → Firewall blocking or wrong IP
sudo ufw status             # Check firewall
ping server-ip              # Check reachability

# "Too many authentication failures"
# → Too many keys offered before the right one
ssh -o IdentitiesOnly=yes -i ~/.ssh/correct_key user@server
```

---

## Quick Reference

```bash
# Generate key
ssh-keygen -t ed25519 -C "comment"

# Copy key to server
ssh-copy-id user@server

# Connect
ssh user@server
ssh alias-from-config

# Local tunnel
ssh -L localport:remotehost:remoteport server

# Remote tunnel
ssh -R remoteport:localhost:localport server

# Background tunnel
ssh -fN -L 5432:localhost:5432 server

# Copy file to server
scp file.txt server:/path/
rsync -avz file.txt server:/path/

# Copy from server
scp server:/path/file.txt ./
rsync -avz server:/path/file.txt ./

# Sync directory
rsync -avz --delete src/ server:/dst/
```

---

## Key Takeaways

1. **Always use Ed25519 keys** — they're smaller, faster, and more secure than RSA. `ssh-keygen -t ed25519` should be muscle memory.

2. **The SSH config file is a productivity multiplier** — set it up on day one. Short aliases, correct keys, proper settings.

3. **Never put private keys on remote servers** — use agent forwarding (`ForwardAgent yes`) when you need to hop between servers.

4. **SSH tunneling lets you access anything** — databases behind firewalls, admin panels on localhost, services on private networks.

5. **rsync beats scp for almost everything** — delta transfers, resume capability, exclude patterns, dry run. Use scp only for quick one-offs.

6. **Trailing slash in rsync matters** — `src/` copies contents, `src` copies the directory itself. Always dry-run first with `-n`.

7. **Disable password authentication** on production servers. Keys only. No exceptions.

8. **File permissions are sacred** — SSH refuses to work if permissions are too open. 700 for .ssh directory, 600 for private keys and config.

9. **Use `-v` to debug any SSH issue** — it shows exactly where the connection fails.

10. **SSH agent saves your sanity** — load your key once, use it everywhere, without typing the passphrase every time.
