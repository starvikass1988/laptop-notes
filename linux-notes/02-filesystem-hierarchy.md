# File 02: The Linux Filesystem Hierarchy

**Topic:** Understanding the Linux directory structure — /, /etc, /var, /home, /opt, /tmp, /usr, /proc, /sys

**WHY THIS MATTERS:** As a DevOps engineer, you will constantly need to know where configuration files live, where logs are stored, where applications are installed, and where temporary files go. Misplacing a file or editing the wrong configuration in the wrong directory can break an entire server. The Linux filesystem hierarchy is not random — every directory has a specific purpose, and knowing this map saves you hours of confusion.

---

## Story: The Government Office Building

Imagine the Linux filesystem as a massive government office building — like a Mantralaya or Secretariat building in India. The building has one main entrance (the root `/`) and every department, every office, every storage room is organized in a specific way for a reason.

The `/etc` directory is like the administrative office on the ground floor where all the official rules, policies, and configuration documents are kept. Every department follows the rules written here. The `/home` directory is like the personal cabins assigned to each government employee — each person has their own space with their own files, and nobody else should enter without permission. The `/var` directory is the records room, constantly growing with new files — daily logs, reports, visitor registers, and mail.

Then there is `/tmp`, the waiting area with plastic chairs. Anyone can sit there, but at the end of the day (or on reboot), the chairs are cleared and everything is cleaned up. The `/opt` directory is like the special wing of the building where outside consultants (third-party software) set up their temporary offices. And `/proc` and `/sys` — these are not real rooms at all. They are like the live dashboard screens in the lobby showing real-time information about the building: how many people are inside, which elevators are running, which ACs are on. The data is generated on the fly, not stored anywhere.

---

## The Filesystem Tree

```mermaid
graph TD
    ROOT["/  (Root — The Building Entrance)"] --> etc["/etc<br/>Configuration Files<br/>(Admin Office)"]
    ROOT --> home["/home<br/>User Home Directories<br/>(Personal Cabins)"]
    ROOT --> var["/var<br/>Variable Data<br/>(Records Room)"]
    ROOT --> tmp["/tmp<br/>Temporary Files<br/>(Waiting Area)"]
    ROOT --> usr["/usr<br/>User Programs<br/>(Main Library)"]
    ROOT --> opt["/opt<br/>Optional Software<br/>(Consultant Wing)"]
    ROOT --> proc["/proc<br/>Process Info<br/>(Live Dashboard)"]
    ROOT --> sys["/sys<br/>System/Hardware Info<br/>(Hardware Dashboard)"]
    ROOT --> bin["/bin<br/>Essential Binaries<br/>(Basic Tools)"]
    ROOT --> sbin["/sbin<br/>System Binaries<br/>(Admin Tools)"]
    ROOT --> dev["/dev<br/>Device Files<br/>(Equipment Room)"]
    ROOT --> boot["/boot<br/>Boot Files<br/>(Generator Room)"]
    ROOT --> lib["/lib<br/>Shared Libraries<br/>(Reference Books)"]
    ROOT --> mnt["/mnt<br/>Mount Points<br/>(Parking Area)"]
    ROOT --> srv["/srv<br/>Service Data<br/>(Public Counter)"]
    ROOT --> run["/run<br/>Runtime Data<br/>(Intercom System)"]

    var --> varlog["/var/log<br/>Log Files"]
    var --> varcache["/var/cache<br/>Cache Data"]
    var --> varmail["/var/mail<br/>Mail Storage"]

    usr --> usrbin["/usr/bin<br/>User Binaries"]
    usr --> usrlib["/usr/lib<br/>Libraries"]
    usr --> usrshare["/usr/share<br/>Shared Data"]
    usr --> usrlocal["/usr/local<br/>Locally Installed"]

    etc --> etcnginx["/etc/nginx"]
    etc --> etcssh["/etc/ssh"]
    etc --> etcpasswd["/etc/passwd"]

    style ROOT fill:#ffcdd2
    style etc fill:#fff9c4
    style home fill:#c8e6c9
    style var fill:#e1bee7
    style proc fill:#b3e5fc
    style sys fill:#b3e5fc
```

---

## Part 1: The Root Directory `/`

Everything in Linux starts from `/`. There is no `C:\` or `D:\` drive like in Windows. Every file, directory, device, and process is accessible through the root filesystem tree.

### Command: `ls /`

**SYNTAX:**
```bash
ls /
```

**EXPECTED OUTPUT:**
```
bin   dev  home  lib    lib64  lost+found  mnt  proc  run   snap  sys  usr
boot  etc  lib   lib32  media  opt         root sbin  srv   tmp   var
```

---

## Part 2: `/etc` — Configuration Files

This is where almost all system-wide configuration files live. If you need to configure a service, you will be editing files here.

### Important files and directories in `/etc`:

| Path | Purpose |
|------|---------|
| `/etc/passwd` | User account information |
| `/etc/shadow` | Encrypted passwords |
| `/etc/group` | Group information |
| `/etc/hostname` | System hostname |
| `/etc/hosts` | Local DNS mappings |
| `/etc/ssh/sshd_config` | SSH server configuration |
| `/etc/nginx/` | Nginx web server config |
| `/etc/apt/sources.list` | APT package sources |
| `/etc/crontab` | System-wide cron jobs |
| `/etc/fstab` | Filesystem mount table |
| `/etc/resolv.conf` | DNS resolver configuration |

### Command: `ls /etc/`

**SYNTAX:**
```bash
ls /etc/ | head -20
```

**EXPECTED OUTPUT:**
```
adduser.conf
alternatives
apache2
apt
bash.bashrc
bash_completion.d
bindresvport.blacklist
ca-certificates
ca-certificates.conf
cloud
cron.d
cron.daily
cron.hourly
crontab
dbus-1
debconf.conf
debian_version
default
deluser.conf
dhcp
```

### Example — View hostname file:

```bash
cat /etc/hostname
```

**EXPECTED OUTPUT:**
```
devops-lab
```

### Example — View hosts file:

```bash
cat /etc/hosts
```

**EXPECTED OUTPUT:**
```
127.0.0.1       localhost
127.0.1.1       devops-lab

# The following lines are desirable for IPv6 capable hosts
::1     localhost ip6-localhost ip6-loopback
ff02::1 ip6-allnodes
ff02::2 ip6-allrouters
```

---

## Part 3: `/home` — User Home Directories

Each user on the system gets a directory under `/home`. This is their personal workspace.

```bash
ls -la /home/
```

**EXPECTED OUTPUT:**
```
total 12
drwxr-xr-x  3 root   root   4096 Mar 19 10:00 .
drwxr-xr-x 19 root   root   4096 Mar 19 09:00 ..
drwxr-xr-x  4 devops devops 4096 Mar 19 10:30 devops
```

### The Home Directory Contains:

```bash
ls -la /home/devops/
```

**EXPECTED OUTPUT:**
```
total 28
drwxr-xr-x 4 devops devops 4096 Mar 19 10:30 .
drwxr-xr-x 3 root   root   4096 Mar 19 10:00 ..
-rw------- 1 devops devops  220 Mar 19 10:00 .bash_logout
-rw-r--r-- 1 devops devops 3771 Mar 19 10:00 .bashrc
drwx------ 2 devops devops 4096 Mar 19 10:15 .cache
-rw-r--r-- 1 devops devops  807 Mar 19 10:00 .profile
drwx------ 2 devops devops 4096 Mar 19 10:10 .ssh
```

> **Note:** The `~` (tilde) symbol is a shortcut for the current user's home directory. `cd ~` and `cd /home/devops` are equivalent if you are the `devops` user. The root user's home is `/root`, not `/home/root`.

---

## Part 4: `/var` — Variable Data

This directory contains data that changes frequently during system operation.

### Key subdirectories:

| Path | Purpose |
|------|---------|
| `/var/log/` | System and application log files |
| `/var/cache/` | Application cache data |
| `/var/mail/` | User mailboxes |
| `/var/spool/` | Queued data (print jobs, cron) |
| `/var/lib/` | Variable state data for applications |
| `/var/www/` | Web server document root (Apache/Nginx default) |
| `/var/tmp/` | Temporary files preserved between reboots |

### Example — View system logs:

```bash
ls /var/log/
```

**EXPECTED OUTPUT:**
```
alternatives.log  auth.log     cloud-init-output.log  dpkg.log     kern.log     syslog
apt               btmp         cloud-init.log         faillog      landscape    unattended-upgrades
auth.log          cloud-init   dmesg                  journal      lastlog      wtmp
```

### Example — Read recent auth log entries:

```bash
sudo tail -5 /var/log/auth.log
```

**EXPECTED OUTPUT:**
```
Mar 19 10:30:01 devops-lab CRON[1234]: pam_unix(cron:session): session opened for user root(uid=0) by (uid=0)
Mar 19 10:30:01 devops-lab CRON[1234]: pam_unix(cron:session): session closed for user root
Mar 19 10:31:15 devops-lab sshd[5678]: Accepted publickey for devops from 192.168.1.100 port 52234 ssh2
Mar 19 10:31:15 devops-lab sshd[5678]: pam_unix(sshd:session): session opened for user devops(uid=1001) by (uid=0)
Mar 19 10:31:15 devops-lab systemd-logind[456]: New session 3 of user devops.
```

---

## Part 5: `/tmp` — Temporary Files

This directory is for temporary files. Any user can write here. Files are typically deleted on reboot.

```bash
ls -la /tmp/
```

**EXPECTED OUTPUT:**
```
total 12
drwxrwxrwt  8 root root 4096 Mar 19 10:00 .
drwxr-xr-x 19 root root 4096 Mar 19 09:00 ..
drwxrwxrwt  2 root root 4096 Mar 19 09:00 .ICE-unix
drwxrwxrwt  2 root root 4096 Mar 19 09:00 .X11-unix
```

> **Notice the `t` in permissions (`drwxrwxrwt`).** This is the "sticky bit" — it means anyone can create files here, but only the file owner can delete their own files. We will cover this in detail in the permissions episode.

---

## Part 6: `/usr` — User Programs (The Main Library)

This is where the majority of user-installed programs and their data live. Think of it as the main library of the building.

| Path | Purpose |
|------|---------|
| `/usr/bin/` | Most user commands (python3, git, curl, etc.) |
| `/usr/sbin/` | System administration commands |
| `/usr/lib/` | Libraries for `/usr/bin` and `/usr/sbin` |
| `/usr/share/` | Architecture-independent shared data (docs, icons) |
| `/usr/local/` | Locally compiled/installed software (not from apt) |

### Example — See where common commands live:

```bash
which python3
```

**EXPECTED OUTPUT:**
```
/usr/bin/python3
```

```bash
which git
```

**EXPECTED OUTPUT:**
```
/usr/bin/git
```

---

## Part 7: `/opt` — Optional (Third-Party) Software

Software that does not follow the standard Linux packaging conventions goes here. If you download a binary release of something (like a monitoring tool, IDE, or custom application), `/opt` is the conventional place.

**Common examples:**
```
/opt/google/chrome/
/opt/lampp/
/opt/containerd/
```

### Command: `ls /opt/`

```bash
ls /opt/
```

**EXPECTED OUTPUT (on a fresh server):**
```
(may be empty or contain cloud-init related directories)
```

---

## Part 8: `/proc` — Process Information (Virtual Filesystem)

This is NOT a real directory on disk. The kernel generates this information on the fly. Every running process gets a numbered directory here.

### Key files in `/proc`:

| Path | Purpose |
|------|---------|
| `/proc/cpuinfo` | CPU information |
| `/proc/meminfo` | Memory information |
| `/proc/uptime` | System uptime in seconds |
| `/proc/loadavg` | System load averages |
| `/proc/[PID]/` | Information about process with that PID |
| `/proc/version` | Kernel version |

### Example:

```bash
cat /proc/cpuinfo | head -10
```

**EXPECTED OUTPUT:**
```
processor	: 0
vendor_id	: GenuineIntel
cpu family	: 6
model		: 85
model name	: Intel(R) Xeon(R) Platinum 8168 CPU @ 2.70GHz
stepping	: 4
microcode	: 0x1
cpu MHz		: 2693.670
cache size	: 33792 KB
physical id	: 0
```

```bash
cat /proc/meminfo | head -5
```

**EXPECTED OUTPUT:**
```
MemTotal:        1000048 kB
MemFree:          422180 kB
MemAvailable:     688412 kB
Buffers:           34560 kB
Cached:           241672 kB
```

---

## Part 9: `/sys` — System and Hardware Information

Similar to `/proc`, this is a virtual filesystem. It provides a structured view of the kernel's device model — information about hardware, drivers, and kernel subsystems.

```bash
ls /sys/
```

**EXPECTED OUTPUT:**
```
block  bus  class  dev  devices  firmware  fs  hypervisor  kernel  module  power
```

### Example — See block devices:

```bash
ls /sys/block/
```

**EXPECTED OUTPUT:**
```
loop0  loop1  loop2  loop3  loop4  loop5  loop6  loop7  vda
```

---

## Part 10: Other Important Directories

### `/bin` and `/sbin` — Essential Binaries

On modern Ubuntu systems, `/bin` is a symlink to `/usr/bin`, and `/sbin` is a symlink to `/usr/sbin`. Historically:
- `/bin/` contained essential commands needed for single-user mode (ls, cp, mv, cat, etc.)
- `/sbin/` contained system binaries (fdisk, mkfs, iptables, etc.)

```bash
ls -l /bin
```

**EXPECTED OUTPUT:**
```
lrwxrwxrwx 1 root root 7 Mar 19 09:00 /bin -> usr/bin
```

### `/dev` — Device Files

Everything in Linux is a file — including hardware devices. Disks, terminals, and random number generators all appear as files here.

| Path | Purpose |
|------|---------|
| `/dev/sda` | First SCSI/SATA disk |
| `/dev/vda` | First VirtIO disk (common on VPS) |
| `/dev/null` | Black hole — discards everything |
| `/dev/zero` | Produces infinite zero bytes |
| `/dev/random` | Produces random data |
| `/dev/tty` | Current terminal |

### Example — The famous `/dev/null`:

```bash
echo "This disappears into nothing" > /dev/null
cat /dev/null
```

**EXPECTED OUTPUT:**
```
(no output — everything sent to /dev/null is discarded)
```

### `/boot` — Boot Files

Contains the Linux kernel, initial RAM disk, and bootloader configuration. Do NOT modify files here unless you know exactly what you are doing.

```bash
ls /boot/
```

**EXPECTED OUTPUT:**
```
config-5.15.0-91-generic  grub                          initrd.img-5.15.0-91-generic  vmlinuz
config-5.15.0-92-generic  initrd.img                    initrd.img-5.15.0-92-generic  vmlinuz-5.15.0-91-generic
efi                       initrd.img-5.15.0-91-generic  System.map-5.15.0-91-generic  vmlinuz-5.15.0-92-generic
```

### `/mnt` and `/media` — Mount Points

- `/mnt/` — Temporary mount point for sysadmins (mounting external drives manually)
- `/media/` — Auto-mounted removable media (USB drives, CDs)

### `/srv` — Service Data

Data for services provided by the system. Some web servers store website files here instead of `/var/www`.

### `/run` — Runtime Data

Temporary runtime data since last boot. Contains PID files, sockets, and other transient data. Cleared on reboot.

---

## Part 11: Understanding the Hierarchy with `tree`

### Command: `tree`

Displays directory structure as a tree.

**SYNTAX:**
```bash
tree [options] [directory]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-L N` | Limit depth to N levels |
| `-d` | Directories only |
| `-a` | Include hidden files |
| `-h` | Human-readable file sizes |

**Example — Show top 2 levels from root:**
```bash
tree -L 1 -d /
```

**EXPECTED OUTPUT:**
```
/
├── bin -> usr/bin
├── boot
├── dev
├── etc
├── home
├── lib -> usr/lib
├── lib32 -> usr/lib32
├── lib64 -> usr/lib64
├── libx32 -> usr/libx32
├── lost+found
├── media
├── mnt
├── opt
├── proc
├── root
├── run
├── sbin -> usr/sbin
├── snap
├── srv
├── sys
├── tmp
├── usr
└── var

24 directories
```

> **Install tree if not available:** `sudo apt install tree`

---

## Part 12: Useful Navigation Commands

### Command: `pwd`

Print Working Directory — shows where you currently are.

**SYNTAX:**
```bash
pwd
```

**EXPECTED OUTPUT:**
```
/home/devops
```

### Command: `cd`

Change Directory.

**SYNTAX:**
```bash
cd [directory]
```

**Common shortcuts:**
| Command | Goes To |
|---------|---------|
| `cd` | Home directory |
| `cd ~` | Home directory |
| `cd /` | Root directory |
| `cd ..` | Parent directory |
| `cd -` | Previous directory |

### Command: `du`

Disk Usage — shows size of directories.

**SYNTAX:**
```bash
du [options] [directory]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-h` | Human-readable sizes |
| `-s` | Summary (total only) |
| `--max-depth=N` | Limit directory depth |

**Example:**
```bash
sudo du -sh /var/log/
```

**EXPECTED OUTPUT:**
```
48M	/var/log/
```

**Example — Top-level directory sizes:**
```bash
sudo du -h --max-depth=1 / 2>/dev/null | sort -hr | head -10
```

**EXPECTED OUTPUT:**
```
2.1G	/
1.2G	/usr
312M	/var
152M	/boot
98M	/snap
48M	/lib
12M	/etc
8.0M	/sbin
4.0M	/root
2.0M	/run
```

---

## Key Takeaways

1. The Linux filesystem starts from a single root `/` — there are no drive letters like Windows.
2. `/etc` holds all system-wide configuration files; this is where you configure services like SSH, Nginx, and cron.
3. `/home` contains personal directories for each user; the root user's home is `/root`, not `/home/root`.
4. `/var` stores variable data that changes frequently, especially logs in `/var/log/` — the first place to check when troubleshooting.
5. `/tmp` is a shared temporary space cleared on reboot; the sticky bit prevents users from deleting each other's files.
6. `/usr` is the main library of user programs; most commands you run daily live in `/usr/bin/`.
7. `/opt` is reserved for third-party software that does not come from the system's package manager.
8. `/proc` and `/sys` are virtual filesystems generated by the kernel in real time — they do not exist on disk.
9. `/dev` represents devices as files, including the famous `/dev/null` black hole.
10. Understanding this hierarchy is not optional — it is the mental map you use every single day as a DevOps engineer.
