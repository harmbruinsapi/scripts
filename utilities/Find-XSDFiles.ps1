#!/usr/bin/env powershell
<#
.SYNOPSIS
    Comprehensive XSD file finder with advanced filtering and reporting capabilities

.DESCRIPTION
    This script searches for XML Schema Definition (.xsd) files across the file system
    with various filtering options and detailed reporting features.

.PARAMETER Path
    Root path to search from. Defaults to all available drives.

.PARAMETER MinSize
    Minimum file size in bytes. Default is 0 (no minimum).

.PARAMETER MaxSize
    Maximum file size in bytes. Default is unlimited.

.PARAMETER ExcludePaths
    Array of paths to exclude from search (e.g., temp folders, recycle bin).

.PARAMETER OutputFormat
    Output format: Console, CSV, JSON, HTML. Default is Console.

.PARAMETER OutputFile
    Output file path when using CSV, JSON, or HTML formats.

.EXAMPLE
    .\Find-XSDFiles.ps1
    Basic search of all drives

.EXAMPLE
    .\Find-XSDFiles.ps1 -Path "C:\Program Files" -OutputFormat CSV -OutputFile "xsd_report.csv"
    Search specific path and save to CSV

.EXAMPLE
    .\Find-XSDFiles.ps1 -MinSize 1024 -MaxSize 1048576 -ExcludePaths @("C:\Windows\Temp", "C:\Users\*\AppData")
    Search with size limits and excluded paths
#>

[CmdletBinding()]
param(
    [string[]]$Path = @(),
    [long]$MinSize = 0,
    [long]$MaxSize = [long]::MaxValue,
    [string[]]$ExcludePaths = @(
        "*\Windows\Temp*",
        "*\Users\*\AppData\Local\Temp*",
        "*\$Recycle.Bin*",
        "*\System Volume Information*"
    ),
    [ValidateSet("Console", "CSV", "JSON", "HTML")]
    [string]$OutputFormat = "Console",
    [string]$OutputFile = ""
)

# If no path specified, search all available drives
if ($Path.Count -eq 0) {
    $Path = Get-PSDrive -PSProvider FileSystem | ForEach-Object { $_.Root }
}

Write-Host "🔍 Searching for XSD files..." -ForegroundColor Cyan
Write-Host "Search paths: $($Path -join ', ')" -ForegroundColor Gray

$results = @()
$totalFound = 0

foreach ($searchPath in $Path) {
    if (Test-Path $searchPath) {
        Write-Host "Scanning: $searchPath" -ForegroundColor Yellow
        
        try {
            $files = Get-ChildItem -Path $searchPath -Filter "*.xsd" -Recurse -ErrorAction SilentlyContinue |
                Where-Object {
                    $file = $_
                    
                    # Check size constraints
                    if ($file.Length -lt $MinSize -or $file.Length -gt $MaxSize) {
                        return $false
                    }
                    
                    # Check excluded paths
                    $excluded = $false
                    foreach ($excludePath in $ExcludePaths) {
                        if ($file.FullName -like $excludePath) {
                            $excluded = $true
                            break
                        }
                    }
                    return -not $excluded
                }
            
            foreach ($file in $files) {
                $totalFound++
                
                # Try to get additional XSD info
                $namespace = ""
                $targetNamespace = ""
                try {
                    $content = Get-Content $file.FullName -Raw -ErrorAction SilentlyContinue
                    if ($content -match 'targetNamespace\s*=\s*["\']([^"\']*)["\']') {
                        $targetNamespace = $matches[1]
                    }
                    if ($content -match 'xmlns\s*=\s*["\']([^"\']*)["\']') {
                        $namespace = $matches[1]
                    }
                } catch {
                    # Ignore parsing errors
                }
                
                $results += [PSCustomObject]@{
                    FullPath = $file.FullName
                    Directory = $file.DirectoryName
                    FileName = $file.Name
                    SizeBytes = $file.Length
                    SizeKB = [math]::Round($file.Length / 1KB, 2)
                    CreatedDate = $file.CreationTime
                    ModifiedDate = $file.LastWriteTime
                    TargetNamespace = $targetNamespace
                    DefaultNamespace = $namespace
                    IsReadOnly = $file.IsReadOnly
                }
            }
        } catch {
            Write-Warning "Error scanning $searchPath`: $($_.Exception.Message)"
        }
    } else {
        Write-Warning "Path not found: $searchPath"
    }
}

Write-Host "`n✅ Search completed. Found $totalFound XSD files." -ForegroundColor Green

# Output results based on format
switch ($OutputFormat) {
    "Console" {
        if ($results.Count -gt 0) {
            Write-Host "`n📋 XSD Files Found:" -ForegroundColor Cyan
            $results | Format-Table -Property FileName, SizeKB, ModifiedDate, Directory -AutoSize
            
            # Summary statistics
            Write-Host "`n📊 Summary Statistics:" -ForegroundColor Cyan
            $totalSize = ($results | Measure-Object -Property SizeBytes -Sum).Sum
            $avgSize = ($results | Measure-Object -Property SizeBytes -Average).Average
            
            Write-Host "Total files: $($results.Count)"
            Write-Host "Total size: $([math]::Round($totalSize / 1MB, 2)) MB"
            Write-Host "Average size: $([math]::Round($avgSize / 1KB, 2)) KB"
            
            # Top directories
            $topDirs = $results | Group-Object Directory | Sort-Object Count -Descending | Select-Object -First 5
            if ($topDirs.Count -gt 0) {
                Write-Host "`n📁 Top Directories by XSD Count:" -ForegroundColor Cyan
                $topDirs | Format-Table -Property Name, Count -AutoSize
            }
        } else {
            Write-Host "No XSD files found matching the criteria." -ForegroundColor Yellow
        }
    }
    
    "CSV" {
        if ([string]::IsNullOrEmpty($OutputFile)) {
            $OutputFile = "XSD_Files_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
        }
        $results | Export-Csv -Path $OutputFile -NoTypeInformation -Encoding UTF8
        Write-Host "Results exported to: $OutputFile" -ForegroundColor Green
    }
    
    "JSON" {
        if ([string]::IsNullOrEmpty($OutputFile)) {
            $OutputFile = "XSD_Files_$(Get-Date -Format 'yyyyMMdd_HHmmss').json"
        }
        $results | ConvertTo-Json -Depth 3 | Out-File -FilePath $OutputFile -Encoding UTF8
        Write-Host "Results exported to: $OutputFile" -ForegroundColor Green
    }
    
    "HTML" {
        if ([string]::IsNullOrEmpty($OutputFile)) {
            $OutputFile = "XSD_Files_$(Get-Date -Format 'yyyyMMdd_HHmmss').html"
        }
        
        $html = @"
<!DOCTYPE html>
<html>
<head>
    <title>XSD Files Report - $(Get-Date)</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        table { border-collapse: collapse; width: 100%; }
        th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
        th { background-color: #f2f2f2; }
        .summary { background-color: #e7f3ff; padding: 15px; margin: 20px 0; border-radius: 5px; }
    </style>
</head>
<body>
    <h1>XSD Files Report</h1>
    <div class="summary">
        <h3>Summary</h3>
        <p>Generated: $(Get-Date)</p>
        <p>Total Files Found: $($results.Count)</p>
        <p>Search Paths: $($Path -join ', ')</p>
    </div>
    
    <table>
        <tr>
            <th>File Name</th>
            <th>Full Path</th>
            <th>Size (KB)</th>
            <th>Modified Date</th>
            <th>Target Namespace</th>
        </tr>
"@
        
        foreach ($file in $results) {
            $html += @"
        <tr>
            <td>$($file.FileName)</td>
            <td>$($file.FullPath)</td>
            <td>$($file.SizeKB)</td>
            <td>$($file.ModifiedDate)</td>
            <td>$($file.TargetNamespace)</td>
        </tr>
"@
        }
        
        $html += @"
    </table>
</body>
</html>
"@
        
        $html | Out-File -FilePath $OutputFile -Encoding UTF8
        Write-Host "HTML report generated: $OutputFile" -ForegroundColor Green
    }
}

# Return results for pipeline use
return $results