# File 08: Package Management with APT

**Topic:** apt update/upgrade/install/remove, dpkg, repositories, PPAs, and the complete Debian/Ubuntu package ecosystem

**WHY THIS MATTERS:** Every server needs software — web servers, databases, monitoring tools, programming languages, utilities. Package management is how you install, update, and remove software on Linux. As a DevOps engineer, you will install packages on hundreds of servers, manage security updates, pin specific versions, and troubleshoot dependency conflicts. Knowing APT inside and out prevents broken deployments and security vulnerabilities.

---

## Story: Kirana Store vs Supermarket

Think about how you buy groceries in India. You have two options: the local kirana store (neighborhood shop) and a big supermarket like DMart or BigBazaar.

The **kirana store** is like `dpkg` — the low-level package tool. When you go to the kirana store, you ask for exactly what you want: "Give me one packet of Tata Salt." The shopkeeper hands it to you. But if you need salt for a recipe that also requires turmeric, cumin, and oil, the kirana store does not automatically tell you "You will also need these." You have to figure out the dependencies yourself and buy each item separately. If you try to make dal without buying dal, the kirana store does not stop you — you only realize the problem when you start cooking.

The **supermarket** is like `apt` — the high-level package manager. When you put "butter chicken masala kit" in your cart, the supermarket tells you: "This recipe also needs chicken, cream, and butter. Should we add those?" It resolves dependencies automatically. It also knows which aisle (repository) has each item, tracks what you have already bought (installed packages), and can tell you when newer versions are available. If you want to return something (uninstall), it even asks: "Do you also want to return the items you bought only for this recipe?"

The **repository** is like the supermarket's warehouse. Before you can shop, the supermarket updates its inventory list — that is `apt update`. The actual shopping (downloading and installing) is `apt install`. And adding a new store to your list (like a specialty organic store) is adding a PPA or custom repository.

---

## APT Install Process Flow

```mermaid
flowchart TD
    A["apt update<br/>(Refresh package index)"] --> B{"Package in<br/>local cache?"}
    B -->|"No"| C["Download package<br/>index from repositories"]
    B -->|"Yes"| D["Compare versions"]
    C --> D

    D --> E["apt install package-name"]
    E --> F{"Dependencies<br/>satisfied?"}
    F -->|"No"| G["Calculate dependency tree<br/>Find all required packages"]
    F -->|"Yes"| H["Download .deb file(s)"]
    G --> I["Show user what will be installed<br/>Ask for confirmation"]
    I --> H
    H --> J["dpkg installs each .deb"]
    J --> K["Run post-install scripts<br/>(create users, start services, etc.)"]
    K --> L["Package installed!"]

    subgraph "Repository Sources"
        R1["Main Ubuntu Repo<br/>(archive.ubuntu.com)"]
        R2["Security Repo<br/>(security.ubuntu.com)"]
        R3["Universe/Multiverse"]
        R4["PPA / Custom Repo"]
    end

    A -.-> R1
    A -.-> R2
    A -.-> R3
    A -.-> R4

    style A fill:#e1bee7
    style E fill:#c8e6c9
    style L fill:#c8e6c9
    style G fill:#fff9c4
```

---

## Part 1: Understanding the Package Ecosystem

### The Package Management Hierarchy

| Layer | Tool | Purpose |
|-------|------|---------|
| High-level | `apt` | User-friendly package management with dependency resolution |
| High-level (older) | `apt-get` | Older syntax, still works, used in scripts |
| Low-level | `dpkg` | Installs individual .deb files, no dependency resolution |

### Repository Structure

Repositories are remote servers that host packages. Ubuntu uses several:

| Repository | Content |
|------------|---------|
| `main` | Officially supported free software |
| `universe` | Community-maintained free software |
| `restricted` | Proprietary drivers and firmware |
| `multiverse` | Software with legal/licensing restrictions |

### The sources list:

```bash
cat /etc/apt/sources.list
```

**EXPECTED OUTPUT (simplified):**
```
deb http://archive.ubuntu.com/ubuntu jammy main restricted
deb http://archive.ubuntu.com/ubuntu jammy-updates main restricted
deb http://archive.ubuntu.com/ubuntu jammy universe
deb http://archive.ubuntu.com/ubuntu jammy-updates universe
deb http://security.ubuntu.com/ubuntu jammy-security main restricted
deb http://security.ubuntu.com/ubuntu jammy-security universe
```

```bash
# Additional sources in this directory
ls /etc/apt/sources.list.d/
```

---

## Part 2: Updating Package Information — `apt update`

### Command: `apt update`

Refreshes the local package index. This does NOT install or upgrade anything — it only downloads the latest list of available packages and their versions from all configured repositories.

**SYNTAX:**
```bash
sudo apt update
```

**EXPECTED OUTPUT:**
```
Hit:1 http://archive.ubuntu.com/ubuntu jammy InRelease
Get:2 http://archive.ubuntu.com/ubuntu jammy-updates InRelease [119 kB]
Get:3 http://security.ubuntu.com/ubuntu jammy-security InRelease [110 kB]
Get:4 http://archive.ubuntu.com/ubuntu jammy-updates/main amd64 Packages [1,234 kB]
Get:5 http://archive.ubuntu.com/ubuntu jammy-updates/universe amd64 Packages [890 kB]
...
Fetched 4,215 kB in 3s (1,405 kB/s)
Reading package lists... Done
Building dependency tree... Done
Reading state information... Done
45 packages can be upgraded. Run 'apt list --upgradable' to see them.
```

### Check what can be upgraded:

```bash
apt list --upgradable
```

**EXPECTED OUTPUT:**
```
Listing... Done
base-files/jammy-updates 12ubuntu4.5 amd64 [upgradable from: 12ubuntu4.4]
curl/jammy-updates,jammy-security 7.81.0-1ubuntu1.15 amd64 [upgradable from: 7.81.0-1ubuntu1.14]
libcurl4/jammy-updates,jammy-security 7.81.0-1ubuntu1.15 amd64 [upgradable from: 7.81.0-1ubuntu1.14]
...
```

---

## Part 3: Upgrading Packages — `apt upgrade`

### Command: `apt upgrade`

Downloads and installs newer versions of all currently installed packages. It will NEVER remove existing packages.

**SYNTAX:**
```bash
sudo apt upgrade [options]
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-y` | Auto-confirm all prompts |
| `--dry-run` | Show what would happen without doing it |

**Example:**
```bash
sudo apt upgrade -y
```

**EXPECTED OUTPUT:**
```
Reading package lists... Done
Building dependency tree... Done
Calculating upgrade... Done
The following packages will be upgraded:
  base-files curl libcurl4 libssl3 openssl ...
12 upgraded, 0 newly installed, 0 to remove and 0 not upgraded.
Need to get 8,456 kB of archives.
After this operation, 12.3 kB of additional disk space will be used.
Get:1 http://archive.ubuntu.com/ubuntu jammy-updates/main amd64 base-files amd64 12ubuntu4.5 [60.8 kB]
...
Unpacking base-files (12ubuntu4.5) over (12ubuntu4.4) ...
Setting up base-files (12ubuntu4.5) ...
...
Processing triggers for man-db (2.10.2-1) ...
```

### Command: `apt full-upgrade`

Like `upgrade`, but can REMOVE packages if necessary to resolve dependencies. Use when `upgrade` says "held back" packages exist.

```bash
sudo apt full-upgrade -y
```

---

## Part 4: Installing Packages — `apt install`

### Command: `apt install`

**SYNTAX:**
```bash
sudo apt install [options] package_name(s)
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-y` | Auto-confirm |
| `--no-install-recommends` | Skip recommended (optional) packages |
| `--dry-run` | Simulate installation |
| `-f` | Fix broken dependencies |

### Example — Install a single package:

```bash
sudo apt install nginx
```

**EXPECTED OUTPUT:**
```
Reading package lists... Done
Building dependency tree... Done
Reading state information... Done
The following additional packages will be installed:
  libnginx-mod-http-geoip2 libnginx-mod-http-image-filter
  libnginx-mod-http-xslt-filter libnginx-mod-mail libnginx-mod-stream
  libnginx-mod-stream-geoip2 nginx-common nginx-core
Suggested packages:
  fcgiwrap nginx-doc
The following NEW packages will be installed:
  libnginx-mod-http-geoip2 libnginx-mod-http-image-filter
  libnginx-mod-http-xslt-filter libnginx-mod-mail libnginx-mod-stream
  libnginx-mod-stream-geoip2 nginx nginx-common nginx-core
0 upgraded, 9 newly installed, 0 to remove and 0 not upgraded.
Need to get 887 kB of archives.
After this operation, 2,895 kB of additional disk space will be used.
Do you want to continue? [Y/n] Y
...
Setting up nginx (1.18.0-6ubuntu14.4) ...
```

### Example — Install multiple packages:

```bash
sudo apt install -y curl wget git vim htop tree unzip
```

### Example — Install a specific version:

```bash
sudo apt install nginx=1.18.0-6ubuntu14.4
```

### Example — Install without recommended packages (smaller footprint):

```bash
sudo apt install --no-install-recommends package-name
```

---

## Part 5: Searching for Packages — `apt search` and `apt show`

### Command: `apt search`

**SYNTAX:**
```bash
apt search keyword
```

### Example:
```bash
apt search redis-server
```

**EXPECTED OUTPUT:**
```
Sorting... Done
Full Text Search... Done
redis-server/jammy-updates 5:6.0.16-1ubuntu1.1 amd64
  Persistent key-value database with network interface

redis-tools/jammy-updates 5:6.0.16-1ubuntu1.1 amd64
  Persistent key-value database with network interface (client)
```

### Command: `apt show`

Displays detailed information about a package.

**SYNTAX:**
```bash
apt show package_name
```

### Example:
```bash
apt show nginx
```

**EXPECTED OUTPUT:**
```
Package: nginx
Version: 1.18.0-6ubuntu14.4
Priority: optional
Section: web
Maintainer: Ubuntu Developers <ubuntu-devel-discuss@lists.ubuntu.com>
Installed-Size: 47.1 kB
Depends: nginx-core (<< 1.18.0-6ubuntu14.4.1~) | nginx-full (<< ...
...
Description: small, powerful, scalable web/proxy server
 Nginx ("engine X") is a high-performance web and reverse proxy server
```

### Command: `apt list`

```bash
# List all installed packages
apt list --installed 2>/dev/null | head -10

# List all installed packages matching a pattern
apt list --installed 2>/dev/null | grep nginx
```

**EXPECTED OUTPUT:**
```
nginx/jammy-updates,now 1.18.0-6ubuntu14.4 amd64 [installed]
nginx-common/jammy-updates,now 1.18.0-6ubuntu14.4 all [installed]
nginx-core/jammy-updates,now 1.18.0-6ubuntu14.4 amd64 [installed]
```

---

## Part 6: Removing Packages — `apt remove` and `apt purge`

### Command: `apt remove`

Removes the package but keeps configuration files.

**SYNTAX:**
```bash
sudo apt remove package_name
```

### Example:
```bash
sudo apt remove nginx
```

**EXPECTED OUTPUT:**
```
Reading package lists... Done
Building dependency tree... Done
Reading state information... Done
The following packages will be REMOVED:
  nginx nginx-core
0 upgraded, 0 newly installed, 2 to remove and 0 not upgraded.
After this operation, 47.1 kB disk space will be freed.
Do you want to continue? [Y/n] Y
```

### Command: `apt purge`

Removes the package AND its configuration files. Use this for a clean removal.

```bash
sudo apt purge nginx
```

### Command: `apt autoremove`

Removes packages that were installed as dependencies but are no longer needed.

```bash
sudo apt autoremove -y
```

**EXPECTED OUTPUT:**
```
Reading package lists... Done
Building dependency tree... Done
Reading state information... Done
The following packages will be REMOVED:
  libnginx-mod-http-geoip2 libnginx-mod-http-image-filter
  libnginx-mod-http-xslt-filter libnginx-mod-mail libnginx-mod-stream
  libnginx-mod-stream-geoip2 nginx-common
0 upgraded, 0 newly installed, 7 to remove and 0 not upgraded.
After this operation, 2,848 kB disk space will be freed.
```

---

## Part 7: The Low-Level Tool — `dpkg`

### Command: `dpkg`

Debian Package manager — works with individual `.deb` files. No dependency resolution.

**SYNTAX:**
```bash
dpkg [options] package.deb
```

**Common FLAGS:**
| Flag | Purpose |
|------|---------|
| `-i` | Install a .deb file |
| `-r` | Remove a package |
| `-P` | Purge (remove + config) |
| `-l` | List installed packages |
| `-L package` | List files installed by a package |
| `-S file` | Find which package owns a file |
| `-s package` | Show package status |
| `--configure -a` | Fix partially installed packages |

### Example — List installed packages:

```bash
dpkg -l | head -10
```

**EXPECTED OUTPUT:**
```
Desired=Unknown/Install/Remove/Purge/Hold
| Status=Not/Inst/Conf-files/Unpacked/halF-conf/Half-inst/trig-aWait/Trig-pend
|/ Err?=(none)/Reinst-required (Status,Err: uppercase=bad)
||/ Name                     Version                    Architecture Description
+++-========================-==========================-============-==================
ii  adduser                  3.118ubuntu5               all          add and remove users
ii  apt                      2.4.11                     amd64        commandline package manager
ii  apt-transport-https      2.4.11                     all          transitional package
ii  base-files               12ubuntu4.5                amd64        Debian base system misc
ii  base-passwd              3.5.52build1               amd64        Debian base system master pa
```

### Example — Find which package owns a file:

```bash
dpkg -S /usr/bin/git
```

**EXPECTED OUTPUT:**
```
git: /usr/bin/git
```

### Example — List all files installed by a package:

```bash
dpkg -L curl | head -10
```

**EXPECTED OUTPUT:**
```
/.
/usr
/usr/bin
/usr/bin/curl
/usr/share
/usr/share/doc
/usr/share/doc/curl
/usr/share/doc/curl/changelog.Debian.gz
/usr/share/doc/curl/copyright
/usr/share/man
```

### Example — Install a downloaded .deb file:

```bash
# Download a .deb file
wget https://example.com/some-package.deb

# Install it
sudo dpkg -i some-package.deb

# If dependencies are missing, fix them
sudo apt install -f
```

---

## Part 8: Managing Repositories and PPAs

### Adding a PPA (Personal Package Archive)

PPAs provide newer versions of software than the default Ubuntu repositories.

```bash
# Add a PPA
sudo add-apt-repository ppa:ondrej/php
sudo apt update
```

**EXPECTED OUTPUT:**
```
Repository: 'deb https://ppa.launchpadcontent.net/ondrej/php/ubuntu/ jammy main'
Description:
 Co-installable PHP versions: PHP 5.6, PHP 7.x and PHP 8.x...
Adding repository.
Press [ENTER] to continue or Ctrl-c to cancel.
...
```

### Adding a custom repository:

```bash
# Example: Adding the Docker repository

# 1. Add the GPG key
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg

# 2. Add the repository
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list

# 3. Update and install
sudo apt update
sudo apt install docker-ce
```

### Removing a PPA:

```bash
sudo add-apt-repository --remove ppa:ondrej/php
sudo apt update
```

### Listing configured repositories:

```bash
# Main sources
cat /etc/apt/sources.list

# Additional sources
ls /etc/apt/sources.list.d/

# All sources combined
apt-cache policy
```

---

## Part 9: Holding and Pinning Packages

### Holding a package (prevent upgrades):

Sometimes you need to keep a specific version of a package.

```bash
# Hold a package
sudo apt-mark hold nginx
```

**EXPECTED OUTPUT:**
```
nginx set on hold.
```

```bash
# Show held packages
apt-mark showhold
```

**EXPECTED OUTPUT:**
```
nginx
```

```bash
# Unhold a package
sudo apt-mark unhold nginx
```

### Package pinning with `/etc/apt/preferences.d/`:

Create a file like `/etc/apt/preferences.d/nginx`:
```
Package: nginx
Pin: version 1.18.0*
Pin-Priority: 1001
```

This forces nginx to stay at version 1.18.0, even if newer versions are available.

---

## Part 10: APT Cache Management

### Cleaning up cached packages:

```bash
# Show cache size
sudo du -sh /var/cache/apt/archives/
```

**EXPECTED OUTPUT:**
```
156M	/var/cache/apt/archives/
```

```bash
# Remove downloaded .deb files that are no longer needed
sudo apt clean
```

```bash
# Remove only outdated cached files
sudo apt autoclean
```

```bash
# Verify
sudo du -sh /var/cache/apt/archives/
```

**EXPECTED OUTPUT:**
```
12K	/var/cache/apt/archives/
```

---

## Part 11: Practical Package Management

### Checking for security updates:

```bash
# List only security updates
apt list --upgradable 2>/dev/null | grep security
```

### Viewing package change logs:

```bash
apt changelog curl 2>/dev/null | head -20
```

### Finding packages by functionality:

```bash
# What provides a command?
apt-file search /usr/bin/htop
# (Requires: sudo apt install apt-file && sudo apt-file update)
```

### Simulating operations:

```bash
# See what would happen without doing it
sudo apt install --dry-run postgresql
```

**EXPECTED OUTPUT:**
```
NOTE: This is only a simulation!
      apt would install the following packages:
Inst libpq5 (14.10-0ubuntu0.22.04.1 Ubuntu:22.04/jammy-updates [amd64])
Inst postgresql-client-common (238 Ubuntu:22.04/jammy [all])
Inst postgresql-client-14 (14.10-0ubuntu0.22.04.1 Ubuntu:22.04/jammy-updates [amd64])
Inst postgresql-common (238 Ubuntu:22.04/jammy [all])
Inst postgresql-14 (14.10-0ubuntu0.22.04.1 Ubuntu:22.04/jammy-updates [amd64])
Inst postgresql (14+238 Ubuntu:22.04/jammy [all])
Conf libpq5 (14.10-0ubuntu0.22.04.1 Ubuntu:22.04/jammy-updates [amd64])
...
```

### Complete system update one-liner:

```bash
sudo apt update && sudo apt upgrade -y && sudo apt autoremove -y && sudo apt clean
```

---

## Part 12: Troubleshooting APT

### Fix broken packages:

```bash
sudo apt --fix-broken install
# or
sudo dpkg --configure -a
```

### Lock file issues:

If you see "Could not get lock /var/lib/dpkg/lock-frontend":

```bash
# Check if another apt process is running
ps aux | grep -i apt

# If no legitimate process, remove the lock
sudo rm /var/lib/dpkg/lock-frontend
sudo rm /var/lib/apt/lists/lock
sudo dpkg --configure -a
```

### Repository key issues:

```bash
# If you get GPG key errors
sudo apt-key list    # Check current keys
# Modern approach: use /usr/share/keyrings/ for new repos
```

---

## Key Takeaways

1. `apt update` refreshes the package index (what is available); `apt upgrade` actually installs newer versions — always run update before upgrade.
2. `apt install` resolves dependencies automatically, while `dpkg -i` does not — use apt whenever possible.
3. `apt remove` keeps config files; `apt purge` removes everything — use purge for a clean uninstall.
4. `apt autoremove` cleans up orphaned dependencies — run it after removing packages to free disk space.
5. `dpkg -S file` finds which package owns a file; `dpkg -L package` lists all files a package installed — essential for debugging.
6. PPAs provide newer software versions but are third-party — evaluate trustworthiness before adding them.
7. `apt-mark hold` prevents a package from being upgraded — use this when you need version stability.
8. Always use `--dry-run` to simulate operations before running them on production servers.
9. The APT cache in `/var/cache/apt/archives/` can grow large; clean it regularly with `apt clean`.
10. The one-liner `sudo apt update && sudo apt upgrade -y && sudo apt autoremove -y` is the standard maintenance command for keeping servers up to date.
