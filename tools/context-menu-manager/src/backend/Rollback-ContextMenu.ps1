#Requires -Version 7.0
<#
.SYNOPSIS
    Rolls back context menu changes to a previous backup.

.DESCRIPTION
    Restores context menu configuration from a backup created by the tool.

.PARAMETER BackupId
    The backup ID to restore (e.g., "20260301-143022-a3f5b2").

.PARAMETER List
    List all available backups.

.EXAMPLE
    .\Rollback-ContextMenu.ps1 -List

.EXAMPLE
    .\Rollback-ContextMenu.ps1 -BackupId "20260301-143022-a3f5b2"
#>

param(
    [string]$BackupId,
    [switch]$List
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Import module
$modulePath = Join-Path $PSScriptRoot "ContextMenuEngine.psm1"
Import-Module $modulePath -Force

if ($List) {
    # List all backups
    $backups = Get-CmBackups

    if ($backups.Count -eq 0) {
        Write-Host "No backups found." -ForegroundColor Yellow
        exit 0
    }

    Write-Host "Available backups:" -ForegroundColor Cyan
    Write-Host ""

    foreach ($backup in $backups) {
        Write-Host "Backup ID: $($backup.BackupId)" -ForegroundColor Green
        Write-Host "Timestamp: $($backup.Timestamp)" -ForegroundColor Gray
        Write-Host "Path: $($backup.Path)" -ForegroundColor Gray
        Write-Host ""
    }

    exit 0
}

if (-not $BackupId) {
    Write-Host "Error: BackupId is required. Use -List to see available backups." -ForegroundColor Red
    exit 1
}

# Perform rollback
try {
    Write-Host "Rolling back to backup: $BackupId" -ForegroundColor Cyan

    $result = Invoke-CmRollback -BackupId $BackupId

    Write-Host "Rollback successful!" -ForegroundColor Green
    Write-Host "Restored $($result.FilesRestored) registry files" -ForegroundColor Green
} catch {
    Write-Host "Error: $_" -ForegroundColor Red
    exit 1
}