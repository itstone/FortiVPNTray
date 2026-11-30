# fortivpntray macOS / Windows 双平台方案

日期：2026-11-01。作者及维护者：**itstone**，GitHub：[https://github.com/itstone](https://github.com/itstone)。软件显示名统一为 **fortivpntray**。状态：双平台方案、目录拆分及 macOS 安装引导；Windows 尚未实现。本文不代表 Windows 网关兼容性或稳定性已通过验证。

2026-11-30 更新：已获准完成目录迁移并提交、推送。下文保留前期设计和验证记录；本次交付范围与验证见 [macOS 目录迁移交付](#macos-migration-delivery)。

## 1. 目标与本次交付

fortivpntray 是连接公司 Fortinet VPN 的桌面客户端。公司提供 VPN 网关和帐号，用户使用密码或浏览器 SAML 登录。产品不包含 VPN 服务端、帐号管理、企业策略下发或 VPN 管理员控制台。

用户反馈此前使用的客户端在屏幕熄灭后断线，因此在 macOS 上采用 openfortivpn 构建了当前 App。Windows 版需要延续相同用途和日常体验。屏幕熄灭后的断线原因尚未在 Windows 上定位，不能将更换语言或引擎等同于解决该问题。

本次交付范围：

- 将现有 macOS 工程、Helper、脚本归入 `macos/`。
- 建立 `windows/` 平台入口，记录后续开发范围。
- 调整 README、构建脚本和现有 macOS CI 的路径，验证迁移后的工程。
- 保持 macOS 连接功能、版本和运行时标识；本轮按用户要求将软件显示名、App 和新构建的归档名统一为小写，并增加依赖安装入口。
- 不开发 Windows 功能，不安装或修改系统 Helper，不连接或中断真实 VPN，不提交、不推送。

## 2. 使用方式与权限要求

用户安装一个 App，启动后选择 Profile 并连接公司 VPN。关闭主窗口后继续驻留菜单栏或系统托盘；退出时断开连接。

权限要求已经确认：**首次安装网络组件可以申请本机管理员授权，日常启动、登录、连接和断开不要求管理员授权。** 公司 VPN 帐号权限与本机网络配置权限分别处理。

macOS 已通过安装后的特权 Helper 承接网络操作。Windows 拟使用首次安装的本地权限辅助组件，C# 桌面 App 始终以普通用户权限运行。可采用按需启动的 Windows Service；服务是客户端内部组件，不是 VPN 服务端或管理端。具体服务账户、启动方式和安装包工具在引擎验证后确定。

## 3. 双平台结构

```text
fortivpntray/
├── README.md                       # 产品与平台入口
├── LICENSE                         # 现有项目许可证
├── macos/
│   ├── README.md
│   ├── Package.swift
│   ├── Sources/
│   ├── Tests/
│   ├── Resources/
│   ├── scripts/
│   └── helper/                     # 现有 macOS Rust Helper
├── windows/
│   └── README.md                   # 当前只记录计划，尚无可运行程序
├── docs/
│   ├── designs/cross-platform-plan.md
│   ├── releases/                   # 保留已发布版本记录
│   └── screenshots/                # 保留现有 macOS 截图
└── .github/workflows/native.yml    # 现有 macOS 检查和发布流程
```

迁移映射：`native/*` → `macos/*`；`helper/*` → `macos/helper/*`。根目录 `docs/` 和 `LICENSE` 保留。两个平台分别维护原生代码，当前不抽取共享运行时、不新增通用引擎框架。

Windows 进入实现阶段后，再按实际需要在 `windows/` 中增加桌面工程、核心逻辑、权限组件、测试和打包脚本。本次不创建空工程或占位业务实现。

## 4. macOS 保持现有实现

| 部分 | 现有实现及迁移约束 |
| --- | --- |
| 界面 | SwiftUI + AppKit，菜单栏和主窗口共享状态 |
| 核心 | Swift `FortiVPNCore`，保留配置、日志解析、状态和统计逻辑 |
| 网络权限 | Rust Helper，继续通过现有 Unix Socket 协议通信 |
| VPN 引擎 | 外部 `/opt/homebrew/bin/openfortivpn`，继续使用原版 C 实现 |
| 运行环境 | 保持当前 macOS 13+、Apple Silicon 范围 |
| 持久化 | 保持 `com.itstone.fortivpntray` 配置目录和 Keychain service |
| Helper 标识 | 保持 `com.itstone.fortivpntray.helper`、socket 路径及版本 |
| 发布兼容 | 保持当前 App 版本；新构建使用 `fortivpntray.app`、`fortivpntray-macos-arm64.zip` 和 `SHA256SUMS`；既有发布文件不重命名 |

源码目录和显示名变化不触发用户配置迁移或 Helper 重新安装。Bundle ID、Keychain 和配置目录不变；原有项目署名保留，当前作者 itstone 在 App 关于页、系统关于面板及说明中标注。本轮不修改证书策略、DNS 逻辑、重连策略或现有网络清理实现。

macOS 设置页增加独立的 **VPN Engine** 区域，检测 `/opt/homebrew/bin/openfortivpn`，显示可复制的 `brew install openfortivpn` 命令。Homebrew 已安装时可点击 **Install in Terminal…**，通过随 App 打包的固定命令脚本安装；Homebrew 缺失时提供官网链接。安装完成后点击该区域的 **Refresh**，依据可执行文件重新检测，失败时保留 Terminal 输出，不把启动安装器视为安装成功。安装入口在 VPN 会话中禁用。Homebrew 管理引擎自身的依赖，连接 Helper 仍需在独立区域安装。App 启动不会自动下载或安装依赖。

## 5. Windows 实现建议

首轮开发目标建议为 Windows 11 x64；Windows ARM64 支持作为后续评估项，不因候选引擎能交叉编译就声称支持。

| 部分 | 建议与边界 |
| --- | --- |
| 桌面 App | C# + WPF，采用受支持的 .NET LTS，实施时固定 SDK 及补丁版本 |
| 配置与状态 | C# 核心逻辑，独立于窗口；沿用现有功能语义 |
| 密码 | 当前用户的 Windows Credential Manager；Profile JSON 不保存密码 |
| 权限辅助 | 安装时授权的本地组件，管理隧道进程和网络配置 |
| IPC | 本地 Named Pipe，设置访问控制并校验调用用户与会话所有权 |
| VPN 引擎 | 先验证 openfortivpn-go；OpenConnect Fortinet 模式作为备选 |
| 分发 | 一个安装入口，部署 App、固定版本引擎、所需网络组件和许可证说明；显示依赖状态，提供快捷安装/修复和失败反馈 |

后台组件只能执行明确的连接、断开和状态操作，不能成为任意程序或脚本执行入口。引擎和网络脚本放在普通用户不可替换的位置。凭据不写入日志，优先使用引擎支持的安全输入通道；如候选引擎只能通过命令行传递敏感值，需要先解决再进入日常使用验收。

服务不直接打开用户浏览器或读取交互用户的凭据库。桌面端在当前用户会话中完成浏览器交互，并通过受保护 IPC 与服务配合。SAML URL 的产生、回调接收和会话凭据交接需要依据实际引擎能力验证，不能假设提升权限后仍可沿用命令行交互方式。

### 5.1 引擎选择

| 引擎 | 已查到的事实 | 决策 |
| --- | --- | --- |
| 原版 openfortivpn | C 实现，依赖系统 PPP；未找到官方支持的原生 Windows 实现 | macOS 保留，Windows 不直接移植 |
| openfortivpn-go | 第三方 Go 重写；README 声明 Windows x64/ARM64、SAML、Wintun 和自行实现的 PPP；作者说明 Windows 支持较新，需要真实测试 | Windows 第一候选，尚未选定为正式引擎 |
| OpenConnect | 有 Windows 构建；官方将 Fortinet 模式列为实验支持，认证兼容仍有边界 | 备选；不能由通用 SAML 参数推断公司网关可用 |

语言与功能列表不构成稳定性或性能证明。先固定候选版本，审查 Windows 路径及凭据处理，在公司实际网关完成认证、路由、DNS、熄屏与恢复验证，再决定是否集成。现有客户端曾在 Windows 上连接成功，证明网关可供 Windows 客户端接入，但不能证明所有第三方引擎兼容。

外部引擎保留自身许可证。打包前核对固定版本的分发、修改及源码提供义务，不把现有项目 MIT 许可直接套用到外部依赖。

### 5.2 功能对齐

| 功能 | Windows 预期行为 |
| --- | --- |
| Profile | 多配置，名称、地址、端口、帐号、认证类型、Realm 和证书设置 |
| 会话内配置管理 | 可创建新 Profile；现有 Profile 可查看，编辑/删除需先断开；不改变活动会话 |
| 登录 | 密码和浏览器 SAML；具体公司认证流程以实测为准 |
| 连接状态 | 断开、连接中、等待 SSO、已连接、断开中及错误；不能仅因进程启动就显示已连接 |
| 托盘 | 关闭窗口后保持连接；托盘可查看状态并断开；显式打开才显示主窗口 |
| 错误 | 隐藏窗口时保留错误并提供查看入口，不强行打开主窗口 |
| 统计 | VPN IP、会话时长、上下行速率和总量、流量历史；主窗口与托盘一致 |
| 证书 | 校验和指纹确认；引擎参数按证书含义映射，不直接套用不同引擎的参数 |
| DNS | 优先使用 VPN DNS，按现有设置处理未下发 DNS 的情况，断开后清理本次配置 |
| 日志 | 有界缓冲，脱敏密码、Cookie、Token 和认证 URL |
| 退出 | 先停止会话并完成清理；不能确认断开时明确报告错误 |

### 5.3 配置兼容

以现有 `VPNProfile` 为语义参考：`id`、`name`、`host`、`port`、`auth_type`、`username`、`realm`、`trusted_certs`、`ignore_cert_errors`、`extra_args`。现有认证枚举使用 `Password` / `Saml`。

Windows 在自己的用户目录持久化配置，密码重新存入 Windows 凭据库。高级参数按引擎验证和映射，macOS 的 PPP/DNS 参数不得直接传给 Windows 引擎。当前目标不包含自动同步、导入导出 UI 或密码跨平台迁移；若后续增加，应单独确定范围。

## 6. 熄屏与连接稳定性

核心验收场景是屏幕关闭后，系统仍运行且网络可用时，VPN 和公司内网访问保持可用。需要在同一台 Windows 设备区分屏幕关闭、锁屏、空闲睡眠、Modern Standby、手动睡眠和网络切换，不能仅依据“黑屏”认定断线原因。

| 场景 | 处理方向与验证边界 |
| --- | --- |
| 关闭屏幕，系统仍运行 | App 不主动断开；持续检查隧道、内网 IP 和内网 DNS 的真实可用性 |
| 锁屏 | 与主窗口可见性无关；在公司设备策略允许的条件下验证连接 |
| 自动空闲睡眠 | 可评估连接期间请求系统保持运行、同时允许屏幕关闭；需明确用户选择和电源代价，尚未决定默认开启 |
| Modern Standby | 在目标硬件实测网络与电源行为；普通防空闲睡眠调用不等于所有设备均可持续联网 |
| 手动睡眠、休眠或合盖导致睡眠 | 不承诺原隧道持续在线；唤醒后检测会话，恢复或要求重新认证 |
| 网络切换、网关超时 | 判断实际失效状态，清理旧会话，再按网关认证能力恢复 |

Windows `SetThreadExecutionState` 可以分别表达系统运行和显示需求，但不能阻止用户主动睡眠。它是候选电源策略的一部分，不是已验证的断线修复。也不通过制造虚假业务流量绕过公司会话策略。

本次目录迁移不为任一平台新增防睡眠或自动重连行为。Windows 实现时，应将“未断线”和“断线后重新连接”分别记录和验收。

## 7. 后续实施顺序与 UI 交接

以下是后续建议阶段，不是本次实现或提交清单：

1. **引擎验证**：确认固定版本可安全处理凭据，并在实际 Windows 设备验证公司密码/SAML、证书、DNS、路由和熄屏场景。通过后才锁定引擎。
2. **客户端核心与权限组件**：实现受控 IPC、会话所有权、进程管理、状态与统计、网络恢复、安装和版本检查。验收普通用户日常连接无需提权。
3. **桌面交互**：在核心契约稳定后实现主窗口、Profile、托盘、日志和设置，对齐第 5.2 节的行为。
4. **安装与验收**：验证首次授权、升级、卸载、异常恢复和真实网关；增加独立 Windows CI。完成后再规划 Windows 发布版本和文件名。

Windows UI 由用户选定的 AI 承接，需另行获得 UI 实现授权。Windows UI 尚未实现；本轮仅按用户明确授权优化 macOS 的依赖安装入口、名称和作者信息，不自动委派 UI 工作。交接范围包括主窗口、Profile 编辑/只读查看、托盘、证书确认、日志与组件状态；核心需提供上述会话状态、Profile ID、统计、待处理错误及认证/证书交互事件。IPC 消息结构和异常码在引擎验证后确定，当前不将建议字段视为已实现 API。

## 8. 目录迁移及本轮优化验收

- 新路径下 Swift 测试、Rust Helper 测试和完整 macOS 构建通过。
- App 的签名、ZIP 完整性、内嵌版本和 Helper 打包路径正确。
- README 和 CI 使用新路径；已发布版本文档保留原记录。
- 目录迁移保持原连接行为；本轮新增依赖安装引导、检测测试、作者信息和小写名称，不变更 VPN 协议及网络清理。
- 无 Windows 运行时验收结论；无真实网关、系统 Helper 安装或用户 VPN 操作。

目录迁移阶段检查结果（2026-11-01，后续名称和安装引导优化另行验证）：

| 检查 | 结果 |
| --- | --- |
| `macos/scripts/test.sh` | 27 项 Swift 测试通过；首次受沙箱编译缓存权限限制，获准在沙箱外运行后通过；包含临时 Keychain 项及本地模拟 socket |
| `cargo test --manifest-path macos/helper/Cargo.toml --locked --offline` | 8 项 Rust Helper 测试通过 |
| `macos/scripts/build.sh` | Swift/Rust release 构建及完整 App 打包通过；通过环境变量将产物输出到独立临时目录 |
| 签名与归档 | `codesign --verify --deep --strict`、`unzip -t` 及 ZIP 内容检查通过；包含正确的 Helper、图标和 LICENSE |
| 版本兼容 | 内嵌 App 仍为 0.2.3（build 5），Bundle ID 不变；Helper 对去除签名的临时副本比对，确认与编译产物一致 |
| 源码迁移完整性 | 24 个迁移文件中，20 个逐文件 SHA256 一致；其余 4 个仅涉及平台 README、两个脚本和 Helper 的构建路径提示 |
| 路径与工作流 | 两个 shell 脚本语法、Markdown 本地链接、GitHub Actions YAML 解析及新路径检查通过；远端 CI 未运行 |
| Git | `git diff --check` 通过，暂存区未改变；未提交、未推送 |
| 未运行 | AppKit 图形 smoke、真实 VPN、熄屏/睡眠与 Windows 实机测试；本次只验证目录迁移，未新增运行时行为或 Windows 实现 |

上述目录迁移验证的产物位于 `/private/tmp/fortivpntray-platform-split-s5vyzyze/build/`，仍使用当时的旧名称，不是发布版本。迁移前 Swift 缓存保留在同级 `previous-swift-build/`，新路径已重新编译，避免复用包含旧绝对路径的缓存。未安装 Helper 或启动 App，未执行真实 VPN 操作。

本轮名称、作者及安装引导优化检查结果（2026-11-01）：

- 28 项 Swift 测试通过，包含缺失依赖、非可执行文件、引擎和 Homebrew 独立状态的新增检测用例。Rust Helper 未修改，沿用上表 8 项通过结果。
- 安装脚本在临时目录使用替代可执行文件验证 4 种情况：缺失 Homebrew、Homebrew 返回失败、安装后仍缺失引擎、安装成功；退出码和结果提示正确，未调用真实 Homebrew。
- 39 项 AppKit 隔离图形检查通过，包含原有窗口/托盘检查、小写名称、安装脚本打包、依赖安装、Homebrew 缺失及关于页截图；已人工查看新增设置页和关于页截图。
- 完整 release 构建、签名、ZIP 完整性及内嵌元数据检查通过。新产物为 `fortivpntray.app` / `fortivpntray-macos-arm64.zip`，安装脚本可执行、作者与 LICENSE 正确；App 版本仍为 0.2.3（build 5），Bundle ID 不变。
- 本轮构建产物位于 `/private/tmp/fortivpntray-setup-validation-20261101/`，未安装或替换用户 App。未实际点击安装入口执行 Homebrew、未安装 Helper、未运行真实 VPN 或 Windows 实机验收；Terminal 打开与真实安装的端到端流程仍待手工验收。
- README、macOS / Windows 说明、未来 Windows 依赖安装要求和 CI 的新文件名已同步；历史发布记录保留。全部改动未提交、未推送。

作者地址与开源许可补充（2026-11-01）：

- App 关于页、系统关于面板和文档均明确展示作者 itstone 及可点击的 `https://github.com/itstone`。
- 产品概览及关于页强调由 openfortivpn 引擎驱动；App 不展示 UI 来源致敬条目，GitHub README 中简短说明 UI inspired by 及 Swift 重写，应保留的版权与许可文本继续保留在许可文件中。
- 增加独立的 **Open Source & Licenses** 页面，可从关于页或应用菜单进入，展示本项目、外部引擎及内嵌依赖的来源与许可归属。
- [THIRD_PARTY_NOTICES.md](../../THIRD_PARTY_NOTICES.md) 从当前 macOS Cargo.lock 解析生成：35 个第三方 crate、69 份许可/声明源文件的完整文本均保留，包括 Unicode 附加条款；同时保留本项目和原项目的 MIT 版权文本。
- `macos/scripts/generate-notices.py --check` 是构建检查项，清单与锁定依赖或项目版权不一致时阻止打包。隔离夹具验证过期清单被拒绝、当前清单通过；额外独立逐项检查了所有 69 份源许可文本。
- App 包包含 `LICENSE`、`THIRD_PARTY_NOTICES.md`、实际 Rust 工具链的完整 `COPYRIGHT-library.html` 和编译器版本。CI 安装 `rust-docs`；本地缺失时构建明确失败并提示安装。Rust 完整声明通过本地浏览器离线查看，Cargo 依赖及项目声明在 App 内阅读。
- 原版 openfortivpn 和 Homebrew 为外部安装组件，不打入当前 App；文档与页面说明各自许可适用范围，不将本项目 MIT 声明代替外部组件条款。未来 Windows 选择引擎、框架和网卡组件后，须建立独立的实际分发清单。
- 28 项 Swift 测试、42 项隔离图形检查、release 构建与签名/ZIP 检查通过；已查看作者地址及开源页面截图。归档内许可文件与源文件逐字节一致，编译器版本与当前工具链一致。未进行真实安装、VPN 或远端 CI 验收。
- 最新本地验证包位于 `/private/tmp/fortivpntray-license-validation-20261101/fortivpntray-macos-arm64.zip`。未安装或替换用户 App，所有改动保持未提交、未推送。

中英文与深浅色支持（2026-11-01）：

- macOS 设置新增语言（English / 简体中文）及外观（深色 / 浅色），即时应用并保存；旧配置继续默认英文与深色。
- 用户界面、托盘、菜单及应用提示本地化，原始日志、系统诊断细节和许可原文保留；浅色背景及流量对比度经截图检查调整。
- [L10N-01](l10n-01.md) 与 [THEME-01](theme-01.md) 分别记录范围、依赖、验收和实际验证；均为 Pending commit。
- 31 项核心测试、72 项隔离图形检查及完整构建、签名和 ZIP 检查通过。四种语言/主题组合未改变模拟会话或隐藏窗口状态。真实 VPN 和 Windows 实机验收未运行。
- 最新验证包为 `/private/tmp/fortivpntray-language-theme-validation-20261101/fortivpntray-macos-arm64.zip`，不安装或替换用户 App；未提交、未推送。

Settings 布局优化（2026-11-02）：

- 仅修改 Settings 布局及新增“Connection / 连接”分组标题翻译；其他页面、连接逻辑和设置保存语义保持不变。
- 语言、外观改为原生分段选择；界面、VPN 引擎、辅助程序、连接选项分组显示，依赖区域相邻。
- 滚动内容预留 18 像素右侧空间，保留可见滚动条，避免浮动滚动条遮住控件；完成按钮固定在滚动区域外。
- 安装、刷新、复制与卸载使用一致的原生控件尺寸，主安装动作与关闭页面动作分开；说明文字与对应控件关联、允许完整换行。
- 31 项核心测试和 88 项隔离图形检查通过，含四种语言/主题组合的真实 NSSegmentedControl 数量、滚动条间隔测量、底部滚动及截图；已人工查看英文深色和中文浅色的顶部与底部。
- 完整构建、签名、ZIP 和许可清单检查通过；真实 VPN、依赖安装及远端 CI 未运行。验证包：`/private/tmp/fortivpntray-settings-validation-20261102/fortivpntray-macos-arm64.zip`。
- [深色设置](../screenshots/settings.png)、[浅色设置](../screenshots/settings-light.png)、[底部滚动区域](../screenshots/settings-helper.png)。截图使用模拟状态。未安装或替换用户 App，未提交、未推送。

## 9. 参考资料

以下外部资料于 2026-11-01 查询。功能声明与限制来自项目文档，尚未在本项目中验证。

- [openfortivpn 原版](https://github.com/adrienverge/openfortivpn)：C 实现、认证、PPP 和权限说明。
- [原版 Windows 移植讨论](https://github.com/adrienverge/openfortivpn/issues/169)：POSIX/PPP 依赖与移植障碍。
- [openfortivpn-go](https://github.com/elizandrodantas/openfortivpn-go#readme)：Windows 实现、SAML、权限要求和新平台限制。
- [OpenConnect Fortinet 模式](https://www.infradead.org/openconnect/fortinet.html)：实验支持、认证和重连限制。
- [OpenConnect Windows 构建](https://www.infradead.org/openconnect/packages.html)：Windows 包说明。
- [WPF](https://learn.microsoft.com/en-us/dotnet/desktop/wpf/overview/) 与 [.NET 支持策略](https://dotnet.microsoft.com/en-us/platform/support/policy/dotnet-core)。
- [SetThreadExecutionState](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-setthreadexecutionstate)：系统和屏幕电源请求的能力边界。
- [Homebrew openfortivpn 安装命令](https://formulae.brew.sh/formula/openfortivpn)及 [Homebrew 安装说明](https://docs.brew.sh/Installation)。
- [openfortivpn GPL 文本](https://github.com/adrienverge/openfortivpn/blob/master/LICENSE)与 [OpenSSL 条款](https://github.com/adrienverge/openfortivpn/blob/master/LICENSE.OpenSSL)；Rust crate 声明来自 Cargo.lock 对应本地发行包，标准库声明来自实际编译工具链。

<a id="macos-migration-delivery"></a>

## 10. macOS 目录迁移交付（2026-11-30）

远端仍使用旧 `native/` 目录和 `FortiVPNTray` 名称，本地已完成的 `macos/` 实现尚未交付。本次将当前实现作为唯一 macOS 工程提交，避免构建入口、应用名称和本地验证包不一致。

- 移除旧 `native/` 和根 `helper/`；分别统一到 `macos/`、`macos/helper/`。旧目录的 24 个受版本管理文件均有对应迁移文件。
- 应用显示名、可执行文件和 App 使用 `fortivpntray`；新归档为 `fortivpntray-macos-arm64.zip`。同步 README、CI、测试和构建脚本；已发布版本记录保留原名。
- 保留现有依赖安装引导、作者与离线许可页面、L10N-01、THEME-01 和设置页布局，不重新实现或拆分已有 UI。
- 保留 `5d50b50` 的悬浮提示修复和 6 项回归检查；迁移后的提示仍使用既有本地化和全小写名称。
- Bundle ID、配置和 Keychain 标识、Helper 标识及版本保持不变，无用户配置迁移。Windows 仍为方案目录，无运行时实现。
- 本次授权为提交、推送源码并验证 CI；不创建新版本标签，不替换正在运行的 App，不操作真实 VPN。

本轮实际验证：从暂存内容导出干净目录后运行检查，避免依赖未提交文件或已有构建缓存。

| 检查 | 结果 |
| --- | --- |
| Swift 核心测试 | 31 项通过 |
| Rust Helper 测试 | 8 项通过，依赖锁文件不变 |
| AppKit 隔离图形检查 | 94 项通过，包含全小写名称、四种语言/主题组合、悬浮提示更新和窗口行为 |
| 完整构建与归档 | release 构建、签名、ZIP 完整性和包内名称检查通过 |
| 许可文件 | 清单与锁定依赖一致，包内 LICENSE 和 THIRD_PARTY_NOTICES 与源码一致；生成器只移除末尾多余空行，许可正文未变 |
| 路径与文档 | CI YAML、Shell 语法和 35 个本地 Markdown 链接通过；暂存树无旧目录和构建产物 |
| 改动保留 | 应用源码与迁移前逐文件一致；仅更新交付记录和许可生成器末尾空行处理 |

本地验证包：`/private/tmp/fortivpntray-macos-migration-20261130/build/fortivpntray-macos-arm64.zip`。远端 main 和 CI 在推送后核对，结果在交付回复中报告。真实 VPN、依赖安装、用户已安装 App 更新及 Windows 实机验证未运行。
