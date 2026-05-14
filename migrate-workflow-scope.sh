#!/bin/bash
# Database Migration Script for workflow_scope column
# Run this BEFORE deploying the new backend version

set -e

echo "🔧 Running database migration for workflow_scope column..."

# Get database connection from environment or use defaults
DB_HOST="${POSTGRES_HOST:-postgres}"
DB_PORT="${POSTGRES_PORT:-5432}"
DB_NAME="${POSTGRES_DB:-synergy}"
DB_USER="${POSTGRES_USER:-synergy_user}"
PGPASSWORD="${POSTGRES_PASSWORD:-synergy_password}"

export PGPASSWORD

# Test database connection
echo "📡 Testing database connection..."
if ! psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" -c '\q' 2>/dev/null; then
    echo "❌ Failed to connect to database"
    echo "Connection details: $DB_USER@$DB_HOST:$DB_PORT/$DB_NAME"
    exit 1
fi

echo "✅ Database connection successful"

# Apply migration
echo "🔄 Applying workflow_scope migration..."
psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" << 'EOF'
-- Migration: Add workflow_scope column
-- Date: 2026-02-03
-- Description: Add workflow scoping to separate admin and user workflows

BEGIN;

-- Step 1: Add column as nullable first
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'workflows' AND column_name = 'workflow_scope'
    ) THEN
        ALTER TABLE workflows ADD COLUMN workflow_scope VARCHAR(20);
        RAISE NOTICE 'Added workflow_scope column';
    ELSE
        RAISE NOTICE 'workflow_scope column already exists';
    END IF;
END $$;

-- Step 2: Set default value for existing rows
UPDATE workflows SET workflow_scope = 'ADMIN' WHERE workflow_scope IS NULL;

-- Step 3: Now make it NOT NULL with a default
ALTER TABLE workflows 
    ALTER COLUMN workflow_scope SET NOT NULL,
    ALTER COLUMN workflow_scope SET DEFAULT 'ADMIN';

-- Step 4: Add shared_with_users column for future sharing feature
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'workflows' AND column_name = 'shared_with_users'
    ) THEN
        ALTER TABLE workflows ADD COLUMN shared_with_users TEXT;
        RAISE NOTICE 'Added shared_with_users column';
    ELSE
        RAISE NOTICE 'shared_with_users column already exists';
    END IF;
END $$;

-- Step 5: Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_workflows_scope ON workflows(workflow_scope);
CREATE INDEX IF NOT EXISTS idx_workflows_scope_creator ON workflows(workflow_scope, created_by);

-- Step 6: Add comment
COMMENT ON COLUMN workflows.workflow_scope IS 'Workflow scope: ADMIN (shared among admins) or USER (private to individual user)';

COMMIT;

-- Verify migration
SELECT 
    table_name,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_name = 'workflows' 
  AND column_name IN ('workflow_scope', 'shared_with_users')
ORDER BY column_name;

EOF

if [ $? -eq 0 ]; then
    echo "✅ Migration completed successfully!"
    echo "📊 Checking workflows table..."
    psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" -c \
        "SELECT COUNT(*) as total_workflows, workflow_scope, COUNT(*) as count FROM workflows GROUP BY workflow_scope;"
else
    echo "❌ Migration failed!"
    exit 1
fi

unset PGPASSWORD
