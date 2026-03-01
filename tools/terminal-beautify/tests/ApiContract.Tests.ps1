Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Describe "API contract smoke tests" -Tag "Integration" {
    BeforeAll {
        $script:port = 47831
        $script:serverScript = (Resolve-Path (Join-Path $PSScriptRoot "..\src\backend\Start-Server.ps1")).Path
        $script:serverProcess = Start-Process `
            -FilePath "powershell.exe" `
            -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $script:serverScript, "-Port", $script:port) `
            -PassThru `
            -WindowStyle Hidden

        $ready = $false
        for ($i = 0; $i -lt 30; $i++) {
            try {
                $null = Invoke-RestMethod -Method Get -Uri "http://127.0.0.1:$($script:port)/api/config/defaults"
                $ready = $true
                break
            }
            catch {
                Start-Sleep -Milliseconds 300
            }
        }

        if (-not $ready) {
            throw "API server failed to start on port $($script:port)."
        }
    }

    AfterAll {
        if ($script:serverProcess -and -not $script:serverProcess.HasExited) {
            Stop-Process -Id $script:serverProcess.Id -Force -ErrorAction SilentlyContinue
        }
    }

    It "returns defaults from GET /api/config/defaults" {
        $payload = Invoke-RestMethod -Method Get -Uri "http://127.0.0.1:$($script:port)/api/config/defaults"
        $payload.success | Should Be $true
        $payload.theme.colors.ansi.Count | Should Be 16
    }

    It "returns preview model from POST /api/preview/render" {
        $payload = Invoke-RestMethod -Method Post -Uri "http://127.0.0.1:$($script:port)/api/preview/render" -ContentType "application/json" -Body '{"theme":{"font":{"size":14}}}'
        $payload.success | Should Be $true
        $payload.preview.previews.Count | Should Be 2
    }

    It "rejects invalid payload with 400 status" {
        {
            Invoke-RestMethod -Method Post -Uri "http://127.0.0.1:$($script:port)/api/preview/render" -ContentType "application/json" -Body '{"theme":{"colors":{"background":"invalid"}}}'
        } | Should Throw
    }
}
