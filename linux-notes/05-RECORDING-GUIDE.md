# Recording Guide: File 05 — File Permissions and Ownership

**Total Estimated Time:** 40-45 minutes

---

## Segment 1: Introduction and Story (4 minutes)

**What to show:**
- Terminal connected to VPS

**What to explain:**
- Walk through the Bank Locker System analogy from `05-file-permissions-and-ownership.md`, Story section
- Map: owner = locker holder, group = family members, others = strangers, root = bank manager with master key, umask = default policy

**Key moments:**
- "Permission issues are the number one cause of 'it works on my machine but not on the server' problems"
- "By the end of this episode, you will never be confused by 'permission denied' again"

---

## Segment 2: Reading Permission Notation (5 minutes)

**What to show:**
- `ls -l /etc/hostname` and break down every character in the output
- `ls -l /usr/bin/passwd` — point out the `s` (SUID)
- `ls -ld /tmp` — point out the `t` (sticky bit)
- Show the Mermaid diagram of permission bits from the lesson file

**What to explain:**
- Walk through the permission string character by character (refer to the breakdown in the lesson)
- File type indicators: `-`, `d`, `l`
- How to calculate numeric permissions: r=4, w=2, x=1
- Walk through the common permission patterns table

**Key moments:**
- Write out "rwxr-xr--" and calculate 754 step by step
- "644 for files, 755 for directories — memorize this"

---

## Segment 3: chmod — Numeric Mode (5 minutes)

**What to show:**
- Create test files: `touch secret.key deploy.sh config.txt`
- `chmod 600 secret.key` then `ls -l`
- `chmod 755 deploy.sh` then `ls -l`
- `chmod 644 config.txt` then `ls -l`
- `chmod -R 700 ~/private-dir/` (create the dir first)

**What to explain:**
- Numeric mode is the most common way to set permissions
- Walk through each example: what the numbers mean and why you would use them
- The `-R` flag for recursive changes

**Key moments:**
- "600 for secrets, 755 for executables, 644 for configs — these three cover 90% of cases"

---

## Segment 4: chmod — Symbolic Mode (4 minutes)

**What to show:**
- `chmod u+x script.sh` — add execute for owner
- `chmod go-w shared.txt` — remove write from group and others
- `chmod u=rwx,g=rx,o= private-dir/` — set exact permissions
- `chmod a+x run.sh` — add execute for everyone

**What to explain:**
- Symbolic mode operators: u/g/o/a and +/-/=
- When symbolic mode is more intuitive than numeric (adding/removing single permissions)
- When numeric mode is better (setting all permissions at once)

**Key moments:**
- "Use symbolic mode when you want to change ONE permission without affecting the rest"

---

## Segment 5: chown and chgrp (4 minutes)

**What to show:**
- `sudo chown devops myfile.txt`
- `sudo chown devops:devops myfile.txt`
- `sudo chown :www-data myfile.txt`
- `sudo chown -Rv www-data:www-data /tmp/test-web/` (create test directory first)
- `sudo chgrp -v developers project-dir/`

**What to explain:**
- chown changes owner and optionally group
- The colon syntax: `user:group`, `:group` (group only), `user:` (user + user's primary group)
- chgrp is specifically for changing groups
- Both require sudo for files you do not own

**Key moments:**
- "In DevOps, you will use chown constantly when setting up web servers — nginx runs as www-data"

---

## Segment 6: umask (4 minutes)

**What to show:**
- `umask` — show current value
- `umask -S` — show symbolic form
- Create files with umask 022, then show permissions
- Change to umask 077, create files, show permissions
- Change to umask 002, create files, show permissions
- Reset umask back to 022

**What to explain:**
- umask is SUBTRACTED from the maximum (666 for files, 777 for directories)
- Walk through the calculation table from the lesson
- Where to set it permanently (~/.bashrc)

**Key moments:**
- "umask 022 is the sensible default — files get 644, directories get 755"
- "For high-security servers, umask 077 ensures new files are private by default"

---

## Segment 7: Special Permissions — SUID, SGID, Sticky Bit (7 minutes)

**What to show:**
- `ls -l /usr/bin/passwd` — show SUID `s`
- `ls -ld /tmp` — show sticky bit `t`
- Create a shared directory with SGID:
  - `sudo mkdir /opt/shared-project`
  - `sudo chgrp devops /opt/shared-project`
  - `sudo chmod 2775 /opt/shared-project`
  - Create a file inside, show it inherits the group
- `sudo find / -perm -4000 -type f 2>/dev/null` — list all SUID binaries

**What to explain:**
- SUID: runs as file owner (like passwd running as root)
- SGID on directories: new files inherit the group (essential for team collaboration)
- Sticky bit: prevents deletion of others' files (used on /tmp)
- Security implications of each

**Key moments:**
- "SGID on shared directories is how you make team collaboration work in Linux"
- "SUID binaries are a security audit target — always know which ones exist on your system"

---

## Segment 8: Directory Permission Gotchas (4 minutes)

**What to show:**
- Create a directory, set to 644 (no execute) — show that `cd` fails
- Set to 311 (no read) — show that `ls` fails but `cd` works
- Demonstrate that you need both r and x for full directory access

**What to explain:**
- The meaning of r, w, x on directories vs files (refer to the table in the lesson)
- x on a directory means "can enter/traverse" — this surprises most beginners
- w on a directory means "can create/delete files" — not modify existing ones

**Key moments:**
- "This is the most common source of confusion — directory permissions work differently than file permissions"

---

## Segment 9: Real-World Scenarios (5 minutes)

**What to show:**
- SSH key permissions: `chmod 700 ~/.ssh`, `chmod 600 ~/.ssh/id_ed25519`
- Demonstrate that SSH fails with wrong permissions, then fix it
- Web server scenario: `find /var/www -type d -exec chmod 755 {} \;` and `find /var/www -type f -exec chmod 644 {} \;`
- `namei -l /path/to/file` to trace permissions through the path

**What to explain:**
- SSH is the strictest about permissions — will refuse to work with wrong ones
- Web servers need specific permission patterns
- namei is the debugging tool for "permission denied" when the file looks correct

**Key moments:**
- "If SSH says permission denied after you set up keys, check permissions FIRST"
- Demonstrate `namei -l` as the ultimate permission debugging tool

---

## Segment 10: Recap and Preview (3 minutes)

**What to show:**
- Quick summary of all commands covered

**What to explain:**
- Recap Key Takeaways from the lesson file
- Preview next episode: "Now let us learn about the users and groups that permissions are applied to"

**Key moments:**
- "Permissions and ownership go hand in hand — you cannot fully understand one without the other"
- Challenge: "Set up a directory on your VPS where two users can collaborate using SGID"

---

## Post-Recording Notes

- Create test files and directories at the start for smooth demos
- The SSH permission demonstration is the most impactful — spend extra time here if needed
- Total demo commands: approximately 35-40 commands
- Consider showing a split screen: terminal output on one side, permission calculation on the other
- Clean up all test files at the end
