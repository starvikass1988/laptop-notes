# Recording Guide: Lesson 33 - Nginx Installation and Configuration

## Total Estimated Time: 50-60 minutes

---

## Segment 1: Introduction and Story (5 minutes)

### What to Show
- Display the Nginx request routing Mermaid diagram
- Show the "Traffic Police" analogy on screen

### What to Explain
- What Nginx is: a web server, reverse proxy, and load balancer
- Why Nginx over Apache: event-driven vs thread-per-connection
- Tell the Traffic Police at a Busy Intersection story
- Preview what we will cover: install, configure, serve static files, error pages

### Talking Points
- "Nearly every web application you deploy will sit behind Nginx"
- Nginx handles 30%+ of all web traffic globally
- Pronounced "engine-x," not "n-ginx"

---

## Segment 2: Installation and File Structure (8 minutes)

### What to Show
- Install Nginx on a fresh Ubuntu server
- Verify it is running with `systemctl status nginx`
- Open browser and show the default welcome page
- Walk through the directory structure: `/etc/nginx/`, `/var/log/nginx/`, `/var/www/`

### What to Explain
- The master/worker process model (show with `ps aux | grep nginx`)
- The file structure diagram: nginx.conf, sites-available, sites-enabled
- Why sites-available and sites-enabled are separate (symlink pattern)
- Where logs live and what they contain

### Demo Steps
1. `sudo apt update && sudo apt install nginx -y`
2. `sudo systemctl status nginx`
3. `curl http://localhost` - show default page
4. Open in browser if available
5. `ls -la /etc/nginx/`
6. `ls -la /etc/nginx/sites-available/`
7. `ls -la /etc/nginx/sites-enabled/`
8. Show the symlink: `default -> ../sites-available/default`

---

## Segment 3: Understanding nginx.conf (10 minutes)

### What to Show
- Open `/etc/nginx/nginx.conf` and walk through every section
- Show the configuration hierarchy diagram
- Highlight the key directives

### What to Explain
- Main context: user, worker_processes, pid
- Events context: worker_connections (how many clients per worker)
- HTTP context: sendfile, gzip, keepalive, server_tokens
- The `include` directives that pull in site configurations
- Why `worker_processes auto` is recommended (one per CPU core)
- What `server_tokens off` does (hide version from attackers)

### Demo Steps
1. `sudo nano /etc/nginx/nginx.conf`
2. Walk through each section top to bottom
3. Explain `worker_processes auto` - show `nproc` output
4. Explain gzip settings
5. Show the include lines at the bottom

---

## Segment 4: Creating Server Blocks (12 minutes)

### What to Show
- Create a new server block for a site
- Create the document root and sample HTML
- Enable the site with a symlink
- Test and reload Nginx
- Show the site working

### What to Explain
- Server blocks = virtual hosts (one server, multiple sites)
- The `server_name` directive matches incoming domain names
- The `root` directive sets where files are served from
- The `try_files` directive and how it resolves requests
- Why we use `nginx -t` before every reload

### Demo Steps
1. `sudo nano /etc/nginx/sites-available/mysite.com`
2. Write the server block step by step (not all at once)
3. Create document root: `sudo mkdir -p /var/www/mysite.com/html`
4. Create a simple index.html
5. Set permissions: `sudo chown -R www-data:www-data /var/www/mysite.com`
6. Enable: `sudo ln -s /etc/nginx/sites-available/mysite.com /etc/nginx/sites-enabled/`
7. Test: `sudo nginx -t`
8. Reload: `sudo systemctl reload nginx`
9. Test with curl or browser (use /etc/hosts for local testing)

---

## Segment 5: Location Blocks and Matching (8 minutes)

### What to Show
- Add different location blocks to the server configuration
- Show the match priority table
- Test each location with curl

### What to Explain
- The six types of location matching (exact, prefix, regex, etc.)
- Priority order: `=` > `^~` > `~` > `~*` > prefix > `/`
- Why understanding priority matters (common source of bugs)
- The `try_files` directive in depth
- How to use `alias` vs `root` (common confusion point)

### Demo Steps
1. Add multiple location blocks to the config
2. Create files at different paths
3. Test each location with `curl -v http://localhost/path`
4. Show which location block handles each request
5. Demonstrate the priority: exact match wins over regex

---

## Segment 6: Custom Error Pages (5 minutes)

### What to Show
- Create custom 404 and 500 error pages
- Configure them in the server block
- Trigger errors and show the custom pages

### What to Explain
- Why custom error pages matter for user experience
- The `internal` directive prevents users from accessing error pages directly
- How `error_page` maps status codes to files
- Grouping error codes: `error_page 500 502 503 504 /50x.html`

### Demo Steps
1. Create `/var/www/mysite.com/html/404.html` with styled content
2. Create `/var/www/mysite.com/html/50x.html`
3. Add `error_page` directives to the server block
4. Reload Nginx
5. Request a non-existent page, show the custom 404
6. Show that `/404.html` directly returns 404 too (internal directive)

---

## Segment 7: Multiple Sites and Default Server (7 minutes)

### What to Show
- Set up a second server block for a different domain
- Configure a default catch-all server block
- Show both sites working independently

### What to Explain
- How Nginx decides which server block handles a request
- The `default_server` flag
- Using `server_name _` as a catch-all
- Returning 444 to drop unmatched connections
- How to test multiple domains locally with `/etc/hosts`

### Demo Steps
1. Create a second site configuration
2. Set up the default catch-all server block
3. Edit `/etc/hosts` to test both domains locally
4. `curl -H "Host: site1.com" http://localhost` - show site 1
5. `curl -H "Host: site2.com" http://localhost` - show site 2
6. `curl http://server-ip` - show default server response

---

## Segment 8: Testing and Debugging (3 minutes)

### What to Show
- Common error messages and how to fix them
- Log files: access.log and error.log

### What to Explain
- Always run `nginx -t` before reloading
- How to read error messages in error.log
- Permission denied: wrong ownership on web files
- Conflicting server names: duplicate configs
- Quick tip: `nginx -T` dumps the entire merged config

### Demo Steps
1. Introduce a deliberate error in config, show `nginx -t` catch it
2. Fix the error
3. `sudo tail -f /var/log/nginx/access.log` - make a request, see it logged
4. `sudo tail -f /var/log/nginx/error.log` - request non-existent file

---

## Segment 9: Wrap-Up (2 minutes)

### What to Show
- Display the key takeaways on screen
- Quick summary of commands

### What to Explain
- Nginx is the gateway to your application
- Always: test config, set proper permissions, use security headers
- Next lesson: Nginx as a reverse proxy (proxying to backend applications)

---

## Technical Setup Notes

- Use a fresh Ubuntu server with no web server installed
- Have a domain name pointed at the server, or use `/etc/hosts` for testing
- Prepare sample HTML/CSS files in advance to avoid typing during recording
- Have two browser tabs ready: one for each virtual host
- Install `curl` if not already present

## Common Recording Mistakes to Avoid

- Do not skip the `nginx -t` step before reloading
- Always show the output of commands, do not just run them
- When editing config files, point out the semicolons (missing semicolons are the #1 Nginx config error)
- Pause after each server block directive to explain what it does
- Remember to set file permissions on the document root
