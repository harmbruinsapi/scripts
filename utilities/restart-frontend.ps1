# Restart Frontend Container Script
Write-Host "Restarting frontend container..." -ForegroundColor Cyan

# SSH into the server and restart the frontend container
ssh root@145.40.97.143 "cd /root/synergytechhub && docker-compose restart frontend"

Write-Host "Frontend container restarted successfully!" -ForegroundColor Green
Write-Host "Please wait 30-60 seconds for the container to fully start, then refresh your browser." -ForegroundColor Yellow
