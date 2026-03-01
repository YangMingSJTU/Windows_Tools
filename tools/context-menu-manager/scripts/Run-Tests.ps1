#Requires -Version 7.0
<#
.SYNOPSIS
    Test runner for Context Menu Manager.

.DESCRIPTION
    Runs Pester tests for the Context Menu Manager tool.

.PARAMETER IncludeIntegration
    Include integration tests (requires API server).

.EXAMPLE
    .\Run-Tests.ps1

.EXAMPLE
    .\Run-Tests.ps1 -IncludeIntegration
#>

param(
    [switch]$IncludeIntegration
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Check if Pester is installed
if (-not (Get-Module -ListAvailable -Name Pester)) {
    Write-Host "Pester is not installed. Installing..." -ForegroundColor Yellow
    Install-Module -Name Pester -Force -SkipPublisherCheck
}

# Import Pester
Import-Module Pester -MinimumVersion 5.0

$testPath = Join-Path $PSScriptRoot "..\tests"

if ($IncludeIntegration) {
    Write-Host "Running all tests (including integration)..." -ForegroundColor Cyan
    $config = New-PesterConfiguration
    $config.Run.Path = $testPath
    $config.Output.Verbosity = 'Detailed'
    Invoke-Pester -Configuration $config
} else {
    Write-Host "Running unit tests only..." -ForegroundColor Cyan
    $config = New-PesterConfiguration
    $config.Run.Path = $testPath
    $config.Filter.ExcludeTag = 'Integration'
    $config.Output.Verbosity = 'Detailed'
    Invoke-Pester -Configuration $config
}