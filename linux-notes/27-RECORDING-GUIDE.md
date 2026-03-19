# Recording Guide: Lesson 27 — Bash Scripting Fundamentals

## Total Estimated Time: 50-60 minutes

---

## Segment 1: Introduction and the Recipe Book Story (4-5 minutes)

### What to Show
- Clean terminal on VPS
- Optionally a whiteboard with the Recipe Book metaphor

### What to Explain
- "Every repetitive task should become a script. If you do it twice, automate it."
- Walk through the Recipe Book story: shebang as kitchen label, variables as ingredient containers, read as asking the customer, conditionals as recipe decisions, exit codes as quality control
- Real-world motivation: deployment scripts, health checks, backups, setup automation
- Preview: by end of lesson, students will write scripts that check servers and make decisions

---

## Segment 2: The Shebang and First Script (6-8 minutes)

### What to Show
- Create hello.sh live in the terminal:
  ```
  #!/bin/bash
  echo "Hello, DevOps World!"
  echo "Date: $(date)"
  echo "User: $(whoami)"
  echo "Host: $(hostname)"
  ```
- `chmod +x hello.sh`
- `./hello.sh` — run it
- Show all three execution methods: `./hello.sh`, `bash hello.sh`, `source hello.sh`
- Show what happens WITHOUT chmod: `./hello.sh` fails, `bash hello.sh` still works

### What to Explain
- The shebang line tells the OS which interpreter to use
- `#!/bin/bash` vs `#!/usr/bin/env bash` — the latter is more portable
- chmod +x makes the file executable — required for ./ execution
- `$()` is command substitution — runs a command and captures its output
- source vs ./ — source runs in current shell (variables persist)

### Key Points to Hit
- Every script needs a shebang
- chmod +x is required for direct execution
- Command substitution with $() is used constantly

---

## Segment 3: Variables (10-12 minutes)

### What to Show
- Create a variables demo script:
  - String assignment: `NAME="Production Server"`
  - Command substitution: `TODAY=$(date +%Y-%m-%d)`
  - Using variables: `echo "Server: $NAME"`
  - Curly braces: `echo "${NAME}_backup"`
  - Show the NO SPACES rule: `NAME="value"` vs `NAME = "value"` (error!)
- Quoting demo:
  - Double quotes: `echo "Hello, $NAME"` — expands
  - Single quotes: `echo 'Hello, $NAME'` — literal
  - No quotes with spaces: `FILE="my file.txt"; cat $FILE` vs `cat "$FILE"`
- Special variables: `$0, $1, $#, $?, $$`

### What to Explain
- NO SPACES around = — the #1 beginner mistake
- Double quotes: variable expansion happens
- Single quotes: everything is literal
- Always double-quote variables to prevent word splitting
- $() captures command output into a variable
- ${} is needed when variable is adjacent to other text
- Special variables: $0 (script name), $1-$9 (arguments), $# (count), $? (exit code)
- Environment variables: $HOME, $USER, $PATH — already available

### Key Points to Hit
- No spaces around equals sign — demo the error
- Always quote variables — demo the word splitting problem
- $? is crucial — we'll use it extensively with exit codes

---

## Segment 4: Reading User Input (6-8 minutes)

### What to Show
- Basic read: `read -p "Enter your name: " NAME; echo "Hello, $NAME"`
- Silent read: `read -sp "Password: " PASS; echo ""; echo "Got it"`
- Timeout: `read -t 5 -p "Quick! (5s): " ANSWER`
- Default values: `read -p "Port [8080]: " PORT; PORT=${PORT:-8080}`
- Yes/no confirmation pattern from the lesson
- Input validation loop from the lesson

### What to Explain
- read stores input in a variable
- -p for prompt, -s for silent (passwords), -t for timeout
- Default value pattern: `${VAR:-default}` — if VAR is empty, use "default"
- Validation loops: keep asking until input is valid
- The yes/no confirmation pattern is used in every deployment script

### Key Points to Hit
- ${VAR:-default} is the default value pattern — very common
- Always validate user input in production scripts
- The confirmation pattern prevents accidental production deployments

---

## Segment 5: Conditionals — if/elif/else (10-12 minutes)

### What to Show
- Show the Mermaid flowchart of if/elif/else logic
- Basic if: `if [ -f /etc/passwd ]; then echo "exists"; fi`
- String comparisons: =, !=, -z (empty), -n (not empty)
- Numeric comparisons: -eq, -ne, -gt, -lt, -ge, -le
- File tests: -f (file), -d (directory), -r (readable), -w (writable), -x (executable)
- Compound conditions: && (AND), || (OR), ! (NOT)
- Double brackets [[ ]]: pattern matching with ==, regex with =~
- Write the disk space alert script live

### What to Explain
- The syntax: `if [ condition ]; then ... elif ... else ... fi`
- SPACES inside brackets are required: `[ "$X" = "y" ]` not `["$X"="y"]`
- String comparisons use = and !=
- Numeric comparisons use -eq, -gt, -lt, etc. (not = or >)
- File tests are incredibly useful: check if config exists before reading it
- [[ ]] is bash-specific but more powerful — pattern matching, regex, no quoting issues
- Always quote variables inside [ ] — unquoted empty variables cause syntax errors

### Key Points to Hit
- Spaces inside [ ] are REQUIRED
- String uses =, numbers use -eq/-gt/-lt
- File tests (-f, -d, -r) are used in almost every script
- Always quote variables in [ ] conditions

---

## Segment 6: Exit Codes (6-8 minutes)

### What to Show
- Demo $? after successful command: `ls /etc/passwd; echo $?` (0)
- Demo $? after failed command: `ls /nonexistent; echo $?` (non-zero)
- if with exit codes: `if grep -q "root" /etc/passwd; then echo "found"; fi`
- Show the exit code flow Mermaid diagram
- && and || chaining: `mkdir /tmp/test && echo "created" || echo "failed"`
- Write the health check script from the lesson

### What to Explain
- Every command returns an exit code: 0 = success, non-zero = failure
- $? captures the last command's exit code
- if statements actually check exit codes (0 = true, non-zero = false)
- `set -e` makes the script exit on any error — essential for reliability
- && runs next only on success, || runs next only on failure
- Your scripts should set meaningful exit codes for callers

### Key Points to Hit
- 0 = success, non-zero = failure — the opposite of most programming languages
- `set -e` at the top of scripts catches errors early
- && and || are elegant alternatives to if/else for simple checks
- Always `exit 0` at the end of a successful script

---

## Segment 7: Practical Scripts — Live Coding (8-10 minutes)

### What to Show
- Write the server-info.sh script live (or walk through it)
- Write the disk-alert.sh script live — show argument handling with $1 and default values
- Run both scripts and walk through the output
- Show how disk-alert.sh returns different exit codes: `./disk-alert.sh; echo $?`

### What to Explain
- Real scripts combine everything: variables, command substitution, conditionals, exit codes
- The server-info script is your template for quick server checks
- The disk-alert script is a real monitoring tool — cron can run it and act on exit codes
- Arguments ($1, $2) make scripts flexible — same script, different behavior
- Default values (${1:-80}) make arguments optional

### Key Points to Hit
- These are scripts you'll actually use in production
- cron + exit codes = automated monitoring
- Arguments + defaults = flexible, reusable scripts

---

## Segment 8: Best Practices and Wrap-Up (3-4 minutes)

### What to Show
- The `set -euo pipefail` declaration
- Quick recap of all concepts covered

### What to Explain
- `set -e`: exit on error (don't keep running after failure)
- `set -u`: error on undefined variables (catches typos)
- `set -o pipefail`: catch errors in piped commands
- Always validate input, always use exit codes, always quote variables
- Preview: next lesson covers loops, functions, arrays, and case statements

### Key Points to Hit
- `set -euo pipefail` should be in every script
- The fundamentals from this lesson are used in EVERY bash script
- Practice by scripting your daily tasks

---

## Technical Requirements
- VPS with bash installed (always available)
- Text editor: nano, vim, or any preferred editor
- Some services running for the health check demo (nginx, ssh at minimum)

## Common Mistakes to Avoid During Recording
- Not explaining the "no spaces around =" rule clearly — this is the #1 beginner error
- Moving too fast through conditionals syntax — spaces inside [ ] trip everyone up
- Not showing what happens when things go wrong (empty variables, wrong permissions)
- Forgetting to chmod +x before running with ./
- Not emphasizing the importance of quoting variables
