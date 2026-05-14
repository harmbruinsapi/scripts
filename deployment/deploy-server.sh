#!/bin/bash
set -e

echo "🔒 EU-Sovereign Architecture Deployment"
echo ""

# Load images
echo "Loading Docker images..."
docker load -i backend-image.tar.gz
docker load -i frontend-image.tar.gz

# Deploy to testtest stack
echo ""
echo "Deploying to TESTTEST stack..."
cd ~/synergytechhub
docker-compose -f docker-compose.yml -p testtest down 2>/dev/null || true
docker-compose -f docker-compose.yml -p testtest up -d --force-recreate

# Deploy to development stack if it exists
if docker ps --filter name=development_backend -q | grep -q .; then
    echo ""
    echo "Deploying to DEVELOPMENT stack..."
    docker-compose -f docker-compose.yml -p development down 2>/dev/null || true
    docker-compose -f docker-compose.yml -p development up -d --force-recreate
fi

echo ""
echo "✅ EU-Sovereign deployment complete!"
docker ps --filter name=testtest --format 'table {{.Names}}\t{{.Status}}'
