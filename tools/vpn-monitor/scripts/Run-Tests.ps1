<#
.SYNOPSIS
    运行VPN Monitor测试套件

.DESCRIPTION
    使用Pester运行单元测试和可选的集成测试

.PARAMETER IncludeIntegration
    是否包含集成测试（需要FLClash运行）

.EXAMPLE
    .\Run-Tests.ps1
    仅运行单元测试

.EXAMPLE
    .\Run-Tests.ps1 -IncludeIntegration
    运行所有测试包括集成测试
#>

[CmdletBinding()]
param(
    [Parameter()]
    [switch]$IncludeIntegration
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# 确保Pester已安装
if (-not (Get-Module -ListAvailable -Name Pester)) {
    Write-Host "Pester not found. Installing..." -ForegroundColor Yellow
    Install-Module -Name Pester -Force -SkipPublisherCheck -Scope CurrentUser
}

# 导入Pester
Import-Module Pester -MinimumVersion 5.0

# 测试配置
$testPath = Join-Path $PSScriptRoot "..\tests"
$configuration = [PesterConfiguration]::Default
$configuration.Run.Path = $testPath
$configuration.Output.Verbosity = 'Detailed'
$configuration.CodeCoverage.Enabled = $true
$configuration.CodeCoverage.Path = Join-Path $PSScriptRoot "..\src\backend\*.psm1"

# 排除集成测试（如果未指定）
if (-not $IncludeIntegration) {
    $configuration.Filter.ExcludeTag = 'Integration'
    Write-Host "Running unit tests only (use -IncludeIntegration to include integration tests)" -ForegroundColor Cyan
}
else {
    Write-Host "Running all tests including integration tests" -ForegroundColor Cyan
}

# 运行测试
Write-Host "`nRunning tests..." -ForegroundColor Green
$result = Invoke-Pester -Configuration $configuration

# 显示结果摘要
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "Test Results Summary" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Passed: $($result.Passed.Count)" -ForegroundColor Green
Write-Host "Failed: $($result.Failed.Count)" -ForegroundColor $(if ($result.Failed.Count -gt 0) { 'Red' } else { 'Green' })
Write-Host "Skipped: $($result.Skipped.Count)" -ForegroundColor Yellow

if ($result.CodeCoverage) {
    $coverage = [math]::Round(($result.CodeCoverage.CoveragePercent), 2)
    Write-Host "Code Coverage: $coverage%" -ForegroundColor $(if ($coverage -ge 80) { 'Green' } elseif ($coverage -ge 60) { 'Yellow' } else { 'Red' })
}

Write-Host "========================================`n" -ForegroundColor Cyan

# 退出码
exit $result.Failed.Count
