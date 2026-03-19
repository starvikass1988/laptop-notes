# File 13: Pipes and Redirection

**Topic:** |, >, >>, 2>, 2>&1, tee, /dev/null, here-documents — controlling the flow of data between commands

**WHY THIS MATTERS:** Pipes and redirection are what make Linux commands composable. Instead of building one giant program, you chain small tools together. This is the Unix philosophy in action, and it's the foundation of shell scripting, log analysis, CI/CD pipelines, and automation.

---

## Story: The Mumbai Dabbawalas

In Mumbai, over 200,000 office workers get their home-cooked lunch delivered to their desks every day by a network of 5,000 dabbawalas (lunchbox carriers). This system, studied by Harvard Business School, has a delivery accuracy of 99.9999% — one error per six million deliveries.

Here's how it works: A housewife in Andheri cooks lunch and places it in a dabba (lunchbox). A dabbawala picks it up from her door. He takes it to the local train station where it's sorted by destination. It rides the train to Churchgate station. Another dabbawala sorts it by building and floor. A final dabbawala delivers it to the exact desk. After lunch, the empty dabba flows back through the same chain in reverse.

**This is exactly how Linux pipes work.** Each dabbawala is a command. The dabba (data) flows from one to the next through a standardized interface. No dabbawala needs to know the full journey — he just takes input from the previous person and passes output to the next. The pipe (`|`) is the handoff point between dabbawalas. Redirection (`>`, `>>`) is like the final delivery — putting the dabba (output) at a specific destination (a file). And `/dev/null`? That's the dustbin — when you want the dabba to disappear.

---

## How Data Flows in Linux

```mermaid
graph LR
    subgraph "Every Command Has 3 Channels"
        STDIN["stdin (0)<br/>Standard Input<br/>Keyboard by default"]
        CMD["Command<br/>Process"]
        STDOUT["stdout (1)<br/>Standard Output<br/>Screen by default"]
        STDERR["stderr (2)<br/>Standard Error<br/>Screen by default"]
    end

    STDIN --> CMD
    CMD --> STDOUT
    CMD --> STDERR

    style STDIN fill:#bbf,stroke:#333
    style CMD fill:#fbb,stroke:#333
    style STDOUT fill:#bfb,stroke:#333
    style STDERR fill:#fdb,stroke:#333
```

```mermaid
graph LR
    A["cmd1<br/>(generate)"] -->|"pipe |"| B["cmd2<br/>(filter)"]
    B -->|"pipe |"| C["cmd3<br/>(transform)"]
    C -->|"pipe |"| D["cmd4<br/>(summarize)"]
    D -->|"> file"| E["output.txt"]

    style A fill:#f9f,stroke:#333
    style B fill:#bbf,stroke:#333
    style C fill:#bfb,stroke:#333
    style D fill:#fdb,stroke:#333
    style E fill:#ddd,stroke:#333
```

---

## Section 1: Standard Streams — The Three Channels

Every Linux command has three I/O channels:

| Stream | Number | Default | Purpose |
|--------|--------|---------|---------|
| stdin  | 0      | Keyboard | Input data |
| stdout | 1      | Screen   | Normal output |
| stderr | 2      | Screen   | Error messages |

```bash
# This command uses all three:
grep "ERROR" /var/log/syslog /nonexistent/file

# stdout (to screen): matching lines from /var/log/syslog
# stderr (to screen): "grep: /nonexistent/file: No such file or directory"
# stdin: not used here (reading from files instead)
```

---

## Section 2: Output Redirection — > and >>

### Redirect stdout to a File

```bash
SYNTAX:
  command > file          # Write stdout to file (OVERWRITES existing content!)
  command >> file         # Append stdout to file (adds to end)

EXAMPLE:
  # Create a new file with command output
  echo "Hello World" > /tmp/greeting.txt

  cat /tmp/greeting.txt
  EXPECTED OUTPUT:
    Hello World

  # OVERWRITE — previous content is GONE
  echo "Goodbye World" > /tmp/greeting.txt

  cat /tmp/greeting.txt
  EXPECTED OUTPUT:
    Goodbye World

  # APPEND — adds to the end
  echo "Hello Again" >> /tmp/greeting.txt

  cat /tmp/greeting.txt
  EXPECTED OUTPUT:
    Goodbye World
    Hello Again
```

### Real-World Examples

```bash
# Save all error logs to a file
grep "ERROR" /var/log/syslog > /tmp/errors.txt

# Save disk usage report
df -h > /tmp/disk-report.txt

# Build a report incrementally
echo "=== Disk Report ===" > /tmp/daily-report.txt
echo "Generated: $(date)" >> /tmp/daily-report.txt
echo "" >> /tmp/daily-report.txt
df -h >> /tmp/daily-report.txt
echo "" >> /tmp/daily-report.txt
echo "=== Memory Report ===" >> /tmp/daily-report.txt
free -h >> /tmp/daily-report.txt

cat /tmp/daily-report.txt
EXPECTED OUTPUT:
  === Disk Report ===
  Generated: Wed Mar 19 11:30:00 IST 2025

  Filesystem      Size  Used Avail Use% Mounted on
  /dev/sda1        50G   12G   35G  26% /
  ...

  === Memory Report ===
                total        used        free      shared  buff/cache   available
  Mem:          7.8Gi       3.2Gi       2.1Gi       234Mi       2.4Gi       4.0Gi
  Swap:         2.0Gi          0B       2.0Gi
```

---

## Section 3: Error Redirection — 2> and 2>&1

### Redirect stderr Only

```bash
SYNTAX:
  command 2> file          # Redirect stderr to file
  command 2>> file         # Append stderr to file
  command 2> /dev/null     # Discard errors silently

EXAMPLE:
  # This command produces both stdout and stderr
  ls /home /nonexistent 2> /tmp/errors.txt

  # Screen shows only stdout:
  EXPECTED OUTPUT (screen):
    /home:
    ubuntu  devops

  # Errors went to the file:
  cat /tmp/errors.txt
  EXPECTED OUTPUT:
    ls: cannot access '/nonexistent': No such file or directory
```

### Redirect Both stdout and stderr

```bash
SYNTAX:
  command > file 2>&1      # Both stdout and stderr to same file
  command &> file           # Shorthand for above (Bash 4+)
  command >> file 2>&1      # Append both to file

EXAMPLE:
  # Save everything (output + errors) to one file
  ls /home /nonexistent > /tmp/all-output.txt 2>&1

  cat /tmp/all-output.txt
  EXPECTED OUTPUT:
    ls: cannot access '/nonexistent': No such file or directory
    /home:
    ubuntu  devops
```

### Understanding 2>&1

```
2>&1 means: "Send file descriptor 2 (stderr) to the same place as
             file descriptor 1 (stdout)"

ORDER MATTERS:
  command > file 2>&1     ← CORRECT: stdout goes to file, then stderr follows
  command 2>&1 > file     ← WRONG: stderr goes to screen (where stdout WAS),
                                    then stdout goes to file
```

### Separate stdout and stderr

```bash
SYNTAX:
  command > stdout.txt 2> stderr.txt

EXAMPLE:
  find / -name "*.conf" > /tmp/found.txt 2> /tmp/find-errors.txt

  # found.txt has all matched files
  # find-errors.txt has all "Permission denied" messages
```

---

## Section 4: The Pipe — |

The pipe connects stdout of one command to stdin of the next.

```bash
SYNTAX:
  command1 | command2 | command3

HOW IT WORKS:
  command1 stdout → becomes → command2 stdin
  command2 stdout → becomes → command3 stdin
```

### Examples

```bash
# Count how many processes are running
ps aux | wc -l

EXPECTED OUTPUT:
  235

# Find the top 5 memory-consuming processes
ps aux | sort -k4 -rn | head -5

EXPECTED OUTPUT:
  mongodb  1234  2.3  8.5 987654 345678 ?  Sl   Mar14  45:23 /usr/bin/mongod
  mysql    5678  1.1  4.2 567890 171234 ?  Sl   Mar14  23:45 /usr/sbin/mysqld
  www-data 9012  0.5  2.1 456789  87654 ?  S    10:30   1:23 nginx: worker
  root     3456  0.3  1.8 345678  73456 ?  Ss   Mar14  12:34 /usr/sbin/apache2
  devops   7890  0.1  1.2 234567  48765 ?  S    11:00   0:15 node app.js
```

```bash
# Find all unique shells used on the system
cut -d: -f7 /etc/passwd | sort | uniq -c | sort -rn

EXPECTED OUTPUT:
      18 /usr/sbin/nologin
       5 /bin/false
       3 /bin/bash
       1 /bin/sync
       1 /usr/bin/zsh
```

```bash
# Real-time log filtering
tail -f /var/log/syslog | grep --line-buffered "ERROR"
# (Shows only ERROR lines as they appear in real time)
```

```bash
# Multi-stage pipeline: analyze web server logs
cat /var/log/nginx/access.log \
  | awk '{ print $1 }' \
  | sort \
  | uniq -c \
  | sort -rn \
  | head -10

# Translation:
# 1. Read the log file
# 2. Extract the first field (IP address)
# 3. Sort alphabetically (required for uniq)
# 4. Count unique occurrences
# 5. Sort by count (highest first)
# 6. Show top 10
```

### Important: Pipes Only Carry stdout

```bash
# stderr does NOT go through the pipe!
ls /home /nonexistent | wc -l

EXPECTED OUTPUT:
  ls: cannot access '/nonexistent': No such file or directory    ← stderr (to screen)
  2                                                                ← stdout piped to wc

# To pipe both stdout AND stderr:
ls /home /nonexistent 2>&1 | wc -l

EXPECTED OUTPUT:
  3    ← counts both the error message AND the directory listing
```

---

## Section 5: tee — Split the Stream

`tee` reads from stdin, writes to stdout AND to a file. Named after a T-shaped pipe fitting that splits water flow.

```bash
SYNTAX:
  command | tee <file>           # Write to file AND show on screen
  command | tee -a <file>        # Append to file AND show on screen
  command | tee file1 file2      # Write to multiple files

FLAGS:
  -a          Append instead of overwrite
```

### Examples

```bash
# Save output AND see it on screen
df -h | tee /tmp/disk-report.txt

EXPECTED OUTPUT (on screen AND in file):
  Filesystem      Size  Used Avail Use% Mounted on
  /dev/sda1        50G   12G   35G  26% /
  tmpfs           3.9G     0  3.9G   0% /dev/shm
  ...

# Use tee in the middle of a pipeline
ps aux | tee /tmp/all-processes.txt | grep nginx | tee /tmp/nginx-processes.txt | wc -l

EXPECTED OUTPUT:
  3
# /tmp/all-processes.txt has ALL processes
# /tmp/nginx-processes.txt has only nginx processes
# Screen shows the count
```

```bash
# Write to a protected file with tee (common trick)
echo "new config line" | sudo tee -a /etc/myapp.conf

# Why not: sudo echo "..." >> /etc/myapp.conf ?
# Because >> is handled by YOUR shell (not sudo), so it fails with permission denied.
# tee runs with sudo, so it CAN write to the protected file.
```

---

## Section 6: /dev/null — The Black Hole

`/dev/null` is a special file that discards everything written to it. Reading from it gives immediate EOF.

```bash
SYNTAX:
  command > /dev/null              # Discard stdout
  command 2> /dev/null             # Discard stderr
  command > /dev/null 2>&1         # Discard everything
  command &> /dev/null             # Shorthand for above

USE CASES:
  # Suppress errors you don't care about
  find / -name "*.log" 2> /dev/null

  # Check if a command succeeds without seeing output
  if ping -c 1 google.com > /dev/null 2>&1; then
      echo "Internet is working"
  else
      echo "No internet connection"
  fi

  # Run a cron job silently
  # In crontab:
  0 * * * * /usr/local/bin/cleanup.sh > /dev/null 2>&1
```

### Reading from /dev/null

```bash
# /dev/null as input gives empty input (EOF)
cat /dev/null
# (no output — empty file)

# Truncate a file (empty it without deleting)
cat /dev/null > /var/log/myapp.log
# or simpler:
> /var/log/myapp.log
```

---

## Section 7: Here Documents and Here Strings

### Here Documents (<<)

A here-document lets you provide multi-line input directly in a script.

```bash
SYNTAX:
  command << 'DELIMITER'
  line 1
  line 2
  line 3
  DELIMITER

  # With quotes around delimiter: NO variable expansion
  # Without quotes: variables ARE expanded

EXAMPLE (no expansion):
  cat << 'EOF'
  Hello $USER
  Today is $(date)
  EOF

  EXPECTED OUTPUT:
    Hello $USER
    Today is $(date)

EXAMPLE (with expansion):
  cat << EOF
  Hello $USER
  Today is $(date)
  EOF

  EXPECTED OUTPUT:
    Hello devops
    Today is Wed Mar 19 11:45:00 IST 2025
```

### Practical Uses of Here Documents

```bash
# Create a file with a here-document
cat > /tmp/nginx-site.conf << 'EOF'
server {
    listen 80;
    server_name myapp.example.com;

    location / {
        proxy_pass http://localhost:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
EOF

# Write to a protected file
sudo tee /etc/nginx/sites-available/myapp.conf > /dev/null << 'EOF'
server {
    listen 80;
    server_name myapp.example.com;
    root /var/www/myapp;
    index index.html;
}
EOF

# Send a multi-line email or message
mail -s "Server Report" admin@example.com << EOF
Hi Admin,

The server health check completed at $(date).
Disk usage: $(df -h / | tail -1 | awk '{print $5}')
Memory free: $(free -h | awk '/Mem:/ {print $4}')

Regards,
Monitoring Script
EOF
```

### Here Strings (<<<)

A here-string passes a single string as stdin to a command.

```bash
SYNTAX:
  command <<< "string"

EXAMPLE:
  # Instead of: echo "hello world" | wc -w
  wc -w <<< "hello world"

  EXPECTED OUTPUT:
    2

  # Check if a string contains a pattern
  grep "error" <<< "This is an error message"

  EXPECTED OUTPUT:
    This is an error message

  # Feed a string to bc for math
  bc <<< "scale=2; 100/3"

  EXPECTED OUTPUT:
    33.33
```

---

## Section 8: Input Redirection — <

```bash
SYNTAX:
  command < file          # Use file as stdin

EXAMPLE:
  # Instead of: cat file | wc -l
  wc -l < /tmp/app.log

  EXPECTED OUTPUT:
    12

  # Sort a file's contents
  sort < /etc/passwd > /tmp/sorted-passwd.txt

  # Send file contents as email body
  mail -s "Log File" admin@example.com < /var/log/myapp.log
```

---

## Section 9: Advanced Pipe Patterns

### Process Substitution — <() and >()

```bash
SYNTAX:
  command <(command1) <(command2)

# Process substitution creates a temporary "file" from command output
# Useful when a command needs FILE arguments, not stdin

EXAMPLE:
  # Compare the output of two commands (diff needs files, not stdin)
  diff <(ls /etc) <(ls /usr/etc 2>/dev/null)

  # Compare sorted vs original
  diff <(sort /etc/passwd) /etc/passwd
```

### xargs — Convert stdin to Arguments

```bash
SYNTAX:
  command | xargs [options] command2

FLAGS:
  -I {}       Placeholder for each input item
  -n <N>      Use N arguments per command execution
  -P <N>      Run N processes in parallel
  -0          Handle null-separated input (for filenames with spaces)

EXAMPLES:
  # Delete all .tmp files found by find
  find /tmp -name "*.tmp" | xargs rm -f

  # Safer version for filenames with spaces
  find /tmp -name "*.tmp" -print0 | xargs -0 rm -f

  # Run a command for each line of input
  cat urls.txt | xargs -I {} curl -s {}

  # Parallel execution (4 at a time)
  cat servers.txt | xargs -P 4 -I {} ssh {} "uptime"
```

---

## Section 10: Common Pipeline Recipes

### Recipe 1: Monitor Log File for Errors

```bash
tail -f /var/log/syslog | grep --line-buffered "ERROR" | tee /tmp/error-alerts.txt

# tail -f: Follow the log in real time
# grep --line-buffered: Output immediately (don't buffer)
# tee: Save to file AND show on screen
```

### Recipe 2: Find and Kill Rogue Processes

```bash
ps aux | grep "[z]ombie" | awk '{print $2}' | xargs kill -9

# grep "[z]ombie": The bracket trick avoids matching the grep process itself
# awk '{print $2}': Extract just the PID
# xargs kill -9: Kill each PID
```

### Recipe 3: Generate a System Health Report

```bash
{
  echo "=== System Health Report ==="
  echo "Date: $(date)"
  echo ""
  echo "--- Uptime ---"
  uptime
  echo ""
  echo "--- Disk Usage ---"
  df -h | grep -v tmpfs
  echo ""
  echo "--- Memory ---"
  free -h
  echo ""
  echo "--- Top 5 CPU Processes ---"
  ps aux --sort=-%cpu | head -6
  echo ""
  echo "--- Top 5 Memory Processes ---"
  ps aux --sort=-%mem | head -6
  echo ""
  echo "--- Network Connections ---"
  ss -tuln | head -20
} > /tmp/health-report.txt 2>&1

echo "Report saved to /tmp/health-report.txt"
```

### Recipe 4: Analyze Apache/Nginx Access Logs

```bash
# Top 10 most requested pages
awk '{ print $7 }' /var/log/nginx/access.log \
  | sort \
  | uniq -c \
  | sort -rn \
  | head -10

# Top 10 IPs with most 404 errors
awk '$9 == 404 { print $1 }' /var/log/nginx/access.log \
  | sort \
  | uniq -c \
  | sort -rn \
  | head -10

# Requests per hour
awk '{ print $4 }' /var/log/nginx/access.log \
  | cut -d: -f1,2 \
  | sort \
  | uniq -c \
  | sort -rn \
  | head -24
```

### Recipe 5: Bulk File Operations

```bash
# Rename all .txt files to .bak
ls *.txt | sed 's/\(.*\)\.txt/mv "\1.txt" "\1.bak"/' | bash

# Better way with a loop:
for f in *.txt; do mv "$f" "${f%.txt}.bak"; done

# Find large files and show total size
find /var -type f -size +100M 2>/dev/null | xargs du -ch | tail -1
```

---

## Section 11: Redirection Cheat Sheet

```
╔════════════════════════════════════════════════════════════════════╗
║ SYMBOL              MEANING                                       ║
╠════════════════════════════════════════════════════════════════════╣
║ >  file             Redirect stdout to file (OVERWRITE)           ║
║ >> file             Redirect stdout to file (APPEND)              ║
║ 2> file             Redirect stderr to file (OVERWRITE)           ║
║ 2>> file            Redirect stderr to file (APPEND)              ║
║ &> file             Redirect BOTH stdout+stderr (OVERWRITE)       ║
║ > file 2>&1         Redirect BOTH stdout+stderr (portable)        ║
║ < file              Use file as stdin                             ║
║ << DELIM            Here-document (multi-line input)              ║
║ <<< "string"        Here-string (single string as stdin)          ║
║ cmd1 | cmd2         Pipe: stdout of cmd1 → stdin of cmd2          ║
║ cmd1 |& cmd2        Pipe BOTH stdout+stderr (Bash 4+)            ║
║ cmd | tee file      Write to file AND pass through                ║
║ cmd > /dev/null     Discard stdout                                ║
║ cmd 2> /dev/null    Discard stderr                                ║
║ cmd &> /dev/null    Discard everything                            ║
╚════════════════════════════════════════════════════════════════════╝
```

---

## Section 12: Practice Exercises

### Exercise 1: Log Analysis Pipeline

```bash
# Create a sample access log
for i in $(seq 1 100); do
  IP="192.168.1.$((RANDOM % 10 + 1))"
  CODE=$((RANDOM % 3 == 0 ? 404 : 200))
  PAGE="/page$((RANDOM % 5 + 1)).html"
  echo "$IP - - [19/Mar/2025:10:$(printf '%02d' $((RANDOM % 60))):00 +0530] \"GET $PAGE HTTP/1.1\" $CODE 1234" >> /tmp/access.log
done

# Challenge: Find top 3 IPs getting 404 errors
cat /tmp/access.log | awk '$9 == 404 { print $1 }' | sort | uniq -c | sort -rn | head -3
```

### Exercise 2: System Report with Redirection

```bash
# Challenge: Create a report that captures BOTH normal output and errors
{
  echo "=== File Search Report ==="
  find /etc -name "*.conf" 2>&1 | head -20
  echo ""
  echo "=== Total conf files ==="
  find /etc -name "*.conf" 2>/dev/null | wc -l
} > /tmp/file-report.txt

cat /tmp/file-report.txt
```

### Exercise 3: Pipeline Building (Step by Step)

```bash
# Start with raw data and add one pipe at a time:

# Step 1: See all processes
ps aux

# Step 2: Filter for a specific user
ps aux | grep www-data

# Step 3: Extract just the PID and command
ps aux | grep www-data | awk '{ print $2, $11 }'

# Step 4: Count them
ps aux | grep www-data | awk '{ print $2, $11 }' | wc -l

# Step 5: Save the result
ps aux | grep www-data | awk '{ print $2, $11 }' | tee /tmp/www-processes.txt | wc -l
```

---

## Key Takeaways

1. **Every command has three channels** — stdin (0), stdout (1), stderr (2) — understanding this is foundational to all redirection.
2. **`>` overwrites, `>>` appends** — accidentally using `>` when you meant `>>` can destroy data; double-check before running.
3. **`2>&1` means "send stderr where stdout is going"** — and order matters; it must come AFTER the stdout redirection.
4. **Pipes (`|`) only carry stdout** — stderr still goes to the screen; use `2>&1 |` or `|&` to pipe both.
5. **`tee` is your "save AND display" tool** — essential for debugging pipelines and creating logs while monitoring.
6. **`/dev/null` is the black hole** — use it to suppress unwanted output; `&> /dev/null` silences everything.
7. **Here-documents (`<<`) are your inline file creator** — perfect for config files in scripts; quote the delimiter to prevent variable expansion.
8. **Build pipelines incrementally** — start with one command, verify the output, then add the next pipe; never write a five-stage pipeline blind.
9. **`sudo tee` is the trick for writing to protected files** — `sudo echo "x" > /protected/file` fails because redirection happens in YOUR shell, not sudo's.
10. **`xargs` converts stdin lines into command arguments** — essential for connecting `find` output to other commands; use `-0` with `-print0` for safety with special filenames.
