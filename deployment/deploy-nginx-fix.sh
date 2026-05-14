#!/bin/bash
# Quick nginx configuration update - fixes synergytechhub.com SSL
# This deploys only nginx config without rebuilding containers

set -e

SERVER_IP="213.32.24.176"
SERVER_USER="ubuntu"
SSH_KEY="$HOME/.ssh/id_ed25519_synergy_new"

echo "========================================"
echo "🔧 Deploying Nginx Configuration Fix"
echo "========================================"

# Copy nginx files to server
echo "[INFO] Uploading nginx configuration files..."
scp -i "$SSH_KEY" \
    nginx-main-domain.conf \
    customer-nginx-wildcard-map.conf \
    "$SERVER_USER@$SERVER_IP:/tmp/"

echo "[INFO] Installing nginx configurations on server..."
ssh -i "$SSH_KEY" "$SERVER_USER@$SERVER_IP" << 'ENDSSH'
set -e

# Install main domain configuration (named 00- to load first)
echo "Installing main domain configuration..."
sudo cp /tmp/nginx-main-domain.conf /etc/nginx/sites-available/00-main-domain.conf
sudo ln -sf /etc/nginx/sites-available/00-main-domain.conf /etc/nginx/sites-enabled/

# Install customer wildcard subdomain configuration (named 99- to load last)
echo "Installing customer wildcard configuration..."
sudo cp /tmp/customer-nginx-wildcard-map.conf /etc/nginx/sites-available/99-customer-wildcard.conf
sudo ln -sf /etc/nginx/sites-available/99-customer-wildcard.conf /etc/nginx/sites-enabled/

# Test nginx configuration
echo "Testing nginx configuration..."
sudo nginx -t

# Reload nginx
echo "Reloading nginx..."
sudo systemctl reload nginx

echo "✓ Nginx configuration updated and reloaded"

# Check nginx status
sudo systemctl status nginx | head -15

ENDSSH

echo ""
echo "========================================"
echo "✅ Nginx Configuration Deployed"
echo "========================================"
echo ""
echo "Main domain should now work:"
echo "  https://synergytechhub.com"
echo ""
echo "Test with:"
echo "  curl -I https://synergytechhub.com"
echo ""
