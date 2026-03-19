# Recording Guide: Lesson 35 - Lab: Deploy a Static Site with Nginx

## Total Estimated Time: 40-50 minutes

---

## Segment 1: Lab Introduction (3 minutes)

### What to Show
- Display the lab overview diagram
- Show the projects/static-site/ directory structure

### What to Explain
- This is a hands-on lab combining everything from Lessons 33 and 34
- We will deploy a real static site from scratch
- The goal: a production-ready deployment with compression, caching, security headers, and custom error pages

### Talking Points
- "This is the most common deployment task in DevOps"
- Every portfolio site, landing page, and SPA follows this exact process

---

## Segment 2: Preparing the Files (5 minutes)

### What to Show
- Show the static site files: index.html, about.html, CSS, JS
- Open each file briefly so students see the content
- Copy files to /var/www/portfolio

### What to Explain
- The file structure: HTML at root, CSS in /css/, JS in /js/
- Why we keep source files separate from deployment directory
- The difference between ~/projects (source) and /var/www (deployment)

### Demo Steps
1. `ls -la ~/projects/static-site/`
2. Open index.html in the terminal or editor, show structure
3. `sudo mkdir -p /var/www/portfolio`
4. `sudo cp -r ~/projects/static-site/* /var/www/portfolio/`
5. `ls -la /var/www/portfolio/`

---

## Segment 3: Setting Permissions (5 minutes)

### What to Show
- Set ownership and permissions
- Show the before and after of `ls -la`
- Demonstrate what happens with wrong permissions (403 error)

### What to Explain
- Why www-data needs to own the files (Nginx runs as www-data)
- Why directories need 755 and files need 644
- The find command with -exec for bulk permission changes
- Common mistake: forgetting to set permissions after copying files

### Demo Steps
1. Show current permissions: `ls -la /var/www/portfolio/`
2. Deliberately set wrong permissions: `sudo chmod 600 /var/www/portfolio/index.html`
3. Try to access the site later to show 403 error
4. Fix with proper permissions:
   - `sudo chown -R www-data:www-data /var/www/portfolio`
   - `sudo find /var/www/portfolio -type d -exec chmod 755 {} \;`
   - `sudo find /var/www/portfolio -type f -exec chmod 644 {} \;`
5. Verify: `ls -la /var/www/portfolio/`

---

## Segment 4: Creating the Server Block (10 minutes)

### What to Show
- Create the Nginx server block from scratch
- Write it step by step, not all at once
- Enable with symlink

### What to Explain
- Each directive as you write it: listen, server_name, root, index
- The try_files directive for serving static files
- Location block for static asset caching
- Location block to deny hidden files
- Error page configuration with the internal directive

### Demo Steps
1. `sudo nano /etc/nginx/sites-available/portfolio`
2. Write the basic server block:
   - listen 80
   - server_name
   - root and index
   - location / with try_files
3. Save and create symlink: `sudo ln -s /etc/nginx/sites-available/portfolio /etc/nginx/sites-enabled/`
4. Remove default: `sudo rm -f /etc/nginx/sites-enabled/default`
5. Test: `sudo nginx -t`
6. Reload: `sudo systemctl reload nginx`
7. Test: `curl http://localhost` - show the site content

---

## Segment 5: Testing the Basic Deployment (5 minutes)

### What to Show
- Test the homepage with curl
- Test individual pages
- Open in a browser if possible
- Test the 404 case

### What to Explain
- Use curl -I to see response headers
- Check Content-Type is correct for each file type
- Verify the site works for all pages
- Show what happens when requesting a non-existent page

### Demo Steps
1. `curl -I http://localhost` - show 200 OK
2. `curl -s http://localhost | head -10` - show HTML content
3. `curl -I http://localhost/css/style.css` - check CSS served correctly
4. `curl -I http://localhost/nonexistent` - show 404
5. Open in browser if screen recording shows a browser
6. Navigate through all pages

---

## Segment 6: Creating Custom Error Pages (5 minutes)

### What to Show
- Create the 404.html file
- Set permissions on it
- Test by requesting a non-existent URL

### What to Explain
- Why custom error pages matter for professionalism
- The `internal` directive prevents direct access to the error page
- Error pages use the same CSS as the main site for consistent branding

### Demo Steps
1. Create 404.html with styled content
2. Set permissions: `sudo chown www-data:www-data /var/www/portfolio/404.html`
3. Reload Nginx
4. Request a non-existent page: `curl http://localhost/doesnt-exist`
5. Show the custom 404 page in browser

---

## Segment 7: Adding Production Optimizations (10 minutes)

### What to Show
- Add gzip compression to the server block
- Add security headers
- Add cache control for static assets
- Test each optimization with curl

### What to Explain
- Gzip: what it does, which file types to compress, why not images
- Cache-Control and Expires: what they tell the browser
- Security headers: what each one prevents
- server_tokens off: why you hide the Nginx version

### Demo Steps
1. Edit the server block to add gzip settings
2. Add security headers
3. Save, test, reload
4. Test gzip: `curl -H "Accept-Encoding: gzip" -I http://localhost/css/style.css`
   - Show Content-Encoding: gzip
5. Test security headers: `curl -I http://localhost`
   - Show X-Frame-Options, X-Content-Type-Options
6. Test caching: `curl -I http://localhost/css/style.css`
   - Show Expires and Cache-Control headers
7. Test hidden file blocking: `curl -I http://localhost/.env`
   - Show 403 Forbidden

---

## Segment 8: Deployment Script and Wrap-Up (5 minutes)

### What to Show
- Create the deploy-portfolio.sh script
- Run it to demonstrate automated deployment
- Show the deployment checklist diagram

### What to Explain
- Why a deployment script is better than manual steps
- The script: validates, backs up, copies, sets permissions, tests, reloads
- How rsync is better than cp for updates (only copies changes)
- The backup step: always keep the previous version

### Demo Steps
1. Create the deployment script
2. Make a change to the source files
3. Run the deployment script
4. Show the site updated with the changes
5. Quick recap of everything we did

### Homework
- Deploy a personal portfolio site on a VPS
- Add a contact page and a projects page
- Configure a domain name to point to the server

---

## Technical Setup Notes

- Have Nginx installed and running before the lab starts
- Prepare the static site files in advance (in ~/projects/static-site/)
- Have a browser available for visual testing if possible
- Use a VPS or local VM for the demo
- If using a domain, have DNS configured beforehand

## Common Recording Mistakes to Avoid

- Do not skip the permissions step - this is where students make the most mistakes
- Always show the curl output for each test
- Build the Nginx config incrementally, not all at once
- Test after EACH change, not just at the end
- Show what happens when things go wrong (403, 404) before fixing them
- Remember to `nginx -t` before every reload
