#Requires -Version 7.0
<#
.SYNOPSIS
    HTTP API server for Context Menu Manager.

.DESCRIPTION
    Starts a local HTTP server on 127.0.0.1:47822 to serve the web UI
    and provide REST API endpoints for context menu management.

.PARAMETER Port
    Port number to listen on (default: 47822).

.PARAMETER OpenBrowser
    Automatically open the web browser after starting the server.

.EXAMPLE
    .\Start-Server.ps1 -OpenBrowser
#>

param(
    [int]$Port = 47822,
    [switch]$OpenBrowser
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Import the core module
$modulePath = Join-Path $PSScriptRoot "ContextMenuEngine.psm1"
Import-Module $modulePath -Force

# Get web directory
$webDir = Join-Path (Split-Path $PSScriptRoot -Parent) "web"

Write-Host "Starting Context Menu Manager API Server..." -ForegroundColor Cyan
Write-Host "Listening on: http://127.0.0.1:$Port" -ForegroundColor Green

# Create HTTP listener
$listener = [System.Net.HttpListener]::new()
$listener.Prefixes.Add("http://127.0.0.1:$Port/")

try {
    $listener.Start()
    Write-Host "Server started successfully!" -ForegroundColor Green

    if ($OpenBrowser) {
        Start-Process "http://127.0.0.1:$Port"
    }

    Write-Host "Press Ctrl+C to stop the server..." -ForegroundColor Yellow
    Write-Host ""

    while ($listener.IsListening) {
        # Get request context
        $context = $listener.GetContext()
        $request = $context.Request
        $response = $context.Response

        try {
            # Parse request
            $method = $request.HttpMethod
            $url = $request.Url.LocalPath
            $query = $request.QueryString

            Write-Host "[$method] $url" -ForegroundColor Cyan

            # Route handling
            $handled = $false

            # API Routes
            if ($url -eq "/api/menu/items" -and $method -eq "GET") {
                $items = Get-CmMenuItems
                Send-JsonResponse -Response $response -Data @{ success = $true; data = $items }
                $handled = $true
            }
            elseif ($url -eq "/api/menu/contexts" -and $method -eq "GET") {
                $locations = Get-CmRegistryLocations
                $contexts = @()
                foreach ($key in $locations.Keys) {
                    $contexts += $locations[$key]
                }
                Send-JsonResponse -Response $response -Data @{ success = $true; data = @{ contexts = $contexts } }
                $handled = $true
            }
            elseif ($url -eq "/api/menu/backups" -and $method -eq "GET") {
                $backups = Get-CmBackups
                Send-JsonResponse -Response $response -Data @{ success = $true; data = @{ backups = $backups } }
                $handled = $true
            }
            elseif ($url -eq "/api/menu/apply" -and $method -eq "POST") {
                $body = Read-RequestBody -Request $request
                $config = $body | ConvertFrom-Json | ConvertTo-CmHashtable
                $dryRun = $query["dryRun"] -eq "true"

                $result = Invoke-CmApply -Configuration $config -DryRun:$dryRun
                Send-JsonResponse -Response $response -Data @{ success = $true; data = $result }
                $handled = $true
            }
            elseif ($url -eq "/api/menu/rollback" -and $method -eq "POST") {
                $body = Read-RequestBody -Request $request
                $data = $body | ConvertFrom-Json
                $backupId = $data.backupId

                $result = Invoke-CmRollback -BackupId $backupId
                Send-JsonResponse -Response $response -Data @{ success = $true; data = $result }
                $handled = $true
            }
            elseif ($url -eq "/api/menu/item/add" -and $method -eq "POST") {
                $body = Read-RequestBody -Request $request
                $data = $body | ConvertFrom-Json

                $params = @{
                    Context = $data.context
                    DisplayName = $data.displayName
                    Command = $data.command
                }

                if ($data.icon) { $params.Icon = $data.icon }
                if ($data.position) { $params.Position = $data.position }
                if ($data.extended) { $params.Extended = $true }

                # Create backup first
                $backupContext = New-CmBackupContext
                $locations = Get-CmRegistryLocations
                foreach ($contextKey in $locations.Keys) {
                    $ctx = $locations[$contextKey]
                    Save-CmBackup -BackupPath $backupContext.BackupPath -RegistryPath $ctx.RegistryPath -FileName $contextKey.ToLower()
                }
                Save-CmBackupManifest -BackupPath $backupContext.BackupPath -BackupId $backupContext.BackupId -Timestamp $backupContext.Timestamp -Changes @(@{ action = "add"; context = $data.context })

                $result = New-CmMenuItem @params
                $result.backupId = $backupContext.BackupId

                Send-JsonResponse -Response $response -Data @{ success = $true; data = $result }
                $handled = $true
            }
            elseif ($url -eq "/api/menu/item/delete" -and $method -eq "POST") {
                $body = Read-RequestBody -Request $request
                $data = $body | ConvertFrom-Json

                # Create backup first
                $backupContext = New-CmBackupContext
                $locations = Get-CmRegistryLocations
                foreach ($contextKey in $locations.Keys) {
                    $ctx = $locations[$contextKey]
                    Save-CmBackup -BackupPath $backupContext.BackupPath -RegistryPath $ctx.RegistryPath -FileName $contextKey.ToLower()
                }
                Save-CmBackupManifest -BackupPath $backupContext.BackupPath -BackupId $backupContext.BackupId -Timestamp $backupContext.Timestamp -Changes @(@{ action = "delete"; registryPath = $data.registryPath })

                $result = Remove-CmMenuItem -RegistryPath $data.registryPath
                $result.backupId = $backupContext.BackupId

                Send-JsonResponse -Response $response -Data @{ success = $true; data = $result }
                $handled = $true
            }
            elseif ($url -eq "/api/menu/reorder" -and $method -eq "POST") {
                $body = Read-RequestBody -Request $request
                $data = $body | ConvertFrom-Json

                # Create backup first
                $backupContext = New-CmBackupContext
                $locations = Get-CmRegistryLocations
                foreach ($contextKey in $locations.Keys) {
                    $ctx = $locations[$contextKey]
                    Save-CmBackup -BackupPath $backupContext.BackupPath -RegistryPath $ctx.RegistryPath -FileName $contextKey.ToLower()
                }
                Save-CmBackupManifest -BackupPath $backupContext.BackupPath -BackupId $backupContext.BackupId -Timestamp $backupContext.Timestamp -Changes @(@{ action = "reorder"; context = $data.context })

                $result = Set-CmMenuItemOrder -Context $data.context -OrderedItemIds $data.order
                $result.backupId = $backupContext.BackupId

                Send-JsonResponse -Response $response -Data @{ success = $true; data = $result }
                $handled = $true
            }
            # Static file serving
            elseif ($method -eq "GET") {
                $filePath = if ($url -eq "/") { Join-Path $webDir "index.html" } else { Join-Path $webDir $url.TrimStart('/') }

                if (Test-Path $filePath) {
                    Send-FileResponse -Response $response -FilePath $filePath
                    $handled = $true
                }
            }

            # 404 Not Found
            if (-not $handled) {
                Send-JsonResponse -Response $response -Data @{ success = $false; error = "Not found" } -StatusCode 404
            }

        } catch {
            Write-Host "Error: $_" -ForegroundColor Red
            Send-JsonResponse -Response $response -Data @{ success = $false; error = $_.Exception.Message } -StatusCode 500
        } finally {
            $response.Close()
        }
    }
} catch {
    Write-Host "Server error: $_" -ForegroundColor Red
} finally {
    if ($listener.IsListening) {
        $listener.Stop()
    }
    $listener.Close()
    Write-Host "Server stopped." -ForegroundColor Yellow
}

#region Helper Functions

function Read-RequestBody {
    param([System.Net.HttpListenerRequest]$Request)

    $reader = [System.IO.StreamReader]::new($Request.InputStream, $Request.ContentEncoding)
    $body = $reader.ReadToEnd()
    $reader.Close()
    return $body
}

function Send-JsonResponse {
    param(
        [System.Net.HttpListenerResponse]$Response,
        [hashtable]$Data,
        [int]$StatusCode = 200
    )

    $json = $Data | ConvertTo-Json -Depth 10 -Compress
    $buffer = [System.Text.Encoding]::UTF8.GetBytes($json)

    $Response.StatusCode = $StatusCode
    $Response.ContentType = "application/json; charset=utf-8"
    $Response.ContentLength64 = $buffer.Length
    $Response.OutputStream.Write($buffer, 0, $buffer.Length)
}

function Send-FileResponse {
    param(
        [System.Net.HttpListenerResponse]$Response,
        [string]$FilePath
    )

    $content = [System.IO.File]::ReadAllBytes($FilePath)
    $extension = [System.IO.Path]::GetExtension($FilePath)

    $contentType = switch ($extension) {
        ".html" { "text/html; charset=utf-8" }
        ".css" { "text/css; charset=utf-8" }
        ".js" { "application/javascript; charset=utf-8" }
        ".json" { "application/json; charset=utf-8" }
        ".png" { "image/png" }
        ".jpg" { "image/jpeg" }
        ".ico" { "image/x-icon" }
        default { "application/octet-stream" }
    }

    $Response.StatusCode = 200
    $Response.ContentType = $contentType
    $Response.ContentLength64 = $content.Length
    $Response.OutputStream.Write($content, 0, $content.Length)
}

function ConvertTo-CmHashtable {
    param([object]$InputObject)

    if ($null -eq $InputObject) { return $null }
    if ($InputObject -is [hashtable]) { return $InputObject }

    if ($InputObject -is [System.Collections.IEnumerable] -and $InputObject -isnot [string]) {
        $collection = @()
        foreach ($item in $InputObject) {
            $collection += ConvertTo-CmHashtable $item
        }
        return $collection
    }

    if ($InputObject -is [PSCustomObject]) {
        $hash = @{}
        foreach ($property in $InputObject.PSObject.Properties) {
            $hash[$property.Name] = ConvertTo-CmHashtable $property.Value
        }
        return $hash
    }

    return $InputObject
}

#endregion