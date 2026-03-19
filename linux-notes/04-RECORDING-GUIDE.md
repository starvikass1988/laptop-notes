# Recording Guide: File 04 — Lab: Filesystem Exploration

**Total Estimated Time:** 40-45 minutes

---

## Segment 1: Lab Introduction and Setup (3 minutes)

**What to show:**
- Terminal connected to VPS
- Run the prerequisite checks from `04-lab-filesystem-exploration.md`: `whoami`, `tree --version`
- Install tree if needed

**What to explain:**
- This is a pure hands-on episode — no slides, no diagrams, just terminal
- Students should follow along on their own VPS
- Explain the lab structure: 6 exercises with increasing difficulty

**Key moments:**
- "Pause the video and try each exercise yourself before watching my solution"
- Encourage students to make mistakes — that is how they learn

---

## Segment 2: Exercise 1 — Filesystem Reconnaissance (7 minutes)

**What to show:**
- Task 1.1: `ls -la /` — walk through the output, identifying symlinks and special permissions
- Task 1.2: `sudo du -sh /* 2>/dev/null | sort -hr` — show disk usage
- Task 1.3: `ls /etc/*.conf | head -15` and reading a couple of conf files
- Task 1.4: Exploring /proc — `cat /proc/version`, `cat /proc/loadavg`, counting processes

**What to explain:**
- Point out the symlinks: `/bin -> usr/bin` — explain why modern Ubuntu merged these
- The sticky bit `t` on `/tmp`
- Why /proc and /sys show 0 bytes in du output
- What load average numbers mean

**Key moments:**
- "On any new server, these are the first commands I run to understand what I am working with"
- Compare the output to the filesystem diagram from Episode 02

---

## Segment 3: Exercise 2 — Building a Project Structure (8 minutes)

**What to show:**
- Task 2.1: Create the full directory structure using `mkdir -pv` with brace expansion
- Task 2.2: Verify with `tree ~/devops-lab/`
- Task 2.3: Populate files using echo commands — do this live, typing each one
- Task 2.4: Final `tree` to see the complete structure

**What to explain:**
- Brace expansion: `{a,b,c}` is expanded by the shell before the command runs
- The `-p` flag creates all parent directories as needed
- Using `>` to create/overwrite and `>>` to append

**Key moments:**
- "In real projects, you often need to scaffold directory structures — this technique is much faster than creating directories one by one"
- Pause after the final `tree` output to admire the structure

---

## Segment 4: Exercise 3 — File Search Challenges (8 minutes)

**What to show:**
- Tasks 3.1 through 3.8 from the lesson file
- Run each find command and show the output
- Especially emphasize Task 3.6 (grep) and Task 3.7 (count by extension)

**What to explain:**
- Different find expressions and when to use each one
- The `sed + sort + uniq` pipeline for counting file extensions
- `grep -ril` for searching inside files (r = recursive, i = case-insensitive, l = filenames only)
- `-mmin -60` vs `-mtime -1` (minutes vs days)

**Key moments:**
- "These find commands are used daily in DevOps — memorize the most common patterns"
- Challenge viewers: "Can you write a find command that finds all .js files larger than 100 bytes?"

---

## Segment 5: Exercise 4 — Working with Links (8 minutes)

**What to show:**
- Task 4.1-4.2: Create and verify a symbolic link
- Task 4.3: Create a hard link and show matching inode numbers with `ls -li`
- Task 4.4: Prove hard link resilience by modifying the original
- Task 4.5: Demonstrate broken symlink — this is the most important demo
- Task 4.6-4.7: Find all symlinks and find broken symlinks

**What to explain:**
- Walk through inode numbers carefully — same inode = same data
- Why the link count changes from 1 to 2
- The difference between `find -type l` (all symlinks) and `find -xtype l` (broken symlinks only)

**Key moments:**
- "This is the aha moment for most students — hard links survive deletion, symlinks do not"
- "In production, broken symlinks cause application failures — use find -xtype l to detect them"

---

## Segment 6: Exercise 5 — Copy and Move Operations (5 minutes)

**What to show:**
- Task 5.1: Backup with timestamp: `cp -rv` with `$(date +%Y%m%d)`
- Task 5.2: Moving logs to an archive directory
- Task 5.3: Batch rename with a for loop
- Task 5.4: Using stat to compare original and backup

**What to explain:**
- The `$(date +%Y%m%d_%H%M%S)` pattern for unique backup names
- For loop syntax: `for f in *.conf; do ... done`
- `${f%.conf}` removes the .conf suffix (parameter expansion)

**Key moments:**
- "Timestamped backups are a DevOps essential — always know when a backup was made"

---

## Segment 7: Exercise 6 — System Exploration (5 minutes)

**What to show:**
- Task 6.1: Find 10 largest files on the system
- Task 6.2: /dev/null and /dev/zero demos
- Task 6.3: Explore /proc for the current shell process
- Task 6.4: Check filesystems with `df -hT`

**What to explain:**
- Why finding large files matters (disk space is a common production issue)
- `/dev/null` is used in scripts constantly to suppress unwanted output
- Each process has a directory in /proc with its full details
- How to read df output — especially the Use% column

**Key moments:**
- "When a production server runs out of disk, your first job is finding what is eating the space"
- Show `echo $$ ` and then browse `/proc/<pid>/`

---

## Segment 8: Cleanup and Recap (3 minutes)

**What to show:**
- `rm -rf ~/devops-lab` — clean up the lab
- Verify with `ls ~/devops-lab` showing "No such file or directory"

**What to explain:**
- Summarize what was practiced: directory creation, file operations, find, links, system exploration
- Refer to the Key Takeaways in the lesson file
- Preview next episode: "Now that we can work with files, let us learn who can access them — file permissions and ownership"

**Key moments:**
- "If you did not follow along, go back and do it now. Reading is not the same as doing."
- "In the next episode, we learn the permission system that controls who can read, write, and execute every file on the system"

---

## Post-Recording Notes

- Pre-verify all commands work on a clean VPS before recording
- If a command produces unexpected output, explain why — do not edit it out
- Total demo commands: approximately 45-50 commands
- This lab episode should feel fast-paced — students are expected to pause and try themselves
- Consider showing your terminal with a slightly larger font for readability
