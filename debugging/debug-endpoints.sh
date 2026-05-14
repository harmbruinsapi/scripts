#!/bin/bash
# Debug failing endpoints using curl with JWT token
# Usage: ./debug-endpoints.sh <jwt-token>

if [ -z "$1" ]; then
    echo "❌ JWT token required!"
    echo "Usage: $0 <jwt-token>"
    echo ""
    echo "To get your JWT token:"
    echo "1. Open browser DevTools (F12)"
    echo "2. Go to Application > Local Storage > app.synergytechhub.com"
    echo "3. Find 'authToken' and copy its value"
    echo ""
    exit 1
fi

JWT_TOKEN="$1"
API_BASE="https://app.synergytechhub.com/api"

echo "🔍 Testing failing endpoints with JWT authentication..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Test bias monitoring endpoints
echo "1️⃣  Testing Bias Monitoring - /v1/ai/bias-monitoring/metrics"
echo "Command: curl -H \"Authorization: Bearer \$JWT_TOKEN\" \"$API_BASE/v1/ai/bias-monitoring/metrics\""
echo "Response:"
curl -s -H "Authorization: Bearer $JWT_TOKEN" \
     -H "Content-Type: application/json" \
     "$API_BASE/v1/ai/bias-monitoring/metrics" | jq '.' 2>/dev/null || curl -s -H "Authorization: Bearer $JWT_TOKEN" "$API_BASE/v1/ai/bias-monitoring/metrics"
echo ""
echo ""

echo "2️⃣  Testing Bias Monitoring - /v1/ai/bias-monitoring/four-fifths"
curl -s -H "Authorization: Bearer $JWT_TOKEN" \
     -H "Content-Type: application/json" \
     "$API_BASE/v1/ai/bias-monitoring/four-fifths" | jq '.' 2>/dev/null || curl -s -H "Authorization: Bearer $JWT_TOKEN" "$API_BASE/v1/ai/bias-monitoring/four-fifths"
echo ""
echo ""

echo "3️⃣  Testing Incidents - /v1/ai/incidents"
curl -s -H "Authorization: Bearer $JWT_TOKEN" \
     -H "Content-Type: application/json" \
     "$API_BASE/v1/ai/incidents" | jq '.' 2>/dev/null || curl -s -H "Authorization: Bearer $JWT_TOKEN" "$API_BASE/v1/ai/incidents"
echo ""
echo ""

echo "4️⃣  Testing Feedback - /v1/feedback/pending"
curl -s -H "Authorization: Bearer $JWT_TOKEN" \
     -H "Content-Type: application/json" \
     "$API_BASE/v1/feedback/pending" | jq '.' 2>/dev/null || curl -s -H "Authorization: Bearer $JWT_TOKEN" "$API_BASE/v1/feedback/pending"
echo ""
echo ""

echo "5️⃣  Testing Health - /health"
curl -s -H "Authorization: Bearer $JWT_TOKEN" \
     -H "Content-Type: application/json" \
     "$API_BASE/health" | jq '.' 2>/dev/null || curl -s -H "Authorization: Bearer $JWT_TOKEN" "$API_BASE/health"
echo ""
echo ""

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ Testing complete!"
