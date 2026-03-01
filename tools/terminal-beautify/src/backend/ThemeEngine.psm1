Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function ConvertTo-TbHashtable {
    param(
        [Parameter(Mandatory = $false)]
        $InputObject
    )

    if ($null -eq $InputObject) {
        return $null
    }

    if ($InputObject -is [System.Collections.IDictionary]) {
        $hash = @{}
        foreach ($key in $InputObject.Keys) {
            $hash[$key] = ConvertTo-TbHashtable -InputObject $InputObject[$key]
        }
        return $hash
    }

    if ($InputObject -is [pscustomobject]) {
        $hash = @{}
        foreach ($prop in $InputObject.PSObject.Properties) {
            $hash[$prop.Name] = ConvertTo-TbHashtable -InputObject $prop.Value
        }
        return $hash
    }

    if (($InputObject -is [System.Collections.IEnumerable]) -and -not ($InputObject -is [string])) {
        $items = @()
        foreach ($item in $InputObject) {
            $items += ,(ConvertTo-TbHashtable -InputObject $item)
        }
        return $items
    }

    return $InputObject
}

function Merge-TbHashtable {
    param(
        [Parameter(Mandatory = $true)]
        $Base,
        [Parameter(Mandatory = $false)]
        $Override
    )

    if (-not ($Base -is [System.Collections.IDictionary])) {
        throw "Merge-TbHashtable requires a dictionary base object."
    }

    $result = @{}
    foreach ($key in $Base.Keys) {
        $result[$key] = ConvertTo-TbHashtable -InputObject $Base[$key]
    }

    if ($null -eq $Override) {
        return $result
    }

    foreach ($key in $Override.Keys) {
        if (($result[$key] -is [System.Collections.IDictionary]) -and ($Override[$key] -is [System.Collections.IDictionary])) {
            $result[$key] = Merge-TbHashtable -Base $result[$key] -Override $Override[$key]
            continue
        }
        $result[$key] = ConvertTo-TbHashtable -InputObject $Override[$key]
    }

    return $result
}

function ConvertFrom-TbJsonC {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text
    )

    $noBlockComments = [regex]::Replace($Text, "/\*[\s\S]*?\*/", "")
    $lines = $noBlockComments -split "`n"
    $cleanLines = @()
    foreach ($line in $lines) {
        if ($line -match "^\s*//") {
            continue
        }
        $cleanLines += $line
    }

    $noLineComments = ($cleanLines -join "`n")
    $noTrailingCommas = [regex]::Replace($noLineComments, ",(\s*[}\]])", '$1')
    return $noTrailingCommas | ConvertFrom-Json
}

function Get-TbDefaultTheme {
    $palette = @(
        "#0C0C0C", "#C50F1F", "#13A10E", "#C19C00",
        "#0037DA", "#881798", "#3A96DD", "#CCCCCC",
        "#767676", "#E74856", "#16C60C", "#F9F1A5",
        "#3B78FF", "#B4009E", "#61D6D6", "#F2F2F2"
    )

    return [ordered]@{
        font = [ordered]@{
            family = "Cascadia Mono"
            size = 12
        }
        colors = [ordered]@{
            background = "#0C0C0C"
            foreground = "#F2F2F2"
            ansi = $palette
        }
        cursor = [ordered]@{
            shape = "bar"
            color = "#F2F2F2"
        }
        window = [ordered]@{
            opacity = 90
            padding = "8,8,8,8"
        }
        target = [ordered]@{
            shells = @("cmd", "powershell", "pwsh")
        }
        compat = [ordered]@{
            applyLegacyConsole = $true
        }
    }
}

function Get-TbThemePresets {
    return @(
        [ordered]@{
            id = "neo-dark"
            name = "Neo Dark"
            theme = [ordered]@{
                colors = [ordered]@{
                    background = "#0F172A"
                    foreground = "#E2E8F0"
                    ansi = @(
                        "#0F172A", "#EF4444", "#22C55E", "#EAB308",
                        "#3B82F6", "#A855F7", "#06B6D4", "#E5E7EB",
                        "#334155", "#F87171", "#4ADE80", "#FACC15",
                        "#60A5FA", "#C084FC", "#22D3EE", "#F8FAFC"
                    )
                }
                cursor = [ordered]@{
                    color = "#22D3EE"
                    shape = "bar"
                }
            }
        },
        [ordered]@{
            id = "solarized-dark"
            name = "Solarized Dark"
            theme = [ordered]@{
                colors = [ordered]@{
                    background = "#002B36"
                    foreground = "#93A1A1"
                    ansi = @(
                        "#073642", "#DC322F", "#859900", "#B58900",
                        "#268BD2", "#D33682", "#2AA198", "#EEE8D5",
                        "#002B36", "#CB4B16", "#586E75", "#657B83",
                        "#839496", "#6C71C4", "#93A1A1", "#FDF6E3"
                    )
                }
                cursor = [ordered]@{
                    color = "#2AA198"
                    shape = "bar"
                }
            }
        },
        [ordered]@{
            id = "paper-light"
            name = "Paper Light"
            theme = [ordered]@{
                colors = [ordered]@{
                    background = "#F8F5EF"
                    foreground = "#1F2937"
                    ansi = @(
                        "#1F2937", "#B91C1C", "#047857", "#B45309",
                        "#1D4ED8", "#7C3AED", "#0E7490", "#E5E7EB",
                        "#6B7280", "#DC2626", "#059669", "#D97706",
                        "#2563EB", "#8B5CF6", "#0891B2", "#111827"
                    )
                }
                cursor = [ordered]@{
                    color = "#1D4ED8"
                    shape = "underscore"
                }
            }
        }
    )
}

function Merge-TbTheme {
    param(
        [Parameter(Mandatory = $false)]
        $Theme
    )

    $defaultTheme = ConvertTo-TbHashtable -InputObject (Get-TbDefaultTheme)
    $candidate = ConvertTo-TbHashtable -InputObject $Theme
    if ($null -eq $candidate) {
        return $defaultTheme
    }

    return Merge-TbHashtable -Base $defaultTheme -Override $candidate
}

function Test-TbTheme {
    param(
        [Parameter(Mandatory = $true)]
        $Theme
    )

    $themeObj = ConvertTo-TbHashtable -InputObject $Theme
    $colorPattern = "^#[0-9A-Fa-f]{6}$"
    $allowedCursorShapes = @("bar", "underscore", "filledBox", "emptyBox", "vintage")
    $allowedShells = @("cmd", "powershell", "pwsh")

    if ($themeObj.font.size -lt 8 -or $themeObj.font.size -gt 40) {
        throw "Invalid font.size. Allowed range is 8..40."
    }

    if ([string]::IsNullOrWhiteSpace($themeObj.font.family)) {
        throw "Invalid font.family. Value cannot be empty."
    }

    if ($themeObj.colors.background -notmatch $colorPattern) {
        throw "Invalid colors.background. Use #RRGGBB."
    }

    if ($themeObj.colors.foreground -notmatch $colorPattern) {
        throw "Invalid colors.foreground. Use #RRGGBB."
    }

    if ($themeObj.cursor.color -notmatch $colorPattern) {
        throw "Invalid cursor.color. Use #RRGGBB."
    }

    if ($themeObj.colors.ansi.Count -ne 16) {
        throw "Invalid colors.ansi length. Exactly 16 ANSI colors are required."
    }

    foreach ($ansiColor in $themeObj.colors.ansi) {
        if ($ansiColor -notmatch $colorPattern) {
            throw "Invalid ANSI color '$ansiColor'. Use #RRGGBB."
        }
    }

    if ($allowedCursorShapes -notcontains $themeObj.cursor.shape) {
        throw "Invalid cursor.shape '$($themeObj.cursor.shape)'. Allowed values: $($allowedCursorShapes -join ", ")."
    }

    if ($themeObj.window.opacity -lt 30 -or $themeObj.window.opacity -gt 100) {
        throw "Invalid window.opacity. Allowed range is 30..100."
    }

    if ([string]::IsNullOrWhiteSpace($themeObj.window.padding)) {
        throw "Invalid window.padding. Value cannot be empty."
    }

    foreach ($shell in $themeObj.target.shells) {
        if ($allowedShells -notcontains $shell) {
            throw "Invalid target shell '$shell'. Allowed values: $($allowedShells -join ", ")."
        }
    }

    return $true
}

function Get-TbPreviewModel {
    param(
        [Parameter(Mandatory = $true)]
        $Theme
    )

    $themeObj = Merge-TbTheme -Theme $Theme
    Test-TbTheme -Theme $themeObj | Out-Null

    return [ordered]@{
        appliedTheme = $themeObj
        previews = @(
            [ordered]@{
                id = "cmd"
                title = "Command Prompt"
                prompt = "C:\Users\Demo>"
                lines = @(
                    "dir",
                    "02/28/2026  10:00 AM    <DIR>          Projects",
                    "02/28/2026  10:03 AM               128 notes.txt"
                )
            },
            [ordered]@{
                id = "powershell"
                title = "PowerShell"
                prompt = "PS C:\Users\Demo>"
                lines = @(
                    "Get-ChildItem",
                    "Mode   LastWriteTime         Length Name",
                    "d----- 2/28/2026 10:00 AM           scripts"
                )
            }
        )
    }
}

function Get-TbPaths {
    $windowsTerminalCandidates = @(
        (Join-Path $env:LOCALAPPDATA "Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"),
        (Join-Path $env:LOCALAPPDATA "Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json"),
        (Join-Path $env:LOCALAPPDATA "Microsoft\Windows Terminal\settings.json")
    )

    $settingsPath = $windowsTerminalCandidates[0]
    foreach ($candidate in $windowsTerminalCandidates) {
        if (Test-Path -LiteralPath $candidate) {
            $settingsPath = $candidate
            break
        }
    }

    return [ordered]@{
        windowsTerminalSettingsPath = $settingsPath
        backupRoot = (Join-Path $env:LOCALAPPDATA "terminal-beautify\backups")
    }
}

function Get-TbOptions {
    return [ordered]@{
        fonts = @("Cascadia Mono", "Cascadia Code", "Consolas", "JetBrains Mono", "Fira Code")
        cursorShapes = @("bar", "underscore", "filledBox", "emptyBox", "vintage")
        presets = Get-TbThemePresets
    }
}

function Get-TbColorTableKeyName {
    param(
        [Parameter(Mandatory = $true)]
        [int]$Index
    )
    return ("ColorTable{0:X2}" -f $Index)
}

function Convert-TbHexToColorRef {
    param(
        [Parameter(Mandatory = $true)]
        [string]$HexColor
    )

    $r = [Convert]::ToInt32($HexColor.Substring(1, 2), 16)
    $g = [Convert]::ToInt32($HexColor.Substring(3, 2), 16)
    $b = [Convert]::ToInt32($HexColor.Substring(5, 2), 16)
    return (($b -shl 16) -bor ($g -shl 8) -bor $r)
}

function Get-TbColorIndex {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Color,
        [Parameter(Mandatory = $true)]
        [array]$Palette,
        [Parameter(Mandatory = $true)]
        [int]$Default
    )

    for ($i = 0; $i -lt $Palette.Count; $i++) {
        if ($Palette[$i].ToUpperInvariant() -eq $Color.ToUpperInvariant()) {
            return $i
        }
    }
    return $Default
}

function Test-TbProfileMatch {
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Profile,
        [Parameter(Mandatory = $true)]
        [string[]]$Shells
    )

    $name = ""
    $source = ""
    $commandLine = ""

    if ($Profile.ContainsKey("name")) { $name = [string]$Profile.name }
    if ($Profile.ContainsKey("source")) { $source = [string]$Profile.source }
    if ($Profile.ContainsKey("commandline")) { $commandLine = [string]$Profile.commandline }

    if (($Shells -contains "cmd") -and (($name -match "Command Prompt") -or ($commandLine -match "(?i)cmd\.exe"))) {
        return $true
    }

    if (($Shells -contains "powershell") -and (($name -match "Windows PowerShell") -or ($commandLine -match "(?i)powershell\.exe"))) {
        return $true
    }

    if (($Shells -contains "pwsh") -and (($name -match "(?i)^PowerShell$") -or ($source -match "PowerShellCore") -or ($commandLine -match "(?i)pwsh(\.exe)?"))) {
        return $true
    }

    return $false
}

function Set-TbProfileThemeProperties {
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Profile,
        [Parameter(Mandatory = $true)]
        [hashtable]$Theme
    )

    $Profile["colorScheme"] = "TerminalBeautify"
    $Profile["cursorShape"] = $Theme.cursor.shape
    $Profile["padding"] = $Theme.window.padding
    $Profile["font"] = [ordered]@{
        face = $Theme.font.family
        size = [int]$Theme.font.size
    }

    $Profile["opacity"] = [int]$Theme.window.opacity
    $Profile["useAcrylic"] = ([int]$Theme.window.opacity -lt 100)
}

function Get-TbWindowsTerminalObject {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SettingsPath
    )

    if (-not (Test-Path -LiteralPath $SettingsPath)) {
        return [ordered]@{
            "$schema" = "https://aka.ms/terminal-profiles-schema"
            schemes = @()
            profiles = [ordered]@{
                defaults = [ordered]@{}
                list = @()
            }
        }
    }

    $raw = Get-Content -Raw -LiteralPath $SettingsPath
    if ([string]::IsNullOrWhiteSpace($raw)) {
        return [ordered]@{
            "$schema" = "https://aka.ms/terminal-profiles-schema"
            schemes = @()
            profiles = [ordered]@{
                defaults = [ordered]@{}
                list = @()
            }
        }
    }

    $parsed = ConvertFrom-TbJsonC -Text $raw
    $settings = ConvertTo-TbHashtable -InputObject $parsed

    if (-not $settings.ContainsKey("schemes")) {
        $settings["schemes"] = @()
    }

    if (-not $settings.ContainsKey("profiles") -or -not ($settings["profiles"] -is [hashtable])) {
        $settings["profiles"] = [ordered]@{}
    }

    if (-not $settings["profiles"].ContainsKey("defaults")) {
        $settings["profiles"]["defaults"] = [ordered]@{}
    }

    if (-not $settings["profiles"].ContainsKey("list")) {
        $settings["profiles"]["list"] = @()
    }

    return $settings
}

function Update-TbWindowsTerminalTheme {
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Settings,
        [Parameter(Mandatory = $true)]
        [hashtable]$Theme
    )

    $changes = @()
    $palette = @($Theme.colors.ansi)
    $scheme = [ordered]@{
        name = "TerminalBeautify"
        background = $Theme.colors.background
        foreground = $Theme.colors.foreground
        black = $palette[0]
        red = $palette[1]
        green = $palette[2]
        yellow = $palette[3]
        blue = $palette[4]
        purple = $palette[5]
        cyan = $palette[6]
        white = $palette[7]
        brightBlack = $palette[8]
        brightRed = $palette[9]
        brightGreen = $palette[10]
        brightYellow = $palette[11]
        brightBlue = $palette[12]
        brightPurple = $palette[13]
        brightCyan = $palette[14]
        brightWhite = $palette[15]
        cursorColor = $Theme.cursor.color
    }

    $schemes = @($Settings["schemes"])
    $existingSchemeIndex = -1
    for ($i = 0; $i -lt $schemes.Count; $i++) {
        $candidate = ConvertTo-TbHashtable -InputObject $schemes[$i]
        if ($candidate.ContainsKey("name") -and $candidate.name -eq "TerminalBeautify") {
            $existingSchemeIndex = $i
            break
        }
    }

    if ($existingSchemeIndex -eq -1) {
        $schemes += ,$scheme
        $changes += "Added TerminalBeautify color scheme."
    }
    else {
        $existingScheme = ConvertTo-TbHashtable -InputObject $schemes[$existingSchemeIndex]
        if ((ConvertTo-Json $existingScheme -Depth 10 -Compress) -ne (ConvertTo-Json $scheme -Depth 10 -Compress)) {
            $schemes[$existingSchemeIndex] = $scheme
            $changes += "Updated TerminalBeautify color scheme."
        }
    }
    $Settings["schemes"] = $schemes

    $defaults = ConvertTo-TbHashtable -InputObject $Settings["profiles"]["defaults"]
    Set-TbProfileThemeProperties -Profile $defaults -Theme $Theme
    $Settings["profiles"]["defaults"] = $defaults

    $profileList = @($Settings["profiles"]["list"])
    $matchedCount = 0
    $shells = @($Theme.target.shells)
    for ($i = 0; $i -lt $profileList.Count; $i++) {
        $profile = ConvertTo-TbHashtable -InputObject $profileList[$i]
        if (Test-TbProfileMatch -Profile $profile -Shells $shells) {
            Set-TbProfileThemeProperties -Profile $profile -Theme $Theme
            $profileList[$i] = $profile
            $matchedCount++
        }
    }
    $Settings["profiles"]["list"] = $profileList
    if ($matchedCount -gt 0) {
        $changes += "Updated $matchedCount matching profile(s)."
    }
    else {
        $changes += "No direct shell profile match found. Applied settings to profiles.defaults."
    }

    return [ordered]@{
        settings = $Settings
        changes = $changes
        matchedProfiles = $matchedCount
    }
}

function Get-TbLegacyConsoleTargets {
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Theme
    )

    $targets = @("HKCU:\Console")
    $shells = @($Theme.target.shells)

    if ($shells -contains "cmd") {
        $targets += "HKCU:\Console\%SystemRoot%_System32_cmd.exe"
    }
    if ($shells -contains "powershell") {
        $targets += "HKCU:\Console\%SystemRoot%_System32_WindowsPowerShell_v1.0_powershell.exe"
    }
    if ($shells -contains "pwsh") {
        $targets += "HKCU:\Console\C:_Program Files_PowerShell_7_pwsh.exe"
    }

    return $targets
}

function Update-TbLegacyConsoleTheme {
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Theme,
        [Parameter(Mandatory = $true)]
        [bool]$DryRun
    )

    $changes = @()
    $targets = Get-TbLegacyConsoleTargets -Theme $Theme
    $palette = @($Theme.colors.ansi)

    $foregroundIndex = Get-TbColorIndex -Color $Theme.colors.foreground -Palette $palette -Default 7
    $backgroundIndex = Get-TbColorIndex -Color $Theme.colors.background -Palette $palette -Default 0
    $screenColors = (($backgroundIndex -shl 4) -bor $foregroundIndex)
    $fontSizeDword = ([int]$Theme.font.size -shl 16)

    foreach ($target in $targets) {
        if (-not $DryRun) {
            New-Item -Path $target -Force | Out-Null
            Set-ItemProperty -Path $target -Name "FaceName" -Value $Theme.font.family -Type String
            Set-ItemProperty -Path $target -Name "FontFamily" -Value 54 -Type DWord
            Set-ItemProperty -Path $target -Name "FontSize" -Value $fontSizeDword -Type DWord
            Set-ItemProperty -Path $target -Name "ScreenColors" -Value $screenColors -Type DWord
            Set-ItemProperty -Path $target -Name "CursorSize" -Value 25 -Type DWord

            for ($i = 0; $i -lt 16; $i++) {
                $keyName = Get-TbColorTableKeyName -Index $i
                $colorRef = Convert-TbHexToColorRef -HexColor $palette[$i]
                Set-ItemProperty -Path $target -Name $keyName -Value $colorRef -Type DWord
            }
        }
        $changes += "Updated legacy console key: $target"
    }

    return $changes
}

function New-TbBackupContext {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BackupRoot
    )

    if (-not (Test-Path -LiteralPath $BackupRoot)) {
        New-Item -ItemType Directory -Path $BackupRoot -Force | Out-Null
    }

    $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $suffix = [guid]::NewGuid().ToString("N").Substring(0, 6)
    $backupId = "$timestamp-$suffix"
    $backupPath = Join-Path $BackupRoot $backupId
    New-Item -ItemType Directory -Path $backupPath -Force | Out-Null

    return [ordered]@{
        backupId = $backupId
        backupPath = $backupPath
    }
}

function Save-TbBackupManifest {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BackupPath,
        [Parameter(Mandatory = $true)]
        [hashtable]$Manifest
    )

    $manifestPath = Join-Path $BackupPath "manifest.json"
    $Manifest | ConvertTo-Json -Depth 100 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
}

function Invoke-TbApplyTheme {
    param(
        [Parameter(Mandatory = $false)]
        $Theme,
        [Parameter(Mandatory = $false)]
        [string]$WindowsTerminalSettingsPath,
        [Parameter(Mandatory = $false)]
        [string]$BackupRoot,
        [switch]$DryRun,
        [switch]$SkipLegacyConsole
    )

    $paths = Get-TbPaths
    if ([string]::IsNullOrWhiteSpace($WindowsTerminalSettingsPath)) {
        $WindowsTerminalSettingsPath = $paths.windowsTerminalSettingsPath
    }
    if ([string]::IsNullOrWhiteSpace($BackupRoot)) {
        $BackupRoot = $paths.backupRoot
    }

    $mergedTheme = Merge-TbTheme -Theme $Theme
    Test-TbTheme -Theme $mergedTheme | Out-Null

    $settingsExisted = Test-Path -LiteralPath $WindowsTerminalSettingsPath
    $settingsObj = Get-TbWindowsTerminalObject -SettingsPath $WindowsTerminalSettingsPath
    $updatedResult = Update-TbWindowsTerminalTheme -Settings $settingsObj -Theme $mergedTheme
    $updatedSettings = $updatedResult.settings

    $changes = @()
    $changes += $updatedResult.changes

    if (-not $SkipLegacyConsole -and $mergedTheme.compat.applyLegacyConsole) {
        $legacyChanges = Update-TbLegacyConsoleTheme -Theme $mergedTheme -DryRun $DryRun.IsPresent
        $changes += $legacyChanges
    }

    if ($DryRun) {
        return [ordered]@{
            success = $true
            dryRun = $true
            backupId = $null
            settingsPath = $WindowsTerminalSettingsPath
            changes = $changes
            theme = $mergedTheme
        }
    }

    $backupCtx = New-TbBackupContext -BackupRoot $BackupRoot
    $settingsBackupFile = Join-Path $backupCtx.backupPath "settings.json.bak"

    if ($settingsExisted) {
        Copy-Item -LiteralPath $WindowsTerminalSettingsPath -Destination $settingsBackupFile -Force
    }

    $registryBackupFile = $null
    if (-not $SkipLegacyConsole -and $mergedTheme.compat.applyLegacyConsole) {
        $registryBackupFile = Join-Path $backupCtx.backupPath "console.reg"
        & reg.exe export HKCU\Console $registryBackupFile /y | Out-Null
    }

    $settingsDir = Split-Path -Parent $WindowsTerminalSettingsPath
    if (-not (Test-Path -LiteralPath $settingsDir)) {
        New-Item -ItemType Directory -Path $settingsDir -Force | Out-Null
    }
    $updatedSettings | ConvertTo-Json -Depth 100 | Set-Content -LiteralPath $WindowsTerminalSettingsPath -Encoding UTF8

    $manifest = [ordered]@{
        backupId = $backupCtx.backupId
        createdAt = (Get-Date).ToString("o")
        windowsTerminal = [ordered]@{
            settingsPath = $WindowsTerminalSettingsPath
            existedBefore = $settingsExisted
            backupFile = $(if ($settingsExisted) { "settings.json.bak" } else { $null })
        }
        registry = [ordered]@{
            included = (-not $SkipLegacyConsole -and $mergedTheme.compat.applyLegacyConsole)
            backupFile = $(if ($registryBackupFile) { "console.reg" } else { $null })
        }
        theme = $mergedTheme
        changes = $changes
    }
    Save-TbBackupManifest -BackupPath $backupCtx.backupPath -Manifest $manifest

    return [ordered]@{
        success = $true
        dryRun = $false
        backupId = $backupCtx.backupId
        backupPath = $backupCtx.backupPath
        settingsPath = $WindowsTerminalSettingsPath
        changes = $changes
        theme = $mergedTheme
    }
}

function Get-TbBackups {
    param(
        [Parameter(Mandatory = $false)]
        [string]$BackupRoot
    )

    if ([string]::IsNullOrWhiteSpace($BackupRoot)) {
        $BackupRoot = (Get-TbPaths).backupRoot
    }

    if (-not (Test-Path -LiteralPath $BackupRoot)) {
        return @()
    }

    $items = Get-ChildItem -LiteralPath $BackupRoot -Directory | Sort-Object Name -Descending
    $results = @()
    foreach ($item in $items) {
        $manifestPath = Join-Path $item.FullName "manifest.json"
        if (-not (Test-Path -LiteralPath $manifestPath)) {
            continue
        }
        $manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json
        $results += ,([ordered]@{
            backupId = $manifest.backupId
            createdAt = $manifest.createdAt
            path = $item.FullName
        })
    }

    return $results
}

function Invoke-TbRollback {
    param(
        [Parameter(Mandatory = $false)]
        [string]$BackupId,
        [Parameter(Mandatory = $false)]
        [string]$BackupRoot
    )

    if ([string]::IsNullOrWhiteSpace($BackupRoot)) {
        $BackupRoot = (Get-TbPaths).backupRoot
    }

    if (-not (Test-Path -LiteralPath $BackupRoot)) {
        throw "Backup root not found: $BackupRoot"
    }

    if ([string]::IsNullOrWhiteSpace($BackupId)) {
        $latest = Get-ChildItem -LiteralPath $BackupRoot -Directory | Sort-Object Name -Descending | Select-Object -First 1
        if ($null -eq $latest) {
            throw "No backups available."
        }
        $backupId = $latest.Name
    }

    $backupPath = Join-Path $BackupRoot $BackupId
    if (-not (Test-Path -LiteralPath $backupPath)) {
        throw "Backup not found: $backupId"
    }

    $manifestPath = Join-Path $backupPath "manifest.json"
    if (-not (Test-Path -LiteralPath $manifestPath)) {
        throw "Backup manifest missing: $manifestPath"
    }

    $manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json
    $changes = @()

    $wtPath = [string]$manifest.windowsTerminal.settingsPath
    $wtBackupFile = [string]$manifest.windowsTerminal.backupFile
    if (-not [string]::IsNullOrWhiteSpace($wtBackupFile)) {
        $wtBackupPath = Join-Path $backupPath $wtBackupFile
        if (Test-Path -LiteralPath $wtBackupPath) {
            $wtDir = Split-Path -Parent $wtPath
            if (-not (Test-Path -LiteralPath $wtDir)) {
                New-Item -ItemType Directory -Path $wtDir -Force | Out-Null
            }
            Copy-Item -LiteralPath $wtBackupPath -Destination $wtPath -Force
            $changes += "Restored Windows Terminal settings file."
        }
    }

    $registryBackupFile = [string]$manifest.registry.backupFile
    if (-not [string]::IsNullOrWhiteSpace($registryBackupFile)) {
        $registryBackupPath = Join-Path $backupPath $registryBackupFile
        if (Test-Path -LiteralPath $registryBackupPath) {
            & reg.exe import $registryBackupPath | Out-Null
            $changes += "Restored legacy console registry settings."
        }
    }

    return [ordered]@{
        success = $true
        backupId = $backupId
        backupPath = $backupPath
        changes = $changes
    }
}

function New-TbApplyScript {
    param(
        [Parameter(Mandatory = $false)]
        $Theme
    )

    $mergedTheme = Merge-TbTheme -Theme $Theme
    Test-TbTheme -Theme $mergedTheme | Out-Null

    $themeJson = $mergedTheme | ConvertTo-Json -Depth 100
    $moduleSource = Get-Content -Raw -LiteralPath $PSCommandPath

    return @"
param(
    [switch]`$DryRun,
    [switch]`$Rollback,
    [string]`$BackupId
)

Set-StrictMode -Version Latest
`$ErrorActionPreference = "Stop"

`$embeddedModule = @'
$moduleSource
'@

`$embeddedTheme = @'
$themeJson
'@ | ConvertFrom-Json

`$tempModulePath = Join-Path `$env:TEMP ("terminal-beautify-themeengine-" + [guid]::NewGuid().ToString("N") + ".psm1")
`$embeddedModule | Set-Content -LiteralPath `$tempModulePath -Encoding UTF8

try {
    Import-Module `$tempModulePath -Force
    if (`$Rollback) {
        Invoke-TbRollback -BackupId `$BackupId | ConvertTo-Json -Depth 20
    }
    else {
        Invoke-TbApplyTheme -Theme `$embeddedTheme -DryRun:`$DryRun | ConvertTo-Json -Depth 20
    }
}
finally {
    Remove-Item -LiteralPath `$tempModulePath -Force -ErrorAction SilentlyContinue
}
"@
}

Export-ModuleMember -Function @(
    "Get-TbDefaultTheme",
    "Get-TbThemePresets",
    "Get-TbOptions",
    "Merge-TbTheme",
    "Test-TbTheme",
    "Get-TbPreviewModel",
    "Get-TbPaths",
    "Invoke-TbApplyTheme",
    "Invoke-TbRollback",
    "Get-TbBackups",
    "New-TbApplyScript"
)
