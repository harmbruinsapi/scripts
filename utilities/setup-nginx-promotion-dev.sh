#!/bin/bash

# Setup Nginx for Promotion Dev Environment
# This script must be run on the HOST (not in a container)
# Run with: sudo ./setup-nginx-promotion-dev.sh

set -e

echo "=========================================="
echo "🔧 Nginx Setup for Promotion Dev"
echo "=========================================="

# Check if running as root
if [ "$EUID" -ne 0 ]; then 
   echo "❌ Please run with sudo: sudo ./setup-nginx-promotion-dev.sh"
   exit 1
fi

# Get the directory where the script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

echo "📝 Copying nginx configuration..."
cp "$SCRIPT_DIR/nginx-promotion-dev.conf" /etc/nginx/sites-available/promotion-dev.synergytechhub.com

echo "🔗 Creating symlink..."
ln -sf /etc/nginx/sites-available/promotion-dev.synergytechhub.com /etc/nginx/sites-enabled/

echo "✅ Testing nginx configuration..."
nginx -t

echo "🔄 Reloading nginx..."
systemctl reload nginx

echo "📁 Creating /opt/synergy-customers-dev directory..."
mkdir -p /opt/synergy-customers-dev
chown ubuntu:ubuntu /opt/synergy-customers-dev
chmod 755 /opt/synergy-customers-dev

echo ""
echo "=========================================="
echo "✅ Nginx setup complete!"
echo "=========================================="
echo ""
echo "Configuration installed:"
echo "  • /etc/nginx/sites-available/promotion-dev.synergytechhub.com"
echo "  • /etc/nginx/sites-enabled/promotion-dev.synergytechhub.com"
echo ""
echo "Directory created:"
echo "  • /opt/synergy-customers-dev"
echo ""
echo "Test: curl http://localhost/"
echo "Public: https://promotion-dev.synergytechhub.com"
echo ""
echo "=========================================="
