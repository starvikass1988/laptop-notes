# Recording Guide: File 06 — Users, Groups, and Sudo

**Total Estimated Time:** 40-45 minutes

---

## Segment 1: Introduction and Story (4 minutes)

**What to show:**
- Terminal connected to VPS

**What to explain:**
- Walk through the Housing Society analogy from `06-users-groups-and-sudo.md`, Story section
- Map: residents = users, flat number = UID, society register = /etc/passwd, committees = groups, chairman = root, authorized secretaries = sudoers

**Key moments:**
- "User management is a daily task in DevOps — onboarding, offboarding, access control"
- "Understanding these concepts prevents security breaches"

---

## Segment 2: The Key Files — /etc/passwd, /etc/shadow, /etc/group (6 minutes)

**What to show:**
- `cat /etc/passwd | head -10` — walk through the fields
- `grep devops /etc/passwd` — show the current user's entry
- `sudo cat /etc/shadow | head -5` — show encrypted passwords (explain why sudo is needed)
- `cat /etc/group | head -10`
- `grep sudo /etc/group` — show who has sudo access
- Show the Mermaid architecture diagram from the lesson file

**What to explain:**
- Walk through each field of /etc/passwd using the breakdown from the lesson
- Why passwords moved from /etc/passwd to /etc/shadow (security)
- The UID ranges: 0 = root, 1-999 = system, 1000+ = regular users
- How /etc/group maps groups to members

**Key moments:**
- "These three files are the identity database of Linux — know them well"
- Point out nologin shells for system accounts: "daemon, bin, sys — these cannot log in"

---

## Segment 3: Creating Users — useradd vs adduser (6 minutes)

**What to show:**
- `sudo useradd -m -s /bin/bash -c "Backend Developer" backend-dev`
- `grep backend-dev /etc/passwd` — verify
- `ls -la /home/backend-dev/` — show home directory
- `sudo adduser frontend-dev` — show the interactive process
- Compare entries: `grep -E "backend|frontend" /etc/passwd`

**What to explain:**
- useradd is low-level, requires flags for home directory and shell
- adduser is the friendly wrapper — interactive, creates home, prompts for password
- The difference table from the lesson file
- What /etc/skel contains and how it populates new home directories

**Key moments:**
- "On Debian/Ubuntu, use adduser for interactive creation. Use useradd in scripts where you need precise control."

---

## Segment 4: Passwords and Account Management (4 minutes)

**What to show:**
- `sudo passwd backend-dev` — set a password
- `sudo passwd -S backend-dev` — check status
- `sudo passwd -l backend-dev` — lock account
- `sudo passwd -S backend-dev` — show L status
- `sudo passwd -u backend-dev` — unlock
- `sudo passwd -e backend-dev` — force password change

**What to explain:**
- passwd with a username (as sudo) sets another user's password
- passwd without a username changes your own password
- Account locking vs deletion — lock first, investigate, then decide
- Password status codes: P, L, NP

**Key moments:**
- "When an employee leaves, LOCK first, delete later. Locking is instant and reversible."

---

## Segment 5: Modifying Users — usermod (5 minutes)

**What to show:**
- `sudo usermod -aG sudo backend-dev` — add to sudo group
- `id backend-dev` — verify groups
- `sudo usermod -aG docker,www-data backend-dev` — add to multiple groups
- `id backend-dev` — show all groups
- `sudo usermod -s /bin/zsh backend-dev` — change shell (if zsh installed)
- `grep backend-dev /etc/passwd`

**What to explain:**
- The CRITICAL difference between `-aG` (append) and `-G` (replace)
- Demonstrate the danger: show what `-G sudo` alone would do (remove from all other groups)
- Other useful flags: `-d` for home directory, `-l` for renaming

**Key moments:**
- "If you remember ONE thing from this episode, remember the `-a` in `-aG`. Forgetting it can lock a user out of everything."
- Repeat it: "Always -aG, never just -G"

---

## Segment 6: Managing Groups (4 minutes)

**What to show:**
- `sudo groupadd developers`
- `sudo groupadd -g 2000 devops-team`
- `grep -E "developers|devops-team" /etc/group`
- `sudo usermod -aG developers backend-dev`
- `groups backend-dev`
- `getent group developers`
- `sudo groupdel devops-team`

**What to explain:**
- Groups are the mechanism for shared access to files and directories
- Primary group vs supplementary groups
- `groups` command vs `id` command for checking memberships
- `getent group` to see members of a group

**Key moments:**
- "Groups plus SGID directories (from the permissions episode) is how teams collaborate on Linux"

---

## Segment 7: Service/System Accounts (3 minutes)

**What to show:**
- `sudo useradd -r -s /usr/sbin/nologin -d /opt/myapp -c "My App Service" myapp`
- `grep myapp /etc/passwd` — show low UID and nologin shell
- `sudo su - myapp` — show "account not available"
- Show existing system accounts: `grep nologin /etc/passwd | head -5`

**What to explain:**
- Service accounts run applications, not humans
- nologin shell prevents interactive access
- Low UIDs (below 1000) distinguish system accounts from human accounts
- Examples: www-data (nginx), mysql, postgres, redis

**Key moments:**
- "Never run services as root. Create a dedicated service account."

---

## Segment 8: sudo and the Sudoers File (6 minutes)

**What to show:**
- `sudo -l` — show current sudo privileges
- `sudo whoami` — show it runs as root
- `sudo -u www-data whoami` — run as a specific user
- `sudo visudo` — open the sudoers file, walk through the format
- `sudo visudo -f /etc/sudoers.d/backend-dev` — create a custom rule
- Add a restricted rule: `backend-dev ALL=(root) NOPASSWD: /usr/bin/systemctl restart nginx`
- Test the rule

**What to explain:**
- How sudo works: checks sudoers, uses YOUR password, runs as target user
- The sudoers format: who, where, as-whom, what-commands
- Why visudo is mandatory (syntax validation)
- The sudoers.d directory approach (cleaner, modular)
- NOPASSWD: when to use it (deployment scripts, CI/CD) and when not to (human users)

**Key moments:**
- "NEVER edit /etc/sudoers with nano directly — always use visudo"
- "A typo in sudoers can lock you out of sudo entirely"
- Show the sudoers format breakdown from the lesson

---

## Segment 9: Practical Scenarios — Onboarding and Offboarding (5 minutes)

**What to show:**
- Walk through Scenario 1 (Onboarding) from the lesson file — create user, add groups, set up SSH
- Walk through Scenario 2 (Offboarding) — lock, backup, remove
- `who` and `w` commands to see logged-in users
- `lastlog | grep -v "Never"` to see last logins

**What to explain:**
- The complete lifecycle: create, configure, audit, decommission
- Why backup before deletion is critical
- How to audit who has access (grep sudo group, check sudoers.d)

**Key moments:**
- "In a real company, user management is tied to HR processes. When someone leaves, their access must be revoked within minutes."

---

## Segment 10: su vs sudo and Recap (3 minutes)

**What to show:**
- `su - backend-dev` — switch user (needs their password)
- `sudo -i` — get root shell (needs YOUR password)
- Compare the two approaches

**What to explain:**
- su requires the target user's password; sudo requires your password
- sudo logs everything; su does not
- Modern best practice: use sudo, avoid sharing the root password
- Recap Key Takeaways from the lesson file
- Preview next episode: "Lab time — putting permissions and users together"

**Key moments:**
- "In production, the root password should be locked in a vault. Everyone uses sudo."

---

## Post-Recording Notes

- Clean up test users after recording: `sudo userdel -r backend-dev`, `sudo userdel -r frontend-dev`
- Remove custom sudoers files: `sudo rm /etc/sudoers.d/backend-dev`
- Remove test groups: `sudo groupdel developers`, `sudo groupdel engineering`
- Total demo commands: approximately 40-45 commands
- This episode has more explanation than demos — balance terminal time with whiteboard-style explanations
