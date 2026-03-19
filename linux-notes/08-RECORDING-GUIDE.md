# Recording Guide: File 08 — Package Management with APT

**Total Estimated Time:** 35-40 minutes

---

## Segment 1: Introduction and Story (4 minutes)

**What to show:**
- Terminal connected to VPS

**What to explain:**
- Walk through the Kirana Store vs Supermarket analogy from `08-package-management-apt.md`, Story section
- Map: kirana = dpkg, supermarket = apt, warehouse = repository, inventory list = apt update, shopping = apt install

**Key moments:**
- "APT is one of the things you will use every single day — installing tools, updating servers, managing dependencies"
- "Understanding the difference between update and upgrade saves you from the most common beginner mistake"

---

## Segment 2: APT Update vs Upgrade (5 minutes)

**What to show:**
- `sudo apt update` — run live, walk through the output
- `apt list --upgradable` — show what can be upgraded
- `sudo apt upgrade --dry-run` — simulate the upgrade
- `sudo apt upgrade -y` — actually upgrade
- Show the Mermaid flowchart from the lesson file

**What to explain:**
- update = refresh the catalog (does NOT install anything)
- upgrade = install newer versions of installed packages
- Why you must ALWAYS run update before upgrade
- The `--dry-run` flag for safe previewing

**Key moments:**
- "Update is checking the menu. Upgrade is ordering the food."
- "Never run upgrade without update first — you might install outdated versions"

---

## Segment 3: Installing Packages (6 minutes)

**What to show:**
- `sudo apt install nginx` — show the dependency resolution output
- Point out "additional packages will be installed" (dependencies)
- `sudo apt install -y curl wget git vim htop tree unzip` — multiple packages
- `apt show nginx` — show package details
- `apt search redis-server` — search for packages

**What to explain:**
- APT automatically resolves dependencies — this is its main advantage over dpkg
- The `-y` flag for non-interactive installs (used in scripts)
- `--no-install-recommends` for minimal installs (Docker containers)
- apt show for investigating what a package contains

**Key moments:**
- Walk through the dependency tree output: "APT figured out that nginx needs these 8 additional packages"
- "In Dockerfiles, always use `--no-install-recommends` to keep images small"

---

## Segment 4: Removing Packages (4 minutes)

**What to show:**
- `sudo apt remove nginx` — remove but keep configs
- `dpkg -l | grep nginx` — show configs still exist (rc status)
- `sudo apt purge nginx` — complete removal
- `sudo apt autoremove -y` — clean up orphaned dependencies
- Show before/after of `dpkg -l | grep nginx`

**What to explain:**
- remove vs purge — when to use each
- autoremove cleans up dependencies that are no longer needed
- The `ii` (installed), `rc` (removed but config remains), and `un` (uninstalled) status codes in dpkg -l

**Key moments:**
- "Use purge when you want a truly clean removal — otherwise old configs can cause confusing behavior on reinstall"

---

## Segment 5: dpkg — The Low-Level Tool (5 minutes)

**What to show:**
- `dpkg -l | head -15` — list installed packages
- `dpkg -S /usr/bin/git` — find which package owns a file
- `dpkg -L curl | head -10` — list files in a package
- `dpkg -s curl` — show package status
- Download a .deb file and install with `dpkg -i`, show dependency failure, fix with `apt install -f`

**What to explain:**
- dpkg is the engine under apt's hood
- `dpkg -S` is invaluable: "What package put this file here?"
- `dpkg -L` answers: "What files did this package install?"
- When apt fails, dpkg is how you manually fix things

**Key moments:**
- "dpkg -S is the command you use when you find a mysterious file on a server and need to know where it came from"
- Show the dpkg -i dependency failure to demonstrate why apt is preferred

---

## Segment 6: Repositories and PPAs (5 minutes)

**What to show:**
- `cat /etc/apt/sources.list` — walk through the format
- `ls /etc/apt/sources.list.d/` — additional sources
- Explain the deb line format: `deb URL distribution component`
- Show adding the Docker repository as an example (or use a simpler PPA)
- `apt-cache policy nginx` — show repository priority

**What to explain:**
- What repositories are and how they work
- Main, universe, restricted, multiverse components
- PPAs: what they are, when to use them, security considerations
- The modern approach to GPG keys (/usr/share/keyrings/)

**Key moments:**
- "Only add PPAs from trusted sources — they have full access to install software on your system"
- "For production servers, stick to official repositories unless you have a specific need"

---

## Segment 7: Holding Packages and Version Pinning (3 minutes)

**What to show:**
- `sudo apt-mark hold nginx` — prevent upgrades
- `apt-mark showhold` — list held packages
- `sudo apt upgrade` — show nginx is skipped
- `sudo apt-mark unhold nginx`

**What to explain:**
- Why you would hold a package (tested version, compatibility)
- The risk of holding packages (missing security updates)
- Version pinning for more precise control

**Key moments:**
- "Hold packages when upgrading would break your application, but remember to unhold and upgrade regularly"

---

## Segment 8: Cache Management and Cleanup (3 minutes)

**What to show:**
- `sudo du -sh /var/cache/apt/archives/` — show cache size
- `sudo apt clean` — clear cache
- `sudo du -sh /var/cache/apt/archives/` — show reduced size
- The full maintenance one-liner: `sudo apt update && sudo apt upgrade -y && sudo apt autoremove -y && sudo apt clean`

**What to explain:**
- The APT cache stores downloaded .deb files
- On servers with limited disk, cleaning the cache is important
- The difference between `clean` (remove all) and `autoclean` (remove outdated only)

**Key moments:**
- "This one-liner is what you put in a cron job for automated server maintenance"

---

## Segment 9: Troubleshooting (3 minutes)

**What to show:**
- `sudo apt --fix-broken install` — fixing broken installs
- Show what to do with lock file errors
- `sudo dpkg --configure -a` — configure partially installed packages

**What to explain:**
- Common APT issues and their fixes
- Lock file problems: usually means another apt process is running
- Broken packages: usually caused by interrupted installations

**Key moments:**
- "If apt says 'lock file' — first check if another update is running. Only delete locks as a last resort."

---

## Segment 10: Recap and Preview (3 minutes)

**What to show:**
- Quick summary of all commands

**What to explain:**
- Recap Key Takeaways from the lesson file
- The complete workflow: update, search, install, manage, remove, clean
- Preview next episode: "Process management — understanding what is running on your server and how to control it"

**Key moments:**
- "Package management is infrastructure as code at the most basic level"
- "Next we learn about processes — the actual programs running on your server"

---

## Post-Recording Notes

- Be careful with live installs — make sure your VPS has internet access
- If installing nginx for demo, remove it during cleanup
- Total demo commands: approximately 30-35 commands
- Consider showing `apt-get` vs `apt` briefly — students will see both in documentation
- Clean up any added PPAs or repositories at the end
