# VPN Monitor

一个轻量级的Windows桌面悬浮窗工具，用于实时监控和控制FLClash VPN客户端。

## 功能特性

- ✅ 实时显示VPN连接状态
- ✅ 实时显示上传/下载速度
- ✅ 显示累计流量统计
- ✅ 快速切换代理节点
- ✅ 一键开关VPN连接
- ✅ 紧凑的悬浮窗设计（250x200像素）
- ✅ 始终置顶，不干扰工作
- ✅ 轻量级资源占用（<50MB内存，<1% CPU）

## 系统要求

- Windows 10 1809+ 或 Windows 11
- PowerShell 5.1+ 或 PowerShell Core 7+
- .NET Framework 4.7.2+（WPF依赖）
- FLClash VPN客户端（已安装并运行）

## 快速开始

### 1. 确保FLClash正在运行

确保FLClash已启动，并且API端口可访问（默认为7890）。

### 2. 启动VPN Monitor

```powershell
cd tools/vpn-monitor
pwsh -File .\src\vpn-monitor.ps1
```

悬浮窗将出现在屏幕右下角，自动连接到FLClash并显示当前状态。

### 3. 使用自定义配置

```powershell
pwsh -File .\src\vpn-monitor.ps1 -ConfigPath "C:\my-config.json"
```

## 配置说明

配置文件位置：`%LOCALAPPDATA%\vpn-monitor\config.json`

默认配置：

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

### 配置项说明

#### clash配置

- `baseUrl`: FLClash API地址（默认：http://127.0.0.1:7890）
- `secret`: API认证密钥（如果FLClash启用了认证）
- `timeout`: API请求超时时间（毫秒）

#### ui配置

- `refreshInterval`: 界面刷新间隔（毫秒，建议1000）
- `position.anchor`: 窗口位置锚点（top-left/top-right/bottom-left/bottom-right/center）
- `position.x/y`: 自定义窗口位置（-1表示自动计算）
- `size.width/height`: 窗口尺寸（像素）
- `alwaysOnTop`: 是否始终置顶
- `opacity`: 窗口透明度（10-100）
- `theme`: 主题（V1仅支持dark）

#### monitor配置

- `autoStart`: 是否开机自启动（V1不支持，需手动配置任务计划程序）
- `enableNotifications`: 是否启用通知（V1不支持）
- `trafficUnit`: 流量单位（auto自动选择）

## 开发

### 运行测试

```powershell
# 仅运行单元测试
pwsh -File .\scripts\Run-Tests.ps1

# 包含集成测试（需要FLClash运行）
pwsh -File .\scripts\Run-Tests.ps1 -IncludeIntegration
```

### 项目结构

```
tools/vpn-monitor/
├── spec.md                          # 技术规格文档
├── README.md                        # 本文件
├── src/
│   ├── vpn-monitor.ps1             # 主入口脚本
│   ├── backend/
│   │   ├── VpnMonitorEngine.psm1   # 核心业务逻辑
│   │   ├── ClashApiClient.psm1     # FLClash API客户端
│   │   └── ConfigManager.psm1      # 配置管理
│   └── ui/
│       ├── FloatingWindow.xaml     # WPF窗口定义
│       └── WindowController.ps1    # WPF窗口控制器
├── config/
│   └── default.config.json         # 默认配置
├── tests/
│   ├── VpnMonitorEngine.Tests.ps1
│   ├── ClashApiClient.Tests.ps1
│   └── ConfigManager.Tests.ps1
└── scripts/
    └── Run-Tests.ps1               # 测试运行脚本
```

## 故障排除

### 无法连接到FLClash

1. 确认FLClash正在运行
2. 检查API端口是否正确（默认7890）
3. 如果启用了认证，确保配置了正确的Secret

### 悬浮窗不显示

1. 检查是否有错误消息
2. 确认.NET Framework 4.7.2+已安装
3. 尝试以管理员权限运行

### 流量显示为0

1. 确认VPN已连接
2. 尝试访问网站产生流量
3. 检查FLClash API是否正常响应

## 已知限制（V1）

- 仅支持FLClash，不支持其他Clash客户端
- 不记录流量历史数据
- 无系统托盘集成
- 无GUI设置界面
- 仅支持中文界面
- 仅支持暗色主题

## 路线图（V2）

- [ ] 系统托盘集成
- [ ] GUI设置界面
- [ ] 流量历史统计和图表
- [ ] 多语言支持
- [ ] 主题定制
- [ ] 支持更多Clash客户端
- [ ] Secret加密存储（DPAPI）

## 许可证

本项目遵循MIT许可证。

## 贡献

欢迎提交Issue和Pull Request！

## 相关链接

- [FLClash GitHub](https://github.com/chen08209/FlClash)
- [Clash API文档](https://clash.gitbook.io/doc/restful-api)
- [项目规格文档](spec.md)
