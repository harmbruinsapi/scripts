# PowerShell wrapper for deploy-production.sh
# This keeps the window open and shows any errors

$ErrorActionPreference = "Stop"

Write-Host "Starting deployment..." -ForegroundColor Green

# Run the bash script
& "C:\Program Files\Git\bin\bash.exe" -c "cd '/c/Data/synergytechhub/Project' && ./deploy-production.sh"

$exitCode = $LASTEXITCODE

if ($exitCode -ne 0) {
    Write-Host "`nDeployment failed with exit code: $exitCode" -ForegroundColor Red
    Write-Host "Press any key to close..." -ForegroundColor Yellow
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
    exit $exitCode
}

Write-Host "`nPress any key to close..." -ForegroundColor Green
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
