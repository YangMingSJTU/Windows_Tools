BeforeAll {
    # 导入模块
    $modulePath = Join-Path $PSScriptRoot "..\src\backend\ConfigManager.psm1"
    Import-Module $modulePath -Force
}

AfterAll {
    Remove-Module ConfigManager -ErrorAction SilentlyContinue
}

Describe "ConfigManager" {
    Context "Get-VpmDefaultConfig" {
        It "Should return a hashtable" {
            $config = Get-VpmDefaultConfig
            $config | Should -BeOfType [hashtable]
        }

        It "Should contain all required top-level keys" {
            $config = Get-VpmDefaultConfig
            $config.Keys | Should -Contain 'clash'
            $config.Keys | Should -Contain 'ui'
            $config.Keys | Should -Contain 'monitor'
        }

        It "Should have valid clash configuration" {
            $config = Get-VpmDefaultConfig
            $config.clash.baseUrl | Should -Be "http://127.0.0.1:7890"
            $config.clash.secret | Should -Be ""
            $config.clash.timeout | Should -Be 5000
        }

        It "Should have valid ui configuration" {
            $config = Get-VpmDefaultConfig
            $config.ui.refreshInterval | Should -Be 1000
            $config.ui.position.anchor | Should -Be "bottom-right"
            $config.ui.size.width | Should -Be 250
            $config.ui.size.height | Should -Be 200
            $config.ui.alwaysOnTop | Should -Be $true
            $config.ui.opacity | Should -Be 90
        }

        It "Should have valid monitor configuration" {
            $config = Get-VpmDefaultConfig
            $config.monitor.autoStart | Should -Be $false
            $config.monitor.enableNotifications | Should -Be $false
            $config.monitor.trafficUnit | Should -Be "auto"
        }
    }

    Context "Test-VpmConfig" {
        It "Should validate default config as valid" {
            $config = Get-VpmDefaultConfig
            Test-VpmConfig -Config $config | Should -Be $true
        }

        It "Should reject config with missing top-level key" {
            $config = @{
                clash = @{ baseUrl = "http://127.0.0.1:7890"; secret = ""; timeout = 5000 }
                ui = @{ refreshInterval = 1000 }
                # missing 'monitor' key
            }
            Test-VpmConfig -Config $config | Should -Be $false
        }

        It "Should reject config with invalid baseUrl" {
            $config = Get-VpmDefaultConfig
            $config.clash.baseUrl = ""
            Test-VpmConfig -Config $config | Should -Be $false
        }

        It "Should reject config with invalid URL scheme" {
            $config = Get-VpmDefaultConfig
            $config.clash.baseUrl = "ftp://127.0.0.1:7890"
            Test-VpmConfig -Config $config | Should -Be $false
        }

        It "Should reject config with timeout out of range" {
            $config = Get-VpmDefaultConfig
            $config.clash.timeout = 500  # too low
            Test-VpmConfig -Config $config | Should -Be $false

            $config.clash.timeout = 70000  # too high
            Test-VpmConfig -Config $config | Should -Be $false
        }

        It "Should reject config with invalid refreshInterval" {
            $config = Get-VpmDefaultConfig
            $config.ui.refreshInterval = 50  # too low
            Test-VpmConfig -Config $config | Should -Be $false
        }

        It "Should reject config with invalid window size" {
            $config = Get-VpmDefaultConfig
            $config.ui.size.width = 100  # too small
            Test-VpmConfig -Config $config | Should -Be $false
        }

        It "Should reject config with invalid opacity" {
            $config = Get-VpmDefaultConfig
            $config.ui.opacity = 5  # too low
            Test-VpmConfig -Config $config | Should -Be $false

            $config.ui.opacity = 150  # too high
            Test-VpmConfig -Config $config | Should -Be $false
        }

        It "Should reject config with invalid anchor" {
            $config = Get-VpmDefaultConfig
            $config.ui.position.anchor = "invalid-anchor"
            Test-VpmConfig -Config $config | Should -Be $false
        }

        It "Should accept config with valid anchor values" {
            $validAnchors = @('top-left', 'top-right', 'bottom-left', 'bottom-right', 'center')
            foreach ($anchor in $validAnchors) {
                $config = Get-VpmDefaultConfig
                $config.ui.position.anchor = $anchor
                Test-VpmConfig -Config $config | Should -Be $true
            }
        }
    }

    Context "Get-VpmConfig and Save-VpmConfig" {
        BeforeEach {
            $script:testConfigPath = Join-Path $TestDrive "test-config.json"
        }

        It "Should return default config when file does not exist" {
            $config = Get-VpmConfig -ConfigPath $script:testConfigPath
            $config | Should -Not -BeNullOrEmpty
            $config.clash.baseUrl | Should -Be "http://127.0.0.1:7890"
        }

        It "Should save and load config correctly" {
            $config = Get-VpmDefaultConfig
            $config.clash.baseUrl = "http://127.0.0.1:9090"
            $config.ui.opacity = 80

            Save-VpmConfig -Config $config -ConfigPath $script:testConfigPath
            Test-Path $script:testConfigPath | Should -Be $true

            $loadedConfig = Get-VpmConfig -ConfigPath $script:testConfigPath
            $loadedConfig.clash.baseUrl | Should -Be "http://127.0.0.1:9090"
            $loadedConfig.ui.opacity | Should -Be 80
        }

        It "Should merge custom config with default config" {
            # 创建只包含部分配置的文件
            $partialConfig = @{
                clash = @{
                    baseUrl = "http://127.0.0.1:9090"
                }
            }
            $json = $partialConfig | ConvertTo-Json -Depth 10
            $json | Set-Content -Path $script:testConfigPath -Encoding UTF8

            $loadedConfig = Get-VpmConfig -ConfigPath $script:testConfigPath
            $loadedConfig.clash.baseUrl | Should -Be "http://127.0.0.1:9090"
            # 应该包含默认值
            $loadedConfig.ui.refreshInterval | Should -Be 1000
            $loadedConfig.monitor.autoStart | Should -Be $false
        }

        It "Should handle invalid JSON gracefully" {
            "invalid json content" | Set-Content -Path $script:testConfigPath -Encoding UTF8

            $config = Get-VpmConfig -ConfigPath $script:testConfigPath
            # 应该返回默认配置
            $config.clash.baseUrl | Should -Be "http://127.0.0.1:7890"
        }

        It "Should create config directory if it does not exist" {
            $nestedPath = Join-Path $TestDrive "nested\dir\config.json"
            $config = Get-VpmDefaultConfig

            Save-VpmConfig -Config $config -ConfigPath $nestedPath
            Test-Path $nestedPath | Should -Be $true
        }
    }
}
