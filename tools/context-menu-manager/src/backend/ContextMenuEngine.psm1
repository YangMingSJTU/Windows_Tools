#Requires -Version 7.0
<#
.SYNOPSIS
    Core module for Windows Context Menu management.

.DESCRIPTION
    Provides functions to discover, validate, modify, backup, and rollback
    Windows context menu items stored in HKCU registry.

.NOTES
    Author: Windows Tools
    Version: 1.0.0
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

#region Utility Functions

<#
.SYNOPSIS
    Converts PSCustomObject to hashtable recursively.
#>
function ConvertTo-CmHashtable {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [object]$InputObject
    )

    process {
        if ($null -eq $InputObject) {
            return $null
        }

        if ($InputObject -is [hashtable]) {
            return $InputObject
        }

        if ($InputObject -is [System.Collections.IEnumerable] -and $InputObject -isnot [string]) {
            $collection = @()
            foreach ($item in $InputObject) {
                $collection += ConvertTo-CmHashtable $item
            }
            return $collection
        }

        if ($InputObject -is [PSCustomObject]) {
            $hash = @{}
            foreach ($property in $InputObject.PSObject.Properties) {
                $hash[$property.Name] = ConvertTo-CmHashtable $property.Value
            }
            return $hash
        }

        return $InputObject
    }
}

<#
.SYNOPSIS
    Deep merges two hashtables.
#>
function Merge-CmHashtable {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Target,

        [Parameter(Mandatory)]
        [hashtable]$Source
    )

    foreach ($key in $Source.Keys) {
        if ($Target.ContainsKey($key)) {
            if ($Target[$key] -is [hashtable] -and $Source[$key] -is [hashtable]) {
                Merge-CmHashtable -Target $Target[$key] -Source $Source[$key]
            } else {
                $Target[$key] = $Source[$key]
            }
        } else {
            $Target[$key] = $Source[$key]
        }
    }

    return $Target
}

<#
.SYNOPSIS
    Returns standard paths used by the module.
#>
function Get-CmPaths {
    [CmdletBinding()]
    param()

    $localAppData = [Environment]::GetFolderPath('LocalApplicationData')
    $baseDir = Join-Path $localAppData "context-menu-manager"

    return @{
        BaseDirectory = $baseDir
        BackupDirectory = Join-Path $baseDir "backups"
        TempDirectory = Join-Path $baseDir "temp"
    }
}

<#
.SYNOPSIS
    Converts HKCR registry path to HKCU equivalent.
#>
function Convert-CmRegistryPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if ($Path -match '^HKCR:\\(.+)$') {
        return "HKCU:\Software\Classes\$($Matches[1])"
    }

    return $Path
}

#endregion

#region Discovery and Enumeration

<#
.SYNOPSIS
    Returns registry locations for all context menu types.
#>
function Get-CmRegistryLocations {
    [CmdletBinding()]
    param()

    return @{
        AllFiles = @{
            Id = "AllFiles"
            Name = "All Files"
            RegistryPath = "HKCU:\Software\Classes\*\shell"
            Placeholder = "%1"
        }
        Folders = @{
            Id = "Folders"
            Name = "Folders"
            RegistryPath = "HKCU:\Software\Classes\Directory\shell"
            Placeholder = "%1"
        }
        FolderBackground = @{
            Id = "FolderBackground"
            Name = "Folder Background"
            RegistryPath = "HKCU:\Software\Classes\Directory\Background\shell"
            Placeholder = "%V"
        }
        Desktop = @{
            Id = "Desktop"
            Name = "Desktop Background"
            RegistryPath = "HKCU:\Software\Classes\DesktopBackground\Shell"
            Placeholder = "%V"
        }
    }
}

<#
.SYNOPSIS
    Tests if a menu item is system-protected.
#>
function Test-CmSystemProtected {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$RegistryPath
    )

    # Check if equivalent exists in HKLM
    $hklmPath = $RegistryPath -replace '^HKCU:\\Software\\Classes\\', 'HKLM:\Software\Classes\'
    if (Test-Path $hklmPath) {
        return $true
    }

    # Check if path exists in HKCU
    if (-not (Test-Path $RegistryPath)) {
        return $false
    }

    # Check ownership (TrustedInstaller indicates system item)
    try {
        $acl = Get-Acl -Path $RegistryPath
        $owner = $acl.Owner
        if ($owner -match 'TrustedInstaller' -or $owner -match 'SYSTEM') {
            return $true
        }
    } catch {
        # If we can't read ACL, assume it's protected
        return $true
    }

    return $false
}

<#
.SYNOPSIS
    Gets a single menu item's details.
#>
function Get-CmMenuItem {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$RegistryPath,

        [Parameter(Mandatory)]
        [string]$Context
    )

    if (-not (Test-Path $RegistryPath)) {
        return $null
    }

    $keyName = Split-Path $RegistryPath -Leaf
    $item = Get-ItemProperty -Path $RegistryPath -ErrorAction SilentlyContinue

    if (-not $item) {
        return $null
    }

    # Get display name
    $displayName = if ($item.PSObject.Properties['(default)']) { $item.'(default)' } else { $null }
    if ([string]::IsNullOrWhiteSpace($displayName)) {
        $displayName = $keyName
    }

    # Get command
    $commandPath = Join-Path $RegistryPath "command"
    $command = ""
    if (Test-Path $commandPath) {
        $commandItem = Get-ItemProperty -Path $commandPath -ErrorAction SilentlyContinue
        $command = $commandItem.'(default)'
    }

    # Get optional properties
    $icon = if ($item.PSObject.Properties['Icon']) { $item.Icon } else { $null }
    $position = if ($item.PSObject.Properties['Position']) { $item.Position } else { $null }
    $extended = $null -ne (Get-ItemProperty -Path $RegistryPath -Name "Extended" -ErrorAction SilentlyContinue)

    # Check if system protected
    $isSystemItem = Test-CmSystemProtected -RegistryPath $RegistryPath

    return @{
        Id = [guid]::NewGuid().ToString()
        Context = $Context
        RegistryPath = $RegistryPath
        KeyName = $keyName
        DisplayName = $displayName
        Command = $command
        Icon = $icon
        Position = $position
        Extended = $extended
        IsSystemItem = $isSystemItem
    }
}

<#
.SYNOPSIS
    Scans and returns all context menu items.
#>
function Get-CmMenuItems {
    [CmdletBinding()]
    param()

    $locations = Get-CmRegistryLocations
    $allItems = @{}

    foreach ($contextKey in $locations.Keys) {
        $context = $locations[$contextKey]
        $items = @()

        if (Test-Path $context.RegistryPath) {
            $childKeys = Get-ChildItem -Path $context.RegistryPath -ErrorAction SilentlyContinue

            foreach ($key in $childKeys) {
                $item = Get-CmMenuItem -RegistryPath $key.PSPath -Context $context.Id
                if ($item) {
                    $items += $item
                }
            }
        }

        # Sort by position if available, then by display name
        $items = $items | Sort-Object -Property @(
            @{Expression = {if ($_.Position) {$_.Position} else {999}}; Ascending = $true},
            @{Expression = {$_.DisplayName}; Ascending = $true}
        )

        $allItems[$context.Id] = $items
    }

    return $allItems
}

#endregion

#region Validation

<#
.SYNOPSIS
    Validates a menu item structure.
#>
function Test-CmMenuItem {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$MenuItem
    )

    # Required fields
    if ([string]::IsNullOrWhiteSpace($MenuItem.DisplayName)) {
        throw "DisplayName is required"
    }

    if ([string]::IsNullOrWhiteSpace($MenuItem.Command)) {
        throw "Command is required"
    }

    # Validate context
    $validContexts = @("AllFiles", "Folders", "FolderBackground", "Desktop")
    if ($MenuItem.ContainsKey('Context') -and $MenuItem.Context -notin $validContexts) {
        throw "Invalid context: $($MenuItem.Context). Must be one of: $($validContexts -join ', ')"
    }

    # Validate position if provided
    if ($MenuItem.ContainsKey('Position') -and $MenuItem.Position -and $MenuItem.Position -isnot [int]) {
        throw "Position must be an integer"
    }

    return $true
}

<#
.SYNOPSIS
    Validates command path exists or is valid executable.
#>
function Test-CmCommandPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Command
    )

    # Extract executable path (before first space or quote)
    $exePath = $Command
    if ($Command -match '^"([^"]+)"') {
        $exePath = $Matches[1]
    } elseif ($Command -match '^([^\s]+)') {
        $exePath = $Matches[1]
    }

    # Expand environment variables
    $exePath = [Environment]::ExpandEnvironmentVariables($exePath)

    # Check if it's a full path
    if (Test-Path $exePath) {
        return $true
    }

    # Check if it's in PATH
    $pathCommand = Get-Command $exePath -ErrorAction SilentlyContinue
    if ($pathCommand) {
        return $true
    }

    # Check if it's a resource reference (e.g., shell32.dll,5)
    if ($exePath -match '\.(dll|exe),\d+$') {
        $dllPath = $exePath -replace ',\d+$', ''
        $dllPath = [Environment]::ExpandEnvironmentVariables($dllPath)
        if (Test-Path $dllPath) {
            return $true
        }
    }

    Write-Warning "Command path may not be valid: $exePath"
    return $false
}

#endregion

#region Backup System

<#
.SYNOPSIS
    Creates a timestamped backup directory.
#>
function New-CmBackupContext {
    [CmdletBinding()]
    param()

    $paths = Get-CmPaths
    $backupDir = $paths.BackupDirectory

    # Ensure backup directory exists
    if (-not (Test-Path $backupDir)) {
        New-Item -Path $backupDir -ItemType Directory -Force | Out-Null
    }

    # Create timestamped subdirectory
    $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $guid = [guid]::NewGuid().ToString().Substring(0, 6)
    $backupId = "$timestamp-$guid"
    $backupPath = Join-Path $backupDir $backupId

    New-Item -Path $backupPath -ItemType Directory -Force | Out-Null

    return @{
        BackupId = $backupId
        BackupPath = $backupPath
        Timestamp = Get-Date -Format "o"
    }
}

<#
.SYNOPSIS
    Exports registry branch to .reg file.
#>
function Save-CmBackup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$BackupPath,

        [Parameter(Mandatory)]
        [string]$RegistryPath,

        [Parameter(Mandatory)]
        [string]$FileName
    )

    $regFile = Join-Path $BackupPath "$FileName.reg"

    # Convert PowerShell path to reg.exe format
    $regPath = $RegistryPath -replace '^HKCU:', 'HKEY_CURRENT_USER'

    # Export using reg.exe
    $result = & reg.exe export $regPath $regFile /y 2>&1

    if ($LASTEXITCODE -ne 0) {
        # If key doesn't exist, create empty marker file
        if ($result -match 'cannot find') {
            Set-Content -Path $regFile -Value "# Registry key does not exist: $regPath"
            return $true
        }
        throw "Failed to export registry: $result"
    }

    return $true
}

<#
.SYNOPSIS
    Saves backup manifest with metadata.
#>
function Save-CmBackupManifest {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$BackupPath,

        [Parameter(Mandatory)]
        [string]$BackupId,

        [Parameter(Mandatory)]
        [string]$Timestamp,

        [Parameter(Mandatory)]
        [array]$Changes
    )

    $manifest = @{
        backupId = $BackupId
        timestamp = $Timestamp
        changes = $Changes
    }

    $manifestPath = Join-Path $BackupPath "manifest.json"
    $manifest | ConvertTo-Json -Depth 10 | Set-Content -Path $manifestPath

    return $manifestPath
}

<#
.SYNOPSIS
    Lists all available backups.
#>
function Get-CmBackups {
    [CmdletBinding()]
    param()

    $paths = Get-CmPaths
    $backupDir = $paths.BackupDirectory

    if (-not (Test-Path $backupDir)) {
        return @()
    }

    $backups = @()
    $backupFolders = Get-ChildItem -Path $backupDir -Directory

    foreach ($folder in $backupFolders) {
        $manifestPath = Join-Path $folder.FullName "manifest.json"

        if (Test-Path $manifestPath) {
            $manifest = Get-Content $manifestPath | ConvertFrom-Json
            $backups += @{
                BackupId = $manifest.backupId
                Timestamp = $manifest.timestamp
                Changes = $manifest.changes
                Path = $folder.FullName
            }
        }
    }

    # Sort by timestamp descending (newest first)
    $backups = $backups | Sort-Object -Property Timestamp -Descending

    return $backups
}

<#
.SYNOPSIS
    Restores registry from backup.
#>
function Invoke-CmRollback {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$BackupId
    )

    $paths = Get-CmPaths
    $backupPath = Join-Path $paths.BackupDirectory $BackupId

    if (-not (Test-Path $backupPath)) {
        throw "Backup not found: $BackupId"
    }

    $manifestPath = Join-Path $backupPath "manifest.json"
    if (-not (Test-Path $manifestPath)) {
        throw "Backup manifest not found: $BackupId"
    }

    # Get all .reg files
    $regFiles = Get-ChildItem -Path $backupPath -Filter "*.reg"

    if ($regFiles.Count -eq 0) {
        throw "No registry files found in backup: $BackupId"
    }

    # Import each .reg file
    foreach ($regFile in $regFiles) {
        # Skip empty marker files
        $content = Get-Content $regFile -Raw
        if ($content -match '^# Registry key does not exist') {
            continue
        }

        $result = & reg.exe import $regFile.FullName 2>&1

        if ($LASTEXITCODE -ne 0) {
            throw "Failed to import registry file $($regFile.Name): $result"
        }
    }

    return @{
        Success = $true
        BackupId = $BackupId
        FilesRestored = $regFiles.Count
    }
}

#endregion

#region Modification Operations

<#
.SYNOPSIS
    Updates menu item order by setting Position values.
#>
function Set-CmMenuItemOrder {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Context,

        [Parameter(Mandatory)]
        [array]$OrderedItemIds
    )

    $locations = Get-CmRegistryLocations
    if (-not $locations.ContainsKey($Context)) {
        throw "Invalid context: $Context"
    }

    $contextPath = $locations[$Context].RegistryPath

    # Get current items
    $currentItems = Get-CmMenuItems
    $items = $currentItems[$Context]

    # Create lookup by ID (we'll need to match by registry path since IDs are generated)
    $position = 10
    $updated = 0

    foreach ($itemId in $OrderedItemIds) {
        # Find item by ID (match by registry path or key name)
        $item = $items | Where-Object { $_.Id -eq $itemId -or $_.KeyName -eq $itemId }

        if ($item) {
            $regPath = $item.RegistryPath

            if (Test-Path $regPath) {
                # Set Position value
                Set-ItemProperty -Path $regPath -Name "Position" -Value $position -Type DWord
                $position += 10
                $updated++
            }
        }
    }

    return @{
        Updated = $updated
        Context = $Context
    }
}

<#
.SYNOPSIS
    Creates a new context menu item.
#>
function New-CmMenuItem {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Context,

        [Parameter(Mandatory)]
        [string]$DisplayName,

        [Parameter(Mandatory)]
        [string]$Command,

        [string]$Icon,

        [int]$Position,

        [switch]$Extended
    )

    # Validate context
    $locations = Get-CmRegistryLocations
    if (-not $locations.ContainsKey($Context)) {
        throw "Invalid context: $Context"
    }

    $contextPath = $locations[$Context].RegistryPath

    # Ensure context path exists
    if (-not (Test-Path $contextPath)) {
        New-Item -Path $contextPath -Force | Out-Null
    }

    # Generate key name from display name (sanitize)
    $keyName = $DisplayName -replace '[\\/:*?"<>|]', '_'
    $itemPath = Join-Path $contextPath $keyName

    # Check if item already exists
    if (Test-Path $itemPath) {
        throw "Menu item already exists: $DisplayName"
    }

    # Create registry key
    New-Item -Path $itemPath -Force | Out-Null

    # Set display name
    Set-ItemProperty -Path $itemPath -Name "(default)" -Value $DisplayName

    # Create command subkey
    $commandPath = Join-Path $itemPath "command"
    New-Item -Path $commandPath -Force | Out-Null
    Set-ItemProperty -Path $commandPath -Name "(default)" -Value $Command

    # Set optional properties
    if ($Icon) {
        Set-ItemProperty -Path $itemPath -Name "Icon" -Value $Icon -Type String
    }

    if ($Position) {
        Set-ItemProperty -Path $itemPath -Name "Position" -Value $Position -Type DWord
    }

    if ($Extended) {
        Set-ItemProperty -Path $itemPath -Name "Extended" -Value "" -Type String
    }

    return @{
        Success = $true
        ItemPath = $itemPath
        KeyName = $keyName
    }
}

<#
.SYNOPSIS
    Removes a context menu item.
#>
function Remove-CmMenuItem {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$RegistryPath
    )

    if (-not (Test-Path $RegistryPath)) {
        throw "Menu item not found: $RegistryPath"
    }

    # Check if system protected
    if (Test-CmSystemProtected -RegistryPath $RegistryPath) {
        throw "Cannot delete system-protected menu item: $RegistryPath"
    }

    # Remove registry key and all subkeys
    Remove-Item -Path $RegistryPath -Recurse -Force

    return @{
        Success = $true
        RemovedPath = $RegistryPath
    }
}

<#
.SYNOPSIS
    Main apply function with validation and backup.
#>
function Invoke-CmApply {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Configuration,

        [switch]$DryRun
    )

    $changes = $Configuration.changes

    if (-not $changes -or $changes.Count -eq 0) {
        throw "No changes specified"
    }

    # Validate all changes first
    foreach ($change in $changes) {
        if (-not $change.action) {
            throw "Change missing 'action' field"
        }

        $validActions = @("add", "delete", "reorder")
        if ($change.action -notin $validActions) {
            throw "Invalid action: $($change.action). Must be one of: $($validActions -join ', ')"
        }

        if ($change.action -eq "add") {
            Test-CmMenuItem -MenuItem $change.item
        }
    }

    # Dry run: return preview without making changes
    if ($DryRun) {
        $preview = @()
        foreach ($change in $changes) {
            $preview += @{
                Action = $change.action
                Context = $change.context
                Details = $change
            }
        }

        return @{
            DryRun = $true
            Preview = $preview
            ChangeCount = $changes.Count
        }
    }

    # Create backup
    $backupContext = New-CmBackupContext
    $backupPath = $backupContext.BackupPath
    $backupId = $backupContext.BackupId

    # Backup all context registry branches
    $locations = Get-CmRegistryLocations
    foreach ($contextKey in $locations.Keys) {
        $context = $locations[$contextKey]
        $fileName = $contextKey.ToLower()

        try {
            Save-CmBackup -BackupPath $backupPath -RegistryPath $context.RegistryPath -FileName $fileName
        } catch {
            Write-Warning "Failed to backup ${contextKey}: $_"
        }
    }

    # Save manifest
    Save-CmBackupManifest -BackupPath $backupPath -BackupId $backupId -Timestamp $backupContext.Timestamp -Changes $changes

    # Apply changes
    $applied = 0
    $errors = @()

    foreach ($change in $changes) {
        try {
            switch ($change.action) {
                "add" {
                    $item = $change.item
                    New-CmMenuItem -Context $change.context `
                        -DisplayName $item.displayName `
                        -Command $item.command `
                        -Icon $item.icon `
                        -Position $item.position `
                        -Extended:$item.extended
                    $applied++
                }
                "delete" {
                    Remove-CmMenuItem -RegistryPath $change.registryPath
                    $applied++
                }
                "reorder" {
                    Set-CmMenuItemOrder -Context $change.context -OrderedItemIds $change.order
                    $applied++
                }
            }
        } catch {
            $errors += @{
                Change = $change
                Error = $_.Exception.Message
            }
        }
    }

    return @{
        Success = $errors.Count -eq 0
        BackupId = $backupId
        Applied = $applied
        Errors = $errors
    }
}

#endregion

#region Exports

Export-ModuleMember -Function @(
    'Get-CmMenuItems',
    'Get-CmMenuItem',
    'Get-CmRegistryLocations',
    'New-CmMenuItem',
    'Remove-CmMenuItem',
    'Set-CmMenuItemOrder',
    'Invoke-CmApply',
    'Get-CmBackups',
    'Invoke-CmRollback',
    'Test-CmMenuItem',
    'Test-CmCommandPath'
)

#endregion
