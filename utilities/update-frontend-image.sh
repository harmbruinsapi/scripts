#!/bin/bash

echo "=========================================="
echo "🔄 Updating Frontend Image"
echo "=========================================="

cd /home/ghrunner/synergytechhub || exit 1

echo ""
echo "🔐 Logging in to GitHub Container Registry..."
echo "$GH_TOKEN" | docker login ghcr.io -u harmbruinsapi --password-stdin

echo ""
echo "📥 Pulling latest frontend image..."
docker pull ghcr.io/harmbruinsapi/synergytechhub/frontend:main

echo ""
echo "🏷️ Tagging as project-frontend:latest..."
docker tag ghcr.io/harmbruinsapi/synergytechhub/frontend:main project-frontend:latest

echo ""
echo "🛑 Stopping frontend container..."
docker compose stop frontend || true
docker compose rm -f frontend || true

echo ""
echo "⏳ Waiting for port to be released..."
sleep 3

echo ""
echo "🚀 Starting frontend with new image..."
docker compose up -d --no-deps frontend

echo ""
echo "⏳ Waiting for frontend to start..."
sleep 10

echo ""
echo "🔍 Checking frontend health..."
if curl -sf http://localhost:3000 > /dev/null 2>&1; then
    echo "✅ Frontend is healthy"
else
    echo "⚠️ Frontend health check failed, showing logs:"
    docker compose logs frontend --tail=30
fi

echo ""
echo "📋 Frontend container status:"
docker compose ps frontend

echo ""
echo "=========================================="
echo "✅ Frontend update complete!"
echo "=========================================="
echo "🌐 URL: https://app.synergytechhub.com"
echo "💡 Clear browser cache (Ctrl+Shift+R) and refresh"
echo "=========================================="
