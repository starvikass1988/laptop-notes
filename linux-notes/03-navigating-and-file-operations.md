# File 03: Navigating and File Operations

**Topic:** Essential file operations — cp, mv, rm, find, locate, ln (hard/soft links), stat, file

**WHY THIS MATTERS:** Files are the fundamental unit of everything in Linux. Your application code is files. Your configuration is files. Your logs are files. Your deployment scripts are files. A DevOps engineer who cannot efficiently copy, move, find, and link files is like a carpenter who cannot use a hammer. These commands are not just basics — they are commands you will use hundreds of times a day for your entire career.

---

## Story: The Filing Clerk

Imagine you are a filing clerk in a large Indian corporate office — the kind with rows of steel cabinets filled with thousands of files. Your boss asks you to do many things every day: copy a document and send it to another department (`cp`), move a file from one cabinet to another (`mv`), destroy confidential documents in the shredder (`rm`), find a specific file among thousands of cabinets (`find`), or create a quick reference shortcut so that the same file can be accessed from two different cabinets without making a physical copy (`ln`).

Now, a smart clerk does not open every single cabinet to find a file. Instead, they keep an index register — a master list of every file and which cabinet it is in. This is exactly what `locate` does: it searches a pre-built database instead of going through every cabinet. But the index is only updated periodically, so very new files might not be in it yet. That is why `find` exists too — it actually walks through every cabinet in real time.

And sometimes, the boss says: "I do not care what is inside the file, just tell me what type of document it is — is it a photograph, a legal document, or a spreadsheet?" That is the `file` command. And "Give me every detail about this file — when was it created, last modified, who owns it, how big is it" — that is `stat`.

---

## File Operations Overview

```mermaid
graph LR
    subgraph "Create & Copy"
        A[touch] --> B["Create empty file"]
        C[cp] --> D["Copy files/directories"]
        E[mkdir] --> F["Create directories"]
    end

    subgraph "Move & Rename"
        G[mv] --> H["Move or rename"]
    end

    subgraph "Delete"
        I[rm] --> J["Remove files"]
        K[rmdir] --> L["Remove empty dirs"]
    end

    subgraph "Find & Inspect"
        M[find] --> N["Real-time search"]
        O[locate] --> P["Database search"]
        Q[file] --> R["Identify file type"]
        S[stat] --> T["Detailed file info"]
    end

    subgraph "Link"
        U[ln] --> V["Hard link"]
        W["ln -s"] --> X["Symbolic link"]
    end

    style A fill:#c8e6c9
    style G fill:#fff9c4
    style I fill:#ffcdd2
    style M fill:#e1bee7
    style U fill:#b3e5fc
```

---

## Part 1: Copying Files and Directories — `cp`

### Command: `cp`

**SYNTAX:**
```bash
cp [options] source destination
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-r` | Recursive (required for directories) |
| `-v` | Verbose — show each file being copied |
| `-i` | Interactive — prompt before overwriting |
| `-p` | Preserve permissions, timestamps, and ownership |
| `-u` | Update — copy only when source is newer |
| `-a` | Archive — equivalent to `-rpL` (preserves everything) |
| `-n` | No clobber — do not overwrite existing files |

### Example — Copy a single file:
```bash
cp /etc/hostname /tmp/hostname-backup
```

**EXPECTED OUTPUT:**
```
(no output means success)
```

### Example — Copy with verbose:
```bash
cp -v /etc/hosts /tmp/hosts-backup
```

**EXPECTED OUTPUT:**
```
'/etc/hosts' -> '/tmp/hosts-backup'
```

### Example — Copy a directory recursively:
```bash
cp -rv /etc/ssh/ /tmp/ssh-backup/
```

**EXPECTED OUTPUT:**
```
'/etc/ssh/' -> '/tmp/ssh-backup/'
'/etc/ssh/moduli' -> '/tmp/ssh-backup/moduli'
'/etc/ssh/ssh_config' -> '/tmp/ssh-backup/ssh_config'
'/etc/ssh/ssh_config.d' -> '/tmp/ssh-backup/ssh_config.d'
'/etc/ssh/sshd_config' -> '/tmp/ssh-backup/sshd_config'
'/etc/ssh/ssh_host_ecdsa_key.pub' -> '/tmp/ssh-backup/ssh_host_ecdsa_key.pub'
'/etc/ssh/ssh_host_ed25519_key.pub' -> '/tmp/ssh-backup/ssh_host_ed25519_key.pub'
'/etc/ssh/ssh_host_rsa_key.pub' -> '/tmp/ssh-backup/ssh_host_rsa_key.pub'
```

### Example — Archive copy (preserves everything):
```bash
sudo cp -a /var/log/auth.log /tmp/auth-log-backup
```

---

## Part 2: Moving and Renaming Files — `mv`

### Command: `mv`

`mv` does two things: moves files to a new location AND renames files. There is no separate "rename" command.

**SYNTAX:**
```bash
mv [options] source destination
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-v` | Verbose — show what is being moved |
| `-i` | Interactive — prompt before overwriting |
| `-n` | No clobber — do not overwrite |
| `-u` | Update — move only when source is newer |
| `-f` | Force — do not prompt |

### Example — Rename a file:
```bash
mv oldname.txt newname.txt
```

**EXPECTED OUTPUT:**
```
(no output means success)
```

### Example — Move a file to another directory:
```bash
mv report.txt /home/devops/documents/
```

### Example — Move with verbose:
```bash
mv -v config.bak /tmp/
```

**EXPECTED OUTPUT:**
```
renamed 'config.bak' -> '/tmp/config.bak'
```

### Example — Move multiple files:
```bash
mv file1.txt file2.txt file3.txt /home/devops/archive/
```

> **Key insight:** Moving a file within the same filesystem is nearly instant (it just updates the directory entry). Moving across filesystems is equivalent to copy + delete.

---

## Part 3: Deleting Files and Directories — `rm`

### Command: `rm`

**SYNTAX:**
```bash
rm [options] file(s)
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-r` | Recursive — remove directories and contents |
| `-f` | Force — no prompts, ignore nonexistent files |
| `-i` | Interactive — prompt before each removal |
| `-v` | Verbose — show each file being removed |
| `-d` | Remove empty directories |

### Example — Remove a single file:
```bash
rm oldfile.txt
```

### Example — Remove with confirmation:
```bash
rm -i important-file.txt
```

**EXPECTED OUTPUT:**
```
rm: remove regular file 'important-file.txt'? y
```

### Example — Remove a directory and all its contents:
```bash
rm -rv /tmp/ssh-backup/
```

**EXPECTED OUTPUT:**
```
removed '/tmp/ssh-backup/moduli'
removed '/tmp/ssh-backup/ssh_config'
removed '/tmp/ssh-backup/ssh_config.d'
removed '/tmp/ssh-backup/sshd_config'
removed '/tmp/ssh-backup/ssh_host_ecdsa_key.pub'
removed '/tmp/ssh-backup/ssh_host_ed25519_key.pub'
removed '/tmp/ssh-backup/ssh_host_rsa_key.pub'
removed directory '/tmp/ssh-backup/'
```

### The DANGEROUS Command:
```bash
# NEVER run this. EVER.
# rm -rf /
# This deletes EVERYTHING on the entire system. No confirmation. No undo.
# Modern systems have safeguards, but NEVER test this.
```

> **DevOps Safety Rule:** Always double-check your `rm` commands before pressing Enter. Use `rm -i` when in doubt. There is NO recycle bin in Linux. Deleted means deleted.

### Command: `rmdir`

Removes ONLY empty directories. Safer than `rm -r`.

**SYNTAX:**
```bash
rmdir directory_name
```

**EXPECTED OUTPUT (on non-empty directory):**
```
rmdir: failed to remove 'mydir': Directory not empty
```

---

## Part 4: Finding Files — `find`

### Command: `find`

The most powerful file search tool. Searches the filesystem in real time.

**SYNTAX:**
```bash
find [path] [expression]
```

**Common FLAGS/Expressions:**
| Expression | Purpose |
|------------|---------|
| `-name "pattern"` | Search by filename (case-sensitive) |
| `-iname "pattern"` | Search by filename (case-insensitive) |
| `-type f` | Find only files |
| `-type d` | Find only directories |
| `-size +10M` | Files larger than 10 MB |
| `-size -1k` | Files smaller than 1 KB |
| `-mtime -7` | Modified in last 7 days |
| `-mtime +30` | Modified more than 30 days ago |
| `-user username` | Files owned by a specific user |
| `-perm 644` | Files with specific permissions |
| `-empty` | Empty files or directories |
| `-maxdepth N` | Limit search depth |
| `-exec CMD {} \;` | Execute a command on each result |

### Example — Find all `.conf` files in /etc:
```bash
find /etc -name "*.conf" -type f 2>/dev/null | head -10
```

**EXPECTED OUTPUT:**
```
/etc/adduser.conf
/etc/debconf.conf
/etc/deluser.conf
/etc/host.conf
/etc/ld.so.conf
/etc/logrotate.conf
/etc/mke2fs.conf
/etc/nsswitch.conf
/etc/pam.conf
/etc/resolv.conf
```

### Example — Find files larger than 10MB:
```bash
sudo find / -type f -size +10M 2>/dev/null | head -10
```

**EXPECTED OUTPUT:**
```
/usr/lib/x86_64-linux-gnu/libLLVM-14.so.1
/usr/lib/x86_64-linux-gnu/libicudata.so.70.1
/var/cache/apt/pkgcache.bin
/boot/vmlinuz-5.15.0-91-generic
/boot/initrd.img-5.15.0-91-generic
```

### Example — Find files modified in the last 24 hours:
```bash
find /var/log -type f -mtime 0
```

**EXPECTED OUTPUT:**
```
/var/log/syslog
/var/log/auth.log
/var/log/kern.log
```

### Example — Find and delete all `.tmp` files:
```bash
find /tmp -name "*.tmp" -type f -exec rm -v {} \;
```

**EXPECTED OUTPUT:**
```
removed '/tmp/session_abc123.tmp'
removed '/tmp/cache_xyz.tmp'
```

### Example — Find empty directories:
```bash
find /home/devops -type d -empty
```

### Example — Find files owned by a specific user:
```bash
find /home -user devops -type f | head -5
```

---

## Part 5: Quick File Search — `locate`

### Command: `locate`

Searches a pre-built database for filenames. Much faster than `find` but may not show recently created files.

**SYNTAX:**
```bash
locate [options] pattern
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-i` | Case-insensitive search |
| `-c` | Show count of matches only |
| `-l N` | Limit output to N results |
| `-r` | Use regex pattern |

### Install and update the database:
```bash
sudo apt install mlocate
sudo updatedb
```

### Example:
```bash
locate sshd_config
```

**EXPECTED OUTPUT:**
```
/etc/ssh/sshd_config
/usr/share/man/man5/sshd_config.5.gz
/usr/share/openssh/sshd_config
```

### Example — Case-insensitive:
```bash
locate -i readme
```

### Update the database manually:
```bash
sudo updatedb
```

> **When to use `find` vs `locate`:** Use `locate` for quick filename searches. Use `find` when you need to search by size, date, permissions, or need guaranteed current results.

---

## Part 6: Links — `ln`

### Understanding Hard Links and Symbolic Links

```mermaid
graph TD
    subgraph "Hard Link"
        F1["file-a.txt"] --> I1["Inode 12345<br/>(actual data on disk)"]
        F2["file-b.txt (hard link)"] --> I1
    end

    subgraph "Symbolic (Soft) Link"
        F3["original.txt"] --> I2["Inode 67890<br/>(actual data on disk)"]
        F4["shortcut.txt (symlink)"] -->|"points to path"| F3
    end

    style I1 fill:#fff9c4
    style I2 fill:#fff9c4
    style F4 fill:#b3e5fc
    style F2 fill:#c8e6c9
```

### Command: `ln`

**SYNTAX:**
```bash
ln [options] target link_name
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-s` | Create symbolic (soft) link |
| `-v` | Verbose |
| `-f` | Force — remove existing destination file |

### Hard Links

A hard link is another name for the same data on disk. Both the original and the hard link point to the same inode.

**Example:**
```bash
echo "Hello World" > original.txt
ln original.txt hardlink.txt
ls -li original.txt hardlink.txt
```

**EXPECTED OUTPUT:**
```
131073 -rw-r--r-- 2 devops devops 12 Mar 19 10:00 hardlink.txt
131073 -rw-r--r-- 2 devops devops 12 Mar 19 10:00 original.txt
```

> **Notice:** Both files have the SAME inode number (131073) and the link count is 2. Editing one edits the other. Deleting one does NOT delete the data — the data persists until ALL hard links are removed.

### Symbolic (Soft) Links

A symbolic link is a pointer to a file path. It is like a Windows shortcut.

**Example:**
```bash
ln -s /etc/hostname /tmp/hostname-link
ls -l /tmp/hostname-link
```

**EXPECTED OUTPUT:**
```
lrwxrwxrwx 1 devops devops 13 Mar 19 10:00 /tmp/hostname-link -> /etc/hostname
```

> **Notice:** The `l` at the beginning indicates a symbolic link. The arrow shows what it points to.

### Key Differences:

| Feature | Hard Link | Symbolic Link |
|---------|-----------|---------------|
| Same inode? | Yes | No (has its own inode) |
| Cross filesystem? | No | Yes |
| Link to directories? | No (usually) | Yes |
| Survives target deletion? | Yes (data persists) | No (becomes broken/dangling) |
| Size | Same as original | Small (stores only the path) |

### Broken symbolic link example:
```bash
echo "test" > /tmp/myfile.txt
ln -s /tmp/myfile.txt /tmp/mylink
cat /tmp/mylink        # Works
rm /tmp/myfile.txt
cat /tmp/mylink        # Broken!
```

**EXPECTED OUTPUT:**
```
cat: /tmp/mylink: No such file or directory
```

```bash
ls -l /tmp/mylink
```

**EXPECTED OUTPUT (broken link shown in red on most terminals):**
```
lrwxrwxrwx 1 devops devops 15 Mar 19 10:00 /tmp/mylink -> /tmp/myfile.txt
```

---

## Part 7: File Information — `stat`

### Command: `stat`

Displays detailed information about a file or filesystem.

**SYNTAX:**
```bash
stat [options] file
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-f` | Display filesystem status instead of file status |
| `-c FORMAT` | Display in custom format |

### Example:
```bash
stat /etc/hostname
```

**EXPECTED OUTPUT:**
```
  File: /etc/hostname
  Size: 11        	Blocks: 8          IO Block: 4096   regular file
Device: fc01h/64513d	Inode: 262198      Links: 1
Access: (0644/-rw-r--r--)  Uid: (    0/    root)   Gid: (    0/    root)
Access: 2026-03-19 10:00:00.000000000 +0000
Modify: 2026-03-19 09:00:00.000000000 +0000
Change: 2026-03-19 09:00:00.000000000 +0000
 Birth: 2026-03-19 09:00:00.000000000 +0000
```

### Understanding the timestamps:
| Timestamp | Meaning |
|-----------|---------|
| Access | Last time the file content was read |
| Modify | Last time the file content was changed |
| Change | Last time the file metadata (permissions, owner) was changed |
| Birth | When the file was created (not always available) |

---

## Part 8: Identifying File Types — `file`

### Command: `file`

Determines the type of a file by examining its content, not its extension.

**SYNTAX:**
```bash
file [options] filename(s)
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-i` | Output MIME type |
| `-b` | Brief — omit filename in output |

### Examples:
```bash
file /etc/hostname
```

**EXPECTED OUTPUT:**
```
/etc/hostname: ASCII text
```

```bash
file /usr/bin/python3
```

**EXPECTED OUTPUT:**
```
/usr/bin/python3: symbolic link to python3.10
```

```bash
file /bin/ls
```

**EXPECTED OUTPUT:**
```
/bin/ls: ELF 64-bit LSB pie executable, x86-64, version 1 (SYSV), dynamically linked, interpreter /lib64/ld-linux-x86-64.so.2, BuildID[sha1]=..., for GNU/Linux 3.2.0, stripped
```

```bash
file /boot/vmlinuz-5.15.0-91-generic
```

**EXPECTED OUTPUT:**
```
/boot/vmlinuz-5.15.0-91-generic: Linux kernel x86 boot executable bzImage, version 5.15.0-91-generic ...
```

> **Why this matters:** In Linux, file extensions are just conventions — they are NOT enforced. A file named `photo.txt` could actually be a JPEG image. The `file` command looks at the actual content to determine the type.

---

## Part 9: Creating Files and Directories

### Command: `touch`

Creates an empty file or updates timestamps of an existing file.

**SYNTAX:**
```bash
touch [options] filename(s)
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-a` | Change only access time |
| `-m` | Change only modification time |
| `-t STAMP` | Set specific timestamp |

### Example:
```bash
touch newfile.txt
ls -l newfile.txt
```

**EXPECTED OUTPUT:**
```
-rw-r--r-- 1 devops devops 0 Mar 19 10:00 newfile.txt
```

### Command: `mkdir`

Creates directories.

**SYNTAX:**
```bash
mkdir [options] directory_name(s)
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-p` | Create parent directories as needed |
| `-v` | Verbose |
| `-m MODE` | Set permissions |

### Example — Create nested directories:
```bash
mkdir -pv /home/devops/projects/webapp/src/components
```

**EXPECTED OUTPUT:**
```
mkdir: created directory '/home/devops/projects'
mkdir: created directory '/home/devops/projects/webapp'
mkdir: created directory '/home/devops/projects/webapp/src'
mkdir: created directory '/home/devops/projects/webapp/src/components'
```

---

## Part 10: Practical File Operations Patterns

### Pattern 1: Safe file replacement
```bash
# Copy new config, keep backup of original
cp /etc/nginx/nginx.conf /etc/nginx/nginx.conf.bak
cp new-nginx.conf /etc/nginx/nginx.conf
```

### Pattern 2: Find and count specific file types
```bash
find /var/log -name "*.log" -type f | wc -l
```

**EXPECTED OUTPUT:**
```
12
```

### Pattern 3: Find large files consuming disk space
```bash
sudo find / -type f -size +50M -exec ls -lh {} \; 2>/dev/null | sort -k5 -hr | head -10
```

### Pattern 4: Create a timestamped backup
```bash
cp config.yaml config.yaml.$(date +%Y%m%d_%H%M%S)
ls config.yaml*
```

**EXPECTED OUTPUT:**
```
config.yaml  config.yaml.20260319_100000
```

### Pattern 5: Batch rename files (using a loop)
```bash
for f in *.txt; do mv "$f" "${f%.txt}.md"; done
```

### Pattern 6: Find and remove old log files
```bash
find /var/log -name "*.log" -mtime +30 -type f -exec rm -v {} \;
```

---

## Key Takeaways

1. `cp` copies files; use `-r` for directories and `-a` to preserve all attributes (permissions, timestamps, ownership).
2. `mv` both moves and renames files; there is no separate rename command in Linux.
3. `rm` permanently deletes files with no recycle bin; always double-check before running, especially with `-rf`.
4. `find` searches the filesystem in real time and is extremely powerful with its expression syntax for filtering by name, size, date, type, and permissions.
5. `locate` searches a pre-built database and is faster than `find`, but must be updated with `updatedb` to find new files.
6. Hard links point to the same inode (same data); deleting the original does not affect the hard link.
7. Symbolic links point to a file path; if the original is deleted, the symlink becomes broken.
8. `stat` shows detailed file metadata including all three timestamps (access, modify, change) and inode information.
9. `file` identifies the actual type of a file by examining its content, regardless of the file extension.
10. Always create backups before modifying important configuration files — a simple `cp file file.bak` can save you from disaster.
