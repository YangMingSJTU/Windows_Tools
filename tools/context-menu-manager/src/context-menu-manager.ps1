#Requires -Version 7.0
<#
.SYNOPSIS
    Entry point for Context Menu Manager.

.DESCRIPTION
    Starts the web UI server for managing Windows context menus.

.PARAMETER Port
    Port number to listen on (default: 47822).

.PARAMETER OpenBrowser
    Automatically open the web browser after starting the server.

.EXAMPLE
    .\context-menu-manager.ps1 -OpenBrowser

.EXAMPLE
    .\context-menu-manager.ps1 -Port 8080
#>

param(
    [int]$Port = 47822,
    [switch]$OpenBrowser
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$serverScript = Join-Path $PSScriptRoot "backend\Start-Server.ps1"

& $serverScript -Port $Port -OpenBrowser:$OpenBrowser