#Requires -Version 7.0
<#
.SYNOPSIS
    Applies context menu configuration from a JSON file.

.DESCRIPTION
    Reads a configuration file and applies the specified context menu changes.
    Creates a backup before applying changes.

.PARAMETER ConfigFile
    Path to the JSON configuration file.

.PARAMETER DryRun
    Preview changes without applying them.

.EXAMPLE
    .\Apply-ContextMenu.ps1 -ConfigFile config.json

.EXAMPLE
    .\Apply-ContextMenu.ps1 -ConfigFile config.json -DryRun
#>

param(
    [Parameter(Mandatory)]
    [string]$ConfigFile,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Import module
$modulePath = Join-Path $PSScriptRoot "ContextMenuEngine.psm1"
Import-Module $modulePath -Force

# Validate config file exists
if (-not (Test-Path $ConfigFile)) {
    throw "Configuration file not found: $ConfigFile"
}

# Load configuration
$configJson = Get-Content $ConfigFile -Raw
$config = $configJson | ConvertFrom-Json

# Convert to hashtable
$configHash = @{
    changes = @()
}

foreach ($change in $config.changes) {
    $changeHash = @{
        action = $change.action
        context = $change.context
    }

    if ($change.item) {
        $changeHash.item = @{
            displayName = $change.item.displayName
            command = $change.item.command
            icon = $change.item.icon
            position = $change.item.position
            extended = $change.item.extended
        }
    }

    if ($change.registryPath) {
        $changeHash.registryPath = $change.registryPath
    }

    if ($change.order) {
        $changeHash.order = $change.order
    }

    $configHash.changes += $changeHash
}

# Apply configuration
try {
    $result = Invoke-CmApply -Configuration $configHash -DryRun:$DryRun

    if ($DryRun) {
        Write-Host "Dry Run - Preview:" -ForegroundColor Cyan
        $result.Preview | ConvertTo-Json -Depth 10 | Write-Host
    } else {
        Write-Host "Changes applied successfully!" -ForegroundColor Green
        Write-Host "Backup ID: $($result.BackupId)" -ForegroundColor Yellow
        Write-Host "Applied: $($result.Applied) changes" -ForegroundColor Green

        if ($result.Errors.Count -gt 0) {
            Write-Host "Errors encountered:" -ForegroundColor Red
            $result.Errors | ForEach-Object {
                Write-Host "  - $($_.Error)" -ForegroundColor Red
            }
        }
    }
} catch {
    Write-Host "Error: $_" -ForegroundColor Red
    exit 1
}