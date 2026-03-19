# File 06: Users, Groups, and Sudo

**Topic:** useradd, usermod, groupadd, passwd, /etc/passwd, /etc/shadow, sudo, visudo, and the complete user management system

**WHY THIS MATTERS:** Every process on a Linux server runs as some user. Every file is owned by some user and group. Every permission check asks "who is this user?" Understanding how users and groups work is essential for setting up secure servers, managing team access, running services correctly, and debugging authentication issues. In a DevOps role, you will create service accounts, manage team permissions, configure sudo access, and audit who has access to what.

---

## Story: The Housing Society

Think of a Linux system like a large housing society (apartment complex) in India — say, a 200-flat complex in Pune or Bangalore.

Every resident (user) has a unique flat number (UID) and a name on the society register (/etc/passwd). When they moved in, they were given a set of keys and set up their own lock combination (password stored in /etc/shadow). The society also has different committees (groups) — the maintenance committee, the parking committee, the cultural committee. A resident can be a member of multiple committees, and being on a committee gives you access to certain shared resources (the parking lot, the community hall, the gym).

Now, the society chairman (root) has the master key to everything. But day-to-day operations do not need the chairman. Instead, the society has appointed a few trusted secretaries who can act on behalf of the chairman when needed — they just need to show their ID and say "I am authorized." This is exactly what `sudo` does. The list of authorized secretaries is maintained in a special register (the sudoers file), and only the chairman can modify this register (using `visudo`).

When a new resident moves in (`useradd`), the society creates their entry in the register, assigns them a flat, and gives them basic committee memberships. When someone moves out (`userdel`), their entry is removed. And if a resident needs to join a new committee or change their flat details, the secretary updates the records (`usermod`).

---

## User and Group Architecture

```mermaid
graph TD
    subgraph "User Identity"
        U["User Account<br/>Username + UID"]
        U --> PASSWD["/etc/passwd<br/>Public info: name, UID, GID, home, shell"]
        U --> SHADOW["/etc/shadow<br/>Private: encrypted password, aging"]
    end

    subgraph "Group Membership"
        G1["Primary Group<br/>(GID in /etc/passwd)"]
        G2["Supplementary Groups<br/>(listed in /etc/group)"]
        U --> G1
        U --> G2
    end

    subgraph "Privilege Escalation"
        S["sudo<br/>Temporary root access"]
        S --> SUDOERS["/etc/sudoers<br/>Who can sudo what"]
        S --> VISUDO["visudo<br/>Safe editor for sudoers"]
    end

    subgraph "Key Files"
        PASSWD
        SHADOW
        GROUP["/etc/group<br/>Group definitions"]
        GSHADOW["/etc/gshadow<br/>Group passwords"]
    end

    style U fill:#c8e6c9
    style S fill:#fff9c4
    style SHADOW fill:#ffcdd2
    style SUDOERS fill:#ffcdd2
```

---

## Part 1: Understanding User Accounts

### The `/etc/passwd` File

This file contains one line per user account. Despite the name, it does NOT contain passwords (they moved to `/etc/shadow` for security).

```bash
cat /etc/passwd | head -5
```

**EXPECTED OUTPUT:**
```
root:x:0:0:root:/root:/bin/bash
daemon:x:1:1:daemon:/usr/sbin:/usr/sbin/nologin
bin:x:2:2:bin:/bin:/usr/sbin/nologin
sys:x:3:3:sys:/dev:/usr/sbin/nologin
sync:x:4:65534:sync:/bin:/bin/sync
```

### Field breakdown:

```
root : x : 0 : 0 : root : /root : /bin/bash
  │    │   │   │    │       │        │
  │    │   │   │    │       │        └── Login shell
  │    │   │   │    │       └── Home directory
  │    │   │   │    └── GECOS (comment/full name)
  │    │   │   └── Primary Group ID (GID)
  │    │   └── User ID (UID)
  │    └── Password placeholder (x = stored in /etc/shadow)
  └── Username
```

### See your own user's entry:
```bash
grep devops /etc/passwd
```

**EXPECTED OUTPUT:**
```
devops:x:1001:1001:DevOps User,,,:/home/devops:/bin/bash
```

### Important UID ranges:

| UID Range | Purpose |
|-----------|---------|
| `0` | Root (superuser) |
| `1-999` | System/service accounts |
| `1000+` | Regular user accounts |

---

### The `/etc/shadow` File

Contains the encrypted passwords and password aging information. Only root can read this file.

```bash
sudo cat /etc/shadow | head -3
```

**EXPECTED OUTPUT:**
```
root:$y$j9T$abc123...:19800:0:99999:7:::
daemon:*:19570:0:99999:7:::
bin:*:19570:0:99999:7:::
```

### Field breakdown:

```
devops : $y$j9T$hash... : 19800 : 0 : 99999 : 7 : : :
  │           │            │      │     │      │  │ │ │
  │           │            │      │     │      │  │ │ └── Reserved
  │           │            │      │     │      │  │ └── Expiration date
  │           │            │      │     │      │  └── Inactive days
  │           │            │      │     │      └── Warning days before expiry
  │           │            │      │     └── Maximum password age (days)
  │           │            │      └── Minimum password age (days)
  │           │            └── Last password change (days since Jan 1, 1970)
  │           └── Encrypted password
  └── Username
```

**Password field special values:**
| Value | Meaning |
|-------|---------|
| `$y$...` or `$6$...` | Hashed password |
| `*` | Account disabled, no password login possible |
| `!` | Account locked |
| `!!` | Password never set |

---

### The `/etc/group` File

```bash
cat /etc/group | head -10
```

**EXPECTED OUTPUT:**
```
root:x:0:
daemon:x:1:
bin:x:2:
sys:x:3:
adm:x:4:syslog,devops
tty:x:5:
disk:x:6:
lp:x:7:
mail:x:8:
news:x:9:
```

### Field breakdown:

```
sudo : x : 27 : devops,admin
  │    │    │       │
  │    │    │       └── Member list (comma-separated)
  │    │    └── Group ID (GID)
  │    └── Group password placeholder
  └── Group name
```

```bash
grep sudo /etc/group
```

**EXPECTED OUTPUT:**
```
sudo:x:27:devops
```

---

## Part 2: Creating Users — `useradd` and `adduser`

### Command: `useradd` (low-level)

**SYNTAX:**
```bash
sudo useradd [options] username
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-m` | Create home directory |
| `-d PATH` | Specify home directory path |
| `-s SHELL` | Set login shell |
| `-g GROUP` | Set primary group |
| `-G GROUPS` | Set supplementary groups (comma-separated) |
| `-c "COMMENT"` | Set GECOS (full name, description) |
| `-e DATE` | Account expiration date (YYYY-MM-DD) |
| `-r` | Create system account (UID < 1000) |
| `-u UID` | Specify UID manually |

### Example — Create a regular user:
```bash
sudo useradd -m -s /bin/bash -c "Backend Developer" backend-dev
```

**EXPECTED OUTPUT:**
```
(no output means success)
```

**Verify:**
```bash
grep backend-dev /etc/passwd
```

**EXPECTED OUTPUT:**
```
backend-dev:x:1002:1002:Backend Developer:/home/backend-dev:/bin/bash
```

```bash
ls -la /home/backend-dev/
```

**EXPECTED OUTPUT:**
```
total 20
drwxr-xr-x 2 backend-dev backend-dev 4096 Mar 19 10:00 .
drwxr-xr-x 4 root        root        4096 Mar 19 10:00 ..
-rw-r--r-- 1 backend-dev backend-dev  220 Mar 19 10:00 .bash_logout
-rw-r--r-- 1 backend-dev backend-dev 3771 Mar 19 10:00 .bashrc
-rw-r--r-- 1 backend-dev backend-dev  807 Mar 19 10:00 .profile
```

### Command: `adduser` (friendly wrapper)

`adduser` is a higher-level, interactive command that calls `useradd` internally. It is easier to use and the preferred method on Debian/Ubuntu.

```bash
sudo adduser frontend-dev
```

**EXPECTED OUTPUT:**
```
Adding user `frontend-dev' ...
Adding new group `frontend-dev' (1003) ...
Adding new user `frontend-dev' (1003) with group `frontend-dev' ...
Creating home directory `/home/frontend-dev' ...
Copying files from `/etc/skel' ...
New password:
Retype new password:
passwd: password updated successfully
Changing the user information for frontend-dev
Enter the new value, or press ENTER for the default
	Full Name []: Frontend Developer
	Room Number []:
	Work Phone []:
	Home Phone []:
	Other []:
Is the information correct? [Y/n] Y
```

### Key difference:

| Feature | `useradd` | `adduser` |
|---------|-----------|-----------|
| Creates home directory | Only with `-m` flag | Automatically |
| Sets password | Must use `passwd` separately | Prompts during creation |
| Interactive | No | Yes |
| Copies skeleton files | Only with `-m` | Automatically |
| Debian/Ubuntu specific | No (works everywhere) | Yes |

---

## Part 3: Setting Passwords — `passwd`

### Command: `passwd`

**SYNTAX:**
```bash
passwd [options] [username]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-l` | Lock the account |
| `-u` | Unlock the account |
| `-d` | Delete password (allow passwordless login) |
| `-e` | Force password change at next login |
| `-S` | Show password status |
| `-n MIN` | Minimum days between password changes |
| `-x MAX` | Maximum days before password must change |
| `-w WARN` | Days before expiry to warn |

### Example — Set password for another user (as root/sudo):
```bash
sudo passwd backend-dev
```

**EXPECTED OUTPUT:**
```
New password:
Retype new password:
passwd: password updated successfully
```

### Example — Check password status:
```bash
sudo passwd -S backend-dev
```

**EXPECTED OUTPUT:**
```
backend-dev P 03/19/2026 0 99999 7 -1
```

**Status fields:** Username, Status (P=password set, L=locked, NP=no password), last change, min, max, warn, inactive.

### Example — Lock an account:
```bash
sudo passwd -l backend-dev
sudo passwd -S backend-dev
```

**EXPECTED OUTPUT:**
```
passwd: password expiry information changed.
backend-dev L 03/19/2026 0 99999 7 -1
```

### Example — Force password change at next login:
```bash
sudo passwd -e backend-dev
```

---

## Part 4: Modifying Users — `usermod`

### Command: `usermod`

**SYNTAX:**
```bash
sudo usermod [options] username
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-aG GROUP` | Append to supplementary group(s) |
| `-g GROUP` | Change primary group |
| `-d PATH` | Change home directory |
| `-m` | Move home directory contents (use with `-d`) |
| `-s SHELL` | Change login shell |
| `-l NEWNAME` | Change username |
| `-L` | Lock account |
| `-U` | Unlock account |
| `-e DATE` | Set account expiration |
| `-c "COMMENT"` | Change GECOS field |

### Example — Add user to sudo group:
```bash
sudo usermod -aG sudo backend-dev
id backend-dev
```

**EXPECTED OUTPUT:**
```
uid=1002(backend-dev) gid=1002(backend-dev) groups=1002(backend-dev),27(sudo)
```

> **CRITICAL WARNING:** Always use `-aG` (with the `a` for append). Using just `-G` without `-a` REPLACES all supplementary groups, removing the user from every group except the one you specified.

### Example — Add user to multiple groups:
```bash
sudo usermod -aG docker,www-data backend-dev
```

### Example — Change the login shell:
```bash
sudo usermod -s /bin/zsh backend-dev
grep backend-dev /etc/passwd
```

**EXPECTED OUTPUT:**
```
backend-dev:x:1002:1002:Backend Developer:/home/backend-dev:/bin/zsh
```

### Example — Rename a user:
```bash
sudo usermod -l senior-dev backend-dev
grep senior-dev /etc/passwd
```

---

## Part 5: Managing Groups — `groupadd`, `groupmod`, `groupdel`

### Command: `groupadd`

**SYNTAX:**
```bash
sudo groupadd [options] groupname
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-g GID` | Specify GID manually |
| `-r` | Create system group (GID < 1000) |

### Example:
```bash
sudo groupadd developers
sudo groupadd -g 2000 devops-team
grep -E "developers|devops-team" /etc/group
```

**EXPECTED OUTPUT:**
```
developers:x:1004:
devops-team:x:2000:
```

### Command: `groupmod`

```bash
# Rename a group
sudo groupmod -n engineering developers
grep engineering /etc/group
```

**EXPECTED OUTPUT:**
```
engineering:x:1004:
```

### Command: `groupdel`

```bash
sudo groupdel devops-team
```

### Viewing group memberships:

```bash
# See all groups for a user
groups devops
```

**EXPECTED OUTPUT:**
```
devops : devops sudo
```

```bash
# See all groups for the current user
id
```

**EXPECTED OUTPUT:**
```
uid=1001(devops) gid=1001(devops) groups=1001(devops),27(sudo)
```

```bash
# See members of a specific group
getent group sudo
```

**EXPECTED OUTPUT:**
```
sudo:x:27:devops,backend-dev
```

---

## Part 6: Deleting Users — `userdel`

### Command: `userdel`

**SYNTAX:**
```bash
sudo userdel [options] username
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-r` | Remove home directory and mail spool |
| `-f` | Force removal even if user is logged in |

### Example — Remove user but keep home directory:
```bash
sudo userdel frontend-dev
ls /home/frontend-dev    # Home directory still exists
```

### Example — Remove user AND home directory:
```bash
sudo userdel -r frontend-dev
ls /home/frontend-dev
```

**EXPECTED OUTPUT:**
```
ls: cannot access '/home/frontend-dev': No such file or directory
```

---

## Part 7: Creating System/Service Accounts

Service accounts are used to run applications (like nginx, mysql, redis). They should NOT have login capability.

### Example — Create a service account:
```bash
sudo useradd -r -s /usr/sbin/nologin -d /opt/myapp -c "My Application Service" myapp
grep myapp /etc/passwd
```

**EXPECTED OUTPUT:**
```
myapp:x:998:998:My Application Service:/opt/myapp:/usr/sbin/nologin
```

> **Notice:** UID 998 (below 1000 = system account) and shell is `/usr/sbin/nologin` (cannot login interactively).

### Verify login is disabled:
```bash
sudo su - myapp
```

**EXPECTED OUTPUT:**
```
This account is currently not available.
```

---

## Part 8: Understanding `sudo`

### How sudo works:

1. User types `sudo command`
2. System checks `/etc/sudoers` to see if the user is authorized
3. User enters THEIR OWN password (not root's password)
4. If authorized, command runs as root (or the specified user)
5. Sudo access is cached for 15 minutes by default (no repeated password prompts)

### Basic sudo commands:

```bash
# Run a command as root
sudo apt update

# Run a command as a specific user
sudo -u www-data whoami
```

**EXPECTED OUTPUT:**
```
www-data
```

```bash
# Open a root shell
sudo -i
```

**EXPECTED OUTPUT:**
```
root@devops-lab:~#
```

```bash
# Run a command and preserve environment
sudo -E env | grep HOME

# Check what sudo privileges you have
sudo -l
```

**EXPECTED OUTPUT (sudo -l):**
```
Matching Defaults entries for devops on devops-lab:
    env_reset, mail_badpass,
    secure_path=/usr/local/sbin\:/usr/local/bin\:/usr/sbin\:/usr/bin\:/sbin\:/bin\:/snap/bin

User devops may run the following commands on devops-lab:
    (ALL : ALL) ALL
```

---

## Part 9: The Sudoers File and `visudo`

### Command: `visudo`

The ONLY safe way to edit `/etc/sudoers`. It validates syntax before saving — a syntax error in sudoers can lock everyone out of sudo.

```bash
sudo visudo
```

### Sudoers file format:

```
# User privilege specification
root    ALL=(ALL:ALL) ALL

# Allow members of group sudo to execute any command
%sudo   ALL=(ALL:ALL) ALL

# Custom rules
devops  ALL=(ALL:ALL) ALL
backend-dev ALL=(ALL) /usr/bin/systemctl, /usr/bin/journalctl
```

### Format breakdown:

```
devops    ALL = (ALL : ALL)    ALL
  │        │      │     │       │
  │        │      │     │       └── Commands allowed
  │        │      │     └── As which group
  │        │      └── As which user
  │        └── On which hosts
  └── Username (or %groupname)
```

### Practical sudoers examples:

```bash
# Allow a user to restart nginx only
backend-dev ALL=(root) NOPASSWD: /usr/bin/systemctl restart nginx

# Allow a group to manage Docker
%docker-admins ALL=(root) /usr/bin/docker, /usr/bin/docker-compose

# Allow a user to run all commands without password (DANGEROUS for production)
deploy-bot ALL=(ALL) NOPASSWD: ALL
```

### Using the sudoers.d directory (RECOMMENDED):

Instead of editing the main sudoers file, create files in `/etc/sudoers.d/`:

```bash
sudo visudo -f /etc/sudoers.d/backend-dev
```

Add:
```
backend-dev ALL=(root) NOPASSWD: /usr/bin/systemctl restart nginx, /usr/bin/systemctl status nginx
```

**Verify:**
```bash
ls -la /etc/sudoers.d/
```

**EXPECTED OUTPUT:**
```
total 16
drwxr-xr-x   2 root root 4096 Mar 19 10:00 .
drwxr-xr-x 100 root root 4096 Mar 19 10:00 ..
-r--r-----   1 root root  100 Mar 19 10:00 backend-dev
-r--r-----   1 root root   33 Mar 19 09:00 README
```

> **Best practice:** Always use `/etc/sudoers.d/` for custom rules. This keeps the main sudoers file clean and makes it easier to manage per-user rules.

---

## Part 10: Practical User Management Scenarios

### Scenario 1: Onboarding a new developer

```bash
# Create the user
sudo adduser new-developer

# Add to relevant groups
sudo usermod -aG sudo,docker,developers new-developer

# Set up SSH key access
sudo mkdir -p /home/new-developer/.ssh
sudo cp /tmp/new-developer-key.pub /home/new-developer/.ssh/authorized_keys
sudo chown -R new-developer:new-developer /home/new-developer/.ssh
sudo chmod 700 /home/new-developer/.ssh
sudo chmod 600 /home/new-developer/.ssh/authorized_keys
```

### Scenario 2: Offboarding a departing employee

```bash
# Lock the account immediately
sudo passwd -l departing-user

# Check their running processes
ps -u departing-user

# Kill their processes if any
sudo pkill -u departing-user

# Remove from all groups
sudo deluser departing-user sudo
sudo deluser departing-user docker

# Backup their home directory
sudo tar -czf /backup/departing-user-home.tar.gz /home/departing-user/

# Remove the user and home directory
sudo userdel -r departing-user
```

### Scenario 3: Creating a shared project directory

```bash
# Create the group
sudo groupadd project-alpha

# Add team members
sudo usermod -aG project-alpha dev1
sudo usermod -aG project-alpha dev2
sudo usermod -aG project-alpha dev3

# Create shared directory with SGID
sudo mkdir /opt/project-alpha
sudo chown root:project-alpha /opt/project-alpha
sudo chmod 2775 /opt/project-alpha

# Now any file created by dev1, dev2, or dev3 in this directory
# will automatically belong to the project-alpha group
```

### Scenario 4: Audit user access

```bash
# List all users with login shells
grep -v '/nologin\|/false' /etc/passwd

# List all users in the sudo group
getent group sudo

# Check last login times
lastlog | grep -v "Never logged in"

# Check currently logged in users
who
w
```

**EXPECTED OUTPUT (w):**
```
 10:30:00 up  1:30,  2 users,  load average: 0.00, 0.01, 0.05
USER     TTY      FROM             LOGIN@   IDLE   JCPU   PCPU WHAT
devops   pts/0    192.168.1.100    10:00    0.00s  0.05s  0.00s w
devops   pts/1    192.168.1.100    10:15    5:00   0.02s  0.01s bash
```

---

## Part 11: Switching Users

### Command: `su`

**SYNTAX:**
```bash
su [options] [username]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-` or `-l` | Login shell (load user's environment) |
| `-c "COMMAND"` | Run a single command as the user |
| `-s SHELL` | Specify shell to use |

### Example:
```bash
# Switch to root (requires root password)
su -

# Switch to another user
su - backend-dev

# Run a single command as another user
su -c "whoami" backend-dev
```

### `su` vs `sudo`:

| Feature | `su` | `sudo` |
|---------|------|--------|
| Password needed | Target user's password | YOUR password |
| Scope | Full shell as target user | Single command (or session with `-i`) |
| Logging | Minimal | Every command is logged |
| Best for | Switching to service accounts | Day-to-day admin tasks |

---

## Key Takeaways

1. `/etc/passwd` contains public user information (username, UID, home, shell); `/etc/shadow` contains encrypted passwords — only root can read it.
2. UIDs below 1000 are system/service accounts; UIDs 1000+ are regular users; UID 0 is always root.
3. `adduser` is the friendly, interactive way to create users on Debian/Ubuntu; `useradd` is the low-level command that works everywhere.
4. Always use `usermod -aG` (with the `-a` for append) when adding users to groups — without `-a`, you REPLACE all existing group memberships.
5. `passwd` manages passwords; use `-l` to lock accounts, `-e` to force password change, and `-S` to check status.
6. Service accounts should use `/usr/sbin/nologin` as their shell and have no password set.
7. `sudo` lets authorized users run commands as root using their OWN password; the authorization list is in `/etc/sudoers`.
8. Always use `visudo` to edit sudoers — it validates syntax and prevents lockouts.
9. Use `/etc/sudoers.d/` for custom rules instead of editing the main sudoers file directly.
10. User management is a lifecycle: onboard (create + groups + SSH), maintain (modify, audit), and offboard (lock + backup + delete).
