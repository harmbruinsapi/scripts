#!/bin/bash

# Save full tokens to file for reference
API_BASE="https://app.synergytechhub.com/api/v1"
LOGIN_ENDPOINT="$API_BASE/auth/login"
TOKEN_FILE="tokens.json"

echo "Fetching tokens for all three accounts..."

cat > "$TOKEN_FILE" << 'TOKENS'
{
  "tokens": {}
}
TOKENS

declare -a credentials=(
  "admin:admin123"
  "user:user123"
  "specialist:specialist123"
)

for cred in "${credentials[@]}"; do
  IFS=':' read -r username password <<< "$cred"
  
  response=$(curl -s -X POST "$LOGIN_ENDPOINT" \
    -H "Content-Type: application/json" \
    -d "{\"username\":\"$username\",\"password\":\"$password\"}")
  
  token=$(echo "$response" | jq -r '.token')
  roles=$(echo "$response" | jq -r '.roles')
  status=$(echo "$response" | jq -r '.status')
  
  # Update tokens file with jq
  jq ".tokens.\"$username\" = {\"token\": \"$token\", \"roles\": \"$roles\", \"status\": \"$status\"}" "$TOKEN_FILE" > "${TOKEN_FILE}.tmp" && mv "${TOKEN_FILE}.tmp" "$TOKEN_FILE"
  
  echo ""
  echo "📦 $username ($roles)"
  echo "────────────────────────────────"
  echo "Token: $token"
  echo "Status: $status"
  echo ""
done

echo "✅ Tokens saved to: $TOKEN_FILE"
echo ""
echo "To use token in API requests:"
echo "  curl -H 'Authorization: Bearer <TOKEN>' https://app.synergytechhub.com/api/v1/endpoint"
