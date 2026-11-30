# fortivpntray for Windows

作者及维护者：**itstone** · GitHub：[https://github.com/itstone](https://github.com/itstone)。

状态：方案阶段。本目录尚无可运行的 Windows App、安装包或已验证的 VPN 引擎。

完整方案见 [macOS / Windows 双平台方案](../docs/designs/cross-platform-plan.md)。当前可用的 macOS 实现位于 [macos/](../macos/README.md)。

## 产品范围

使用公司提供的帐号连接 Fortinet VPN，提供密码/SAML 登录、多 Profile、系统托盘、连接状态、流量和脱敏日志。首次安装网络组件可以申请本机管理员授权；日常启动和连接不要求管理员授权。不包含 VPN 服务端或管理员控制台。

## 后续技术方向

- C# + WPF 桌面 App，以普通用户权限运行。
- 安装时授权的本地权限辅助组件，负责 VPN 隧道和网络操作。
- 首先评估 openfortivpn-go 的 Windows 实现，OpenConnect Fortinet 模式作为备选；尚未锁定引擎。
- 重点验证公司实际认证流程、屏幕关闭后连接、睡眠恢复、DNS 和路由清理。
- 首轮建议验证 Windows 11 x64；ARM64 范围另行确定。

当前没有 Windows 构建或测试命令。完成引擎验证并获得实现授权后，再增加工程、测试和 CI。UI 实现由用户选定的 AI 承接，不在本次目录拆分中开发。

## 依赖安装要求

未来 Windows App 和安装说明需明确列出所选 VPN 引擎、权限辅助组件与虚拟网卡依赖，提供安装状态、快捷安装或修复入口及失败说明。首次安装可请求本机管理员授权，日常连接无需管理员授权。Windows 不使用 Homebrew，具体安装方式在引擎确定后实现；当前没有可用的安装按钮或安装包。软件显示名和未来分发名称统一使用小写 `fortivpntray`。

## 开源归属与许可

Windows App 也需提供独立的 **Open Source & Licenses** 页面，明确作者 itstone 及 https://github.com/itstone，并展示实际采用的引擎、框架、网卡组件及其他随包依赖的来源和许可证。UI 灵感致敬仅在 GitHub README 中简要说明；应保留的版权文本继续放在许可文件中。当前尚未选定 Windows 引擎，不能把 macOS 的依赖清单或 MIT 许可直接套用到未来 Windows 安装包。具体版本确定后生成对应清单，随安装包提供适用的完整许可和声明，并核对相应分发要求。

## 语言与外观要求

未来 Windows App 需对齐 macOS 的 English / 简体中文以及深色 / 浅色选择，保存偏好并覆盖主窗口、托盘及应用提示。当前仅 macOS 已实现，Windows 仍为方案目录，尚无对应功能或验证结果。
