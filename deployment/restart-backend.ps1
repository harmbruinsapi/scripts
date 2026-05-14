# Stop any Java processes using port 8080 and restart backend

Write-Host "============================================" -ForegroundColor Cyan
Write-Host "Backend Restart Script" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# Find process using port 8080
Write-Host "1. Checking port 8080..." -ForegroundColor Yellow
$processInfo = netstat -ano | findstr :8080
if ($processInfo) {
    Write-Host "   Found process using port 8080:" -ForegroundColor Yellow
    Write-Host "   $processInfo" -ForegroundColor White
    
    # Extract PID
    $pid = ($processInfo -split '\s+')[-1]
    Write-Host "   Process ID: $pid" -ForegroundColor White
    
    # Get process details
    try {
        $process = Get-Process -Id $pid -ErrorAction SilentlyContinue
        if ($process) {
            Write-Host "   Process Name: $($process.Name)" -ForegroundColor White
            Write-Host ""
            
            $confirm = Read-Host "   Do you want to stop this process? (y/n)"
            if ($confirm -eq 'y') {
                Write-Host "   Stopping process $pid..." -ForegroundColor Yellow
                Stop-Process -Id $pid -Force
                Write-Host "   ✅ Process stopped!" -ForegroundColor Green
                Start-Sleep -Seconds 2
            } else {
                Write-Host "   Cancelled. Exiting..." -ForegroundColor Red
                exit 1
            }
        }
    } catch {
        Write-Host "   ⚠️ Could not get process details" -ForegroundColor Yellow
    }
} else {
    Write-Host "   ✅ Port 8080 is free" -ForegroundColor Green
}

Write-Host ""
Write-Host "2. Starting backend..." -ForegroundColor Yellow
Write-Host ""

# Change to backend directory
Set-Location -Path $PSScriptRoot

# Start Maven
Write-Host "Running: mvn spring-boot:run -DskipTests" -ForegroundColor Cyan
Write-Host ""
mvn spring-boot:run -DskipTests
