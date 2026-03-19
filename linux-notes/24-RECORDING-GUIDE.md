# Recording Guide: Lesson 24 — SSH Deep Dive

## Total Estimated Time: 55-65 minutes

---

## Segment 1: Introduction and the Diplomatic Courier Story (5-6 minutes)

### What to Show
- Terminal ready, optionally a slide with the Diplomatic Courier metaphor

### What to Explain
- "SSH is the front door to every server. Master it or struggle forever."
- Walk through the Diplomatic Courier story: locks (public keys), keys (private keys), the pouch system (key distribution), secret passages (tunnels)
- Emphasize: the private key NEVER leaves your machine, NEVER crosses the wire
- Set expectations: by the end, students will have passwordless multi-server SSH with aliases

---

## Segment 2: SSH Key Generation (8-10 minutes)

### What to Show
- `ssh-keygen -t ed25519 -C "demo@example.com"` — walk through every prompt
- Show the generated files: `ls -la ~/.ssh/`
- `cat ~/.ssh/id_ed25519.pub` — this is what gets shared
- `cat ~/.ssh/id_ed25519` — this is what you NEVER share (show briefly, explain)
- `ssh-keygen -l -f ~/.ssh/id_ed25519.pub` — fingerprint
- Generate a second key with custom name: `ssh-keygen -t ed25519 -f ~/.ssh/demo_key -C "second key"`
- Show the Mermaid diagram of the ~/.ssh directory structure

### What to Explain
- Ed25519 vs RSA — why Ed25519 is the modern choice
- Passphrase: adds encryption to the key file. Recommended for security.
- The public key is like a padlock — share it everywhere
- The private key is like the master key — protect it absolutely
- Multiple keys for different purposes (work, personal, per-client)
- File permissions: `chmod 600` on private key, `chmod 644` on public key

### Key Points to Hit
- ALWAYS use Ed25519 unless dealing with legacy systems
- ALWAYS set a passphrase (we'll solve the inconvenience with ssh-agent)
- Show that the public key is one long line — this is what you paste into servers/GitHub

---

## Segment 3: Copying Keys and Key-Based Auth (6-8 minutes)

### What to Show
- Show the Mermaid sequence diagram of SSH key authentication
- `ssh-copy-id user@server` — demonstrate the process
- Show the password prompt (last time you need it!)
- `ssh user@server` — demonstrate passwordless login
- On the server: `cat ~/.ssh/authorized_keys` — show where the key landed
- Show permissions: `ls -la ~/.ssh/` on both local and remote

### What to Explain
- ssh-copy-id automates appending your public key to authorized_keys
- Walk through what happens behind the scenes (the equivalent manual command)
- The authentication flow: challenge-response without sending the key
- If permissions are wrong, SSH silently falls back to password auth
- Walk through the critical permissions: 700 for .ssh, 600 for authorized_keys and private key

### Key Points to Hit
- ssh-copy-id is the easy way; know the manual way too
- Permissions are the #1 cause of "key auth doesn't work"
- After this, NEVER type a password to SSH again

---

## Segment 4: The SSH Config File (8-10 minutes)

### What to Show
- Create `~/.ssh/config` live or show a pre-built one
- Start simple: one Host entry with HostName, User, IdentityFile
- Add more entries: staging, production, database, personal
- Demonstrate: `ssh prod-web` vs the long command
- Show that scp and rsync also use the config: `scp file.txt staging:/tmp/`
- Add the wildcard Host * entry with ServerAliveInterval
- Show ProxyJump for bastion/jump host access

### What to Explain
- The config file eliminates long commands and remembering details
- Walk through each directive: Host, HostName, User, Port, IdentityFile
- The wildcard `Host *` applies to ALL connections — great for keepalive settings
- ProxyJump replaces the old ProxyCommand — one line to jump through a bastion
- ForwardAgent — what it does and the security consideration
- GitHub entry — use a specific key for git operations

### Key Points to Hit
- Set up your config file on day one with any new machine
- ProxyJump for bastion hosts is essential in enterprise environments
- ServerAliveInterval prevents "broken pipe" disconnections
- This file makes scp, rsync, and git all use the same settings

---

## Segment 5: SSH Tunneling (8-10 minutes)

### What to Show
- **Local forward**: `ssh -L 5432:localhost:5432 prod-db`
  - Then open another terminal: `psql -h localhost` (or just show the concept)
- **Background tunnel**: `ssh -fN -L 5432:localhost:5432 prod-db`
  - Show it running with `ps aux | grep ssh`
  - Kill it with `kill <PID>`
- Draw or show the Mermaid diagram of tunnel traffic flow
- **Remote forward**: `ssh -R 8080:localhost:3000 server` (explain the concept)
- **Dynamic forward (SOCKS)**: `ssh -D 1080 server` (explain briefly)

### What to Explain
- Local forwarding: "I want to access something on the remote network from my laptop"
- The syntax: `-L local_port:target_host:target_port jump_server`
- Real use cases: accessing databases, admin panels, internal services behind firewalls
- Background tunnels with -fN for persistent access
- Remote forwarding: "I want to expose my local service on the remote server"
- Dynamic forwarding as a SOCKS proxy — all traffic through the tunnel
- Security: tunnels bypass firewalls, so use responsibly

### Key Points to Hit
- Local forward is by far the most common — focus here
- `-fN` for background tunnels is the production pattern
- Tunneling is how you access databases behind VPCs/firewalls
- ProxyJump in config is often better than manual tunneling

---

## Segment 6: File Transfer — SCP and rsync (8-10 minutes)

### What to Show
- **SCP demos**:
  - `scp file.txt staging:/tmp/` — local to remote
  - `scp staging:/var/log/syslog ./` — remote to local
  - `scp -r directory/ staging:/tmp/` — recursive
- **rsync demos**:
  - `rsync -avz file.txt staging:/tmp/` — basic sync
  - `rsync -avzP largefile.iso staging:/tmp/` — with progress
  - Create a directory with files, sync it, modify one file, sync again — show delta transfer
  - `rsync -avzn --delete src/ staging:/dst/` — dry run with delete
  - `rsync -avz --exclude='*.log' --exclude='.git' src/ staging:/dst/`
- **Trailing slash demo**: show the difference between `src/` and `src`

### What to Explain
- SCP is simple: source → destination, like cp but over SSH
- rsync is intelligent: only sends changes, can resume, has exclude patterns
- The trailing slash gotcha — THIS WILL BITE YOU. Demo it clearly.
- Dry run (-n) before any destructive operation (especially --delete)
- Exclude patterns for skipping logs, .git, node_modules
- rsync uses SSH by default — benefits from your SSH config

### Key Points to Hit
- rsync > scp for almost everything
- ALWAYS dry run before --delete
- Trailing slash behavior is the #1 rsync mistake
- Both tools use your SSH config aliases

---

## Segment 7: SSH Agent and Security (5-7 minutes)

### What to Show
- `eval $(ssh-agent)` — start the agent
- `ssh-add ~/.ssh/id_ed25519` — add key (type passphrase once)
- `ssh-add -l` — list loaded keys
- `ssh staging` — no passphrase prompt!
- Show the security hardening settings from /etc/ssh/sshd_config
- `ssh -v server` — verbose debugging demo

### What to Explain
- The agent holds decrypted keys in memory — type passphrase once per session
- On macOS: `ssh-add --apple-use-keychain` for permanent storage
- Agent forwarding: extends your auth through jump hosts without copying keys
- Security hardening: disable PasswordAuthentication, disable root login
- After hardening: test with a second terminal BEFORE closing your current session!
- Verbose mode (-v) for debugging any SSH issue

### Key Points to Hit
- SSH agent eliminates passphrase fatigue
- NEVER disable password auth before confirming key auth works
- Always keep a backup session open when changing SSH config
- -v, -vv, -vvv for increasing debug detail

---

## Segment 8: Troubleshooting and Wrap-Up (4-5 minutes)

### What to Show
- Common error messages and their fixes (from the lesson)
- `ssh -v` output walkthrough for a failing connection
- `ssh-keygen -R hostname` to fix host key changed warning

### What to Explain
- "Permission denied (publickey)" — check key, check permissions, check authorized_keys
- "Host key changed" — server reinstalled, remove old fingerprint
- "Connection refused" — SSH not running or wrong port
- "Connection timed out" — firewall or wrong IP
- "Too many authentication failures" — use IdentitiesOnly
- Always use -v to diagnose before guessing

### Key Points to Hit
- Most SSH problems are permissions problems
- -v is your first debugging tool
- Preview: next lesson is firewalls with UFW and iptables

---

## Technical Requirements
- Local machine with SSH installed
- At least one VPS to SSH into (ideally two for tunneling/jump host demos)
- Pre-existing password-based access to demonstrate key setup
- Terminal with good font size

## Common Mistakes to Avoid During Recording
- Moving too fast through ssh-keygen prompts — explain each one
- Not clearly showing the difference between public and private keys
- Skipping the permissions discussion — this causes 80% of student SSH issues
- Not demonstrating the trailing slash rsync behavior clearly enough
- Forgetting to emphasize: NEVER put private keys on remote servers
