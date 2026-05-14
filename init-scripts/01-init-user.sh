#!/bin/bash
set -e

# Create database user and database
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
    -- Create user if not exists
    DO \$\$
    BEGIN
        IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'synergyuser') THEN
            CREATE USER synergyuser WITH PASSWORD 'projectpass';
        END IF;
    END
    \$\$;
    
    -- Grant privileges
    GRANT ALL PRIVILEGES ON DATABASE synergydb TO synergyuser;
    
    -- Create pgvector extension if not exists
    CREATE EXTENSION IF NOT EXISTS vector;
    
    -- Grant schema privileges
    GRANT ALL ON SCHEMA public TO synergyuser;
    
    -- Grant default privileges for future objects
    ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO synergyuser;
    ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO synergyuser;
EOSQL

echo "✓ Database user 'synergyuser' created and configured"
