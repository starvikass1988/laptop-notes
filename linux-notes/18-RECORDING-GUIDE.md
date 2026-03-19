# Recording Guide: File 18 — Lab: Disk Management and Archives

## Time Estimate: 45-55 minutes

---

## Pre-Recording Checklist

- [ ] Fresh terminal with large font (18+)
- [ ] Run the Lab Setup script before recording
- [ ] Verify `/tmp/lab18/` directory structure exists
- [ ] Have `zip`, `unzip`, `bzip2`, `xz-utils` installed
- [ ] Know your current disk layout (`df -h` output)
- [ ] Have sudo access for mount operations

---

## Segment 1: Introduction and Context (3-4 minutes)

**What to explain:**
- This lab combines Files 16 (disk) and 17 (archives) into real-world workflows
- The warehouse audit analogy: survey, identify, archive, clean, verify
- Walk through the lab setup: `ls -laR /tmp/lab18/` to show the file structure

**Key moment:** "In production, you'll do these tasks during scheduled maintenance windows or, more often, during disk-full emergencies."

---

## Segment 2: Disk Space Audit (10-12 minutes)

**What to show:**
1. `df -hT` — system-wide overview, explain each column
2. `du -sh /* | sort -rh | head -10` — top-level space consumers
3. Drill down into `/var` then `/var/log`
4. `find / -xdev -type f -size +50M` — find large files
5. `df -hi` — inode check
6. Build the disk audit report (Task 1.5) — show it saving to file with `tee`

**Key moments:**
- The drill-down process is the core skill — show the detective work
- Explain `-xdev` in find: "Stay on the same filesystem, don't cross mount points"
- Show the monitoring one-liner: `df -h | awk '$5+0 > 80'`

---

## Segment 3: Creating Backups (10-12 minutes)

**What to show:**
1. Task 2.1: Full app backup with exclusions
2. Highlight the `--exclude='.env'` — explain why secrets must never be in backups
3. Task 2.3: Create in all four formats, compare sizes
4. Task 2.4: Incremental backup using `find -mtime`

**Key moments:**
- After creating the backup, immediately verify: `tar -tzf | grep .env` — "No output means our secrets are safe"
- The format comparison: show the table of sizes and times
- Explain incremental strategy: "Full backup weekly, incremental daily"

---

## Segment 4: Verifying and Restoring (8-10 minutes)

**What to show:**
1. Task 3.1: `tar -tzf` to list contents
2. Task 3.2: Verify .env was excluded — THE security check
3. Task 3.3: Restore to a different directory and `diff -r` against original
4. Task 3.4: Extract a single file — "My config was deleted, can I recover it?"

**Key moments:**
- The `diff -r` showing no differences is the "backup verified" moment
- Single file extraction: "You don't need to restore the entire backup to get one file"
- Emphasize: "Test your restores! An untested backup is not a backup."

---

## Segment 5: Disk Cleanup (5-7 minutes)

**What to show:**
1. Identify old log files (compressed, rotated)
2. Archive old logs before deleting
3. Truncate active logs with `> logfile`
4. Explain why truncate is safer than delete for running applications

**Key moments:**
- Archive BEFORE delete: "Never delete without a backup of what you're deleting"
- Truncate vs delete: "The application still has the file handle open — deleting creates a ghost file that consumes space until the process restarts"

---

## Segment 6: Loop Device Exercise (7-8 minutes)

**What to show:**
1. `dd if=/dev/zero of=disk.img bs=1M count=100` — create virtual disk
2. `mkfs.ext4 disk.img` — format it
3. `sudo mount -o loop disk.img /mnt/lab18-disk` — mount it
4. Copy files to it, check with `df -h`
5. Unmount, remount, verify data persists
6. Clean up

**Key moments:**
- "This is exactly how cloud volumes work — the image file is like an EBS volume"
- Show `lsblk` before and after mount to see the loop device appear
- Persistence: "Data survives unmount/remount — just like a real disk"

---

## Segment 7: Backup Rotation and Maintenance Workflow (7-8 minutes)

**What to show:**
1. The rotation script: create 5 backups, keep only 3
2. Show the oldest being deleted
3. Walk through the full maintenance procedure (Exercise 7)
4. Show each step completing with status messages

**Key moments:**
- Rotation prevents backups from filling the disk: "Without rotation, your backup solution becomes the problem"
- The maintenance procedure is a TEMPLATE: "Customize this for your environment and save it as a runbook"
- Exit on backup verification failure: "Never proceed with maintenance if the safety net has a hole"

---

## Segment 8: Wrap-Up (2-3 minutes)

**What to explain:**
- Recap the workflow: audit -> backup -> verify -> clean -> report
- These exercises map directly to production maintenance tasks
- Preview: File 19 covers networking fundamentals

**What to show:**
- The completed disk audit report and maintenance log

---

## Common Mistakes to Address During Recording

1. Forgetting `--exclude='.env'` in backups — leaking secrets
2. Deleting logs instead of truncating — ghost files consuming space
3. Not verifying backups after creation — corrupted archives discovered too late
4. Running `rm -rf` without first archiving — data gone forever
5. Not using `-xdev` with find — crossing into other filesystems gives misleading results

---

## B-Roll / Overlay Suggestions

- Terminal zoom on the `--exclude` flags during backup creation
- Split screen: backup creation on left, verification on right
- Animated workflow: audit -> backup -> verify -> clean
- Before/after disk usage comparison
