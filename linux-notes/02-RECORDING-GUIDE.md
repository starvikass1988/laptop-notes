# Recording Guide: File 02 — The Linux Filesystem Hierarchy

**Total Estimated Time:** 30-35 minutes

---

## Segment 1: Introduction and Story (4 minutes)

**What to show:**
- Terminal connected to the VPS from Episode 01

**What to explain:**
- Walk through the Government Office Building analogy from `02-filesystem-hierarchy.md`, Story section
- Map each department to its Linux equivalent: admin office = /etc, personal cabins = /home, records room = /var, waiting area = /tmp, live dashboard = /proc

**Key moments:**
- Emphasize that this mental map will be used every single day
- "Once you understand this, you will never be lost on any Linux server"

---

## Segment 2: The Root and First Look (4 minutes)

**What to show:**
- Run `ls /` to see all top-level directories
- Show the Mermaid filesystem tree diagram from the lesson file on screen
- Run `tree -L 1 -d /` for a visual tree view

**What to explain:**
- Everything starts from `/` — no drive letters
- Each directory has a defined purpose — nothing is random
- Brief overview of what each one does (save details for individual segments)

**Key moments:**
- Point out symlinks: `/bin -> usr/bin` on modern systems
- "Think of / as the main entrance to the government building"

---

## Segment 3: /etc — The Configuration Hub (5 minutes)

**What to show:**
- `ls /etc/ | head -20`
- `cat /etc/hostname`
- `cat /etc/hosts`
- `cat /etc/os-release`
- Briefly peek at `/etc/ssh/sshd_config` (they already modified this in Episode 01)

**What to explain:**
- This is the most important directory for DevOps — nearly every service configuration lives here
- Walk through the table of important files from the lesson
- Relate back to Episode 01: "Remember when we edited sshd_config? It was in /etc/ssh/"

**Key moments:**
- "If something is misconfigured, /etc is the first place to look"
- Mention /etc/passwd and /etc/shadow — will be covered in depth in the users episode

---

## Segment 4: /home and /root (3 minutes)

**What to show:**
- `ls -la /home/`
- `ls -la /home/devops/`
- Show hidden files (dotfiles): `.bashrc`, `.profile`, `.ssh/`
- `echo ~` to show tilde expansion

**What to explain:**
- Every user gets their own directory under /home
- Root's home is `/root`, not `/home/root`
- Hidden files (starting with `.`) store user-specific configuration

**Key moments:**
- "The tilde `~` is your shortcut home — always"

---

## Segment 5: /var — Logs and Variable Data (5 minutes)

**What to show:**
- `ls /var/`
- `ls /var/log/`
- `sudo tail -5 /var/log/auth.log`
- `sudo tail -5 /var/log/syslog`
- `sudo du -sh /var/log/`

**What to explain:**
- /var/log is the FIRST place to check when troubleshooting any issue
- auth.log shows login attempts — critical for security
- syslog shows general system messages
- Logs grow over time — log rotation manages this

**Key moments:**
- "When your application is broken at 2 AM, /var/log is where you start"
- Show a real SSH login entry in auth.log

---

## Segment 6: /tmp, /opt, /usr (4 minutes)

**What to show:**
- `ls -la /tmp/` — point out the sticky bit `t`
- `ls /opt/` — likely empty on a fresh server
- `which python3` and `which git` — showing they live in `/usr/bin/`
- `ls /usr/local/` — for locally installed software

**What to explain:**
- /tmp: anyone can write, cleared on reboot, sticky bit prevents deletion by others
- /opt: where third-party software goes (not from apt)
- /usr: the main library of programs — most commands live here

**Key moments:**
- "Never store important data in /tmp — it will be gone after reboot"

---

## Segment 7: /proc and /sys — Virtual Filesystems (5 minutes)

**What to show:**
- `ls /proc/` — point out numbered directories (PIDs)
- `cat /proc/cpuinfo | head -10`
- `cat /proc/meminfo | head -5`
- `cat /proc/uptime`
- `ls /proc/1/` — show info about PID 1 (systemd/init)
- `ls /sys/block/`

**What to explain:**
- These directories do not exist on disk — the kernel generates them in real time
- /proc is a window into running processes and kernel parameters
- Each numbered directory under /proc corresponds to a running process
- /sys provides structured hardware and driver information

**Key moments:**
- "These are live dashboards — the data changes every moment"
- Show that `cat /proc/uptime` changes each time you run it

---

## Segment 8: /dev — Devices as Files (3 minutes)

**What to show:**
- `ls /dev/ | head -20`
- `echo "test" > /dev/null` — show nothing happens
- `ls -la /dev/null /dev/zero /dev/random`
- `lsblk` — show block devices

**What to explain:**
- "Everything is a file" in Linux — even hardware devices
- /dev/null is the black hole — commonly used to discard output
- /dev/vda or /dev/sda is your disk
- You will use `/dev/null` constantly in scripts: `command 2>/dev/null`

**Key moments:**
- The "everything is a file" philosophy is a core Linux concept

---

## Segment 9: Practical Navigation and Disk Usage (4 minutes)

**What to show:**
- `pwd` — show current directory
- Navigate using `cd /var/log`, `cd ..`, `cd -`, `cd ~`
- `sudo du -sh /var/log/`
- `sudo du -h --max-depth=1 / 2>/dev/null | sort -hr | head -10`
- `df -h` — compare with du output

**What to explain:**
- `cd -` toggles between the last two directories — very useful
- `du` shows directory sizes; `df` shows filesystem-level usage
- The `2>/dev/null` trick to suppress permission errors

**Key moments:**
- "These navigation commands become muscle memory within a week"

---

## Segment 10: Recap and Preview (3 minutes)

**What to show:**
- Show the filesystem tree Mermaid diagram one final time
- Quick terminal walkthrough: `ls /etc`, `ls /var/log`, `ls /home`, `ls /proc`

**What to explain:**
- Summarize the Key Takeaways from the lesson file
- Reinforce the government building analogy
- Preview next episode: "Now that we know where things are, let us learn how to work with files — copy, move, delete, find, and link"

**Key moments:**
- Challenge students to SSH into their VPS and explore each directory for 10 minutes
- "By the end of this course, you should be able to navigate any Linux server blindfolded"

---

## Post-Recording Notes

- Install `tree` on the VPS before recording if not already present: `sudo apt install tree`
- Keep the Mermaid diagram visible or recreated as a simple slide for reference
- Total demo commands: approximately 25-30 commands
- Consider splitting the screen: terminal on one side, filesystem diagram on the other
