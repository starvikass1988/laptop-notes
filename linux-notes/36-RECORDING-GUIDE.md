# Recording Guide: Lesson 36 - SSL/TLS and Let's Encrypt

## Total Estimated Time: 50-60 minutes

---

## Segment 1: Introduction and Story (6 minutes)

### What to Show
- Open a browser, visit an HTTP site, show the "Not Secure" warning
- Visit an HTTPS site, show the padlock icon
- Click the padlock to show certificate details
- Display the Sealed Letter vs Postcard story

### What to Explain
- Why HTTPS is mandatory: security, SEO, trust, data protection
- Tell the Sealed Letter vs Postcard story
- What encryption means in practical terms: data is unreadable to anyone between client and server
- Brief history: SSL certificates used to cost hundreds of dollars, now free with Let's Encrypt

### Talking Points
- "Every website must use HTTPS. No exceptions."
- "Before Let's Encrypt, SSL was expensive. Now it is free and automated."
- "HTTP is a postcard. HTTPS is a sealed, tamper-proof letter."

---

## Segment 2: How TLS Works (8 minutes)

### What to Show
- Display the TLS handshake sequence diagram step by step
- Show each step with a brief animation or highlighting
- Show a Wireshark capture of a TLS handshake (optional but impressive)

### What to Explain
- Walk through each step of the TLS handshake
- Client Hello: "Here is what I support"
- Server Hello: "Here is what we will use"
- Certificate: "Here is my identity"
- Key Exchange: "Here is our shared secret"
- Emphasize: this all happens in milliseconds
- Symmetric vs asymmetric encryption (asymmetric for key exchange, symmetric for data)

### Talking Points
- "The handshake is like checking someone's ID before handing them your package"
- "Asymmetric encryption is slow but secure for setup; symmetric is fast for actual data"
- "This happens before a single byte of your web page is sent"

---

## Segment 3: Installing Certbot (5 minutes)

### What to Show
- Install certbot and the Nginx plugin
- Show certbot version
- Verify prerequisites: domain DNS, Nginx running, port 80 open

### What to Explain
- What Certbot is: the official Let's Encrypt client
- The Nginx plugin: automatically configures your server block
- Prerequisites before getting a certificate
- How the HTTP-01 challenge works (Let's Encrypt verifies you control the domain)

### Demo Steps
1. `sudo apt update && sudo apt install certbot python3-certbot-nginx -y`
2. `certbot --version`
3. Verify DNS: `dig example.com` - show A record pointing to server
4. Verify Nginx: `sudo nginx -t && sudo systemctl status nginx`
5. Verify firewall: `sudo ufw status` - show port 80 is open

---

## Segment 4: Obtaining a Certificate (10 minutes)

### What to Show
- Run certbot with the Nginx plugin
- Walk through the interactive prompts
- Show the certificate files
- Show the modified Nginx config

### What to Explain
- The certbot command and its flags
- What happens during the process: domain verification, key generation, certificate download
- The certificate files: fullchain.pem, privkey.pem, cert.pem, chain.pem
- How Certbot automatically modifies the Nginx server block
- The HTTP to HTTPS redirect that Certbot adds

### Demo Steps
1. `sudo certbot --nginx -d example.com -d www.example.com`
2. Walk through each prompt: email, terms, redirect choice
3. Show success message
4. `ls -la /etc/letsencrypt/live/example.com/`
5. Show the modified Nginx config: `sudo cat /etc/nginx/sites-enabled/example.com`
6. Test: `curl -I https://example.com` - show 200 OK with SSL
7. Test redirect: `curl -I http://example.com` - show 301 to HTTPS
8. Open in browser, show the padlock

---

## Segment 5: Production SSL Configuration (8 minutes)

### What to Show
- Upgrade the Certbot defaults to production-grade settings
- Add HSTS, OCSP stapling, TLS 1.2/1.3 only
- Add HTTP/2

### What to Explain
- Why Certbot defaults are good but not optimal
- TLS 1.2 and 1.3 only: older versions are vulnerable
- HSTS: what it does and why it matters
- OCSP stapling: performance optimization
- HTTP/2: multiplexing, header compression, server push
- The `always` parameter on add_header (include in error responses too)

### Demo Steps
1. Edit the server block to add production SSL settings
2. Add HSTS header
3. Add OCSP stapling
4. Change `listen 443 ssl` to `listen 443 ssl http2`
5. `sudo nginx -t && sudo systemctl reload nginx`
6. Test HSTS: `curl -I https://example.com | grep -i strict`
7. Test HTTP/2: `curl -vI https://example.com 2>&1 | grep HTTP`

---

## Segment 6: Auto-Renewal (5 minutes)

### What to Show
- Check the systemd timer for auto-renewal
- Run a dry-run renewal test
- Show the renewal hooks directory
- Create a post-renewal hook

### What to Explain
- Certificates expire every 90 days (by design, to encourage automation)
- Certbot checks twice daily, renews when within 30 days of expiry
- The dry-run test validates the entire renewal process
- Post-renewal hooks can reload Nginx, send notifications, etc.

### Demo Steps
1. `sudo systemctl list-timers | grep certbot` - show the timer
2. `sudo certbot renew --dry-run` - show success
3. `ls /etc/letsencrypt/renewal-hooks/` - show hook directories
4. Create a reload-nginx.sh hook
5. `sudo certbot certificates` - show current certificates and expiry dates

---

## Segment 7: HSTS Deep Dive (5 minutes)

### What to Show
- Show the HSTS header in a curl response
- Explain each HSTS parameter
- Demonstrate what happens when you try HTTP after HSTS is set
- Show the HSTS preload submission site

### What to Explain
- max-age: how long the browser remembers
- includeSubDomains: extends HSTS to all subdomains
- preload: hardcoded into browser source code
- Warning: once preloaded, very difficult to remove
- Start with a short max-age (300 seconds) for testing, increase to 2 years for production

### Demo Steps
1. Set HSTS with max-age=300 first (testing)
2. Visit the site in browser
3. Try navigating to http://example.com - show browser automatically redirects
4. Open browser dev tools, show the HSTS entry
5. Mention hstspreload.org for permanent preloading

---

## Segment 8: Testing and Troubleshooting (5 minutes)

### What to Show
- Test with SSL Labs (ssllabs.com)
- Test with Security Headers (securityheaders.com)
- Show common errors and fixes

### What to Explain
- SSL Labs grading: aim for A+
- What each grade component means
- Common issues: mixed content, weak ciphers, missing headers
- The staging server for testing without rate limits
- Rate limits: 50 certificates per domain per week

### Demo Steps
1. Run SSL Labs test on the domain (show in browser)
2. Walk through the results
3. Run Security Headers test
4. If not A+, show what needs to be fixed
5. Quick troubleshooting examples from the table

---

## Segment 9: Wrap-Up (3 minutes)

### What to Show
- Display the HTTPS certificate flow diagram
- Show the key commands on screen

### What to Explain
- Recap: free certificates, automatic renewal, production configuration
- The three things to remember: certbot --nginx, certbot renew --dry-run, HSTS
- Next lesson: PostgreSQL on Linux

### Quick Reference Commands
```bash
sudo certbot --nginx -d domain.com    # Get certificate
sudo certbot renew --dry-run           # Test renewal
sudo certbot certificates              # List certificates
```

---

## Technical Setup Notes

- You MUST have a real domain name for this lesson (cannot use localhost for Let's Encrypt)
- Have DNS A record configured before recording
- Use a fresh VPS with Nginx already configured from previous lessons
- Consider using the --staging flag during practice runs to avoid rate limits
- Have the SSL Labs and Security Headers websites bookmarked and ready
- If domain is not available, use --staging and explain the difference

## Common Recording Mistakes to Avoid

- Do not use a self-signed certificate - use actual Let's Encrypt
- Remember that Certbot modifies your Nginx config automatically - show the diff
- Do not skip the auto-renewal dry-run test
- When explaining the handshake, go slowly - this is conceptually dense
- Make sure HTTP redirect works before moving on
- Warn about HSTS preloading being difficult to reverse
