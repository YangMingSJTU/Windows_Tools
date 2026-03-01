param(
    [string]$BackupId,
    [string]$BackupRoot
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$modulePath = Join-Path $PSScriptRoot "ThemeEngine.psm1"
Import-Module $modulePath -Force

$result = Invoke-TbRollback -BackupId $BackupId -BackupRoot $BackupRoot
$result | ConvertTo-Json -Depth 100
