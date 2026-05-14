# Quick Test Script for API Token Authentication (PowerShell)

Write-Host "========================================" -ForegroundColor Yellow
Write-Host "API Token Authentication Test" -ForegroundColor Yellow
Write-Host "========================================" -ForegroundColor Yellow
Write-Host ""

# Configuration
$BaseUrl = "http://localhost:8080"
$ApiToken = "bd65629b-1234-5678-9abc-def123458b74"  # Replace with your actual token

Write-Host "Step 1: Test with API Token (UUID)" -ForegroundColor Yellow
Write-Host "Token: $ApiToken"
Write-Host ""

try {
    $headers = @{
        "Authorization" = "Bearer $ApiToken"
    }
    $response = Invoke-RestMethod -Uri "$BaseUrl/api/documents" -Headers $headers -Method Get
    Write-Host "✓ API Token authentication successful!" -ForegroundColor Green
} catch {
    Write-Host "✗ API Token authentication failed: $($_.Exception.Message)" -ForegroundColor Red
}
Write-Host ""

Write-Host "Step 2: Test with JWT Token (Login)" -ForegroundColor Yellow
Write-Host "Logging in..."
Write-Host ""

try {
    $loginBody = @{
        username = "admin"
        password = "admin123"
    } | ConvertTo-Json
    
    $loginResponse = Invoke-RestMethod -Uri "$BaseUrl/api/auth/login" `
        -Method Post `
        -ContentType "application/json" `
        -Body $loginBody
    
    Write-Host "✓ Login successful!" -ForegroundColor Green
    $jwtToken = $loginResponse.token
    Write-Host "JWT Token: $($jwtToken.Substring(0, 50))..."
    Write-Host ""
    
    $headers = @{
        "Authorization" = "Bearer $jwtToken"
    }
    $response = Invoke-RestMethod -Uri "$BaseUrl/api/documents" -Headers $headers -Method Get
    Write-Host "✓ JWT Token authentication successful!" -ForegroundColor Green
} catch {
    Write-Host "✗ Authentication failed: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Yellow
Write-Host "Test Complete" -ForegroundColor Yellow
Write-Host "========================================" -ForegroundColor Yellow
Write-Host ""
Write-Host "Remember:"
Write-Host "- API Tokens (UUID) are for automation"
Write-Host "- JWT Tokens are for user applications (more secure)"
Write-Host ""
