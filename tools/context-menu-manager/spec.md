# Context Menu Manager Specification

## Overview

Windows Context Menu Manager is a web-based tool for managing Windows right-click context menus. As users install more software, context menus become cluttered with entries. This tool provides a visual interface to view, add, delete, and reorder context menu items while ensuring safe operations through automatic backups and rollback capabilities.

The tool follows the proven architecture pattern from terminal-beautify: PowerShell backend with HTTP API server + static web frontend, operating entirely on the local machine (127.0.0.1).

## Goals

- **View**: Display all context menu items across different contexts (all files, folders, folder backgrounds, desktop background)
- **Add**: Create new custom context menu items with configurable properties
- **Delete**: Remove custom menu items (with protection for system items)
- **Reorder**: Change the display order of menu items through drag-and-drop
- **Safety**: Automatic backup before changes with one-click rollback
- **User-Level**: Operate on HKCU registry (no admin rights required)
- **Web UI**: Browser-based interface for intuitive visual management

## Non-Goals (V1)

- ❌ Editing existing menu item properties (name, command, icon)
- ❌ File type-specific menus (.txt, .jpg, etc.)
- ❌ Creating cascading submenus
- ❌ Icon picker/browser
- ❌ Command builder wizard
- ❌ Import/export configuration files
- ❌ Preset menu item templates library
- ❌ System-level (HKLM) modifications
- ❌ Shell extension management (COM-based menu items)

## User Scenarios

### Scenario 1: Declutter Context Menu
**User**: Developer with 15+ context menu items from various IDEs
**Goal**: Remove rarely-used items and reorder frequently-used ones to the top
**Flow**:
1. Launch tool, see all menu items grouped by context
2. Identify system items (marked read-only) vs custom items
3. Delete 5 unused items (e.g., old IDE entries)
4. Drag-and-drop to move "Open with VSCode" to top
5. Click "Dry Run" to preview changes
6. Click "Apply" to commit changes
7. Right-click a file to verify new order

### Scenario 2: Add Custom Menu Item
**User**: Power user wanting quick access to a script
**Goal**: Add "Run Cleanup Script" to folder background menu
**Flow**:
1. Switch to "Folder Background" tab
2. Fill form: Name="Run Cleanup Script", Command="pwsh -File C:\Scripts\cleanup.ps1 '%V'"
3. Set Position=5, Extended=false
4. Click "Add Item"
5. See new item appear in list
6. Apply changes and test

### Scenario 3: Recover from Mistake
**User**: Accidentally deleted important menu item
**Goal**: Restore previous state
**Flow**:
1. Click "Rollback" button
2. Select most recent backup from list
3. Confirm rollback
4. Verify menu restored to previous state

## Functional Requirements

### FR1: Menu Item Discovery
- **FR1.1**: Scan registry locations for all context menu items
  - `HKCU:\Software\Classes\*\shell` (all files)
  - `HKCU:\Software\Classes\Directory\shell` (folders)
  - `HKCU:\Software\Classes\Directory\Background\shell` (folder backgrounds)
  - `HKCU:\Software\Classes\DesktopBackground\Shell` (desktop background)
- **FR1.2**: Extract properties: display name, command, icon, position, extended flag
- **FR1.3**: Detect system-protected items (HKLM presence or TrustedInstaller ownership)
- **FR1.4**: Return structured data with unique IDs for each item

### FR2: Menu Item Addition
- **FR2.1**: Accept: display name (required), command (required), icon (optional), position (optional), extended flag (optional)
- **FR2.2**: Validate command path exists or is valid executable
- **FR2.3**: Generate registry key name from display name (sanitize special chars)
- **FR2.4**: Create registry structure: key + (Default) value + command subkey
- **FR2.5**: Set optional properties: Icon, Position, Extended

### FR3: Menu Item Deletion
- **FR3.1**: Accept item ID or registry path
- **FR3.2**: Verify item is not system-protected
- **FR3.3**: Delete registry key and all subkeys
- **FR3.4**: Return error if item is protected

### FR4: Menu Item Reordering
- **FR4.1**: Accept ordered list of item IDs
- **FR4.2**: Assign Position values with spacing (10, 20, 30, ...)
- **FR4.3**: Update Position registry value for each item
- **FR4.4**: Handle items without existing Position value

### FR5: Backup System
- **FR5.1**: Create timestamped backup directory before any modification
- **FR5.2**: Export each context's registry branch using reg.exe
- **FR5.3**: Save manifest.json with backup metadata (ID, timestamp, change list)
- **FR5.4**: Store backups in %LOCALAPPDATA%\context-menu-manager\backups\
- **FR5.5**: List all available backups with metadata

### FR6: Rollback System
- **FR6.1**: Accept backup ID
- **FR6.2**: Validate backup exists and manifest is readable
- **FR6.3**: Import all .reg files using reg.exe
- **FR6.4**: Verify restoration success
- **FR6.5**: Return detailed status

### FR7: Dry Run Mode
- **FR7.1**: Accept same parameters as apply operation
- **FR7.2**: Perform all validation steps
- **FR7.3**: Return preview of changes without writing to registry
- **FR7.4**: Show what would be added/deleted/modified

### FR8: Web UI
- **FR8.1**: Tab navigation for 4 contexts
- **FR8.2**: List view with drag handles for reordering
- **FR8.3**: Visual distinction for system items (read-only)
- **FR8.4**: Add item form with validation
- **FR8.5**: Delete button with confirmation dialog
- **FR8.6**: Change preview area
- **FR8.7**: Action buttons: Dry Run, Apply, Rollback

## Non-Functional Requirements

### NFR1: Safety
- All modifications create automatic backup
- System-protected items cannot be deleted
- Dry run mode for risk-free preview
- Rollback available for all changes
- Strict mode + error handling in all PowerShell code

### NFR2: Security
- API server listens only on 127.0.0.1 (no external access)
- No authentication needed (local-only)
- Validate all user inputs
- Sanitize registry key names
- No arbitrary code execution

### NFR3: Performance
- Menu item scan completes in <2 seconds
- API responses in <500ms
- Backup creation in <1 second
- Rollback completes in <3 seconds

### NFR4: Usability
- Web UI loads in <1 second
- Drag-and-drop reordering is smooth
- Clear visual feedback for all actions
- Error messages are actionable
- System items clearly marked

### NFR5: Maintainability
- Follow PowerShell best practices (Verb-Noun naming)
- Comprehensive inline documentation
- Unit tests for core functions
- Integration tests for full workflows
- API contract tests

## Technical Approach

### Architecture

```
Backend (PowerShell):
- ContextMenuEngine.psm1: Core module (~800 lines)
  - Registry operations (read/write)
  - Validation logic
  - Backup/rollback system
- Start-Server.ps1: HTTP API server (~250 lines)
  - TcpListener on 127.0.0.1:47822
  - JSON request/response handling
  - Static file serving

Frontend (Web):
- index.html: UI structure (~120 lines)
- app.js: Application logic (~300 lines)
- styles.css: Styling (~150 lines)
```

### Registry Structure

Windows context menus are stored in HKCU:\Software\Classes (user-level):

```
HKCU:\Software\Classes\*\shell\<ItemName>
├── (Default) = "Display Name"
├── Icon = "C:\path\to\icon.ico"
├── Position = 10
├── Extended = ""  (if present, requires Shift key)
└── command\
    └── (Default) = "executable.exe \"%1\""
```

Context types:
- `*\shell`: All files (%1 = file path)
- `Directory\shell`: Folders (%1 = folder path)
- `Directory\Background\shell`: Folder backgrounds (%V = folder path)
- `DesktopBackground\Shell`: Desktop background

### Data Model

**MenuItem Object**:
```powershell
@{
    id = "guid"                      # Unique identifier
    context = "AllFiles"             # AllFiles|Folders|FolderBackground|Desktop
    registryPath = "HKCU:\..."       # Full registry path
    keyName = "VSCode"               # Registry key name
    displayName = "Open with VSCode" # Display text
    command = "code.exe '%1'"        # Executable command
    icon = "C:\...\icon.ico"         # Icon path (optional)
    position = 10                    # Sort order (optional)
    extended = $false                # Requires Shift key
    isSystemItem = $false            # Protected from deletion
}
```

**Backup Manifest**:
```json
{
  "backupId": "20260301-143022-a3f5b2",
  "timestamp": "2026-03-01T14:30:22Z",
  "changes": [
    {"action": "add", "context": "AllFiles", "item": "MyItem"},
    {"action": "delete", "context": "Folders", "item": "OldItem"},
    {"action": "reorder", "context": "Desktop", "count": 5}
  ]
}
```

### Core Module Functions

**Discovery**:
- `Get-CmRegistryLocations`: Return all context registry paths
- `Get-CmMenuItems`: Scan and return all menu items
- `Get-CmMenuItem`: Get single item details
- `Test-CmSystemProtected`: Check if item is system-protected

**Validation**:
- `Test-CmMenuItem`: Validate menu item structure
- `Test-CmCommandPath`: Verify command path validity

**Backup**:
- `New-CmBackupContext`: Create timestamped backup directory
- `Save-CmBackup`: Export registry using reg.exe
- `Save-CmBackupManifest`: Write manifest.json
- `Get-CmBackups`: List available backups
- `Invoke-CmRollback`: Restore from backup

**Modification**:
- `Set-CmMenuItemOrder`: Update Position values
- `New-CmMenuItem`: Add new menu item
- `Remove-CmMenuItem`: Delete menu item (with protection check)
- `Invoke-CmApply`: Main apply function (validate → backup → apply)

**Utilities**:
- `ConvertTo-CmHashtable`: PSCustomObject to hashtable
- `Merge-CmHashtable`: Deep merge hashtables
- `Get-CmPaths`: Return standard paths
- `Convert-CmRegistryPath`: HKCR to HKCU path conversion

## API Contract

Base URL: `http://127.0.0.1:47822`

All responses follow this format:
```json
{
  "success": true|false,
  "data": {...},
  "error": "error message if failed"
}
```

### GET /api/menu/items

Get all menu items grouped by context.

**Response**:
```json
{
  "success": true,
  "data": {
    "AllFiles": [
      {
        "id": "guid",
        "displayName": "Open with VSCode",
        "command": "code.exe '%1'",
        "icon": "C:\\...",
        "position": 10,
        "extended": false,
        "isSystemItem": false
      }
    ],
    "Folders": [...],
    "FolderBackground": [...],
    "Desktop": [...]
  }
}
```

### GET /api/menu/contexts

Get available context types.

**Response**:
```json
{
  "success": true,
  "data": {
    "contexts": [
      {"id": "AllFiles", "name": "All Files", "registryPath": "HKCU:\\..."},
      {"id": "Folders", "name": "Folders", "registryPath": "HKCU:\\..."},
      {"id": "FolderBackground", "name": "Folder Background", "registryPath": "HKCU:\\..."},
      {"id": "Desktop", "name": "Desktop Background", "registryPath": "HKCU:\\..."}
    ]
  }
}
```

### GET /api/menu/backups

List all available backups.

**Response**:
```json
{
  "success": true,
  "data": {
    "backups": [
      {
        "backupId": "20260301-143022-a3f5b2",
        "timestamp": "2026-03-01T14:30:22Z",
        "changes": [...]
      }
    ]
  }
}
```

### POST /api/menu/apply?dryRun=true|false

Apply menu changes.

**Request Body**:
```json
{
  "changes": [
    {
      "action": "add",
      "context": "AllFiles",
      "item": {
        "displayName": "My Tool",
        "command": "tool.exe '%1'",
        "icon": "C:\\tool.ico",
        "position": 15,
        "extended": false
      }
    },
    {
      "action": "delete",
      "context": "Folders",
      "itemId": "guid"
    },
    {
      "action": "reorder",
      "context": "Desktop",
      "order": ["guid1", "guid2", "guid3"]
    }
  ]
}
```

**Response**:
```json
{
  "success": true,
  "data": {
    "backupId": "20260301-143022-a3f5b2",
    "applied": 3,
    "preview": "..." // if dryRun=true
  }
}
```

### POST /api/menu/rollback

Rollback to a previous backup.

**Request Body**:
```json
{
  "backupId": "20260301-143022-a3f5b2"
}
```

**Response**:
```json
{
  "success": true,
  "data": {
    "restored": true,
    "backupId": "20260301-143022-a3f5b2"
  }
}
```

### POST /api/menu/item/add

Add a single menu item.

**Request Body**:
```json
{
  "context": "AllFiles",
  "displayName": "My Tool",
  "command": "tool.exe '%1'",
  "icon": "C:\\tool.ico",
  "position": 15,
  "extended": false
}
```

**Response**:
```json
{
  "success": true,
  "data": {
    "itemId": "guid",
    "backupId": "20260301-143022-a3f5b2"
  }
}
```

### POST /api/menu/item/delete

Delete a menu item.

**Request Body**:
```json
{
  "itemId": "guid"
}
```

**Response**:
```json
{
  "success": true,
  "data": {
    "deleted": true,
    "backupId": "20260301-143022-a3f5b2"
  }
}
```

### POST /api/menu/reorder

Reorder menu items in a context.

**Request Body**:
```json
{
  "context": "AllFiles",
  "order": ["guid1", "guid2", "guid3"]
}
```

**Response**:
```json
{
  "success": true,
  "data": {
    "reordered": 3,
    "backupId": "20260301-143022-a3f5b2"
  }
}
```

## Acceptance Criteria

### AC1: Menu Item Discovery
- [ ] Tool scans all 4 context types
- [ ] All menu items are displayed with correct properties
- [ ] System items are marked as read-only
- [ ] Custom items are editable/deletable

### AC2: Add Menu Item
- [ ] Form validates required fields (name, command)
- [ ] New item appears in correct context
- [ ] Item is functional in Windows context menu
- [ ] Backup is created before addition

### AC3: Delete Menu Item
- [ ] Custom items can be deleted
- [ ] System items cannot be deleted (error shown)
- [ ] Confirmation dialog prevents accidents
- [ ] Backup is created before deletion

### AC4: Reorder Menu Items
- [ ] Drag-and-drop works smoothly
- [ ] New order persists after apply
- [ ] Windows context menu reflects new order
- [ ] Backup is created before reordering

### AC5: Dry Run
- [ ] Shows preview of all changes
- [ ] Does not modify registry
- [ ] Can be run multiple times
- [ ] Preview is accurate

### AC6: Backup System
- [ ] Backup created before every modification
- [ ] Backup includes all 4 contexts
- [ ] Manifest.json contains change metadata
- [ ] Backups stored in %LOCALAPPDATA%

### AC7: Rollback
- [ ] Lists all available backups
- [ ] Restores registry to backup state
- [ ] Windows context menu reflects restored state
- [ ] Rollback can be performed multiple times

### AC8: Safety
- [ ] No changes without explicit user action
- [ ] System items protected from deletion
- [ ] All errors handled gracefully
- [ ] No data loss scenarios

### AC9: Testing
- [ ] Unit tests pass for core functions
- [ ] Integration tests pass for full workflows
- [ ] API contract tests pass
- [ ] Manual testing checklist completed

### AC10: Documentation
- [ ] README.md with quick start guide
- [ ] API endpoints documented
- [ ] Command examples provided
- [ ] Known limitations listed

## Risks and Open Questions

### Risks

1. **Registry Corruption**: Malformed registry writes could break context menus
   - Mitigation: Strict validation + automatic backups + dry run mode

2. **System Item Detection**: May not catch all system-protected items
   - Mitigation: Check both HKLM presence and ownership, err on side of caution

3. **Position Value Conflicts**: Multiple items with same Position value
   - Mitigation: Use spacing (10, 20, 30) and handle missing Position gracefully

4. **Command Placeholders**: Users may not understand %1, %V syntax
   - Mitigation: Document in UI with examples, validate command format

5. **Icon Resources**: Complex resource references (DLL,index) may fail
   - Mitigation: Validate format, provide examples, allow optional

### Open Questions

1. **Q**: Should we support environment variables in commands (e.g., %USERPROFILE%)?
   - **A**: Yes, expand during validation but store as-is

2. **Q**: How to handle items with no Position value?
   - **A**: Assign default Position during reorder, preserve original if not reordered

3. **Q**: Should we detect and warn about duplicate display names?
   - **A**: V1: No, allow duplicates. V2: Consider warning

4. **Q**: What to do with orphaned command subkeys?
   - **A**: V1: Ignore. V2: Offer cleanup tool

5. **Q**: Should we support multi-line commands or scripts?
   - **A**: V1: Single-line only. V2: Consider script file support

## Milestones

### M1: Core Module (Week 1)
- Implement ContextMenuEngine.psm1
- Unit tests for all functions
- Manual testing with test registry keys

### M2: API Server (Week 1)
- Implement Start-Server.ps1
- API contract tests
- Static file serving

### M3: Web UI (Week 2)
- HTML/CSS/JS implementation
- Drag-and-drop functionality
- Form validation

### M4: Integration & Testing (Week 2)
- End-to-end testing
- Manual testing checklist
- Bug fixes

### M5: Documentation & Release (Week 2)
- README.md
- Usage examples
- Release preparation

## References

- Windows Registry Context Menu: https://learn.microsoft.com/en-us/windows/win32/shell/context-menu-handlers
- PowerShell Registry Provider: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_registry
- terminal-beautify: Reference implementation in this repository
