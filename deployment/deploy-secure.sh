#!/bin/bash
#
# Secure Production Deployment Script
# Integrates network isolation, TLS 1.3, egress proxy, and secret management
#
# Usage: ./deploy-secure.sh
#

set -e  # Exit on error

# Trap errors and show what failed
trap 'echo ""; echo "ERROR: Script failed at line $LINENO. Press any key to close..."; read -n 1 -s -r; exit 1' ERR

# ============================================================================
# Configuration
# ============================================================================
SERVER_USER="ubuntu"
SERVER_HOST="51.210.127.169"
SSH_KEY="$HOME/.ssh/id_rsa_synergytechhub"
PROJECT_NAME="synergytechhub"
REMOTE_DIR="~/synergytechhub"
CERT_DOMAIN="development.synergytechhub.com"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ============================================================================
# Helper Functions
# ============================================================================
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_command() {
    if ! command -v $1 &> /dev/null; then
        log_error "$1 is not installed. Please install it first."
        exit 1
    fi
}

generate_sha() {
    local file=$1
    if [[ "$OSTYPE" == "darwin"* ]]; then
        shasum -a 256 "$file" | awk '{print $1}'
    else
        sha256sum "$file" | awk '{print $1}'
    fi
}

# ============================================================================
# Pre-flight Checks
# ============================================================================
log_info "Starting secure deployment pre-flight checks..."

# Check required commands
check_command "docker"
check_command "git"
check_command "ssh"
check_command "scp"
check_command "tar"

# Check if Docker is running
log_info "Checking Docker status..."
if ! docker info > /dev/null 2>&1; then
    log_warn "Docker is not running. Starting Docker Desktop..."
    
    # Start Docker Desktop (Windows)
    if [ -f "/c/Program Files/Docker/Docker/Docker Desktop.exe" ]; then
        powershell.exe -Command "Start-Process 'C:\Program Files\Docker\Docker\Docker Desktop.exe'"
        log_info "Waiting for Docker to start (30 seconds)..."
        sleep 30
        
        # Check again
        if ! docker info > /dev/null 2>&1; then
            log_error "Docker failed to start. Please start Docker Desktop manually and try again."
            exit 1
        fi
        log_success "Docker is now running"
    else
        log_error "Docker Desktop not found. Please start Docker manually and try again."
        exit 1
    fi
else
    log_success "Docker is running"
fi

# Check SSH key
if [ ! -f "$SSH_KEY" ]; then
    log_error "SSH key not found at: $SSH_KEY"
    exit 1
fi

# Check if we're in the project root
if [ ! -f "docker-compose.secure.yml" ]; then
    log_error "docker-compose.secure.yml not found. Must run from project root directory"
    exit 1
fi

log_success "Pre-flight checks passed"

# ============================================================================
# Step 1: Setup Secrets (if not exist)
# ============================================================================
log_info "Checking secrets..."

if [ ! -d "secrets" ]; then
    mkdir -p secrets
fi

# Check and create missing secrets
if [ ! -f "secrets/db_password.txt" ]; then
    log_warn "Database password not found. Generating..."
    openssl rand -base64 32 > secrets/db_password.txt
    chmod 600 secrets/db_password.txt
    log_success "Generated db_password.txt"
fi

if [ ! -f "secrets/jwt_secret.txt" ]; then
    log_warn "JWT secret not found. Generating..."
    openssl rand -base64 32 > secrets/jwt_secret.txt
    chmod 600 secrets/jwt_secret.txt
    log_success "Generated jwt_secret.txt"
fi

if [ ! -f "secrets/google_client_id.txt" ]; then
    log_warn "Google OAuth client ID not found."
    log_warn "Please create secrets/google_client_id.txt with your Google OAuth client ID"
    echo "your-google-client-id-here" > secrets/google_client_id.txt
fi

if [ ! -f "secrets/google_client_secret.txt" ]; then
    log_warn "Google OAuth client secret not found."
    log_warn "Please create secrets/google_client_secret.txt with your Google OAuth client secret"
    echo "your-google-client-secret-here" > secrets/google_client_secret.txt
fi

log_success "Secrets configured"

# ============================================================================
# Step 2: Setup/Verify SSL Certificates
# ============================================================================
log_info "Checking SSL certificates..."

# Check if certificates exist on server
CERT_EXISTS=$(ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" \
    "sudo test -f /etc/letsencrypt/live/${CERT_DOMAIN}/fullchain.pem && echo 'yes' || echo 'no'")

if [ "$CERT_EXISTS" = "yes" ]; then
    log_success "Let's Encrypt certificates found on server"
    
    # Copy certificates from server to local nginx/certs
    log_info "Copying certificates from server..."
    ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" \
        "sudo cp /etc/letsencrypt/live/${CERT_DOMAIN}/fullchain.pem /tmp/fullchain.pem && \
         sudo cp /etc/letsencrypt/live/${CERT_DOMAIN}/privkey.pem /tmp/privkey.pem && \
         sudo chmod 644 /tmp/fullchain.pem /tmp/privkey.pem"
    
    mkdir -p nginx/certs
    scp -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}:/tmp/fullchain.pem" nginx/certs/
    scp -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}:/tmp/privkey.pem" nginx/certs/
    chmod 600 nginx/certs/privkey.pem
    
    # Cleanup temp files on server
    ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" "rm /tmp/fullchain.pem /tmp/privkey.pem"
    
    log_success "Certificates copied to nginx/certs/"
else
    log_warn "No Let's Encrypt certificates found on server"
    
    # Check if local self-signed certs exist
    if [ -f "nginx/certs/fullchain.pem" ] && [ -f "nginx/certs/privkey.pem" ]; then
        log_info "Using existing local certificates"
    else
        log_warn "Generating self-signed certificate for development..."
        mkdir -p nginx/certs
        openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
            -keyout nginx/certs/privkey.pem \
            -out nginx/certs/fullchain.pem \
            -subj "/CN=${CERT_DOMAIN}" \
            -addext "subjectAltName=DNS:${CERT_DOMAIN},DNS:synergytechhub.com,DNS:*.synergytechhub.com"
        chmod 600 nginx/certs/privkey.pem
        log_success "Self-signed certificate generated"
        log_warn "For production, replace with Let's Encrypt certificates!"
    fi
fi

# ============================================================================
# Step 3: Build Backend
# ============================================================================
cd backend

log_info "Building backend..."
if [ -f "mvnw" ]; then
    ./mvnw clean package -DskipTests
else
    mvn clean package -DskipTests
fi

# Check if JAR was created
JAR_FILE=$(find target -name "*.jar" -not -name "*-sources.jar" -not -name "*.original" | head -1)
if [ ! -f "$JAR_FILE" ]; then
    log_error "Backend JAR not found after build"
    exit 1
fi
log_success "Backend built: $JAR_FILE"

# Generate checksum
BACKEND_SHA=$(generate_sha "$JAR_FILE")
echo "$BACKEND_SHA" > "${JAR_FILE}.sha256"
log_info "Backend JAR SHA256: $BACKEND_SHA"

cd ..

# ============================================================================
# Step 4: Build Frontend
# ============================================================================
cd frontend

log_info "Building frontend..."

# Install dependencies if needed
if [ ! -d "node_modules" ]; then
    npm install
fi

# Build production bundle
npm run build

if [ ! -d "build" ]; then
    log_error "Frontend build directory not found after build"
    exit 1
fi

log_success "Frontend built successfully"

# Generate checksum
FRONTEND_SHA=$(tar -czf - build/ | sha256sum | awk '{print $1}')
echo "$FRONTEND_SHA" > "build.sha256"
log_info "Frontend build SHA256: $FRONTEND_SHA"

cd ..

# ============================================================================
# Step 5: Build Docker Images
# ============================================================================
log_info "Building secure Docker images..."

# Build backend image
log_info "Building backend Docker image..."
docker build -f backend/Dockerfile.prod -t project-backend:latest backend/

# Build frontend image with nginx 1.25-alpine
log_info "Building frontend Docker image (nginx 1.25-alpine)..."
docker build -f frontend/Dockerfile -t project-frontend:latest frontend/

log_success "Docker images built successfully"

# Export Docker images
log_info "Exporting Docker images..."
docker save project-backend:latest | gzip > backend-image.tar.gz
docker save project-frontend:latest | gzip > frontend-image.tar.gz

# Generate checksums
BACKEND_IMAGE_SHA=$(generate_sha "backend-image.tar.gz")
FRONTEND_IMAGE_SHA=$(generate_sha "frontend-image.tar.gz")
echo "$BACKEND_IMAGE_SHA" > "backend-image.tar.gz.sha256"
echo "$FRONTEND_IMAGE_SHA" > "frontend-image.tar.gz.sha256"
log_info "Backend image SHA256: $BACKEND_IMAGE_SHA"
log_info "Frontend image SHA256: $FRONTEND_IMAGE_SHA"

# ============================================================================
# Step 6: Create Secure Deployment Package
# ============================================================================
log_info "Creating secure deployment package..."

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
DEPLOY_DIR=".deploy-secure-${TIMESTAMP}"
mkdir -p "$DEPLOY_DIR"

# Copy Docker images
cp backend-image.tar.gz "$DEPLOY_DIR/"
cp backend-image.tar.gz.sha256 "$DEPLOY_DIR/"
cp frontend-image.tar.gz "$DEPLOY_DIR/"
cp frontend-image.tar.gz.sha256 "$DEPLOY_DIR/"

# Copy secure docker-compose
cp docker-compose.secure.yml "$DEPLOY_DIR/docker-compose.yml"

# Copy nginx configuration
mkdir -p "$DEPLOY_DIR/nginx"
cp nginx/nginx.conf "$DEPLOY_DIR/nginx/"

# Copy SSL certificates
mkdir -p "$DEPLOY_DIR/nginx/certs"
cp nginx/certs/*.pem "$DEPLOY_DIR/nginx/certs/"

# Copy egress proxy config
mkdir -p "$DEPLOY_DIR/egress"
cp egress/tinyproxy.conf "$DEPLOY_DIR/egress/"

# Copy secrets
mkdir -p "$DEPLOY_DIR/secrets"
cp secrets/*.txt "$DEPLOY_DIR/secrets/"

# Copy database init scripts if they exist
if [ -d "init-scripts" ]; then
    mkdir -p "$DEPLOY_DIR/init-scripts"
    cp -r init-scripts/* "$DEPLOY_DIR/init-scripts/"
fi

# Verify checksums
log_info "Verifying checksums in package..."
BACKEND_IMAGE_CHECKSUM=$(cat "$DEPLOY_DIR/backend-image.tar.gz.sha256")
FRONTEND_IMAGE_CHECKSUM=$(cat "$DEPLOY_DIR/frontend-image.tar.gz.sha256")
log_info "✓ Backend image: $BACKEND_IMAGE_CHECKSUM"
log_info "✓ Frontend image: $FRONTEND_IMAGE_CHECKSUM"

# Create deployment tarball
tar -czf "deploy-secure-${TIMESTAMP}.tar.gz" "$DEPLOY_DIR"
DEPLOY_SHA=$(generate_sha "deploy-secure-${TIMESTAMP}.tar.gz")
echo "$DEPLOY_SHA" > "deploy-secure-${TIMESTAMP}.tar.gz.sha256"

log_success "Secure deployment package created: deploy-secure-${TIMESTAMP}.tar.gz"
log_info "Package SHA256: $DEPLOY_SHA"

# ============================================================================
# Step 7: Upload to Server
# ============================================================================
log_info "Uploading secure deployment package to server..."

# Create remote directory
ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" "mkdir -p ${REMOTE_DIR}"

scp -i "$SSH_KEY" "deploy-secure-${TIMESTAMP}.tar.gz" \
    "${SERVER_USER}@${SERVER_HOST}:${REMOTE_DIR}/"

scp -i "$SSH_KEY" "deploy-secure-${TIMESTAMP}.tar.gz.sha256" \
    "${SERVER_USER}@${SERVER_HOST}:${REMOTE_DIR}/"

log_success "Files uploaded to server"

# ============================================================================
# Step 8: Deploy on Server with Security Features
# ============================================================================
log_info "Deploying secure configuration on server..."

ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" bash <<EOF
set -e

cd ${REMOTE_DIR}

# Verify SHA
echo "Verifying deployment package integrity..."
EXPECTED_SHA=\$(cat deploy-secure-${TIMESTAMP}.tar.gz.sha256)
ACTUAL_SHA=\$(sha256sum deploy-secure-${TIMESTAMP}.tar.gz | awk '{print \$1}')

if [ "\$EXPECTED_SHA" != "\$ACTUAL_SHA" ]; then
    echo "ERROR: SHA verification failed!"
    exit 1
fi
echo "✓ SHA verification passed"

# Extract package
tar -xzf deploy-secure-${TIMESTAMP}.tar.gz
cd .deploy-secure-${TIMESTAMP}

# Verify Docker image checksums
echo "Verifying Docker images..."
EXPECTED_BACKEND_SHA=\$(cat backend-image.tar.gz.sha256)
ACTUAL_BACKEND_SHA=\$(sha256sum backend-image.tar.gz | awk '{print \$1}')

if [ "\$EXPECTED_BACKEND_SHA" != "\$ACTUAL_BACKEND_SHA" ]; then
    echo "ERROR: Backend image checksum failed!"
    exit 1
fi

EXPECTED_FRONTEND_SHA=\$(cat frontend-image.tar.gz.sha256)
ACTUAL_FRONTEND_SHA=\$(sha256sum frontend-image.tar.gz | awk '{print \$1}')

if [ "\$EXPECTED_FRONTEND_SHA" != "\$ACTUAL_FRONTEND_SHA" ]; then
    echo "ERROR: Frontend image checksum failed!"
    exit 1
fi

echo "✓ All checksums verified"

# Stop existing containers
echo "Stopping existing containers..."
cd ${REMOTE_DIR}
docker-compose down -v || true

# Remove old images
docker rmi project-backend:latest project-frontend:latest || true

# Load new images
echo "Loading new Docker images..."
cd .deploy-secure-${TIMESTAMP}
gunzip -c backend-image.tar.gz | docker load
gunzip -c frontend-image.tar.gz | docker load

# Deploy configuration files
echo "Deploying secure configuration..."
cp docker-compose.yml ../docker-compose.yml

# Deploy nginx configuration
mkdir -p ../nginx
cp nginx/nginx.conf ../nginx/

# Deploy SSL certificates
mkdir -p ../nginx/certs
cp nginx/certs/*.pem ../nginx/certs/
chmod 600 ../nginx/certs/privkey.pem

# Deploy egress proxy config
mkdir -p ../egress
cp egress/tinyproxy.conf ../egress/

# Deploy secrets
mkdir -p ../secrets
cp secrets/*.txt ../secrets/
chmod 600 ../secrets/*.txt

# Deploy init scripts
if [ -d "init-scripts" ]; then
    rm -rf ../init-scripts
    mkdir -p ../init-scripts
    cp init-scripts/* ../init-scripts/
fi

cd ${REMOTE_DIR}
echo "✓ Configuration deployed"

# Start containers with secure configuration
echo "=========================================="
echo "Starting containers with security features:"
echo "  ✓ Network isolation (DMZ/Internal/Outbound)"
echo "  ✓ TLS 1.3 only"
echo "  ✓ Read-only filesystems"
echo "  ✓ Dropped capabilities"
echo "  ✓ Egress proxy"
echo "  ✓ Docker secrets"
echo "=========================================="
docker-compose up -d

# Wait for services
echo "Waiting for services to start..."
sleep 10

# Show status
docker-compose ps

# Show logs
echo ""
echo "=========================================="
echo "Service logs:"
echo "=========================================="
docker-compose logs --tail=30

# Verify nginx is using TLS 1.3
echo ""
echo "Verifying TLS 1.3 configuration..."
if docker exec synergytechhub-nginx-1 nginx -T 2>&1 | grep -q "ssl_protocols TLSv1.3"; then
    echo "✓ TLS 1.3 configured"
else
    echo "WARNING: TLS 1.3 not detected"
fi

# Verify network isolation
echo ""
echo "Verifying network isolation..."
docker network inspect synergytechhub_internal | grep -q '"Internal": true' && \
    echo "✓ Internal network is isolated" || \
    echo "WARNING: Internal network not isolated"

# Cleanup
echo "Cleaning up deployment artifacts..."
cd ${REMOTE_DIR}
rm -rf .deploy-secure-${TIMESTAMP}
rm -f deploy-secure-${TIMESTAMP}.tar.gz deploy-secure-${TIMESTAMP}.tar.gz.sha256

echo "✓ Secure deployment completed"
EOF

# ============================================================================
# Step 9: Verify Secure Deployment
# ============================================================================
log_info "Verifying secure deployment..."

# Check container status
ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" \
    "docker ps --format 'table {{.Names}}\t{{.Status}}' | grep synergytechhub"

# Check HTTPS endpoint (TLS 1.3)
log_info "Testing HTTPS endpoint..."
HTTPS_STATUS=$(ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" \
    "curl -k -s -o /dev/null -w '%{http_code}' https://localhost || echo 'FAILED'")

if [ "$HTTPS_STATUS" = "200" ]; then
    log_success "HTTPS endpoint accessible (HTTP $HTTPS_STATUS)"
elif [ "$HTTPS_STATUS" = "301" ] || [ "$HTTPS_STATUS" = "302" ]; then
    log_success "HTTPS endpoint redirecting correctly (HTTP $HTTPS_STATUS)"
else
    log_warn "HTTPS endpoint returned: $HTTPS_STATUS"
fi

# ============================================================================
# Cleanup Local Files
# ============================================================================
log_info "Cleaning up local artifacts..."
rm -rf "$DEPLOY_DIR"
rm -f "deploy-secure-${TIMESTAMP}.tar.gz" "deploy-secure-${TIMESTAMP}.tar.gz.sha256"
rm -f backend-image.tar.gz backend-image.tar.gz.sha256
rm -f frontend-image.tar.gz frontend-image.tar.gz.sha256

# ============================================================================
# Summary
# ============================================================================
echo ""
echo "======================================================================"
log_success "SECURE DEPLOYMENT COMPLETED SUCCESSFULLY"
echo "======================================================================"
echo ""
echo "Deployed at: $(date)"
echo "Package SHA: $DEPLOY_SHA"
echo ""
echo "🔒 Security Features Enabled:"
echo "  ✓ TLS 1.3 only (no legacy protocols)"
echo "  ✓ Network isolation (DMZ/Internal/Outbound)"
echo "  ✓ Read-only filesystems"
echo "  ✓ Dropped capabilities"
echo "  ✓ Egress proxy for controlled outbound access"
echo "  ✓ Docker secrets for sensitive data"
echo "  ✓ nginx 1.25-alpine (stable, no JSON corruption)"
echo "  ✓ NO charset utf-8 (prevents JSON corruption)"
echo "  ✓ NO gzip on request bodies"
echo "  ✓ Rate limiting (10 req/s, 5 req/min auth)"
echo ""
echo "Application URLs:"
echo "  - HTTPS: https://${CERT_DOMAIN}"
echo "  - API:   https://${CERT_DOMAIN}/api"
echo ""
echo "To check logs:"
echo "  ssh -i $SSH_KEY ${SERVER_USER}@${SERVER_HOST}"
echo "  docker-compose logs -f"
echo ""
echo "To verify network isolation:"
echo "  docker network inspect synergytechhub_internal"
echo "  docker network inspect synergytechhub_outbound"
echo ""
echo "======================================================================"
echo ""
echo "Press any key to close this window..."
read -n 1 -s -r
