#Requires -Version 7.0
# Quick verification script

$modulePath = Join-Path $PSScriptRoot "src\backend\ContextMenuEngine.psm1"
Write-Host "Testing module: $modulePath" -ForegroundColor Cyan

try {
    Import-Module $modulePath -Force -Global
    Write-Host "✓ Module imported successfully" -ForegroundColor Green

    # Test basic functions
    $locations = Get-CmRegistryLocations
    Write-Host "✓ Get-CmRegistryLocations: Found $($locations.Count) contexts" -ForegroundColor Green

    $items = Get-CmMenuItems
    Write-Host "✓ Get-CmMenuItems: Loaded menu items for $($items.Keys.Count) contexts" -ForegroundColor Green

    $backups = Get-CmBackups
    Write-Host "✓ Get-CmBackups: Found $($backups.Count) backups" -ForegroundColor Green

    # Test validation
    $testItem = @{
        DisplayName = "Test"
        Command = "notepad.exe"
        Context = "AllFiles"
    }
    Test-CmMenuItem -MenuItem $testItem
    Write-Host "✓ Test-CmMenuItem: Validation works" -ForegroundColor Green

    Write-Host "`nAll basic tests passed!" -ForegroundColor Green
    Write-Host "`nYou can now start the web UI with:" -ForegroundColor Cyan
    Write-Host "  pwsh -File .\src\context-menu-manager.ps1 -OpenBrowser" -ForegroundColor Yellow
} catch {
    Write-Host "✗ Error: $_" -ForegroundColor Red
    Write-Host $_.ScriptStackTrace -ForegroundColor Red
    exit 1
}
