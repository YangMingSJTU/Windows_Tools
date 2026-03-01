# VPN Monitor - 技术规格文档

## Overview

VPN Monitor 是一个轻量级的Windows桌面悬浮窗工具，用于实时监控和控制FLClash VPN客户端。它提供始终可见的VPN状态显示、实时流量监控和快速操作界面，无需打开完整的VPN客户端窗口。

**核心价值：**
- 实时可见的VPN状态和流量信息
- 一键快速控制VPN连接和节点切换
- 轻量级资源占用（<50MB内存，<1% CPU）
- 紧凑的悬浮窗设计，不干扰正常工作

**技术架构：** PowerShell + WPF悬浮窗 + FLClash REST API

## Goals

1. **实时监控** - 显示VPN连接状态、当前节点、上传/下载速度
2. **流量可视化** - 实时显示网络流量，自动单位转换（B/KB/MB/GB）
3. **快速控制** - 在悬浮窗上直接开关VPN连接
4. **节点切换** - 快速切换代理节点，无需打开主客户端
5. **轻量级** - 最小化资源占用和系统影响
6. **易用性** - 开箱即用的默认配置，简单的启动方式

## Non-Goals

以下功能不在V1范围内：

1. **多VPN客户端支持** - V1仅支持FLClash，不支持其他Clash客户端或VPN协议
2. **流量统计历史** - 不记录历史流量数据或生成图表
3. **系统托盘集成** - V1不实现托盘图标和右键菜单
4. **设置界面** - 通过配置文件管理设置，不提供GUI设置界面
5. **开机自启动** - 用户需手动启动或通过任务计划程序配置
6. **多语言支持** - V1仅支持中文界面
7. **主题定制** - V1仅提供暗色主题

## User Scenarios

### Scenario 1: 启动监控工具

**用户：** 开发者/日常VPN用户
**前置条件：** FLClash已安装并运行，API端口为7890
**操作流程：**
1. 用户打开PowerShell或终端
2. 执行 `pwsh -File .\src\vpn-monitor.ps1`
3. 悬浮窗出现在屏幕右下角
4. 自动连接FLClash API并显示当前状态

**预期结果：**
- 悬浮窗正常显示，尺寸250x200像素
- 显示VPN连接状态（已连接/未连接）
- 显示当前代理节点名称
- 显示实时上传/下载速度

### Scenario 2: 查看实时流量

**用户：** 需要监控网络使用情况的用户
**前置条件：** 工具已启动，VPN已连接
**操作流程：**
1. 用户打开浏览器或应用程序
2. 开始网络活动（浏览网页、下载文件等）
3. 观察悬浮窗的流量显示

**预期结果：**
- 上传/下载速度实时更新（延迟<1秒）
- 流量单位自动调整（KB/MB/GB）
- 显示累计上传/下载流量

### Scenario 3: 切换代理节点

**用户：** 需要更换VPN节点的用户
**前置条件：** 工具已启动，VPN已连接
**操作流程：**
1. 用户点击悬浮窗上的"切换节点"按钮
2. 弹出代理节点选择对话框
3. 用户选择新的节点（如"日本-JP01"）
4. 点击确认

**预期结果：**
- 节点切换成功
- 悬浮窗显示新节点名称
- 流量统计重置或继续累计

### Scenario 4: 开关VPN连接

**用户：** 需要临时断开VPN的用户
**前置条件：** 工具已启动，VPN已连接
**操作流程：**
1. 用户点击"断开"按钮
2. VPN连接断开
3. 用户稍后点击"连接"按钮
4. VPN重新连接

**预期结果：**
- 断开后状态指示灯变红，显示"未连接"
- 流量显示停止更新
- 重新连接后恢复正常显示

## Functional Requirements

### FR1: VPN状态监控

**描述：** 实时显示FLClash VPN的连接状态
**优先级：** P0（必须）
**详细需求：**
- 通过FLClash API获取连接状态
- 显示连接状态：已连接（绿色）、未连接（红色）、连接中（黄色）
- 显示当前代理模式（Rule/Global/Direct）
- 显示当前使用的代理节点名称
- 状态更新频率：1秒

**验收标准：**
- [ ] 能正确识别VPN连接状态
- [ ] 状态指示灯颜色正确
- [ ] 节点名称显示准确

### FR2: 实时流量显示

**描述：** 显示实时上传/下载速度和累计流量
**优先级：** P0（必须）
**详细需求：**
- 通过WebSocket订阅流量数据（优先）或轮询API
- 显示实时上传速度（↑ XX KB/s）
- 显示实时下载速度（↓ XX MB/s）
- 显示累计上传/下载流量（总计: ↑ XX MB ↓ XX GB）
- 自动选择合适的流量单位（B/KB/MB/GB）
- 保留1位小数

**验收标准：**
- [ ] 流量数据实时更新（延迟<1秒）
- [ ] 单位自动转换正确
- [ ] 累计流量准确

### FR3: VPN连接控制

**描述：** 在悬浮窗上直接控制VPN连接开关
**优先级：** P0（必须）
**详细需求：**
- 提供"连接"/"断开"按钮
- 通过FLClash API切换代理组实现开关
- 操作响应时间<500ms
- 显示操作结果（成功/失败）

**验收标准：**
- [ ] 点击按钮能正确开关VPN
- [ ] 状态显示立即更新
- [ ] 错误情况有提示

### FR4: 代理节点切换

**描述：** 快速切换VPN代理节点
**优先级：** P0（必须）
**详细需求：**
- 提供"切换节点"按钮
- 点击后显示可用节点列表
- 支持选择并切换到新节点
- 显示切换结果

**验收标准：**
- [ ] 能获取并显示所有可用节点
- [ ] 切换操作成功
- [ ] 悬浮窗显示新节点名称

### FR5: 悬浮窗UI

**描述：** 提供紧凑、美观、易用的悬浮窗界面
**优先级：** P0（必须）
**详细需求：**
- 窗口尺寸：250x200像素
- 默认位置：屏幕右下角（距边缘20像素）
- 窗口特性：无边框、半透明、始终置顶、可拖拽
- 透明度：90%（可配置）
- 主题：暗色主题
- 布局：标题栏、状态区、流量区、操作按钮区

**验收标准：**
- [ ] 窗口尺寸和位置正确
- [ ] 窗口可拖拽移动
- [ ] 窗口始终置顶
- [ ] 界面美观清晰

### FR6: 配置管理

**描述：** 支持通过配置文件自定义工具行为
**优先级：** P1（重要）
**详细需求：**
- 配置文件位置：`%LOCALAPPDATA%\vpn-monitor\config.json`
- 支持配置：API地址、Secret、刷新间隔、窗口位置/尺寸、透明度
- 提供默认配置
- 配置验证和错误提示

**验收标准：**
- [ ] 能加载和保存配置
- [ ] 默认配置可用
- [ ] 配置验证正确

### FR7: 错误处理

**描述：** 优雅处理各种错误情况
**优先级：** P1（重要）
**详细需求：**
- API连接失败：显示"无法连接"状态，自动重试
- 认证失败：提示检查Secret配置
- 网络错误：实现指数退避重试
- 显示友好的错误消息

**验收标准：**
- [ ] 各种错误情况有适当提示
- [ ] 自动重连机制工作正常
- [ ] 不会因错误而崩溃

### FR8: 性能优化

**描述：** 确保工具轻量级运行
**优先级：** P1（重要）
**详细需求：**
- 内存占用<50MB
- CPU占用<1%（空闲时）
- UI更新节流（最多30fps）
- WebSocket优先，降级到轮询

**验收标准：**
- [ ] 资源占用符合要求
- [ ] UI流畅无卡顿
- [ ] 长时间运行稳定

## Non-Functional Requirements

### NFR1: 性能

- **启动时间：** <2秒
- **API响应时间：** <500ms
- **UI更新延迟：** <1秒
- **内存占用：** <50MB
- **CPU占用：** <1%（空闲），<5%（活跃）

### NFR2: 可靠性

- **API连接失败恢复：** 自动重试，指数退避（1s, 2s, 4s, 8s, 最大30s）
- **WebSocket断线重连：** 自动重连，降级到轮询模式
- **错误处理：** 所有API调用有try-catch，不崩溃
- **长时间运行：** 24小时连续运行无内存泄漏

### NFR3: 安全性

- **API认证：** 支持Bearer Token认证
- **本地连接：** 仅连接127.0.0.1，无外部网络访问
- **配置安全：** Secret存储考虑DPAPI加密（V2）
- **权限最小化：** 不需要管理员权限

### NFR4: 可用性

- **开箱即用：** 默认配置适用于标准FLClash安装
- **文档完善：** README提供清晰的安装和使用说明
- **错误提示：** 友好的错误消息和解决建议
- **操作简单：** 所有功能通过点击完成，无需命令行

### NFR5: 兼容性

- **操作系统：** Windows 10 1809+, Windows 11
- **PowerShell：** PowerShell 5.1+ 或 PowerShell Core 7+
- **FLClash版本：** 支持标准Clash API的版本
- **.NET Framework：** 4.7.2+（WPF依赖）

## Technical Approach

### 架构设计

**整体架构：** PowerShell + WPF悬浮窗 + FLClash REST API

```
┌─────────────────────────────────────────┐
│         vpn-monitor.ps1 (入口)          │
└─────────────────┬───────────────────────┘
                  │
        ┌─────────┴─────────┐
        │                   │
┌───────▼────────┐  ┌──────▼──────────┐
│  UI Layer      │  │  Business Logic │
│  (WPF)         │  │  Layer          │
│                │  │                 │
│ FloatingWindow │  │ VpnMonitor      │
│ .xaml          │  │ Engine.psm1     │
│                │  │                 │
│ WindowControl  │  │ ClashApiClient  │
│ ler.ps1        │  │ .psm1           │
└────────────────┘  │                 │
                    │ ConfigManager   │
                    │ .psm1           │
                    └────────┬────────┘
                             │
                    ┌────────▼────────┐
                    │  FLClash API    │
                    │  (REST + WS)    │
                    └─────────────────┘
```

**模块职责：**

1. **vpn-monitor.ps1** - 主入口脚本
   - 解析命令行参数
   - 加载所有模块
   - 初始化配置
   - 启动WPF窗口
   - 处理退出清理

2. **ConfigManager.psm1** - 配置管理
   - 加载/保存配置文件
   - 提供默认配置
   - 配置验证

3. **ClashApiClient.psm1** - FLClash API客户端
   - REST API调用封装
   - WebSocket流量订阅
   - 认证处理
   - 错误处理和重试

4. **VpnMonitorEngine.psm1** - 核心业务逻辑
   - 状态管理和数据聚合
   - 流量单位转换
   - 回调机制
   - 定时刷新

5. **FloatingWindow.xaml** - WPF窗口定义
   - 窗口布局和样式
   - 控件定义

6. **WindowController.ps1** - WPF窗口控制器
   - 加载XAML
   - 事件绑定
   - UI更新（线程安全）
   - 后台更新任务（Runspace）

### FLClash API集成

**API端点：**

| 端点 | 方法 | 用途 | 响应示例 |
|------|------|------|----------|
| `/` | GET | 健康检查 | `{"hello":"clash"}` |
| `/version` | GET | 版本信息 | `{"version":"1.18.0"}` |
| `/proxies` | GET | 代理列表 | `{"proxies":{...}}` |
| `/proxies/{group}` | PUT | 切换节点 | `{}` |
| `/traffic` | WebSocket | 流量订阅 | `{"up":1024,"down":2048}` |

**认证方式：**
```
Authorization: Bearer {secret}
```

**WebSocket流量订阅：**
```
ws://127.0.0.1:7890/traffic?token={secret}
```

**降级策略：**
- 优先使用WebSocket（实时性最好）
- WebSocket失败时降级到轮询模式（每1秒GET /traffic）

### 数据模型

**VPN状态对象：**
```powershell
@{
    isConnected = $true
    proxyMode = "Rule"
    currentProxy = "香港-HK01"
    upSpeed = "125.3 KB/s"
    downSpeed = "1.2 MB/s"
    totalUp = "45 MB"
    totalDown = "320 MB"
    lastUpdate = [DateTime]::Now
}
```

**配置对象：**
```json
{
  "clash": {
    "baseUrl": "http://127.0.0.1:7890",
    "secret": "",
    "timeout": 5000
  },
  "ui": {
    "refreshInterval": 1000,
    "position": {
      "x": -1,
      "y": -1,
      "anchor": "bottom-right"
    },
    "size": {
      "width": 250,
      "height": 200
    },
    "alwaysOnTop": true,
    "opacity": 90,
    "theme": "dark"
  },
  "monitor": {
    "autoStart": false,
    "enableNotifications": false,
    "trafficUnit": "auto"
  }
}
```

### 关键技术实现

**1. WPF窗口定位（屏幕右下角）：**
```powershell
$workArea = [System.Windows.SystemParameters]::WorkArea
$window.Left = $workArea.Width - 270  # 250 + 20边距
$window.Top = $workArea.Height - 220  # 200 + 20边距
```

**2. 无边框窗口拖拽：**
```powershell
$titleBar.Add_MouseLeftButtonDown({
    $window.DragMove()
})
```

**3. 线程安全的UI更新：**
```powershell
$window.Dispatcher.Invoke([action]{
    $statusText.Text = $status.currentProxy
})
```

**4. 后台更新任务（Runspace）：**
```powershell
$runspace = [runspacefactory]::CreateRunspace()
$powershell = [powershell]::Create()
$powershell.Runspace = $runspace
$powershell.AddScript({
    while ($true) {
        $status = Get-VpmStatus
        # 更新UI
        Start-Sleep -Milliseconds 1000
    }
})
$runspace.Open()
$handle = $powershell.BeginInvoke()
```

**5. 流量单位转换：**
```powershell
function ConvertTo-HumanReadableSize {
    param([long]$Bytes)

    if ($Bytes -lt 1KB) { return "$Bytes B" }
    if ($Bytes -lt 1MB) { return "{0:N1} KB" -f ($Bytes / 1KB) }
    if ($Bytes -lt 1GB) { return "{0:N1} MB" -f ($Bytes / 1MB) }
    return "{0:N1} GB" -f ($Bytes / 1GB)
}
```

## Acceptance Criteria

### AC1: 基本功能

- [ ] 工具能正常启动，悬浮窗显示在屏幕右下角
- [ ] 能连接FLClash API并显示连接状态
- [ ] 实时显示上传/下载速度，延迟<1秒
- [ ] 能通过按钮开关VPN连接
- [ ] 能切换代理节点并显示新节点名称

### AC2: UI/UX

- [ ] 悬浮窗尺寸为250x200像素
- [ ] 窗口可拖拽移动
- [ ] 窗口始终置顶
- [ ] 状态指示灯颜色正确（绿/红/黄）
- [ ] 流量单位自动转换正确

### AC3: 性能

- [ ] 启动时间<2秒
- [ ] 内存占用<50MB
- [ ] CPU占用<1%（空闲时）
- [ ] UI流畅无卡顿

### AC4: 可靠性

- [ ] API连接失败时自动重试
- [ ] WebSocket断线时自动重连或降级
- [ ] 长时间运行（24小时）无崩溃
- [ ] 所有错误情况有友好提示

### AC5: 配置

- [ ] 默认配置可用，无需手动配置
- [ ] 能加载自定义配置文件
- [ ] 配置验证正确，无效配置有提示

### AC6: 测试

- [ ] 所有单元测试通过
- [ ] 集成测试通过（需FLClash运行）
- [ ] 代码覆盖率>80%

## Risks and Open Questions

### 技术风险

1. **FLClash API兼容性**
   - **风险：** 不同版本的FLClash API可能不兼容
   - **缓解：** 实现版本检测，记录支持的版本范围，提供兼容性文档
   - **状态：** 待验证

2. **WebSocket连接稳定性**
   - **风险：** WebSocket可能频繁断开或不可用
   - **缓解：** 实现自动重连机制 + 降级到轮询模式
   - **状态：** 待实现

3. **WPF性能问题**
   - **风险：** 频繁UI更新可能导致卡顿或高CPU占用
   - **缓解：** UI更新节流（最多30fps）+ 性能监控 + 优化Dispatcher调用
   - **状态：** 待测试

4. **PowerShell Runspace内存泄漏**
   - **风险：** 长时间运行可能导致内存泄漏
   - **缓解：** 正确管理Runspace生命周期，定期监控内存占用
   - **状态：** 待验证

### 用户体验风险

1. **配置复杂性**
   - **风险：** 用户不知道如何配置API地址和Secret
   - **缓解：** 提供开箱即用的默认配置 + 自动检测 + 详细文档和示例
   - **状态：** 待实现

2. **悬浮窗遮挡内容**
   - **风险：** 悬浮窗可能遮挡重要内容
   - **缓解：** 支持透明度调整 + 可拖拽 + 可最小化 + 记住位置
   - **状态：** 待实现

3. **错误提示不清晰**
   - **风险：** 用户遇到错误不知道如何解决
   - **缓解：** 提供友好的错误消息和具体的解决建议
   - **状态：** 待实现

### 开放问题

1. **Q: 是否需要支持其他Clash客户端（如Clash for Windows）？**
   - **A:** V1仅支持FLClash，V2考虑扩展

2. **Q: 是否需要记录流量历史数据？**
   - **A:** V1不支持，V2考虑添加

3. **Q: 是否需要系统托盘集成？**
   - **A:** V1不支持，保持简单，V2考虑添加

4. **Q: Secret如何安全存储？**
   - **A:** V1明文存储在配置文件，V2考虑使用DPAPI加密

5. **Q: 如何处理多个代理组的情况？**
   - **A:** V1假设只有一个主代理组，V2考虑支持多组

## Milestones

### M1: 基础设施（预计1-2天）
- [x] 创建目录结构
- [x] 编写spec.md
- [ ] 实现ConfigManager.psm1
- [ ] 编写配置管理单元测试
- [ ] 创建默认配置文件

### M2: API客户端（预计2-3天）
- [ ] 实现ClashApiClient.psm1基础功能
- [ ] 实现认证和错误处理
- [ ] 实现重试机制
- [ ] 编写API客户端单元测试（Mock）
- [ ] 编写API客户端集成测试

### M3: 核心引擎（预计2天）
- [ ] 实现VpnMonitorEngine.psm1
- [ ] 实现状态管理和数据聚合
- [ ] 实现流量单位转换
- [ ] 实现回调机制
- [ ] 编写引擎单元测试

### M4: WPF UI（预计3-4天）
- [ ] 设计并实现FloatingWindow.xaml
- [ ] 实现WindowController.ps1
- [ ] 实现窗口定位和拖拽
- [ ] 实现事件绑定
- [ ] 实现后台更新任务（Runspace）

### M5: 主入口和集成（预计2-3天）
- [ ] 实现vpn-monitor.ps1入口脚本
- [ ] 集成所有模块
- [ ] 实现完整数据刷新流程
- [ ] 实现VPN控制功能
- [ ] 性能优化和测试

### M6: WebSocket优化（预计2天）
- [ ] 实现WebSocket流量订阅
- [ ] 实现自动重连机制
- [ ] 实现降级到轮询模式
- [ ] 测试稳定性和性能

### M7: 测试和修复（预计2天）
- [ ] 运行所有单元测试
- [ ] 运行集成测试
- [ ] 修复发现的bug
- [ ] 性能测试和优化
- [ ] 长时间运行测试（24小时）

### M8: 文档和发布（预计1天）
- [ ] 完善README.md
- [ ] 更新spec.md
- [ ] 创建示例配置
- [ ] 编写故障排除指南
- [ ] 发布v1.0

## References

- FLClash GitHub: https://github.com/chen08209/FlClash
- Clash API文档: https://clash.gitbook.io/doc/restful-api
- PowerShell WPF教程: https://learn.microsoft.com/en-us/powershell/scripting/samples/creating-a-custom-input-box
- Windows Terminal配置: https://learn.microsoft.com/en-us/windows/terminal/
