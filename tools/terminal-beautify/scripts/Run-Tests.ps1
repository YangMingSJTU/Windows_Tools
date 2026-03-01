param(
    [switch]$IncludeIntegration
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$testsPath = Resolve-Path (Join-Path $PSScriptRoot "..\tests")
if ($IncludeIntegration) {
    Invoke-Pester -Path $testsPath
}
else {
    Invoke-Pester -Path $testsPath -ExcludeTag "Integration"
}
