BeforeAll {
    # 导入模块
    $modulePath = Join-Path $PSScriptRoot "..\src\backend\ClashApiClient.psm1"
    Import-Module $modulePath -Force
}

AfterAll {
    Remove-Module ClashApiClient -ErrorAction SilentlyContinue
}

Describe "ClashApiClient" {
    Context "Test-VpmClashConnection" {
        It "Should return false when connection fails" {
            $result = Test-VpmClashConnection -BaseUrl "http://127.0.0.1:9999" -Timeout 1000
            $result | Should -Be $false
        }
    }

    Context "Invoke-VpmClashApiWithRetry" {
        It "Should succeed on first attempt" {
            $result = Invoke-VpmClashApiWithRetry -ScriptBlock {
                return "success"
            }
            $result | Should -Be "success"
        }

        It "Should retry on failure and eventually succeed" {
            $script:attemptCount = 0

            $result = Invoke-VpmClashApiWithRetry -MaxRetries 3 -InitialDelay 100 -ScriptBlock {
                $script:attemptCount++
                if ($script:attemptCount -lt 2) {
                    throw "Simulated failure"
                }
                return "success"
            }

            $result | Should -Be "success"
            $script:attemptCount | Should -Be 2
        }

        It "Should throw after max retries" {
            { Invoke-VpmClashApiWithRetry -MaxRetries 2 -InitialDelay 100 -ScriptBlock {
                throw "Persistent failure"
            } } | Should -Throw "*after 2 retries*"
        }
    }
}

# 集成测试（需要FLClash运行）
Describe "ClashApiClient Integration Tests" -Tag "Integration" {
    BeforeAll {
        $script:baseUrl = "http://127.0.0.1:7890"
        $script:secret = ""  # 根据实际配置修改
    }

    Context "Test-VpmClashConnection" {
        It "Should connect to FLClash successfully" {
            $result = Test-VpmClashConnection -BaseUrl $script:baseUrl -Secret $script:secret
            $result | Should -Be $true
        }
    }

    Context "Get-VpmClashVersion" {
        It "Should get version information" {
            $version = Get-VpmClashVersion -BaseUrl $script:baseUrl -Secret $script:secret
            $version | Should -Not -BeNullOrEmpty
            $version.version | Should -Not -BeNullOrEmpty
        }
    }

    Context "Get-VpmClashProxies" {
        It "Should get proxy list" {
            $proxies = Get-VpmClashProxies -BaseUrl $script:baseUrl -Secret $script:secret
            $proxies | Should -Not -BeNullOrEmpty
        }
    }

    Context "Get-VpmClashTraffic" {
        It "Should get traffic information" {
            $traffic = Get-VpmClashTraffic -BaseUrl $script:baseUrl -Secret $script:secret
            $traffic | Should -Not -BeNullOrEmpty
            $traffic.up | Should -BeOfType [long]
            $traffic.down | Should -BeOfType [long]
        }
    }
}
