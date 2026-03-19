# File 05: File Permissions and Ownership

**Topic:** chmod, chown, chgrp, umask, numeric vs symbolic permissions, special permissions (SUID, SGID, sticky bit)

**WHY THIS MATTERS:** Permissions are the security backbone of every Linux system. A misconfigured permission can expose sensitive data to the entire internet, allow unauthorized users to modify critical files, or prevent your application from running entirely. In DevOps, you will constantly deal with "permission denied" errors, configure web server access, protect secrets files, and set up shared directories. Understanding permissions deeply is not optional — it is a survival skill.

---

## Story: The Bank Locker System

Think of the Linux permission system like the locker room in a large Indian bank — say State Bank of India. Every locker (file) in the bank has three levels of access control:

First, there is the **owner** — the person whose name is on the locker agreement. They have a personal key and can decide what to do with their locker: open it (read), put things in or take things out (write), or use the documents stored inside for transactions (execute).

Second, there is the **group** — perhaps a joint family account. All family members whose names are registered on that account can access the locker, but the primary holder (owner) might restrict what they can do. Maybe the family can view the contents (read) but cannot add or remove items (no write).

Third, there is **others** — everyone else in the world. The bank definitely does not want random strangers accessing any locker. So by default, others have no access at all.

Now, the bank manager (`root`) has a master key that opens every locker regardless of individual permissions. This is exactly what the root user can do in Linux. And the bank also has a **default policy** (umask) — when a new locker is created, it automatically gets a standard set of permissions unless someone specifically changes them.

---

## Permission Bits Diagram

```mermaid
graph TD
    F["File: config.yaml<br/>Permission: rwxr-xr--<br/>Numeric: 754"] --> U["Owner (User)<br/>r w x = 7<br/>Read + Write + Execute"]
    F --> G["Group<br/>r - x = 5<br/>Read + Execute"]
    F --> O["Others<br/>r - - = 4<br/>Read only"]

    subgraph "Permission Bit Values"
        R["r (read) = 4"]
        W["w (write) = 2"]
        X["x (execute) = 1"]
        N["- (none) = 0"]
    end

    subgraph "Common Numeric Permissions"
        P1["755 = rwxr-xr-x (directories, scripts)"]
        P2["644 = rw-r--r-- (regular files)"]
        P3["600 = rw------- (private files)"]
        P4["700 = rwx------ (private directories)"]
        P5["777 = rwxrwxrwx (AVOID! everyone can do everything)"]
    end

    style F fill:#fff9c4
    style U fill:#c8e6c9
    style G fill:#b3e5fc
    style O fill:#ffcdd2
```

---

## Part 1: Understanding Permission Notation

### Reading `ls -l` Output

```bash
ls -l /etc/hostname
```

**EXPECTED OUTPUT:**
```
-rw-r--r-- 1 root root 11 Mar 19 09:00 /etc/hostname
```

Breaking this down:

```
- rw- r-- r--   1   root  root   11   Mar 19 09:00   /etc/hostname
│ │   │   │     │   │     │      │    │               │
│ │   │   │     │   │     │      │    │               └── Filename
│ │   │   │     │   │     │      │    └── Last modified date
│ │   │   │     │   │     │      └── Size in bytes
│ │   │   │     │   │     └── Group owner
│ │   │   │     │   └── User owner
│ │   │   │     └── Hard link count
│ │   │   └── Others: r-- (read only)
│ │   └── Group: r-- (read only)
│ └── Owner: rw- (read + write)
└── File type: - (regular file), d (directory), l (symlink)
```

### File Type Indicators

| Character | Meaning |
|-----------|---------|
| `-` | Regular file |
| `d` | Directory |
| `l` | Symbolic link |
| `b` | Block device |
| `c` | Character device |
| `p` | Named pipe (FIFO) |
| `s` | Socket |

### Permission Bits — Numeric Values

| Permission | Symbol | Numeric Value |
|------------|--------|--------------|
| Read | `r` | 4 |
| Write | `w` | 2 |
| Execute | `x` | 1 |
| None | `-` | 0 |

### Calculating Numeric Permissions

Each permission group (user, group, others) is a sum:

| Permissions | Calculation | Numeric |
|-------------|-------------|---------|
| `rwx` | 4+2+1 | 7 |
| `rw-` | 4+2+0 | 6 |
| `r-x` | 4+0+1 | 5 |
| `r--` | 4+0+0 | 4 |
| `--x` | 0+0+1 | 1 |
| `---` | 0+0+0 | 0 |

### Common Permission Patterns

| Numeric | Symbolic | Typical Use |
|---------|----------|-------------|
| `644` | `rw-r--r--` | Regular files (configs, documents) |
| `755` | `rwxr-xr-x` | Directories, executable scripts |
| `600` | `rw-------` | Private files (SSH keys, secrets) |
| `700` | `rwx------` | Private directories |
| `664` | `rw-rw-r--` | Shared group files |
| `775` | `rwxrwxr-x` | Shared group directories |
| `444` | `r--r--r--` | Read-only for everyone |
| `000` | `----------` | No access for anyone (except root) |

---

## Part 2: Changing Permissions — `chmod`

### Command: `chmod`

**SYNTAX:**
```bash
chmod [options] mode file(s)
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-R` | Recursive (apply to directory and all contents) |
| `-v` | Verbose (show changes) |
| `-c` | Report only when changes are made |
| `--reference=FILE` | Copy permissions from another file |

### Numeric Mode Examples

```bash
# Make a file readable/writable by owner only
chmod 600 secret.key
ls -l secret.key
```

**EXPECTED OUTPUT:**
```
-rw------- 1 devops devops 1024 Mar 19 10:00 secret.key
```

```bash
# Make a script executable
chmod 755 deploy.sh
ls -l deploy.sh
```

**EXPECTED OUTPUT:**
```
-rwxr-xr-x 1 devops devops 256 Mar 19 10:00 deploy.sh
```

```bash
# Make a directory and contents accessible only to owner
chmod -R 700 ~/private-dir/
```

### Symbolic Mode

Symbolic mode uses letters and operators:

**Who:**
| Letter | Meaning |
|--------|---------|
| `u` | User (owner) |
| `g` | Group |
| `o` | Others |
| `a` | All (user + group + others) |

**Operators:**
| Operator | Meaning |
|----------|---------|
| `+` | Add permission |
| `-` | Remove permission |
| `=` | Set exact permission |

**Examples:**

```bash
# Add execute permission for the owner
chmod u+x script.sh
ls -l script.sh
```

**EXPECTED OUTPUT:**
```
-rwxr--r-- 1 devops devops 100 Mar 19 10:00 script.sh
```

```bash
# Remove write permission from group and others
chmod go-w shared-file.txt
```

```bash
# Set exact permissions: owner=rwx, group=rx, others=nothing
chmod u=rwx,g=rx,o= config-dir/
ls -ld config-dir/
```

**EXPECTED OUTPUT:**
```
drwxr-x--- 2 devops devops 4096 Mar 19 10:00 config-dir/
```

```bash
# Add execute for everyone
chmod a+x run-tests.sh
```

```bash
# Remove all permissions for others
chmod o= private-doc.txt
```

### Recursive Permission Changes

```bash
# Set directories to 755 and files to 644 (common web pattern)
find /var/www/html -type d -exec chmod 755 {} \;
find /var/www/html -type f -exec chmod 644 {} \;
```

---

## Part 3: Changing Ownership — `chown`

### Command: `chown`

Changes the owner and/or group of files.

**SYNTAX:**
```bash
chown [options] owner[:group] file(s)
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-R` | Recursive |
| `-v` | Verbose |
| `--reference=FILE` | Copy ownership from another file |

### Examples:

```bash
# Change owner to devops
sudo chown devops myfile.txt
ls -l myfile.txt
```

**EXPECTED OUTPUT:**
```
-rw-r--r-- 1 devops root 100 Mar 19 10:00 myfile.txt
```

```bash
# Change owner and group
sudo chown devops:devops myfile.txt
ls -l myfile.txt
```

**EXPECTED OUTPUT:**
```
-rw-r--r-- 1 devops devops 100 Mar 19 10:00 myfile.txt
```

```bash
# Change only the group (note the colon before group name)
sudo chown :www-data myfile.txt
ls -l myfile.txt
```

**EXPECTED OUTPUT:**
```
-rw-r--r-- 1 devops www-data 100 Mar 19 10:00 myfile.txt
```

```bash
# Recursive ownership change (common for web directories)
sudo chown -Rv www-data:www-data /var/www/html/
```

**EXPECTED OUTPUT:**
```
changed ownership of '/var/www/html/index.html' from root:root to www-data:www-data
changed ownership of '/var/www/html/' from root:root to www-data:www-data
```

---

## Part 4: Changing Group — `chgrp`

### Command: `chgrp`

Changes only the group ownership. Same result as `chown :group`, but more explicit.

**SYNTAX:**
```bash
chgrp [options] group file(s)
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-R` | Recursive |
| `-v` | Verbose |

### Example:

```bash
sudo chgrp -v developers project-dir/
```

**EXPECTED OUTPUT:**
```
changed group of 'project-dir/' from devops to developers
```

---

## Part 5: Default Permissions — `umask`

### Command: `umask`

The umask (user file creation mask) defines the default permissions for newly created files and directories.

**SYNTAX:**
```bash
umask [mode]
```

### How umask works:

The umask is SUBTRACTED from the maximum permissions:
- Maximum for files: `666` (no execute by default for security)
- Maximum for directories: `777`

| umask | File permissions | Directory permissions |
|-------|-----------------|----------------------|
| `022` | `644` (rw-r--r--) | `755` (rwxr-xr-x) |
| `027` | `640` (rw-r-----) | `750` (rwxr-x---) |
| `077` | `600` (rw-------) | `700` (rwx------) |
| `002` | `664` (rw-rw-r--) | `775` (rwxrwxr-x) |

### Example — Check current umask:

```bash
umask
```

**EXPECTED OUTPUT:**
```
0022
```

### Example — Show in symbolic form:

```bash
umask -S
```

**EXPECTED OUTPUT:**
```
u=rwx,g=rx,o=rx
```

### Example — Test the effect:

```bash
umask 022
touch testfile-022.txt
mkdir testdir-022
ls -la testfile-022.txt testdir-022
```

**EXPECTED OUTPUT:**
```
drwxr-xr-x 2 devops devops 4096 Mar 19 10:00 testdir-022
-rw-r--r-- 1 devops devops    0 Mar 19 10:00 testfile-022.txt
```

```bash
umask 077
touch testfile-077.txt
mkdir testdir-077
ls -la testfile-077.txt testdir-077
```

**EXPECTED OUTPUT:**
```
drwx------ 2 devops devops 4096 Mar 19 10:00 testdir-077
-rw------- 1 devops devops    0 Mar 19 10:00 testfile-077.txt
```

### Setting umask permanently:

Add to `~/.bashrc` or `~/.profile`:
```bash
echo "umask 027" >> ~/.bashrc
```

---

## Part 6: Special Permissions — SUID, SGID, Sticky Bit

### The Fourth Permission Digit

Normal permissions use three digits (e.g., `755`). Special permissions add a fourth digit at the beginning:

| Digit | Permission | Symbol | Purpose |
|-------|-----------|--------|---------|
| `4` | SUID (Set User ID) | `s` in user execute | File runs as file owner, not as the user who executed it |
| `2` | SGID (Set Group ID) | `s` in group execute | File runs as group owner; on directories, new files inherit group |
| `1` | Sticky Bit | `t` in others execute | Only file owner can delete files in directory |

### SUID — Set User ID

When set on an executable, it runs with the permissions of the file OWNER, not the person running it.

**Classic example — `passwd` command:**
```bash
ls -l /usr/bin/passwd
```

**EXPECTED OUTPUT:**
```
-rwsr-xr-x 1 root root 59976 Mar 19 09:00 /usr/bin/passwd
```

> **Notice the `s` in the owner execute position.** This means when ANY user runs `passwd`, it executes as root — because it needs to modify `/etc/shadow`, which only root can write to.

**Setting SUID:**
```bash
chmod u+s myprogram
# or
chmod 4755 myprogram
```

### SGID — Set Group ID

**On files:** The program runs with the group permissions of the file, not the user.

**On directories:** New files created inside inherit the directory's group (extremely useful for shared directories).

**Example — Setting SGID on a shared directory:**
```bash
sudo mkdir /opt/shared-project
sudo chgrp developers /opt/shared-project
sudo chmod 2775 /opt/shared-project
ls -ld /opt/shared-project
```

**EXPECTED OUTPUT:**
```
drwxrwsr-x 2 root developers 4096 Mar 19 10:00 /opt/shared-project
```

> **Notice the `s` in the group execute position.** Now any file created in this directory will automatically belong to the `developers` group.

### Sticky Bit

Prevents users from deleting files they do not own, even if they have write permissions on the directory.

**Classic example — `/tmp`:**
```bash
ls -ld /tmp
```

**EXPECTED OUTPUT:**
```
drwxrwxrwt 8 root root 4096 Mar 19 10:00 /tmp
```

> **Notice the `t` at the end.** Everyone can write to `/tmp`, but you can only delete YOUR files.

**Setting sticky bit:**
```bash
chmod +t shared-directory/
# or
chmod 1777 shared-directory/
```

### Finding files with special permissions:

```bash
# Find all SUID files
sudo find / -perm -4000 -type f 2>/dev/null
```

**EXPECTED OUTPUT:**
```
/usr/bin/passwd
/usr/bin/sudo
/usr/bin/chfn
/usr/bin/chsh
/usr/bin/gpasswd
/usr/bin/mount
/usr/bin/umount
/usr/bin/newgrp
/usr/bin/su
/usr/lib/openssh/ssh-keysign
/usr/lib/dbus-1.0/dbus-daemon-launch-helper
```

```bash
# Find all SGID files
sudo find / -perm -2000 -type f 2>/dev/null | head -5
```

---

## Part 7: Permission Effects on Directories

Permissions behave differently on directories:

| Permission | On Files | On Directories |
|------------|----------|----------------|
| `r` (read) | Can view file contents | Can list directory contents (`ls`) |
| `w` (write) | Can modify file contents | Can create/delete files in directory |
| `x` (execute) | Can run the file | Can `cd` into the directory |

### Example — Directory without execute:

```bash
mkdir testdir
chmod 644 testdir
ls testdir/     # Can list (has r)
cd testdir/     # FAILS — no execute permission
```

**EXPECTED OUTPUT:**
```
bash: cd: testdir/: Permission denied
```

### Example — Directory without read:

```bash
chmod 311 testdir
cd testdir/     # Can enter (has x)
ls testdir/     # FAILS — no read permission
```

**EXPECTED OUTPUT:**
```
ls: cannot open directory 'testdir/': Permission denied
```

> **Key insight:** For directories, `x` (execute) means "can enter/traverse." You need BOTH `r` and `x` to list and navigate into a directory.

---

## Part 8: Real-World Permission Scenarios

### Scenario 1: Web Server Files

```bash
# Nginx/Apache typically runs as www-data user
# Web files should be readable by the web server but not writable
sudo chown -R www-data:www-data /var/www/html/
sudo find /var/www/html -type d -exec chmod 755 {} \;
sudo find /var/www/html -type f -exec chmod 644 {} \;
```

### Scenario 2: SSH Key Permissions

SSH is strict about permissions. Incorrect permissions will cause "Permission denied" errors.

```bash
# SSH directory and keys must be private
chmod 700 ~/.ssh
chmod 600 ~/.ssh/id_ed25519          # Private key
chmod 644 ~/.ssh/id_ed25519.pub      # Public key
chmod 600 ~/.ssh/authorized_keys
chmod 644 ~/.ssh/config              # If you have one
```

### Scenario 3: Application Secrets

```bash
# .env files contain passwords — must be private
chmod 600 .env
chmod 600 database.yml
chmod 600 credentials.json
```

### Scenario 4: Shared Team Directory

```bash
# Create a shared directory where team members can collaborate
sudo groupadd project-team
sudo mkdir /opt/project
sudo chown root:project-team /opt/project
sudo chmod 2775 /opt/project    # SGID ensures group inheritance
```

### Scenario 5: Log Directory

```bash
# Logs should be readable but not modifiable by regular users
sudo chmod 755 /var/log/myapp/
sudo chmod 644 /var/log/myapp/*.log
```

---

## Part 9: Troubleshooting Permission Issues

### Common error messages and fixes:

**"Permission denied" when running a script:**
```bash
bash deploy.sh     # This works (bash reads the file)
./deploy.sh        # This fails without execute permission
chmod +x deploy.sh # Fix: add execute permission
./deploy.sh        # Now it works
```

**"Permission denied" when editing a config file:**
```bash
nano /etc/nginx/nginx.conf    # Fails as regular user
sudo nano /etc/nginx/nginx.conf  # Fix: use sudo
```

**SSH key authentication fails:**
```bash
# Check permissions
ls -la ~/.ssh/
# Fix common issues
chmod 700 ~/.ssh
chmod 600 ~/.ssh/authorized_keys
chmod 600 ~/.ssh/id_ed25519
```

**Checking effective permissions:**
```bash
# What can the current user actually do?
namei -l /path/to/file
```

**EXPECTED OUTPUT:**
```
f: /home/devops/project/config.yaml
drwxr-xr-x root   root   /
drwxr-xr-x root   root   home
drwxr-xr-x devops devops devops
drwxr-xr-x devops devops project
-rw-r--r-- devops devops config.yaml
```

> `namei -l` shows permissions at every level of the path — extremely useful for debugging "permission denied" errors when the file itself has correct permissions but a parent directory does not.

---

## Part 10: Checking and Auditing Permissions

### Useful audit commands:

```bash
# Find world-writable files (security risk)
sudo find / -type f -perm -o+w 2>/dev/null | head -10

# Find files with no owner (orphaned files)
sudo find / -nouser -type f 2>/dev/null

# Find files with no group
sudo find / -nogroup -type f 2>/dev/null

# Find SUID binaries (potential security concern)
sudo find / -perm -4000 -type f 2>/dev/null

# Find files writable by group
find ~/project -perm -g+w -type f
```

---

## Key Takeaways

1. Every file in Linux has three permission sets: owner (user), group, and others, each with read (4), write (2), and execute (1) bits.
2. `chmod` changes permissions using either numeric mode (e.g., `755`) or symbolic mode (e.g., `u+x,g-w`).
3. `chown` changes the owner and group; `chgrp` changes only the group — both require `sudo` for files you do not own.
4. The umask defines default permissions for new files and directories — `022` is the standard default, giving `644` for files and `755` for directories.
5. SUID (`chmod u+s`) makes an executable run as the file owner — used by commands like `passwd` to modify root-owned files.
6. SGID (`chmod g+s`) on directories causes new files to inherit the directory's group — essential for shared team directories.
7. The sticky bit (`chmod +t`) on directories prevents users from deleting files they do not own — used on `/tmp`.
8. Directory permissions differ from file permissions: `x` means "can enter," `r` means "can list contents," `w` means "can create/delete files."
9. SSH is extremely strict about permissions — wrong permissions on `~/.ssh/` or key files will cause authentication failures.
10. Use `namei -l` to trace permissions through every directory in a path when debugging "permission denied" errors.
