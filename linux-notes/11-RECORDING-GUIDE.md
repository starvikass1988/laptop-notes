# Recording Guide: File 11 — Lab: Packages, Processes & Services

## Time Estimate: 45-55 minutes

---

## Pre-Recording Checklist

- [ ] Fresh Ubuntu VM or cloud instance ready
- [ ] Terminal font size 18+ for readability
- [ ] htop NOT pre-installed (we install it live)
- [ ] nginx NOT pre-installed
- [ ] No leftover myapp service from previous takes
- [ ] Network connectivity working (need to download packages)

---

## Segment 1: Introduction (3 minutes)

**What to explain:**
- This is a hands-on lab — viewers should follow along
- Three pillars: packages (getting software), processes (what's running), services (auto-managed processes)
- The restaurant kitchen analogy: stocking ingredients, managing burners, opening routine

**Key moment:** Emphasize that these three skills are used DAILY in DevOps — not just theory.

---

## Segment 2: Package Management with APT (12-15 minutes)

**What to show:**
1. Run `sudo apt update` — explain what "Hit", "Get", "Ign" mean in the output
2. Search for nginx: `apt search nginx` — show the volume of results
3. Show package info: `apt show nginx` — point out dependencies and size
4. Install htop and tree: `sudo apt install -y htop tree`
5. Run `htop` briefly — show CPU, memory bars, process list
6. Run `tree /etc/nginx` (after installing nginx) — show directory structure
7. List installed packages: `apt list --installed | wc -l` to show how many
8. Show `dpkg -L htop` to reveal installed file locations
9. Remove a package: `sudo apt purge -y htop && sudo apt autoremove -y`

**Key moments:**
- Pause on the `apt show` output to explain what dependencies are
- Highlight the difference between `remove` vs `purge`
- Mention `--no-install-recommends` for minimal installs (Docker best practice)

---

## Segment 3: Process Management (10-12 minutes)

**What to show:**
1. `ps aux` — walk through each column, especially STAT codes
2. `ps aux | grep nginx` — show how to find specific processes
3. `pgrep -a nginx` — show the cleaner alternative
4. Start background processes: `sleep 500 &`, `sleep 600 &`, `sleep 700 &`
5. `jobs` — show the job list
6. `fg %2` then Ctrl+Z then `bg %2` — demonstrate job control
7. `kill %1` — kill by job number
8. `killall sleep` — kill all at once
9. `top` — sort by CPU (P), memory (M), show cores (1)
10. `sudo lsof -i :80` — show what's using port 80

**Key moments:**
- When explaining `kill`, stress: SIGTERM first, SIGKILL (-9) only as last resort
- Show the "grep matching itself" problem: `ps aux | grep nginx` shows the grep process too
- Demonstrate `pgrep` as the solution

---

## Segment 4: systemd Service Management (8-10 minutes)

**What to show:**
1. `systemctl status nginx` — walk through every line of output
2. `sudo systemctl stop nginx` then `status` — show "inactive (dead)"
3. `sudo systemctl start nginx` then `status` — show "active (running)"
4. `systemctl is-enabled nginx` — explain boot behavior
5. `systemctl list-units --type=service --state=running` — show all running services
6. `journalctl -u nginx -n 20` — show service logs
7. `journalctl -u nginx -f` — follow logs, then `curl localhost` in another terminal

**Key moments:**
- Highlight the "Loaded" line showing the unit file path and enabled/disabled state
- Explain the CGroup tree showing parent and worker processes

---

## Segment 5: Creating a Custom Service (12-15 minutes)

**What to show:**
1. Create `/opt/myapp/healthcheck.sh` — type it out, explain each line
2. Create service user: `sudo useradd --system --no-create-home --shell /usr/sbin/nologin myapp`
3. Set permissions with `chown`
4. Write the unit file at `/etc/systemd/system/myapp.service` — explain EVERY line
5. `sudo systemctl daemon-reload` — explain why this is needed
6. `sudo systemctl start myapp && sudo systemctl status myapp`
7. Test with `curl http://localhost:8080`
8. Demonstrate crash recovery: `sudo kill $(pgrep -f healthcheck)`, wait 5 seconds, check status
9. `sudo systemctl enable myapp` — show the symlink message
10. Clean up at the end

**Key moments:**
- When writing the unit file, pause on each section [Unit], [Service], [Install]
- The crash recovery demo is the "wow" moment — the service comes back automatically
- Point out the security hardening options (NoNewPrivileges, ProtectSystem)

---

## Segment 6: Wrap-Up and Cheat Sheet (3 minutes)

**What to explain:**
- Recap the three pillars covered
- Show the cheat sheet at the end of the lesson file
- Preview what's next: text processing tools

**What to show:**
- Quick-fire demo: install, check process, check service, view logs — all in 30 seconds
- The reference table at the bottom of the file

---

## Common Mistakes to Address During Recording

1. Forgetting `sudo` with apt/systemctl — show the "permission denied" error
2. Forgetting `daemon-reload` after editing a unit file — show the warning message
3. Using `kill -9` as first resort — explain why this is dangerous
4. Installing packages without `apt update` first — show "unable to locate package" error
5. Running services as root — explain the security implications

---

## B-Roll / Overlay Suggestions

- Terminal split-screen: service status on left, curl test on right
- Highlight the PID column when explaining process management
- Zoom into the unit file sections as you explain them
- Show the systemd dependency graph: `systemctl list-dependencies multi-user.target`
