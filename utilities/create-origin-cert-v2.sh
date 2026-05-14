#!/bin/bash

# Create Cloudflare Origin Certificate using zone endpoint
# This works with Account-level SSL and Certificates permissions

CLOUDFLARE_TOKEN="YbgIlahMLl1TQCBO3QzHFGwtW4vn8aHk0i10Farw"
ZONE_ID="9179bd534e041480945ea69d452d5ada"

echo "=== Creating Cloudflare Origin Certificate ==="
echo "Zone: synergytechhub.com"
echo "Hostnames: synergytechhub.com, *.synergytechhub.com"
echo "Validity: 15 years"
echo ""

# Try the zone-specific endpoint for origin certificates
CERT_RESPONSE=$(curl -s -X POST "https://api.cloudflare.com/client/v4/zones/$ZONE_ID/origin_tls_client_auth" \
  -H "Authorization: Bearer $CLOUDFLARE_TOKEN" \
  -H "Content-Type: application/json" \
  --data '{
    "certificate": "",
    "private_key": ""
  }')

# Check if that endpoint exists, if not try the certificates endpoint
if echo "$CERT_RESPONSE" | grep -q "No route"; then
  echo "Trying alternative endpoint..."
  
  # Generate a proper CSR with OpenSSL
  echo "Generating CSR..."
  openssl genrsa -out /tmp/synergy.key 2048 2>/dev/null
  openssl req -new -key /tmp/synergy.key -out /tmp/synergy.csr \
    -subj "/C=NL/ST=North Holland/L=Amsterdam/O=SynergyTechHub/CN=synergytechhub.com" 2>/dev/null
  
  CSR_CONTENT=$(cat /tmp/synergy.csr)
  
  # Try with properly formatted CSR
  CERT_RESPONSE=$(curl -s -X POST "https://api.cloudflare.com/client/v4/certificates" \
    -H "Authorization: Bearer $CLOUDFLARE_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<EOF
{
  "hostnames": ["synergytechhub.com", "*.synergytechhub.com"],
  "requested_validity": 5475,
  "request_type": "origin-rsa",
  "csr": "$CSR_CONTENT"
}
EOF
)
fi

SUCCESS=$(echo "$CERT_RESPONSE" | jq -r '.success')

if [ "$SUCCESS" == "true" ]; then
  echo "✅ Certificate created successfully!"
  echo ""
  
  # Create SSL directory
  sudo mkdir -p /etc/nginx/ssl
  sudo chmod 700 /etc/nginx/ssl
  
  # Save certificate
  CERT=$(echo "$CERT_RESPONSE" | jq -r '.result.certificate')
  if [ "$CERT" != "null" ] && [ -n "$CERT" ]; then
    echo "$CERT" | sudo tee /etc/nginx/ssl/synergytechhub.crt > /dev/null
    echo "✅ Certificate saved to: /etc/nginx/ssl/synergytechhub.crt"
  fi
  
  # Save private key (use generated one if API doesn't return it)
  PRIV_KEY=$(echo "$CERT_RESPONSE" | jq -r '.result.private_key')
  if [ "$PRIV_KEY" != "null" ] && [ -n "$PRIV_KEY" ]; then
    echo "$PRIV_KEY" | sudo tee /etc/nginx/ssl/synergytechhub.key > /dev/null
  else
    # Use the key we generated
    sudo cp /tmp/synergy.key /etc/nginx/ssl/synergytechhub.key
  fi
  sudo chmod 600 /etc/nginx/ssl/synergytechhub.key
  echo "✅ Private key saved to: /etc/nginx/ssl/synergytechhub.key"
  
  # Certificate details
  CERT_ID=$(echo "$CERT_RESPONSE" | jq -r '.result.id')
  EXPIRES=$(echo "$CERT_RESPONSE" | jq -r '.result.expires_on')
  
  echo ""
  echo "📋 Certificate ID: $CERT_ID"
  echo "📅 Expires: $EXPIRES"
  
else
  echo "❌ Failed to create certificate"
  echo ""
  echo "API Response:"
  echo "$CERT_RESPONSE" | jq '.'
  echo ""
  echo "This might require manual certificate creation in Cloudflare dashboard."
  exit 1
fi
