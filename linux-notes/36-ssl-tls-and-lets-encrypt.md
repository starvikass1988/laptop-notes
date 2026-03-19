# Lesson 36: SSL/TLS and Let's Encrypt

## Topic
Understanding the TLS handshake, installing and configuring Certbot for Let's Encrypt certificates, setting up auto-renewal, HTTPS redirect, and HTTP Strict Transport Security (HSTS).

---

## WHY THIS MATTERS

Every website must use HTTPS. This is not optional. Google penalizes HTTP sites in search rankings. Browsers display "Not Secure" warnings for HTTP pages. Users' passwords, personal data, and session tokens transmitted over HTTP are visible to anyone on the same network -- coffee shops, airports, corporate networks.

Before Let's Encrypt launched in 2015, SSL certificates cost money and were tedious to set up. Now, you can get a trusted certificate for free and automate its renewal. There is zero excuse for running an HTTP-only site in production.

This lesson teaches you how TLS works, how to get free certificates, and how to configure Nginx for production-grade HTTPS.

---

## Story: Sealed Letter vs Postcard

Imagine you are sending a message from Delhi to Mumbai.

**HTTP is like sending a postcard.** Your message is written in the open. The postal worker at the Delhi post office can read it. The sorting center in Nagpur can read it. The delivery person in Mumbai can read it. Anyone who handles the postcard along the way can see exactly what you wrote: your bank account number, your password, your personal details. And any of them could silently change the message before passing it on.

**HTTPS is like sending a sealed, tamper-proof letter.** Before you send your message, you and the recipient agree on a secret code. You seal the letter in a special envelope that shows evidence if anyone tries to open it. Even if the postal worker reads the envelope, all they see is the address (the domain name). The contents are encrypted. And if someone tampers with the letter, the recipient will know.

But how do you trust the recipient is who they say they are? You need a **certificate** -- like the recipient showing their government-issued ID. Let's Encrypt is the government office that issues these IDs for free, after verifying you actually control the domain.

The TLS handshake is the process where you verify the ID, agree on the secret code, and establish the secure channel -- all before a single byte of actual data is transmitted.

---

## TLS Handshake

```mermaid
sequenceDiagram
    participant Client as Client (Browser)
    participant Server as Server (Nginx)

    Note over Client,Server: Step 1: Client Hello
    Client->>Server: Supported TLS versions, cipher suites, random number

    Note over Client,Server: Step 2: Server Hello
    Server->>Client: Chosen TLS version, cipher suite, random number

    Note over Client,Server: Step 3: Server Certificate
    Server->>Client: SSL/TLS certificate (public key + identity)

    Note over Client,Server: Step 4: Client Verifies Certificate
    Client->>Client: Check certificate chain, expiry, domain match

    Note over Client,Server: Step 5: Key Exchange
    Client->>Server: Pre-master secret (encrypted with server's public key)

    Note over Client,Server: Step 6: Session Keys Generated
    Client->>Client: Generate session key from randoms + pre-master
    Server->>Server: Generate session key from randoms + pre-master

    Note over Client,Server: Step 7: Secure Connection Established
    Client->>Server: "Finished" (encrypted with session key)
    Server->>Client: "Finished" (encrypted with session key)

    Note over Client,Server: All data is now encrypted
    Client->>Server: Encrypted HTTP request
    Server->>Client: Encrypted HTTP response
```

### How TLS Works (Simplified)

1. **Client Hello**: The browser says "I want to talk securely. Here are the encryption methods I support."
2. **Server Hello**: The server picks the best encryption method both support.
3. **Certificate**: The server presents its identity (certificate signed by a Certificate Authority).
4. **Verification**: The browser checks if the certificate is valid, not expired, and matches the domain.
5. **Key Exchange**: They agree on a shared secret key using asymmetric encryption (public/private keys).
6. **Encrypted Communication**: All further data is encrypted with the shared key (symmetric encryption).

---

## Let's Encrypt and Certbot

### What is Let's Encrypt?

Let's Encrypt is a free, automated Certificate Authority (CA). It issues domain-validated (DV) certificates that are trusted by all major browsers.

### What is Certbot?

Certbot is the official tool for obtaining and managing Let's Encrypt certificates. It automates the entire process: generating keys, proving domain ownership, downloading the certificate, and configuring your web server.

### Install Certbot

```bash
# Ubuntu/Debian
sudo apt update
sudo apt install certbot python3-certbot-nginx -y

# Verify installation
certbot --version
```

#### OUTPUT

```
certbot 2.7.4
```

---

## Obtaining a Certificate

### Prerequisites

Before running Certbot, you need:

1. A domain name pointing to your server (A record in DNS)
2. Nginx installed and serving your site on port 80
3. Port 80 open in your firewall

### SYNTAX

```
sudo certbot --nginx -d <domain> [-d <additional_domain>]
```

### Get the Certificate

```bash
# For a single domain
sudo certbot --nginx -d example.com -d www.example.com

# Certbot will:
# 1. Verify you own the domain (HTTP-01 challenge)
# 2. Generate a private key
# 3. Obtain the certificate from Let's Encrypt
# 4. Automatically configure Nginx for HTTPS
# 5. Set up HTTP to HTTPS redirect
```

### FLAGS

| Flag | Description |
|------|-------------|
| `--nginx` | Use Nginx plugin (auto-configures Nginx) |
| `--apache` | Use Apache plugin |
| `-d domain` | Domain name(s) to get certificate for |
| `--standalone` | Run its own temporary web server (port 80 must be free) |
| `--webroot -w /path` | Use existing web root for verification |
| `--dry-run` | Test without actually obtaining a certificate |
| `--agree-tos` | Agree to terms of service |
| `--email your@email.com` | Email for urgent notices and recovery |
| `--non-interactive` | Run without user interaction |
| `--force-renewal` | Force renewal even if not due |
| `--cert-only` | Get certificate only, do not modify server config |

### OUTPUT (successful certificate)

```
Saving debug log to /var/log/letsencrypt/letsencrypt.log
Requesting a certificate for example.com and www.example.com

Successfully received certificate.
Certificate is saved at: /etc/letsencrypt/live/example.com/fullchain.pem
Key is saved at:         /etc/letsencrypt/live/example.com/privkey.pem
This certificate expires on 2026-06-17.
These files will be updated when the certificate renews.
Certbot has set up a scheduled task to automatically renew this certificate in the background.

Deploying certificate
Successfully deployed certificate for example.com to /etc/nginx/sites-enabled/example.com
Successfully deployed certificate for www.example.com to /etc/nginx/sites-enabled/example.com
Congratulations! You have successfully enabled HTTPS on https://example.com and https://www.example.com
```

---

## Certificate Files

After obtaining a certificate, Certbot stores files in `/etc/letsencrypt/live/your-domain/`:

| File | Content | Purpose |
|------|---------|---------|
| `privkey.pem` | Private key | Never share this file |
| `cert.pem` | Your certificate | Domain certificate only |
| `chain.pem` | Intermediate CA certificates | Links your cert to the root CA |
| `fullchain.pem` | cert.pem + chain.pem combined | Used in Nginx `ssl_certificate` |

---

## Nginx HTTPS Configuration

### What Certbot Generates Automatically

After running `certbot --nginx`, your server block will be modified to look like this:

```nginx
server {
    listen 80;
    listen [::]:80;
    server_name example.com www.example.com;

    # Certbot adds this redirect
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl;
    listen [::]:443 ssl;
    server_name example.com www.example.com;

    # ─── SSL Certificate (added by Certbot) ─────────────────────────────────
    ssl_certificate /etc/letsencrypt/live/example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/example.com/privkey.pem;
    include /etc/letsencrypt/options-ssl-nginx.conf;
    ssl_dhparam /etc/letsencrypt/ssl-dhparams.pem;

    # ─── Your existing configuration ─────────────────────────────────────────
    root /var/www/example.com/html;
    index index.html;

    location / {
        try_files $uri $uri/ =404;
    }
}
```

### Production-Optimized SSL Configuration

For better security and performance, manually tune the SSL settings:

```nginx
server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name example.com www.example.com;

    # ─── SSL Certificate ─────────────────────────────────────────────────────
    ssl_certificate /etc/letsencrypt/live/example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/example.com/privkey.pem;

    # ─── SSL Settings ────────────────────────────────────────────────────────
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_prefer_server_ciphers on;
    ssl_ciphers 'ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384';

    # ─── SSL Session Caching ─────────────────────────────────────────────────
    ssl_session_cache shared:SSL:10m;
    ssl_session_timeout 1d;
    ssl_session_tickets off;

    # ─── OCSP Stapling ───────────────────────────────────────────────────────
    ssl_stapling on;
    ssl_stapling_verify on;
    resolver 8.8.8.8 8.8.4.4 valid=300s;
    resolver_timeout 5s;

    # ─── DH Parameters ───────────────────────────────────────────────────────
    ssl_dhparam /etc/letsencrypt/ssl-dhparams.pem;

    # ─── HSTS (HTTP Strict Transport Security) ───────────────────────────────
    add_header Strict-Transport-Security "max-age=63072000; includeSubDomains; preload" always;

    # ─── Other Security Headers ──────────────────────────────────────────────
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;

    # ─── Your Site Configuration ─────────────────────────────────────────────
    root /var/www/example.com/html;
    index index.html;

    location / {
        try_files $uri $uri/ =404;
    }

    location ~* \.(css|js|jpg|jpeg|png|gif|ico|svg|woff2)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        access_log off;
    }
}

# ─── HTTP to HTTPS Redirect ─────────────────────────────────────────────────
server {
    listen 80;
    listen [::]:80;
    server_name example.com www.example.com;
    return 301 https://$host$request_uri;
}
```

---

## HSTS (HTTP Strict Transport Security)

### What is HSTS?

HSTS tells the browser: "Never connect to this site over HTTP again. Always use HTTPS." Once the browser receives the HSTS header, it will automatically upgrade all future HTTP requests to HTTPS, even if the user types `http://`.

### HSTS Header

```nginx
add_header Strict-Transport-Security "max-age=63072000; includeSubDomains; preload" always;
```

### HSTS Parameters

| Parameter | Description |
|-----------|-------------|
| `max-age=63072000` | Remember HSTS for 2 years (in seconds) |
| `includeSubDomains` | Apply to all subdomains too |
| `preload` | Eligible for browser HSTS preload list |

### HSTS Preload

The HSTS preload list is hardcoded into browsers. Once your domain is on the list, browsers will NEVER attempt an HTTP connection, even on the very first visit.

To submit your domain: https://hstspreload.org/

**Warning**: Once preloaded, removing HSTS is very difficult. Make sure HTTPS works perfectly before submitting.

---

## Auto-Renewal

### Let's Encrypt certificates expire every 90 days. Certbot handles renewal automatically.

### Verify Auto-Renewal Timer

```bash
# Check if the renewal timer is active
sudo systemctl list-timers | grep certbot

# Or check the timer directly
sudo systemctl status certbot.timer
```

#### OUTPUT

```
NEXT                         LEFT     LAST                         PASSED    UNIT            ACTIVATES
2026-03-20 03:24:00 UTC      17h left 2026-03-19 09:12:00 UTC      1h ago   certbot.timer   certbot.service
```

### Test Renewal (Dry Run)

```bash
# This tests the renewal process without actually renewing
sudo certbot renew --dry-run
```

#### OUTPUT

```
Saving debug log to /var/log/letsencrypt/letsencrypt.log

- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
Processing /etc/letsencrypt/renewal/example.com.conf
- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
Account registered.
Simulating renewal of an existing certificate for example.com and www.example.com

- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
Congratulations, all simulated renewals succeeded:
  /etc/letsencrypt/live/example.com/fullchain.pem (success)
- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
```

### Manual Renewal

```bash
# Renew all certificates due for renewal
sudo certbot renew

# Force renewal of a specific certificate
sudo certbot renew --cert-name example.com --force-renewal
```

### Post-Renewal Hook (Reload Nginx)

```bash
# Certbot automatically reloads Nginx after renewal
# But you can add a custom hook if needed:
sudo nano /etc/letsencrypt/renewal-hooks/deploy/reload-nginx.sh
```

```bash
#!/bin/bash
systemctl reload nginx
```

```bash
sudo chmod +x /etc/letsencrypt/renewal-hooks/deploy/reload-nginx.sh
```

---

## HTTPS Certificate Flow

```mermaid
graph TD
    A[Domain: example.com] --> B[DNS A Record<br/>Points to Server IP]
    B --> C[Certbot Runs]
    C --> D{Domain Verification<br/>HTTP-01 Challenge}
    D -->|Success| E[Certificate Issued<br/>Valid 90 days]
    D -->|Failure| F[Check DNS + Port 80]

    E --> G[Nginx Configured<br/>for HTTPS]
    G --> H[Auto-Renewal Timer<br/>Checks every 12h]
    H --> I{Certificate expires<br/>within 30 days?}
    I -->|Yes| J[Renew Certificate]
    I -->|No| K[Skip - not due]
    J --> L[Reload Nginx]
    L --> H

    style A fill:#3498db,stroke:#2980b9,color:#fff
    style E fill:#2ecc71,stroke:#27ae60,color:#fff
    style F fill:#e74c3c,stroke:#c0392b,color:#fff
    style J fill:#f39c12,stroke:#e67e22,color:#fff
```

---

## Testing SSL Configuration

### Browser Test

Visit `https://your-domain.com` and check:
- The padlock icon appears in the browser address bar
- No mixed content warnings in the browser console (F12)
- HTTP URLs are redirected to HTTPS

### Command Line Tests

```bash
# Check certificate details
echo | openssl s_client -connect example.com:443 -servername example.com 2>/dev/null | openssl x509 -noout -dates -subject

# Test HTTPS response
curl -vI https://example.com 2>&1 | grep -E "(SSL|HTTP|subject|expire|issuer)"

# Verify HTTP redirects to HTTPS
curl -I http://example.com

# Check HSTS header
curl -I https://example.com | grep -i strict
```

### Online Testing Tools

- **SSL Labs**: https://www.ssllabs.com/ssltest/ (Grade A+ target)
- **Security Headers**: https://securityheaders.com/ (Grade A target)

---

## Certbot Command Reference

### SYNTAX

```
sudo certbot <command> [options]
```

### Common Commands

| Command | Description |
|---------|-------------|
| `certbot --nginx -d domain` | Get certificate and configure Nginx |
| `certbot certonly --standalone -d domain` | Get certificate only (port 80 must be free) |
| `certbot certonly --webroot -w /var/www/html -d domain` | Get certificate using existing web root |
| `certbot renew` | Renew all certificates due for renewal |
| `certbot renew --dry-run` | Test renewal without actually renewing |
| `certbot certificates` | List all managed certificates |
| `certbot delete --cert-name domain` | Delete a certificate |
| `certbot revoke --cert-path /path/to/cert.pem` | Revoke a certificate |

---

## Troubleshooting

| Problem | Cause | Fix |
|---------|-------|-----|
| Challenge failed | Port 80 blocked | Open port 80 in UFW: `sudo ufw allow 80` |
| DNS problem | Domain not pointing to server | Check A record: `dig example.com` |
| Too many requests | Rate limited by Let's Encrypt | Wait 1 hour, use `--staging` for testing |
| Mixed content warnings | HTTP resources on HTTPS page | Update all URLs to use HTTPS or `//` |
| Certificate not trusted | Using staging certificate | Re-run without `--staging` |
| Renewal fails | Nginx not running on port 80 | Ensure HTTP server block exists for verification |
| ERR_SSL_PROTOCOL_ERROR | Wrong SSL config | Check `ssl_protocols` and `ssl_ciphers` |

### Using the Staging Server for Testing

```bash
# Use Let's Encrypt staging server (no rate limits, but certificate is not trusted)
sudo certbot --nginx --staging -d example.com

# When ready for production, run without --staging
sudo certbot --nginx -d example.com
```

---

## Key Takeaways

1. **HTTPS is mandatory, not optional.** Browsers warn users about HTTP sites, search engines penalize them, and user data is exposed without encryption.

2. **The TLS handshake** establishes identity (via certificates) and agrees on encryption keys -- all before any data is transmitted. Understanding this process helps you debug SSL issues.

3. **Let's Encrypt provides free, trusted certificates.** There is no cost barrier to HTTPS. Certbot automates the entire process.

4. **Certificates expire every 90 days** by design. This encourages automation. Certbot's auto-renewal timer handles this automatically, but you should verify it works with `--dry-run`.

5. **HSTS prevents downgrade attacks.** Once a browser receives the HSTS header, it will never attempt HTTP to your domain, preventing man-in-the-middle attacks that strip HTTPS.

6. **HTTP to HTTPS redirect is essential.** Always redirect port 80 to port 443 with a 301 permanent redirect. Never serve content over HTTP.

7. **OCSP stapling improves performance.** Instead of the browser checking certificate revocation with the CA, your server staples the response, saving a round trip.

8. **Only use TLS 1.2 and 1.3.** Older versions (SSL 3.0, TLS 1.0, TLS 1.1) have known vulnerabilities. Disable them in your configuration.

9. **Test your SSL configuration** with SSL Labs (ssllabs.com). Aim for an A+ grade. It tests your protocols, cipher suites, certificate chain, and security headers.

10. **Never share your private key.** The file `privkey.pem` is the most sensitive file on your server. If compromised, an attacker can impersonate your site. Keep permissions at 600.
