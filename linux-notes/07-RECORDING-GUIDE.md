# Recording Guide: File 07 — Lab: Permissions and Users

**Total Estimated Time:** 45-50 minutes

---

## Segment 1: Lab Introduction (2 minutes)

**What to show:**
- Terminal connected to VPS
- Run prerequisite checks: `whoami`, `sudo -l`

**What to explain:**
- This lab combines permissions (Episode 05) and users (Episode 06) into realistic scenarios
- Students should follow along on their own VPS
- Explain the scenario: setting up a small team project environment

**Key moments:**
- "This lab simulates what you do in your first week as a DevOps engineer"
- "We will create users, groups, a shared project, and sudo rules — all from scratch"

---

## Segment 2: Exercise 1 — Creating the Team (8 minutes)

**What to show:**
- Task 1.1: Create alice, bob, and charlie using `adduser`
- Task 1.2: Create the three groups
- Task 1.3: Assign users to groups — show each `usermod -aG` command
- Task 1.4: Verify with `id` and `getent group`

**What to explain:**
- Why each user is in different groups (role-based access)
- Charlie has the most access as the DevOps person
- Only Charlie gets sudo — the principle of least privilege

**Key moments:**
- "In real companies, group membership maps directly to job roles"
- Show the `id` output and walk through each group

---

## Segment 3: Exercise 2 — Shared Project Directory (10 minutes)

**What to show:**
- Task 2.1: Create the directory structure
- Task 2.2: Set SGID with `chmod 2775` — point out the `s` in ls output
- Task 2.3: Switch to Alice, create a file, show group inheritance
- Task 2.4: Switch to Bob, read Alice's file, create a test file
- Task 2.5: Restrict config to devops-team
- Task 2.6: Show Charlie can access config, Alice cannot

**What to explain:**
- SGID is the key: files inherit the directory's group automatically
- This is how real team collaboration works on shared servers
- The config directory restriction demonstrates layered access control

**Key moments:**
- When Alice's file shows `webapp-dev` as group: "SGID did this — Alice did not have to set the group manually"
- When Alice gets "Permission denied" on config: "This is exactly what we want — developers should not touch deployment config"

---

## Segment 4: Exercise 3 — Permission Scenarios (8 minutes)

**What to show:**
- Task 3.1: Create secrets directory, show 600 on secret files
- Task 3.2: Create deploy script, show "Permission denied" without execute, then fix with chmod +x
- Task 3.3: Show Alice can run the deploy script (group permissions)
- Task 3.4: Create read-only documentation

**What to explain:**
- Defense in depth: directory permissions + file permissions = layered security
- Execute permission on scripts is a common stumbling point for beginners
- Read-only files protect against accidental modification

**Key moments:**
- The moment the script fails without execute permission and then succeeds after chmod +x
- "Even the file owner cannot modify a 444 file without changing permissions first"

---

## Segment 5: Exercise 4 — Sudo Configuration (8 minutes)

**What to show:**
- Task 4.1: `sudo visudo -f /etc/sudoers.d/alice` — create restricted rule
- Task 4.2: Test as Alice — show what works and what fails
- Task 4.3: Create broader rule for Charlie
- `sudo -l` as Alice to show her limited commands

**What to explain:**
- The sudoers format: user, hosts, run-as, commands
- NOPASSWD for specific commands (automation use case)
- Why restricting sudo is better than giving ALL
- The /etc/sudoers.d/ approach keeps things modular

**Key moments:**
- When Alice tries `sudo apt update` and gets denied: "This is the principle of least privilege in action"
- "In production, most users get restricted sudo, not full access"

---

## Segment 6: Exercise 5 — Permission Debugging (7 minutes)

**What to show:**
- Task 5.1: Create the broken web server file scenario (600 permissions)
- Task 5.2: Use `namei -l` to diagnose — walk through the output line by line
- Task 5.3: Fix with chmod and chown
- Task 5.4: Show broken SSH key permissions, then fix them

**What to explain:**
- `namei -l` is your best friend for permission debugging
- It traces every directory in the path — the problem might not be the file itself
- SSH permission requirements: 700 for .ssh, 600 for keys and authorized_keys

**Key moments:**
- "This is the most realistic exercise — permission debugging is what you actually do in production"
- "namei shows you exactly where the permission chain breaks"

---

## Segment 7: Exercise 6 — Audit and Reporting (5 minutes)

**What to show:**
- Task 6.1: List all human users with awk
- Task 6.2: Loop through groups to show members
- Task 6.3: Find files with special permissions
- Task 6.4: Check login history with lastlog and who

**What to explain:**
- Regular auditing is a security requirement in most organizations
- The awk command filters /etc/passwd by UID range
- Finding world-writable or SUID files is a security audit fundamental

**Key moments:**
- "Run these audit commands monthly on production servers"
- "Stale user accounts are one of the most common security vulnerabilities"

---

## Segment 8: Cleanup and Recap (4 minutes)

**What to show:**
- Run all cleanup commands from the lesson file
- Verify users, groups, and directories are removed

**What to explain:**
- Always clean up lab environments
- Stale users and groups on production servers are security risks
- Recap Key Takeaways from the lesson file
- Preview next episode: "Package management — how to install software on Linux"

**Key moments:**
- "In a real company, offboarding cleanup is just as important as onboarding setup"
- "Next, we learn how to actually install the software that your users and permissions will protect"

---

## Post-Recording Notes

- This lab has a lot of `su` switching between users — make sure the terminal prompt clearly shows which user you are
- Consider using different terminal colors or prompts for each user to avoid confusion
- If any permission test produces unexpected results, debug it live — this teaches more than a perfect run
- Total demo commands: approximately 60-70 commands
- This is the longest lab episode — consider adding chapter markers at each exercise boundary
