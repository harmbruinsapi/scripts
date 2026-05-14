# EU-Sovereign Architecture Deployment Script
# Deploys new SpaCy + Ollama architecture with --no-cache
# Updates: development, testtest, and template for new stacks

$ErrorActionPreference = "Stop"

Write-Host "=" -ForegroundColor Cyan
Write-Host "🔒 EU-SOVEREIGN ARCHITECTURE DEPLOYMENT" -ForegroundColor Green
Write-Host "=" -ForegroundColor Cyan
Write-Host ""
Write-Host "Changes:" -ForegroundColor Yellow
Write-Host "  ✓ Removed Microsoft Presidio (US jurisdiction)" -ForegroundColor Gray
Write-Host "  ✓ Added SpaCy direct integration (7 languages)" -ForegroundColor Gray
Write-Host "  ✓ Added Ollama local AI (replaces external APIs)" -ForegroundColor Gray
Write-Host "  ✓ Added Data Sovereignty Guard (blocks US services)" -ForegroundColor Gray
Write-Host "  ✓ Risk-based processing (HIGH-RISK → EU-only, LOW-RISK → user choice)" -ForegroundColor Gray
Write-Host ""

# Configuration
$SERVER_USER = "ubuntu"
$SERVER_HOST = "213.32.24.176"
$SSH_KEY = "$HOME\.ssh\id_ed25519_synergy_new"
$TIMESTAMP = Get-Date -Format "yyyyMMdd_HHmmss"
$DEPLOY_DIR = ".deploy-$TIMESTAMP"

# Check Docker is running
Write-Host "Checking Docker..." -ForegroundColor Cyan
if (!(docker info 2>$null)) {
    Write-Host "❌ Docker is not running. Please start Docker Desktop." -ForegroundColor Red
    exit 1
}
Write-Host "✓ Docker is running" -ForegroundColor Green

# Step 1: Build backend with --no-cache
Write-Host ""
Write-Host "Step 1: Building backend (--no-cache)..." -ForegroundColor Cyan
Set-Location backend
& .\mvnw.cmd clean package -DskipTests
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Maven build failed" -ForegroundColor Red
    exit 1
}
Set-Location ..
Write-Host "✓ Backend built successfully" -ForegroundColor Green

# Step 2: Build Docker images with --no-cache
Write-Host ""
Write-Host "Step 2: Building Docker images (--no-cache)..." -ForegroundColor Cyan
Write-Host "Building backend image..." -ForegroundColor Yellow
docker build --no-cache -t project-backend:latest -f backend/Dockerfile backend
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Backend image build failed" -ForegroundColor Red
    exit 1
}

Write-Host "Building frontend image..." -ForegroundColor Yellow
docker build --no-cache -t project-frontend:latest frontend
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Frontend image build failed" -ForegroundColor Red
    exit 1
}
Write-Host "✓ Images built successfully" -ForegroundColor Green

# Step 3: Create deployment package
Write-Host ""
Write-Host "Step 3: Creating deployment package..." -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $DEPLOY_DIR | Out-Null

# Copy necessary files
Copy-Item "docker-compose.yml" "$DEPLOY_DIR/"
Copy-Item "docker-compose.prod.yml" "$DEPLOY_DIR/"
Copy-Item ".env.production" "$DEPLOY_DIR/.env"

# Copy SpaCy models script
if (Test-Path "download-spacy-models.ps1") {
    Copy-Item "download-spacy-models.ps1" "$DEPLOY_DIR/"
}

# Save Docker images
Write-Host "Saving Docker images..." -ForegroundColor Yellow
docker save project-backend:latest | gzip > "$DEPLOY_DIR/backend-image.tar.gz"
docker save project-frontend:latest | gzip > "$DEPLOY_DIR/frontend-image.tar.gz"

# Create deployment script for server
$bashScript = "#!/bin/bash`nset -e`n`necho 'EU-Sovereign Architecture Deployment'`necho ''`n`n" +
"echo 'Loading Docker images...'`ndocker load -i backend-image.tar.gz`ndocker load -i frontend-image.tar.gz`n`n" +
"echo ''`necho 'Deploying to TESTTEST stack...'`ncd ~/synergytechhub`n" +
"docker-compose -f docker-compose.yml -p testtest down 2>/dev/null || true`n" +
"docker-compose -f docker-compose.yml -p testtest up -d --force-recreate`n`n" +
"echo ''`necho 'EU-Sovereign deployment complete!'`n" +
"docker ps --filter name=testtest --format 'table {{.Names}}\t{{.Status}}'"

$bashScript | Out-File -FilePath "$DEPLOY_DIR\deploy.sh" -Encoding utf8 -NoNewline
Write-Host "✓ Deployment package created" -ForegroundColor Green

# Step 4: Create tarball
Write-Host ""
Write-Host "Step 4: Creating tarball..." -ForegroundColor Cyan
$tarballName = "deploy-eu-sovereign-$TIMESTAMP.tar.gz"
tar -czf $tarballName -C $DEPLOY_DIR .
Write-Host "✓ Created: $tarballName" -ForegroundColor Green

# Step 5: Upload to server
Write-Host ""
Write-Host "Step 5: Uploading to server..." -ForegroundColor Cyan
scp -i $SSH_KEY $tarballName "${SERVER_USER}@${SERVER_HOST}:~/synergytechhub/"
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Upload failed" -ForegroundColor Red
    exit 1
}
Write-Host "✓ Uploaded successfully" -ForegroundColor Green

# Step 6: Extract and deploy on server
Write-Host ""
Write-Host "Step 6: Deploying on server..." -ForegroundColor Cyan
$remoteCommands = @"
cd ~/synergytechhub
tar -xzf $tarballName
chmod +x deploy.sh
./deploy.sh
"@

ssh -i $SSH_KEY "${SERVER_USER}@${SERVER_HOST}" $remoteCommands
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Deployment failed" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "=" -ForegroundColor Cyan
Write-Host "🎉 EU-SOVEREIGN DEPLOYMENT COMPLETE!" -ForegroundColor Green
Write-Host "=" -ForegroundColor Cyan
Write-Host ""
Write-Host "Next Steps:" -ForegroundColor Yellow
Write-Host "  1. Download remaining SpaCy models (fr, es, it, pt)" -ForegroundColor Gray
Write-Host "  2. Verify Ollama model downloaded: llama3.2" -ForegroundColor Gray
Write-Host "  3. Test with CONFIDENTIAL document (should block external APIs)" -ForegroundColor Gray
Write-Host "  4. Test with PUBLIC document (should allow user choice)" -ForegroundColor Gray
Write-Host ""

# Cleanup
Write-Host "Cleaning up local files..." -ForegroundColor Cyan
Remove-Item -Recurse -Force $DEPLOY_DIR
Write-Host "✓ Cleanup complete" -ForegroundColor Green
Write-Host ""
Write-Host "Press any key to close..." -ForegroundColor Yellow
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
