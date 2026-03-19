# Recording Guide: File 13 — Pipes and Redirection

## Time Estimate: 45-55 minutes

---

## Pre-Recording Checklist

- [ ] Terminal with large font (18+)
- [ ] Sample log file created (`/tmp/app.log` from File 12)
- [ ] Access to `/var/log/syslog` or similar system log
- [ ] A simple web server running (nginx) to generate live log entries
- [ ] Clean `/tmp` directory for redirection demos

---

## Segment 1: Introduction and Dabbawala Analogy (4-5 minutes)

**What to explain:**
- The three streams: stdin, stdout, stderr — draw a simple diagram
- The Mumbai Dabbawala analogy: each command is a dabbawala, the pipe is the handoff
- Show the mermaid diagrams from the lesson

**Key moment:** Run a command like `ls /home /nonexistent` and point out that output AND errors both appear on screen — "How do we separate them? That's what this lesson is about."

---

## Segment 2: Output Redirection > and >> (8-10 minutes)

**What to show:**
1. `echo "Hello" > /tmp/test.txt` — create a file
2. `cat /tmp/test.txt` — verify content
3. `echo "Goodbye" > /tmp/test.txt` — OVERWRITE (show the old content is gone!)
4. `echo "Line 2" >> /tmp/test.txt` — APPEND
5. `cat /tmp/test.txt` — show both lines
6. Build an incremental report: disk + memory using `>` then `>>`
7. Show the accidental overwrite danger: "What if you do `>` when you meant `>>`?"

**Key moments:**
- The OVERWRITE demonstration is critical — show data being lost
- Build the daily report step by step, showing the file grow with each `>>`

---

## Segment 3: Error Redirection 2> and 2>&1 (8-10 minutes)

**What to show:**
1. `ls /home /nonexistent` — both stdout and stderr on screen
2. `ls /home /nonexistent 2> /tmp/errors.txt` — errors go to file, output on screen
3. `cat /tmp/errors.txt` — show the captured error
4. `ls /home /nonexistent > /tmp/output.txt 2> /tmp/errors.txt` — separate files
5. `ls /home /nonexistent > /tmp/all.txt 2>&1` — both to one file
6. Show the ORDER MATTERS issue: `2>&1 > file` vs `> file 2>&1`
7. `find / -name "*.conf" 2> /dev/null` — suppress permission errors

**Key moments:**
- Draw the "file descriptor pointing" diagram for `2>&1`
- Show why order matters with a clear wrong-vs-right example
- The `find` with `2>/dev/null` is a very practical daily-use pattern

---

## Segment 4: The Pipe | (10-12 minutes)

**What to show:**
1. Simple pipe: `ls /etc | wc -l` — count files
2. `ps aux | grep nginx` — find processes
3. Multi-stage: `ps aux | sort -k4 -rn | head -5` — top memory consumers
4. Classic pattern: `cut -d: -f7 /etc/passwd | sort | uniq -c | sort -rn`
5. Build a pipeline INCREMENTALLY:
   - Start with `ps aux`
   - Add `| grep www-data`
   - Add `| awk '{print $2}'`
   - Add `| wc -l`
6. Show that stderr does NOT go through pipes:
   - `ls /home /nonexistent | wc -l` — error still on screen
   - `ls /home /nonexistent 2>&1 | wc -l` — now it's piped too

**Key moments:**
- The incremental pipeline building is the MOST IMPORTANT teaching moment
- Show what happens at each stage — don't skip steps
- The `sort | uniq -c | sort -rn` pattern — tell viewers to memorize this

---

## Segment 5: tee and /dev/null (5-7 minutes)

**What to show:**
1. `df -h | tee /tmp/disk.txt` — output on screen AND in file
2. Pipe chain with tee in the middle: `ps aux | tee /tmp/all.txt | grep nginx | wc -l`
3. `sudo tee` trick: `echo "config" | sudo tee /etc/myapp.conf`
4. Explain WHY `sudo echo "x" > /protected/file` fails
5. `/dev/null` demos:
   - `grep "pattern" /big/file > /dev/null` — just check exit code
   - `command &> /dev/null` — complete silence
   - Truncate a log: `> /var/log/myapp.log`

**Key moments:**
- The `sudo tee` trick is a "pro tip" moment — explain the permission model clearly
- Show `$?` after a silenced command to prove it still sets the exit code

---

## Segment 6: Here Documents and Here Strings (5-7 minutes)

**What to show:**
1. Basic here-document: `cat << 'EOF' ... EOF`
2. With variable expansion (without quotes on delimiter)
3. Create a config file using here-document
4. `sudo tee` with here-document for protected files
5. Here-string: `wc -w <<< "count these words"`
6. Here-string with grep: `grep "error" <<< "this is an error"`

**Key moments:**
- Show the difference between quoted and unquoted delimiter (variable expansion)
- Practical use case: creating nginx config files in deployment scripts

---

## Segment 7: Real-World Pipeline Recipes (7-8 minutes)

**What to show:**
1. Health report generator (the brace-group example from section 10)
2. Log analysis pipeline on a real access log
3. `tail -f /var/log/syslog | grep --line-buffered "ERROR"` — live monitoring
4. xargs example: `find /tmp -name "*.tmp" | xargs ls -la`

**Key moments:**
- Show the health report being built piece by piece
- Live log monitoring with `tail -f | grep` is a daily DevOps tool
- Mention `--line-buffered` for grep in pipes (otherwise output is delayed)

---

## Segment 8: Wrap-Up (2-3 minutes)

**What to explain:**
- Recap: >, >>, 2>, 2>&1, |, tee, /dev/null, << (the full toolkit)
- The Unix philosophy: small tools, connected by pipes
- Preview: File 14 covers environment variables and shell configuration

**What to show:**
- Flash the cheat sheet on screen
- One final impressive one-liner that combines everything

---

## Common Mistakes to Address During Recording

1. Using `>` when you meant `>>` — DATA LOSS (show this happening)
2. Wrong order with `2>&1` — show the incorrect behavior
3. Forgetting that pipes don't carry stderr — show the surprise
4. Trying `sudo echo "x" > /protected/file` — show the permission error, then the `sudo tee` fix
5. Not using `--line-buffered` with grep in pipe chains involving `tail -f`

---

## B-Roll / Overlay Suggestions

- Animated diagram of data flowing through a pipe chain
- Side-by-side: what goes to screen vs what goes to file
- Dabbawala image or diagram to reinforce the analogy
- Highlight the three file descriptors (0, 1, 2) in a process diagram
