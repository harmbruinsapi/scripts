#!/bin/bash

# Create Cloudflare Origin Certificate
# 15-year validity, no CSR needed for this method

CLOUDFLARE_TOKEN="YbgIlahMLl1TQCBO3QzHFGwtW4vn8aHk0i10Farw"

echo "=== Creating Cloudflare Origin Certificate ==="
echo "Hostnames: synergytechhub.com, *.synergytechhub.com"
echo "Validity: 15 years"
echo ""

CERT_RESPONSE=$(curl -s -X POST "https://api.cloudflare.com/client/v4/certificates" \
  -H "Authorization: Bearer $CLOUDFLARE_TOKEN" \
  -H "Content-Type: application/json" \
  --data '{
    "hostnames": [
      "synergytechhub.com",
      "*.synergytechhub.com"
    ],
    "requested_validity": 5475,
    "request_type": "origin-rsa"
  }')

SUCCESS=$(echo "$CERT_RESPONSE" | jq -r '.success')

if [ "$SUCCESS" == "true" ]; then
  echo "✅ Certificate created successfully!"
  echo ""
  
  # Create SSL directory
  sudo mkdir -p /etc/nginx/ssl
  sudo chmod 700 /etc/nginx/ssl
  
  # Save certificate
  echo "$CERT_RESPONSE" | jq -r '.result.certificate' | sudo tee /etc/nginx/ssl/synergytechhub.crt > /dev/null
  echo "Certificate saved to: /etc/nginx/ssl/synergytechhub.crt"
  
  # Save private key
  echo "$CERT_RESPONSE" | jq -r '.result.private_key' | sudo tee /etc/nginx/ssl/synergytechhub.key > /dev/null
  sudo chmod 600 /etc/nginx/ssl/synergytechhub.key
  echo "Private key saved to: /etc/nginx/ssl/synergytechhub.key"
  
  # Certificate details
  CERT_ID=$(echo "$CERT_RESPONSE" | jq -r '.result.id')
  EXPIRES=$(echo "$CERT_RESPONSE" | jq -r '.result.expires_on')
  
  echo ""
  echo "Certificate ID: $CERT_ID"
  echo "Expires: $EXPIRES"
  echo ""
  echo "Next steps:"
  echo "1. Configure nginx with these certificates"
  echo "2. Restart nginx: sudo systemctl restart nginx"
  
else
  echo "❌ Failed to create certificate"
  echo "$CERT_RESPONSE" | jq '.'
  exit 1
fi
