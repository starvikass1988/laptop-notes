#!/bin/bash
# =============================================================================
# EC2 User Data Script — runs on first boot
# =============================================================================
# This script installs and starts a simple web application. In production,
# replace this with a golden AMI, container pull, or configuration management.
# =============================================================================

set -euo pipefail

# Log all output for debugging via `journalctl -u cloud-final`
exec > >(tee /var/log/user-data.log) 2>&1

echo "=== Starting user data script ==="
echo "Environment: ${environment}"

# Update system packages
dnf update -y

# Install Node.js (or your runtime of choice)
dnf install -y nodejs

# Create application directory
mkdir -p /opt/app
cd /opt/app

# Create a simple health check server
cat > server.js << 'APPEOF'
const http = require('http');
const server = http.createServer((req, res) => {
  if (req.url === '/health') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ status: 'healthy', environment: process.env.ENVIRONMENT }));
  } else {
    res.writeHead(200, { 'Content-Type': 'text/html' });
    res.end('<h1>Three-Tier App</h1><p>Environment: ' + process.env.ENVIRONMENT + '</p>');
  }
});
server.listen(process.env.APP_PORT || 8080, '0.0.0.0', () => {
  console.log('Server running on port ' + (process.env.APP_PORT || 8080));
});
APPEOF

# Set environment variables for the application
cat > /etc/environment << ENVEOF
DB_HOST=${db_host}
DB_PORT=${db_port}
DB_NAME=${db_name}
DB_USERNAME=${db_username}
APP_PORT=${app_port}
ENVIRONMENT=${environment}
ENVEOF

# Create a systemd service so the app starts on boot and restarts on failure
cat > /etc/systemd/system/app.service << 'SVCEOF'
[Unit]
Description=Three-Tier Application
After=network.target

[Service]
Type=simple
User=nobody
EnvironmentFile=/etc/environment
WorkingDirectory=/opt/app
ExecStart=/usr/bin/node server.js
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
SVCEOF

# Start the application
systemctl daemon-reload
systemctl enable app
systemctl start app

echo "=== User data script complete ==="
