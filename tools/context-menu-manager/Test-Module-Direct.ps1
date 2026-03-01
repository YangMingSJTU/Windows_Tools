#Requires -Version 7.0
# Direct test of module functions

$ErrorActionPreference = "Stop"

# Get the module path
$modulePath = "D:\GitHub\Windows_Tools\tools\context-menu-manager\src\backend\ContextMenuEngine.psm1"

Write-Host "Loading module from: $modulePath" -ForegroundColor Cyan

# Try Import-Module with -Global
try {
    Import-Module $modulePath -Force -Global -Verbose
    Write-Host "Module imported" -ForegroundColor Green
} catch {
    Write-Host "Import failed: $_" -ForegroundColor Red
    exit 1
}

# List exported functions
Write-Host "`nExported functions:" -ForegroundColor Cyan
Get-Command -Module ContextMenuEngine | ForEach-Object { Write-Host "  - $($_.Name)" -ForegroundColor Gray }

# Test a function
try {
    $locations = Get-CmRegistryLocations
    Write-Host "`n✓ Get-CmRegistryLocations works! Found $($locations.Count) contexts" -ForegroundColor Green
} catch {
    Write-Host "`n✗ Function call failed: $_" -ForegroundColor Red
}
