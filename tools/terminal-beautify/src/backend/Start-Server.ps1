param(
    [int]$Port = 47821,
    [switch]$OpenBrowser
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$modulePath = Join-Path $PSScriptRoot "ThemeEngine.psm1"
Import-Module $modulePath -Force

$webRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\web")).Path

function ConvertTo-TbResponse {
    param(
        [int]$StatusCode,
        [string]$ContentType,
        [string]$Body
    )

    return @{
        StatusCode = $StatusCode
        ContentType = $ContentType
        Body = $Body
    }
}

function ConvertTo-TbJsonResponse {
    param(
        [int]$StatusCode,
        $Payload
    )
    return ConvertTo-TbResponse -StatusCode $StatusCode -ContentType "application/json; charset=utf-8" -Body ($Payload | ConvertTo-Json -Depth 100)
}

function ConvertTo-TbTextResponse {
    param(
        [int]$StatusCode,
        [string]$Body,
        [string]$ContentType = "text/plain; charset=utf-8"
    )
    return ConvertTo-TbResponse -StatusCode $StatusCode -ContentType $ContentType -Body $Body
}

function Get-TbMimeType {
    param([string]$Extension)
    switch ($Extension.ToLowerInvariant()) {
        ".html" { "text/html; charset=utf-8" }
        ".css" { "text/css; charset=utf-8" }
        ".js" { "application/javascript; charset=utf-8" }
        ".json" { "application/json; charset=utf-8" }
        default { "application/octet-stream" }
    }
}

function Parse-TbBodyJson {
    param([string]$BodyText)
    if ([string]::IsNullOrWhiteSpace($BodyText)) {
        return $null
    }
    return $BodyText | ConvertFrom-Json
}

function Get-TbStaticResponse {
    param([string]$Path)

    $relative = $Path.TrimStart("/")
    if ([string]::IsNullOrWhiteSpace($relative)) {
        $relative = "index.html"
    }

    if ($relative -match "\.\.") {
        return ConvertTo-TbTextResponse -StatusCode 400 -Body "Invalid path"
    }

    $localPath = Join-Path $webRoot $relative
    if (-not (Test-Path -LiteralPath $localPath)) {
        return ConvertTo-TbTextResponse -StatusCode 404 -Body "Not Found"
    }

    $content = [System.IO.File]::ReadAllText($localPath, [System.Text.Encoding]::UTF8)
    $mime = Get-TbMimeType -Extension ([System.IO.Path]::GetExtension($localPath))
    return ConvertTo-TbTextResponse -StatusCode 200 -Body $content -ContentType $mime
}

function Invoke-TbRoute {
    param(
        [string]$Method,
        [string]$RawPathAndQuery,
        [string]$BodyText
    )

    try {
        if ($Method -eq "OPTIONS") {
            return ConvertTo-TbTextResponse -StatusCode 204 -Body ""
        }

        $uri = [Uri]("http://127.0.0.1:$Port$RawPathAndQuery")
        $path = $uri.AbsolutePath
        $query = $uri.Query

        if ($Method -eq "GET" -and $path -eq "/api/config/defaults") {
            return ConvertTo-TbJsonResponse -StatusCode 200 -Payload @{
                success = $true
                theme = Get-TbDefaultTheme
                options = Get-TbOptions
                paths = Get-TbPaths
            }
        }

        if ($Method -eq "GET" -and $path -eq "/api/theme/backups") {
            return ConvertTo-TbJsonResponse -StatusCode 200 -Payload @{
                success = $true
                backups = Get-TbBackups
            }
        }

        if ($Method -eq "POST" -and $path -eq "/api/preview/render") {
            $body = Parse-TbBodyJson -BodyText $BodyText
            $theme = if ($body -and $body.PSObject.Properties.Name -contains "theme") { $body.theme } else { $body }
            $preview = Get-TbPreviewModel -Theme $theme
            return ConvertTo-TbJsonResponse -StatusCode 200 -Payload @{
                success = $true
                preview = $preview
            }
        }

        if ($Method -eq "POST" -and $path -eq "/api/script/generate") {
            $body = Parse-TbBodyJson -BodyText $BodyText
            $theme = if ($body -and $body.PSObject.Properties.Name -contains "theme") { $body.theme } else { $body }
            $scriptText = New-TbApplyScript -Theme $theme
            return ConvertTo-TbJsonResponse -StatusCode 200 -Payload @{
                success = $true
                fileName = "Apply-TerminalBeautify.ps1"
                script = $scriptText
            }
        }

        if ($Method -eq "POST" -and $path -eq "/api/theme/apply") {
            $dryRun = $query -match "(?i)dryRun=true"
            $body = Parse-TbBodyJson -BodyText $BodyText
            $theme = if ($body -and $body.PSObject.Properties.Name -contains "theme") { $body.theme } else { $body }
            $result = Invoke-TbApplyTheme -Theme $theme -DryRun:$dryRun
            return ConvertTo-TbJsonResponse -StatusCode 200 -Payload @{
                success = $true
                result = $result
            }
        }

        if ($Method -eq "POST" -and $path -eq "/api/theme/rollback") {
            $body = Parse-TbBodyJson -BodyText $BodyText
            $backupId = if ($body -and $body.PSObject.Properties.Name -contains "backupId") { [string]$body.backupId } else { $null }
            $result = Invoke-TbRollback -BackupId $backupId
            return ConvertTo-TbJsonResponse -StatusCode 200 -Payload @{
                success = $true
                result = $result
            }
        }

        if ($Method -eq "GET" -and ($path -eq "/" -or $path -like "/*.html" -or $path -like "/*.js" -or $path -like "/*.css")) {
            return Get-TbStaticResponse -Path $path
        }

        return ConvertTo-TbTextResponse -StatusCode 404 -Body "Not Found"
    }
    catch {
        return ConvertTo-TbJsonResponse -StatusCode 400 -Payload @{
            success = $false
            error = $_.Exception.Message
        }
    }
}

function Get-TbStatusText {
    param([int]$StatusCode)
    switch ($StatusCode) {
        200 { "OK" }
        204 { "No Content" }
        400 { "Bad Request" }
        404 { "Not Found" }
        default { "OK" }
    }
}

$listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Parse("127.0.0.1"), $Port)
$listener.Start()
$baseUrl = "http://127.0.0.1:$Port/"
Write-Host "terminal-beautify server listening on $baseUrl"
if ($OpenBrowser) {
    Start-Process $baseUrl
}

try {
    while ($true) {
        $client = $listener.AcceptTcpClient()
        try {
            $stream = $client.GetStream()
            $reader = New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::UTF8, $false, 8192, $true)
            $requestLine = $reader.ReadLine()
            if ([string]::IsNullOrWhiteSpace($requestLine)) {
                continue
            }

            $parts = $requestLine.Split(" ")
            if ($parts.Count -lt 2) {
                continue
            }
            $method = $parts[0].ToUpperInvariant()
            $target = $parts[1]

            $headers = New-Object "System.Collections.Generic.Dictionary[string,string]" ([System.StringComparer]::OrdinalIgnoreCase)
            while ($true) {
                $line = $reader.ReadLine()
                if ($null -eq $line -or $line -eq "") {
                    break
                }
                $idx = $line.IndexOf(":")
                if ($idx -gt 0) {
                    $name = $line.Substring(0, $idx).Trim()
                    $value = $line.Substring($idx + 1).Trim()
                    $headers[$name] = $value
                }
            }

            $contentLength = 0
            if ($headers.ContainsKey("Content-Length")) {
                [void][int]::TryParse($headers["Content-Length"], [ref]$contentLength)
            }

            $bodyText = ""
            if ($contentLength -gt 0) {
                $charBuffer = New-Object char[] $contentLength
                $read = 0
                while ($read -lt $contentLength) {
                    $count = $reader.Read($charBuffer, $read, $contentLength - $read)
                    if ($count -le 0) {
                        break
                    }
                    $read += $count
                }
                if ($read -gt 0) {
                    $bodyText = -join $charBuffer[0..($read - 1)]
                }
            }

            $response = Invoke-TbRoute -Method $method -RawPathAndQuery $target -BodyText $bodyText
            $bodyBytes = [System.Text.Encoding]::UTF8.GetBytes($response.Body)
            $statusText = Get-TbStatusText -StatusCode $response.StatusCode

            $headerWriter = New-Object System.IO.StreamWriter($stream, [System.Text.Encoding]::ASCII, 1024, $true)
            $headerWriter.NewLine = "`r`n"
            $headerWriter.WriteLine("HTTP/1.1 $($response.StatusCode) $statusText")
            $headerWriter.WriteLine("Content-Type: $($response.ContentType)")
            $headerWriter.WriteLine("Content-Length: $($bodyBytes.Length)")
            $headerWriter.WriteLine("Connection: close")
            $headerWriter.WriteLine("")
            $headerWriter.Flush()

            $stream.Write($bodyBytes, 0, $bodyBytes.Length)
            $stream.Flush()
        }
        finally {
            $client.Close()
        }
    }
}
finally {
    $listener.Stop()
}
