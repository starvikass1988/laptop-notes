# File 01: Welcome to Linux & VPS Setup

**Topic:** Purchasing a VPS, connecting via SSH, and performing initial server setup

**WHY THIS MATTERS:** Every DevOps engineer works with remote servers daily. Whether you are deploying applications, managing infrastructure, or debugging production issues, your journey always starts with SSH-ing into a server. Understanding how to set up a VPS from scratch is the foundational skill that everything else builds upon. If you cannot get into a server and secure it, nothing else in this course matters.

---

## Story: The New House

Imagine you have just bought a new house in a faraway city. You have never been there before. The builder (the VPS provider) hands you the address (IP address) and a master key (root password or SSH key). Your first job is to travel to that house, unlock the front door, and walk in. That is your first SSH login.

But you would not just leave the master key under the doormat, would you? The first thing any sensible homeowner does is change the locks, set up a proper security system, and create spare keys for trusted family members only. In server terms, this means creating a non-root user, setting up SSH keys, and disabling password-based root login.

Think of it this way: the VPS provider built the house and gave you possession. But making it livable, secure, and organized is entirely your responsibility. Just like you would check the plumbing, electricity, and locks in a new house before moving your furniture in, you need to verify your server's hostname, update packages, and configure basic security before deploying anything.

---

## VPS Setup Flow

```mermaid
graph TD
    A["Choose VPS Provider<br/>(DigitalOcean, Linode, AWS, etc.)"] --> B["Select Plan<br/>(CPU, RAM, Storage)"]
    B --> C["Choose OS<br/>(Ubuntu 22.04 LTS recommended)"]
    C --> D["Set Authentication<br/>(SSH Key preferred)"]
    D --> E["Server Created<br/>(You get an IP address)"]
    E --> F["First SSH Login<br/>(ssh root@your-ip)"]
    F --> G["Update System Packages<br/>(apt update && apt upgrade)"]
    G --> H["Create Non-Root User<br/>(adduser devops)"]
    H --> I["Grant Sudo Access<br/>(usermod -aG sudo devops)"]
    I --> J["Configure SSH Security<br/>(Disable root login)"]
    J --> K["Server Ready!<br/>(Login as devops user)"]

    style A fill:#e1f5fe
    style E fill:#fff9c4
    style K fill:#c8e6c9
```

---

## Part 1: Understanding What a VPS Is

A VPS (Virtual Private Server) is a virtual machine running on a physical server in a data center somewhere in the world. You rent a slice of that physical server. You get your own operating system, your own disk space, your own RAM allocation, and full root access.

### Popular VPS Providers

| Provider       | Starting Price | Best For              |
|----------------|---------------|-----------------------|
| DigitalOcean   | $4/month      | Beginners, simplicity |
| Linode (Akamai)| $5/month      | Good documentation    |
| Vultr          | $3.50/month   | Budget-friendly       |
| AWS EC2        | Free tier      | Enterprise experience |
| Hetzner        | ~3 EUR/month   | European hosting      |

### Choosing Your Server Specifications

For this course, you need a minimal server:
- **CPU:** 1 vCPU
- **RAM:** 1 GB (2 GB preferred)
- **Storage:** 25 GB SSD
- **OS:** Ubuntu 22.04 LTS
- **Region:** Closest to your location for low latency

---

## Part 2: Your First SSH Connection

SSH (Secure Shell) is how you connect to remote Linux servers. It encrypts all traffic between your local machine and the server.

### Command: `ssh`

**SYNTAX:**
```bash
ssh [options] username@hostname_or_ip
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-i` | Specify a private key file |
| `-p` | Specify port number (default is 22) |
| `-v` | Verbose mode (debugging connection issues) |
| `-o` | Pass configuration options |

**Example — First login as root:**
```bash
ssh root@203.0.113.50
```

**EXPECTED OUTPUT:**
```
The authenticity of host '203.0.113.50 (203.0.113.50)' can't be established.
ED25519 key fingerprint is SHA256:xyzABC123...
This key is not known by any other names.
Are you sure you want to continue connecting (yes/no/[fingerprint])? yes
Warning: Permanently added '203.0.113.50' (ED25519) to the list of known hosts.
root@203.0.113.50's password:
Welcome to Ubuntu 22.04.3 LTS (GNU/Linux 5.15.0-91-generic x86_64)

 * Documentation:  https://help.ubuntu.com
 * Management:     https://landscape.canonical.com
 * Support:        https://ubuntu.com/advantage

Last login: Thu Mar 19 10:00:00 2026 from 192.168.1.100
root@myserver:~#
```

**Example — Login with SSH key:**
```bash
ssh -i ~/.ssh/my_vps_key root@203.0.113.50
```

**EXPECTED OUTPUT:**
```
Welcome to Ubuntu 22.04.3 LTS (GNU/Linux 5.15.0-91-generic x86_64)
...
root@myserver:~#
```

> **Note:** When using an SSH key, you are not prompted for a password (unless the key itself is passphrase-protected).

---

## Part 3: First Commands on Your Server

### Command: `whoami`

Displays the current logged-in username.

**SYNTAX:**
```bash
whoami
```

**EXPECTED OUTPUT:**
```
root
```

---

### Command: `hostname`

Displays or sets the system hostname.

**SYNTAX:**
```bash
hostname [options]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-f` | Display fully qualified domain name |
| `-I` | Display all IP addresses |
| (none) | Display short hostname |

**Example:**
```bash
hostname
```

**EXPECTED OUTPUT:**
```
myserver
```

**Example — See IP addresses:**
```bash
hostname -I
```

**EXPECTED OUTPUT:**
```
203.0.113.50 10.0.0.1
```

---

### Command: `uptime`

Shows how long the server has been running.

**SYNTAX:**
```bash
uptime
```

**EXPECTED OUTPUT:**
```
 10:15:32 up 2 days,  3:42,  1 user,  load average: 0.00, 0.01, 0.05
```

---

### Command: `uname`

Displays system information.

**SYNTAX:**
```bash
uname [options]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-a` | All system information |
| `-r` | Kernel release version |
| `-m` | Machine hardware architecture |
| `-s` | Kernel name |

**Example:**
```bash
uname -a
```

**EXPECTED OUTPUT:**
```
Linux myserver 5.15.0-91-generic #101-Ubuntu SMP x86_64 GNU/Linux
```

---

## Part 4: Updating the System

The first thing you do on a fresh server is update all packages to their latest versions.

### Command: `apt update`

Refreshes the package index — fetches the list of available packages and their versions from repositories.

**SYNTAX:**
```bash
sudo apt update
```

**EXPECTED OUTPUT:**
```
Hit:1 http://archive.ubuntu.com/ubuntu jammy InRelease
Get:2 http://archive.ubuntu.com/ubuntu jammy-updates InRelease [119 kB]
Get:3 http://security.ubuntu.com/ubuntu jammy-security InRelease [110 kB]
...
Fetched 4,215 kB in 3s (1,405 kB/s)
Reading package lists... Done
Building dependency tree... Done
Reading state information... Done
45 packages can be upgraded. Run 'apt list --upgradable' to see them.
```

### Command: `apt upgrade`

Actually installs the newer versions of packages.

**SYNTAX:**
```bash
sudo apt upgrade -y
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-y` | Auto-confirm (say yes to all prompts) |

**EXPECTED OUTPUT:**
```
Reading package lists... Done
Building dependency tree... Done
Calculating upgrade... Done
The following packages will be upgraded:
  base-files curl libcurl4 ...
45 upgraded, 0 newly installed, 0 to remove and 0 not upgraded.
Need to get 32.5 MB of archives.
...
Processing triggers for man-db (2.10.2-1) ...
```

---

## Part 5: Creating a Non-Root User

Running everything as root is dangerous. One wrong command and you can destroy the entire server. Creating a regular user with sudo access is essential.

### Command: `adduser`

Creates a new user interactively.

**SYNTAX:**
```bash
adduser username
```

**Example:**
```bash
adduser devops
```

**EXPECTED OUTPUT:**
```
Adding user `devops' ...
Adding new group `devops' (1001) ...
Adding new user `devops' (1001) with group `devops' ...
Creating home directory `/home/devops' ...
Copying files from `/etc/skel' ...
New password:
Retype new password:
passwd: password updated successfully
Changing the user information for devops
Enter the new value, or press ENTER for the default
	Full Name []: DevOps User
	Room Number []:
	Work Phone []:
	Home Phone []:
	Other []:
Is the information correct? [Y/n] Y
```

### Command: `usermod`

Modifies a user account.

**SYNTAX:**
```bash
usermod [options] username
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-aG` | Append user to supplementary group(s) |
| `-d` | Change home directory |
| `-s` | Change login shell |
| `-l` | Change login name |

**Example — Grant sudo access:**
```bash
usermod -aG sudo devops
```

**EXPECTED OUTPUT:**
```
(No output means success)
```

### Verifying the user:
```bash
id devops
```

**EXPECTED OUTPUT:**
```
uid=1001(devops) gid=1001(devops) groups=1001(devops),27(sudo)
```

---

## Part 6: Setting Up SSH Keys for the New User

### Step-by-step on your LOCAL machine:

**Generate an SSH key pair:**
```bash
ssh-keygen -t ed25519 -C "devops-vps-key"
```

**EXPECTED OUTPUT:**
```
Generating public/private ed25519 key pair.
Enter file in which to save the key (/home/yourname/.ssh/id_ed25519):
Enter passphrase (empty for no passphrase):
Enter same passphrase again:
Your identification has been saved in /home/yourname/.ssh/id_ed25519
Your public key has been saved in /home/yourname/.ssh/id_ed25519.pub
The key fingerprint is:
SHA256:abc123xyz... devops-vps-key
```

**Copy the key to the server:**
```bash
ssh-copy-id -i ~/.ssh/id_ed25519.pub devops@203.0.113.50
```

**EXPECTED OUTPUT:**
```
/usr/bin/ssh-copy-id: INFO: attempting to log in with the new key(s)
/usr/bin/ssh-copy-id: INFO: 1 key(s) remain to be installed
devops@203.0.113.50's password:

Number of key(s) added: 1

Now try logging into the machine, with:   "ssh 'devops@203.0.113.50'"
and check to make sure that only the key(s) you wanted were added.
```

---

## Part 7: Securing SSH Access

### Editing the SSH configuration

```bash
sudo nano /etc/ssh/sshd_config
```

**Key settings to change:**

```
# Disable root login
PermitRootLogin no

# Disable password authentication (SSH keys only)
PasswordAuthentication no

# Change default port (optional but recommended)
Port 2222
```

### Restart the SSH service:
```bash
sudo systemctl restart sshd
```

### Test the new connection (from local machine):
```bash
ssh -p 2222 devops@203.0.113.50
```

**EXPECTED OUTPUT:**
```
Welcome to Ubuntu 22.04.3 LTS (GNU/Linux 5.15.0-91-generic x86_64)
...
devops@myserver:~$
```

> **WARNING:** Always keep your current SSH session open while testing new SSH settings. If you lock yourself out, you may need to use the VPS provider's console to fix it.

---

## Part 8: Essential Post-Setup Commands

### Command: `cat /etc/os-release`

Displays operating system information.

**SYNTAX:**
```bash
cat /etc/os-release
```

**EXPECTED OUTPUT:**
```
PRETTY_NAME="Ubuntu 22.04.3 LTS"
NAME="Ubuntu"
VERSION_ID="22.04"
VERSION="22.04.3 LTS (Jammy Jellyfish)"
VERSION_CODENAME=jammy
ID=ubuntu
ID_LIKE=debian
HOME_URL="https://www.ubuntu.com/"
SUPPORT_URL="https://help.ubuntu.com/"
BUG_REPORT_URL="https://bugs.launchpad.net/ubuntu/"
PRIVACY_POLICY_URL="https://www.ubuntu.com/legal/terms-and-policies/privacy-policy"
UBUNTU_CODENAME=jammy
```

### Command: `df -h`

Shows disk space usage in human-readable format.

**SYNTAX:**
```bash
df [options]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-h` | Human-readable sizes |
| `-T` | Show filesystem type |
| `-i` | Show inode usage |

**Example:**
```bash
df -h
```

**EXPECTED OUTPUT:**
```
Filesystem      Size  Used Avail Use% Mounted on
/dev/vda1        25G  2.1G   22G   9% /
tmpfs           487M     0  487M   0% /dev/shm
tmpfs            98M  880K   97M   1% /run
tmpfs           5.0M     0  5.0M   0% /run/lock
```

### Command: `free -h`

Shows memory usage.

**SYNTAX:**
```bash
free [options]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-h` | Human-readable |
| `-m` | Show in megabytes |
| `-g` | Show in gigabytes |
| `-s N` | Repeat every N seconds |

**Example:**
```bash
free -h
```

**EXPECTED OUTPUT:**
```
               total        used        free      shared  buff/cache   available
Mem:           976Mi       152Mi       412Mi       1.0Mi       411Mi       672Mi
Swap:            0B          0B          0B
```

---

## Part 9: Setting the Hostname

### Command: `hostnamectl`

View and set the system hostname.

**SYNTAX:**
```bash
hostnamectl [command]
```

**Example — View current hostname:**
```bash
hostnamectl
```

**EXPECTED OUTPUT:**
```
 Static hostname: myserver
       Icon name: computer-vm
         Chassis: vm
      Machine ID: abc123def456...
         Boot ID: xyz789ghi012...
  Virtualization: kvm
Operating System: Ubuntu 22.04.3 LTS
          Kernel: Linux 5.15.0-91-generic
    Architecture: x86-64
```

**Example — Set a new hostname:**
```bash
sudo hostnamectl set-hostname devops-lab
```

After setting, verify:
```bash
hostname
```

**EXPECTED OUTPUT:**
```
devops-lab
```

---

## Part 10: Configuring a Basic Firewall (UFW)

### Command: `ufw`

Uncomplicated Firewall — manages iptables rules simply.

**SYNTAX:**
```bash
sudo ufw [command]
```

**Essential setup:**

```bash
# Allow SSH (do this FIRST or you will lock yourself out)
sudo ufw allow 2222/tcp

# Enable the firewall
sudo ufw enable

# Check status
sudo ufw status verbose
```

**EXPECTED OUTPUT (status):**
```
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), disabled (routed)
New profiles: skip

To                         Action      From
--                         ------      ----
2222/tcp                   ALLOW IN    Anywhere
2222/tcp (v6)              ALLOW IN    Anywhere (v6)
```

**Other useful commands:**
```bash
# Allow HTTP and HTTPS
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp

# Delete a rule
sudo ufw delete allow 80/tcp

# Reset all rules
sudo ufw reset
```

---

## Key Takeaways

1. A VPS is a virtual server you rent from a cloud provider; it gives you full root access to a Linux machine.
2. SSH is the protocol used to connect to remote servers securely; always prefer SSH keys over passwords.
3. The `whoami` command tells you which user you are logged in as; `hostname` tells you which server you are on.
4. Always run `apt update && apt upgrade` on a fresh server to ensure all packages are current.
5. Never run production workloads as root; create a dedicated user with `adduser` and grant sudo with `usermod -aG sudo`.
6. SSH keys are cryptographic key pairs (public + private) that provide passwordless, more secure authentication.
7. After setting up SSH keys, disable password authentication and root login in `/etc/ssh/sshd_config`.
8. Use `hostnamectl` to set a meaningful hostname that identifies your server's purpose.
9. UFW (Uncomplicated Firewall) provides a simple interface to manage firewall rules; always allow SSH before enabling.
10. Always keep an existing SSH session open when changing SSH or firewall settings to avoid locking yourself out.
