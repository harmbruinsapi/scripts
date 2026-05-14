# Simple Backend Deployment Script
# Deploys backend to server and starts it with docker compose

param(
    [switch]$SkipBuild
)

$SERVER = "ubuntu@213.32.24.176"
$SSH_KEY = "$env:USERPROFILE\.ssh\id_ed25519_synergy_new"
$REMOTE_DIR = "/home/ubuntu/synergytechhub"

function Write-Step { param($msg) Write-Host "`n==> $msg" -ForegroundColor Cyan }
function Write-Success { param($msg) Write-Host "[OK] $msg" -ForegroundColor Green }
function Write-Fail { param($msg) Write-Host "[ERROR] $msg" -ForegroundColor Red; exit 1 }

Write-Host "`n==== Backend Deployment ====`n" -ForegroundColor Blue

# Step 1: Build backend (if not skipped)
if (-not $SkipBuild) {
    Write-Step "Building backend JAR file..."
    cd backend
    mvn clean package -DskipTests
    if ($LASTEXITCODE -ne 0) {
        Write-Fail "Maven build failed"
    }
    cd ..
    Write-Success "Backend built successfully"
} else {
    Write-Host "[SKIP] Building backend (using existing JAR)" -ForegroundColor Yellow
}

# Step 2: Create backend directory on server if it doesn't exist
Write-Step "Ensuring backend directory exists on server..."
ssh -i $SSH_KEY $SERVER "mkdir -p $REMOTE_DIR/backend/src $REMOTE_DIR/backend/target"
Write-Success "Backend directory ready"

# Step 3: Copy backend directory to server
Write-Step "Copying backend files to server..."
scp -i $SSH_KEY -r backend/src/* $SERVER`:$REMOTE_DIR/backend/src/
scp -i $SSH_KEY -r backend/target/* $SERVER`:$REMOTE_DIR/backend/target/
scp -i $SSH_KEY backend/pom.xml $SERVER`:$REMOTE_DIR/backend/
scp -i $SSH_KEY backend/Dockerfile $SERVER`:$REMOTE_DIR/backend/

if ($LASTEXITCODE -ne 0) {
    Write-Fail "Failed to copy files to server"
}
Write-Success "Files copied to server"

# Step 4: Copy docker-compose files
Write-Step "Copying docker-compose configuration..."
scp -i $SSH_KEY docker-compose.yml $SERVER`:$REMOTE_DIR/
scp -i $SSH_KEY docker-compose.prod.yml $SERVER`:$REMOTE_DIR/

if ($LASTEXITCODE -ne 0) {
    Write-Fail "Failed to copy docker-compose files"
}
Write-Success "Docker compose files copied"

# Step 5: Stop existing backend
Write-Step "Stopping existing backend container..."
ssh -i $SSH_KEY $SERVER "cd $REMOTE_DIR && docker compose stop backend"
Write-Success "Backend stopped"

# Step 6: Rebuild and start backend
Write-Step "Building and starting backend container..."
ssh -i $SSH_KEY $SERVER "cd $REMOTE_DIR && docker compose build --no-cache backend && docker compose up -d backend"

if ($LASTEXITCODE -ne 0) {
    Write-Fail "Failed to start backend"
}
Write-Success "Backend container started"

# Step 7: Wait and check status
Write-Step "Waiting for backend to be ready..."
Start-Sleep -Seconds 15

ssh -i $SSH_KEY $SERVER "cd $REMOTE_DIR && docker compose ps backend"
ssh -i $SSH_KEY $SERVER "cd $REMOTE_DIR && docker compose logs --tail=20 backend"

Write-Host "`n==== Deployment Complete ====`n" -ForegroundColor Green
Write-Host "Backend URL: https://development.synergytechhub.com/api" -ForegroundColor Cyan
Write-Host "`nTo check logs: ssh -i $SSH_KEY $SERVER 'cd $REMOTE_DIR && docker compose logs -f backend'" -ForegroundColor Yellow
