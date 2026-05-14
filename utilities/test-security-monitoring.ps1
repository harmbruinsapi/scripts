# Test Script for Enhanced Security Monitoring
# This script tests the AI Diagnostics implementations

Write-Host "============================================" -ForegroundColor Cyan
Write-Host "Testing Enhanced Security Monitoring" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "[TEST 1] Testing Failed Authentication Tracking" -ForegroundColor Yellow
Write-Host "------------------------------------------------" -ForegroundColor Yellow
Write-Host "Sending 5 failed login attempts to trigger IP blocking..." -ForegroundColor White
Write-Host ""

for ($i = 1; $i -le 5; $i++) {
    Write-Host "Attempt $i of 5..." -ForegroundColor White
    
    $body = @{
        username = "testuser"
        password = "wrongpassword"
    } | ConvertTo-Json
    
    try {
        $response = Invoke-WebRequest -Uri "http://localhost:8080/api/auth/login" `
                                      -Method POST `
                                      -ContentType "application/json" `
                                      -Body $body `
                                      -ErrorAction SilentlyContinue
        Write-Host "HTTP Status: $($response.StatusCode)" -ForegroundColor Green
    } catch {
        Write-Host "HTTP Status: $($_.Exception.Response.StatusCode.value__)" -ForegroundColor Red
    }
    
    Start-Sleep -Seconds 2
    Write-Host ""
}

Write-Host ""
Write-Host "[TEST 2] Testing Critical Action Logging (DELETE)" -ForegroundColor Yellow
Write-Host "--------------------------------------------------" -ForegroundColor Yellow
Write-Host "Performing DELETE operation to test critical action logging..." -ForegroundColor White
Write-Host ""

try {
    $headers = @{
        "Authorization" = "Bearer dummy_token"
    }
    $response = Invoke-WebRequest -Uri "http://localhost:8080/api/documents/test123" `
                                  -Method DELETE `
                                  -Headers $headers `
                                  -ErrorAction SilentlyContinue
    Write-Host "HTTP Status: $($response.StatusCode)" -ForegroundColor Green
} catch {
    Write-Host "HTTP Status: $($_.Exception.Response.StatusCode.value__)" -ForegroundColor Red
}

Write-Host ""
Write-Host "[TEST 3] Testing Unusual Activity Detection (403)" -ForegroundColor Yellow
Write-Host "--------------------------------------------------" -ForegroundColor Yellow
Write-Host "Attempting unauthorized access to admin endpoint..." -ForegroundColor White
Write-Host ""

try {
    $response = Invoke-WebRequest -Uri "http://localhost:8080/api/admin/users" `
                                  -Method GET `
                                  -ErrorAction SilentlyContinue
    Write-Host "HTTP Status: $($response.StatusCode)" -ForegroundColor Green
} catch {
    Write-Host "HTTP Status: $($_.Exception.Response.StatusCode.value__)" -ForegroundColor Red
}

Write-Host ""
Write-Host "[TEST 4] Testing Unusual Activity Detection (404)" -ForegroundColor Yellow
Write-Host "--------------------------------------------------" -ForegroundColor Yellow
Write-Host "Accessing non-existent endpoint to trigger 404 logging..." -ForegroundColor White
Write-Host ""

try {
    $response = Invoke-WebRequest -Uri "http://localhost:8080/api/nonexistent/endpoint" `
                                  -Method GET `
                                  -ErrorAction SilentlyContinue
    Write-Host "HTTP Status: $($response.StatusCode)" -ForegroundColor Green
} catch {
    Write-Host "HTTP Status: $($_.Exception.Response.StatusCode.value__)" -ForegroundColor Red
}

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "Test Complete!" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Check the application logs for:" -ForegroundColor White
Write-Host "  - 🚨 FAILED AUTH ATTEMPT messages" -ForegroundColor White
Write-Host "  - 🛑 SECURITY ALERT: IP BLOCKED message" -ForegroundColor White
Write-Host "  - 🔒 CRITICAL ACTION DETECTED messages" -ForegroundColor White
Write-Host "  - ⚠️ DESTRUCTIVE OPERATION messages" -ForegroundColor White
Write-Host "  - 🚫 UNAUTHORIZED ACCESS ATTEMPT messages" -ForegroundColor White
Write-Host "  - ⚠️ UNUSUAL ACTIVITY messages (404 patterns)" -ForegroundColor White
Write-Host ""
Write-Host "Also check for automated monitoring logs:" -ForegroundColor White
Write-Host "  - ✅ Memory usage healthy (every 5 minutes)" -ForegroundColor White
Write-Host "  - 📊 System Status updates" -ForegroundColor White
Write-Host "  - 🛡️ Security audit logs (every 10 minutes)" -ForegroundColor White
Write-Host ""
Read-Host "Press Enter to continue"
