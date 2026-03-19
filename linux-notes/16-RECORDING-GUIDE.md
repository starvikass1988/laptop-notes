# Recording Guide: File 16 — Disk Management

## Time Estimate: 40-50 minutes

---

## Pre-Recording Checklist

- [ ] Ubuntu VM with at least one additional disk/partition (or use loop devices)
- [ ] Terminal with large font (18+)
- [ ] Some large files in `/var/log` for realistic du output
- [ ] Familiarity with current disk layout (`lsblk` output)
- [ ] Backup of `/etc/fstab` before demos

---

## Segment 1: Introduction and Warehouse Analogy (3-4 minutes)

**What to explain:**
- "Disk full" is one of the most common production emergencies
- The Flipkart warehouse analogy: zones (partitions), shelf audits (df), finding what's taking space (du)
- Show the mermaid diagram of disk architecture

**Key moment:** Share a war story or common scenario: "At 2 AM, you get an alert: disk 95% full. Your database stops writing. Here's exactly what you do."

---

## Segment 2: df — Checking Disk Space (8-10 minutes)

**What to show:**
1. `df` (raw output — hard to read)
2. `df -h` (human-readable — much better)
3. `df -hT` (with filesystem types)
4. `df -h /var/log` (check a specific path)
5. `df -hT -x tmpfs -x devtmpfs` (clean output without virtual filesystems)
6. `df -hi` (inode usage — explain what inodes are)
7. The monitoring one-liner: `df -h | awk '$5+0 > 80 {print}'`

**Key moments:**
- Explain the Use% column: "Green under 60%, yellow 60-80%, red over 80%"
- Show that virtual filesystems (tmpfs) are in memory, not disk
- Inode explanation: "Think of inodes as the index cards in a library — you can run out of cards even if the shelves have space"

---

## Segment 3: du — Finding What's Using Space (10-12 minutes)

**What to show:**
1. `du -sh /var/log` — total size
2. `du -sh /var/*` — breakdown (unsorted)
3. `du -sh /var/* | sort -rh | head -10` — sorted by size
4. Drill down: `du -sh /var/log/* | sort -rh | head -10`
5. `du -h -d 2 /var | sort -rh | head -15` — depth-limited view
6. `find /var -type f -size +10M -exec ls -lh {} +` — find large files

**The Investigation Workflow (live demo):**
7. Start with `df -h` — identify the full filesystem
8. `du -sh /* | sort -rh` — find the top-level culprit
9. Keep drilling until you find the specific files
10. Show cleanup: `sudo apt clean`, `sudo journalctl --vacuum-size=100M`

**Key moments:**
- The drill-down workflow is the MOST important part of this segment
- Show `du -sh` without `sort` first, then add `sort -rh` — "Now we can see the biggest directories instantly"
- Real-world: "I once found a 40GB log file that had been growing for months — one `truncate` command saved the server"

---

## Segment 4: lsblk — Understanding Disk Layout (5-7 minutes)

**What to show:**
1. `lsblk` — tree view of devices
2. `lsblk -f` — filesystem types and UUIDs
3. `lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT,UUID` — custom columns
4. `sudo blkid` — UUID listing
5. Explain the tree structure: disk -> partition -> mount

**Key moments:**
- Point to the TYPE column: "disk = physical drive, part = partition within a disk"
- Explain that MOUNTPOINT being empty means the partition exists but isn't accessible
- UUID: "This is like a fingerprint — unique and never changes"

---

## Segment 5: mount, umount, and /etc/fstab (10-12 minutes)

**What to show:**
1. `mount | grep "^/dev"` — current mounts
2. `findmnt` — tree view of mounts (cleaner)
3. Create a loop device for safe demo:
   ```
   dd if=/dev/zero of=/tmp/disk.img bs=1M count=100
   sudo losetup /dev/loop0 /tmp/disk.img
   sudo mkfs.ext4 /dev/loop0
   sudo mkdir -p /mnt/demo
   sudo mount /dev/loop0 /mnt/demo
   ```
4. `df -h /mnt/demo` — verify the mount
5. `cat /etc/fstab` — walk through each field
6. Show adding an fstab entry with UUID
7. `sudo mount -a` — test the fstab entry
8. `sudo umount /mnt/demo` — unmount
9. Show what happens when you try to `umount` a busy filesystem

**Key moments:**
- The UUID vs device name explanation: "Device names like /dev/sdb can shuffle around; UUIDs never change"
- The `nofail` option: "Without this, a missing disk at boot drops you into emergency mode — no SSH, no remote access"
- `mount -a` before reboot: "ALWAYS test fstab changes; a broken fstab can brick your server"

---

## Segment 6: Real-World Scenarios (5-7 minutes)

**What to show:**
1. Disk emergency response — walk through the full workflow
2. Briefly show the AWS EBS scenario (or describe it if no AWS access)
3. Inode exhaustion scenario with `df -hi`

**Key moments:**
- Frame it as "what to do when you get the alert at 2 AM"
- Quick wins: `apt clean`, `journalctl --vacuum-size`, deleting old compressed logs
- "Check inodes when you have space but can't create files — this catches many people off guard"

---

## Segment 7: Wrap-Up and Cheat Sheet (2-3 minutes)

**What to explain:**
- Recap the investigation workflow: df -> du -> find -> clean
- Flash the cheat sheet
- Preview: File 17 covers archiving and compression — essential for backups

---

## Common Mistakes to Address During Recording

1. Editing /etc/fstab without testing (`mount -a`) — can make server unbootable
2. Using /dev/sdX in fstab — device names can change
3. Forgetting `nofail` for optional mounts — server drops to emergency mode
4. Running `du` on the root filesystem without `-x` — it crosses into other mounts
5. Using `kill -9` on processes blocking unmount instead of checking `lsof` first

---

## B-Roll / Overlay Suggestions

- The mermaid diagram showing disk -> partition -> filesystem -> mount
- Animated drill-down: df -> du /var -> du /var/log -> find specific file
- Side-by-side: UUID vs device name, showing why UUID is safer
- Terminal zoom on fstab fields with labeled arrows
