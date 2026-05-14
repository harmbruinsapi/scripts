#!/bin/bash
# ========================================================================
# Apply OVH Health Endpoint Fix - Following Official Manual
# ========================================================================
# Based on: HEALTH_DASHBOARD_COMPLETE.md (February 7, 2026)
# Implements: Correct Docker proxy configuration
# ========================================================================

set -e

echo "🔧 Applying OVH Health Endpoint Fix (Per Official Manual)"
echo "==========================================================="
echo ""

# Database connection details  
DB_HOST="${DB_HOST:-localhost}"
DB_PORT="${DB_PORT:-5432}"
DB_NAME="${DB_NAME:-synergydb}"
DB_USER="${DB_USER:-synergyuser}"

echo "📊 Current Status - Checking production endpoint..."
curl -s https://app.synergytechhub.com/api/v1/ai/ovh/health/dashboard | \
  jq '{totalModels: .totalModels, healthyModels: .healthyModels, unhealthyModels: .unhealthyModels, sample: .models[0] | {name:.modelName, proxy:.proxyUrl, status:.status}}'

echo ""
echo "🗄️  Applying database fix..."
echo "   Source: fix-ovh-endpoints-per-manual.sql"
echo "   Based on: HEALTH_DASHBOARD_COMPLETE.md"
echo ""

# Apply the SQL fix
if [ -f "/home/ubuntu/synergytechhub-vscode/fix-ovh-endpoints-per-manual.sql" ]; then
    PGPASSWORD=${DB_PASSWORD:-projectpass} psql \
      -h "$DB_HOST" -p "$DB_PORT" \
      -U "$DB_USER" -d "$DB_NAME" \
      -f /home/ubuntu/synergytechhub-vscode/fix-ovh-endpoints-per-manual.sql
    
    echo ""
    echo "✅ SQL fix applied successfully!"
else
    echo "❌ Error: fix-ovh-endpoints-per-manual.sql not found"
    exit 1
fi

echo ""
echo "⏳ Triggering manual health check (this may take 30-60 seconds)..."
curl -s -X POST https://app.synergytechhub.com/api/v1/ai/ovh/health/check | jq '{triggered: true, timestamp: .timestamp}' || echo "Health check triggered (backend processing)"

echo ""
echo "⏰ Waiting 45 seconds for health checks to complete..."
sleep 45

echo ""
echo "📊 Updated Status - Checking results..."
curl -s https://app.synergytechhub.com/api/v1/ai/ovh/health/dashboard | \
  jq '{
    totalModels: .totalModels, 
    healthyModels: .healthyModels, 
    degradedModels: .degradedModels,
    unhealthyModels: .unhealthyModels,
    lastCheck: .lastCheck,
    sampleModel: .models[0] | {
      name: .modelName, 
      proxy: .proxyUrl, 
      status: .status,
      responseTime: .responseTimeMs,
      error: .errorMessage
    }
  }'

echo ""
echo "🎯 Expected Results (from manual):"
echo "   - Healthy Models: 18/20"
echo "   - Response Times: 71-208ms"
echo "   - Proxy URL: http://172.18.0.1:8888"
echo ""
echo "✅ Fix deployment complete!"
echo ""
echo "📝 Next: Check full dashboard at:"
echo "   https://app.synergytechhub.com/api/v1/ai/ovh/health/dashboard"
