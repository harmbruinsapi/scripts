#!/bin/bash

echo "🔍 Checking Docker containers..."
docker ps

echo ""
echo "🔍 Finding frontend container..."
FRONTEND_CONTAINER=$(docker ps --format '{{.Names}}' | grep -i frontend | head -n 1)

if [ -z "$FRONTEND_CONTAINER" ]; then
    echo "❌ Frontend container not found"
    echo "Available containers:"
    docker ps --format '{{.Names}}'
    exit 1
fi

echo "✅ Found frontend container: $FRONTEND_CONTAINER"
echo ""
echo "🔄 Restarting frontend container..."
docker restart $FRONTEND_CONTAINER

echo ""
echo "⏳ Waiting for container to start..."
sleep 5

echo ""
echo "📋 Container logs (last 20 lines):"
docker logs --tail 20 $FRONTEND_CONTAINER

echo ""
echo "✅ Frontend restarted!"
echo "🌐 Clear your browser cache (Ctrl+Shift+R) and refresh the page"
