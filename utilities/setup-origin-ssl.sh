#!/bin/bash

# Cloudflare Origin Certificate Setup for Nginx
# This creates a 15-year certificate for secure connection between Cloudflare and your server

API_TOKEN="5PvSq8d_LJyJRasTN34TvV30OXFHcmS1-KGJfelp"
ZONE_ID="9179bd534e041480945ea69d452d5ada"

echo "=== Setting up Cloudflare Origin Certificate ==="

# Generate private key and CSR
openssl genrsa -out /tmp/synergy.key 2048
openssl req -new -key /tmp/synergy.key -out /tmp/synergy.csr \
  -subj "/C=NL/ST=North Holland/L=Amsterdam/O=SynergyTechHub/CN=synergytechhub.com"

CSR_CONTENT=$(cat /tmp/synergy.csr | tr -d '\n')

# Create origin certificate (valid for 15 years)
CERT_RESPONSE=$(curl -s -X POST \
  "https://api.cloudflare.com/client/v4/certificates" \
  -H "Authorization: Bearer $API_TOKEN" \
  -H "Content-Type: application/json" \
  --data "{
    \"hostnames\": [\"synergytechhub.com\", \"*.synergytechhub.com\"],
    \"requested_validity\": 5475,
    \"request_type\": \"origin-rsa\",
    \"csr\": \"$CSR_CONTENT\"
  }")

# Extract certificate
CERTIFICATE=$(echo "$CERT_RESPONSE" | jq -r '.result.certificate')

if [ "$CERTIFICATE" == "null" ]; then
  echo "❌ Failed to generate certificate"
  echo "$CERT_RESPONSE" | jq '.errors'
  exit 1
fi

# Save certificate and key
sudo mkdir -p /etc/nginx/ssl
echo "$CERTIFICATE" | sudo tee /etc/nginx/ssl/synergytechhub.crt > /dev/null
sudo cp /tmp/synergy.key /etc/nginx/ssl/synergytechhub.key
sudo chmod 600 /etc/nginx/ssl/synergytechhub.key
sudo chown root:root /etc/nginx/ssl/synergytechhub.*

# Cleanup temp files
rm -f /tmp/synergy.key /tmp/synergy.csr

echo "✅ Origin certificate created (valid for 15 years)"
echo "   Certificate: /etc/nginx/ssl/synergytechhub.crt"
echo "   Private Key: /etc/nginx/ssl/synergytechhub.key"

# Create nginx SSL configuration
cat <<'EOF' | sudo tee /etc/nginx/sites-available/synergytechhub-ssl.conf
server {
    listen 80;
    listen [::]:80;
    server_name synergytechhub.com *.synergytechhub.com;
    
    # Redirect HTTP to HTTPS
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name synergytechhub.com;
    
    # Cloudflare Origin Certificate
    ssl_certificate /etc/nginx/ssl/synergytechhub.crt;
    ssl_certificate_key /etc/nginx/ssl/synergytechhub.key;
    
    # SSL Configuration
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;
    ssl_prefer_server_ciphers on;
    
    # Security headers
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    
    # Proxy to frontend
    location / {
        proxy_pass http://localhost:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
    
    # Proxy to backend API
    location /api {
        proxy_pass http://localhost:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
    
    # Provisioning service
    location /provisioning {
        proxy_pass http://localhost:3500;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}

# Wildcard subdomain handler (for customer instances)
server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name *.synergytechhub.com;
    
    # Cloudflare Origin Certificate (wildcard)
    ssl_certificate /etc/nginx/ssl/synergytechhub.crt;
    ssl_certificate_key /etc/nginx/ssl/synergytechhub.key;
    
    # SSL Configuration
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;
    ssl_prefer_server_ciphers on;
    
    # Dynamic proxy based on subdomain
    # Customer instances will be proxied by provisioning service
    location / {
        # This will be configured dynamically per customer
        return 503;
    }
}
EOF

echo "✅ Nginx SSL configuration created"

# Enable site
sudo ln -sf /etc/nginx/sites-available/synergytechhub-ssl.conf /etc/nginx/sites-enabled/

# Test nginx configuration
if sudo nginx -t; then
    echo "✅ Nginx configuration is valid"
    sudo systemctl reload nginx
    echo "✅ Nginx reloaded with SSL configuration"
else
    echo "❌ Nginx configuration test failed"
    exit 1
fi

echo ""
echo "🎉 Setup Complete!"
echo "   Your site now has:"
echo "   - 15-year Cloudflare Origin Certificate"
echo "   - Automatic HTTP → HTTPS redirect"
echo "   - Secure connection: Browser → Cloudflare → Your Server"
echo ""
echo "   Certificate expires: $(date -d '+15 years' '+%Y-%m-%d')"
echo "   No renewal needed for 15 years!"
