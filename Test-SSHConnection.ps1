# Test-SSHConnection.ps1
# Quick SSH connectivity diagnostic tool

param(
    [string]$ServerHost = "213.32.24.254",
    [string]$ServerUser = "ubuntu",
    [string]$KeyPath = "$env:USERPROFILE\.ssh\id_ed25519_synergy",
    [int]$Port = 22
)

$ErrorActionPreference = "SilentlyContinue"

Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║       SSH Connection Diagnostic Tool v1.0                 ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════╝`n" -ForegroundColor Cyan

Write-Host "Target: " -NoNewline -ForegroundColor Yellow
Write-Host "$ServerUser@$ServerHost`:$Port`n" -ForegroundColor White

# Test 1: SSH Key File
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray
Write-Host "TEST 1: SSH Key File" -ForegroundColor Cyan
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray

if (Test-Path $KeyPath) {
    Write-Host "✅ Key file exists: $KeyPath" -ForegroundColor Green
    
    # Check permissions
    $acl = Get-Acl $KeyPath
    $accessRules = $acl.Access | Where-Object { $_.IdentityReference -like "*$env:USERNAME*" }
    
    if ($accessRules) {
        Write-Host "✅ Permissions set for current user" -ForegroundColor Green
    }
    else {
        Write-Host "⚠️  Warning: No explicit permissions for current user" -ForegroundColor Yellow
    }
    
    # Verify key format
    $keyContent = Get-Content $KeyPath -Raw
    if ($keyContent -match "BEGIN OPENSSH PRIVATE KEY") {
        Write-Host "✅ Key format appears valid (OpenSSH)" -ForegroundColor Green
        
        # Try to get fingerprint
        $fingerprint = ssh-keygen -l -f $KeyPath 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Host "✅ Key fingerprint: $fingerprint" -ForegroundColor Green
        }
        else {
            Write-Host "⚠️  Warning: Could not read key fingerprint" -ForegroundColor Yellow
        }
    }
    else {
        Write-Host "❌ Key format invalid or corrupted" -ForegroundColor Red
    }
}
else {
    Write-Host "❌ Key file not found: $KeyPath" -ForegroundColor Red
    Write-Host "   Generate a new key using the web UI or PowerShell script" -ForegroundColor Gray
}

# Test 2: Network Connectivity
Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray
Write-Host "TEST 2: Network Connectivity" -ForegroundColor Cyan
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray

Write-Host "Testing ping..." -ForegroundColor Gray
$ping = Test-Connection -ComputerName $ServerHost -Count 2 -Quiet

if ($ping) {
    Write-Host "✅ Server is reachable (ping successful)" -ForegroundColor Green
    
    # Get ping statistics
    $pingStats = ping -n 2 $ServerHost | Select-String "time="
    if ($pingStats) {
        Write-Host "   Response times: $($pingStats -join ', ')" -ForegroundColor Gray
    }
}
else {
    Write-Host "❌ Server is not reachable (ping failed)" -ForegroundColor Red
    Write-Host "   Possible causes:" -ForegroundColor Gray
    Write-Host "   • Server is offline" -ForegroundColor Gray
    Write-Host "   • ICMP (ping) is blocked by firewall" -ForegroundColor Gray
    Write-Host "   • Network connectivity issue" -ForegroundColor Gray
}

# Test 3: SSH Port
Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray
Write-Host "TEST 3: SSH Port Accessibility" -ForegroundColor Cyan
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray

Write-Host "Testing port $Port..." -ForegroundColor Gray
$portTest = Test-NetConnection -ComputerName $ServerHost -Port $Port -WarningAction SilentlyContinue

if ($portTest.TcpTestSucceeded) {
    Write-Host "✅ Port $Port is OPEN and accessible" -ForegroundColor Green
}
else {
    Write-Host "❌ Port $Port is CLOSED or blocked" -ForegroundColor Red
    Write-Host "   Possible causes:" -ForegroundColor Gray
    Write-Host "   • Firewall blocking port $Port" -ForegroundColor Gray
    Write-Host "   • SSH service not running" -ForegroundColor Gray
    Write-Host "   • SSH configured on different port" -ForegroundColor Gray
    Write-Host "   • Network filtering/restriction" -ForegroundColor Gray
}

# Test 4: SSH Connection
Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray
Write-Host "TEST 4: SSH Connection" -ForegroundColor Cyan
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray

if ((Test-Path $KeyPath) -and $portTest.TcpTestSucceeded) {
    Write-Host "Attempting SSH connection..." -ForegroundColor Gray
    
    $sshCommand = "ssh -i `"$KeyPath`" -o StrictHostKeyChecking=no -o ConnectTimeout=5 -o BatchMode=yes $ServerUser@$ServerHost -p $Port `"echo 'SSH_TEST_SUCCESS'`" 2>&1"
    $sshResult = Invoke-Expression $sshCommand
    
    if ($sshResult -match "SSH_TEST_SUCCESS") {
        Write-Host "✅ SSH connection SUCCESSFUL!" -ForegroundColor Green
        Write-Host "   You can connect with:" -ForegroundColor Gray
        Write-Host "   ssh -i `"$KeyPath`" $ServerUser@$ServerHost" -ForegroundColor White
    }
    else {
        Write-Host "❌ SSH connection FAILED" -ForegroundColor Red
        Write-Host "   Error details:" -ForegroundColor Gray
        Write-Host "   $sshResult" -ForegroundColor DarkGray
        
        if ($sshResult -match "Permission denied") {
            Write-Host "`n   Possible causes:" -ForegroundColor Gray
            Write-Host "   • Public key not added to server's authorized_keys" -ForegroundColor Gray
            Write-Host "   • Wrong username" -ForegroundColor Gray
            Write-Host "   • Key file permissions incorrect" -ForegroundColor Gray
        }
        elseif ($sshResult -match "Connection refused") {
            Write-Host "`n   Possible causes:" -ForegroundColor Gray
            Write-Host "   • SSH service not running on server" -ForegroundColor Gray
            Write-Host "   • Firewall blocking connection" -ForegroundColor Gray
        }
    }
}
else {
    Write-Host "⚠️  Skipping SSH connection test" -ForegroundColor Yellow
    if (-not (Test-Path $KeyPath)) {
        Write-Host "   Reason: Key file not found" -ForegroundColor Gray
    }
    elseif (-not $portTest.TcpTestSucceeded) {
        Write-Host "   Reason: Port $Port is not accessible" -ForegroundColor Gray
    }
}

# Summary
Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray
Write-Host "SUMMARY" -ForegroundColor Cyan
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray

$keyExists = Test-Path $KeyPath
$serverReachable = $ping
$portOpen = $portTest.TcpTestSucceeded
$sshWorks = ($sshResult -match "SSH_TEST_SUCCESS")

Write-Host "`nDiagnostic Results:" -ForegroundColor White
Write-Host "  SSH Key File:       $(if($keyExists){'✅ OK'}else{'❌ MISSING'})" -ForegroundColor $(if ($keyExists) { "Green" }else { "Red" })
Write-Host "  Server Reachable:   $(if($serverReachable){'✅ YES'}else{'❌ NO'})" -ForegroundColor $(if ($serverReachable) { "Green" }else { "Red" })
Write-Host "  Port $Port Open:      $(if($portOpen){'✅ YES'}else{'❌ NO'})" -ForegroundColor $(if ($portOpen) { "Green" }else { "Red" })
Write-Host "  SSH Connection:     $(if($sshWorks){'✅ SUCCESS'}else{'❌ FAILED'})" -ForegroundColor $(if ($sshWorks) { "Green" }else { "Red" })

if ($sshWorks) {
    Write-Host "`n🎉 Everything is working! You can connect to the server." -ForegroundColor Green
}
elseif ($keyExists -and $serverReachable -and -not $portOpen) {
    Write-Host "`n⚠️  Port $Port is blocked by firewall." -ForegroundColor Yellow
    Write-Host "   Action: Contact server administrator to open port $Port" -ForegroundColor White
}
elseif ($keyExists -and -not $serverReachable) {
    Write-Host "`n⚠️  Server is not reachable." -ForegroundColor Yellow
    Write-Host "   Action: Check network connection or server status" -ForegroundColor White
}
elseif (-not $keyExists) {
    Write-Host "`n⚠️  SSH key is missing." -ForegroundColor Yellow
    Write-Host "   Action: Generate a new key using the web UI or API" -ForegroundColor White
}
else {
    Write-Host "`n⚠️  Multiple issues detected." -ForegroundColor Yellow
    Write-Host "   Action: Review the test results above" -ForegroundColor White
}

Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray
Write-Host "For more help, see: SSH_KEY_SETUP_STATUS.md" -ForegroundColor Gray
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n" -ForegroundColor DarkGray

$ErrorActionPreference = "Continue"
