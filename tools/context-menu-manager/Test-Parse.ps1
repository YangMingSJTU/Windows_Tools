# Test if module can be parsed
$modulePath = "D:\GitHub\Windows_Tools\tools\context-menu-manager\src\backend\ContextMenuEngine.psm1"

try {
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($modulePath, [ref]$null, [ref]$null)
    Write-Host "Module parsed successfully" -ForegroundColor Green
    Write-Host "Found $($ast.FindAll({$true}, $true).Count) AST elements" -ForegroundColor Cyan
} catch {
    Write-Host "Parse error: $_" -ForegroundColor Red
}
