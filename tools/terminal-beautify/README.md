# terminal-beautify

Design, preview, and apply Windows terminal styles with a local web UI.

## Features
- Local webpage for font/style/color selection.
- Real-time CMD + PowerShell preview.
- Generate `Apply-TerminalBeautify.ps1` from selected style.
- Apply to Windows Terminal + legacy console (CMD/PowerShell registry).
- Backup + rollback support.
- `-DryRun` support for safe preview of planned changes.

## Quick Start
```powershell
pwsh -File .\src\terminal-beautify.ps1 -OpenBrowser
```

Open `http://127.0.0.1:47821` if browser does not auto-open.

## CLI Commands
```powershell
# Start web + API
pwsh -File .\src\terminal-beautify.ps1 -Port 47821 -OpenBrowser

# Apply theme from JSON file
pwsh -File .\src\backend\Apply-Theme.ps1 -ThemeFile .\assets\templates\theme.template.json

# Dry run only
pwsh -File .\src\backend\Apply-Theme.ps1 -ThemeFile .\assets\templates\theme.template.json -DryRun

# Rollback (latest if no BackupId is provided)
pwsh -File .\src\backend\Rollback-Theme.ps1 -BackupId <backup-id>
```

## Tests
```powershell
# Unit tests only
pwsh -File .\scripts\Run-Tests.ps1

# Include integration API tests
pwsh -File .\scripts\Run-Tests.ps1 -IncludeIntegration
```
