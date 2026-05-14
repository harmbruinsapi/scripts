# PowerShell script to create OVHcloud S3 bucket
# This script uses AWS CLI which is compatible with OVHcloud S3

param(
    [string]$BucketName = "encrypted-documents",
    [string]$Endpoint = "https://s3.gra.io.cloud.ovh.net",
    [string]$Region = "gra"
)

Write-Host "================================================" -ForegroundColor Cyan
Write-Host "OVHcloud S3 Bucket Creation Script" -ForegroundColor Cyan
Write-Host "================================================" -ForegroundColor Cyan
Write-Host ""

# Check if AWS CLI is installed
$awsCliInstalled = Get-Command aws -ErrorAction SilentlyContinue
if (-not $awsCliInstalled) {
    Write-Host "❌ AWS CLI is not installed!" -ForegroundColor Red
    Write-Host ""
    Write-Host "Please install AWS CLI:" -ForegroundColor Yellow
    Write-Host "  1. Download from: https://aws.amazon.com/cli/" -ForegroundColor Yellow
    Write-Host "  2. Or use winget: winget install Amazon.AWSCLI" -ForegroundColor Yellow
    Write-Host ""
    exit 1
}

Write-Host "✅ AWS CLI is installed" -ForegroundColor Green
Write-Host ""

# Load credentials from .env file
$envFile = Join-Path $PSScriptRoot ".env"
if (Test-Path $envFile) {
    Write-Host "📄 Loading credentials from .env file..." -ForegroundColor Yellow
    Get-Content $envFile | ForEach-Object {
        if ($_ -match '^OVH_S3_ACCESS_KEY=(.+)$') {
            $env:AWS_ACCESS_KEY_ID = $matches[1]
            Write-Host "   ✓ Access Key loaded" -ForegroundColor Green
        }
        if ($_ -match '^OVH_S3_SECRET_KEY=(.+)$') {
            $env:AWS_SECRET_ACCESS_KEY = $matches[1]
            Write-Host "   ✓ Secret Key loaded" -ForegroundColor Green
        }
    }
} else {
    Write-Host "⚠️ .env file not found at: $envFile" -ForegroundColor Yellow
    Write-Host "Please set environment variables manually:" -ForegroundColor Yellow
    Write-Host "  `$env:AWS_ACCESS_KEY_ID = 'your-access-key'" -ForegroundColor Yellow
    Write-Host "  `$env:AWS_SECRET_ACCESS_KEY = 'your-secret-key'" -ForegroundColor Yellow
    Write-Host ""
}

# Check if credentials are set
if (-not $env:AWS_ACCESS_KEY_ID -or -not $env:AWS_SECRET_ACCESS_KEY) {
    Write-Host "❌ AWS credentials not set!" -ForegroundColor Red
    Write-Host ""
    Write-Host "Please set the following environment variables:" -ForegroundColor Yellow
    Write-Host "  `$env:AWS_ACCESS_KEY_ID = 'your-access-key'" -ForegroundColor Yellow
    Write-Host "  `$env:AWS_SECRET_ACCESS_KEY = 'your-secret-key'" -ForegroundColor Yellow
    Write-Host ""
    exit 1
}

Write-Host ""
Write-Host "================================================" -ForegroundColor Cyan
Write-Host "Configuration:" -ForegroundColor Cyan
Write-Host "================================================" -ForegroundColor Cyan
Write-Host "Bucket Name: $BucketName" -ForegroundColor White
Write-Host "Endpoint:    $Endpoint" -ForegroundColor White
Write-Host "Region:      $Region" -ForegroundColor White
Write-Host "Access Key:  $($env:AWS_ACCESS_KEY_ID.Substring(0, 8))..." -ForegroundColor White
Write-Host ""

# Check if bucket already exists
Write-Host "🔍 Checking if bucket exists..." -ForegroundColor Yellow
$bucketExists = $false
try {
    aws s3 ls s3://$BucketName --endpoint-url $Endpoint 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) {
        $bucketExists = $true
    }
} catch {
    $bucketExists = $false
}

if ($bucketExists) {
    Write-Host "✅ Bucket '$BucketName' already exists!" -ForegroundColor Green
    Write-Host ""
    Write-Host "Testing bucket access..." -ForegroundColor Yellow
    aws s3 ls s3://$BucketName/ --endpoint-url $Endpoint
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✅ Bucket is accessible!" -ForegroundColor Green
    } else {
        Write-Host "⚠️ Bucket exists but may not be accessible with these credentials" -ForegroundColor Yellow
    }
} else {
    Write-Host "📦 Bucket does not exist. Creating..." -ForegroundColor Yellow
    Write-Host ""
    
    # Create the bucket
    aws s3 mb s3://$BucketName --endpoint-url $Endpoint --region $Region
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✅ Bucket '$BucketName' created successfully!" -ForegroundColor Green
        Write-Host ""
        
        # Verify bucket creation
        Write-Host "🔍 Verifying bucket..." -ForegroundColor Yellow
        aws s3 ls s3://$BucketName/ --endpoint-url $Endpoint
        
        if ($LASTEXITCODE -eq 0) {
            Write-Host "✅ Bucket verified and accessible!" -ForegroundColor Green
        }
    } else {
        Write-Host "❌ Failed to create bucket!" -ForegroundColor Red
        Write-Host ""
        Write-Host "Common issues:" -ForegroundColor Yellow
        Write-Host "  • Bucket name already taken globally" -ForegroundColor Yellow
        Write-Host "  • Invalid credentials" -ForegroundColor Yellow
        Write-Host "  • Insufficient permissions" -ForegroundColor Yellow
        Write-Host "  • Invalid bucket name (lowercase, no spaces, etc.)" -ForegroundColor Yellow
        Write-Host ""
        exit 1
    }
}

Write-Host ""
Write-Host "================================================" -ForegroundColor Cyan
Write-Host "Next Steps:" -ForegroundColor Cyan
Write-Host "================================================" -ForegroundColor Cyan
Write-Host "1. Restart your Spring Boot backend" -ForegroundColor White
Write-Host "2. Try uploading a document" -ForegroundColor White
Write-Host "3. Check the S3 bucket for your files" -ForegroundColor White
Write-Host ""
Write-Host "To view bucket contents:" -ForegroundColor Yellow
Write-Host "  aws s3 ls s3://$BucketName/ --endpoint-url $Endpoint --recursive" -ForegroundColor Cyan
Write-Host ""
Write-Host "✅ Done!" -ForegroundColor Green
