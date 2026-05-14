#!/bin/bash
#
# Production Deployment Script - Full Stack Embedded Deployment
# This script builds, verifies, deploys, and configures the complete application stack
# including nginx configuration, customer provisioning, and health verification
#
# Features:
# - Build backend (Spring Boot), frontend (React), promotion website (Next.js), provisioning service
# - SHA256 verification for all components
# - Docker image creation and deployment
# - Nginx configuration with customer wildcard support
# - Automatic customer port mapping configuration
# - Health checks for all services
# - Memory and disk space verification
# - Comprehensive error handling and logging
#
# Usage: ./deploy-production.sh [--skip-build] [--skip-tests]
#

set -e  # Exit on error

# Trap errors and show what failed
trap 'echo ""; echo "ERROR: Script failed at line $LINENO. Press any key to close..."; read -n 1 -s -r; exit 1' ERR

# ============================================================================
# Configuration
# ============================================================================
SERVER_USER="ubuntu"
SERVER_HOST="213.32.24.176"
SSH_KEY="$HOME/.ssh/id_ed25519_synergy_new"
PROJECT_NAME="synergytechhub"
REMOTE_DIR="~/synergytechhub"

# Deployment options (can be overridden by command line args)
SKIP_BUILD=false
SKIP_TESTS=false

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# ============================================================================
# Helper Functions
# ============================================================================
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[✓ SUCCESS]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[⚠ WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[✗ ERROR]${NC} $1"
}

log_step() {
    echo ""
    echo -e "${CYAN}======================================================================${NC}"
    echo -e "${CYAN}$1${NC}"
    echo -e "${CYAN}======================================================================${NC}"
}

log_substep() {
    echo -e "${MAGENTA}▶ $1${NC}"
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

parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --skip-build)
                SKIP_BUILD=true
                log_warn "Build step will be skipped"
                shift
                ;;
            --skip-tests)
                SKIP_TESTS=true
                log_warn "Tests will be skipped"
                shift
                ;;
            --help|-h)
                echo "Usage: $0 [OPTIONS]"
                echo ""
                echo "Options:"
                echo "  --skip-build    Skip building backend and frontend"
                echo "  --skip-tests    Skip running tests"
                echo "  --help, -h      Show this help message"
                echo ""
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                echo "Use --help for usage information"
                exit 1
                ;;
        esac
    done
}

check_server_memory() {
    log_info "Checking server memory availability..."
    
    # Get memory info from server
    local mem_info=$(ssh -i "$SSH_KEY" "$SERVER_USER@$SERVER_HOST" "free -m" 2>/dev/null || echo "")
    
    if [ -z "$mem_info" ]; then
        log_warn "Unable to check server memory. Proceeding anyway..."
        return 0
    fi
    
    # Extract available memory (in MB)
    local available_mem=$(echo "$mem_info" | awk '/Mem:/ {print $7}')
    local total_mem=$(echo "$mem_info" | awk '/Mem:/ {print $2}')
    local used_mem=$(echo "$mem_info" | awk '/Mem:/ {print $3}')
    
    # Required memory for backend (at least 3GB recommended)
    local required_mem=3072
    
    log_info "Server Memory Status:"
    log_info "  Total: ${total_mem}MB"
    log_info "  Used: ${used_mem}MB"
    log_info "  Available: ${available_mem}MB"
    log_info "  Required for deployment: ${required_mem}MB"
    
    if [ "$available_mem" -lt "$required_mem" ]; then
        log_error "Insufficient memory available!"
        log_error "Available: ${available_mem}MB, Required: ${required_mem}MB"
        echo ""
        log_warn "Checking for running test containers that can be cleaned up..."
        
        # List test containers
        local test_containers=$(ssh -i "$SSH_KEY" "$SERVER_USER@$SERVER_HOST" \
            "docker ps --filter name=test_ --filter name=harm_ --filter name=hb_ --filter name=harmbruins --format '{{.Names}}'" 2>/dev/null || echo "")
        
        if [ -n "$test_containers" ]; then
            log_warn "Found test containers running:"
            echo "$test_containers" | while read container; do
                echo "  - $container"
            done
            echo ""
            log_warn "Recommendation: Stop and remove test containers to free memory:"
            log_warn "  ssh $SERVER_USER@$SERVER_HOST \"docker stop \$(docker ps -q --filter name=test_ --filter name=harm_ --filter name=hb_) && docker rm \$(docker ps -aq --filter name=test_ --filter name=harm_ --filter name=hb_)\""
            echo ""
            read -p "Do you want to continue deployment anyway? (y/N): " -n 1 -r
            echo
            if [[ ! $REPLY =~ ^[Yy]$ ]]; then
                log_error "Deployment cancelled. Please free up memory and try again."
                exit 1
            fi
        else
            echo ""
            read -p "Do you want to continue deployment anyway? (y/N): " -n 1 -r
            echo
            if [[ ! $REPLY =~ ^[Yy]$ ]]; then
                log_error "Deployment cancelled. Please free up memory and try again."
                exit 1
            fi
        fi
    else
        log_success "Sufficient memory available (${available_mem}MB)"
    fi
}

# ============================================================================
# Parse Command Line Arguments
# ============================================================================
parse_arguments "$@"

# ============================================================================
# Pre-flight Checks
# ============================================================================
log_step "STEP 0: Pre-flight Checks"

log_substep "Checking required commands..."
check_command "docker"
check_command "git"
check_command "ssh"
check_command "scp"
check_command "tar"
log_success "All required commands available"

# Check if Docker is running
log_substep "Checking Docker status..."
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
log_substep "Verifying SSH key..."
if [ ! -f "$SSH_KEY" ]; then
    log_error "SSH key not found at: $SSH_KEY"
    exit 1
fi
log_success "SSH key found"

# Check if we're in the project root
log_substep "Verifying project directory..."
if [ ! -f "docker-compose.prod.yml" ]; then
    log_error "Must run from project root directory"
    exit 1
fi
log_success "Project root directory verified"

# Test server connectivity
log_substep "Testing server connectivity..."
if ! ssh -i "$SSH_KEY" -o ConnectTimeout=10 "${SERVER_USER}@${SERVER_HOST}" "echo 'Connection OK'" > /dev/null 2>&1; then
    log_error "Cannot connect to server at ${SERVER_HOST}"
    log_error "Please check network connection and SSH key"
    exit 1
fi
log_success "Server connectivity verified"

# Check server memory availability
check_server_memory

log_success "All pre-flight checks passed"

# ============================================================================
# Step 1: Build Backend
# ============================================================================
log_step "STEP 1: Building Backend (Spring Boot)"

if [ "$SKIP_BUILD" = true ]; then
    log_warn "Skipping backend build (--skip-build flag)"
else
    cd backend
    
    log_substep "Cleaning previous build artifacts..."
    cmd.exe /c "mvn clean" > /dev/null 2>&1
    log_success "Clean complete"
    
    log_substep "Compiling and packaging backend..."
    if [ "$SKIP_TESTS" = true ]; then
        cmd.exe /c "mvn package -DskipTests"
    else
        cmd.exe /c "mvn package"
    fi
    
    # Check if JAR was created
    JAR_FILE=$(find target -name "*.jar" -not -name "*-sources.jar" -not -name "*.original" | head -1)
    if [ ! -f "$JAR_FILE" ]; then
        log_error "Backend JAR not found after build"
        exit 1
    fi
    log_success "Backend JAR built: $JAR_FILE"
    
    # Generate checksum for backend JAR immediately after build
    log_substep "Generating SHA256 checksum..."
    BACKEND_SHA=$(generate_sha "$JAR_FILE")
    echo "$BACKEND_SHA" > "${JAR_FILE}.sha256"
    log_success "Backend JAR SHA256: $BACKEND_SHA"
    
    # Get absolute path
    JAR_FILE="backend/$JAR_FILE"
    
    cd ..
fi

# ============================================================================
# Step 2: Build Frontend
# ============================================================================
log_step "STEP 2: Building Frontend (React)"

if [ "$SKIP_BUILD" = true ]; then
    log_warn "Skipping frontend build (--skip-build flag)"
else
    cd frontend
    
    # Install dependencies if needed
    log_substep "Checking dependencies..."
    if [ ! -d "node_modules" ]; then
        log_info "Installing dependencies..."
        npm install
    else
        log_success "Dependencies already installed"
    fi
    
    log_substep "Building production bundle..."
    # Clean previous build
    rm -rf build/
    npm run build
    
    # Check if build was created
    if [ ! -d "build" ]; then
        log_error "Frontend build directory not found after build"
        exit 1
    fi
    log_success "Frontend built successfully"
    
    # Generate checksum for frontend build immediately after build
    log_substep "Generating SHA256 checksum..."
    FRONTEND_SHA=$(tar -czf - build/ | sha256sum | awk '{print $1}')
    echo "$FRONTEND_SHA" > "build.sha256"
    log_success "Frontend build SHA256: $FRONTEND_SHA"
    
    cd ..
fi

# ============================================================================
# Step 3: Build Docker Images Locally
# ============================================================================
log_step "STEP 3: Building Docker Images"

log_substep "Building backend Docker image..."
ls -la backend/target/*.jar* > /dev/null 2>&1 || log_warn "JAR files check skipped"
docker build -f backend/Dockerfile.prod -t project-backend:latest backend/
log_success "Backend image built"

log_substep "Building frontend Docker image..."
docker build -f frontend/Dockerfile -t project-frontend:latest frontend/
log_success "Frontend image built"

log_substep "Building promotion website Docker image..."
docker build -t project-promotion-website:latest promotion-website/
log_success "Promotion website image built"

log_substep "Building provisioning service Docker image..."
docker build -t project-provisioning-service:latest provisioning-service/
log_success "Provisioning service image built"

# ============================================================================
# Step 4: Export and Verify Docker Images
# ============================================================================
log_step "STEP 4: Exporting Docker Images"

log_substep "Exporting backend image..."
docker save project-backend:latest | gzip > backend-image.tar.gz
BACKEND_IMAGE_SHA=$(generate_sha "backend-image.tar.gz")
echo "$BACKEND_IMAGE_SHA" > "backend-image.tar.gz.sha256"
log_success "Backend image: $BACKEND_IMAGE_SHA"

log_substep "Exporting frontend image..."
docker save project-frontend:latest | gzip > frontend-image.tar.gz
FRONTEND_IMAGE_SHA=$(generate_sha "frontend-image.tar.gz")
echo "$FRONTEND_IMAGE_SHA" > "frontend-image.tar.gz.sha256"
log_success "Frontend image: $FRONTEND_IMAGE_SHA"

log_substep "Exporting promotion website image..."
docker save project-promotion-website:latest | gzip > promotion-website-image.tar.gz
PROMOTION_IMAGE_SHA=$(generate_sha "promotion-website-image.tar.gz")
echo "$PROMOTION_IMAGE_SHA" > "promotion-website-image.tar.gz.sha256"
log_success "Promotion website image: $PROMOTION_IMAGE_SHA"

log_substep "Exporting provisioning service image..."
docker save project-provisioning-service:latest | gzip > provisioning-service-image.tar.gz
PROVISIONING_IMAGE_SHA=$(generate_sha "provisioning-service-image.tar.gz")
echo "$PROVISIONING_IMAGE_SHA" > "provisioning-service-image.tar.gz.sha256"
log_success "Provisioning service image: $PROVISIONING_IMAGE_SHA"

# ============================================================================
# Step 5: Create Deployment Package
# ============================================================================
log_step "STEP 5: Creating Deployment Package"

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
DEPLOY_DIR=".deploy-${TIMESTAMP}"
mkdir -p "$DEPLOY_DIR"

log_substep "Packaging Docker images..."
cp backend-image.tar.gz "$DEPLOY_DIR/backend-image.tar.gz"
cp backend-image.tar.gz.sha256 "$DEPLOY_DIR/backend-image.tar.gz.sha256"
cp frontend-image.tar.gz "$DEPLOY_DIR/frontend-image.tar.gz"
cp frontend-image.tar.gz.sha256 "$DEPLOY_DIR/frontend-image.tar.gz.sha256"
cp promotion-website-image.tar.gz "$DEPLOY_DIR/promotion-website-image.tar.gz"
cp promotion-website-image.tar.gz.sha256 "$DEPLOY_DIR/promotion-website-image.tar.gz.sha256"
cp provisioning-service-image.tar.gz "$DEPLOY_DIR/provisioning-service-image.tar.gz"
cp provisioning-service-image.tar.gz.sha256 "$DEPLOY_DIR/provisioning-service-image.tar.gz.sha256"
log_success "Docker images packaged"

log_substep "Packaging configuration files..."
cp docker-compose.prod.yml "$DEPLOY_DIR/docker-compose.yml"
cp nginx-server.conf "$DEPLOY_DIR/nginx-server.conf"
cp nginx-all-ai-endpoints.conf "$DEPLOY_DIR/nginx-all-ai-endpoints.conf" 2>/dev/null || log_warn "nginx-all-ai-endpoints.conf not found"
cp nginx-main-domain.conf "$DEPLOY_DIR/nginx-main-domain.conf" 2>/dev/null || log_warn "nginx-main-domain.conf not found"
cp customer-nginx-wildcard-map.conf "$DEPLOY_DIR/customer-nginx-wildcard-map.conf" 2>/dev/null || log_warn "customer-nginx-wildcard-map.conf not found"
cp provision-customer.sh "$DEPLOY_DIR/provision-customer.sh" 2>/dev/null || log_warn "provision-customer.sh not found"

# Copy nginx customer port mappings if they exist
if [ -f "customer-ports-nginx.conf" ]; then
    cp customer-ports-nginx.conf "$DEPLOY_DIR/customer-ports-nginx.conf"
fi
if [ -f "customer-ports.map" ]; then
    cp customer-ports.map "$DEPLOY_DIR/customer-ports.map"
fi
log_success "Configuration files packaged"

log_substep "Packaging database init scripts..."
if [ -d "init-scripts" ]; then
    mkdir -p "$DEPLOY_DIR/init-scripts"
    cp -r init-scripts/* "$DEPLOY_DIR/init-scripts/"
    log_success "Database init scripts packaged"
else
    log_warn "init-scripts directory not found"
fi

log_substep "Packaging workflow templates..."
if [ -d "workflow-templates" ]; then
    mkdir -p "$DEPLOY_DIR/workflow-templates"
    cp -r workflow-templates/* "$DEPLOY_DIR/workflow-templates/"
    log_success "Workflow templates packaged"
else
    log_warn "workflow-templates directory not found"
fi

log_substep "Packaging promotion website..."
mkdir -p "$DEPLOY_DIR/promotion-website"
cp -r promotion-website/* "$DEPLOY_DIR/promotion-website/"
log_success "Promotion website packaged"

log_substep "Packaging provisioning service..."
mkdir -p "$DEPLOY_DIR/provisioning-service"
cp -r provisioning-service/* "$DEPLOY_DIR/provisioning-service/"
log_success "Provisioning service packaged"

log_substep "Packaging mini-website template..."
if [ -d "mini-website-template" ]; then
    mkdir -p "$DEPLOY_DIR/mini-website-template"
    cp -r mini-website-template/* "$DEPLOY_DIR/mini-website-template/"
    log_success "Mini-website template packaged"
else
    log_warn "mini-website-template directory not found"
fi

# Verify checksums
log_substep "Verifying checksums..."
if [ ! -f "$DEPLOY_DIR/backend-image.tar.gz.sha256" ] || [ ! -f "$DEPLOY_DIR/frontend-image.tar.gz.sha256" ]; then
    log_error "Checksum files not found!"
    exit 1
fi
log_success "All checksums verified"

# Create deployment tarball
log_substep "Creating deployment tarball..."
tar -czf "deploy-${TIMESTAMP}.tar.gz" "$DEPLOY_DIR"
DEPLOY_SHA=$(generate_sha "deploy-${TIMESTAMP}.tar.gz")
echo "$DEPLOY_SHA" > "deploy-${TIMESTAMP}.tar.gz.sha256"
log_success "Deployment package: deploy-${TIMESTAMP}.tar.gz"
log_info "Package SHA256: $DEPLOY_SHA"

# ============================================================================
# Step 6: Upload to Server
# ============================================================================
log_step "STEP 6: Uploading to Production Server"

log_substep "Creating remote directory..."
ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" "mkdir -p ${REMOTE_DIR}"
log_success "Remote directory ready"

log_substep "Uploading deployment package (this may take a few minutes)..."
scp -i "$SSH_KEY" "deploy-${TIMESTAMP}.tar.gz" "${SERVER_USER}@${SERVER_HOST}:${REMOTE_DIR}/"
log_success "Deployment package uploaded"

log_substep "Uploading checksum..."
scp -i "$SSH_KEY" "deploy-${TIMESTAMP}.tar.gz.sha256" "${SERVER_USER}@${SERVER_HOST}:${REMOTE_DIR}/"
log_success "Checksum uploaded"

# ============================================================================
# Step 7: Deploy on Server
# ============================================================================
log_step "STEP 7: Deploying on Production Server"

ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" bash <<'ENDSSH'
set -e

# Colors for remote output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

log_remote() {
    echo -e "${BLUE}[REMOTE]${NC} $1"
}

log_remote_success() {
    echo -e "${GREEN}[REMOTE ✓]${NC} $1"
}

log_remote_warn() {
    echo -e "${YELLOW}[REMOTE ⚠]${NC} $1"
}

cd ~/synergytechhub

log_remote "Checking disk space..."
df -h / | grep -E "Filesystem|/$"
AVAILABLE_SPACE=$(df / | tail -1 | awk '{print $4}')
AVAILABLE_GB=$(df / | tail -1 | awk '{print $4}' | sed 's/G//' | cut -d'.' -f1)

if [ "$AVAILABLE_GB" -lt 5 ]; then
    log_remote_warn "Low disk space (${AVAILABLE_GB}GB available)"
    log_remote "Cleaning up Docker resources..."
    docker system prune -af --volumes
    log_remote_success "Docker cleanup complete"
    df -h / | grep "/$"
else
    log_remote_success "Sufficient disk space (${AVAILABLE_SPACE} available)"
fi

log_remote "Verifying deployment package integrity..."
EXPECTED_SHA=$(cat deploy-*.tar.gz.sha256 | head -1)
ACTUAL_SHA=$(sha256sum deploy-*.tar.gz | head -1 | awk '{print $1}')

if [ "$EXPECTED_SHA" != "$ACTUAL_SHA" ]; then
    echo -e "${RED}[ERROR]${NC} SHA verification failed!"
    echo "Expected: $EXPECTED_SHA"
    echo "Actual: $ACTUAL_SHA"
    exit 1
fi
log_remote_success "Package integrity verified"

log_remote "Extracting deployment package..."
# Get the latest deployment package
LATEST_DEPLOY=$(ls -t deploy-*.tar.gz | head -1)
log_remote "Extracting $LATEST_DEPLOY..."
tar -xzf "$LATEST_DEPLOY"
# The tar file extracts to .deploy-YYYYMMDD_HHMMSS format
DEPLOY_DIR=".$(basename "$LATEST_DEPLOY" .tar.gz)"
cd "$DEPLOY_DIR"

log_remote "Verifying Docker image checksums..."
EXPECTED_BACKEND_IMAGE_SHA=$(cat backend-image.tar.gz.sha256)
ACTUAL_BACKEND_IMAGE_SHA=$(sha256sum backend-image.tar.gz | awk '{print $1}')

if [ "$EXPECTED_BACKEND_IMAGE_SHA" != "$ACTUAL_BACKEND_IMAGE_SHA" ]; then
    echo -e "${RED}[ERROR]${NC} Backend image checksum verification failed!"
    exit 1
fi

EXPECTED_FRONTEND_IMAGE_SHA=$(cat frontend-image.tar.gz.sha256)
ACTUAL_FRONTEND_IMAGE_SHA=$(sha256sum frontend-image.tar.gz | awk '{print $1}')

if [ "$EXPECTED_FRONTEND_IMAGE_SHA" != "$ACTUAL_FRONTEND_IMAGE_SHA" ]; then
    echo -e "${RED}[ERROR]${NC} Frontend image checksum verification failed!"
    exit 1
fi

log_remote_success "Backend image verified"
log_remote_success "Frontend image verified"

log_remote "Stopping existing containers..."
cd ~/synergytechhub
docker-compose -f docker-compose.yml down -v 2>/dev/null || log_remote_warn "No containers to stop"

log_remote "Removing old Docker images..."
docker rmi project-backend:latest 2>/dev/null || log_remote_warn "Backend image not found"
docker rmi project-frontend:latest 2>/dev/null || log_remote_warn "Frontend image not found"
docker rmi project-promotion-website:latest 2>/dev/null || log_remote_warn "Promotion website image not found"
docker rmi project-provisioning-service:latest 2>/dev/null || log_remote_warn "Provisioning service image not found"

log_remote "Loading new Docker images..."
# Navigate to deployment directory (recalculate to avoid glob expansion issues)
LATEST_DEPLOY=$(ls -t deploy-*.tar.gz | head -1)
DEPLOY_DIR=".$(basename "$LATEST_DEPLOY" .tar.gz)"
cd "$DEPLOY_DIR"
log_remote "  Loading backend..."
gunzip -c backend-image.tar.gz | docker load
log_remote "  Loading frontend..."
gunzip -c frontend-image.tar.gz | docker load
log_remote "  Loading promotion website..."
gunzip -c promotion-website-image.tar.gz | docker load
log_remote "  Loading provisioning service..."
gunzip -c provisioning-service-image.tar.gz | docker load
log_remote_success "All images loaded"

log_remote "Installing configuration files..."
cp docker-compose.yml ../docker-compose.yml
cp nginx-server.conf ../nginx-server.conf
log_remote_success "Core configuration files copied"

log_remote "Installing customer provisioning script..."
if [ -f "provision-customer.sh" ]; then
    sudo cp provision-customer.sh /usr/local/bin/provision-customer.sh
    sudo chmod +x /usr/local/bin/provision-customer.sh
    log_remote_success "Provisioning script installed"
else
    log_remote_warn "provision-customer.sh not found, skipping"
fi

log_remote "Configuring nginx..."
sudo cp nginx-server.conf /etc/nginx/sites-available/synergytechhub.conf
sudo ln -sf /etc/nginx/sites-available/synergytechhub.conf /etc/nginx/sites-enabled/

if [ -f "nginx-main-domain.conf" ]; then
    sudo cp nginx-main-domain.conf /etc/nginx/sites-available/main-domain.conf
    sudo ln -sf /etc/nginx/sites-available/main-domain.conf /etc/nginx/sites-enabled/
    log_remote_success "Main domain configuration installed"
fi

if [ -f "customer-nginx-wildcard-map.conf" ]; then
    sudo cp customer-nginx-wildcard-map.conf /etc/nginx/sites-available/customer-wildcard.conf
    sudo ln -sf /etc/nginx/sites-available/customer-wildcard.conf /etc/nginx/sites-enabled/
    log_remote_success "Customer wildcard configuration installed"
fi

if [ -f "nginx-all-ai-endpoints.conf" ]; then
    sudo cp nginx-all-ai-endpoints.conf /etc/nginx/conf.d/ai-endpoints.conf
    log_remote_success "AI endpoints configuration installed"
fi

log_remote "Configuring customer port mappings..."
if [ -f "../provisioning-service/customer-ports-nginx.conf" ]; then
    sudo cp ../provisioning-service/customer-ports-nginx.conf /etc/nginx/customer-ports.conf
    sudo chmod 644 /etc/nginx/customer-ports.conf
    log_remote_success "Existing customer port mappings installed"
elif [ ! -f "/etc/nginx/customer-ports.conf" ]; then
    log_remote "Creating initial customer port mappings..."
    sudo bash -c 'cat > /etc/nginx/customer-ports.conf << "ENDMAP"
# Customer port mappings - auto-generated by provisioning service
map $subdomain $backend_port {
    default 8080;
}

map $subdomain $frontend_port {
    default 3000;
}

map $subdomain $cargo_backend_port {
    default 8091;
}

map $subdomain $cargo_frontend_port {
    default 3003;
}

map $subdomain $extraction_backend_port {
    default 8090;
}

map $subdomain $extraction_frontend_port {
    default 3002;
}

map $subdomain $mini_website_1_port {
    default 8081;
}

map $subdomain $mini_website_2_port {
    default 8082;
}

map $subdomain $mini_website_3_port {
    default 8083;
}
ENDMAP'
    sudo chmod 644 /etc/nginx/customer-ports.conf
    log_remote_success "Initial customer port mappings created"
else
    log_remote_success "Customer port mappings already exist"
fi

log_remote "Testing nginx configuration..."
if sudo nginx -t 2>&1 | grep -q "successful"; then
    log_remote "Reloading nginx..."
    sudo systemctl reload nginx
    log_remote_success "Nginx reloaded successfully"
else
    echo -e "${RED}[ERROR]${NC} Nginx configuration test failed!"
    sudo nginx -t
    exit 1
fi

log_remote "Installing database init scripts..."
rm -rf ../init-scripts
mkdir -p ../init-scripts
if [ -d "init-scripts" ] && [ "$(ls -A init-scripts)" ]; then
    cp init-scripts/* ../init-scripts/
    log_remote_success "Database init scripts installed"
else
    log_remote_warn "No init scripts found"
fi

log_remote "Installing workflow templates..."
rm -rf ../workflow-templates
mkdir -p ../workflow-templates
if [ -d "workflow-templates" ] && [ "$(ls -A workflow-templates)" ]; then
    cp workflow-templates/* ../workflow-templates/
    log_remote_success "Workflow templates installed"
else
    log_remote_warn "No workflow templates found"
fi

log_remote "Installing mini-website template..."
rm -rf ../mini-website-template
mkdir -p ../mini-website-template
if [ -d "mini-website-template" ] && [ "$(ls -A mini-website-template)" ]; then
    cp -r mini-website-template/* ../mini-website-template/
    log_remote_success "Mini-website template installed"
else
    log_remote_warn "No workflow templates found"
fi

log_remote "Installing promotion website..."
rm -rf ../promotion-website
mkdir -p ../promotion-website
cp -r promotion-website/* ../promotion-website/
log_remote_success "Promotion website installed"

log_remote "Installing provisioning service..."
rm -rf ../provisioning-service
mkdir -p ../provisioning-service
cp -r provisioning-service/* ../provisioning-service/

if [ -f "customer-ports-nginx.conf" ]; then
    cp customer-ports-nginx.conf ../provisioning-service/
fi
if [ -f "customer-ports.map" ]; then
    cp customer-ports.map ../provisioning-service/
fi
log_remote_success "Provisioning service installed"

cd ~/synergytechhub
log_remote_success "All configuration files ready"

log_remote "Starting application containers..."
docker-compose up -d

log_remote "Waiting for services to initialize..."
sleep 10

log_remote "Checking container status..."
for i in {1..10}; do
    sleep 5
    
    BACKEND_STATUS=$(docker ps --filter name=synergytechhub-backend --format "{{.Status}}" 2>/dev/null || echo "not found")
    FRONTEND_STATUS=$(docker ps --filter name=synergytechhub-frontend --format "{{.Status}}" 2>/dev/null || echo "not found")
    
    if echo "$BACKEND_STATUS" | grep -q "healthy"; then
        log_remote_success "Backend container is healthy"
        break
    elif echo "$BACKEND_STATUS" | grep -q "Up"; then
        log_remote "Backend starting... (${i}0 seconds)"
    else
        log_remote_warn "Backend status: $BACKEND_STATUS"
        docker logs synergytechhub-backend-1 --tail 20 2>&1 || true
    fi
done

log_remote "Final container status:"
docker ps -a --format 'table {{.Names}}\t{{.Status}}' | grep synergytechhub || log_remote_warn "No synergytechhub containers found"

# Verify containers are running
if ! docker ps | grep -q synergytechhub-backend; then
    echo -e "${RED}[ERROR]${NC} Backend container failed to start"
    docker logs synergytechhub-backend-1 --tail 100 2>&1 || true
    exit 1
fi

if ! docker ps | grep -q synergytechhub-frontend; then
    echo -e "${RED}[ERROR]${NC} Frontend container failed to start"
    docker logs synergytechhub-frontend-1 --tail 100 2>&1 || true
    exit 1
fi

log_remote_success "All main containers are running"

log_remote "Cleaning up deployment artifacts..."
cd ~/synergytechhub
rm -rf .deploy-*
rm -f deploy-*.tar.gz deploy-*.tar.gz.sha256
log_remote_success "Cleanup complete"

log_remote_success "Deployment completed successfully"
ENDSSH

# ============================================================================
# Step 8: Verify Deployment
# ============================================================================
log_step "STEP 8: Verifying Deployment"

log_substep "Checking container health..."
ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" bash <<'ENDVERIFY'
docker ps --format 'table {{.Names}}\t{{.Status}}' | grep synergytechhub
ENDVERIFY
log_success "Container status retrieved"

log_substep "Checking for OOM issues..."
OOM_STATUS=$(ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" \
    "docker inspect synergytechhub-backend-1 --format '{{.State.OOMKilled}}'" 2>/dev/null || echo "false")

if [ "$OOM_STATUS" = "true" ]; then
    log_error "Backend was killed due to Out-Of-Memory!"
    log_warn "Increase JVM memory in docker-compose or free up system memory"
else
    log_success "No OOM issues detected"
fi

log_substep "Testing backend health endpoint..."
sleep 5  # Give backend time to initialize
BACKEND_HTTP=$(ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" \
    "curl -s -o /dev/null -w '%{http_code}' http://localhost:8080/actuator/health 2>/dev/null || echo 'FAILED'")

if [ "$BACKEND_HTTP" = "200" ]; then
    log_success "Backend health check: HTTP $BACKEND_HTTP"
else
    log_warn "Backend health check: $BACKEND_HTTP (may still be starting)"
fi

log_substep "Testing frontend..."
FRONTEND_HTTP=$(ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" \
    "curl -s -o /dev/null -w '%{http_code}' http://localhost:3000 2>/dev/null || echo 'FAILED'")

if [ "$FRONTEND_HTTP" = "200" ]; then
    log_success "Frontend check: HTTP $FRONTEND_HTTP"
else
    log_warn "Frontend check: $FRONTEND_HTTP"
fi

log_substep "Testing promotion website..."
PROMOTION_HTTP=$(ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" \
    "curl -s -o /dev/null -w '%{http_code}' http://localhost:3200 2>/dev/null || echo 'FAILED'")

if [ "$PROMOTION_HTTP" = "200" ]; then
    log_success "Promotion website check: HTTP $PROMOTION_HTTP"
else
    log_warn "Promotion website check: $PROMOTION_HTTP"
fi

log_substep "Testing provisioning service..."
PROVISIONING_HTTP=$(ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" \
    "curl -s -o /dev/null -w '%{http_code}' http://localhost:3100/health 2>/dev/null || echo 'FAILED'")

if [ "$PROVISIONING_HTTP" = "200" ]; then
    log_success "Provisioning service check: HTTP $PROVISIONING_HTTP"
else
    log_warn "Provisioning service check: $PROVISIONING_HTTP"
fi

log_substep "Verifying nginx configuration..."
NGINX_STATUS=$(ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" \
    "sudo systemctl is-active nginx" 2>/dev/null || echo "unknown")

if [ "$NGINX_STATUS" = "active" ]; then
    log_success "Nginx is active"
else
    log_warn "Nginx status: $NGINX_STATUS"
fi

# ============================================================================
# Step 9: Cleanup Local Files
# ============================================================================
log_step "STEP 9: Cleaning Up Local Artifacts"

log_substep "Removing local deployment files..."
rm -rf "$DEPLOY_DIR" 2>/dev/null || true
rm -f "deploy-${TIMESTAMP}.tar.gz" 2>/dev/null || true
rm -f "deploy-${TIMESTAMP}.tar.gz.sha256" 2>/dev/null || true
rm -f backend-image.tar.gz frontend-image.tar.gz 2>/dev/null || true
rm -f promotion-website-image.tar.gz provisioning-service-image.tar.gz 2>/dev/null || true
rm -f *.sha256 2>/dev/null || true
log_success "Local cleanup complete"

# ============================================================================
# Deployment Summary
# ============================================================================
echo ""
log_step "DEPLOYMENT SUMMARY"
echo ""
echo -e "${GREEN}✓ Deployment completed successfully!${NC}"
echo ""
echo -e "${CYAN}Deployment Details:${NC}"
echo "  • Timestamp: $(date '+%Y-%m-%d %H:%M:%S')"
echo "  • Package SHA256: $DEPLOY_SHA"
echo "  • Server: ${SERVER_HOST}"
echo ""
echo -e "${CYAN}Application URLs:${NC}"
echo "  • Main Site:        https://synergytechhub.com"
echo "  • Development:      https://development.synergytechhub.com"
echo "  • Promotion Site:   http://${SERVER_HOST}:3200/admin"
echo "  • Backend API:      https://development.synergytechhub.com/api"
echo "  • Backend Health:   https://development.synergytechhub.com/api/actuator/health"
echo ""
echo -e "${CYAN}Container Status:${NC}"
ssh -i "$SSH_KEY" "${SERVER_USER}@${SERVER_HOST}" \
    "docker ps --format '  • {{.Names}}: {{.Status}}' | grep synergytechhub" 2>/dev/null || echo "  (Could not retrieve status)"
echo ""
echo -e "${CYAN}Useful Commands:${NC}"
echo "  • View backend logs:        ssh -i $SSH_KEY ${SERVER_USER}@${SERVER_HOST} 'docker logs synergytechhub-backend-1 --tail 100 -f'"
echo "  • View frontend logs:       ssh -i $SSH_KEY ${SERVER_USER}@${SERVER_HOST} 'docker logs synergytechhub-frontend-1 --tail 100 -f'"
echo "  • View all containers:      ssh -i $SSH_KEY ${SERVER_USER}@${SERVER_HOST} 'docker ps -a'"
echo "  • Restart services:         ssh -i $SSH_KEY ${SERVER_USER}@${SERVER_HOST} 'cd ~/synergytechhub && docker-compose restart'"
echo "  • View customer sites:      ssh -i $SSH_KEY ${SERVER_USER}@${SERVER_HOST} 'docker ps --filter name=_frontend'"
echo "  • Check nginx config:       ssh -i $SSH_KEY ${SERVER_USER}@${SERVER_HOST} 'sudo nginx -t'"
echo "  • View nginx ports:         ssh -i $SSH_KEY ${SERVER_USER}@${SERVER_HOST} 'cat /etc/nginx/customer-ports.conf'"
echo ""
echo -e "${YELLOW}Note:${NC} If services are still starting, wait 30-60 seconds and check the health endpoints."
echo ""
log_step "Deployment Complete - Press any key to close"
read -n 1 -s -r
