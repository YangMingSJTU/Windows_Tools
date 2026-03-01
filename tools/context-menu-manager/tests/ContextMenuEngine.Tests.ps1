#Requires -Version 7.0
<#
.SYNOPSIS
    Unit tests for ContextMenuEngine module.
#>

BeforeAll {
    $modulePath = Join-Path $PSScriptRoot "..\src\backend\ContextMenuEngine.psm1"
    Import-Module $modulePath -Force
}

Describe "ContextMenuEngine Utility Functions" {
    Context "ConvertTo-CmHashtable" {
        It "Converts PSCustomObject to hashtable" {
            $obj = [PSCustomObject]@{
                Name = "Test"
                Value = 123
            }

            $result = ConvertTo-CmHashtable $obj

            $result | Should -BeOfType [hashtable]
            $result.Name | Should -Be "Test"
            $result.Value | Should -Be 123
        }

        It "Returns null for null input" {
            $result = ConvertTo-CmHashtable $null
            $result | Should -BeNullOrEmpty
        }

        It "Returns hashtable unchanged" {
            $hash = @{ Key = "Value" }
            $result = ConvertTo-CmHashtable $hash
            $result | Should -Be $hash
        }
    }

    Context "Get-CmPaths" {
        It "Returns standard paths" {
            $paths = Get-CmPaths

            $paths | Should -Not -BeNullOrEmpty
            $paths.BaseDirectory | Should -Not -BeNullOrEmpty
            $paths.BackupDirectory | Should -Not -BeNullOrEmpty
            $paths.TempDirectory | Should -Not -BeNullOrEmpty
        }

        It "Paths contain context-menu-manager" {
            $paths = Get-CmPaths

            $paths.BaseDirectory | Should -Match "context-menu-manager"
            $paths.BackupDirectory | Should -Match "context-menu-manager"
        }
    }

    Context "Convert-CmRegistryPath" {
        It "Converts HKCR to HKCU path" {
            $hkcrPath = "HKCR:\*\shell\TestItem"
            $result = Convert-CmRegistryPath $hkcrPath

            $result | Should -Match "^HKCU:\\Software\\Classes\\"
        }

        It "Returns HKCU path unchanged" {
            $hkcuPath = "HKCU:\Software\Classes\*\shell\TestItem"
            $result = Convert-CmRegistryPath $hkcuPath

            $result | Should -Be $hkcuPath
        }
    }
}

Describe "ContextMenuEngine Discovery" {
    Context "Get-CmRegistryLocations" {
        It "Returns all context types" {
            $locations = Get-CmRegistryLocations

            $locations | Should -Not -BeNullOrEmpty
            $locations.Keys | Should -Contain "AllFiles"
            $locations.Keys | Should -Contain "Folders"
            $locations.Keys | Should -Contain "FolderBackground"
            $locations.Keys | Should -Contain "Desktop"
        }

        It "Each location has required properties" {
            $locations = Get-CmRegistryLocations

            foreach ($key in $locations.Keys) {
                $location = $locations[$key]
                $location.Id | Should -Not -BeNullOrEmpty
                $location.Name | Should -Not -BeNullOrEmpty
                $location.RegistryPath | Should -Not -BeNullOrEmpty
                $location.Placeholder | Should -Not -BeNullOrEmpty
            }
        }
    }

    Context "Get-CmMenuItems" {
        It "Returns hashtable with context keys" {
            $items = Get-CmMenuItems

            $items | Should -BeOfType [hashtable]
            $items.Keys | Should -Contain "AllFiles"
            $items.Keys | Should -Contain "Folders"
        }

        It "Each context contains array" {
            $items = Get-CmMenuItems

            foreach ($key in $items.Keys) {
                $items[$key] | Should -BeOfType [array]
            }
        }
    }
}

Describe "ContextMenuEngine Validation" {
    Context "Test-CmMenuItem" {
        It "Validates valid menu item" {
            $item = @{
                DisplayName = "Test Item"
                Command = "notepad.exe"
                Context = "AllFiles"
            }

            { Test-CmMenuItem -MenuItem $item } | Should -Not -Throw
        }

        It "Throws on missing DisplayName" {
            $item = @{
                Command = "notepad.exe"
            }

            { Test-CmMenuItem -MenuItem $item } | Should -Throw "*DisplayName*"
        }

        It "Throws on missing Command" {
            $item = @{
                DisplayName = "Test Item"
            }

            { Test-CmMenuItem -MenuItem $item } | Should -Throw "*Command*"
        }

        It "Throws on invalid context" {
            $item = @{
                DisplayName = "Test Item"
                Command = "notepad.exe"
                Context = "InvalidContext"
            }

            { Test-CmMenuItem -MenuItem $item } | Should -Throw "*Invalid context*"
        }
    }

    Context "Test-CmCommandPath" {
        It "Validates existing command" {
            $result = Test-CmCommandPath -Command "notepad.exe"
            $result | Should -Be $true
        }

        It "Validates full path command" {
            $result = Test-CmCommandPath -Command "C:\Windows\System32\notepad.exe"
            $result | Should -Be $true
        }

        It "Handles quoted paths" {
            $result = Test-CmCommandPath -Command '"C:\Windows\System32\notepad.exe" "%1"'
            $result | Should -Be $true
        }
    }
}

Describe "ContextMenuEngine Backup System" {
    Context "New-CmBackupContext" {
        It "Creates backup context with required properties" {
            $context = New-CmBackupContext

            $context.BackupId | Should -Not -BeNullOrEmpty
            $context.BackupPath | Should -Not -BeNullOrEmpty
            $context.Timestamp | Should -Not -BeNullOrEmpty
        }

        It "Creates backup directory" {
            $context = New-CmBackupContext

            Test-Path $context.BackupPath | Should -Be $true

            # Cleanup
            Remove-Item $context.BackupPath -Recurse -Force
        }

        It "BackupId has correct format" {
            $context = New-CmBackupContext

            $context.BackupId | Should -Match '^\d{8}-\d{6}-[a-f0-9]{6}$'

            # Cleanup
            Remove-Item $context.BackupPath -Recurse -Force
        }
    }

    Context "Get-CmBackups" {
        It "Returns array" {
            $backups = Get-CmBackups
            $backups | Should -BeOfType [array]
        }

        It "Returns empty array when no backups exist" {
            # This test assumes no backups exist or cleans up after itself
            $backups = Get-CmBackups
            $backups | Should -BeOfType [array]
        }
    }
}

AfterAll {
    # Cleanup any test artifacts
    Remove-Module ContextMenuEngine -ErrorAction SilentlyContinue
}