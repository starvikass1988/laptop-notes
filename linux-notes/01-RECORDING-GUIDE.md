# Recording Guide: File 01 — Welcome to Linux & VPS Setup

**Total Estimated Time:** 35-40 minutes

---

## Segment 1: Introduction and Why Linux Matters (4 minutes)

**What to show:**
- Title slide or terminal with course name
- Brief browser view of job listings mentioning Linux/DevOps

**What to explain:**
- Who this course is for (aspiring DevOps engineers, developers wanting server skills)
- Why Linux dominates the server world (90%+ of servers run Linux)
- What students will be able to do by the end of this episode

**Key moments:**
- Emphasize that every single deployment pipeline, container, and cloud server they will ever touch runs Linux
- Set expectations: by the end of this episode, they will have a live server on the internet

---

## Segment 2: The New House Story (3 minutes)

**What to show:**
- Can use a simple whiteboard or just talk to camera

**What to explain:**
- Walk through the analogy from `01-welcome-and-vps-setup.md`, Story section
- Map each analogy piece to the real concept: address = IP, master key = root password, changing locks = SSH hardening

**Key moments:**
- Make the connection clear: "Just like you would not leave the master key under the doormat, we will not leave root password login enabled"

---

## Segment 3: Purchasing a VPS — Live Demo (5 minutes)

**What to show:**
- Screen recording of signing up on DigitalOcean (or provider of choice)
- Walk through selecting: Ubuntu 22.04, smallest plan, nearest region
- Show the SSH key upload option vs password option

**What to explain:**
- Difference between VPS providers and when to choose which
- Why Ubuntu 22.04 LTS (Long Term Support, huge community, most tutorials target it)
- Explain what each spec means (vCPU, RAM, SSD)

**Key moments:**
- Pause when the server is created and the IP address is displayed — "This is our address, our house in the cloud"
- Mention the VPS provider comparison table from the lesson file

---

## Segment 4: First SSH Connection (5 minutes)

**What to show:**
- Open terminal on local machine
- Type `ssh root@<ip-address>` live
- Show the fingerprint prompt, type "yes"
- Show the successful login and the root prompt

**What to explain:**
- What SSH is and why it is encrypted
- The fingerprint prompt: what it means and why it appears only the first time
- The difference between `root@myserver:~#` (root, hash symbol) and a normal user prompt

**Key moments:**
- Refer to the ssh command documentation in the lesson file (flags table)
- Highlight the `#` in the prompt — "This hash symbol means you are root. Root can destroy everything. We will fix this shortly."

---

## Segment 5: First Recon Commands (5 minutes)

**What to show:**
- Run `whoami`, `hostname`, `hostname -I`, `uptime`, `uname -a` live on the server
- Run `cat /etc/os-release`, `df -h`, `free -h`

**What to explain:**
- Purpose of each command — these are your "where am I and what am I working with" commands
- Reading the output: what each field means in `free -h` and `df -h`

**Key moments:**
- "These commands are like checking the plumbing and electricity in your new house"
- Point out that `df -h` shows only 9% disk used on a fresh server

---

## Segment 6: System Update (3 minutes)

**What to show:**
- Run `apt update` live, show the output scrolling
- Run `apt upgrade -y` live

**What to explain:**
- Difference between `update` (refresh list) and `upgrade` (install new versions)
- The `-y` flag to auto-confirm
- Why this should be the first thing you do on any new server

**Key moments:**
- "Think of apt update as checking what is available in the store, and apt upgrade as actually buying the latest versions"

---

## Segment 7: Creating a Non-Root User (5 minutes)

**What to show:**
- Run `adduser devops` live, fill in the prompts
- Run `usermod -aG sudo devops`
- Run `id devops` to verify groups
- Open a new terminal tab, SSH as the new user
- Run `whoami` to confirm, then `sudo whoami` to show sudo works

**What to explain:**
- Why running as root is dangerous (one `rm -rf /` away from disaster)
- What sudo is: "superuser do" — temporary elevation
- The `-aG` flag: append to group (emphasize the `a` — without it, you replace all groups)

**Key moments:**
- Show the Mermaid diagram from the lesson file (VPS setup flow) on screen briefly
- Stress: "From this point forward, we NEVER log in as root again"

---

## Segment 8: SSH Key Setup (5 minutes)

**What to show:**
- On LOCAL machine: `ssh-keygen -t ed25519 -C "devops-vps-key"`
- Show the generated files: `ls ~/.ssh/`
- Run `ssh-copy-id -i ~/.ssh/id_ed25519.pub devops@<ip>`
- Test passwordless login from a new terminal

**What to explain:**
- Public key vs private key analogy (public key = lock, private key = key)
- Why ed25519 over RSA (modern, faster, shorter keys)
- What `ssh-copy-id` does behind the scenes (appends to `~/.ssh/authorized_keys`)

**Key moments:**
- Show that login now works without a password prompt
- "Your private key never leaves your machine. The server only has the lock, not the key."

---

## Segment 9: Securing SSH (3 minutes)

**What to show:**
- Edit `/etc/ssh/sshd_config` using nano
- Change `PermitRootLogin` to `no`
- Change `PasswordAuthentication` to `no`
- Restart sshd: `sudo systemctl restart sshd`
- Demonstrate that root login now fails

**What to explain:**
- Why each setting matters
- The critical warning: KEEP YOUR CURRENT SESSION OPEN while testing

**Key moments:**
- "If you lock yourself out, you will need the VPS provider's web console. Always test in a second terminal."
- Show the failed root login attempt as proof the security works

---

## Segment 10: Firewall Setup and Wrap-Up (3 minutes)

**What to show:**
- Run `sudo ufw allow 2222/tcp` (or 22 if you kept default port)
- Run `sudo ufw enable`
- Run `sudo ufw status verbose`

**What to explain:**
- What a firewall does (blocks all ports except the ones you explicitly allow)
- Why you MUST allow SSH before enabling UFW
- Quick mention of ports 80 and 443 for future episodes

**Key moments:**
- "Your server is now locked down. Only SSH traffic can get in. Everything else is blocked."
- Recap the full journey: bought VPS, connected, updated, created user, secured SSH, enabled firewall
- Preview next episode: "Now that we have our house, let us explore the rooms — the Linux filesystem hierarchy"

---

## Post-Recording Notes

- Ensure the VPS IP address is not visible in the final recording, or use a demo IP
- If any command produces an error during recording, keep it in — show how to troubleshoot
- Total demo commands shown: approximately 20-25 commands
- Keep terminal font large enough to read on mobile devices
