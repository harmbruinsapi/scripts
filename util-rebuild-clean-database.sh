#!/bin/bash
# Rebuild Stack with Clean Database

echo "🛑 Stopping all containers..."
docker-compose down

echo "🗑️  Removing database volume (this deletes ALL data)..."
docker volume rm synergytechhub_postgres-data 2>/dev/null || echo "Volume doesn't exist or already removed"

echo "🚀 Starting containers with fresh database..."
docker-compose up -d

echo "⏳ Waiting for backend to start and run migrations..."
sleep 15

echo "📋 Checking migration status..."
docker exec synergy-postgres psql -U synergyuser -d synergydb -c "
SELECT version, description, installed_on, success 
FROM flyway_schema_history 
ORDER BY installed_rank DESC 
LIMIT 5;
"

echo ""
echo "✅ Stack rebuilt with clean database!"
echo ""
echo "🔑 Default credentials:"
echo "  Admin: admin / admin123"
echo "  User: user / user123"
echo ""
echo "📊 Database:"
echo "  Host: localhost:5432"
echo "  Database: synergydb"
echo "  User: synergyuser"
echo "  Password: projectpass"
echo ""
echo "🌐 Services:"
echo "  Backend: http://localhost:8080"
echo "  Frontend: http://localhost"
echo "  Swagger: http://localhost:8080/swagger-ui.html"
