# File 17: Archiving and Compression

**Topic:** tar, gzip, bzip2, zip, xz — bundling and compressing files for backups, transfers, and deployments

**WHY THIS MATTERS:** Every deployment, backup, and file transfer in DevOps involves archives. You'll download `.tar.gz` source packages, create `.tar.xz` backups, send `.zip` files to Windows colleagues, and manage compressed log rotations. Knowing which tool to use when — and being able to create, inspect, and extract archives confidently — is a daily skill.

---

## Story: The Moving Company

Imagine you're running a packers-and-movers company in Delhi — "Sharma Packers & Movers". When a family moves from one flat to another, you don't carry items one by one. You have a system:

**Step 1 — Packing (Archiving with `tar`):** You take all the kitchen items — utensils, plates, spices, mixer — and put them in one large cardboard box labeled "KITCHEN." You do the same for bedroom, bathroom, and living room items. Each box is a **tar archive** — multiple files bundled into one container. The items aren't compressed yet; they're just organized together for easy handling.

**Step 2 — Shrink-wrapping (Compression with `gzip`/`bzip2`/`xz`):** Some boxes contain clothes and bedding that can be vacuum-sealed to take up less space. The vacuum sealer is your **compression tool**. `gzip` is the standard vacuum sealer — fast and effective. `bzip2` is a premium sealer that squeezes tighter but takes longer. `xz` is the industrial-grade sealer — maximum compression but slow. You choose based on the situation: quick move across town (gzip), long-term storage unit (xz).

**Step 3 — Labeling (File Extensions):** Every box gets a clear label. `.tar` means packed but not compressed. `.tar.gz` (or `.tgz`) means packed and gzip-compressed. `.tar.bz2` means packed and bzip2-compressed. `.tar.xz` means packed and xz-compressed. `.zip` is the universal format that even your Windows-using cousin can open.

The `.zip` format is like buying boxes from a Western moving company — the box is both a container AND vacuum-sealed in one step. Unlike tar (which separates archiving from compression), zip does both at once.

---

## Section 1: tar — The Tape Archiver

`tar` is the standard Unix tool for bundling files into a single archive. Despite its name (tape archiver), it's used everywhere — not just tapes.

### The Essential tar Commands

```bash
SYNTAX:
  tar [operation] [options] [archive-file] [files/directories]

OPERATIONS (pick ONE):
  -c          Create a new archive
  -x          Extract from an archive
  -t          List contents of an archive (without extracting)

KEY OPTIONS:
  -f <file>   Specify archive filename (ALWAYS needed)
  -v          Verbose — show files being processed
  -z          Filter through gzip (compress/decompress)
  -j          Filter through bzip2 (compress/decompress)
  -J          Filter through xz (compress/decompress)
  -C <dir>    Change to directory before extracting
  -p          Preserve permissions
  --exclude=<pattern>  Skip matching files

MEMORY AID for common combos:
  Create:   tar -czf  (Create, Zip, File)
  Extract:  tar -xzf  (eXtract, Zip, File)
  List:     tar -tzf  (lisT, Zip, File)
```

### Creating Archives

```bash
# Create a simple tar archive (no compression)
tar -cvf backup.tar /home/devops/projects/

EXPECTED OUTPUT:
  /home/devops/projects/
  /home/devops/projects/app.js
  /home/devops/projects/package.json
  /home/devops/projects/node_modules/
  ...

# Create a gzip-compressed archive (.tar.gz or .tgz)
tar -czvf backup.tar.gz /home/devops/projects/

EXPECTED OUTPUT:
  /home/devops/projects/
  /home/devops/projects/app.js
  /home/devops/projects/package.json
  ...

# Create a bzip2-compressed archive (.tar.bz2)
tar -cjvf backup.tar.bz2 /home/devops/projects/

# Create an xz-compressed archive (.tar.xz)
tar -cJvf backup.tar.xz /home/devops/projects/

# Create with exclusions (e.g., skip node_modules and .git)
tar -czvf backup.tar.gz \
  --exclude='node_modules' \
  --exclude='.git' \
  --exclude='*.log' \
  /home/devops/projects/

EXPECTED OUTPUT:
  /home/devops/projects/
  /home/devops/projects/app.js
  /home/devops/projects/package.json
  /home/devops/projects/src/
  /home/devops/projects/src/index.js
  (no node_modules, .git, or .log files)
```

### Listing Archive Contents (Without Extracting)

```bash
# List contents of a .tar.gz
tar -tzvf backup.tar.gz

EXPECTED OUTPUT:
  drwxr-xr-x devops/devops 0 2025-03-19 10:00 home/devops/projects/
  -rw-r--r-- devops/devops 1234 2025-03-19 10:00 home/devops/projects/app.js
  -rw-r--r-- devops/devops  567 2025-03-19 10:00 home/devops/projects/package.json
  drwxr-xr-x devops/devops 0 2025-03-19 10:00 home/devops/projects/src/
  -rw-r--r-- devops/devops  890 2025-03-19 10:00 home/devops/projects/src/index.js

# Count files in archive
tar -tzf backup.tar.gz | wc -l

EXPECTED OUTPUT:
  42

# Check archive size vs original
ls -lh backup.tar.gz
du -sh /home/devops/projects/

EXPECTED OUTPUT:
  -rw-r--r-- 1 devops devops 2.3M Mar 19 10:05 backup.tar.gz
  15M     /home/devops/projects/
```

### Extracting Archives

```bash
# Extract to current directory
tar -xzvf backup.tar.gz

EXPECTED OUTPUT:
  home/devops/projects/
  home/devops/projects/app.js
  home/devops/projects/package.json
  ...

# Extract to a specific directory
tar -xzvf backup.tar.gz -C /tmp/restore/

# Extract a single file from the archive
tar -xzvf backup.tar.gz home/devops/projects/app.js

# Extract bzip2 archive
tar -xjvf backup.tar.bz2

# Extract xz archive
tar -xJvf backup.tar.xz

# Modern tar auto-detects compression (on most systems):
tar -xvf backup.tar.gz      # Works! tar detects gzip
tar -xvf backup.tar.bz2     # Works! tar detects bzip2
tar -xvf backup.tar.xz      # Works! tar detects xz
```

---

## Section 2: gzip, bzip2, xz — Individual File Compression

These tools compress **individual files** (not directories). For directories, combine with `tar`.

### gzip — The Standard

```bash
SYNTAX:
  gzip [options] <file>       # Compress (replaces original with .gz)
  gunzip <file.gz>            # Decompress
  gzip -d <file.gz>           # Same as gunzip
  zcat <file.gz>              # View compressed file without extracting

FLAGS:
  -k          Keep original file (don't delete it)
  -v          Verbose (show compression ratio)
  -d          Decompress
  -1 to -9    Compression level (1=fastest, 9=best compression, default=6)
  -r          Recursive (compress all files in directory)
  -l          List compression info

EXAMPLE:
  # Compress a file
  gzip -v access.log

  EXPECTED OUTPUT:
    access.log:       72.5% -- replaced with access.log.gz

  # View compression stats
  gzip -l access.log.gz

  EXPECTED OUTPUT:
    compressed  uncompressed  ratio  uncompressed_name
        234567        876543  73.2%  access.log

  # Decompress
  gunzip access.log.gz
  # access.log is back, access.log.gz is gone

  # Keep the original
  gzip -k access.log
  # Both access.log AND access.log.gz exist

  # Read compressed file without decompressing
  zcat access.log.gz | head -5
  zgrep "ERROR" access.log.gz      # grep inside compressed file!
```

### bzip2 — Better Compression, Slower

```bash
SYNTAX:
  bzip2 [options] <file>      # Compress (replaces with .bz2)
  bunzip2 <file.bz2>          # Decompress
  bzcat <file.bz2>            # View without extracting

FLAGS:
  -k          Keep original
  -v          Verbose
  -d          Decompress
  -1 to -9    Compression level

EXAMPLE:
  bzip2 -v access.log

  EXPECTED OUTPUT:
    access.log:  5.432:1,  1.473 bits/byte, 81.59% saved, 876543 in, 161234 out.

  bunzip2 access.log.bz2
```

### xz — Maximum Compression

```bash
SYNTAX:
  xz [options] <file>         # Compress (replaces with .xz)
  unxz <file.xz>              # Decompress
  xzcat <file.xz>             # View without extracting

FLAGS:
  -k          Keep original
  -v          Verbose
  -d          Decompress
  -T <N>      Use N threads (0 = auto-detect CPU cores)
  -1 to -9    Compression level

EXAMPLE:
  xz -v access.log

  EXPECTED OUTPUT:
    access.log (1/1)
      100 %       123,456 B / 876,543 B = 0.141, 14.1%

  # Multi-threaded compression (much faster on modern CPUs)
  xz -T0 -v large-database-dump.sql
```

### Compression Comparison

```bash
# Compare all three on the same file
cp /var/log/syslog /tmp/test-gzip
cp /var/log/syslog /tmp/test-bzip2
cp /var/log/syslog /tmp/test-xz

ls -lh /tmp/test-*
# All three are the same size (e.g., 45M)

time gzip /tmp/test-gzip
time bzip2 /tmp/test-bzip2
time xz /tmp/test-xz

ls -lh /tmp/test-*

EXPECTED OUTPUT (approximate):
  -rw-r--r-- 1 devops devops 4.5M test-gzip.gz     (90% ratio, 0.5s)
  -rw-r--r-- 1 devops devops 3.2M test-bzip2.bz2   (93% ratio, 2.0s)
  -rw-r--r-- 1 devops devops 2.1M test-xz.xz       (95% ratio, 5.0s)

# Summary:
# gzip:  Good compression, FAST         → daily use
# bzip2: Better compression, slower      → medium-term backups
# xz:    Best compression, slowest       → long-term archives, distro packages
```

---

## Section 3: zip and unzip — Cross-Platform Archives

`zip` creates archives compatible with Windows, macOS, and Linux.

### Creating Zip Archives

```bash
SYNTAX:
  zip [options] <archive.zip> <files/directories>
  zip -r <archive.zip> <directory>      # Recursive for directories

FLAGS:
  -r          Recursive (include subdirectories)
  -e          Encrypt with password
  -9          Maximum compression
  -x <pattern>  Exclude files matching pattern
  -v          Verbose

EXAMPLE:
  # Zip a directory
  zip -r project.zip /home/devops/projects/

  EXPECTED OUTPUT:
    adding: home/devops/projects/ (stored 0%)
    adding: home/devops/projects/app.js (deflated 65%)
    adding: home/devops/projects/package.json (deflated 42%)
    ...

  # Zip with exclusions
  zip -r project.zip /home/devops/projects/ \
    -x "*/node_modules/*" \
    -x "*/.git/*" \
    -x "*.log"

  # Zip with password protection
  zip -re secret-backup.zip /home/devops/credentials/

  EXPECTED OUTPUT:
    Enter password:
    Verify password:
    adding: home/devops/credentials/aws.conf (deflated 45%)
    ...
```

### Extracting and Inspecting Zip Archives

```bash
SYNTAX:
  unzip [options] <archive.zip>

FLAGS:
  -l          List contents (without extracting)
  -d <dir>    Extract to specific directory
  -o          Overwrite without prompting
  -t          Test archive integrity
  -v          Verbose listing

EXAMPLE:
  # List contents
  unzip -l project.zip

  EXPECTED OUTPUT:
    Archive:  project.zip
      Length      Date    Time    Name
    ---------  ---------- -----   ----
            0  2025-03-19 10:00   home/devops/projects/
         1234  2025-03-19 10:00   home/devops/projects/app.js
          567  2025-03-19 10:00   home/devops/projects/package.json
    ---------                     -------
         4567                     8 files

  # Extract to specific directory
  unzip project.zip -d /tmp/restore/

  # Test integrity
  unzip -t project.zip

  EXPECTED OUTPUT:
    testing: home/devops/projects/app.js     OK
    testing: home/devops/projects/package.json OK
    No errors detected in compressed data of project.zip.
```

---

## Section 4: Practical Backup Scenarios

### Scenario 1: Daily Application Backup

```bash
#!/bin/bash
# daily-backup.sh — Run via cron at 2 AM

BACKUP_DIR="/backups"
APP_DIR="/opt/myapp"
DATE=$(date +%Y-%m-%d)
RETENTION_DAYS=30

# Create backup directory
mkdir -p "$BACKUP_DIR"

# Create compressed backup with timestamp
tar -czvf "$BACKUP_DIR/myapp-$DATE.tar.gz" \
  --exclude='node_modules' \
  --exclude='.git' \
  --exclude='*.log' \
  "$APP_DIR"

# Show backup size
ls -lh "$BACKUP_DIR/myapp-$DATE.tar.gz"

EXPECTED OUTPUT:
  -rw-r--r-- 1 root root 12M Mar 19 02:00 /backups/myapp-2025-03-19.tar.gz

# Remove backups older than retention period
find "$BACKUP_DIR" -name "myapp-*.tar.gz" -mtime +$RETENTION_DAYS -delete

echo "Backup complete: myapp-$DATE.tar.gz"
echo "Remaining backups:"
ls -lht "$BACKUP_DIR"/myapp-*.tar.gz | head -5
```

### Scenario 2: Database Dump and Compress

```bash
# MongoDB backup with compression
DATE=$(date +%Y%m%d-%H%M)

# Dump the database
mongodump --db myapp --out /tmp/mongodump-$DATE

# Compress with gzip (fast — good for daily backups)
tar -czvf /backups/mongodb-$DATE.tar.gz /tmp/mongodump-$DATE

# Or compress with xz (slow but small — good for archival)
tar -cJvf /backups/mongodb-$DATE.tar.xz /tmp/mongodump-$DATE

# Clean up the uncompressed dump
rm -rf /tmp/mongodump-$DATE

# Compare sizes
ls -lh /backups/mongodb-$DATE.*

EXPECTED OUTPUT:
  -rw-r--r-- 1 root root 45M /backups/mongodb-20250319-0200.tar.gz
  -rw-r--r-- 1 root root 28M /backups/mongodb-20250319-0200.tar.xz
```

### Scenario 3: Transfer Files to Another Server

```bash
# Method 1: Create archive locally, then scp
tar -czvf /tmp/deploy-package.tar.gz -C /opt/myapp .
scp /tmp/deploy-package.tar.gz deploy@prod-server:/opt/

# Method 2: Pipe tar through SSH (no temporary file!)
tar -czf - -C /opt/myapp . | ssh deploy@prod-server "tar -xzf - -C /opt/myapp/"

# The '-' means stdin/stdout — tar creates on one end, extracts on the other

# Method 3: rsync (even better for repeated transfers)
rsync -avz /opt/myapp/ deploy@prod-server:/opt/myapp/
```

### Scenario 4: Extract a Specific File from a Backup

```bash
# List the archive to find the file path
tar -tzvf /backups/myapp-2025-03-19.tar.gz | grep "config"

EXPECTED OUTPUT:
  -rw-r--r-- devops/devops 567 2025-03-19 10:00 opt/myapp/config/database.yml
  -rw-r--r-- devops/devops 234 2025-03-19 10:00 opt/myapp/config/app.yml

# Extract just that one file
tar -xzvf /backups/myapp-2025-03-19.tar.gz opt/myapp/config/database.yml

# It extracts to ./opt/myapp/config/database.yml (relative path)
cat opt/myapp/config/database.yml
```

---

## Section 5: Working with Compressed Logs

Most Linux systems compress old logs automatically (via logrotate). You need to work with them without extracting.

```bash
# View compressed log files
ls /var/log/syslog*

EXPECTED OUTPUT:
  /var/log/syslog
  /var/log/syslog.1
  /var/log/syslog.2.gz
  /var/log/syslog.3.gz
  /var/log/syslog.4.gz

# Read compressed logs
zcat /var/log/syslog.2.gz | head -10
zcat /var/log/syslog.2.gz | tail -10

# Search compressed logs
zgrep "ERROR" /var/log/syslog.2.gz
zgrep -c "Failed password" /var/log/auth.log.*.gz

EXPECTED OUTPUT:
  /var/log/auth.log.2.gz:47
  /var/log/auth.log.3.gz:123
  /var/log/auth.log.4.gz:89

# Search across ALL auth logs (current + compressed)
{
  grep "Failed password" /var/log/auth.log
  zgrep "Failed password" /var/log/auth.log.*.gz
} | wc -l

# Compare two compressed files
zdiff /var/log/syslog.2.gz /var/log/syslog.3.gz | head -20
```

---

## Section 6: Archive Format Quick Reference

```
╔═══════════════════════════════════════════════════════════════════════════╗
║ Extension    │ Tool         │ Speed  │ Compression │ Cross-Platform      ║
╠═══════════════════════════════════════════════════════════════════════════╣
║ .tar         │ tar          │ N/A    │ None        │ Linux/Mac           ║
║ .tar.gz/.tgz │ tar + gzip   │ Fast   │ Good        │ Linux/Mac           ║
║ .tar.bz2     │ tar + bzip2  │ Medium │ Better      │ Linux/Mac           ║
║ .tar.xz      │ tar + xz     │ Slow   │ Best        │ Linux/Mac           ║
║ .gz          │ gzip         │ Fast   │ Good        │ Universal           ║
║ .bz2         │ bzip2        │ Medium │ Better      │ Linux/Mac           ║
║ .xz          │ xz           │ Slow   │ Best        │ Linux               ║
║ .zip         │ zip/unzip    │ Fast   │ Good        │ Universal (Windows) ║
╠═══════════════════════════════════════════════════════════════════════════╣
║ WHEN TO USE:                                                             ║
║ • .tar.gz  → Daily backups, deployments, downloads (best balance)       ║
║ • .tar.xz  → Long-term archives, software distribution (smallest size) ║
║ • .zip     → Sharing with Windows users, email attachments              ║
║ • .tar.bz2 → Legacy systems that don't have xz                         ║
╚═══════════════════════════════════════════════════════════════════════════╝
```

### Command Cheat Sheet

```
╔═══════════════════════════════════════════════════════════════════╗
║ Task                          │ Command                          ║
╠═══════════════════════════════════════════════════════════════════╣
║ Create .tar.gz                │ tar -czvf archive.tar.gz /path   ║
║ Extract .tar.gz               │ tar -xzvf archive.tar.gz         ║
║ List .tar.gz contents         │ tar -tzvf archive.tar.gz         ║
║ Create .tar.xz                │ tar -cJvf archive.tar.xz /path  ║
║ Extract .tar.xz               │ tar -xJvf archive.tar.xz        ║
║ Create .zip                   │ zip -r archive.zip /path         ║
║ Extract .zip                  │ unzip archive.zip                ║
║ List .zip contents            │ unzip -l archive.zip             ║
║ Compress single file (gzip)   │ gzip -k file                    ║
║ Decompress .gz                │ gunzip file.gz                   ║
║ View compressed file          │ zcat file.gz                     ║
║ Search compressed file        │ zgrep "pattern" file.gz          ║
║ Extract to specific dir       │ tar -xzvf archive.tar.gz -C /dir║
║ Extract one file              │ tar -xzvf archive.tar.gz path    ║
║ Tar via SSH (no temp file)    │ tar -czf - . | ssh host "tar xzf - -C /dir" ║
╚═══════════════════════════════════════════════════════════════════╝
```

---

## Section 7: Practice Exercises

### Exercise 1: Create Backups with Different Formats

```bash
# Create a test directory with some files
mkdir -p /tmp/testproject/{src,config,docs}
echo "console.log('hello');" > /tmp/testproject/src/app.js
echo "DB_HOST=localhost" > /tmp/testproject/config/database.env
echo "# README" > /tmp/testproject/docs/README.md
dd if=/dev/urandom of=/tmp/testproject/data.bin bs=1M count=10 2>/dev/null

# Create all three compressed formats
tar -czvf /tmp/test-gzip.tar.gz /tmp/testproject/
tar -cjvf /tmp/test-bzip2.tar.bz2 /tmp/testproject/
tar -cJvf /tmp/test-xz.tar.xz /tmp/testproject/
zip -r /tmp/test-zip.zip /tmp/testproject/

# Compare sizes
ls -lh /tmp/test-gzip.tar.gz /tmp/test-bzip2.tar.bz2 /tmp/test-xz.tar.xz /tmp/test-zip.zip

EXPECTED OUTPUT (sizes vary):
  -rw-r--r-- 1 devops devops 10M test-gzip.tar.gz
  -rw-r--r-- 1 devops devops 10M test-bzip2.tar.bz2
  -rw-r--r-- 1 devops devops 10M test-xz.tar.xz
  -rw-r--r-- 1 devops devops 10M test-zip.zip
  (Random data doesn't compress well — try with text files for dramatic differences)
```

### Exercise 2: Extract and Verify

```bash
# Create restore directories
mkdir -p /tmp/restore-{gz,bz2,xz,zip}

# Extract each format
tar -xzvf /tmp/test-gzip.tar.gz -C /tmp/restore-gz/
tar -xjvf /tmp/test-bzip2.tar.bz2 -C /tmp/restore-bz2/
tar -xJvf /tmp/test-xz.tar.xz -C /tmp/restore-xz/
unzip /tmp/test-zip.zip -d /tmp/restore-zip/

# Verify all extractions match the original
diff -r /tmp/testproject/ /tmp/restore-gz/tmp/testproject/
diff -r /tmp/testproject/ /tmp/restore-bz2/tmp/testproject/
# (No output = identical)
```

### Exercise 3: Selective Extraction

```bash
# List only config files in the archive
tar -tzvf /tmp/test-gzip.tar.gz | grep config

# Extract only the config directory
tar -xzvf /tmp/test-gzip.tar.gz --wildcards "*/config/*"
```

---

## Key Takeaways

1. **`tar -czvf` to create, `tar -xzvf` to extract** — these two commands handle 90% of your archiving needs; the `z` flag adds gzip compression.
2. **`tar` bundles files; `gzip`/`bzip2`/`xz` compress them** — tar doesn't compress by itself; the `-z`, `-j`, `-J` flags pipe through compression tools.
3. **Use `.tar.gz` for daily operations** — it's the best balance of speed and compression; `.tar.xz` for long-term archives where size matters more than speed.
4. **Use `.zip` only when sharing with Windows users** — in the Linux/DevOps world, `.tar.gz` is the universal standard.
5. **Always `tar -t` (list) before `tar -x` (extract)** — verify the archive contains what you expect and check if it extracts into a subdirectory or pollutes the current directory.
6. **`--exclude` saves archive space** — always exclude `node_modules`, `.git`, build artifacts, and log files from application backups.
7. **`zcat` and `zgrep` read compressed files without extracting** — essential for analyzing rotated log files (`.gz`) without wasting disk space.
8. **Piping tar through SSH avoids temporary files** — `tar -czf - . | ssh host "tar -xzf - -C /path"` is the fastest way to transfer directory trees between servers.
9. **The `-k` flag with gzip/bzip2/xz keeps the original** — without it, the original file is replaced by the compressed version (surprising for beginners).
10. **Test your backups regularly** — an untested backup is not a backup; use `tar -t` and `unzip -t` to verify archive integrity before you need them.
