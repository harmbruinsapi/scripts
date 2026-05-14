#!/bin/bash

API_TOKEN="5PvSq8d_LJyJRasTN34TvV30OXFHcmS1-KGJfelp"
ZONE_ID="9179bd534e041480945ea69d452d5ada"

echo "=== Enabling Cloudflare Proxy (SSL + DDoS Protection) ==="

# Enable proxy for root domain
echo "Updating synergytechhub.com..."
curl -s -X PUT \
  "https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records/49fe5f61f713ed4a34211cd588f3b120" \
  -H "Authorization: Bearer $API_TOKEN" \
  -H "Content-Type: application/json" \
  --data '{"type":"A","name":"synergytechhub.com","content":"213.32.24.176","ttl":1,"proxied":true}' | jq '.success'

# Enable proxy for wildcard
echo "Updating *.synergytechhub.com..."
curl -s -X PUT \
  "https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records/d4d5a65cfca45328d9cd491c53ea6ba1" \
  -H "Authorization: Bearer $API_TOKEN" \
  -H "Content-Type: application/json" \
  --data '{"type":"A","name":"*.synergytechhub.com","content":"213.32.24.176","ttl":1,"proxied":true}' | jq '.success'

echo "✅ Done! HTTPS should now work automatically via Cloudflare"
echo "Visit: https://synergytechhub.com"
