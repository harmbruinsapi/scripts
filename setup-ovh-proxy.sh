#!/bin/bash
# ============================================================================
# OVH AI Proxy Setup Script
# ============================================================================
# Purpose: Deploy nginx proxy for OVH AI endpoints with embedded Bearer token
# Run: sudo bash setup-ovh-proxy.sh
# 
# This script:
# 1. Creates nginx configuration for port 8888
# 2. Embeds OVH API key in Authorization header
# 3. Routes all OVH API calls through the proxy
# 4. Enables proxy and reloads nginx
# ============================================================================

set -e

echo "🚀 Setting up OVH AI Proxy at port 8888..."

# Create OVH proxy configuration
sudo tee /etc/nginx/sites-available/ovh-ai-proxy.conf > /dev/null <<'EOF'
# OVH AI Proxy - Routes all OVH AI API calls through this proxy
# This acts as an embedding service that includes the OVH API key in all requests
# Port: 8888 (accessible on docker host at 172.18.0.1:8888)

upstream ovh_endpoint {
    server oai.endpoints.kepler.ai.cloud.ovh.net:443;
    keepalive 32;
}

server {
    listen 8888;
    listen [::]:8888;
    
    # Buffer large requests/responses
    client_max_body_size 50M;
    proxy_buffering on;
    proxy_buffer_size 128k;
    proxy_buffers 256 16k;
    proxy_busy_buffers_size 256k;
    
    # Timeouts for long AI operations
    proxy_connect_timeout 30s;
    proxy_send_timeout 300s;
    proxy_read_timeout 300s;
    
    # Log OVH proxy traffic
    access_log /var/log/nginx/ovh-proxy.log;
    error_log /var/log/nginx/ovh-proxy-error.log;
    
    # Strip /v1 prefix and proxy to OVH endpoint
    # This allows containers to call: http://172.18.0.1:8888/v1/...
    # And it routes to: https://oai.endpoints.kepler.ai.cloud.ovh.net/v1/...
    location /v1/ {
        # Embed OVH API token in Authorization header
        proxy_set_header Authorization "Bearer sk-ant-api03-lx5DOXQYF0POGdR44xjEVPnlJwdTj5rg7L0aZqg8-aaefQkGjVZMb0oT_Q-pAnTlDFD26rAdYq8wqNI6U_c1HA-SvAQRwAA";
        
        # Forward original headers
        proxy_set_header Host oai.endpoints.kepler.ai.cloud.ovh.net;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto https;
        proxy_set_header Content-Type $http_content_type;
        
        # Route to OVH endpoint with HTTPS
        proxy_pass https://oai.endpoints.kepler.ai.cloud.ovh.net/v1/;
        
        # SSL settings
        proxy_ssl_verify off;
        proxy_ssl_session_reuse on;
        
        # HTTP version
        proxy_http_version 1.1;
        proxy_set_header Connection "";
        
        # Preserve request method and body
        proxy_method $request_method;
    }
    
    # Health check endpoint
    location /health {
        access_log off;
        return 200 "OVH AI Proxy Active\n";
        add_header Content-Type text/plain;
    }
    
    # Root path
    location / {
        return 404;
    }
}
EOF

# Enable the proxy configuration
echo "✅ Creating symlink to sites-enabled..."
sudo ln -sf /etc/nginx/sites-available/ovh-ai-proxy.conf /etc/nginx/sites-enabled/ovh-ai-proxy.conf

# Test nginx configuration
echo "🔍 Testing nginx configuration..."
sudo nginx -t

# Reload nginx
echo "🔄 Reloading nginx..."
sudo systemctl reload nginx

# Verify proxy is running
echo "✔️ Testing proxy connectivity..."
HEALTH=$(curl -s http://localhost:8888/health)
if [[ $HEALTH == *"OVH AI Proxy Active"* ]]; then
    echo "✅ OVH AI Proxy is ACTIVE and responding"
else
    echo "❌ OVH AI Proxy health check failed"
    exit 1
fi

# Test OVH API connectivity through proxy
echo "📡 Testing OVH API connectivity through proxy..."
MODELS=$(curl -s http://localhost:8888/v1/models | head -c 100)
if [[ $MODELS == *"object"* ]] || [[ $MODELS == *"data"* ]]; then
    echo "✅ OVH API is reachable through proxy"
else
    echo "⚠️  OVH API response unexpected: $MODELS"
fi

echo ""
echo "════════════════════════════════════════════════════════════════"
echo "✅ OVH AI Proxy Setup Complete!"
echo "════════════════════════════════════════════════════════════════"
echo ""
echo "Proxy Details:"
echo "  📍 Address:  http://172.18.0.1:8888 (from Docker containers)"
echo "  📍 Address:  http://localhost:8888 (from host)"
echo "  🔐 Bearer:   sk-ant-api03-lx5... (embedded in all requests)"
echo "  📝 Endpoint: oai.endpoints.kepler.ai.cloud.ovh.net"
echo ""
echo "Configuration:"
echo "  📄 Location: /etc/nginx/sites-available/ovh-ai-proxy.conf"
echo "  📋 Logs:     /var/log/nginx/ovh-proxy.log"
echo "  ⚠️  Errors:   /var/log/nginx/ovh-proxy-error.log"
echo ""
echo "Database Configuration:"
echo "  All 22 OVH AI models configured with:"
echo "  proxy_url = 'http://172.18.0.1:8888/v1'"
echo ""
echo "Next Steps:"
echo "  1. Embed this script in Docker deployment"
echo "  2. Run on container startup to persist proxy configuration"
echo "  3. Monitor proxy logs for any issues"
echo ""
