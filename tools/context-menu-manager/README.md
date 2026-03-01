# Context Menu Manager

A web-based tool for managing Windows right-click context menus. View, add, delete, and reorder context menu items with automatic backup and rollback capabilities.

## Features

- **View** all context menu items across different contexts (files, folders, backgrounds)
- **Add** new custom menu items with configurable properties
- **Delete** custom menu items (system items are protected)
- **Reorder** menu items via drag-and-drop
- **Backup** automatic backup before every change
- **Rollback** restore previous configurations
- **Dry Run** preview changes without applying them
- **Web UI** intuitive browser-based interface

## Quick Start

### Launch Web UI

```powershell
cd tools/context-menu-manager
pwsh -File .\src\context-menu-manager.ps1 -OpenBrowser
```

The web interface will open at `http://127.0.0.1:47822`

### CLI Usage

**Apply configuration from file:**
```powershell
pwsh -File .\src\backend\Apply-ContextMenu.ps1 -ConfigFile config.json
```

**Dry run (preview only):**
```powershell
pwsh -File .\src\backend\Apply-ContextMenu.ps1 -ConfigFile config.json -DryRun
```

**List available backups:**
```powershell
pwsh -File .\src\backend\Rollback-ContextMenu.ps1 -List
```

**Rollback to a backup:**
```powershell
pwsh -File .\src\backend\Rollback-ContextMenu.ps1 -BackupId "20260301-143022-a3f5b2"
```

## Context Types

The tool manages four context menu types:

- **All Files**: Right-click on any file (use `%1` for file path)
- **Folders**: Right-click on folders (use `%1` for folder path)
- **Folder Background**: Right-click inside folder windows (use `%V` for folder path)
- **Desktop**: Right-click on desktop background (use `%V` for desktop path)

## Configuration File Format

```json
{
  "changes": [
    {
      "action": "add",
      "context": "AllFiles",
      "item": {
        "displayName": "Open with VSCode",
        "command": "code.exe \"%1\"",
        "icon": "C:\\Program Files\\VSCode\\Code.exe",
        "position": 10,
        "extended": false
      }
    },
    {
      "action": "delete",
      "context": "Folders",
      "registryPath": "HKCU:\\Software\\Classes\\Directory\\shell\\OldItem"
    },
    {
      "action": "reorder",
      "context": "Desktop",
      "order": ["item1", "item2", "item3"]
    }
  ]
}
```

## Command Placeholders

- `%1` - Full path to the selected file or folder
- `%V` - Full path to the current folder (for background menus)
- `%L` - Long file name
- `%*` - All selected items

Example commands:
```
notepad.exe "%1"
pwsh -File "C:\Scripts\process.ps1" "%1"
explorer.exe "%V"
```

## Safety Features

- **Automatic Backup**: Every modification creates a timestamped backup
- **System Protection**: System menu items cannot be deleted
- **Dry Run Mode**: Preview changes before applying
- **Rollback**: Restore any previous backup
- **Local Only**: API server listens only on 127.0.0.1

## Backup Location

Backups are stored in:
```
%LOCALAPPDATA%\context-menu-manager\backups\
```

Each backup includes:
- `manifest.json` - Metadata about the backup
- `*.reg` - Registry exports for each context

## Testing

Run unit tests:
```powershell
pwsh -File .\scripts\Run-Tests.ps1
```

Run all tests including integration:
```powershell
pwsh -File .\scripts\Run-Tests.ps1 -IncludeIntegration
```

## Limitations

V1 does not support:
- Editing existing menu item properties
- File type-specific menus (.txt, .jpg, etc.)
- Creating cascading submenus
- System-level (HKLM) modifications
- Shell extension management

## Requirements

- PowerShell 7.0 or later
- Windows 10/11
- User-level registry access (no admin rights required)

## Architecture

- **Backend**: PowerShell module (`ContextMenuEngine.psm1`)
- **API Server**: HTTP listener on port 47822 (`Start-Server.ps1`)
- **Frontend**: Static HTML/CSS/JS served by API server
- **Registry**: Operates on `HKCU:\Software\Classes` (user-level)

## Troubleshooting

**Server won't start:**
- Check if port 47822 is already in use
- Try a different port: `.\context-menu-manager.ps1 -Port 8080`

**Changes not visible:**
- Restart Explorer: `Stop-Process -Name explorer -Force`
- Some changes may require logging out and back in

**System items can't be deleted:**
- This is by design for safety
- System items are marked with a "SYSTEM" badge

## See Also

- [spec.md](spec.md) - Full specification and requirements
- [CLAUDE.md](../../CLAUDE.md) - Repository conventions
