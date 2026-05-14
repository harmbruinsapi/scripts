# Check GitHub Actions deployment status
Write-Host "🔍 Checking frontend deployment status..." -ForegroundColor Cyan
Write-Host ""

# Check if frontend container was recently updated
ssh ubuntu@213.32.24.176 "docker ps --filter 'name=project-frontend-1' --format 'Container: {{.Names}}\nStatus: {{.Status}}\nImage: {{.Image}}\nCreated: {{.CreatedAt}}'"

Write-Host ""
Write-Host "📊 Recent container logs:" -ForegroundColor Cyan
ssh ubuntu@213.32.24.176 "docker logs --tail 10 project-frontend-1 2>&1"

Write-Host ""
Write-Host "✅ To see the changes:" -ForegroundColor Green
Write-Host "   1. Open your browser" -ForegroundColor Yellow
Write-Host "   2. Press Ctrl+Shift+R to hard refresh" -ForegroundColor Yellow
Write-Host "   3. Go to Workflows → Add Extract Text node" -ForegroundColor Yellow
Write-Host "   4. Select 'AI Prompt' extraction type" -ForegroundColor Yellow
Write-Host "   5. Look for the 'AI Model' dropdown with 6 options!" -ForegroundColor Yellow
