#!/bin/bash
# Rebuild and restart provisioning service
set -e

REPO_PATH="/home/ghrunner/synergytechhub"

echo "🔄 Rebuilding provisioning service..."
cd "$REPO_PATH/Project"

# Build new image with no cache
sg docker -c "docker build --no-cache --network=host -t project-provisioning-service:latest ./provisioning-service"

echo "♻️  Restarting service with force recreate..."
sg docker -c "docker compose up -d --force-recreate provisioning-service"

echo "✅ Provisioning service rebuilt and restarted"
docker ps --filter "name=provisioning-service"
