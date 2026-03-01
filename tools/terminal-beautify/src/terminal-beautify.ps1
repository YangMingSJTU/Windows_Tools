param(
    [int]$Port = 47821,
    [switch]$OpenBrowser
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$serverScript = Join-Path $PSScriptRoot "backend\Start-Server.ps1"
& $serverScript -Port $Port -OpenBrowser:$OpenBrowser
