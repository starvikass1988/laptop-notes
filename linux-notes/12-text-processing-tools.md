# File 12: Text Processing Tools

**Topic:** grep, sed, awk, cut, sort, uniq, wc, head, tail, tr, diff — the essential text manipulation toolkit

**WHY THIS MATTERS:** Servers don't have GUIs. Logs, configs, data files, CSVs, API responses — everything is text. DevOps engineers who master text processing can diagnose problems in seconds that take others hours. These commands are the Swiss Army knife of Linux administration.

---

## Story: The Newspaper Editor's Desk

Picture the bustling newsroom of *The Times of India* in Mumbai, circa 1995 — before computers took over. The chief editor sits at a massive desk covered in printed articles, wire reports, and press releases.

Every morning, reporters dump hundreds of pages of raw copy on the editor's desk. The editor's job isn't to write — it's to **find** the right stories (that's `grep`), **transform** them to fit the newspaper's style (`sed`), **extract** specific columns of data like cricket scores from scorecards (`awk` and `cut`), **sort** articles by importance (`sort`), **remove duplicate** wire reports that came from multiple agencies (`uniq`), **count** words to ensure articles fit the column space (`wc`), read just the **headline** or **conclusion** (`head` and `tail`), **translate** regional spellings to standard ones (`tr`), and **compare** today's edition proof with yesterday's to spot changes (`diff`).

Without these skills, the editor would drown in paper. Without text processing commands, you'll drown in log files. The newsroom had physical tools — scissors, glue, red pens. Your newsroom tools are `grep`, `sed`, `awk`, and friends.

---

## Text Processing Pipeline Overview

```mermaid
graph LR
    A[Raw Text Input] --> B[grep: Filter Lines]
    B --> C[cut/awk: Extract Fields]
    C --> D[sort: Order Data]
    D --> E[uniq: Remove Duplicates]
    E --> F[wc: Count Results]

    A --> G[sed: Transform Text]
    G --> H[tr: Translate Characters]

    A --> I[head/tail: View Portions]

    J[File A] --> K[diff: Compare Files]
    L[File B] --> K

    style A fill:#f9f,stroke:#333,stroke-width:2px
    style F fill:#9f9,stroke:#333,stroke-width:2px
    style K fill:#9f9,stroke:#333,stroke-width:2px
```

---

## Section 1: grep — Find Lines Matching a Pattern

`grep` stands for **G**lobal **R**egular **E**xpression **P**rint. It searches files line by line and prints lines that match your pattern.

### Basic Usage

```bash
SYNTAX:
  grep [options] "pattern" <file>
  grep [options] "pattern" <file1> <file2> ...
  <command> | grep [options] "pattern"

FLAGS:
  -i          Case-insensitive search
  -v          Invert match (show lines that DON'T match)
  -n          Show line numbers
  -c          Count matching lines (don't show them)
  -r          Recursive search through directories
  -l          Show only filenames that contain matches
  -w          Match whole words only
  -A <N>      Show N lines AFTER each match
  -B <N>      Show N lines BEFORE each match
  -C <N>      Show N lines of context (before AND after)
  -E          Extended regex (same as egrep)
  -o          Show only the matching part, not the whole line
  --color     Highlight matches (usually default on modern systems)
```

### Examples with Expected Output

```bash
# Create a sample log file for practice
cat > /tmp/app.log << 'EOF'
2025-03-19 10:00:01 INFO  Server started on port 3000
2025-03-19 10:00:02 INFO  Database connected to mongodb://localhost:27017
2025-03-19 10:01:15 WARN  High memory usage: 85%
2025-03-19 10:02:30 ERROR Connection refused to redis://localhost:6379
2025-03-19 10:02:31 ERROR Retry attempt 1 failed
2025-03-19 10:02:36 ERROR Retry attempt 2 failed
2025-03-19 10:02:41 INFO  Redis reconnected successfully
2025-03-19 10:05:00 INFO  Health check passed
2025-03-19 10:10:00 WARN  Slow query detected: 2500ms
2025-03-19 10:15:00 ERROR Out of memory: heap allocation failed
2025-03-19 10:15:01 ERROR Process crashed with exit code 137
2025-03-19 10:15:05 INFO  Process restarted by systemd
EOF
```

```bash
# Find all errors
grep "ERROR" /tmp/app.log

EXPECTED OUTPUT:
  2025-03-19 10:02:30 ERROR Connection refused to redis://localhost:6379
  2025-03-19 10:02:31 ERROR Retry attempt 1 failed
  2025-03-19 10:02:36 ERROR Retry attempt 2 failed
  2025-03-19 10:15:00 ERROR Out of memory: heap allocation failed
  2025-03-19 10:15:01 ERROR Process crashed with exit code 137
```

```bash
# Count errors
grep -c "ERROR" /tmp/app.log

EXPECTED OUTPUT:
  5
```

```bash
# Case-insensitive search for "warn" or "WARN"
grep -i "warn" /tmp/app.log

EXPECTED OUTPUT:
  2025-03-19 10:01:15 WARN  High memory usage: 85%
  2025-03-19 10:10:00 WARN  Slow query detected: 2500ms
```

```bash
# Show line numbers
grep -n "ERROR" /tmp/app.log

EXPECTED OUTPUT:
  4:2025-03-19 10:02:30 ERROR Connection refused to redis://localhost:6379
  5:2025-03-19 10:02:31 ERROR Retry attempt 1 failed
  6:2025-03-19 10:02:36 ERROR Retry attempt 2 failed
  10:2025-03-19 10:15:00 ERROR Out of memory: heap allocation failed
  11:2025-03-19 10:15:01 ERROR Process crashed with exit code 137
```

```bash
# Show context: 1 line before and after each error
grep -C 1 "Out of memory" /tmp/app.log

EXPECTED OUTPUT:
  2025-03-19 10:10:00 WARN  Slow query detected: 2500ms
  2025-03-19 10:15:00 ERROR Out of memory: heap allocation failed
  2025-03-19 10:15:01 ERROR Process crashed with exit code 137
```

```bash
# Show everything EXCEPT INFO lines
grep -v "INFO" /tmp/app.log

EXPECTED OUTPUT:
  2025-03-19 10:01:15 WARN  High memory usage: 85%
  2025-03-19 10:02:30 ERROR Connection refused to redis://localhost:6379
  2025-03-19 10:02:31 ERROR Retry attempt 1 failed
  2025-03-19 10:02:36 ERROR Retry attempt 2 failed
  2025-03-19 10:10:00 WARN  Slow query detected: 2500ms
  2025-03-19 10:15:00 ERROR Out of memory: heap allocation failed
  2025-03-19 10:15:01 ERROR Process crashed with exit code 137
```

```bash
# Regex: find lines with retry attempt 1 OR 2
grep -E "Retry attempt [12]" /tmp/app.log

EXPECTED OUTPUT:
  2025-03-19 10:02:31 ERROR Retry attempt 1 failed
  2025-03-19 10:02:36 ERROR Retry attempt 2 failed
```

```bash
# Recursive search in a directory
grep -rn "TODO" /path/to/project/

EXPECTED OUTPUT:
  /path/to/project/app.js:45:  // TODO: Add error handling
  /path/to/project/routes/api.js:12:  // TODO: Validate input
  /path/to/project/config.js:8:  // TODO: Move to environment variable
```

---

## Section 2: sed — Stream Editor

`sed` reads input line by line, applies transformations, and outputs the result. It's your **find-and-replace** power tool.

### Basic Usage

```bash
SYNTAX:
  sed [options] 'command' <file>
  <command> | sed [options] 'command'

COMMON COMMANDS:
  s/old/new/       Substitute first occurrence on each line
  s/old/new/g      Substitute ALL occurrences on each line (global)
  s/old/new/gi     Global + case-insensitive
  Nd               Delete line N
  /pattern/d       Delete lines matching pattern
  Np               Print line N (use with -n)
  /pattern/p       Print lines matching pattern (use with -n)

FLAGS:
  -i               Edit file in-place (DANGEROUS — no undo!)
  -i.bak           Edit in-place, but save backup as file.bak
  -n               Suppress default output (only print explicit 'p' commands)
  -E               Extended regex (like grep -E)
```

### Examples

```bash
# Create sample config file
cat > /tmp/config.txt << 'EOF'
DB_HOST=localhost
DB_PORT=27017
DB_NAME=myapp_dev
API_URL=http://localhost:3000
DEBUG=true
LOG_LEVEL=verbose
EOF
```

```bash
# Replace localhost with production server
sed 's/localhost/prod-server.example.com/' /tmp/config.txt

EXPECTED OUTPUT:
  DB_HOST=prod-server.example.com
  DB_PORT=27017
  DB_NAME=myapp_dev
  API_URL=http://prod-server.example.com:3000
  DEBUG=true
  LOG_LEVEL=verbose
```

```bash
# Replace dev with prod in database name
sed 's/myapp_dev/myapp_prod/' /tmp/config.txt

EXPECTED OUTPUT:
  DB_HOST=localhost
  DB_PORT=27017
  DB_NAME=myapp_prod
  API_URL=http://localhost:3000
  DEBUG=true
  LOG_LEVEL=verbose
```

```bash
# Multiple replacements using -e
sed -e 's/localhost/prod-server/' -e 's/DEBUG=true/DEBUG=false/' -e 's/verbose/error/' /tmp/config.txt

EXPECTED OUTPUT:
  DB_HOST=prod-server
  DB_PORT=27017
  DB_NAME=myapp_dev
  API_URL=http://prod-server:3000
  DEBUG=false
  LOG_LEVEL=error
```

```bash
# Delete lines containing DEBUG
sed '/DEBUG/d' /tmp/config.txt

EXPECTED OUTPUT:
  DB_HOST=localhost
  DB_PORT=27017
  DB_NAME=myapp_dev
  API_URL=http://localhost:3000
  LOG_LEVEL=verbose
```

```bash
# Delete line 3
sed '3d' /tmp/config.txt

EXPECTED OUTPUT:
  DB_HOST=localhost
  DB_PORT=27017
  API_URL=http://localhost:3000
  DEBUG=true
  LOG_LEVEL=verbose
```

```bash
# Print only lines containing DB_ (use -n to suppress other output)
sed -n '/DB_/p' /tmp/config.txt

EXPECTED OUTPUT:
  DB_HOST=localhost
  DB_PORT=27017
  DB_NAME=myapp_dev
```

```bash
# Add a comment at the beginning of the file
sed '1i # Production Configuration File' /tmp/config.txt

EXPECTED OUTPUT:
  # Production Configuration File
  DB_HOST=localhost
  DB_PORT=27017
  DB_NAME=myapp_dev
  API_URL=http://localhost:3000
  DEBUG=true
  LOG_LEVEL=verbose
```

```bash
# In-place edit with backup
sed -i.bak 's/DEBUG=true/DEBUG=false/' /tmp/config.txt
# Now config.txt is modified, config.txt.bak has the original
```

---

## Section 3: awk — Pattern Scanning and Processing

`awk` is a **programming language** for text processing. It excels at working with **columnar data** — log files, CSVs, command output.

### How awk Thinks

```
For each line in input:
    Split line into fields ($1, $2, $3, ...)
    If pattern matches → execute action
```

### Basic Usage

```bash
SYNTAX:
  awk 'pattern { action }' <file>
  awk -F'delimiter' 'pattern { action }' <file>
  <command> | awk 'pattern { action }'

SPECIAL VARIABLES:
  $0          The entire line
  $1, $2, ... Individual fields (space-separated by default)
  NR          Current line number (Number of Records)
  NF          Number of fields in current line
  FS          Field separator (default: whitespace)
  OFS         Output field separator

FLAGS:
  -F'<delim>'   Set field separator (e.g., -F',' for CSV, -F':' for /etc/passwd)
```

### Examples

```bash
# Print just the timestamp and log level from our log file
awk '{ print $1, $2, $3 }' /tmp/app.log

EXPECTED OUTPUT:
  2025-03-19 10:00:01 INFO
  2025-03-19 10:00:02 INFO
  2025-03-19 10:01:15 WARN
  2025-03-19 10:02:30 ERROR
  2025-03-19 10:02:31 ERROR
  2025-03-19 10:02:36 ERROR
  2025-03-19 10:02:41 INFO
  2025-03-19 10:05:00 INFO
  2025-03-19 10:10:00 WARN
  2025-03-19 10:15:00 ERROR
  2025-03-19 10:15:01 ERROR
  2025-03-19 10:15:05 INFO
```

```bash
# Print only ERROR lines (pattern matching)
awk '/ERROR/ { print $0 }' /tmp/app.log

EXPECTED OUTPUT:
  2025-03-19 10:02:30 ERROR Connection refused to redis://localhost:6379
  2025-03-19 10:02:31 ERROR Retry attempt 1 failed
  2025-03-19 10:02:36 ERROR Retry attempt 2 failed
  2025-03-19 10:15:00 ERROR Out of memory: heap allocation failed
  2025-03-19 10:15:01 ERROR Process crashed with exit code 137
```

```bash
# Count errors, warnings, and info messages
awk '{ count[$3]++ } END { for (level in count) print level, count[level] }' /tmp/app.log

EXPECTED OUTPUT:
  INFO 6
  WARN 2
  ERROR 5
  (Note: the order may vary)
```

```bash
# Process /etc/passwd — extract usernames and shells
awk -F':' '{ print $1, $7 }' /etc/passwd | head -5

EXPECTED OUTPUT:
  root /bin/bash
  daemon /usr/sbin/nologin
  bin /usr/sbin/nologin
  sys /usr/sbin/nologin
  sync /bin/sync
```

```bash
# Process CSV data
cat > /tmp/sales.csv << 'EOF'
Name,Region,Sales,Quarter
Amit,North,45000,Q1
Priya,South,62000,Q1
Rahul,East,38000,Q1
Sita,West,71000,Q1
Amit,North,52000,Q2
Priya,South,58000,Q2
EOF

# Print name and sales columns
awk -F',' 'NR > 1 { print $1, $3 }' /tmp/sales.csv

EXPECTED OUTPUT:
  Amit 45000
  Priya 62000
  Rahul 38000
  Sita 71000
  Amit 52000
  Priya 58000
```

```bash
# Calculate total sales
awk -F',' 'NR > 1 { total += $3 } END { print "Total Sales:", total }' /tmp/sales.csv

EXPECTED OUTPUT:
  Total Sales: 326000
```

```bash
# Sales by region
awk -F',' 'NR > 1 { region[$2] += $3 } END { for (r in region) print r, region[r] }' /tmp/sales.csv

EXPECTED OUTPUT:
  North 97000
  South 120000
  East 38000
  West 71000
```

```bash
# Print lines where sales > 50000
awk -F',' 'NR > 1 && $3 > 50000 { print $1, $2, "$"$3 }' /tmp/sales.csv

EXPECTED OUTPUT:
  Priya South $62000
  Sita West $71000
  Amit North $52000
  Priya South $58000
```

```bash
# Add line numbers and format output
awk -F',' 'NR > 1 { printf "%d. %-10s %-8s Rs.%s\n", NR-1, $1, $2, $3 }' /tmp/sales.csv

EXPECTED OUTPUT:
  1. Amit       North    Rs.45000
  2. Priya      South    Rs.62000
  3. Rahul      East     Rs.38000
  4. Sita       West     Rs.71000
  5. Amit       North    Rs.52000
  6. Priya      South    Rs.58000
```

---

## Section 4: cut — Extract Columns

`cut` is simpler than `awk` — it just extracts columns by character position or delimiter.

```bash
SYNTAX:
  cut [options] <file>
  <command> | cut [options]

FLAGS:
  -d '<delim>'   Set delimiter (default: TAB)
  -f <N>         Extract field(s) N (e.g., -f1, -f1,3, -f1-3)
  -c <N>         Extract character position(s)
  --complement   Extract everything EXCEPT specified fields
```

### Examples

```bash
# Extract first field from CSV
cut -d',' -f1 /tmp/sales.csv

EXPECTED OUTPUT:
  Name
  Amit
  Priya
  Rahul
  Sita
  Amit
  Priya
```

```bash
# Extract name and sales (fields 1 and 3)
cut -d',' -f1,3 /tmp/sales.csv

EXPECTED OUTPUT:
  Name,Sales
  Amit,45000
  Priya,62000
  Rahul,38000
  Sita,71000
  Amit,52000
  Priya,58000
```

```bash
# Extract usernames from /etc/passwd
cut -d':' -f1 /etc/passwd | head -5

EXPECTED OUTPUT:
  root
  daemon
  bin
  sys
  sync
```

```bash
# Extract characters 1-10 from each line (the date)
cut -c1-10 /tmp/app.log

EXPECTED OUTPUT:
  2025-03-19
  2025-03-19
  2025-03-19
  ...
```

---

## Section 5: sort — Sort Lines

```bash
SYNTAX:
  sort [options] <file>
  <command> | sort [options]

FLAGS:
  -n          Numeric sort (instead of alphabetical)
  -r          Reverse order
  -k <N>      Sort by field/column N
  -t '<delim>' Set field delimiter
  -u          Unique (remove duplicate lines while sorting)
  -h          Human-readable numbers (1K, 2M, 3G)
  -f          Case-insensitive sort
```

### Examples

```bash
# Sort the log file by log level (field 3)
sort -k3 /tmp/app.log

EXPECTED OUTPUT:
  2025-03-19 10:02:30 ERROR Connection refused to redis://localhost:6379
  2025-03-19 10:02:31 ERROR Retry attempt 1 failed
  2025-03-19 10:02:36 ERROR Retry attempt 2 failed
  2025-03-19 10:15:00 ERROR Out of memory: heap allocation failed
  2025-03-19 10:15:01 ERROR Process crashed with exit code 137
  2025-03-19 10:00:01 INFO  Server started on port 3000
  2025-03-19 10:00:02 INFO  Database connected to mongodb://localhost:27017
  2025-03-19 10:02:41 INFO  Redis reconnected successfully
  2025-03-19 10:05:00 INFO  Health check passed
  2025-03-19 10:15:05 INFO  Process restarted by systemd
  2025-03-19 10:01:15 WARN  High memory usage: 85%
  2025-03-19 10:10:00 WARN  Slow query detected: 2500ms
```

```bash
# Sort CSV by sales (numeric, field 3) descending
sort -t',' -k3 -nr /tmp/sales.csv | head -5

EXPECTED OUTPUT:
  Sita,West,71000,Q1
  Priya,South,62000,Q1
  Priya,South,58000,Q2
  Amit,North,52000,Q2
  Amit,North,45000,Q1
```

```bash
# Sort du output by size (human-readable)
du -sh /var/log/* 2>/dev/null | sort -rh | head -5

EXPECTED OUTPUT:
  234M    /var/log/journal
  45M     /var/log/syslog
  12M     /var/log/auth.log
  8.5M    /var/log/kern.log
  2.1M    /var/log/dpkg.log
```

---

## Section 6: uniq — Remove/Count Duplicate Lines

**Important:** `uniq` only removes **adjacent** duplicates. Always `sort` first!

```bash
SYNTAX:
  uniq [options] <file>
  <command> | sort | uniq [options]

FLAGS:
  -c          Count occurrences
  -d          Show ONLY duplicate lines
  -u          Show ONLY unique lines (appear exactly once)
  -i          Case-insensitive comparison
```

### Examples

```bash
# Count log levels
awk '{ print $3 }' /tmp/app.log | sort | uniq -c | sort -rn

EXPECTED OUTPUT:
       6 INFO
       5 ERROR
       2 WARN
```

```bash
# Find IPs that appear most in an access log
awk '{ print $1 }' /var/log/nginx/access.log | sort | uniq -c | sort -rn | head -10

EXPECTED OUTPUT (example):
    1523 192.168.1.100
     892 10.0.0.45
     456 203.0.113.50
     234 198.51.100.23
     ...
```

---

## Section 7: wc — Word Count

```bash
SYNTAX:
  wc [options] <file>
  <command> | wc [options]

FLAGS:
  -l          Count lines only
  -w          Count words only
  -c          Count bytes only
  -m          Count characters only
  (no flags)  Show lines, words, bytes
```

### Examples

```bash
# Count lines in log file
wc -l /tmp/app.log

EXPECTED OUTPUT:
  12 /tmp/app.log
```

```bash
# How many error lines?
grep "ERROR" /tmp/app.log | wc -l

EXPECTED OUTPUT:
  5
```

```bash
# Count all files in a directory
ls /etc | wc -l

EXPECTED OUTPUT:
  234
```

---

## Section 8: head and tail — View File Portions

```bash
SYNTAX:
  head [options] <file>
  tail [options] <file>

FLAGS (head):
  -n <N>      Show first N lines (default: 10)
  -c <N>      Show first N bytes

FLAGS (tail):
  -n <N>      Show last N lines (default: 10)
  -c <N>      Show last N bytes
  -f          Follow — watch for new lines in real time (Ctrl+C to stop)
  -F          Follow + retry if file is recreated (better for log rotation)
```

### Examples

```bash
# First 3 lines
head -n 3 /tmp/app.log

EXPECTED OUTPUT:
  2025-03-19 10:00:01 INFO  Server started on port 3000
  2025-03-19 10:00:02 INFO  Database connected to mongodb://localhost:27017
  2025-03-19 10:01:15 WARN  High memory usage: 85%
```

```bash
# Last 3 lines
tail -n 3 /tmp/app.log

EXPECTED OUTPUT:
  2025-03-19 10:15:00 ERROR Out of memory: heap allocation failed
  2025-03-19 10:15:01 ERROR Process crashed with exit code 137
  2025-03-19 10:15:05 INFO  Process restarted by systemd
```

```bash
# Follow a log file in real time
tail -f /var/log/syslog
# (Press Ctrl+C to stop)
```

```bash
# Lines 5-8 of a file (combine head and tail)
head -n 8 /tmp/app.log | tail -n 4

EXPECTED OUTPUT:
  2025-03-19 10:02:31 ERROR Retry attempt 1 failed
  2025-03-19 10:02:36 ERROR Retry attempt 2 failed
  2025-03-19 10:02:41 INFO  Redis reconnected successfully
  2025-03-19 10:05:00 INFO  Health check passed
```

---

## Section 9: tr — Translate Characters

```bash
SYNTAX:
  <command> | tr [options] 'set1' 'set2'

FLAGS:
  -d          Delete characters in set1
  -s          Squeeze repeated characters
  -c          Complement (use characters NOT in set1)

COMMON USES:
  tr 'a-z' 'A-Z'      Convert lowercase to uppercase
  tr 'A-Z' 'a-z'      Convert uppercase to lowercase
  tr -d '\r'           Remove Windows carriage returns
  tr -s ' '           Squeeze multiple spaces into one
  tr ':' '\n'          Replace colons with newlines
```

### Examples

```bash
# Convert to uppercase
echo "hello world" | tr 'a-z' 'A-Z'

EXPECTED OUTPUT:
  HELLO WORLD
```

```bash
# Delete all digits
echo "Order #12345 placed on 2025-03-19" | tr -d '0-9'

EXPECTED OUTPUT:
  Order # placed on --
```

```bash
# Replace colons with newlines (useful for PATH)
echo $PATH | tr ':' '\n'

EXPECTED OUTPUT:
  /usr/local/sbin
  /usr/local/bin
  /usr/sbin
  /usr/bin
  /sbin
  /bin
```

```bash
# Squeeze multiple spaces into one
echo "too    many     spaces" | tr -s ' '

EXPECTED OUTPUT:
  too many spaces
```

---

## Section 10: diff — Compare Files

```bash
SYNTAX:
  diff [options] <file1> <file2>

FLAGS:
  -u          Unified format (most readable, used in patches/git)
  -y          Side-by-side comparison
  -q          Just say whether files differ (no details)
  -r          Recursive (compare directories)
  --color     Colorized output

OUTPUT SYMBOLS:
  <           Line only in file1
  >           Line only in file2
  ---         Separator between file sections
  (unified format):
  -           Line removed from file1
  +           Line added in file2
```

### Examples

```bash
# Create two config files
cat > /tmp/config-dev.txt << 'EOF'
DB_HOST=localhost
DB_PORT=27017
DB_NAME=myapp_dev
DEBUG=true
LOG_LEVEL=verbose
EOF

cat > /tmp/config-prod.txt << 'EOF'
DB_HOST=prod-db.example.com
DB_PORT=27017
DB_NAME=myapp_prod
DEBUG=false
LOG_LEVEL=error
EOF

# Compare them
diff -u /tmp/config-dev.txt /tmp/config-prod.txt

EXPECTED OUTPUT:
  --- /tmp/config-dev.txt  2025-03-19 11:00:00.000000000 +0530
  +++ /tmp/config-prod.txt 2025-03-19 11:00:00.000000000 +0530
  @@ -1,5 +1,5 @@
  -DB_HOST=localhost
  +DB_HOST=prod-db.example.com
   DB_PORT=27017
  -DB_NAME=myapp_dev
  -DEBUG=true
  -LOG_LEVEL=verbose
  +DB_NAME=myapp_prod
  +DEBUG=false
  +LOG_LEVEL=error
```

```bash
# Side-by-side comparison
diff -y /tmp/config-dev.txt /tmp/config-prod.txt

EXPECTED OUTPUT:
  DB_HOST=localhost                  | DB_HOST=prod-db.example.com
  DB_PORT=27017                       DB_PORT=27017
  DB_NAME=myapp_dev                 | DB_NAME=myapp_prod
  DEBUG=true                        | DEBUG=false
  LOG_LEVEL=verbose                 | LOG_LEVEL=error
```

---

## Section 11: Putting It All Together — Real-World Combos

### Combo 1: Top 10 Error Messages

```bash
grep "ERROR" /tmp/app.log | awk '{$1=$2=$3=""; print $0}' | sort | uniq -c | sort -rn | head -10

EXPECTED OUTPUT:
       2  Retry attempt * failed
       1  Out of memory: heap allocation failed
       1  Process crashed with exit code 137
       1  Connection refused to redis://localhost:6379
```

### Combo 2: Disk Usage Report (Sorted)

```bash
du -sh /var/log/* 2>/dev/null | sort -rh | head -10
```

### Combo 3: Extract and Summarize CSV Data

```bash
# Average sales per region
awk -F',' 'NR > 1 { sum[$2]+=$3; count[$2]++ } END { for (r in sum) printf "%-10s Avg: Rs.%.0f\n", r, sum[r]/count[r] }' /tmp/sales.csv

EXPECTED OUTPUT:
  North      Avg: Rs.48500
  South      Avg: Rs.60000
  East       Avg: Rs.38000
  West       Avg: Rs.71000
```

### Combo 4: Find Largest Files

```bash
find /var -type f -exec du -h {} + 2>/dev/null | sort -rh | head -10
```

### Combo 5: Unique IP Addresses from Access Log

```bash
awk '{ print $1 }' /var/log/nginx/access.log | sort -u | wc -l
```

---

## Key Takeaways

1. **`grep` is your search engine** — learn its flags (`-i`, `-v`, `-n`, `-r`, `-C`) and you'll find anything in any file instantly.
2. **`sed` is find-and-replace on steroids** — use `s/old/new/g` for substitution, `/pattern/d` for deletion, and always use `-i.bak` (not bare `-i`) for safety.
3. **`awk` is a full programming language** — master `$1`, `$2` (fields), `-F` (delimiter), `NR` (line number), and `END` blocks for summaries.
4. **`cut` is awk's simpler sibling** — when you just need to extract a column by delimiter, `cut -d',' -f2` is faster to type than awk.
5. **Always `sort` before `uniq`** — `uniq` only removes adjacent duplicates; this is the most common beginner mistake.
6. **`sort | uniq -c | sort -rn`** is the "frequency analysis" pattern — memorize it; you'll use it weekly.
7. **`tail -f` is your real-time log viewer** — use it when debugging live issues; add `| grep ERROR` to filter on the fly.
8. **`tr` handles character-level transformations** — case conversion, delimiter changes, and removing unwanted characters.
9. **`diff -u` is the standard comparison format** — it's what `git diff` uses; learning to read unified diffs is essential.
10. **Chain these tools with pipes (`|`)** — each tool does one thing well; the real power comes from combining them (covered in detail in File 13).
