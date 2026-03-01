Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

<#
.SYNOPSIS
    VPN监控核心引擎模块

.DESCRIPTION
    提供VPN状态管理、数据聚合、流量单位转换等核心业务逻辑
#>

# 模块级变量
$script:config = $null
$script:lastTraffic = @{ up = 0; down = 0; timestamp = [DateTime]::Now }
$script:totalTraffic = @{ up = 0; down = 0 }
$script:trafficCallbacks = @()

<#
.SYNOPSIS
    初始化VPN监控引擎

.DESCRIPTION
    加载配置并初始化引擎状态

.PARAMETER Config
    配置对象

.EXAMPLE
    Initialize-VpmEngine -Config $config
#>
function Initialize-VpmEngine {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Config
    )

    $script:config = $Config
    $script:lastTraffic = @{ up = 0; down = 0; timestamp = [DateTime]::Now }
    $script:totalTraffic = @{ up = 0; down = 0 }

    Write-Verbose "VPN Monitor Engine initialized"
}

<#
.SYNOPSIS
    获取VPN状态摘要

.DESCRIPTION
    聚合VPN连接状态、代理信息和流量数据

.OUTPUTS
    Hashtable - VPN状态对象

.EXAMPLE
    $status = Get-VpmStatus
#>
function Get-VpmStatus {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param()

    if ($null -eq $script:config) {
        throw "Engine not initialized. Call Initialize-VpmEngine first."
    }

    try {
        # 测试连接
        $isConnected = Test-VpmClashConnection -BaseUrl $script:config.clash.baseUrl -Secret $script:config.clash.secret -Timeout $script:config.clash.timeout

        if (-not $isConnected) {
            return @{
                isConnected = $false
                proxyMode = "Unknown"
                currentProxy = "未连接"
                upSpeed = "0 B/s"
                downSpeed = "0 B/s"
                totalUp = "0 B"
                totalDown = "0 B"
                lastUpdate = [DateTime]::Now
            }
        }

        # 获取代理信息
        $proxies = Get-VpmClashProxies -BaseUrl $script:config.clash.baseUrl -Secret $script:config.clash.secret -Timeout $script:config.clash.timeout

        # 查找主代理组（通常是GLOBAL或第一个selector类型的组）
        $mainProxy = $null
        $proxyMode = "Rule"

        foreach ($proxyName in $proxies.Keys) {
            $proxy = $proxies[$proxyName]
            if ($proxy.type -eq "Selector" -and $proxy.now) {
                $mainProxy = $proxy.now
                break
            }
        }

        if ($null -eq $mainProxy) {
            $mainProxy = "Direct"
        }

        # 获取流量信息
        $traffic = Get-VpmClashTraffic -BaseUrl $script:config.clash.baseUrl -Secret $script:config.clash.secret -Timeout $script:config.clash.timeout

        # 计算速度
        $now = [DateTime]::Now
        $timeDiff = ($now - $script:lastTraffic.timestamp).TotalSeconds

        if ($timeDiff -gt 0) {
            $upSpeed = ($traffic.up - $script:lastTraffic.up) / $timeDiff
            $downSpeed = ($traffic.down - $script:lastTraffic.down) / $timeDiff
        }
        else {
            $upSpeed = 0
            $downSpeed = 0
        }

        # 更新累计流量
        $script:totalTraffic.up += ($traffic.up - $script:lastTraffic.up)
        $script:totalTraffic.down += ($traffic.down - $script:lastTraffic.down)

        # 更新上次流量
        $script:lastTraffic = @{
            up = $traffic.up
            down = $traffic.down
            timestamp = $now
        }

        return @{
            isConnected = $true
            proxyMode = $proxyMode
            currentProxy = $mainProxy
            upSpeed = ConvertTo-VpmHumanReadableSize -Bytes $upSpeed -PerSecond
            downSpeed = ConvertTo-VpmHumanReadableSize -Bytes $downSpeed -PerSecond
            totalUp = ConvertTo-VpmHumanReadableSize -Bytes $script:totalTraffic.up
            totalDown = ConvertTo-VpmHumanReadableSize -Bytes $script:totalTraffic.down
            lastUpdate = $now
        }
    }
    catch {
        Write-Warning "Failed to get VPN status: $_"
        return @{
            isConnected = $false
            proxyMode = "Error"
            currentProxy = "错误"
            upSpeed = "0 B/s"
            downSpeed = "0 B/s"
            totalUp = ConvertTo-VpmHumanReadableSize -Bytes $script:totalTraffic.up
            totalDown = ConvertTo-VpmHumanReadableSize -Bytes $script:totalTraffic.down
            lastUpdate = [DateTime]::Now
        }
    }
}

<#
.SYNOPSIS
    获取可用代理列表

.DESCRIPTION
    获取所有可用的代理节点

.OUTPUTS
    Array - 代理节点名称数组

.EXAMPLE
    $proxies = Get-VpmProxies
#>
function Get-VpmProxies {
    [CmdletBinding()]
    [OutputType([array])]
    param()

    if ($null -eq $script:config) {
        throw "Engine not initialized. Call Initialize-VpmEngine first."
    }

    try {
        $proxies = Get-VpmClashProxies -BaseUrl $script:config.clash.baseUrl -Secret $script:config.clash.secret -Timeout $script:config.clash.timeout

        $proxyList = @()

        foreach ($proxyName in $proxies.Keys) {
            $proxy = $proxies[$proxyName]
            if ($proxy.type -eq "Selector" -and $proxy.all) {
                $proxyList = $proxy.all
                break
            }
        }

        return $proxyList
    }
    catch {
        throw "Failed to get proxy list: $_"
    }
}

<#
.SYNOPSIS
    切换代理节点

.DESCRIPTION
    切换到指定的代理节点

.PARAMETER ProxyName
    目标代理节点名称

.EXAMPLE
    Set-VpmProxy -ProxyName "香港-HK01"
#>
function Set-VpmProxy {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ProxyName
    )

    if ($null -eq $script:config) {
        throw "Engine not initialized. Call Initialize-VpmEngine first."
    }

    try {
        # 查找主代理组
        $proxies = Get-VpmClashProxies -BaseUrl $script:config.clash.baseUrl -Secret $script:config.clash.secret -Timeout $script:config.clash.timeout

        $mainGroup = $null

        foreach ($proxyGroupName in $proxies.Keys) {
            $proxy = $proxies[$proxyGroupName]
            if ($proxy.type -eq "Selector") {
                $mainGroup = $proxyGroupName
                break
            }
        }

        if ($null -eq $mainGroup) {
            throw "No selector proxy group found"
        }

        # 切换代理
        Set-VpmClashProxy -BaseUrl $script:config.clash.baseUrl -Group $mainGroup -Proxy $ProxyName -Secret $script:config.clash.secret -Timeout $script:config.clash.timeout

        Write-Verbose "Proxy switched to $ProxyName"
    }
    catch {
        throw "Failed to switch proxy: $_"
    }
}

<#
.SYNOPSIS
    转换字节数为人类可读格式

.DESCRIPTION
    自动选择合适的单位（B/KB/MB/GB）并格式化

.PARAMETER Bytes
    字节数

.PARAMETER PerSecond
    是否添加"/s"后缀

.OUTPUTS
    String - 格式化的字符串

.EXAMPLE
    ConvertTo-VpmHumanReadableSize -Bytes 1048576
    # 返回 "1.0 MB"

.EXAMPLE
    ConvertTo-VpmHumanReadableSize -Bytes 1024 -PerSecond
    # 返回 "1.0 KB/s"
#>
function ConvertTo-VpmHumanReadableSize {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [double]$Bytes,

        [Parameter()]
        [switch]$PerSecond
    )

    $suffix = if ($PerSecond) { "/s" } else { "" }

    if ($Bytes -lt 0) {
        $Bytes = 0
    }

    if ($Bytes -lt 1KB) {
        return "{0:N0} B$suffix" -f $Bytes
    }
    elseif ($Bytes -lt 1MB) {
        return "{0:N1} KB$suffix" -f ($Bytes / 1KB)
    }
    elseif ($Bytes -lt 1GB) {
        return "{0:N1} MB$suffix" -f ($Bytes / 1MB)
    }
    else {
        return "{0:N1} GB$suffix" -f ($Bytes / 1GB)
    }
}

<#
.SYNOPSIS
    注册流量更新回调

.DESCRIPTION
    注册一个回调函数，在流量更新时被调用

.PARAMETER Callback
    回调脚本块

.EXAMPLE
    Register-VpmTrafficUpdateCallback -Callback {
        param($status)
        Write-Host "Up: $($status.upSpeed), Down: $($status.downSpeed)"
    }
#>
function Register-VpmTrafficUpdateCallback {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [scriptblock]$Callback
    )

    $script:trafficCallbacks += $Callback
}

<#
.SYNOPSIS
    触发流量更新回调

.DESCRIPTION
    调用所有注册的流量更新回调

.PARAMETER Status
    VPN状态对象
#>
function Invoke-VpmTrafficUpdateCallbacks {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Status
    )

    foreach ($callback in $script:trafficCallbacks) {
        try {
            & $callback $Status
        }
        catch {
            Write-Warning "Traffic update callback failed: $_"
        }
    }
}

# 导出函数
Export-ModuleMember -Function @(
    'Initialize-VpmEngine',
    'Get-VpmStatus',
    'Get-VpmProxies',
    'Set-VpmProxy',
    'ConvertTo-VpmHumanReadableSize',
    'Register-VpmTrafficUpdateCallback',
    'Invoke-VpmTrafficUpdateCallbacks'
)