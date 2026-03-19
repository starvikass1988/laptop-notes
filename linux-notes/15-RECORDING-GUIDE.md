# Recording Guide: File 15 — Lab: Text Processing and Pipes

## Time Estimate: 55-65 minutes

---

## Pre-Recording Checklist

- [ ] Terminal with large font (18+)
- [ ] Run the "Lab Setup" section to create all three sample files BEFORE recording
- [ ] Verify files exist: `/tmp/auth.log`, `/tmp/servers.csv`, `/tmp/access.log`
- [ ] Have a text editor open with the lab file for reference
- [ ] Clean `/tmp` of any previous report files

---

## Segment 1: Introduction and Setup (4-5 minutes)

**What to explain:**
- This is a hands-on lab — the "practice exam" for Files 12-14
- CSI analogy: we're investigating our server's "crime scenes"
- Walk through the three sample files: auth.log, servers.csv, access.log

**What to show:**
- Run `wc -l /tmp/auth.log /tmp/servers.csv /tmp/access.log` to show file sizes
- Quick `head -5` of each file so viewers understand the data format

**Key moment:** "By the end of this lab, you'll be able to generate security reports, infrastructure summaries, and threat analyses — all from the command line."

---

## Segment 2: Security Log Analysis — auth.log (15-18 minutes)

**What to show:**
1. Task 1.1: `grep "Failed password"` — find all failures
2. Task 1.2: `grep -c` — count them
3. Task 1.3: Extract IPs with awk — explain `$(NF-3)` (3rd field from end)
4. Task 1.4: The `sort | uniq -c | sort -rn` pattern — rank attackers
5. Task 1.5: Extract targeted usernames — the `for` loop in awk
6. Task 1.6: `grep "Accepted"` — successful logins
7. Task 1.7: Sudo command extraction
8. Task 1.8: The complete security report — build it live

**Key moments:**
- When showing Task 1.3, explain `NF` (number of fields) and why `$(NF-3)` works regardless of line format variations
- Task 1.4: Pause after the pipeline and say "This tells us 45.33.22.11 is our biggest threat"
- Task 1.8: Build the report incrementally — show each section being added

**Pacing note:** This is the longest segment. Keep momentum by typing quickly and explaining as you go.

---

## Segment 3: CSV Processing with awk (12-15 minutes)

**What to show:**
1. Task 2.1: Formatted table display with `printf`
2. Task 2.2: Count by region — `region[$3]++` pattern
3. Task 2.3: Resource totals by role — multiple associative arrays
4. Task 2.4: Filter problematic servers — conditional in awk
5. Task 2.5: Markdown report generation

**Key moments:**
- When showing Task 2.3, break down the awk script line by line before running it
- Show the `NR > 1` trick for skipping headers — "You'll use this every time you process CSV"
- Task 2.5: Show the markdown output, then mention it could be sent via Slack webhook

---

## Segment 4: Access Log Analysis (8-10 minutes)

**What to show:**
1. Task 3.1: Top requesting IPs
2. Task 3.2: Status code distribution
3. Task 3.3: All non-200 requests — spot the suspicious activity
4. Task 3.4: Detect the attacker (203.0.113.50 with 8 bad requests)
5. Task 3.5: Most requested pages

**Key moments:**
- Point out 203.0.113.50 hitting /.env, /wp-admin, /phpmyadmin — "This is a scanner looking for vulnerabilities"
- The 401 repeated logins on /api/login — "This is a brute-force attempt"
- Show how HTTP status codes tell the story: 403 (forbidden), 404 (scanning), 401 (brute-force), 429 (rate-limited)

---

## Segment 5: sed Transformations (7-8 minutes)

**What to show:**
1. Create the app-config.yaml
2. Chain sed commands to transform dev to prod config
3. `diff -u` the two files — verify the changes
4. Remove comments and blank lines with sed
5. Point out the `|` alternate delimiter in sed (`s|old|new|`) for URLs

**Key moments:**
- Show the diff output and explain: "This is exactly what a code reviewer would see in a pull request"
- Emphasize: "In CI/CD, you'll use sed to inject environment-specific values into config files"

---

## Segment 6: Complex Pipe Chains and Challenges (10-12 minutes)

**What to show:**
1. The fail2ban-style blocklist generator — show the iptables commands being generated
2. Cross-reference attackers between auth.log and access.log using `comm`
3. The complete monitoring report — build it and show the final output
4. (Optional) CSV to HTML table if time permits

**Key moments:**
- The blocklist generator: "In production, you'd pipe this to a script that actually runs these iptables commands"
- The cross-reference with `comm -12 <() <()` — "This found an IP attacking BOTH SSH and the web server"
- The final monitoring report: "This is the kind of daily report you'd automate with a cron job"

---

## Segment 7: Wrap-Up (2-3 minutes)

**What to explain:**
- Recap what we built: security analysis, infrastructure reporting, threat detection
- These aren't toy examples — production monitoring starts exactly like this
- The patterns (sort|uniq -c|sort -rn, awk associative arrays, sed chains) are career-long tools
- Preview: File 16 covers disk management

**What to show:**
- The three report files we generated during the lab
- One final impressive pipeline that combines everything

---

## Common Mistakes to Address During Recording

1. Forgetting `NR > 1` when processing CSV with headers
2. Getting the wrong field with `awk` — show how to debug by printing `$0` first
3. Forgetting `sort` before `uniq` — show the incorrect output
4. Using wrong delimiters in sed when the replacement contains `/`
5. Not quoting variables in brace-group reports

---

## B-Roll / Overlay Suggestions

- Split screen: raw log on left, extracted data on right
- Highlight the attacker IP (203.0.113.50) across both log files
- Show the pipeline stages with arrows between each command
- Overlay the security report output formatted nicely
- Flash the "sort | uniq -c | sort -rn" pattern as a "MEMORIZE THIS" callout
