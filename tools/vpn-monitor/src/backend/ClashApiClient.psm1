Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

<#
.SYNOPSIS
    FLClash API客户端模块

.DESCRIPTION
    提供与FLClash REST API交互的功能，包括连接测试、代理管理、流量监控等
#>

<#
.SYNOPSIS
    测试Clash API连接

.DESCRIPTION
    测试与FLClash API的连接是否正常

.PARAMETER BaseUrl
    Clash API基础URL

.PARAMETER Secret
    API认证密钥（可选）

.PARAMETER Timeout
    超时时间（毫秒）

.OUTPUTS
    Boolean - 连接是否成功

.EXAMPLE
    Test-VpmClashConnection -BaseUrl "http://127.0.0.1:7890"
#>
function Test-VpmClashConnection {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [string]$BaseUrl,

        [Parameter()]
        [string]$Secret = "",

        [Parameter()]
        [int]$Timeout = 5000
    )

    try {
        $headers = Get-VpmAuthHeaders -Secret $Secret
        $uri = "$BaseUrl/"

        $response = Invoke-RestMethod -Uri $uri -Method Get -Headers $headers -TimeoutSec ($Timeout / 1000) -ErrorAction Stop

        return $true
    }
    catch {
        Write-Verbose "Connection test failed: $_"
        return $false
    }
}

<#
.SYNOPSIS
    获取Clash版本信息

.DESCRIPTION
    获取FLClash的版本信息

.PARAMETER BaseUrl
    Clash API基础URL

.PARAMETER Secret
    API认证密钥（可选）

.PARAMETER Timeout
    超时时间（毫秒）

.OUTPUTS
    Hashtable - 版本信息对象

.EXAMPLE
    $version = Get-VpmClashVersion -BaseUrl "http://127.0.0.1:7890"
#>
function Get-VpmClashVersion {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string]$BaseUrl,

        [Parameter()]
        [string]$Secret = "",

        [Parameter()]
        [int]$Timeout = 5000
    )

    try {
        $headers = Get-VpmAuthHeaders -Secret $Secret
        $uri = "$BaseUrl/version"

        $response = Invoke-RestMethod -Uri $uri -Method Get -Headers $headers -TimeoutSec ($Timeout / 1000) -ErrorAction Stop

        return @{
            version = $response.version
            premium = $response.premium
            meta = $response.meta
        }
    }
    catch {
        throw "Failed to get Clash version: $_"
    }
}

<#
.SYNOPSIS
    获取代理列表

.DESCRIPTION
    获取所有可用的代理节点和代理组信息

.PARAMETER BaseUrl
    Clash API基础URL

.PARAMETER Secret
    API认证密钥（可选）

.PARAMETER Timeout
    超时时间（毫秒）

.OUTPUTS
    Hashtable - 代理信息对象

.EXAMPLE
    $proxies = Get-VpmClashProxies -BaseUrl "http://127.0.0.1:7890"
#>
function Get-VpmClashProxies {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string]$BaseUrl,

        [Parameter()]
        [string]$Secret = "",

        [Parameter()]
        [int]$Timeout = 5000
    )

    try {
        $headers = Get-VpmAuthHeaders -Secret $Secret
        $uri = "$BaseUrl/proxies"

        $response = Invoke-RestMethod -Uri $uri -Method Get -Headers $headers -TimeoutSec ($Timeout / 1000) -ErrorAction Stop

        return $response.proxies
    }
    catch {
        throw "Failed to get proxies: $_"
    }
}

<#
.SYNOPSIS
    切换代理节点

.DESCRIPTION
    切换指定代理组的当前节点

.PARAMETER BaseUrl
    Clash API基础URL

.PARAMETER Group
    代理组名称

.PARAMETER Proxy
    目标代理节点名称

.PARAMETER Secret
    API认证密钥（可选）

.PARAMETER Timeout
    超时时间（毫秒）

.EXAMPLE
    Set-VpmClashProxy -BaseUrl "http://127.0.0.1:7890" -Group "PROXY" -Proxy "香港-HK01"
#>
function Set-VpmClashProxy {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$BaseUrl,

        [Parameter(Mandatory)]
        [string]$Group,

        [Parameter(Mandatory)]
        [string]$Proxy,

        [Parameter()]
        [string]$Secret = "",

        [Parameter()]
        [int]$Timeout = 5000
    )

    try {
        $headers = Get-VpmAuthHeaders -Secret $Secret
        $uri = "$BaseUrl/proxies/$Group"

        $body = @{ name = $Proxy } | ConvertTo-Json

        $response = Invoke-RestMethod -Uri $uri -Method Put -Headers $headers -Body $body -ContentType "application/json" -TimeoutSec ($Timeout / 1000) -ErrorAction Stop

        Write-Verbose "Proxy switched to $Proxy in group $Group"
    }
    catch {
        throw "Failed to switch proxy: $_"
    }
}

<#
.SYNOPSIS
    获取流量信息

.DESCRIPTION
    获取当前的上传/下载流量（轮询模式）

.PARAMETER BaseUrl
    Clash API基础URL

.PARAMETER Secret
    API认证密钥（可选）

.PARAMETER Timeout
    超时时间（毫秒）

.OUTPUTS
    Hashtable - 流量信息对象

.EXAMPLE
    $traffic = Get-VpmClashTraffic -BaseUrl "http://127.0.0.1:7890"
#>
function Get-VpmClashTraffic {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string]$BaseUrl,

        [Parameter()]
        [string]$Secret = "",

        [Parameter()]
        [int]$Timeout = 5000
    )

    try {
        $headers = Get-VpmAuthHeaders -Secret $Secret
        $uri = "$BaseUrl/traffic"

        $response = Invoke-RestMethod -Uri $uri -Method Get -Headers $headers -TimeoutSec ($Timeout / 1000) -ErrorAction Stop

        return @{
            up = [long]$response.up
            down = [long]$response.down
        }
    }
    catch {
        throw "Failed to get traffic: $_"
    }
}

<#
.SYNOPSIS
    调用Clash API并支持重试

.DESCRIPTION
    使用指数退避策略调用Clash API，自动重试失败的请求

.PARAMETER ScriptBlock
    要执行的API调用脚本块

.PARAMETER MaxRetries
    最大重试次数

.PARAMETER InitialDelay
    初始延迟（毫秒）

.OUTPUTS
    Object - API响应

.EXAMPLE
    $result = Invoke-VpmClashApiWithRetry -ScriptBlock {
        Get-VpmClashVersion -BaseUrl $baseUrl -Secret $secret
    }
#>
function Invoke-VpmClashApiWithRetry {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock,

        [Parameter()]
        [int]$MaxRetries = 3,

        [Parameter()]
        [int]$InitialDelay = 1000
    )

    $attempt = 0
    $delay = $InitialDelay

    while ($attempt -le $MaxRetries) {
        try {
            return & $ScriptBlock
        }
        catch {
            $attempt++

            if ($attempt -gt $MaxRetries) {
                throw "API call failed after $MaxRetries retries: $_"
            }

            Write-Verbose "API call failed (attempt $attempt/$MaxRetries), retrying in $($delay)ms..."
            Start-Sleep -Milliseconds $delay

            # 指数退避，最大30秒
            $delay = [Math]::Min($delay * 2, 30000)
        }
    }
}

<#
.SYNOPSIS
    获取认证头

.DESCRIPTION
    根据Secret生成认证头，如果Secret为空则返回空头

.PARAMETER Secret
    API认证密钥

.OUTPUTS
    Hashtable - HTTP头

.EXAMPLE
    $headers = Get-VpmAuthHeaders -Secret "my-secret"
#>
function Get-VpmAuthHeaders {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter()]
        [string]$Secret = ""
    )

    $headers = @{}

    if (-not [string]::IsNullOrEmpty($Secret)) {
        $headers["Authorization"] = "Bearer $Secret"
    }

    return $headers
}

# 导出函数
Export-ModuleMember -Function @(
    'Test-VpmClashConnection',
    'Get-VpmClashVersion',
    'Get-VpmClashProxies',
    'Set-VpmClashProxy',
    'Get-VpmClashTraffic',
    'Invoke-VpmClashApiWithRetry'
)
