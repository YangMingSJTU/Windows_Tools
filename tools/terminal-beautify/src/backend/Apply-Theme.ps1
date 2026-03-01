param(
    [string]$ThemeFile,
    [switch]$DryRun,
    [string]$WindowsTerminalSettingsPath,
    [string]$BackupRoot,
    [switch]$SkipLegacyConsole
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$modulePath = Join-Path $PSScriptRoot "ThemeEngine.psm1"
Import-Module $modulePath -Force

$theme = $null
if (-not [string]::IsNullOrWhiteSpace($ThemeFile)) {
    if (-not (Test-Path -LiteralPath $ThemeFile)) {
        throw "Theme file not found: $ThemeFile"
    }
    $theme = Get-Content -Raw -LiteralPath $ThemeFile | ConvertFrom-Json
}

$result = Invoke-TbApplyTheme `
    -Theme $theme `
    -DryRun:$DryRun `
    -WindowsTerminalSettingsPath $WindowsTerminalSettingsPath `
    -BackupRoot $BackupRoot `
    -SkipLegacyConsole:$SkipLegacyConsole

$result | ConvertTo-Json -Depth 100
