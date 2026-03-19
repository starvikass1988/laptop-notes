# File 07: Lab — Permissions and Users

**Topic:** Hands-on lab — create users, manage permissions, set up shared directories, configure sudoers

**WHY THIS MATTERS:** Permissions and user management are where theory meets reality. You can memorize chmod and useradd all day, but until you actually create users, set up a shared project, debug a "permission denied" error, and configure sudo access, you do not truly understand it. This lab simulates real-world scenarios you will face in your first week as a DevOps engineer.

---

## Prerequisites

Before starting this lab, make sure you have:

1. A running VPS with Ubuntu 22.04
2. SSH access as your non-root user with sudo privileges (e.g., `devops`)
3. Completed Episodes 05 (Permissions) and 06 (Users, Groups, Sudo)

### Verify your setup:

```bash
whoami
```

**EXPECTED OUTPUT:**
```
devops
```

```bash
sudo -l
```

**EXPECTED OUTPUT (should include):**
```
User devops may run the following commands on devops-lab:
    (ALL : ALL) ALL
```

---

## Exercise 1: User Creation and Group Setup (Estimated Time: 15 minutes)

### Task 1.1: Create the development team

Create three users representing a small development team:

```bash
sudo adduser alice
# Set password: alice123 (for lab purposes only)
# Full Name: Alice Developer

sudo adduser bob
# Set password: bob123
# Full Name: Bob Tester

sudo adduser charlie
# Set password: charlie123
# Full Name: Charlie DevOps
```

**Verify all users exist:**
```bash
grep -E "alice|bob|charlie" /etc/passwd
```

**EXPECTED OUTPUT:**
```
alice:x:1002:1002:Alice Developer,,,:/home/alice:/bin/bash
bob:x:1003:1003:Bob Tester,,,:/home/bob:/bin/bash
charlie:x:1004:1004:Charlie DevOps,,,:/home/charlie:/bin/bash
```

### Task 1.2: Create project groups

```bash
sudo groupadd webapp-dev
sudo groupadd qa-team
sudo groupadd devops-team
```

**Verify:**
```bash
grep -E "webapp-dev|qa-team|devops-team" /etc/group
```

**EXPECTED OUTPUT:**
```
webapp-dev:x:1005:
qa-team:x:1006:
devops-team:x:1007:
```

### Task 1.3: Assign users to groups

```bash
# Alice is a developer
sudo usermod -aG webapp-dev alice

# Bob is a tester and also helps with development
sudo usermod -aG qa-team,webapp-dev bob

# Charlie is DevOps and has access to everything
sudo usermod -aG devops-team,webapp-dev,qa-team charlie
sudo usermod -aG sudo charlie   # Charlie gets sudo access
```

**Verify group memberships:**
```bash
id alice
id bob
id charlie
```

**EXPECTED OUTPUT:**
```
uid=1002(alice) gid=1002(alice) groups=1002(alice),1005(webapp-dev)
uid=1003(bob) gid=1003(bob) groups=1003(bob),1005(webapp-dev),1006(qa-team)
uid=1004(charlie) gid=1004(charlie) groups=1004(charlie),27(sudo),1005(webapp-dev),1006(qa-team),1007(devops-team)
```

### Task 1.4: Verify group members

```bash
getent group webapp-dev
getent group qa-team
getent group devops-team
```

**EXPECTED OUTPUT:**
```
webapp-dev:x:1005:alice,bob,charlie
qa-team:x:1006:bob,charlie
devops-team:x:1007:charlie
```

---

## Exercise 2: Shared Project Directory Setup (Estimated Time: 15 minutes)

### Task 2.1: Create the project directory structure

```bash
sudo mkdir -p /opt/webapp/{src,config,logs,deploy,tests}
sudo mkdir -p /opt/webapp/src/{frontend,backend,shared}
```

**Verify:**
```bash
tree /opt/webapp/
```

**EXPECTED OUTPUT:**
```
/opt/webapp/
├── config
├── deploy
├── logs
├── src
│   ├── backend
│   ├── frontend
│   └── shared
└── tests

8 directories, 0 files
```

### Task 2.2: Set ownership and SGID

```bash
# Set group ownership to webapp-dev
sudo chown -R root:webapp-dev /opt/webapp/

# Set SGID so new files inherit the group
sudo chmod -R 2775 /opt/webapp/

# Verify
ls -la /opt/webapp/
```

**EXPECTED OUTPUT:**
```
total 28
drwxrwsr-x 7 root webapp-dev 4096 Mar 19 10:00 .
drwxr-xr-x 4 root root       4096 Mar 19 10:00 ..
drwxrwsr-x 2 root webapp-dev 4096 Mar 19 10:00 config
drwxrwsr-x 2 root webapp-dev 4096 Mar 19 10:00 deploy
drwxrwsr-x 2 root webapp-dev 4096 Mar 19 10:00 logs
drwxrwsr-x 5 root webapp-dev 4096 Mar 19 10:00 src
drwxrwsr-x 2 root webapp-dev 4096 Mar 19 10:00 tests
```

> **Notice the `s` in the group permission — SGID is set!**

### Task 2.3: Test as Alice (developer)

```bash
sudo su - alice

# Alice should be able to create files in the project
touch /opt/webapp/src/backend/server.js
echo "const express = require('express');" > /opt/webapp/src/backend/server.js

# Check ownership — group should be webapp-dev (inherited from SGID)
ls -la /opt/webapp/src/backend/
```

**EXPECTED OUTPUT:**
```
total 12
drwxrwsr-x 2 root  webapp-dev 4096 Mar 19 10:00 .
drwxrwsr-x 5 root  webapp-dev 4096 Mar 19 10:00 ..
-rw-rw-r-- 1 alice webapp-dev   35 Mar 19 10:00 server.js
```

> **The file belongs to group `webapp-dev` even though Alice created it — SGID at work!**

```bash
# Exit Alice's session
exit
```

### Task 2.4: Test as Bob (tester)

```bash
sudo su - bob

# Bob should be able to read Alice's code
cat /opt/webapp/src/backend/server.js
```

**EXPECTED OUTPUT:**
```
const express = require('express');
```

```bash
# Bob should be able to create test files
echo "test('server starts', () => { /* ... */ });" > /opt/webapp/tests/server.test.js
ls -la /opt/webapp/tests/
```

**EXPECTED OUTPUT:**
```
total 12
drwxrwsr-x 2 root webapp-dev 4096 Mar 19 10:00 .
drwxrwsr-x 7 root webapp-dev 4096 Mar 19 10:00 ..
-rw-rw-r-- 1 bob  webapp-dev   44 Mar 19 10:00 server.test.js
```

```bash
exit
```

### Task 2.5: Restrict the config directory

Configuration files should be writable only by devops-team:

```bash
sudo chown -R root:devops-team /opt/webapp/config/
sudo chmod 2770 /opt/webapp/config/

# Verify
ls -la /opt/webapp/ | grep config
```

**EXPECTED OUTPUT:**
```
drwxrws--- 2 root devops-team 4096 Mar 19 10:00 config
```

### Task 2.6: Test config access

```bash
# Charlie (devops-team member) can write to config
sudo su - charlie
echo "DB_HOST=localhost" > /opt/webapp/config/database.env
ls -la /opt/webapp/config/
exit
```

**EXPECTED OUTPUT:**
```
total 12
drwxrws--- 2 root    devops-team 4096 Mar 19 10:00 .
drwxrwsr-x 7 root    webapp-dev  4096 Mar 19 10:00 ..
-rw-rw-r-- 1 charlie devops-team   19 Mar 19 10:00 database.env
```

```bash
# Alice (NOT in devops-team) cannot access config
sudo su - alice
cat /opt/webapp/config/database.env
```

**EXPECTED OUTPUT:**
```
cat: /opt/webapp/config/database.env: Permission denied
```

```bash
ls /opt/webapp/config/
```

**EXPECTED OUTPUT:**
```
ls: cannot open directory '/opt/webapp/config/': Permission denied
```

```bash
exit
```

---

## Exercise 3: Permission Scenarios (Estimated Time: 15 minutes)

### Task 3.1: Secret files

Create files with different security levels:

```bash
# Create a directory for secrets
sudo mkdir /opt/webapp/secrets
sudo chown root:devops-team /opt/webapp/secrets
sudo chmod 2770 /opt/webapp/secrets

# Create a secret file as Charlie
sudo su - charlie
echo "API_KEY=sk-abc123xyz" > /opt/webapp/secrets/api-keys.env
chmod 600 /opt/webapp/secrets/api-keys.env
ls -la /opt/webapp/secrets/
exit
```

**EXPECTED OUTPUT:**
```
total 12
drwxrws--- 2 root    devops-team 4096 Mar 19 10:00 .
drwxrwsr-x 8 root    webapp-dev  4096 Mar 19 10:00 ..
-rw------- 1 charlie devops-team   22 Mar 19 10:00 api-keys.env
```

> **Only Charlie can read the api-keys.env file** — even though the directory is accessible to devops-team, the file itself has 600 permissions.

### Task 3.2: Make scripts executable

```bash
# Create a deployment script
sudo su - charlie
cat > /opt/webapp/deploy/deploy.sh << 'EOF'
#!/bin/bash
echo "Deploying webapp..."
echo "Date: $(date)"
echo "User: $(whoami)"
echo "Deploy complete!"
EOF

# Check permissions
ls -l /opt/webapp/deploy/deploy.sh
```

**EXPECTED OUTPUT:**
```
-rw-rw-r-- 1 charlie webapp-dev 95 Mar 19 10:00 deploy.sh
```

```bash
# Try to run it — fails without execute permission
/opt/webapp/deploy/deploy.sh
```

**EXPECTED OUTPUT:**
```
bash: /opt/webapp/deploy/deploy.sh: Permission denied
```

```bash
# Fix: add execute permission
chmod 775 /opt/webapp/deploy/deploy.sh
/opt/webapp/deploy/deploy.sh
```

**EXPECTED OUTPUT:**
```
Deploying webapp...
Date: Thu Mar 19 10:00:00 UTC 2026
User: charlie
Deploy complete!
```

```bash
exit
```

### Task 3.3: Test as different users

```bash
# Alice can run the deploy script (she is in webapp-dev)
sudo su - alice
/opt/webapp/deploy/deploy.sh
exit
```

**EXPECTED OUTPUT:**
```
Deploying webapp...
Date: Thu Mar 19 10:00:00 UTC 2026
User: alice
Deploy complete!
```

### Task 3.4: Create read-only documentation

```bash
sudo su - charlie
mkdir -p /opt/webapp/docs
echo "# Webapp Documentation" > /opt/webapp/docs/README.md
echo "Version 1.0" >> /opt/webapp/docs/README.md

# Make it read-only for everyone
chmod 444 /opt/webapp/docs/README.md
ls -l /opt/webapp/docs/README.md
```

**EXPECTED OUTPUT:**
```
-r--r--r-- 1 charlie webapp-dev 37 Mar 19 10:00 README.md
```

```bash
# Try to modify it — should fail
echo "Adding more" >> /opt/webapp/docs/README.md
```

**EXPECTED OUTPUT:**
```
bash: /opt/webapp/docs/README.md: Permission denied
```

```bash
exit
```

---

## Exercise 4: Sudo Configuration (Estimated Time: 10 minutes)

### Task 4.1: Create a restricted sudo rule for Alice

Alice should only be able to restart and check the status of services:

```bash
sudo visudo -f /etc/sudoers.d/alice
```

Add the following content:
```
alice ALL=(root) NOPASSWD: /usr/bin/systemctl status *, /usr/bin/systemctl restart nginx, /usr/bin/journalctl -u nginx*
```

### Task 4.2: Test Alice's sudo access

```bash
sudo su - alice

# This should work
sudo systemctl status ssh
```

**EXPECTED OUTPUT:**
```
● ssh.service - OpenBSD Secure Shell server
     Loaded: loaded (/lib/systemd/system/ssh.service; enabled; vendor preset: enabled)
     Active: active (running) since ...
```

```bash
# This should work (checking journal)
sudo journalctl -u nginx --no-pager -n 5

# This should FAIL (Alice cannot install packages)
sudo apt update
```

**EXPECTED OUTPUT:**
```
[sudo] password for alice:
Sorry, user alice is not allowed to execute '/usr/bin/apt update' as root on devops-lab.
```

```bash
# Check what Alice can do
sudo -l
exit
```

**EXPECTED OUTPUT:**
```
User alice may run the following commands on devops-lab:
    (root) NOPASSWD: /usr/bin/systemctl status *, /usr/bin/systemctl restart nginx, /usr/bin/journalctl -u nginx*
```

### Task 4.3: Create a broader rule for Charlie

```bash
sudo visudo -f /etc/sudoers.d/charlie
```

Add:
```
charlie ALL=(ALL:ALL) ALL
```

### Task 4.4: Verify sudoers files

```bash
sudo ls -la /etc/sudoers.d/
```

**EXPECTED OUTPUT:**
```
total 20
drwxr-xr-x   2 root root 4096 Mar 19 10:00 .
drwxr-xr-x 100 root root 4096 Mar 19 10:00 ..
-r--r-----   1 root root  120 Mar 19 10:00 alice
-r--r-----   1 root root   30 Mar 19 10:00 charlie
-r--r-----   1 root root   33 Mar 19 09:00 README
```

---

## Exercise 5: Permission Debugging (Estimated Time: 10 minutes)

### Task 5.1: The broken permissions scenario

Simulate a common production issue:

```bash
# Create a file that should be served by a web server
sudo mkdir -p /var/www/testsite
sudo echo "<h1>Hello World</h1>" | sudo tee /var/www/testsite/index.html
sudo chown root:root /var/www/testsite/index.html
sudo chmod 600 /var/www/testsite/index.html

# Check: can www-data read it?
sudo -u www-data cat /var/www/testsite/index.html
```

**EXPECTED OUTPUT:**
```
cat: /var/www/testsite/index.html: Permission denied
```

### Task 5.2: Debug using namei

```bash
namei -l /var/www/testsite/index.html
```

**EXPECTED OUTPUT:**
```
f: /var/www/testsite/index.html
drwxr-xr-x root root   /
drwxr-xr-x root root   var
drwxr-xr-x root root   www
drwxr-xr-x root root   testsite
-rw------- root root   index.html
```

> **Found it!** The file has 600 permissions — only root can read it. www-data is "others" and has no access.

### Task 5.3: Fix the issue

```bash
sudo chmod 644 /var/www/testsite/index.html
sudo chown www-data:www-data /var/www/testsite/index.html

# Verify the fix
sudo -u www-data cat /var/www/testsite/index.html
```

**EXPECTED OUTPUT:**
```
<h1>Hello World</h1>
```

### Task 5.4: Fix a broken SSH key scenario

```bash
# Simulate wrong permissions on SSH directory
sudo su - alice
mkdir -p ~/.ssh
echo "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAItest alice@test" > ~/.ssh/authorized_keys

# Set WRONG permissions (too open)
chmod 777 ~/.ssh
chmod 666 ~/.ssh/authorized_keys

# Check
ls -la ~/.ssh/
```

**EXPECTED OUTPUT:**
```
total 12
drwxrwxrwx 2 alice alice 4096 Mar 19 10:00 .
drwxr-xr-x 3 alice alice 4096 Mar 19 10:00 ..
-rw-rw-rw- 1 alice alice   60 Mar 19 10:00 authorized_keys
```

```bash
# Fix the permissions
chmod 700 ~/.ssh
chmod 600 ~/.ssh/authorized_keys

# Verify
ls -la ~/.ssh/
```

**EXPECTED OUTPUT:**
```
total 12
drwx------ 2 alice alice 4096 Mar 19 10:00 .
drwxr-xr-x 3 alice alice 4096 Mar 19 10:00 ..
-rw------- 1 alice alice   60 Mar 19 10:00 authorized_keys
```

```bash
exit
```

---

## Exercise 6: Audit and Reporting (Estimated Time: 10 minutes)

### Task 6.1: List all human users

```bash
awk -F: '$3 >= 1000 && $3 < 65534 {print $1, $3, $7}' /etc/passwd
```

**EXPECTED OUTPUT:**
```
devops 1001 /bin/bash
alice 1002 /bin/bash
bob 1003 /bin/bash
charlie 1004 /bin/bash
```

### Task 6.2: List all groups and their members

```bash
for group in webapp-dev qa-team devops-team; do
    echo "=== $group ==="
    getent group "$group"
done
```

**EXPECTED OUTPUT:**
```
=== webapp-dev ===
webapp-dev:x:1005:alice,bob,charlie
=== qa-team ===
qa-team:x:1006:bob,charlie
=== devops-team ===
devops-team:x:1007:charlie
```

### Task 6.3: Find files with special permissions

```bash
# Find SUID files
echo "=== SUID Files ==="
sudo find / -perm -4000 -type f 2>/dev/null | head -5

# Find world-writable files in the project
echo "=== World-Writable Files ==="
find /opt/webapp -perm -o+w -type f 2>/dev/null

# Find files not owned by expected groups
echo "=== Files with unexpected ownership ==="
find /opt/webapp -not -group webapp-dev -not -group devops-team -type f 2>/dev/null
```

### Task 6.4: Check who logged in recently

```bash
# Last login information
lastlog 2>/dev/null | grep -v "Never"

# Currently logged in users
who

# Detailed user activity
w
```

---

## Cleanup

Remove all lab users, groups, and directories:

```bash
# Remove sudoers files first
sudo rm -f /etc/sudoers.d/alice
sudo rm -f /etc/sudoers.d/charlie

# Remove users (and their home directories)
sudo userdel -r alice
sudo userdel -r bob
sudo userdel -r charlie

# Remove groups
sudo groupdel webapp-dev 2>/dev/null
sudo groupdel qa-team 2>/dev/null
sudo groupdel devops-team 2>/dev/null

# Remove project directories
sudo rm -rf /opt/webapp
sudo rm -rf /var/www/testsite

# Verify cleanup
grep -E "alice|bob|charlie" /etc/passwd
```

**EXPECTED OUTPUT:**
```
(no output — users are gone)
```

```bash
grep -E "webapp-dev|qa-team|devops-team" /etc/group
```

**EXPECTED OUTPUT:**
```
(no output — groups are gone)
```

```bash
ls /opt/webapp
```

**EXPECTED OUTPUT:**
```
ls: cannot access '/opt/webapp': No such file or directory
```

---

## Key Takeaways

1. Creating users with `adduser` and assigning them to groups with `usermod -aG` is the foundation of access control.
2. SGID on shared directories (`chmod 2775`) ensures that all files created inside inherit the directory's group — essential for team collaboration.
3. Restricting directory access by changing the group and using `chmod 2770` effectively creates private team spaces.
4. File-level permissions (like `chmod 600`) add an extra layer beyond directory permissions — defense in depth.
5. Scripts must have execute permission (`chmod +x`) to run directly; without it, you get "Permission denied."
6. Custom sudo rules in `/etc/sudoers.d/` allow fine-grained control — give users only the commands they need.
7. `namei -l` is the best tool for debugging "permission denied" — it shows permissions at every level of the path.
8. SSH is extremely strict about permissions: `~/.ssh` must be 700, private keys must be 600, `authorized_keys` must be 600.
9. Auditing user access regularly (checking groups, sudo rules, last logins) is a critical security practice.
10. Always clean up test users and groups after lab exercises — stale accounts are a security risk.
