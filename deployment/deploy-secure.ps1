# PowerShell wrapper for secure deployment
# This keeps the window open and shows any errors

$ErrorActionPreference = "Stop"

Write-Host "Starting secure deployment..." -ForegroundColor Green
Write-Host "This deployment includes:" -ForegroundColor Cyan
Write-Host "  ✓ TLS 1.3 only" -ForegroundColor Gray
Write-Host "  ✓ Network isolation (DMZ/Internal/Outbound)" -ForegroundColor Gray
Write-Host "  ✓ Egress proxy" -ForegroundColor Gray
Write-Host "  ✓ Read-only filesystems" -ForegroundColor Gray
Write-Host "  ✓ Docker secrets" -ForegroundColor Gray
Write-Host "  ✓ NO JSON corruption (charset/gzip removed)" -ForegroundColor Gray
Write-Host ""

# Run the bash script
& "C:\Program Files\Git\bin\bash.exe" -c "cd '/c/Data/synergytechhub/Project' && ./deploy-secure.sh"

$exitCode = $LASTEXITCODE

if ($exitCode -ne 0) {
    Write-Host "`nSecure deployment failed with exit code: $exitCode" -ForegroundColor Red
    Write-Host "Press any key to close..." -ForegroundColor Yellow
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
    exit $exitCode
}

Write-Host "`nPress any key to close..." -ForegroundColor Green
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
