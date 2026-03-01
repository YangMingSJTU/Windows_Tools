Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

<#
.SYNOPSIS
    VPN Monitor配置管理模块

.DESCRIPTION
    提供配置文件的加载、保存、验证和默认值管理功能
#>

# 配置文件默认路径
$script:DefaultConfigPath = Join-Path $env:LOCALAPPDATA "vpn-monitor\config.json"

<#
.SYNOPSIS
    获取默认配置

.DESCRIPTION
    返回VPN Monitor的默认配置hashtable

.OUTPUTS
    Hashtable - 默认配置对象
#>
function Get-VpmDefaultConfig {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param()

    return @{
        clash = @{
            baseUrl = "http://127.0.0.1:7890"
            secret = ""
            timeout = 5000
        }
        ui = @{
            refreshInterval = 1000
            position = @{
                x = -1
                y = -1
                anchor = "bottom-right"
            }
            size = @{
                width = 250
                height = 200
            }
            alwaysOnTop = $true
            opacity = 90
            theme = "dark"
        }
        monitor = @{
            autoStart = $false
            enableNotifications = $false
            trafficUnit = "auto"
        }
    }
}

<#
.SYNOPSIS
    加载配置文件

.DESCRIPTION
    从指定路径或默认路径加载配置文件，如果文件不存在则返回默认配置

.PARAMETER ConfigPath
    配置文件路径，默认为 %LOCALAPPDATA%\vpn-monitor\config.json

.OUTPUTS
    Hashtable - 配置对象

.EXAMPLE
    $config = Get-VpmConfig
    加载默认路径的配置

.EXAMPLE
    $config = Get-VpmConfig -ConfigPath "C:\my-config.json"
    加载自定义路径的配置
#>
function Get-VpmConfig {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter()]
        [string]$ConfigPath = $script:DefaultConfigPath
    )

    try {
        if (Test-Path $ConfigPath) {
            Write-Verbose "Loading config from: $ConfigPath"
            $json = Get-Content $ConfigPath -Raw -Encoding UTF8
            $config = $json | ConvertFrom-Json -AsHashtable

            # 合并默认配置（处理缺失的键）
            $defaultConfig = Get-VpmDefaultConfig
            $mergedConfig = Merge-VpmConfig -Default $defaultConfig -Custom $config

            return $mergedConfig
        }
        else {
            Write-Verbose "Config file not found, using default config"
            return Get-VpmDefaultConfig
        }
    }
    catch {
        Write-Warning "Failed to load config from $ConfigPath : $_"
        Write-Warning "Using default config"
        return Get-VpmDefaultConfig
    }
}

<#
.SYNOPSIS
    保存配置文件

.DESCRIPTION
    将配置对象保存到指定路径或默认路径

.PARAMETER Config
    要保存的配置对象

.PARAMETER ConfigPath
    配置文件路径，默认为 %LOCALAPPDATA%\vpn-monitor\config.json

.EXAMPLE
    Save-VpmConfig -Config $config
    保存配置到默认路径

.EXAMPLE
    Save-VpmConfig -Config $config -ConfigPath "C:\my-config.json"
    保存配置到自定义路径
#>
function Save-VpmConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Config,

        [Parameter()]
        [string]$ConfigPath = $script:DefaultConfigPath
    )

    try {
        # 确保目录存在
        $configDir = Split-Path $ConfigPath -Parent
        if (-not (Test-Path $configDir)) {
            Write-Verbose "Creating config directory: $configDir"
            New-Item -Path $configDir -ItemType Directory -Force | Out-Null
        }

        # 转换为JSON并保存
        $json = $Config | ConvertTo-Json -Depth 10
        $json | Set-Content -Path $ConfigPath -Encoding UTF8 -Force

        Write-Verbose "Config saved to: $ConfigPath"
    }
    catch {
        throw "Failed to save config to $ConfigPath : $_"
    }
}

<#
.SYNOPSIS
    验证配置有效性

.DESCRIPTION
    检查配置对象是否包含所有必需的键和有效的值

.PARAMETER Config
    要验证的配置对象

.OUTPUTS
    Boolean - 配置是否有效

.EXAMPLE
    if (Test-VpmConfig -Config $config) {
        Write-Host "Config is valid"
    }
#>
function Test-VpmConfig {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Config
    )

    try {
        # 检查必需的顶级键
        $requiredKeys = @('clash', 'ui', 'monitor')
        foreach ($key in $requiredKeys) {
            if (-not $Config.ContainsKey($key)) {
                Write-Warning "Missing required key: $key"
                return $false
            }
        }

        # 验证clash配置
        if (-not $Config.clash.ContainsKey('baseUrl') -or
            [string]::IsNullOrWhiteSpace($Config.clash.baseUrl)) {
            Write-Warning "Invalid clash.baseUrl"
            return $false
        }

        # 验证baseUrl格式
        try {
            $uri = [Uri]$Config.clash.baseUrl
            if ($uri.Scheme -notin @('http', 'https')) {
                Write-Warning "Invalid URL scheme in clash.baseUrl (must be http or https)"
                return $false
            }
        }
        catch {
            Write-Warning "Invalid URL format in clash.baseUrl: $_"
            return $false
        }

        # 验证timeout
        if ($Config.clash.timeout -lt 1000 -or $Config.clash.timeout -gt 60000) {
            Write-Warning "Invalid clash.timeout (must be between 1000 and 60000)"
            return $false
        }

        # 验证ui配置
        if ($Config.ui.refreshInterval -lt 100 -or $Config.ui.refreshInterval -gt 10000) {
            Write-Warning "Invalid ui.refreshInterval (must be between 100 and 10000)"
            return $false
        }

        if ($Config.ui.size.width -lt 200 -or $Config.ui.size.height -lt 150) {
            Write-Warning "Invalid ui.size (minimum 200x150)"
            return $false
        }

        if ($Config.ui.opacity -lt 10 -or $Config.ui.opacity -gt 100) {
            Write-Warning "Invalid ui.opacity (must be between 10 and 100)"
            return $false
        }

        # 验证anchor值
        $validAnchors = @('top-left', 'top-right', 'bottom-left', 'bottom-right', 'center')
        if ($Config.ui.position.anchor -notin $validAnchors) {
            Write-Warning "Invalid ui.position.anchor (must be one of: $($validAnchors -join ', '))"
            return $false
        }

        return $true
    }
    catch {
        Write-Warning "Config validation error: $_"
        return $false
    }
}

<#
.SYNOPSIS
    合并配置对象

.DESCRIPTION
    将自定义配置合并到默认配置中，处理缺失的键

.PARAMETER Default
    默认配置对象

.PARAMETER Custom
    自定义配置对象

.OUTPUTS
    Hashtable - 合并后的配置对象
#>
function Merge-VpmConfig {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Default,

        [Parameter(Mandatory)]
        [hashtable]$Custom
    )

    $merged = @{}

    # 复制默认配置
    foreach ($key in $Default.Keys) {
        if ($Default[$key] -is [hashtable]) {
            $merged[$key] = @{}
            foreach ($subKey in $Default[$key].Keys) {
                if ($Default[$key][$subKey] -is [hashtable]) {
                    $merged[$key][$subKey] = @{}
                    foreach ($subSubKey in $Default[$key][$subKey].Keys) {
                        $merged[$key][$subKey][$subSubKey] = $Default[$key][$subKey][$subSubKey]
                    }
                }
                else {
                    $merged[$key][$subKey] = $Default[$key][$subKey]
                }
            }
        }
        else {
            $merged[$key] = $Default[$key]
        }
    }

    # 覆盖自定义配置
    foreach ($key in $Custom.Keys) {
        if ($Custom[$key] -is [hashtable] -and $merged.ContainsKey($key)) {
            foreach ($subKey in $Custom[$key].Keys) {
                if ($Custom[$key][$subKey] -is [hashtable] -and $merged[$key].ContainsKey($subKey)) {
                    foreach ($subSubKey in $Custom[$key][$subKey].Keys) {
                        $merged[$key][$subKey][$subSubKey] = $Custom[$key][$subKey][$subSubKey]
                    }
                }
                else {
                    $merged[$key][$subKey] = $Custom[$key][$subKey]
                }
            }
        }
        else {
            $merged[$key] = $Custom[$key]
        }
    }

    return $merged
}

# 导出函数
Export-ModuleMember -Function @(
    'Get-VpmDefaultConfig',
    'Get-VpmConfig',
    'Save-VpmConfig',
    'Test-VpmConfig'
)
