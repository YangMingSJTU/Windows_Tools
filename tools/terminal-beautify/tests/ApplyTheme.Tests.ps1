Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$modulePath = Join-Path $PSScriptRoot "..\src\backend\ThemeEngine.psm1"
Import-Module (Resolve-Path $modulePath) -Force

Describe "Apply and rollback behavior" {
    BeforeEach {
        $script:tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("tb-tests-" + [guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $script:tempRoot -Force | Out-Null
        $script:settingsPath = Join-Path $script:tempRoot "settings.json"
        $script:backupRoot = Join-Path $script:tempRoot "backups"

        @"
{
  "profiles": {
    "defaults": {
      "font": { "face": "Consolas", "size": 11 }
    },
    "list": []
  },
  "schemes": []
}
"@ | Set-Content -LiteralPath $script:settingsPath -Encoding UTF8
    }

    AfterEach {
        if (Test-Path -LiteralPath $script:tempRoot) {
            Remove-Item -LiteralPath $script:tempRoot -Force -Recurse
        }
    }

    It "applies theme and creates backup" {
        $result = Invoke-TbApplyTheme `
            -Theme @{ font = @{ family = "Cascadia Mono"; size = 13 } } `
            -WindowsTerminalSettingsPath $script:settingsPath `
            -BackupRoot $script:backupRoot `
            -SkipLegacyConsole

        $result.success | Should Be $true
        $result.backupId | Should Not BeNullOrEmpty

        $updated = Get-Content -Raw -LiteralPath $script:settingsPath | ConvertFrom-Json
        $updated.profiles.defaults.font.face | Should Be "Cascadia Mono"
        $updated.profiles.defaults.colorScheme | Should Be "TerminalBeautify"
    }

    It "is idempotent for TerminalBeautify scheme" {
        Invoke-TbApplyTheme `
            -Theme @{ font = @{ family = "Consolas"; size = 12 } } `
            -WindowsTerminalSettingsPath $script:settingsPath `
            -BackupRoot $script:backupRoot `
            -SkipLegacyConsole | Out-Null

        Invoke-TbApplyTheme `
            -Theme @{ font = @{ family = "Consolas"; size = 12 } } `
            -WindowsTerminalSettingsPath $script:settingsPath `
            -BackupRoot $script:backupRoot `
            -SkipLegacyConsole | Out-Null

        $updated = Get-Content -Raw -LiteralPath $script:settingsPath | ConvertFrom-Json
        @($updated.schemes | Where-Object { $_.name -eq "TerminalBeautify" }).Count | Should Be 1
    }

    It "rolls back to previous settings file state" {
        $before = Get-Content -Raw -LiteralPath $script:settingsPath
        $apply = Invoke-TbApplyTheme `
            -Theme @{ font = @{ family = "JetBrains Mono"; size = 15 } } `
            -WindowsTerminalSettingsPath $script:settingsPath `
            -BackupRoot $script:backupRoot `
            -SkipLegacyConsole

        Invoke-TbRollback -BackupId $apply.backupId -BackupRoot $script:backupRoot | Out-Null
        $after = Get-Content -Raw -LiteralPath $script:settingsPath
        $after | Should Be $before
    }

    It "returns legacy console target updates in dry-run mode" {
        $result = Invoke-TbApplyTheme `
            -Theme @{
                target = @{ shells = @("cmd", "powershell") }
                compat = @{ applyLegacyConsole = $true }
            } `
            -WindowsTerminalSettingsPath $script:settingsPath `
            -BackupRoot $script:backupRoot `
            -DryRun

        ($result.changes -join " | ") | Should Match "HKCU:\\Console\\%SystemRoot%_System32_cmd\.exe"
        ($result.changes -join " | ") | Should Match "HKCU:\\Console\\%SystemRoot%_System32_WindowsPowerShell_v1\.0_powershell\.exe"
    }
}
