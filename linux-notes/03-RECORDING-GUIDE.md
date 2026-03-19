# Recording Guide: File 03 — Navigating and File Operations

**Total Estimated Time:** 35-40 minutes

---

## Segment 1: Introduction and Story (3 minutes)

**What to show:**
- Terminal connected to VPS

**What to explain:**
- Walk through the Filing Clerk analogy from `03-navigating-and-file-operations.md`, Story section
- Set up the context: "Today we learn the commands you will use more than any other"

**Key moments:**
- Emphasize that these are not beginner-only commands — senior engineers use cp, mv, find every single day
- "A DevOps engineer who cannot find files quickly is wasting everyone's time"

---

## Segment 2: Copying Files — cp (5 minutes)

**What to show:**
- `cp /etc/hostname /tmp/hostname-backup` — basic copy
- `cp -v /etc/hosts /tmp/hosts-backup` — verbose copy
- `cp -rv /etc/ssh/ /tmp/ssh-backup/` — recursive directory copy
- `sudo cp -a /var/log/syslog /tmp/syslog-backup` — archive copy
- Show `ls -l` on both original and copy to compare attributes

**What to explain:**
- Difference between `-r` (recursive) and `-a` (archive, preserves everything)
- When to use `-i` (interactive) to avoid accidental overwrite
- The `-p` flag for preserving timestamps and permissions

**Key moments:**
- "Always use `-a` when backing up configuration directories — it preserves permissions and ownership"
- Refer to the flags table from the lesson file

---

## Segment 3: Moving and Renaming — mv (4 minutes)

**What to show:**
- Create a test file: `touch testfile.txt`
- `mv testfile.txt renamed-file.txt` — rename
- `mv -v renamed-file.txt /tmp/` — move with verbose
- `mv -i` to show the overwrite prompt

**What to explain:**
- mv does two jobs: move AND rename
- Moving within the same filesystem is instant (just a metadata change)
- Moving across filesystems is copy + delete

**Key moments:**
- "There is no rename command in Linux — mv IS the rename command"

---

## Segment 4: Deleting Files — rm (4 minutes)

**What to show:**
- Create test files: `touch deleteme.txt`
- `rm -i deleteme.txt` — show the confirmation prompt
- Create a directory with files, then `rm -rv testdir/`
- `rmdir` on an empty vs non-empty directory

**What to explain:**
- There is NO recycle bin — deleted means gone forever
- The danger of `rm -rf` — explain but NEVER demonstrate on real data
- Best practice: use `rm -i` when working with important files
- `rmdir` is safer because it only removes empty directories

**Key moments:**
- "Before pressing Enter on any rm command, read it three times"
- Share a real-world horror story about `rm -rf /` or misplaced spaces in paths

---

## Segment 5: Finding Files with find (7 minutes)

**What to show:**
- `find /etc -name "*.conf" -type f 2>/dev/null | head -10`
- `sudo find / -type f -size +10M 2>/dev/null | head -10`
- `find /var/log -type f -mtime 0` — files modified today
- `find /home -user devops -type f | head -5`
- `find /tmp -type d -empty` — empty directories
- `find /tmp -name "*.tmp" -type f -exec rm -v {} \;` — find and delete

**What to explain:**
- find walks the filesystem in real time — powerful but slower on large filesystems
- The `2>/dev/null` trick to suppress permission denied errors
- `-exec` is extremely powerful — you can run any command on the results
- Walk through the expressions table from the lesson file

**Key moments:**
- "find is the Swiss Army knife of Linux file searching"
- Pause to explain `-exec {} \;` syntax — many beginners struggle with this
- Show `-maxdepth` to limit how deep find searches

---

## Segment 6: Quick Search with locate (3 minutes)

**What to show:**
- `sudo apt install mlocate` (if needed)
- `sudo updatedb`
- `locate sshd_config`
- `locate -i readme`
- `locate -c ".conf"` — count matches

**What to explain:**
- locate uses a pre-built database — much faster than find
- Database must be updated with `updatedb`
- When to use find vs locate (refer to the comparison in the lesson)

**Key moments:**
- "Use locate for quick lookups, find when you need precision or real-time results"

---

## Segment 7: Hard Links and Symbolic Links (7 minutes)

**What to show:**
- Create a file: `echo "Hello" > original.txt`
- Create hard link: `ln original.txt hardlink.txt`
- `ls -li` — show same inode number
- Edit hardlink, show original changes too
- Delete original, show hardlink still works
- Create symlink: `ln -s /etc/hostname /tmp/hostname-link`
- `ls -l /tmp/hostname-link` — show the arrow notation
- Create a file, symlink to it, then delete the original — show broken link

**What to explain:**
- Hard link = another name for the same data (same inode)
- Symbolic link = pointer to a path (like a shortcut)
- Show the Mermaid diagram from the lesson file (hard link vs symlink)
- Walk through the differences table

**Key moments:**
- "Hard links survive deletion of the original. Symlinks break."
- "Symlinks can cross filesystems and link to directories. Hard links cannot."
- Real-world usage: symlinks are used everywhere — `/bin -> /usr/bin`, Python version management, Nginx sites-enabled

---

## Segment 8: File Information — stat and file (4 minutes)

**What to show:**
- `stat /etc/hostname` — walk through every field in the output
- `file /etc/hostname` — shows "ASCII text"
- `file /usr/bin/python3` — shows "symbolic link"
- `file /bin/ls` — shows "ELF 64-bit executable"
- `file -i /etc/hostname` — show MIME type

**What to explain:**
- stat shows ALL metadata: size, inode, permissions, timestamps, ownership
- The three timestamps: Access, Modify, Change — explain the difference
- file looks at content, not extension — Linux does not care about extensions

**Key moments:**
- "A file named photo.txt could actually be a binary executable — always verify with `file`"
- "stat is your forensics tool — use it when you need to know exactly when a file was last modified"

---

## Segment 9: Practical Patterns (4 minutes)

**What to show:**
- Timestamped backup: `cp config.yaml config.yaml.$(date +%Y%m%d_%H%M%S)`
- Find large files: `sudo find / -type f -size +50M 2>/dev/null | head -5`
- Count file types: `find /var/log -name "*.log" -type f | wc -l`
- Creating nested directories: `mkdir -pv project/src/components`

**What to explain:**
- These are patterns you will use daily in DevOps work
- The `$(date +%Y%m%d_%H%M%S)` trick for unique backup filenames
- Combining find with other commands using `-exec` or pipe

**Key moments:**
- "These patterns become muscle memory — practice them until they are automatic"

---

## Segment 10: Recap and Preview (2 minutes)

**What to show:**
- Quick summary on screen or terminal

**What to explain:**
- Recap Key Takeaways from the lesson file
- Preview next episode: "Now we will put all of this into practice with a hands-on lab"

**Key moments:**
- Challenge students: "SSH into your server and try every command from this episode"
- "In the next episode, we get our hands dirty — no theory, pure practice"

---

## Post-Recording Notes

- Create all test files and directories at the start so demos flow smoothly
- Clean up test files during the recording to demonstrate rm and rmdir
- Total demo commands: approximately 35-40 commands
- This is a command-heavy episode — keep explanations concise and let the terminal output speak
