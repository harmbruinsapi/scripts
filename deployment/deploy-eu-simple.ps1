# EU-Sovereign Architecture Deployment - Simplified
# Deploys with --no-cache to testtest and development stacks

$ErrorActionPreference = "Stop"

Write-Host "EU-SOVEREIGN ARCHITECTURE DEPLOYMENT" -ForegroundColor Green
Write-Host ""

# Configuration
$TIMESTAMP = Get-Date -Format "yyyyMMdd_HHmmss"
$PACKAGE_NAME = "deploy-eu-$TIMESTAMP"

# Step 1: Build backend
Write-Host "Step 1: Building backend..." -ForegroundColor Cyan
cd backend
.\mvnw.cmd clean package -DskipTests
cd ..
Write-Host "✓ Backend built" -ForegroundColor Green

# Step 2: Build images with no-cache
Write-Host ""
Write-Host "Step 2: Building images (no-cache)..." -ForegroundColor Cyan
docker build `--no-cache -t project-backend:latest -f backend/Dockerfile backend
docker build `--no-cache -t project-frontend:latest frontend
Write-Host "Images built" -ForegroundColor Green

# Step 3: Create package
Write-Host ""
Write-Host "Step 3: Creating package..." -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path ".deploy-temp" | Out-Null
Copy-Item "docker-compose.yml" ".deploy-temp/"
Copy-Item "deploy-server.sh" ".deploy-temp/"

docker save project-backend:latest | gzip > ".deploy-temp/backend-image.tar.gz"
docker save project-frontend:latest | gzip > ".deploy-temp/frontend-image.tar.gz"

tar -czf "$PACKAGE_NAME.tar.gz" -C .deploy-temp .
Write-Host "✓ Package created" -ForegroundColor Green

# Step 4: Upload
Write-Host ""
Write-Host "Step 4: Uploading..." -ForegroundColor Cyan
scp -i ~/.ssh/id_rsa_synergytechhub "$PACKAGE_NAME.tar.gz" ubuntu@51.210.127.169:~/synergytechhub/
Write-Host "✓ Uploaded" -ForegroundColor Green

# Step 5: Deploy on server
Write-Host ""
Write-Host "Step 5: Deploying on server..." -ForegroundColor Cyan
ssh -i ~/.ssh/id_rsa_synergytechhub ubuntu@51.210.127.169 @"
cd ~/synergytechhub
tar -xzf $PACKAGE_NAME.tar.gz
chmod +x deploy-server.sh
./deploy-server.sh
"@

Write-Host ""
Write-Host "DEPLOYMENT COMPLETE!" -ForegroundColor Green

# Cleanup
Remove-Item -Recurse -Force ".deploy-temp"
Write-Host ""
Write-Host "Press any key to close..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
