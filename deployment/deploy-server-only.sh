#!/bin/bash

# Quick Server Deployment Script
# Assumes deployment package is already on the server
# Usage: ./deploy-server-only.sh [package-name]

set -e

# Configuration
SERVER_USER="ubuntu"
SERVER_HOST="213.32.24.176"
SSH_KEY="$HOME/.ssh/id_ed25519_synergy_new"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

log_step() {
    echo -e "\n${BLUE}======================================================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}======================================================================${NC}"
}

log_success() {
    echo -e "${GREEN}[✓ SUCCESS]${NC} $1"
}

log_info() {
    echo -e "${CYAN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[⚠ WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[✗ ERROR]${NC} $1"
    exit 1
}

# Get the latest deployment package name from server
log_step "Finding Latest Deployment Package"
LATEST_PACKAGE=$(ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" "cd ~/synergytechhub && ls -t deploy-*.tar.gz 2>/dev/null | head -1" || echo "")

if [ -z "$LATEST_PACKAGE" ]; then
    log_error "No deployment package found on server. Please run full deployment first."
fi

log_info "Latest package: $LATEST_PACKAGE"

# Deploy on server
log_step "Deploying on Production Server"

ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" bash <<ENDSSH
set -e

# Colors for remote output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

log_remote() {
    echo -e "\${BLUE}[REMOTE]\${NC} \$1"
}

log_remote_success() {
    echo -e "\${GREEN}[REMOTE ✓]\${NC} \$1"
}

log_remote_warn() {
    echo -e "\${YELLOW}[REMOTE ⚠]\${NC} \$1"
}

cd ~/synergytechhub

log_remote "Using package: $LATEST_PACKAGE"

# Extract deployment package
log_remote "Extracting deployment package..."
DEPLOY_DIR=\$(basename "$LATEST_PACKAGE" .tar.gz)
log_remote "Deploy directory: .\$DEPLOY_DIR"

# Remove old extraction if exists
rm -rf ".\$DEPLOY_DIR"

# Extract fresh
tar -xzf "$LATEST_PACKAGE"
log_remote_success "Package extracted"

# Change to deployment directory
cd ".\$DEPLOY_DIR"
log_remote "Changed to directory: \$(pwd)"

# Verify checksums
log_remote "Verifying Docker image checksums..."
EXPECTED_BACKEND_IMAGE_SHA=\$(cat backend-image.tar.gz.sha256)
ACTUAL_BACKEND_IMAGE_SHA=\$(sha256sum backend-image.tar.gz | awk '{print \$1}')

if [ "\$EXPECTED_BACKEND_IMAGE_SHA" != "\$ACTUAL_BACKEND_IMAGE_SHA" ]; then
    echo -e "\${RED}[ERROR]\${NC} Backend image checksum verification failed!"
    exit 1
fi

EXPECTED_FRONTEND_IMAGE_SHA=\$(cat frontend-image.tar.gz.sha256)
ACTUAL_FRONTEND_IMAGE_SHA=\$(sha256sum frontend-image.tar.gz | awk '{print \$1}')

if [ "\$EXPECTED_FRONTEND_IMAGE_SHA" != "\$ACTUAL_FRONTEND_IMAGE_SHA" ]; then
    echo -e "\${RED}[ERROR]\${NC} Frontend image checksum verification failed!"
    exit 1
fi

log_remote_success "Backend image verified"
log_remote_success "Frontend image verified"

# Stop existing containers
log_remote "Stopping existing containers..."
cd ~/synergytechhub
docker compose down || true

# Remove old Docker images
log_remote "Removing old Docker images..."
docker rmi project-backend:latest 2>/dev/null && log_remote_success "Backend image removed" || log_remote_warn "Backend image not found"
docker rmi project-frontend:latest 2>/dev/null && log_remote_success "Frontend image removed" || log_remote_warn "Frontend image not found"
docker rmi project-promotion-website:latest 2>/dev/null && log_remote_success "Promotion website image removed" || log_remote_warn "Promotion website image not found"
docker rmi project-provisioning-service:latest 2>/dev/null && log_remote_success "Provisioning service image removed" || log_remote_warn "Provisioning service image not found"

# Load new Docker images
log_remote "Loading new Docker images..."
cd ~/synergytechhub/.\$DEPLOY_DIR

docker load -i backend-image.tar.gz
log_remote_success "Backend image loaded"

docker load -i frontend-image.tar.gz
log_remote_success "Frontend image loaded"

docker load -i promotion-website-image.tar.gz
log_remote_success "Promotion website image loaded"

docker load -i provisioning-service-image.tar.gz
log_remote_success "Provisioning service image loaded"

# Copy configuration files
log_remote "Updating configuration files..."
cd ~/synergytechhub/.\$DEPLOY_DIR

# Backup existing configs
cp ~/synergytechhub/docker-compose.yml ~/synergytechhub/docker-compose.yml.bak 2>/dev/null || true
cp ~/synergytechhub/.env ~/synergytechhub/.env.bak 2>/dev/null || true

# Copy new configs
cp docker-compose.yml ~/synergytechhub/
log_remote_success "docker-compose.yml updated"

# Update .env if exists in package
if [ -f .env ]; then
    cp .env ~/synergytechhub/
    log_remote_success ".env updated"
fi

# Copy database scripts
if [ -d init-scripts ]; then
    mkdir -p ~/synergytechhub/init-scripts
    cp -r init-scripts/* ~/synergytechhub/init-scripts/
    log_remote_success "Database init scripts updated"
fi

# Deploy provisioning service
if [ -d provisioning-service ]; then
    log_remote "Deploying provisioning service..."
    mkdir -p ~/synergytechhub/provisioning-service
    cp -r provisioning-service/* ~/synergytechhub/provisioning-service/
    log_remote_success "Provisioning service deployed"
fi

# Deploy mini-website template
if [ -d mini-website-template ]; then
    log_remote "Deploying mini-website template..."
    mkdir -p ~/synergytechhub/mini-website-template
    cp -r mini-website-template/* ~/synergytechhub/mini-website-template/
    log_remote_success "Mini-website template deployed"
fi

# Start services
log_remote "Starting services..."
cd ~/synergytechhub
docker compose up -d

log_remote "Waiting for services to start..."
sleep 10

# Check service status
log_remote "Checking service status..."
docker compose ps

log_remote_success "Deployment complete!"
ENDSSH

log_success "Server deployment complete!"

# Show status
log_step "Deployment Summary"
echo ""
echo "✅ Services deployed and started"
echo ""
echo "🌐 Access URLs:"
echo "   Frontend:     https://development.synergytechhub.com"
echo "   Backend API:  https://development.synergytechhub.com/api"
echo "   Promotion:    https://synergytechhub.com"
echo ""
echo "📋 Check logs:"
echo "   ssh -i $SSH_KEY ${SERVER_USER}@${SERVER_HOST} 'cd ~/synergytechhub && docker compose logs -f'"
echo ""
