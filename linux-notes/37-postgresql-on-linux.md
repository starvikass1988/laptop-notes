# Lesson 37: PostgreSQL on Linux

## Topic
Installing PostgreSQL, using psql, creating databases and users, configuring pg_hba.conf for authentication, performing backups with pg_dump, and scheduling automated backups.

---

## WHY THIS MATTERS

Almost every web application needs a database. PostgreSQL is the most advanced open-source relational database, used by companies like Apple, Instagram, Spotify, and NASA. If you are deploying web applications on Linux, you will install and manage PostgreSQL.

As a DevOps engineer, you need to know how to install it, create databases and users, configure access control, and most critically, set up reliable backups. A server without backups is a server waiting to lose data. This lesson covers the full lifecycle: installation, configuration, daily operations, and backup strategy.

---

## Story: The Government Records Office

Think of a government records office in a large city. The office stores millions of records: birth certificates, property deeds, tax records, court filings.

**The building is PostgreSQL** -- the database server itself. It is a secure, purpose-built facility designed to store and retrieve information reliably.

**The front desk is psql** -- the command-line interface. When a citizen comes in with a request ("I need a copy of my birth certificate"), the front desk clerk processes the request and retrieves the document.

**pg_hba.conf is the security guard at the entrance**. Before anyone is allowed in, the guard checks: Who are you? Where are you coming from? Do you have the right credentials? The guard has a list of rules: "Government employees with ID badge can enter through the main door. Citizens with appointment can enter through the public counter. Everyone else is denied."

**pg_dump is the microfilm archival system**. Every night, a copy of all records is made and stored in a separate vault. If the building burns down, the records can be restored from the archive.

Without the records office, the government cannot function. Without PostgreSQL, your application cannot function. And without backups, one disaster destroys everything.

---

## PostgreSQL Architecture

```mermaid
graph TD
    A[Client Application] --> B[psql / Application Driver]
    B --> C[pg_hba.conf<br/>Authentication Check]
    C -->|Allowed| D[PostgreSQL Server]
    C -->|Denied| E[Connection Refused]

    D --> F[Database Cluster]
    F --> G[Database: myapp]
    F --> H[Database: analytics]
    F --> I[Database: postgres]

    G --> G1[Schema: public]
    G1 --> G2[Table: users]
    G1 --> G3[Table: orders]
    G1 --> G4[Table: products]

    J[pg_dump] --> G
    J --> K[Backup File<br/>.sql / .dump]

    style A fill:#3498db,stroke:#2980b9,color:#fff
    style C fill:#e74c3c,stroke:#c0392b,color:#fff
    style D fill:#2ecc71,stroke:#27ae60,color:#fff
    style F fill:#9b59b6,stroke:#8e44ad,color:#fff
    style K fill:#f39c12,stroke:#e67e22,color:#fff
```

---

## Installing PostgreSQL

### On Ubuntu/Debian

```bash
# Update packages
sudo apt update

# Install PostgreSQL and common tools
sudo apt install postgresql postgresql-contrib -y

# Start and enable the service
sudo systemctl start postgresql
sudo systemctl enable postgresql

# Verify installation
sudo systemctl status postgresql

# Check version
psql --version
```

#### OUTPUT (psql --version)

```
psql (PostgreSQL) 16.2 (Ubuntu 16.2-1ubuntu4)
```

#### OUTPUT (systemctl status postgresql)

```
● postgresql.service - PostgreSQL RDBMS
     Loaded: loaded (/lib/systemd/system/postgresql.service; enabled)
     Active: active (exited) since Wed 2026-03-19 10:00:00 UTC
   Main PID: 1234 (code=exited, status=0/SUCCESS)
        CPU: 25ms

Mar 19 10:00:00 server systemd[1]: Starting PostgreSQL RDBMS...
Mar 19 10:00:00 server systemd[1]: Finished PostgreSQL RDBMS.
```

### Key Directories

| Path | Purpose |
|------|---------|
| `/etc/postgresql/16/main/` | Configuration files |
| `/etc/postgresql/16/main/postgresql.conf` | Main config (port, memory, logging) |
| `/etc/postgresql/16/main/pg_hba.conf` | Client authentication rules |
| `/var/lib/postgresql/16/main/` | Data directory |
| `/var/log/postgresql/` | Log files |

---

## Connecting with psql

### Switch to the postgres User

PostgreSQL creates a system user called `postgres` during installation. This user has full administrative access.

```bash
# Switch to the postgres user
sudo -i -u postgres

# Open the PostgreSQL shell
psql
```

### Or in One Command

```bash
sudo -u postgres psql
```

#### OUTPUT

```
psql (16.2 (Ubuntu 16.2-1ubuntu4))
Type "help" for help.

postgres=#
```

### SYNTAX

```
psql [options] [dbname [username]]
```

### FLAGS

| Flag | Description |
|------|-------------|
| `-U username` | Connect as this user |
| `-d database` | Connect to this database |
| `-h host` | Database server host |
| `-p port` | Database server port (default: 5432) |
| `-c "command"` | Execute a single SQL command |
| `-f file.sql` | Execute commands from a file |
| `-l` | List all databases |
| `-W` | Prompt for password |

### psql Meta-Commands

| Command | Description |
|---------|-------------|
| `\l` | List all databases |
| `\c dbname` | Connect to a database |
| `\dt` | List tables in current database |
| `\d tablename` | Describe a table (columns, types) |
| `\du` | List all roles/users |
| `\dn` | List schemas |
| `\di` | List indexes |
| `\df` | List functions |
| `\x` | Toggle expanded output |
| `\timing` | Toggle query timing |
| `\q` | Quit psql |
| `\?` | Help on meta-commands |
| `\h SQL_COMMAND` | Help on SQL commands |
| `\conninfo` | Show current connection info |
| `\i file.sql` | Execute commands from file |

---

## Creating Databases and Users

### Create a User (Role)

```sql
-- Create a user with a password
CREATE USER appuser WITH PASSWORD 'secure_password_here';

-- Create a user with specific privileges
CREATE USER readonly_user WITH PASSWORD 'readonly_pass' NOSUPERUSER NOCREATEDB NOCREATEROLE;

-- Create a superuser (use sparingly!)
CREATE USER admin WITH PASSWORD 'admin_pass' SUPERUSER;
```

### SYNTAX

```sql
CREATE USER <name> WITH <options>;
```

### User Options

| Option | Description |
|--------|-------------|
| `PASSWORD 'pass'` | Set the user password |
| `SUPERUSER` / `NOSUPERUSER` | Full admin privileges |
| `CREATEDB` / `NOCREATEDB` | Can create databases |
| `CREATEROLE` / `NOCREATEROLE` | Can create other users |
| `LOGIN` / `NOLOGIN` | Can log in (default: LOGIN) |
| `VALID UNTIL 'date'` | Password expiry date |
| `CONNECTION LIMIT N` | Max concurrent connections |

### Create a Database

```sql
-- Create a database
CREATE DATABASE myapp;

-- Create a database with a specific owner
CREATE DATABASE myapp OWNER appuser;

-- Create with specific encoding
CREATE DATABASE myapp
    OWNER appuser
    ENCODING 'UTF8'
    LC_COLLATE 'en_US.UTF-8'
    LC_CTYPE 'en_US.UTF-8'
    TEMPLATE template0;
```

### Grant Privileges

```sql
-- Grant all privileges on a database
GRANT ALL PRIVILEGES ON DATABASE myapp TO appuser;

-- Connect to the database first
\c myapp

-- Grant usage on schema
GRANT USAGE ON SCHEMA public TO appuser;

-- Grant all privileges on all tables
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO appuser;

-- Grant read-only access
GRANT CONNECT ON DATABASE myapp TO readonly_user;
GRANT USAGE ON SCHEMA public TO readonly_user;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO readonly_user;

-- Make grants apply to future tables too
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO readonly_user;
```

### Verify

```sql
-- List all databases
\l

-- List all users/roles
\du

-- Show grants on current database
\dp
```

#### OUTPUT (\l)

```
                                  List of databases
   Name    |  Owner   | Encoding |   Collate   |    Ctype    |   Access privileges
-----------+----------+----------+-------------+-------------+-----------------------
 myapp     | appuser  | UTF8     | en_US.UTF-8 | en_US.UTF-8 | =Tc/appuser          +
           |          |          |             |             | appuser=CTc/appuser
 postgres  | postgres | UTF8     | en_US.UTF-8 | en_US.UTF-8 |
 template0 | postgres | UTF8     | en_US.UTF-8 | en_US.UTF-8 | =c/postgres          +
           |          |          |             |             | postgres=CTc/postgres
 template1 | postgres | UTF8     | en_US.UTF-8 | en_US.UTF-8 | =c/postgres          +
           |          |          |             |             | postgres=CTc/postgres
```

---

## Configuring pg_hba.conf

### What is pg_hba.conf?

HBA stands for Host-Based Authentication. This file controls WHO can connect, FROM WHERE, to WHICH database, using WHAT authentication method.

```bash
sudo nano /etc/postgresql/16/main/pg_hba.conf
```

### Format

```
TYPE    DATABASE    USER        ADDRESS         METHOD
```

### Fields

| Field | Values | Description |
|-------|--------|-------------|
| TYPE | `local`, `host`, `hostssl` | Connection type |
| DATABASE | `all`, `dbname`, `replication` | Which database(s) |
| USER | `all`, `username`, `+groupname` | Which user(s) |
| ADDRESS | `127.0.0.1/32`, `10.0.0.0/8`, `all` | Client IP range (not for local) |
| METHOD | `peer`, `md5`, `scram-sha-256`, `trust`, `reject` | How to authenticate |

### Authentication Methods

| Method | Description | Use Case |
|--------|-------------|----------|
| `peer` | System username must match DB username | Local connections by postgres user |
| `md5` | Password authentication (MD5 hash) | Remote connections (legacy) |
| `scram-sha-256` | Password authentication (strongest) | Remote connections (recommended) |
| `trust` | No authentication required | Development only, NEVER production |
| `reject` | Always reject connection | Block specific users/networks |
| `cert` | SSL client certificate required | High security environments |

### Example Configuration

```
# TYPE    DATABASE    USER        ADDRESS         METHOD

# Local connections (Unix socket)
local   all         postgres                    peer
local   all         all                         scram-sha-256

# IPv4 local connections (from the server itself)
host    all         all         127.0.0.1/32    scram-sha-256

# Allow app server to connect to myapp database
host    myapp       appuser     10.0.1.0/24     scram-sha-256

# Allow monitoring from specific IP
host    all         monitoring  10.0.0.50/32    scram-sha-256

# Reject everything else
host    all         all         0.0.0.0/0       reject
```

### Apply Changes

```bash
# Reload PostgreSQL (no restart needed for pg_hba.conf changes)
sudo systemctl reload postgresql

# Or from within psql
SELECT pg_reload_conf();
```

---

## postgresql.conf Key Settings

```bash
sudo nano /etc/postgresql/16/main/postgresql.conf
```

### Important Settings

```ini
# ─── Connection Settings ────────────────────────────────────────────────────
listen_addresses = 'localhost'          # Change to '*' to allow remote connections
port = 5432                             # Default port

# ─── Memory Settings ────────────────────────────────────────────────────────
shared_buffers = 256MB                  # 25% of total RAM (for dedicated DB server)
effective_cache_size = 768MB            # 75% of total RAM
work_mem = 16MB                         # Per-operation memory (sorts, hashes)
maintenance_work_mem = 128MB            # For VACUUM, CREATE INDEX

# ─── Write-Ahead Log ────────────────────────────────────────────────────────
wal_level = replica                     # Enable replication
max_wal_size = 1GB

# ─── Logging ────────────────────────────────────────────────────────────────
logging_collector = on
log_directory = '/var/log/postgresql'
log_filename = 'postgresql-%Y-%m-%d.log'
log_min_duration_statement = 1000       # Log queries taking > 1 second
log_connections = on
log_disconnections = on
```

### Allow Remote Connections

```bash
# 1. Edit postgresql.conf
listen_addresses = '*'    # or specific IP

# 2. Add rule to pg_hba.conf
host    myapp    appuser    10.0.0.0/8    scram-sha-256

# 3. Open firewall port
sudo ufw allow from 10.0.0.0/8 to any port 5432

# 4. Restart PostgreSQL (listen_addresses requires restart)
sudo systemctl restart postgresql
```

---

## Basic SQL Operations

### Create a Table

```sql
-- Connect to your database
\c myapp

-- Create a table
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create another table with a foreign key
CREATE TABLE orders (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id),
    amount DECIMAL(10, 2) NOT NULL,
    status VARCHAR(20) DEFAULT 'pending',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Insert data
INSERT INTO users (username, email) VALUES
    ('alice', 'alice@example.com'),
    ('bob', 'bob@example.com'),
    ('charlie', 'charlie@example.com');

INSERT INTO orders (user_id, amount, status) VALUES
    (1, 99.99, 'completed'),
    (1, 49.50, 'pending'),
    (2, 199.00, 'completed');

-- Query data
SELECT u.username, o.amount, o.status
FROM users u
JOIN orders o ON u.id = o.user_id
ORDER BY o.amount DESC;
```

---

## Backups with pg_dump

### SYNTAX

```
pg_dump [options] [dbname]
```

### FLAGS

| Flag | Description |
|------|-------------|
| `-U username` | Connect as this user |
| `-h host` | Database host |
| `-p port` | Database port |
| `-F format` | Output format: `p` (plain SQL), `c` (custom), `d` (directory), `t` (tar) |
| `-f filename` | Output file |
| `-t tablename` | Dump only this table |
| `-n schema` | Dump only this schema |
| `--data-only` | Dump data only (no DDL) |
| `--schema-only` | Dump DDL only (no data) |
| `-j N` | Parallel dump with N workers (directory format only) |
| `--clean` | Add DROP statements before CREATE |
| `--if-exists` | Add IF EXISTS to DROP statements |
| `--no-owner` | Do not output ownership commands |
| `-v` | Verbose mode |

### Basic Backups

```bash
# Plain SQL dump (human-readable)
sudo -u postgres pg_dump myapp > /tmp/myapp_backup.sql

# Custom format (compressed, supports parallel restore)
sudo -u postgres pg_dump -F c myapp > /tmp/myapp_backup.dump

# Directory format (parallel dump)
sudo -u postgres pg_dump -F d -j 4 myapp -f /tmp/myapp_backup_dir/

# Schema only (structure, no data)
sudo -u postgres pg_dump --schema-only myapp > /tmp/myapp_schema.sql

# Data only
sudo -u postgres pg_dump --data-only myapp > /tmp/myapp_data.sql

# Specific table
sudo -u postgres pg_dump -t users myapp > /tmp/users_backup.sql

# All databases
sudo -u postgres pg_dumpall > /tmp/all_databases.sql
```

### OUTPUT (pg_dump plain format, excerpt)

```sql
--
-- PostgreSQL database dump
--

SET statement_timeout = 0;
SET client_encoding = 'UTF8';

CREATE TABLE public.users (
    id integer NOT NULL,
    username character varying(50) NOT NULL,
    email character varying(100) NOT NULL,
    created_at timestamp with time zone DEFAULT now()
);

COPY public.users (id, username, email, created_at) FROM stdin;
1	alice	alice@example.com	2026-03-19 10:00:00+00
2	bob	bob@example.com	2026-03-19 10:00:01+00
3	charlie	charlie@example.com	2026-03-19 10:00:02+00
\.
```

---

## Restoring from Backups

### Restore Commands

```bash
# Restore from plain SQL file
sudo -u postgres psql myapp < /tmp/myapp_backup.sql

# Restore from custom format
sudo -u postgres pg_restore -d myapp /tmp/myapp_backup.dump

# Restore from custom format (create database)
sudo -u postgres pg_restore -C -d postgres /tmp/myapp_backup.dump

# Restore specific table from custom format
sudo -u postgres pg_restore -t users -d myapp /tmp/myapp_backup.dump

# Restore with clean (drop existing objects first)
sudo -u postgres pg_restore --clean --if-exists -d myapp /tmp/myapp_backup.dump

# Parallel restore (directory format)
sudo -u postgres pg_restore -j 4 -d myapp /tmp/myapp_backup_dir/
```

### SYNTAX

```
pg_restore [options] [filename]
```

### FLAGS

| Flag | Description |
|------|-------------|
| `-d dbname` | Restore into this database |
| `-C` | Create the database before restoring |
| `-j N` | Parallel restore with N workers |
| `--clean` | Drop objects before creating |
| `--if-exists` | Do not error if objects do not exist |
| `-t tablename` | Restore only this table |
| `-n schema` | Restore only this schema |
| `-v` | Verbose mode |
| `--no-owner` | Do not restore ownership |
| `-l` | List contents of the backup (do not restore) |

---

## Automated Backup Script

```bash
#!/bin/bash
# =============================================================================
# pg-backup.sh - Automated PostgreSQL Backup Script
# =============================================================================

set -euo pipefail

# Configuration
BACKUP_DIR="/var/backups/postgresql"
DB_NAME="${1:-myapp}"
RETENTION_DAYS=7
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
BACKUP_FILE="${BACKUP_DIR}/${DB_NAME}_${TIMESTAMP}.dump"
LOG_FILE="${BACKUP_DIR}/backup.log"

# Create backup directory
mkdir -p "$BACKUP_DIR"

# Log function
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# Create backup
log "Starting backup of database: $DB_NAME"

sudo -u postgres pg_dump -F c -v "$DB_NAME" -f "$BACKUP_FILE" 2>> "$LOG_FILE"

if [ $? -eq 0 ]; then
    BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
    log "Backup completed successfully: $BACKUP_FILE ($BACKUP_SIZE)"
else
    log "ERROR: Backup failed for $DB_NAME"
    exit 1
fi

# Remove old backups
log "Removing backups older than $RETENTION_DAYS days..."
find "$BACKUP_DIR" -name "${DB_NAME}_*.dump" -mtime +"$RETENTION_DAYS" -delete

# Count remaining backups
REMAINING=$(find "$BACKUP_DIR" -name "${DB_NAME}_*.dump" | wc -l)
log "Backup complete. $REMAINING backup(s) retained."
log "---"
```

### Schedule with Cron

```bash
# Edit crontab
sudo crontab -e

# Add daily backup at 2 AM
0 2 * * * /home/user/scripts/pg-backup.sh myapp >> /var/log/pg-backup-cron.log 2>&1
```

---

## Useful Administrative Queries

```sql
-- Database sizes
SELECT datname, pg_size_pretty(pg_database_size(datname))
FROM pg_database
ORDER BY pg_database_size(datname) DESC;

-- Table sizes
SELECT tablename,
       pg_size_pretty(pg_total_relation_size(tablename::regclass)) AS total_size
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY pg_total_relation_size(tablename::regclass) DESC;

-- Active connections
SELECT datname, usename, client_addr, state, query
FROM pg_stat_activity
WHERE state IS NOT NULL;

-- Kill a specific connection
SELECT pg_terminate_backend(pid)
FROM pg_stat_activity
WHERE datname = 'myapp' AND pid != pg_backend_pid();

-- Check for long-running queries
SELECT pid, now() - pg_stat_activity.query_start AS duration, query
FROM pg_stat_activity
WHERE (now() - pg_stat_activity.query_start) > interval '5 minutes';
```

---

## Key Takeaways

1. **PostgreSQL uses a client-server model**. The server manages the data, and clients (psql, your application) connect through authentication (pg_hba.conf).

2. **Always create application-specific users**. Never let your application connect as the postgres superuser. Create a user with only the privileges it needs.

3. **pg_hba.conf is your access control list**. It determines who can connect, from where, and how. Review it carefully and deny by default.

4. **Use scram-sha-256 for password authentication**, not md5. It is more secure and is the default in newer versions.

5. **Back up daily with pg_dump**. Use custom format (-F c) for compressed backups that support parallel restore. Automate it with cron.

6. **Test your backups by restoring them**. A backup you have never restored is a backup you do not have. Schedule periodic restore tests.

7. **pg_dumpall captures roles and global objects** that pg_dump misses. Include it in your backup strategy for complete recovery.

8. **Listen on localhost by default**. Only open PostgreSQL to remote connections when necessary, and restrict by IP in pg_hba.conf and the firewall.

9. **Monitor your database**: check active connections, long-running queries, and database sizes regularly. Problems caught early are easier to fix.

10. **Separate configuration changes**: pg_hba.conf and postgresql.conf changes need different reload/restart actions. pg_hba.conf needs only a reload; listen_addresses needs a full restart.
