# Recording Guide: Lesson 28 — Bash Scripting Advanced

## Total Estimated Time: 55-65 minutes

---

## Segment 1: Introduction and the Assembly Line Story (3-4 minutes)

### What to Show
- Terminal ready for live coding

### What to Explain
- Recap from fundamentals: we have variables, conditionals, exit codes
- Now we add the power tools: loops (conveyor belt), functions (workstations), arrays (parts bins), case (quality inspector)
- The Assembly Line story: each construct plays a role in the factory
- By end: students will build a multi-server health check script

---

## Segment 2: For Loops (10-12 minutes)

### What to Show
- Simple list loop: `for FRUIT in apple banana cherry; do echo "$FRUIT"; done`
- Range loop: `for i in {1..5}; do echo "$i"; done`
- C-style: `for ((i=1; i<=5; i++)); do echo "$i"; done`
- File loop: `for FILE in /var/log/*.log; do echo "$FILE"; done`
- The server connectivity check script from the lesson
- Loop control: break and continue with examples

### What to Explain
- for loops iterate over a known list — files, values, command output, ranges
- Range syntax: {start..end} and {start..end..step}
- C-style is familiar to programmers but less common in bash
- Glob patterns in for loops process matching files
- Always quote variables inside loops (especially filenames with spaces)
- break exits the loop, continue skips to next iteration

### Key Points to Hit
- `"${ARRAY[@]}"` with quotes is essential for proper iteration
- File globbing in for loops is how you process multiple files
- break and continue give fine-grained control

---

## Segment 3: While and Until Loops (8-10 minutes)

### What to Show
- Countdown: `while [ $COUNT -gt 0 ]; do echo $COUNT; ((COUNT--)); done`
- Read file line by line: `while IFS= read -r LINE; do echo "$LINE"; done < /etc/hosts`
- Retry pattern: the curl retry loop from the lesson
- Until loop: `until [ -f /tmp/flag ]; do echo "waiting..."; sleep 1; done`
- Infinite loop with break: `while true; do read INPUT; [[ $INPUT == quit ]] && break; done`

### What to Explain
- while runs AS LONG AS condition is true
- until runs UNTIL condition becomes true (opposite of while)
- Reading files: `while IFS= read -r LINE` preserves whitespace and backslashes
- The retry pattern is one of the most common DevOps patterns
- Infinite loops with break for interactive or monitoring scripts
- while true is the monitoring loop pattern

### Key Points to Hit
- File reading with while read is the correct way (not for + cat)
- The retry pattern is used everywhere: waiting for services, deployments, health checks
- until is less common but useful for "wait until ready" patterns

---

## Segment 4: Functions (10-12 minutes)

### What to Show
- Basic function: `greet() { echo "Hello, $1!"; }; greet "World"`
- Function with multiple arguments
- Return values: exit codes with return, strings with echo
- Local variables: show what happens without local vs with local
- The logging library (log_info, log_warn, log_error) from the lesson
- Sourcing a function library: `source lib/logging.sh`

### What to Explain
- Functions group reusable code — DRY principle (Don't Repeat Yourself)
- Arguments are $1, $2, etc. (same as script arguments)
- CRITICAL: use `local` for all function variables — without it, variables leak globally
- Return for exit codes (0-255), echo for string output (captured with $())
- Function libraries: write once, source in many scripts
- The logging library is a practical example students should copy

### Key Points to Hit
- ALWAYS use `local` — demo the bug without it
- Return for status, echo for data — two different patterns
- Function libraries promote code reuse across scripts

---

## Segment 5: Arrays (8-10 minutes)

### What to Show
- Create indexed array: `FRUITS=("apple" "banana" "cherry")`
- Access elements: `${FRUITS[0]}`, `${FRUITS[@]}`, `${#FRUITS[@]}`
- Loop over array: `for F in "${FRUITS[@]}"; do echo "$F"; done`
- Add element: `FRUITS+=("date")`
- Associative array: `declare -A IPS; IPS["web01"]="10.0.0.1"`
- Loop over associative array keys and values

### What to Explain
- Indexed arrays: ordered list of values, 0-indexed
- Associative arrays: key-value pairs (like dictionaries/maps)
- `${ARRAY[@]}` expands all elements — MUST be quoted in loops
- `${#ARRAY[@]}` gives the count
- `${!ARRAY[@]}` gives the indices/keys
- Arrays are perfect for lists of servers, services, files to process
- declare -A is required for associative arrays

### Key Points to Hit
- Always quote `"${ARRAY[@]}"` in loops
- Associative arrays require `declare -A`
- Arrays + for loops = process multiple items

---

## Segment 6: Case Statements (6-8 minutes)

### What to Show
- Basic case: the service control script from the lesson
- Pattern matching: the file extraction script (*.tar.gz, *.zip, etc.)
- Interactive menu: the server management menu from the lesson
- Multiple patterns: `pattern1|pattern2)` syntax

### What to Explain
- Case is cleaner than long if/elif chains for string matching
- Each pattern ends with `)`; each block ends with `;;`
- `*` is the default/catch-all pattern
- Pattern matching works: `*.log`, `prod-*`, `pattern1|pattern2`
- The menu pattern is reusable for any admin tool
- Always include a default case for unknown input

### Key Points to Hit
- Case is the standard for CLI tool argument parsing
- `;;` terminates each case block (easy to forget!)
- The menu pattern is a practical admin tool template

---

## Segment 7: String Manipulation (6-8 minutes)

### What to Show
- Length: `${#STRING}`
- Substring: `${STRING:start:length}`
- Replace: `${STRING/old/new}` and `${STRING//old/new}` (all occurrences)
- Remove prefix: `${FILEPATH##*/}` (basename equivalent)
- Remove suffix: `${FILEPATH%.*}` (remove extension)
- Case conversion: `${TEXT^^}` (upper), `${TEXT,,}` (lower)
- Default values: `${VAR:-default}`, `${VAR:=default}`

### What to Explain
- String manipulation is built into bash — no need for sed/awk for simple operations
- `#` removes from beginning (shortest), `##` removes from beginning (longest)
- `%` removes from end (shortest), `%%` removes from end (longest)
- Practical: extract filename from path, get file extension, strip extensions
- Default values with `:-` are essential for optional arguments
- Case conversion is useful for normalizing input

### Key Points to Hit
- `${FILE##*/}` = basename, `${FILE%/*}` = dirname — no external commands
- `${VAR:-default}` for optional arguments is used constantly
- These are faster than calling sed/awk for simple string operations

---

## Segment 8: Complete Script and Wrap-Up (5-7 minutes)

### What to Show
- Build or walk through the multi-server health check script from the lesson
- Run it and show the output
- Point out how it combines: arrays, loops, functions, case (in the log functions), string manipulation

### What to Explain
- Real scripts combine ALL the constructs from this lesson
- The health check script uses: associative arrays, for loops, functions with local variables, colored output, exit codes
- This is the quality level to aim for in production scripts
- Preview: next lesson covers practical scripts — backup, deployment, log rotation, monitoring

### Key Points to Hit
- The power is in combining constructs
- This script pattern (check multiple things, report results) is reused everywhere
- Next lesson applies everything to real-world automation tasks

---

## Technical Requirements
- VPS with Bash 4+ (for associative arrays and string case conversion)
- Check version: `bash --version`
- Text editor for writing scripts
- Some services running for health check demo

## Common Mistakes to Avoid During Recording
- Not quoting array expansions in loops — demo what breaks
- Forgetting `local` in functions — show the global variable leak
- Forgetting `;;` in case statements
- Not explaining the difference between `${var#pattern}` and `${var##pattern}`
- Moving too fast through string manipulation — these are new concepts
