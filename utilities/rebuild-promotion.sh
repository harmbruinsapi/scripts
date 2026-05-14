#!/bin/bash
# Script to rebuild promotion website with correct API URL on server

set -e

echo "🔧 Rebuilding promotion website with correct API URL..."

# Variables
GITHUB_WORKSPACE="/home/ghrunner/actions-runner/_work/synergytechhub/synergytechhub"
API_URL="https://app.synergytechhub.com/provisioning"

# Build with correct API URL (skip git pull - code already there)
cd $GITHUB_WORKSPACE/Project/promotion-website || exit 1
sudo docker build \
  --build-arg NEXT_PUBLIC_PROVISIONING_API_URL=$API_URL \
  -t project-promotion-website:latest \
  .

# Restart the container
cd $GITHUB_WORKSPACE/Project
sudo docker compose up -d --no-deps --force-recreate promotion-website

echo "✅ Promotion website rebuilt and restarted!"
echo "🌐 Admin panel should now connect to: $API_URL"
