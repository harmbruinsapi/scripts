# Deploy nginx map-based customer routing

Write-Host "=== Deploying nginx map-based customer routing ===" -ForegroundColor Cyan

# Upload files
Write-Host "Uploading configuration files..." -ForegroundColor Yellow
scp -P 2222 "c:\Data\synergytechhub\Project\customer-ports-nginx.conf" root@141.11.240.154:/tmp/customer-ports.conf
scp -P 2222 "c:\Data\synergytechhub\Project\customer-nginx-wildcard-map.conf" root@141.11.240.154:/tmp/customer-wildcard.conf

# Deploy on server
Write-Host "Deploying on server..." -ForegroundColor Yellow
ssh -p 2222 root@141.11.240.154 @"
set -e

echo 'Moving customer port mappings to nginx config...'
sudo mv /tmp/customer-ports.conf /etc/nginx/customer-ports.conf
sudo chmod 644 /etc/nginx/customer-ports.conf

echo 'Backing up current nginx config...'
sudo cp /etc/nginx/sites-available/synergytechhub.conf /etc/nginx/sites-available/synergytechhub.conf.backup-`$(date +%Y%m%d-%H%M%S`)

echo 'Updating nginx configuration...'
# Keep first 201 lines (promotion + development)
sudo head -n 201 /etc/nginx/sites-available/synergytechhub.conf > /tmp/nginx-base.conf

# Append customer wildcard config
cat /tmp/nginx-base.conf /tmp/customer-wildcard.conf | sudo tee /etc/nginx/sites-available/synergytechhub.conf > /dev/null

echo 'Testing nginx configuration...'
sudo nginx -t

if [ `$? -eq 0 ]; then
    echo 'Reloading nginx...'
    sudo systemctl reload nginx
    echo '✓ Nginx reloaded successfully!'
    
    echo ''
    echo 'Testing test.synergytechhub.com...'
    curl -k -s https://test.synergytechhub.com/ | head -10
else
    echo '✗ Nginx configuration test failed!'
    exit 1
fi
"@

Write-Host ""
Write-Host "=== Deployment complete! ===" -ForegroundColor Green
Write-Host "Customer subdomains now use nginx map directive for port routing"
Write-Host "Port mappings are in /etc/nginx/customer-ports.conf"
