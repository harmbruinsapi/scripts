#!/bin/bash
# ========================================================================
# Execute OVH Model Endpoint Fix on Production Database
# ========================================================================
# This script connects to the production PostgreSQL database and fixes
# all OVH AI model endpoint configurations to restore health checks
# ========================================================================

set -e  # Exit on error

# Configuration
DB_HOST="${DB_HOST:-localhost}"
DB_PORT="${DB_PORT:-5432}"
DB_NAME="${DB_NAME:-synergydb}"
DB_USER="${DB_USER:-synergyuser}"
DB_PASSWORD="${DB_PASSWORD:-projectpass}"

echo "🔧 OVH Model Endpoint Fix Script"
echo "=================================="
echo "Database: $DB_NAME@$DB_HOST:$DB_PORT"
echo "User: $DB_USER"
echo ""

# Check if psql is available
if ! command -v psql &> /dev/null; then
    echo "❌ ERROR: psql client not found. Install with:"
    echo "   sudo apt-get install postgresql-client"
    exit 1
fi

# Test database connection
echo "Testing database connection..."
PGPASSWORD=$DB_PASSWORD psql -h $DB_HOST -p $DB_PORT -U $DB_USER -d $DB_NAME -c "SELECT 1;" > /dev/null 2>&1
if [ $? -ne 0 ]; then
    echo "❌ ERROR: Cannot connect to database"
    echo "   Please verify DB credentials and network access"
    exit 1
fi
echo "✅ Database connection successful"
echo ""

# Show current broken state
echo "📊 Current Model Endpoint Status:"
echo "---------------------------------"
PGPASSWORD=$DB_PASSWORD psql -h $DB_HOST -p $DB_PORT -U $DB_USER -d $DB_NAME << 'EOF'
SELECT 
    CASE 
        WHEN proxy_url IS NULL AND endpoint_url IS NULL THEN '❌ NO CONFIG'
        WHEN proxy_url LIKE '%/v1%' THEN '⚠️ WRONG PATH'
        WHEN proxy_url = 'http://172.18.0.1:8888' THEN '✅ CORRECT'
        ELSE '⚠️ OTHER'
    END AS status,
    COUNT(*) AS count
FROM ovh_ai_models
WHERE enabled = true
GROUP BY 
    CASE 
        WHEN proxy_url IS NULL AND endpoint_url IS NULL THEN '❌ NO CONFIG'
        WHEN proxy_url LIKE '%/v1%' THEN '⚠️ WRONG PATH'
        WHEN proxy_url = 'http://172.18.0.1:8888' THEN '✅ CORRECT'
        ELSE '⚠️ OTHER'
    END
ORDER BY count DESC;
EOF

echo ""
echo "🔄 Applying endpoint fixes..."
echo "-----------------------------"

# Apply the comprehensive fix
PGPASSWORD=$DB_PASSWORD psql -h $DB_HOST -p $DB_PORT -U $DB_USER -d $DB_NAME -f "$(dirname "$0")/fix-all-ovh-model-endpoints-comprehensive.sql"

if [ $? -eq 0 ]; then
    echo ""
    echo "✅ SQL fix applied successfully!"
    echo ""
    
    # Show updated status
    echo "📊 Updated Model Endpoint Status:"
    echo "----------------------------------"
    PGPASSWORD=$DB_PASSWORD psql -h $DB_HOST -p $DB_PORT -U $DB_USER -d $DB_NAME << 'EOF'
SELECT 
    category,
    COUNT(*) as total_models,
    SUM(CASE WHEN enabled = true THEN 1 ELSE 0 END) as enabled_models,
    SUM(CASE WHEN proxy_url = 'http://172.18.0.1:8888' THEN 1 ELSE 0 END) as correctly_configured
FROM ovh_ai_models
GROUP BY category
ORDER BY category;
EOF

    echo ""
    echo "🎯 Next Steps:"
    echo "-------------"
    echo "1. Verify health dashboard: curl https://app.synergytechhub.com/api/v1/ai/ovh/health/dashboard"
    echo "2. Trigger manual health check: curl -X POST https://app.synergytechhub.com/api/v1/ai/ovh/health/check"
    echo "3. Wait 2-3 minutes for health checks to complete"
    echo "4. Check dashboard again - models should now show as HEALTHY"
    echo ""
    echo "🏥 Expected Result:"
    echo "  - 13 Chat/LLM models: HEALTHY"
    echo "  - 3 Embedding models: HEALTHY"
    echo "  - 2 Audio models: HEALTHY"
    echo "  - 2 Image models: DISABLED (not supported yet)"
    echo "  - 2 Guard models: SKIP (custom endpoints)"
    echo ""
    
else
    echo ""
    echo "❌ ERROR: Failed to apply fixes"
    echo "Check the error messages above for details"
    exit 1
fi
