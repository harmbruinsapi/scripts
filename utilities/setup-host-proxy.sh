#!/bin/bash
# ═══════════════════════════════════════════════════════════════════
# HOST-BASED PROXY SETUP FOR AI API CALLS
# ═══════════════════════════════════════════════════════════════════
#
# This script installs and configures Squid proxy on the HOST machine
# (outside Docker containers) to handle all AI API calls from containers.
#
# Benefits:
# - Single proxy for all containers (development + customer stacks)
# - Easier to debug and monitor
# - Better performance (no Docker network overhead)
# - Centralized SSL/TLS handling
# - Can cache responses if needed
#
# ═══════════════════════════════════════════════════════════════════

set -e

echo "🔧 Setting up host-based proxy for AI API calls..."

# Install Squid proxy
echo "📦 Installing Squid proxy..."
sudo apt-get update
sudo apt-get install -y squid

# Backup original config
if [ ! -f /etc/squid/squid.conf.backup ]; then
    sudo cp /etc/squid/squid.conf /etc/squid/squid.conf.backup
    echo "✅ Backed up original Squid config"
fi

# Create new Squid configuration
echo "📝 Creating Squid configuration..."
sudo tee /etc/squid/squid.conf > /dev/null <<'EOF'
# ═══════════════════════════════════════════════════════════════════
# SQUID PROXY CONFIGURATION FOR AI API CALLS
# ═══════════════════════════════════════════════════════════════════

# Listen on port 3128 (standard proxy port)
http_port 3128

# Allow Docker containers (172.x.x.x network)
acl docker_network src 172.0.0.0/8

# Allow localhost
acl localhost src 127.0.0.1/32

# Allow OVH AI endpoints
acl ovh_ai dstdomain .endpoints.kepler.ai.cloud.ovh.net

# Allow SSL CONNECT to OVH AI endpoints
acl SSL_ports port 443
acl CONNECT method CONNECT

# Access rules
http_access allow localhost
http_access allow docker_network ovh_ai
http_access deny all

# SSL bump configuration (for HTTPS)
http_access allow CONNECT SSL_ports docker_network

# Cache settings (optional - can cache AI responses)
cache_dir ufs /var/spool/squid 1000 16 256
maximum_object_size 10 MB

# Logging
access_log /var/log/squid/access.log squid
cache_log /var/log/squid/cache.log
cache_store_log /var/log/squid/store.log

# Performance tuning
dns_timeout 30 seconds
connect_timeout 30 seconds
read_timeout 300 seconds
request_timeout 300 seconds

# Don't cache by default (AI responses are dynamic)
refresh_pattern . 0 0% 0

# Visible hostname
visible_hostname synergytechhub-proxy

# Forward all requests directly (no parent proxy)
never_direct allow all
EOF

echo "✅ Squid configuration created"

# Create cache directory
echo "📁 Initializing Squid cache..."
sudo squid -z

# Restart Squid
echo "🔄 Starting Squid proxy..."
sudo systemctl restart squid
sudo systemctl enable squid

# Check status
echo "✅ Checking Squid status..."
sudo systemctl status squid --no-pager | head -10

# Test proxy
echo "🧪 Testing proxy connection..."
export http_proxy=http://127.0.0.1:3128
export https_proxy=http://127.0.0.1:3128

if curl -x http://127.0.0.1:3128 -I https://qwen-3-coder-30b-a3b-instruct.endpoints.kepler.ai.cloud.ovh.net 2>&1 | grep -q "HTTP"; then
    echo "✅ Proxy is working!"
else
    echo "⚠️ Proxy test failed, but continuing..."
fi

echo ""
echo "═══════════════════════════════════════════════════════════════════"
echo "✅ HOST PROXY SETUP COMPLETE"
echo "═══════════════════════════════════════════════════════════════════"
echo ""
echo "Proxy is now running on: http://172.17.0.1:3128"
echo "Docker containers can use this proxy with:"
echo "  http_proxy=http://172.17.0.1:3128"
echo "  https_proxy=http://172.17.0.1:3128"
echo ""
echo "To view proxy logs:"
echo "  sudo tail -f /var/log/squid/access.log"
echo ""
echo "Next steps:"
echo "  1. Remove ai-proxy container from docker-compose.yml"
echo "  2. Containers already configured to use 172.17.0.1:3128"
echo "  3. Restart all containers to pick up proxy settings"
echo ""
