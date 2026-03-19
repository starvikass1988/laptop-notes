# Recording Guide: Lesson 37 - PostgreSQL on Linux

## Total Estimated Time: 55-65 minutes

---

## Segment 1: Introduction and Story (5 minutes)

### What to Show
- Display the PostgreSQL architecture diagram
- Show the Government Records Office story on screen

### What to Explain
- What PostgreSQL is and why it is the most popular open-source RDBMS
- Who uses it: Instagram, Spotify, Apple, NASA
- Tell the Government Records Office story
- Map the analogy: building=server, front desk=psql, guard=pg_hba.conf, archive=pg_dump
- What we will cover today: install, configure, create DBs/users, backups

### Talking Points
- "Almost every web app you deploy needs a database"
- "PostgreSQL is the default choice for serious applications"
- "The most critical DevOps skill with databases: reliable backups"

---

## Segment 2: Installation (5 minutes)

### What to Show
- Install PostgreSQL on Ubuntu
- Verify it is running
- Show the key file locations

### What to Explain
- The postgres system user created during installation
- The default database cluster structure
- Key directories: /etc/postgresql/, /var/lib/postgresql/, /var/log/postgresql/
- The two configuration files: postgresql.conf and pg_hba.conf

### Demo Steps
1. `sudo apt update && sudo apt install postgresql postgresql-contrib -y`
2. `sudo systemctl status postgresql`
3. `psql --version`
4. `ls /etc/postgresql/16/main/` - show config files
5. Briefly explain each file's purpose

---

## Segment 3: Connecting with psql (8 minutes)

### What to Show
- Switch to postgres user and open psql
- Demonstrate key meta-commands
- Show the psql interface

### What to Explain
- Why we use `sudo -u postgres psql` (peer authentication)
- The difference between SQL commands (end with ;) and meta-commands (start with \)
- Walk through essential meta-commands: \l, \dt, \du, \c, \q
- How to get help: \? and \h

### Demo Steps
1. `sudo -u postgres psql`
2. Show the prompt: `postgres=#`
3. `\l` - list databases
4. `\du` - list users
5. `\conninfo` - show connection info
6. `\?` - show meta-commands (briefly)
7. `\q` - quit
8. Show one-liner: `sudo -u postgres psql -c "SELECT version();"`

---

## Segment 4: Creating Databases and Users (12 minutes)

### What to Show
- Create a user with password
- Create a database owned by that user
- Grant privileges
- Create tables and insert data
- Create a read-only user

### What to Explain
- Why you never use the postgres superuser for applications
- The principle of least privilege for database users
- CREATE USER vs CREATE ROLE (USER = ROLE with LOGIN)
- GRANT syntax and what each privilege means
- The difference between database-level and table-level grants
- ALTER DEFAULT PRIVILEGES for future tables

### Demo Steps
1. `CREATE USER appuser WITH PASSWORD 'secure_pass';`
2. `CREATE DATABASE myapp OWNER appuser;`
3. `\c myapp` - connect to the new database
4. Create the users and orders tables
5. Insert sample data
6. Query with JOIN to show it works
7. Create a read-only user
8. Grant SELECT only on all tables
9. Test: connect as read-only user, SELECT works, INSERT fails
10. `\du` - show all users and their attributes

---

## Segment 5: pg_hba.conf (10 minutes)

### What to Show
- Open pg_hba.conf and walk through it line by line
- Explain the default configuration
- Add custom rules
- Reload and test

### What to Explain
- What HBA stands for (Host-Based Authentication)
- The format: TYPE DATABASE USER ADDRESS METHOD
- Each authentication method: peer, scram-sha-256, md5, trust, reject
- Why trust should NEVER be used in production
- How rules are evaluated top-to-bottom (first match wins)
- The difference between local (Unix socket) and host (TCP/IP)

### Demo Steps
1. `sudo cat /etc/postgresql/16/main/pg_hba.conf`
2. Explain each default line
3. Add a rule for appuser from localhost
4. Add a rule to allow a specific IP range
5. Add a reject-all rule at the bottom
6. `sudo systemctl reload postgresql`
7. Test: connect as appuser - should work
8. Test: connect from a different context - should be denied

---

## Segment 6: Backups with pg_dump (10 minutes)

### What to Show
- Create a plain SQL backup
- Create a custom format backup
- Show the difference in file sizes
- Restore from a backup
- Show the automated backup script

### What to Explain
- Why backups are the most critical DBA responsibility
- Plain format: human-readable SQL, good for small databases
- Custom format: compressed, supports parallel restore, recommended
- pg_dumpall for complete backups including roles
- The automated backup script with retention

### Demo Steps
1. `sudo -u postgres pg_dump myapp > /tmp/myapp.sql`
2. `head -30 /tmp/myapp.sql` - show the SQL content
3. `sudo -u postgres pg_dump -F c myapp > /tmp/myapp.dump`
4. Compare sizes: `ls -lh /tmp/myapp.*`
5. Drop a table: `DROP TABLE orders;`
6. Restore: `sudo -u postgres pg_restore -d myapp /tmp/myapp.dump`
7. Verify data is back: `SELECT * FROM orders;`
8. Show the automated backup script
9. Add to crontab for daily execution

---

## Segment 7: Restoring from Backup (5 minutes)

### What to Show
- Restore from plain SQL backup
- Restore from custom format
- Restore a specific table only
- List contents of a backup without restoring

### What to Explain
- The difference between psql (for plain SQL) and pg_restore (for custom format)
- The --clean flag for dropping existing objects before restore
- How to restore only specific tables
- Using pg_restore -l to list backup contents

### Demo Steps
1. `sudo -u postgres pg_restore -l /tmp/myapp.dump` - list contents
2. Drop the database: `DROP DATABASE myapp;`
3. Recreate: `CREATE DATABASE myapp;`
4. Restore: `sudo -u postgres pg_restore -d myapp /tmp/myapp.dump`
5. Verify: connect and check tables and data
6. Show restoring a single table with `-t users`

---

## Segment 8: Administrative Queries and Wrap-Up (5 minutes)

### What to Show
- Run the administrative queries from the lesson
- Show database sizes, active connections, long queries

### What to Explain
- How to check database and table sizes
- How to see active connections
- How to find and kill long-running queries
- Monitoring is essential for production databases

### Demo Steps
1. Run the database size query
2. Run the table size query
3. Run the active connections query
4. Show pg_stat_activity
5. Quick recap of everything covered

### Homework
- Install PostgreSQL on a personal VPS
- Create a database for a web application
- Set up daily automated backups with the script
- Test restoring from a backup

---

## Technical Setup Notes

- Use a fresh Ubuntu server with PostgreSQL not yet installed
- Have a second terminal ready for testing connections
- Prepare sample SQL data to avoid typing during recording
- Make sure the system has at least 1GB RAM for PostgreSQL defaults
- Have the backup script ready to paste (but explain it line by line)

## Common Recording Mistakes to Avoid

- Remember to switch to postgres user before running psql
- Do not forget the semicolon at the end of SQL statements
- When editing pg_hba.conf, emphasize the top-to-bottom evaluation order
- Always reload after pg_hba.conf changes (not restart)
- Always restart after postgresql.conf listen_addresses changes
- Test the backup by actually restoring it - students need to see the full cycle
- Do not rush through pg_hba.conf - it is the most confusing part for beginners
