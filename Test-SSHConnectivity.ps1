# Test-SSHConnectivity.ps1
# Tests SSH connectivity from the server itself via API

[CmdletBinding()]
param(
    [Parameter()]
    [string]$ServerHost = "213.32.24.254",
    
    [Parameter()]
    [int]$Port = 3500
)

$apiUrl = "http://${ServerHost}:${Port}/api/admin/test-ssh-connection"

Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║         SSH Connectivity Test (Server-Side)               ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════╝`n" -ForegroundColor Cyan

Write-Host "🔍 Testing SSH connectivity from server..." -ForegroundColor Yellow
Write-Host "   API: $apiUrl`n" -ForegroundColor Gray

try {
    $response = Invoke-RestMethod -Uri $apiUrl -Method GET -ErrorAction Stop
    
    Write-Host "📊 Test Results" -ForegroundColor Cyan
    Write-Host "══════════════════════════════════════════════════════════" -ForegroundColor Cyan
    Write-Host "Timestamp: $($response.timestamp)" -ForegroundColor Gray
    Write-Host "Server: $($response.server)`n" -ForegroundColor Gray
    
    # Display each test result
    foreach ($testName in $response.tests.PSObject.Properties.Name) {
        $test = $response.tests.$testName
        
        $icon = if ($test.success) { "✅" } else { "❌" }
        $color = if ($test.success) { "Green" } else { "Red" }
        
        Write-Host "$icon $testName" -ForegroundColor $color
        Write-Host "   Message: $($test.message)" -ForegroundColor Gray
        
        if ($test.details) {
            Write-Host "   Details:" -ForegroundColor DarkGray
            $test.details -split "`n" | ForEach-Object {
                if ($_.Trim()) {
                    Write-Host "      $_" -ForegroundColor DarkGray
                }
            }
        }
        Write-Host ""
    }
    
    # Overall status
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Cyan
    $overallIcon = if ($response.overall.success) { "✅" } else { "⚠️" }
    $overallColor = if ($response.overall.success) { "Green" } else { "Yellow" }
    Write-Host "$overallIcon Overall: $($response.overall.message)" -ForegroundColor $overallColor
    
    if ($response.overall.recommendation) {
        Write-Host "`n💡 Recommendation:" -ForegroundColor Yellow
        Write-Host "   $($response.overall.recommendation)" -ForegroundColor White
    }
    
    Write-Host "`n═══════════════════════════════════════════════════════════`n" -ForegroundColor Cyan
    
    # Summary
    $passedTests = ($response.tests.PSObject.Properties | Where-Object { $_.Value.success }).Count
    $totalTests = $response.tests.PSObject.Properties.Count
    
    Write-Host "Summary: $passedTests/$totalTests tests passed" -ForegroundColor $(if ($passedTests -eq $totalTests) { "Green" }else { "Yellow" })
    
    # Exit code based on overall success
    if ($response.overall.success) {
        Write-Host "✅ All checks passed - SSH should be accessible`n" -ForegroundColor Green
        exit 0
    }
    else {
        Write-Host "⚠️  Some checks failed - Review the results above`n" -ForegroundColor Yellow
        exit 1
    }
    
}
catch {
    Write-Host "❌ ERROR: Failed to test SSH connectivity" -ForegroundColor Red
    Write-Host "   $($_.Exception.Message)`n" -ForegroundColor Red
    
    Write-Host "Troubleshooting:" -ForegroundColor Yellow
    Write-Host "  • Check if the API is running: curl http://${ServerHost}:${Port}/api/health" -ForegroundColor Gray
    Write-Host "  • Check if the server is accessible: ping $ServerHost" -ForegroundColor Gray
    Write-Host "  • Verify firewall settings" -ForegroundColor Gray
    Write-Host ""
    exit 1
}
