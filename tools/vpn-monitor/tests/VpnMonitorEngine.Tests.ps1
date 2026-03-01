BeforeAll {
    # 导入依赖模块
    $clashApiPath = Join-Path $PSScriptRoot "..\src\backend\ClashApiClient.psm1"
    $enginePath = Join-Path $PSScriptRoot "..\src\backend\VpnMonitorEngine.psm1"

    Import-Module $clashApiPath -Force
    Import-Module $enginePath -Force
}

AfterAll {
    Remove-Module VpnMonitorEngine -ErrorAction SilentlyContinue
    Remove-Module ClashApiClient -ErrorAction SilentlyContinue
}

Describe "VpnMonitorEngine" {
    Context "ConvertTo-VpmHumanReadableSize" {
        It "Should format bytes correctly" {
            ConvertTo-VpmHumanReadableSize -Bytes 512 | Should -Be "512 B"
        }

        It "Should format kilobytes correctly" {
            ConvertTo-VpmHumanReadableSize -Bytes 1536 | Should -Be "1.5 KB"
        }

        It "Should format megabytes correctly" {
            ConvertTo-VpmHumanReadableSize -Bytes 1572864 | Should -Be "1.5 MB"
        }

        It "Should format gigabytes correctly" {
            ConvertTo-VpmHumanReadableSize -Bytes 1610612736 | Should -Be "1.5 GB"
        }

        It "Should add /s suffix when PerSecond is specified" {
            ConvertTo-VpmHumanReadableSize -Bytes 1024 -PerSecond | Should -Be "1.0 KB/s"
        }

        It "Should handle zero bytes" {
            ConvertTo-VpmHumanReadableSize -Bytes 0 | Should -Be "0 B"
        }

        It "Should handle negative bytes as zero" {
            ConvertTo-VpmHumanReadableSize -Bytes -100 | Should -Be "0 B"
        }
    }

    Context "Initialize-VpmEngine" {
        It "Should initialize engine with config" {
            $config = @{
                clash = @{
                    baseUrl = "http://127.0.0.1:7890"
                    secret = ""
                    timeout = 5000
                }
            }

            { Initialize-VpmEngine -Config $config } | Should -Not -Throw
        }
    }

    Context "Register-VpmTrafficUpdateCallback" {
        It "Should register callback without error" {
            $callback = {
                param($status)
                Write-Host "Callback executed"
            }

            { Register-VpmTrafficUpdateCallback -Callback $callback } | Should -Not -Throw
        }
    }

    Context "Invoke-VpmTrafficUpdateCallbacks" {
        It "Should invoke registered callbacks" {
            $script:callbackExecuted = $false

            Register-VpmTrafficUpdateCallback -Callback {
                param($status)
                $script:callbackExecuted = $true
            }

            $status = @{
                upSpeed = "100 KB/s"
                downSpeed = "200 KB/s"
            }

            Invoke-VpmTrafficUpdateCallbacks -Status $status
            $script:callbackExecuted | Should -Be $true
        }
    }
}
