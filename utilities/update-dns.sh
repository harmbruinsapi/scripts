#!/bin/bash

API_TOKEN="A-GWiLnxpE3hvCC9XZDmcbTlH4RRfHy9JaI1TERU"
ZONE_ID="9179bd534e041480945ea69d452d5ada"
NEW_IP="213.32.24.176"

echo "=== Fetching current DNS A records ==="
RECORDS=$(curl -s -X GET \
  "https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records?type=A" \
  -H "Authorization: Bearer $API_TOKEN" \
  -H "Content-Type: application/json")

echo "$RECORDS" | jq -r '.result[] | "\(.name) -> \(.content) (ID: \(.id), Proxied: \(.proxied))"'

echo -e "\n=== Updating DNS records to $NEW_IP ==="

# Get record IDs and update each one
echo "$RECORDS" | jq -r '.result[] | @json' | while read -r record; do
  RECORD_ID=$(echo "$record" | jq -r '.id')
  RECORD_NAME=$(echo "$record" | jq -r '.name')
  CURRENT_IP=$(echo "$record" | jq -r '.content')
  PROXIED=$(echo "$record" | jq -r '.proxied')
  
  if [ "$CURRENT_IP" != "$NEW_IP" ]; then
    echo "Updating $RECORD_NAME from $CURRENT_IP to $NEW_IP..."
    
    UPDATE_RESULT=$(curl -s -X PUT \
      "https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records/$RECORD_ID" \
      -H "Authorization: Bearer $API_TOKEN" \
      -H "Content-Type: application/json" \
      --data "{\"type\":\"A\",\"name\":\"$RECORD_NAME\",\"content\":\"$NEW_IP\",\"ttl\":1,\"proxied\":$PROXIED}")
    
    if echo "$UPDATE_RESULT" | jq -e '.success' > /dev/null; then
      echo "✅ Updated $RECORD_NAME successfully"
    else
      echo "❌ Failed to update $RECORD_NAME"
      echo "$UPDATE_RESULT" | jq '.errors'
    fi
  else
    echo "⏭️  $RECORD_NAME already points to $NEW_IP"
  fi
done

echo -e "\n=== DNS Update Complete ==="
