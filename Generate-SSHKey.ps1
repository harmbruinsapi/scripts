# Generate-SSHKey.ps1
# Generates SSH key via SynergyTechHub Provisioning Service API
# The key is generated ON the server with proper validation

[CmdletBinding()]
param(
    [Parameter()]
    [string]$ServerHost = "213.32.24.254",
    
    [Parameter()]
    [int]$Port = 3500,
    
    [Parameter()]
    [string]$OutputPath = "$env:USERPROFILE\.ssh\id_ed25519_synergy",
    
    [Parameter()]
    [switch]$SkipConnectionTest
)

# Colors for output
$SuccessColor = "Green"
$ErrorColor = "Red"
$WarningColor = "Yellow"
$InfoColor = "Cyan"

Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor $InfoColor
Write-Host "║        SynergyTechHub SSH Key Generator v1.0.0            ║" -ForegroundColor $InfoColor
Write-Host "╚════════════════════════════════════════════════════════════╝`n" -ForegroundColor $InfoColor

# Validate prerequisites
Write-Host "🔍 Checking prerequisites..." -ForegroundColor $InfoColor

# Check if output directory exists
$sshDir = Split-Path -Parent $OutputPath
if (-not (Test-Path $sshDir)) {
    Write-Host "📁 Creating SSH directory: $sshDir" -ForegroundColor $InfoColor
    New-Item -ItemType Directory -Path $sshDir -Force | Out-Null
}

# Check if key already exists
if (Test-Path $OutputPath) {
    Write-Host "⚠️  Warning: Key already exists at $OutputPath" -ForegroundColor $WarningColor
    $overwrite = Read-Host "Do you want to overwrite it? (y/N)"
    if ($overwrite -ne 'y' -and $overwrite -ne 'Y') {
        Write-Host "❌ Operation cancelled by user" -ForegroundColor $WarningColor
        exit 0
    }
}

# API URL
$apiUrl = "http://${ServerHost}:${Port}/api/admin/generate-ssh-key"
Write-Host "🌐 API Endpoint: $apiUrl" -ForegroundColor $InfoColor

# Generate SSH key via API
Write-Host "`n🔑 Generating SSH key on server..." -ForegroundColor $InfoColor

try {
    $response = Invoke-RestMethod -Uri $apiUrl -Method POST -ContentType "application/json" -ErrorAction Stop
    
    Write-Host "✅ SSH key generated successfully!" -ForegroundColor $SuccessColor
    
    # Display validation results
    Write-Host "`n📊 Validation Results:" -ForegroundColor $InfoColor
    Write-Host "══════════════════════════════════════════════════════════" -ForegroundColor $InfoColor
    
    $validation = $response.validation
    
    # Key Generated
    $icon = if ($validation.keyGenerated) { "✅" } else { "❌" }
    $color = if ($validation.keyGenerated) { $SuccessColor } else { $ErrorColor }
    Write-Host "  $icon Key Generated: $($validation.keyGenerated)" -ForegroundColor $color
    
    # Format Valid
    $icon = if ($validation.formatValid) { "✅" } else { "❌" }
    $color = if ($validation.formatValid) { $SuccessColor } else { $ErrorColor }
    Write-Host "  $icon Format Valid: $($validation.formatValid)" -ForegroundColor $color
    
    # Duplicate Check
    $icon = if ($validation.isDuplicate) { "⚠️ " } else { "✅" }
    $color = if ($validation.isDuplicate) { $WarningColor } else { $SuccessColor }
    $status = if ($validation.isDuplicate) { "DUPLICATE KEY!" } else { "Unique" }
    Write-Host "  $icon Is Duplicate: $status" -ForegroundColor $color
    
    # Added to Server
    $icon = if ($validation.addedToAuthorizedKeys) { "✅" } else { "❌" }
    $color = if ($validation.addedToAuthorizedKeys) { $SuccessColor } else { $ErrorColor }
    Write-Host "  $icon Added to Server: $($validation.addedToAuthorizedKeys)" -ForegroundColor $color
    
    # Connection Test
    $icon = if ($validation.connectionTest.success) { "✅" } else { "❌" }
    $color = if ($validation.connectionTest.success) { $SuccessColor } else { $ErrorColor }
    Write-Host "  $icon Connection Test: $($validation.connectionTest.success)" -ForegroundColor $color
    
    if (-not $validation.connectionTest.success) {
        Write-Host "     Message: $($validation.connectionTest.message)" -ForegroundColor $WarningColor
    }
    
    Write-Host "`n📍 Server Information:" -ForegroundColor $InfoColor
    Write-Host "══════════════════════════════════════════════════════════" -ForegroundColor $InfoColor
    Write-Host "  Host: $($validation.serverHost)" -ForegroundColor White
    Write-Host "  Timestamp: $($validation.timestamp)" -ForegroundColor White
    
    # Check if validation passed critical checks
    if (-not $validation.formatValid) {
        Write-Host "`n❌ ERROR: Generated key has invalid format!" -ForegroundColor $ErrorColor
        Write-Host "This should never happen. Please report this bug." -ForegroundColor $ErrorColor
        exit 1
    }
    
    if (-not $validation.addedToAuthorizedKeys) {
        Write-Host "`n❌ ERROR: Key was not added to server!" -ForegroundColor $ErrorColor
        if ($validation.isDuplicate) {
            Write-Host "The key already exists on the server. You may already have access." -ForegroundColor $WarningColor
        }
        exit 1
    }
    
    # Save keys
    Write-Host "`n💾 Saving keys to local filesystem..." -ForegroundColor $InfoColor
    
    # Save private key (no newline at end to avoid corruption)
    [System.IO.File]::WriteAllText($OutputPath, $response.privateKey)
    Write-Host "  ✅ Private key: $OutputPath" -ForegroundColor $SuccessColor
    
    # Save public key
    $response.publicKey | Out-File -FilePath "$OutputPath.pub" -Encoding ASCII
    Write-Host "  ✅ Public key: $OutputPath.pub" -ForegroundColor $SuccessColor
    
    # Set permissions (Windows)
    Write-Host "`n🔒 Setting file permissions..." -ForegroundColor $InfoColor
    try {
        icacls $OutputPath /inheritance:r /grant:r "$env:USERNAME`:R" | Out-Null
        Write-Host "  ✅ Permissions set successfully" -ForegroundColor $SuccessColor
    }
    catch {
        Write-Host "  ⚠️  Warning: Could not set permissions: $_" -ForegroundColor $WarningColor
        Write-Host "     You may need to set permissions manually." -ForegroundColor $WarningColor
    }
    
    # Test SSH connection (if not skipped)
    if (-not $SkipConnectionTest) {
        Write-Host "`n🔍 Testing SSH connection..." -ForegroundColor $InfoColor
        Write-Host "══════════════════════════════════════════════════════════" -ForegroundColor $InfoColor
        
        $sshTestCommand = "ssh -i `"$OutputPath`" -o StrictHostKeyChecking=no -o ConnectTimeout=5 ubuntu@$ServerHost `"echo 'SSH_CONNECTION_TEST_SUCCESS'`""
        
        try {
            $testResult = Invoke-Expression $sshTestCommand 2>&1
            
            if ($testResult -match "SSH_CONNECTION_TEST_SUCCESS") {
                Write-Host "✅ SSH connection test PASSED!" -ForegroundColor $SuccessColor
                Write-Host "   You can now access the server with this key." -ForegroundColor $SuccessColor
            }
            else {
                Write-Host "⚠️  SSH connection test FAILED" -ForegroundColor $WarningColor
                Write-Host "   The key was generated correctly but SSH connection failed." -ForegroundColor $WarningColor
                Write-Host "   This may be due to firewall or network configuration." -ForegroundColor $WarningColor
                Write-Host "   Try connecting manually with:" -ForegroundColor $InfoColor
                Write-Host "   ssh -i `"$OutputPath`" ubuntu@$ServerHost" -ForegroundColor White
            }
        }
        catch {
            Write-Host "⚠️  Could not test SSH connection: $_" -ForegroundColor $WarningColor
        }
    }
    
    # Success summary
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor $SuccessColor
    Write-Host "║              ✅ KEY GENERATION COMPLETED                   ║" -ForegroundColor $SuccessColor
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor $SuccessColor
    
    Write-Host "`n📝 How to use your new SSH key:" -ForegroundColor $InfoColor
    Write-Host "══════════════════════════════════════════════════════════" -ForegroundColor $InfoColor
    Write-Host ""
    Write-Host "  Connect to server:" -ForegroundColor White
    Write-Host "    ssh -i `"$OutputPath`" ubuntu@$ServerHost" -ForegroundColor $InfoColor
    Write-Host ""
    Write-Host "  Add to SSH config (~/.ssh/config):" -ForegroundColor White
    Write-Host "    Host synergy" -ForegroundColor $InfoColor
    Write-Host "      HostName $ServerHost" -ForegroundColor $InfoColor
    Write-Host "      User ubuntu" -ForegroundColor $InfoColor
    Write-Host "      IdentityFile $OutputPath" -ForegroundColor $InfoColor
    Write-Host ""
    Write-Host "  Then connect with:" -ForegroundColor White
    Write-Host "    ssh synergy" -ForegroundColor $InfoColor
    Write-Host ""
    
    Write-Host "⚠️  Security Reminders:" -ForegroundColor $WarningColor
    Write-Host "  • Keep your private key secure" -ForegroundColor White
    Write-Host "  • Never share your private key" -ForegroundColor White
    Write-Host "  • Never commit the private key to Git" -ForegroundColor White
    Write-Host "  • Back up your key to a secure location" -ForegroundColor White
    Write-Host ""
    
}
catch {
    Write-Host "`n❌ ERROR: Failed to generate SSH key" -ForegroundColor $ErrorColor
    Write-Host "══════════════════════════════════════════════════════════" -ForegroundColor $ErrorColor
    Write-Host "Error details: $($_.Exception.Message)" -ForegroundColor $ErrorColor
    Write-Host ""
    Write-Host "Troubleshooting:" -ForegroundColor $InfoColor
    Write-Host "  • Check if the server is accessible: ping $ServerHost" -ForegroundColor White
    Write-Host "  • Verify the API is running: curl http://${ServerHost}:${Port}/health" -ForegroundColor White
    Write-Host "  • Check firewall settings on the server" -ForegroundColor White
    Write-Host "  • Contact your system administrator" -ForegroundColor White
    Write-Host ""
    exit 1
}

Write-Host "🎉 All done! Enjoy your secure SSH access!" -ForegroundColor $SuccessColor
Write-Host ""
