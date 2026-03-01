Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$modulePath = Join-Path $PSScriptRoot "..\src\backend\ThemeEngine.psm1"
Import-Module (Resolve-Path $modulePath) -Force

Describe "ThemeEngine core behavior" {
    It "returns default theme with required ANSI colors" {
        $theme = Get-TbDefaultTheme
        $theme.colors.ansi.Count | Should Be 16
        $theme.font.family | Should Not BeNullOrEmpty
    }

    It "merges user overrides while preserving defaults" {
        $merged = Merge-TbTheme -Theme @{
            font = @{
                family = "Consolas"
                size = 14
            }
        }

        $merged.font.family | Should Be "Consolas"
        $merged.font.size | Should Be 14
        $merged.colors.background | Should Match "^#"
    }

    It "rejects invalid colors" {
        {
            Test-TbTheme -Theme (Merge-TbTheme -Theme @{
                colors = @{
                    background = "not-a-color"
                }
            })
        } | Should Throw
    }

    It "builds preview from selected style values" {
        $preview = Get-TbPreviewModel -Theme @{
            font = @{ family = "Consolas"; size = 16 }
            colors = @{ background = "#101010"; foreground = "#F0F0F0" }
        }

        $preview.appliedTheme.font.family | Should Be "Consolas"
        $preview.appliedTheme.font.size | Should Be 16
        $preview.previews.Count | Should Be 2
    }

    It "generates runnable script text with required switches" {
        $script = New-TbApplyScript -Theme @{ font = @{ size = 13 } }
        $script | Should Match 'param\('
        $script | Should Match '\[switch\]\$DryRun'
        $script | Should Match '\[switch\]\$Rollback'
        $script | Should Match 'Invoke-TbApplyTheme'
    }
}
