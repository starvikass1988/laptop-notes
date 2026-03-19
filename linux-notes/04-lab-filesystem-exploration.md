# File 04: Lab — Filesystem Exploration

**Topic:** Hands-on lab — explore the filesystem, create directory structures, find files, and work with links

**WHY THIS MATTERS:** Reading about commands is not enough. You need muscle memory. This lab forces you to actually type the commands, see the output, debug mistakes, and build confidence. In a real DevOps job, nobody will give you a tutorial — you will be dropped on a server and expected to find your way around. This lab simulates exactly that experience.

---

## Prerequisites

Before starting this lab, make sure you have:

1. A running VPS with Ubuntu 22.04 (set up in Episode 01)
2. SSH access as your non-root user (e.g., `devops`)
3. `tree` installed (`sudo apt install tree -y`)
4. Completed Episodes 01-03 (or at least read through the commands)

### Verify your setup:

```bash
whoami
```

**EXPECTED OUTPUT:**
```
devops
```

```bash
tree --version
```

**EXPECTED OUTPUT:**
```
tree v2.0.2 (c) 1996 - 2022 by Steve Baker, Thomas Moore, Francesc Rocher, Florian Sesser, Kyosuke Tokoro
```

If `tree` is not installed:
```bash
sudo apt install tree -y
```

---

## Exercise 1: Filesystem Reconnaissance (Estimated Time: 10 minutes)

### Task 1.1: Map the top-level directories

**Objective:** List all top-level directories and identify their purpose.

```bash
ls -la /
```

**EXPECTED OUTPUT:**
```
total 68
drwxr-xr-x  19 root root  4096 Mar 19 09:00 .
drwxr-xr-x  19 root root  4096 Mar 19 09:00 ..
lrwxrwxrwx   1 root root     7 Mar 19 09:00 bin -> usr/bin
drwxr-xr-x   3 root root  4096 Mar 19 09:00 boot
drwxr-xr-x  16 root root  3520 Mar 19 09:00 dev
drwxr-xr-x  95 root root  4096 Mar 19 10:00 etc
drwxr-xr-x   3 root root  4096 Mar 19 10:00 home
lrwxrwxrwx   1 root root     7 Mar 19 09:00 lib -> usr/lib
drwxr-xr-x   2 root root  4096 Mar 19 09:00 lost+found
drwxr-xr-x   2 root root  4096 Mar 19 09:00 media
drwxr-xr-x   2 root root  4096 Mar 19 09:00 mnt
drwxr-xr-x   2 root root  4096 Mar 19 09:00 opt
dr-xr-xr-x 125 root root     0 Mar 19 09:00 proc
drwx------   5 root root  4096 Mar 19 10:00 root
drwxr-xr-x  24 root root   780 Mar 19 10:30 run
lrwxrwxrwx   1 root root     8 Mar 19 09:00 sbin -> usr/sbin
drwxr-xr-x   2 root root  4096 Mar 19 09:00 srv
dr-xr-xr-x  13 root root     0 Mar 19 09:00 sys
drwxrwxrwt   8 root root  4096 Mar 19 10:00 tmp
drwxr-xr-x  14 root root  4096 Mar 19 09:00 usr
drwxr-xr-x  13 root root  4096 Mar 19 09:00 var
```

**Your task:** Write down which directories are symlinks (notice the `->` arrows). Which directories have special permissions (look at `/tmp` and `/proc`)?

### Task 1.2: Check disk usage of each top-level directory

```bash
sudo du -sh /* 2>/dev/null | sort -hr
```

**EXPECTED OUTPUT:**
```
1.2G	/usr
312M	/var
152M	/boot
98M	/snap
48M	/lib
12M	/etc
8.0M	/sbin
4.0M	/root
2.0M	/run
1.0M	/home
0	/sys
0	/proc
0	/dev
0	/tmp
0	/srv
0	/opt
0	/mnt
0	/media
```

**Observe:** /proc, /sys, and /dev show 0 because they are virtual filesystems.

### Task 1.3: Explore /etc configuration files

```bash
ls /etc/*.conf | head -15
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
/etc/sysctl.conf
/etc/ucf.conf
```

**Read some of these files to understand what they configure:**
```bash
cat /etc/host.conf
```

**EXPECTED OUTPUT:**
```
# The "order" line is only used by old versions of the C library.
multi on
```

### Task 1.4: Explore /proc for system information

```bash
cat /proc/version
```

**EXPECTED OUTPUT:**
```
Linux version 5.15.0-91-generic (buildd@lcy02-amd64-045) (gcc (Ubuntu 11.4.0-1ubuntu1~22.04) 11.4.0, GNU ld (GNU Binutils for Ubuntu) 2.38) #101-Ubuntu SMP
```

```bash
cat /proc/loadavg
```

**EXPECTED OUTPUT:**
```
0.00 0.01 0.05 1/120 5678
```

**Count running processes:**
```bash
ls -d /proc/[0-9]* | wc -l
```

**EXPECTED OUTPUT:**
```
85
```

---

## Exercise 2: Building a Project Structure (Estimated Time: 15 minutes)

### Task 2.1: Create a web application project structure

Build the following directory structure:

```
~/devops-lab/
├── webapp/
│   ├── src/
│   │   ├── controllers/
│   │   ├── models/
│   │   ├── views/
│   │   └── utils/
│   ├── public/
│   │   ├── css/
│   │   ├── js/
│   │   └── images/
│   ├── config/
│   ├── tests/
│   │   ├── unit/
│   │   └── integration/
│   └── docs/
├── scripts/
│   ├── deploy/
│   └── backup/
├── logs/
└── data/
    ├── raw/
    └── processed/
```

**Commands:**
```bash
mkdir -pv ~/devops-lab/webapp/{src/{controllers,models,views,utils},public/{css,js,images},config,tests/{unit,integration},docs}
mkdir -pv ~/devops-lab/scripts/{deploy,backup}
mkdir -pv ~/devops-lab/{logs,data/{raw,processed}}
```

**EXPECTED OUTPUT (partial):**
```
mkdir: created directory '/home/devops/devops-lab'
mkdir: created directory '/home/devops/devops-lab/webapp'
mkdir: created directory '/home/devops/devops-lab/webapp/src'
mkdir: created directory '/home/devops/devops-lab/webapp/src/controllers'
...
```

### Task 2.2: Verify the structure

```bash
tree ~/devops-lab/
```

**EXPECTED OUTPUT:**
```
/home/devops/devops-lab/
├── data
│   ├── processed
│   └── raw
├── logs
├── scripts
│   ├── backup
│   └── deploy
└── webapp
    ├── config
    ├── docs
    ├── public
    │   ├── css
    │   ├── images
    │   └── js
    ├── src
    │   ├── controllers
    │   ├── models
    │   ├── utils
    │   └── views
    └── tests
        ├── integration
        └── unit

20 directories, 0 files
```

### Task 2.3: Populate with sample files

```bash
# Create configuration files
echo "DB_HOST=localhost" > ~/devops-lab/webapp/config/database.conf
echo "PORT=3000" > ~/devops-lab/webapp/config/server.conf
echo "LOG_LEVEL=info" > ~/devops-lab/webapp/config/logging.conf

# Create source files
echo "// Main application entry point" > ~/devops-lab/webapp/src/app.js
echo "// User controller" > ~/devops-lab/webapp/src/controllers/userController.js
echo "// Product controller" > ~/devops-lab/webapp/src/controllers/productController.js
echo "// User model" > ~/devops-lab/webapp/src/models/user.js
echo "// Product model" > ~/devops-lab/webapp/src/models/product.js
echo "// Index view" > ~/devops-lab/webapp/src/views/index.html
echo "// Helper utilities" > ~/devops-lab/webapp/src/utils/helpers.js

# Create public files
echo "body { margin: 0; }" > ~/devops-lab/webapp/public/css/style.css
echo "console.log('loaded');" > ~/devops-lab/webapp/public/js/main.js

# Create test files
echo "// User tests" > ~/devops-lab/webapp/tests/unit/user.test.js
echo "// Product tests" > ~/devops-lab/webapp/tests/unit/product.test.js
echo "// API integration test" > ~/devops-lab/webapp/tests/integration/api.test.js

# Create scripts
echo "#!/bin/bash" > ~/devops-lab/scripts/deploy/deploy.sh
echo "echo 'Deploying...'" >> ~/devops-lab/scripts/deploy/deploy.sh
echo "#!/bin/bash" > ~/devops-lab/scripts/backup/backup.sh
echo "echo 'Backing up...'" >> ~/devops-lab/scripts/backup/backup.sh

# Create log files
echo "[2026-03-19 10:00:00] Server started" > ~/devops-lab/logs/app.log
echo "[2026-03-19 10:00:01] Error: Connection refused" > ~/devops-lab/logs/error.log

# Create data files
echo "id,name,email" > ~/devops-lab/data/raw/users.csv
echo "1,Raj,raj@example.com" >> ~/devops-lab/data/raw/users.csv
echo "2,Priya,priya@example.com" >> ~/devops-lab/data/raw/users.csv
echo "id,name,email,status" > ~/devops-lab/data/processed/users_clean.csv
echo "1,Raj,raj@example.com,active" >> ~/devops-lab/data/processed/users_clean.csv
```

### Task 2.4: Verify the populated structure

```bash
tree ~/devops-lab/
```

**EXPECTED OUTPUT:**
```
/home/devops/devops-lab/
├── data
│   ├── processed
│   │   └── users_clean.csv
│   └── raw
│       └── users.csv
├── logs
│   ├── app.log
│   └── error.log
├── scripts
│   ├── backup
│   │   └── backup.sh
│   └── deploy
│       └── deploy.sh
└── webapp
    ├── config
    │   ├── database.conf
    │   ├── logging.conf
    │   └── server.conf
    ├── docs
    ├── public
    │   ├── css
    │   │   └── style.css
    │   ├── images
    │   └── js
    │       └── main.js
    ├── src
    │   ├── app.js
    │   ├── controllers
    │   │   ├── productController.js
    │   │   └── userController.js
    │   ├── models
    │   │   ├── product.js
    │   │   └── user.js
    │   ├── utils
    │   │   └── helpers.js
    │   └── views
    │       └── index.html
    └── tests
        ├── integration
        │   └── api.test.js
        └── unit
            ├── product.test.js
            └── user.test.js

20 directories, 17 files
```

---

## Exercise 3: File Search Challenges (Estimated Time: 15 minutes)

### Task 3.1: Find all JavaScript files

```bash
find ~/devops-lab -name "*.js" -type f
```

**EXPECTED OUTPUT:**
```
/home/devops/devops-lab/webapp/src/app.js
/home/devops/devops-lab/webapp/src/controllers/userController.js
/home/devops/devops-lab/webapp/src/controllers/productController.js
/home/devops/devops-lab/webapp/src/models/user.js
/home/devops/devops-lab/webapp/src/models/product.js
/home/devops/devops-lab/webapp/src/utils/helpers.js
/home/devops/devops-lab/webapp/public/js/main.js
/home/devops/devops-lab/webapp/tests/unit/user.test.js
/home/devops/devops-lab/webapp/tests/unit/product.test.js
/home/devops/devops-lab/webapp/tests/integration/api.test.js
```

### Task 3.2: Find all configuration files

```bash
find ~/devops-lab -name "*.conf" -type f
```

**EXPECTED OUTPUT:**
```
/home/devops/devops-lab/webapp/config/database.conf
/home/devops/devops-lab/webapp/config/server.conf
/home/devops/devops-lab/webapp/config/logging.conf
```

### Task 3.3: Find all test files

```bash
find ~/devops-lab -name "*.test.js" -type f
```

**EXPECTED OUTPUT:**
```
/home/devops/devops-lab/webapp/tests/unit/user.test.js
/home/devops/devops-lab/webapp/tests/unit/product.test.js
/home/devops/devops-lab/webapp/tests/integration/api.test.js
```

### Task 3.4: Find all empty directories

```bash
find ~/devops-lab -type d -empty
```

**EXPECTED OUTPUT:**
```
/home/devops/devops-lab/webapp/docs
/home/devops/devops-lab/webapp/public/images
```

### Task 3.5: Find all shell scripts

```bash
find ~/devops-lab -name "*.sh" -type f
```

**EXPECTED OUTPUT:**
```
/home/devops/devops-lab/scripts/deploy/deploy.sh
/home/devops/devops-lab/scripts/backup/backup.sh
```

### Task 3.6: Find files containing the word "error" (case-insensitive)

```bash
grep -ril "error" ~/devops-lab/
```

**EXPECTED OUTPUT:**
```
/home/devops/devops-lab/logs/error.log
```

### Task 3.7: Count files by extension

```bash
find ~/devops-lab -type f | sed 's/.*\.//' | sort | uniq -c | sort -rn
```

**EXPECTED OUTPUT:**
```
     10 js
      3 conf
      2 log
      2 csv
      1 html
      1 css
      1 sh (appears as backup.sh and deploy.sh)
```

### Task 3.8: Find files modified in the last hour

```bash
find ~/devops-lab -type f -mmin -60
```

**EXPECTED OUTPUT:**
```
(all files, since we just created them)
```

---

## Exercise 4: Working with Links (Estimated Time: 15 minutes)

### Task 4.1: Create a symbolic link to the config directory

```bash
ln -s ~/devops-lab/webapp/config ~/devops-lab/quick-config
ls -la ~/devops-lab/quick-config
```

**EXPECTED OUTPUT:**
```
lrwxrwxrwx 1 devops devops 42 Mar 19 10:00 /home/devops/devops-lab/quick-config -> /home/devops/devops-lab/webapp/config
```

### Task 4.2: Verify the symlink works

```bash
cat ~/devops-lab/quick-config/database.conf
```

**EXPECTED OUTPUT:**
```
DB_HOST=localhost
```

### Task 4.3: Create a hard link to a log file

```bash
ln ~/devops-lab/logs/app.log ~/devops-lab/logs/app-hardlink.log
ls -li ~/devops-lab/logs/
```

**EXPECTED OUTPUT:**
```
131080 -rw-r--r-- 2 devops devops 41 Mar 19 10:00 app-hardlink.log
131080 -rw-r--r-- 2 devops devops 41 Mar 19 10:00 app.log
131081 -rw-r--r-- 1 devops devops 48 Mar 19 10:00 error.log
```

**Observe:** `app.log` and `app-hardlink.log` share the same inode (131080) and the link count is 2.

### Task 4.4: Test hard link resilience

```bash
# Add content to the original
echo "[2026-03-19 10:05:00] New request received" >> ~/devops-lab/logs/app.log

# Check the hard link — it should have the new content too
cat ~/devops-lab/logs/app-hardlink.log
```

**EXPECTED OUTPUT:**
```
[2026-03-19 10:00:00] Server started
[2026-03-19 10:05:00] New request received
```

### Task 4.5: Test symlink behavior when target is deleted

```bash
# Create a test file and symlink
echo "test data" > ~/devops-lab/data/testfile.txt
ln -s ~/devops-lab/data/testfile.txt ~/devops-lab/data/testlink.txt

# Verify it works
cat ~/devops-lab/data/testlink.txt
```

**EXPECTED OUTPUT:**
```
test data
```

```bash
# Now delete the original
rm ~/devops-lab/data/testfile.txt

# Try to read through the symlink
cat ~/devops-lab/data/testlink.txt
```

**EXPECTED OUTPUT:**
```
cat: /home/devops/devops-lab/data/testlink.txt: No such file or directory
```

### Task 4.6: Find all symbolic links in the project

```bash
find ~/devops-lab -type l
```

**EXPECTED OUTPUT:**
```
/home/devops/devops-lab/quick-config
/home/devops/devops-lab/data/testlink.txt
```

### Task 4.7: Find broken symbolic links

```bash
find ~/devops-lab -xtype l
```

**EXPECTED OUTPUT:**
```
/home/devops/devops-lab/data/testlink.txt
```

---

## Exercise 5: File Copy and Move Operations (Estimated Time: 10 minutes)

### Task 5.1: Create a backup of the entire webapp

```bash
cp -rv ~/devops-lab/webapp ~/devops-lab/webapp-backup-$(date +%Y%m%d)
```

**EXPECTED OUTPUT:**
```
'/home/devops/devops-lab/webapp' -> '/home/devops/devops-lab/webapp-backup-20260319'
'/home/devops/devops-lab/webapp/src' -> '/home/devops/devops-lab/webapp-backup-20260319/src'
'/home/devops/devops-lab/webapp/src/app.js' -> '/home/devops/devops-lab/webapp-backup-20260319/src/app.js'
...
```

### Task 5.2: Move log files to an archive

```bash
mkdir -p ~/devops-lab/logs/archive
cp ~/devops-lab/logs/*.log ~/devops-lab/logs/archive/
ls ~/devops-lab/logs/archive/
```

**EXPECTED OUTPUT:**
```
app-hardlink.log  app.log  error.log
```

### Task 5.3: Rename files with a pattern

```bash
cd ~/devops-lab/webapp/config/
for f in *.conf; do
    cp "$f" "${f%.conf}.conf.bak"
done
ls ~/devops-lab/webapp/config/
```

**EXPECTED OUTPUT:**
```
database.conf  database.conf.bak  logging.conf  logging.conf.bak  server.conf  server.conf.bak
```

### Task 5.4: Use stat to compare original and backup

```bash
stat ~/devops-lab/webapp/src/app.js
stat ~/devops-lab/webapp-backup-*/src/app.js
```

**Observe:** Compare the timestamps, inode numbers (they should be different), and file sizes (should be the same).

---

## Exercise 6: System Filesystem Exploration (Estimated Time: 10 minutes)

### Task 6.1: Find the 10 largest files on the system

```bash
sudo find / -type f -size +5M 2>/dev/null -exec ls -lhS {} + | sort -k5 -hr | head -10
```

**EXPECTED OUTPUT (varies by system):**
```
-rw-r--r-- 1 root root  52M Mar 19 09:00 /usr/lib/x86_64-linux-gnu/libLLVM-14.so.1
-rw-r--r-- 1 root root  30M Mar 19 09:00 /usr/lib/x86_64-linux-gnu/libicudata.so.70.1
...
```

### Task 6.2: Explore /dev/null and /dev/zero

```bash
# Send output to the black hole
echo "This will disappear" > /dev/null
echo $?
```

**EXPECTED OUTPUT:**
```
0
```

```bash
# Read 10 bytes of zeros
head -c 10 /dev/zero | xxd
```

**EXPECTED OUTPUT:**
```
00000000: 0000 0000 0000 0000 0000                 ..........
```

### Task 6.3: Explore /proc for your own process

```bash
echo $$          # Your shell's PID
ls /proc/$$/     # Your shell's process directory
cat /proc/$$/cmdline | tr '\0' ' '
```

**EXPECTED OUTPUT:**
```
1234
attr  cgroup  cmdline  comm  cwd  environ  exe  fd  ...
-bash
```

### Task 6.4: Check which filesystem each directory is on

```bash
df -hT / /tmp /home /boot
```

**EXPECTED OUTPUT:**
```
Filesystem     Type  Size  Used Avail Use% Mounted on
/dev/vda1      ext4   25G  2.1G   22G   9% /
/dev/vda1      ext4   25G  2.1G   22G   9% /tmp
/dev/vda1      ext4   25G  2.1G   22G   9% /home
/dev/vda1      ext4   25G  2.1G   22G   9% /boot
```

---

## Cleanup

After completing all exercises, clean up the lab environment:

```bash
# Remove the entire lab directory
rm -rf ~/devops-lab

# Verify it is gone
ls ~/devops-lab
```

**EXPECTED OUTPUT:**
```
ls: cannot access '/home/devops/devops-lab': No such file or directory
```

> **Optional:** If you want to keep the lab for future reference, skip the cleanup. The total size is minimal (under 1 MB).

---

## Key Takeaways

1. The `mkdir -p` command with brace expansion (`{a,b,c}`) is a powerful way to create complex directory structures in a single command.
2. `find` is indispensable for locating files by name, size, type, modification time, and ownership across the filesystem.
3. Hard links share the same inode and survive deletion of the original; symbolic links break when the target is removed.
4. `find -xtype l` specifically finds broken symbolic links — useful for cleanup tasks.
5. Always verify directory structures with `tree` after creating them to confirm correctness.
6. `/proc` contains live process information accessible as files — each PID has its own directory.
7. `stat` reveals detailed metadata that `ls` does not show, including all three timestamps and inode information.
8. Brace expansion, `date` formatting, and loops are essential for batch file operations in real DevOps work.
9. The `2>/dev/null` pattern suppresses permission denied errors when searching with `find` as a non-root user.
10. Hands-on practice is the only way to build the muscle memory needed for efficient server administration.
