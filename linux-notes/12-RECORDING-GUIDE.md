# Recording Guide: File 12 — Text Processing Tools

## Time Estimate: 50-60 minutes

---

## Pre-Recording Checklist

- [ ] Terminal with large font (18+)
- [ ] Create the sample files before recording (`/tmp/app.log`, `/tmp/sales.csv`, config files)
- [ ] Have a real nginx access.log with some traffic for demos
- [ ] Color output enabled in terminal (`--color=auto` for grep)

---

## Segment 1: Introduction and Newspaper Analogy (3-4 minutes)

**What to explain:**
- Everything in Linux is text: logs, configs, data, command output
- The newspaper editor's desk analogy — each tool is a different editing instrument
- Show the mermaid pipeline diagram — this is how tools connect

**Key moment:** Open a real log file (`/var/log/syslog` or similar) and scroll through it — "How do you find anything in THIS? That's what these tools are for."

---

## Segment 2: grep — The Search Engine (10-12 minutes)

**What to show:**
1. Create the sample `/tmp/app.log` file
2. Basic grep: `grep "ERROR" /tmp/app.log`
3. Count: `grep -c "ERROR" /tmp/app.log`
4. Case-insensitive: `grep -i "error" /tmp/app.log`
5. Line numbers: `grep -n "ERROR" /tmp/app.log`
6. Context: `grep -C 1 "Out of memory" /tmp/app.log` — show before/after lines
7. Invert: `grep -v "INFO" /tmp/app.log` — everything EXCEPT info
8. Regex: `grep -E "Retry attempt [12]" /tmp/app.log`
9. Recursive: `grep -rn "TODO" /some/project/`

**Key moments:**
- Emphasize `-v` (invert) — students always forget this exists
- Show the power of `-C` (context) for understanding WHY an error happened
- Demonstrate `-r` on a real project directory

---

## Segment 3: sed — Find and Replace (8-10 minutes)

**What to show:**
1. Create the config file
2. Simple substitution: `sed 's/localhost/prod-server/' /tmp/config.txt`
3. Show that the original file is UNCHANGED (sed outputs to stdout by default)
4. Multiple replacements with `-e`
5. Delete lines: `sed '/DEBUG/d' /tmp/config.txt`
6. Print specific lines: `sed -n '/DB_/p' /tmp/config.txt`
7. In-place editing: `sed -i.bak 's/DEBUG=true/DEBUG=false/' /tmp/config.txt`
8. Show the .bak file was created as a safety net

**Key moments:**
- STRESS that `sed` does NOT modify the file by default — it outputs to stdout
- Show what happens with `-i` (no backup) vs `-i.bak` (with backup)
- Real-world use case: changing config values during deployment

---

## Segment 4: awk — The Data Processor (12-15 minutes)

**What to show:**
1. Explain awk's mental model: "for each line, split into fields, match pattern, do action"
2. Extract fields: `awk '{ print $1, $2, $3 }' /tmp/app.log`
3. Pattern match: `awk '/ERROR/ { print $0 }' /tmp/app.log`
4. CSV processing with `-F','`: Create `/tmp/sales.csv` and extract columns
5. Math: `awk -F',' 'NR > 1 { total += $3 } END { print total }' /tmp/sales.csv`
6. Grouping: sales by region example
7. Formatted output with `printf`
8. Process `/etc/passwd`: `awk -F':' '{ print $1, $7 }' /etc/passwd`

**Key moments:**
- Draw attention to `NR > 1` to skip header rows — very common pattern
- The `END` block is powerful — show the counting/summing pattern
- Compare awk with cut: "cut is for simple extraction, awk is for when you need logic"

---

## Segment 5: cut, sort, uniq, wc (8-10 minutes)

**What to show:**
1. `cut -d',' -f1,3 /tmp/sales.csv` — extract columns from CSV
2. `sort -t',' -k3 -nr /tmp/sales.csv` — sort by sales descending
3. The sort-uniq-count pattern: `awk '{print $3}' /tmp/app.log | sort | uniq -c | sort -rn`
4. `wc -l /tmp/app.log` — count lines
5. Combine: `grep "ERROR" /tmp/app.log | wc -l` — count errors

**Key moments:**
- Demonstrate what happens when you use `uniq` WITHOUT sorting first — duplicates remain
- Then show the correct way: `sort | uniq -c`
- The `sort | uniq -c | sort -rn` trio is a MUST-MEMORIZE pattern

---

## Segment 6: head, tail, tr, diff (8-10 minutes)

**What to show:**
1. `head -n 5 /tmp/app.log` and `tail -n 5 /tmp/app.log`
2. `tail -f /var/log/syslog` — follow in real time (generate some activity)
3. `echo "hello" | tr 'a-z' 'A-Z'` — case conversion
4. `echo $PATH | tr ':' '\n'` — split PATH variable
5. Create two config files (dev vs prod) and `diff -u` them
6. `diff -y` for side-by-side view

**Key moments:**
- `tail -f` is the "live debugging" tool — this is a daily-use command
- Show `diff -u` output and explain the `+`/`-` notation (same as git diff)

---

## Segment 7: Real-World Combinations (5-7 minutes)

**What to show:**
- Combo 1: Top error messages from log
- Combo 3: CSV summarization with awk
- Quick challenge: "How many unique IP addresses hit your server today?"

**Key moment:** Show how these tools chain together — each one does one thing, but piped together they solve real problems.

---

## Segment 8: Wrap-Up (2-3 minutes)

**What to explain:**
- Recap: grep (search), sed (replace), awk (extract/compute), and the supporting cast
- These tools haven't changed in 40+ years — learning them is a career investment
- Preview: File 13 will dive deep into pipes and redirection — the glue between these tools

---

## Common Mistakes to Address During Recording

1. Forgetting `sort` before `uniq` — demo the wrong output first, then correct it
2. Using `sed -i` without `.bak` — explain the danger
3. Confusing `awk` field numbering ($1 is first, not $0) — $0 is the whole line
4. Not quoting grep patterns with special characters — show an error, then fix it
5. Forgetting `-n` with `sed` when using `p` — show the double-printing problem

---

## B-Roll / Overlay Suggestions

- Split screen: raw file on left, command output on right
- Highlight the fields ($1, $2, $3) with colored overlays in awk examples
- Show the mermaid pipeline diagram when discussing tool combinations
- Slow-motion walkthrough of the `sort | uniq -c | sort -rn` pipeline step by step
