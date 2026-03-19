# File 16: Disk Management

**Topic:** df, du, lsblk, mount, /etc/fstab — understanding and managing storage on Linux servers

**WHY THIS MATTERS:** "Disk full" is the second most common production outage after network issues. A server with 100% disk usage can crash databases, stop log collection, prevent deployments, and even block SSH access. DevOps engineers need to monitor disk usage, understand partition layouts, and manage mounts — often under pressure at 2 AM when alerts fire.

---

## Story: The Warehouse Manager

Imagine you're the warehouse manager for Flipkart's distribution center in Bengaluru during the Big Billion Days sale. Your warehouse is divided into zones — Zone A for electronics, Zone B for clothing, Zone C for groceries. Each zone has fixed shelf space (partitions) within the warehouse building (disk).

Your daily responsibilities mirror disk management perfectly:

**Checking capacity (df):** Every morning, you walk through each zone and check how full the shelves are. Zone A is at 85% — that's a warning. Zone C is at 45% — plenty of room. You report these numbers to management so they can plan.

**Finding what's taking space (du):** When Zone A hits 90%, you don't just panic — you investigate. Which product category is taking the most shelf space? Is it the TV boxes (large log files)? Old stock from last month's sale that should have been cleared (old backups)? You drill down section by section until you find the culprit.

**Understanding the layout (lsblk):** The warehouse blueprint shows the building has 3 floors (disks), each floor divided into sections (partitions), each section with specific shelving systems (filesystems). You need to understand this layout to know where new stock can go.

**Attaching new storage (mount):** When the sale volume exceeds capacity, a temporary storage container arrives. You need to connect it to the loading dock (mount point), label it correctly, and ensure it reconnects automatically if there's a power outage (fstab).

---

## Disk Architecture Overview

```mermaid
graph TD
    A["Physical Disk<br/>/dev/sda (500GB SSD)"] --> B["Partition 1<br/>/dev/sda1 (512MB)<br/>ext4"]
    A --> C["Partition 2<br/>/dev/sda2 (100GB)<br/>ext4"]
    A --> D["Partition 3<br/>/dev/sda3 (399GB)<br/>ext4"]

    B --> E["Mount: /boot"]
    C --> F["Mount: /"]
    D --> G["Mount: /home"]

    H["Physical Disk<br/>/dev/sdb (1TB HDD)"] --> I["Partition 1<br/>/dev/sdb1 (1TB)<br/>xfs"]

    I --> J["Mount: /data"]

    K["Virtual Disk<br/>/dev/xvdf (EBS Volume)"] --> L["Partition 1<br/>/dev/xvdf1 (200GB)<br/>ext4"]

    L --> M["Mount: /mnt/backup"]

    style A fill:#f9f,stroke:#333
    style H fill:#bbf,stroke:#333
    style K fill:#bfb,stroke:#333
```

---

## Section 1: df — Disk Free (Check Disk Space)

`df` shows how much space is used and available on each mounted filesystem.

### Basic Usage

```bash
SYNTAX:
  df [options] [path]

FLAGS:
  -h          Human-readable sizes (KB, MB, GB instead of blocks)
  -T          Show filesystem type
  -i          Show inode usage (instead of block usage)
  -a          Show all filesystems (including pseudo ones)
  --total     Add a total row at the bottom
  -x <type>   Exclude filesystem type

EXAMPLE:
  df -hT

EXPECTED OUTPUT:
  Filesystem     Type      Size  Used Avail Use% Mounted on
  /dev/sda2      ext4       98G   23G   70G  25% /
  tmpfs          tmpfs     3.9G     0  3.9G   0% /dev/shm
  /dev/sda1      ext4      488M  128M  325M  29% /boot
  /dev/sda3      ext4      393G  156G  217G  42% /home
  /dev/sdb1      xfs       1.0T  234G  766G  24% /data
  tmpfs          tmpfs     788M   12K  788M   1% /run/user/1001

COLUMN MEANINGS:
  Filesystem  — The device or virtual filesystem
  Type        — Filesystem type (ext4, xfs, tmpfs, etc.)
  Size        — Total capacity
  Used        — Space consumed
  Avail       — Space remaining
  Use%        — Percentage used (ALERT if > 80%)
  Mounted on  — Where in the directory tree it's accessible
```

### Practical Examples

```bash
# Check specific path
df -h /var/log

EXPECTED OUTPUT:
  Filesystem      Size  Used Avail Use% Mounted on
  /dev/sda2        98G   23G   70G  25% /

# Exclude virtual filesystems (cleaner output)
df -hT -x tmpfs -x devtmpfs -x squashfs

EXPECTED OUTPUT:
  Filesystem     Type  Size  Used Avail Use% Mounted on
  /dev/sda2      ext4   98G   23G   70G  25% /
  /dev/sda1      ext4  488M  128M  325M  29% /boot
  /dev/sda3      ext4  393G  156G  217G  42% /home
  /dev/sdb1      xfs   1.0T  234G  766G  24% /data

# Check inode usage (can run out even with free disk space!)
df -hi

EXPECTED OUTPUT:
  Filesystem     Inodes IUsed IFree IUse% Mounted on
  /dev/sda2        6.3M  245K  6.0M    4% /
  /dev/sda1         32K   321   31K    2% /boot
  /dev/sda3         25M  1.2M   24M    5% /home

# Get total disk usage across all real filesystems
df -h --total -x tmpfs -x devtmpfs -x squashfs | tail -1

EXPECTED OUTPUT:
  total           1.5T  413G  1.1T  28%  -
```

### Monitoring Script Example

```bash
# Alert if any filesystem is over 80% full
df -h | awk 'NR>1 && +$5 > 80 { printf "WARNING: %s is %s full (%s)\n", $6, $5, $1 }'

EXPECTED OUTPUT (if issues exist):
  WARNING: /var is 87% full (/dev/sda4)
  WARNING: /data is 92% full (/dev/sdb1)
```

---

## Section 2: du — Disk Usage (Find What's Using Space)

`du` measures how much space files and directories consume.

### Basic Usage

```bash
SYNTAX:
  du [options] [path]

FLAGS:
  -h          Human-readable sizes
  -s          Summary (total only, not every subdirectory)
  -d <N>      Max depth of directories to show
  --max-depth=<N>   Same as -d
  -c          Show grand total
  -a          Show files too (not just directories)
  --exclude=<pattern>  Skip matching paths
  -x          Stay on the same filesystem (don't cross mount points)

EXAMPLE:
  du -sh /var/log

EXPECTED OUTPUT:
  234M    /var/log
```

### Finding What's Using Disk Space

```bash
# Top-level breakdown of /var
du -sh /var/*/  2>/dev/null | sort -rh | head -10

EXPECTED OUTPUT:
  234M    /var/log/
  156M    /var/cache/
  89M     /var/lib/
  45M     /var/backups/
  12M     /var/spool/
  4.0K    /var/tmp/
  4.0K    /var/run/
  4.0K    /var/opt/
  4.0K    /var/mail/
  4.0K    /var/local/
```

```bash
# Drill deeper into /var/log
du -sh /var/log/* 2>/dev/null | sort -rh | head -10

EXPECTED OUTPUT:
  120M    /var/log/journal
  45M     /var/log/syslog
  34M     /var/log/auth.log
  12M     /var/log/kern.log
  8.5M    /var/log/dpkg.log
  5.2M    /var/log/nginx
  3.1M    /var/log/apt
  1.2M    /var/log/mongodb
  456K    /var/log/ufw.log
  234K    /var/log/alternatives.log
```

```bash
# Show directory sizes up to 2 levels deep
du -h -d 2 /var 2>/dev/null | sort -rh | head -15

EXPECTED OUTPUT:
  534M    /var
  234M    /var/log
  156M    /var/cache
  120M    /var/log/journal
  89M     /var/lib
  67M     /var/cache/apt
  45M     /var/log/syslog
  45M     /var/backups
  ...
```

```bash
# Find largest files in a directory tree
find /var/log -type f -exec du -h {} + 2>/dev/null | sort -rh | head -10

EXPECTED OUTPUT:
  45M     /var/log/syslog
  34M     /var/log/auth.log
  12M     /var/log/kern.log
  8.5M    /var/log/dpkg.log
  5.0M    /var/log/nginx/access.log
  2.3M    /var/log/syslog.1
  1.8M    /var/log/auth.log.1
  456K    /var/log/ufw.log
  234K    /var/log/alternatives.log
  123K    /var/log/nginx/error.log
```

### The Disk Space Investigation Workflow

```bash
# Step 1: Which filesystem is full?
df -h | grep -v tmpfs

# Step 2: Which top-level directory is the culprit?
du -sh /* 2>/dev/null | sort -rh | head -10

# Step 3: Drill into the biggest directory
du -sh /var/* 2>/dev/null | sort -rh | head -10

# Step 4: Keep drilling
du -sh /var/log/* 2>/dev/null | sort -rh | head -10

# Step 5: Find the specific large files
find /var/log -type f -size +10M -exec ls -lh {} + 2>/dev/null

# Step 6: Decide what to clean
# Old logs: sudo truncate -s 0 /var/log/syslog.1
# Package cache: sudo apt clean
# Old kernels: sudo apt autoremove
```

---

## Section 3: lsblk — List Block Devices

`lsblk` shows all block devices (disks and partitions) in a tree format.

### Basic Usage

```bash
SYNTAX:
  lsblk [options]

FLAGS:
  -f          Show filesystem info (type, label, UUID, mount)
  -o <cols>   Select output columns
  -a          Show all devices (including empty)
  -p          Show full device paths
  -d          Show only disks (not partitions)
  -J          JSON output

EXAMPLE:
  lsblk

EXPECTED OUTPUT:
  NAME   MAJ:MIN RM   SIZE RO TYPE MOUNTPOINT
  sda      8:0    0   500G  0 disk
  ├─sda1   8:1    0   512M  0 part /boot
  ├─sda2   8:2    0   100G  0 part /
  └─sda3   8:3    0 399.5G  0 part /home
  sdb      8:16   0     1T  0 disk
  └─sdb1   8:17   0     1T  0 part /data
  sr0     11:0    1  1024M  0 rom

COLUMN MEANINGS:
  NAME        — Device name
  MAJ:MIN     — Major:Minor device numbers
  RM          — Removable (1=yes, 0=no)
  SIZE        — Device size
  RO          — Read-only (1=yes, 0=no)
  TYPE        — disk, part(ition), rom, lvm, etc.
  MOUNTPOINT  — Where it's mounted (empty = not mounted)
```

### With Filesystem Info

```bash
lsblk -f

EXPECTED OUTPUT:
  NAME   FSTYPE FSVER LABEL UUID                                 MOUNTPOINT
  sda
  ├─sda1 ext4   1.0   boot  a1b2c3d4-e5f6-7890-abcd-ef1234567890 /boot
  ├─sda2 ext4   1.0         b2c3d4e5-f6a7-8901-bcde-f12345678901 /
  └─sda3 ext4   1.0   home  c3d4e5f6-a7b8-9012-cdef-123456789012 /home
  sdb
  └─sdb1 xfs                d4e5f6a7-b8c9-0123-defa-234567890123 /data
```

### Custom Column Selection

```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT,UUID

EXPECTED OUTPUT:
  NAME   SIZE TYPE FSTYPE MOUNTPOINT UUID
  sda    500G disk
  ├─sda1 512M part ext4   /boot      a1b2c3d4-e5f6-...
  ├─sda2 100G part ext4   /          b2c3d4e5-f6a7-...
  └─sda3 400G part ext4   /home      c3d4e5f6-a7b8-...
  sdb      1T disk
  └─sdb1   1T part xfs    /data      d4e5f6a7-b8c9-...
```

---

## Section 4: mount and umount — Attaching and Detaching Filesystems

### Viewing Current Mounts

```bash
SYNTAX:
  mount                    # Show all mounts (verbose)
  mount | grep "^/dev"     # Show only real device mounts
  findmnt                  # Tree view (cleaner)
  findmnt -t ext4,xfs      # Show specific filesystem types

EXAMPLE:
  mount | grep "^/dev"

EXPECTED OUTPUT:
  /dev/sda2 on / type ext4 (rw,relatime,errors=remount-ro)
  /dev/sda1 on /boot type ext4 (rw,relatime)
  /dev/sda3 on /home type ext4 (rw,relatime)
  /dev/sdb1 on /data type xfs (rw,relatime)

EXAMPLE:
  findmnt -t ext4,xfs

EXPECTED OUTPUT:
  TARGET  SOURCE    FSTYPE OPTIONS
  /       /dev/sda2 ext4   rw,relatime,errors=remount-ro
  ├─/boot /dev/sda1 ext4   rw,relatime
  └─/home /dev/sda3 ext4   rw,relatime
  /data   /dev/sdb1 xfs    rw,relatime
```

### Mounting a Filesystem

```bash
SYNTAX:
  sudo mount [options] <device> <mount-point>

FLAGS:
  -t <type>     Specify filesystem type (usually auto-detected)
  -o <options>  Mount options (ro, rw, noexec, nosuid, etc.)
  -a            Mount all entries in /etc/fstab

COMMON OPTIONS:
  rw          Read-write (default)
  ro          Read-only
  noexec      Prevent executing files on this mount
  nosuid      Ignore SUID bits
  nodev       Ignore device files
  defaults    rw,suid,dev,exec,auto,nouser,async

EXAMPLE:
  # Create a mount point
  sudo mkdir -p /mnt/usb

  # Mount a USB drive
  sudo mount /dev/sdc1 /mnt/usb

  # Verify
  df -h /mnt/usb

EXPECTED OUTPUT:
  Filesystem      Size  Used Avail Use% Mounted on
  /dev/sdc1        32G   12G   20G  38% /mnt/usb

  # Mount read-only
  sudo mount -o ro /dev/sdc1 /mnt/usb

  # Mount with multiple options
  sudo mount -o ro,noexec,nosuid /dev/sdc1 /mnt/usb
```

### Unmounting

```bash
SYNTAX:
  sudo umount <mount-point>
  sudo umount <device>

EXAMPLE:
  sudo umount /mnt/usb

  # If "target is busy":
  # Find who's using it:
  sudo lsof +f -- /mnt/usb

  # Or force unmount (dangerous — can cause data loss):
  sudo umount -l /mnt/usb    # Lazy unmount (detach, clean up later)
  sudo umount -f /mnt/usb    # Force unmount (mainly for NFS)
```

---

## Section 5: /etc/fstab — Persistent Mounts

The `/etc/fstab` file tells Linux what to mount automatically at boot.

### Understanding fstab Format

```bash
cat /etc/fstab

EXPECTED OUTPUT:
  # <filesystem>                          <mount>  <type> <options>       <dump> <pass>
  UUID=b2c3d4e5-f6a7-8901-bcde-f1234567  /        ext4   defaults        0      1
  UUID=a1b2c3d4-e5f6-7890-abcd-ef123456  /boot    ext4   defaults        0      2
  UUID=c3d4e5f6-a7b8-9012-cdef-12345678  /home    ext4   defaults        0      2
  UUID=d4e5f6a7-b8c9-0123-defa-23456789  /data    xfs    defaults        0      2
  /dev/sdd1                               /mnt/backup ext4 defaults,noexec 0    2

FIELD MEANINGS:
  1. filesystem  — UUID, device path, or LABEL
  2. mount point — Where to mount
  3. type        — Filesystem type (ext4, xfs, swap, etc.)
  4. options     — Mount options (defaults = rw,suid,dev,exec,auto,nouser,async)
  5. dump        — 0 = don't dump (backup), 1 = dump (rarely used now)
  6. pass        — Boot fsck order: 0=skip, 1=root, 2=other
```

### Finding UUIDs

```bash
# Method 1: lsblk
lsblk -f | grep sdb1

EXPECTED OUTPUT:
  └─sdb1 xfs    d4e5f6a7-b8c9-0123-defa-234567890123 /data

# Method 2: blkid
sudo blkid /dev/sdb1

EXPECTED OUTPUT:
  /dev/sdb1: UUID="d4e5f6a7-b8c9-0123-defa-234567890123" TYPE="xfs"

# Method 3: List all
sudo blkid

EXPECTED OUTPUT:
  /dev/sda1: UUID="a1b2c3d4-e5f6-7890-abcd-ef1234567890" TYPE="ext4"
  /dev/sda2: UUID="b2c3d4e5-f6a7-8901-bcde-f12345678901" TYPE="ext4"
  /dev/sda3: UUID="c3d4e5f6-a7b8-9012-cdef-123456789012" TYPE="ext4"
  /dev/sdb1: UUID="d4e5f6a7-b8c9-0123-defa-234567890123" TYPE="xfs"
```

### Adding an Entry to fstab

```bash
# Step 1: Get the UUID
UUID=$(sudo blkid -s UUID -o value /dev/sdb1)
echo $UUID

# Step 2: Create the mount point
sudo mkdir -p /mnt/data

# Step 3: Add to fstab (USE UUID, not device name!)
echo "UUID=$UUID  /mnt/data  xfs  defaults,nofail  0  2" | sudo tee -a /etc/fstab

# Step 4: Test WITHOUT rebooting
sudo mount -a         # Mount all fstab entries

# Step 5: Verify
df -h /mnt/data

# IMPORTANT: Use 'nofail' option for non-critical mounts
# Without 'nofail', if the disk is missing at boot, the server
# will drop to emergency mode (you can't SSH in!)
```

### Why UUID Instead of /dev/sdX?

```
Device names like /dev/sdb can CHANGE:
  - Add/remove a disk → names shuffle
  - Different boot order → different names
  - Cloud instance restart → device name changes

UUIDs are PERMANENT:
  - Unique to the filesystem
  - Never change unless you reformat
  - Safe for fstab entries

NEVER put /dev/sdX in fstab (except for very simple setups).
ALWAYS use UUID=... for reliability.
```

---

## Section 6: Practical Scenarios

### Scenario 1: Disk Space Emergency Response

```bash
# Alert: "Disk 95% full on production server!"

# Step 1: Confirm the problem
df -h | awk '$5+0 > 80 { print }'

# Step 2: Find the culprit (top-level)
sudo du -sh /* 2>/dev/null | sort -rh | head -5

# Step 3: Drill into the biggest directory
sudo du -sh /var/* 2>/dev/null | sort -rh | head -5

# Step 4: Find large files
sudo find /var -type f -size +100M -exec ls -lh {} + 2>/dev/null | sort -k5 -rh

# Step 5: Quick wins — clean up
sudo apt clean                              # Clear package cache
sudo journalctl --vacuum-size=100M          # Trim journal logs
sudo find /var/log -name "*.gz" -mtime +30 -delete   # Old compressed logs
sudo find /tmp -type f -mtime +7 -delete    # Old temp files

# Step 6: Verify improvement
df -h /var
```

### Scenario 2: Add a New Data Volume (AWS EBS)

```bash
# After attaching an EBS volume in AWS console:

# Step 1: Identify the new disk
lsblk

EXPECTED OUTPUT:
  NAME    SIZE TYPE MOUNTPOINT
  xvda     50G disk
  └─xvda1  50G part /
  xvdf    200G disk              ← New volume, no partition, not mounted

# Step 2: Check if it has a filesystem
sudo file -s /dev/xvdf

EXPECTED OUTPUT (new/blank volume):
  /dev/xvdf: data

EXPECTED OUTPUT (has filesystem):
  /dev/xvdf: Linux rev 1.0 ext4 filesystem data, UUID=...

# Step 3: Create filesystem (ONLY if blank!)
sudo mkfs.ext4 /dev/xvdf

EXPECTED OUTPUT:
  mke2fs 1.46.5 (30-Dec-2021)
  Creating filesystem with 52428800 4k blocks and 13107200 inodes
  ...
  Writing superblocks and filesystem accounting information: done

# Step 4: Create mount point and mount
sudo mkdir -p /data
sudo mount /dev/xvdf /data

# Step 5: Add to fstab for persistence
UUID=$(sudo blkid -s UUID -o value /dev/xvdf)
echo "UUID=$UUID  /data  ext4  defaults,nofail  0  2" | sudo tee -a /etc/fstab

# Step 6: Verify
df -h /data
```

### Scenario 3: Check for Inode Exhaustion

```bash
# Sometimes disk shows space available but you can't create files
# This means you've run out of inodes (file metadata slots)

df -hi

EXPECTED OUTPUT (problem):
  Filesystem     Inodes IUsed IFree IUse% Mounted on
  /dev/sda2        6.3M  6.3M     0  100% /

# Find where the inodes are being used
for dir in /var /tmp /home /usr; do
    echo -n "$dir: "
    find $dir -xdev 2>/dev/null | wc -l
done

# Common cause: millions of tiny session files, cache files, or mail queue items
# Fix: find and delete the culprit
find /var/spool -type f -mtime +7 | wc -l    # Count old mail files
find /tmp -type f -mtime +1 -delete           # Clean old temp files
```

---

## Section 7: Disk Monitoring Commands Summary

```
╔═══════════════════════════════════════════════════════════════╗
║                    DISK MONITORING                            ║
╠═══════════════════════════════════════════════════════════════╣
║  df -hT                   Filesystem usage with types         ║
║  df -hi                   Inode usage                         ║
║  du -sh /path             Total size of a directory           ║
║  du -sh /path/* | sort -rh  Breakdown, sorted by size        ║
║  lsblk                    Device tree                         ║
║  lsblk -f                 Devices with filesystem info        ║
║  findmnt                  Mount tree                          ║
║  sudo blkid               UUID and filesystem types           ║
╠═══════════════════════════════════════════════════════════════╣
║                    MOUNT OPERATIONS                           ║
╠═══════════════════════════════════════════════════════════════╣
║  sudo mount <dev> <path>  Mount a device                      ║
║  sudo umount <path>       Unmount                             ║
║  sudo mount -a            Mount all fstab entries              ║
║  cat /etc/fstab           Show persistent mounts               ║
╠═══════════════════════════════════════════════════════════════╣
║                    DISK CLEANUP                               ║
╠═══════════════════════════════════════════════════════════════╣
║  sudo apt clean           Clear package cache                 ║
║  sudo journalctl --vacuum-size=100M  Trim journals            ║
║  find /path -size +100M   Find large files                    ║
║  find /tmp -mtime +7 -delete  Delete old temp files           ║
║  sudo truncate -s 0 <file>   Empty a log file                ║
╚═══════════════════════════════════════════════════════════════╝
```

---

## Key Takeaways

1. **`df -hT` is your first command when disk alerts fire** — it shows used/available space on every mounted filesystem with types; the `-h` flag makes it human-readable.
2. **`du -sh /path/* | sort -rh` is your detective tool** — it reveals which subdirectories are consuming space; drill down level by level to find the culprit.
3. **`lsblk` shows the physical-to-logical mapping** — from disk to partition to mount point; `lsblk -f` adds filesystem types and UUIDs.
4. **Always use UUIDs in /etc/fstab, never device names** — `/dev/sdb` can change between reboots; UUIDs are permanent and reliable.
5. **Always add `nofail` to fstab for non-root mounts** — without it, a missing disk at boot time drops the server to emergency mode (no SSH!).
6. **Test fstab changes with `mount -a` before rebooting** — a broken fstab can make a server unbootable; always test first.
7. **Inode exhaustion is a hidden killer** — `df -hi` reveals it; millions of tiny files (sessions, cache, mail queue) can exhaust inodes even with disk space available.
8. **`sudo journalctl --vacuum-size=100M` is a quick win** — systemd journal logs can grow quietly to gigabytes; vacuum them regularly.
9. **`find /path -type f -size +100M` finds space hogs** — combine with `ls -lh` or `du -h` to identify and decide what to clean.
10. **The disk investigation workflow is: `df` (which filesystem?) -> `du` (which directory?) -> `find` (which files?) -> clean/archive/delete** — practice this sequence until it's muscle memory.
