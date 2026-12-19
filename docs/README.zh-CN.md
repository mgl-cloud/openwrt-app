# OpenWrt App 中文说明

> OpenWrt App 是面向 Android、iOS、Windows、Linux 与 macOS 的 Flutter 路由器管理客户端。应用直接连接路由器已有的 LuCI ubus/JSON-RPC 与 UCI 接口，不会在路由器上安装自定义守护进程或额外后台服务。

[English README](../README.md) · [真实设备验收清单](REAL_DEVICE_TESTING.md) · [架构说明](ARCHITECTURE.md) · [UI 设计说明](UI_DESIGN.md) · [设计系统](DESIGN_SYSTEM.md) · [OpenWrt RPC 说明](OPENWRT_RPC.md)

## LuCI 主题安装包格式

CI 同时提供旧版 `opkg` 系统使用的 `.ipk`，以及原生 apk-tools v3 格式的 `.apk`（无需 OpenWrt SDK，由 `scripts/build-luci-theme-apk.sh` 直接打包）。OpenWrt 25.12 使用 `apk` 时必须下载名称为 `luci-theme-openwrt-app-apk-25.12` 的 APK 产物；**不能把 IPK 改名为 APK，也不能混用两种格式**。

## 功能概览

| 模块 | 功能 |
| --- | --- |
| 路由器连接 | 保存多个路由器配置、认证连接、主动断开会话 |
| 状态仪表盘 | 系统信息、资源状态、网络接口状态 |
| 设备管理 | DHCP 租约与可用时的 Wi-Fi 在线关联、连接类型/信号、搜索、静态 DHCP 租约管理 |
| Wi-Fi | 频段、信道、带宽模式、SSID、加密模式、密码与国家代码配置 |
| 网络 | WAN/LAN 接口配置、DHCP 服务池/租期/启停、静态 IPv4、DNS、PPPoE |
| 防火墙 | 防火墙规则与端口转发的查看、创建、编辑和删除 |
| 流量 | 接口上下行速率采样与最近五分钟历史曲线 |
| 系统 | 主机名、时区、NTP 服务器设置、重启 |
| 维护 | 配置备份导出、压缩包内容与路径安全校验、备份恢复 |
| 固件 | 固件镜像上传、兼容性校验与 sysupgrade |
| 可选服务 | WireGuard 接口启停、SQM 队列启停（设备具备相应组件时） |

## 环境与兼容性

- 目标系统：OpenWrt，使用 LuCI 提供的 ubus/JSON-RPC 接口。
- 路由器必须启用并允许当前账号访问所需的 rpcd/ubus 对象与方法。
- 配置读写依赖 UCI；备份/恢复及文件上传功能还依赖相应 LuCI 文件访问能力和端点。
- WireGuard、SQM 等不是所有 OpenWrt 固件都默认安装的组件。应用应按路由器实际能力显示可用状态；未安装或 ACL 不允许时，相应功能可能不可用。
- 不同 OpenWrt 版本、定制固件和 ACL 配置会影响接口可用性，不能保证所有设备功能完全一致。
- iOS 文件选择功能要求 iOS 14 或更新版本。

## 安装与构建

### Android

从 GitHub Actions 的 `android-release-mode-builds` 产物下载 APK。当前 CI Release 构建用于验证与测试；正式分发前需要配置自己的签名密钥。

本地构建：

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

APK 输出位置：`build/app/outputs/flutter-apk/app-release.apk`。

**正式签名：** 使用专用 upload keystore，在 Gradle signing config 中配置 release signing。不要把 keystore 或密码提交到 Git；将密钥文件内容和密码放入 GitHub Actions Secrets，再由 CI 注入构建环境。

### iOS

仓库 CI 构建未签名的 iOS Simulator ZIP，仅用于模拟器验证，不能安装到 iPhone 真机。

真机 IPA 需要 Apple Developer Team、Bundle Identifier、Apple Distribution 证书、私钥和 provisioning profile。将签名材料及 App Store Connect 凭据保存在 GitHub Actions Secrets，并在 macOS runner 的 Xcode 构建步骤中启用签名。当前仓库没有你的 Apple 签名凭据，因此 CI 不会伪称已经产出可上架 IPA。

### Windows / Linux / macOS

桌面端复用同一 Flutter/Dart 业务层。首次生成本机平台工程并构建：

```bash
flutter create --platforms=windows,linux,macos --org com.mglcloud --project-name openwrt_app .
flutter pub get
flutter build windows --release
flutter build linux --release
flutter build macos --release
```

Windows 需要 Visual Studio 的 C++ 桌面开发工作负载；Linux 需要 GTK 3、Clang、CMake、Ninja 和 libsecret 开发包；macOS 需要 Xcode。CI 分别在对应系统 runner 上构建并打包。

### LuCI 主题 IPK

主题包位于 `packages/luci-theme-openwrt-app`，只替换 LuCI 外观，保留原有菜单、页面、表单、权限和 RPC，不安装额外后台服务。

```bash
bash scripts/build-luci-theme-ipk.sh
bash scripts/test-luci-theme-ipk.sh dist/luci-theme-openwrt-app_0.1.0-1_all.ipk
```

安装到 opkg 系统：

```sh
opkg install /tmp/luci-theme-openwrt-app_0.1.0-1_all.ipk
```

在 LuCI 的“系统 → 系统 → 语言和界面/外观”中切换主题（不同 LuCI 版本菜单名称可能略有不同）。卸载时若当前正在使用该主题，包脚本会恢复 Bootstrap 默认主题：

```sh
opkg remove luci-theme-openwrt-app
```

此 IPK 面向 opkg 版本。OpenWrt 25.12 及之后的 apk 版本请使用 APK：

```bash
APK_BIN="$(scripts/install-apk-tools.sh)" bash scripts/build-luci-theme-apk.sh   # 需要 meson、ninja、libssl-dev、zlib1g-dev、libzstd-dev
APK_BIN=... bash scripts/test-luci-theme-apk.sh
```

安装：`apk add --allow-untrusted /tmp/luci-theme-openwrt-app-*.apk`（仅未签名的 CI 测试包需要 `--allow-untrusted`）。

## 截图放置位置

真实运行截图请放在 `docs/screenshots/`，不要使用设计稿或系统错误弹窗冒充运行效果。推荐文件名和目录见 [截图目录说明](screenshots/README.md)。截图中请遮挡公网 IP、路由器序列号、MAC 地址、SSID 密码和其他凭据。

## 首次连接

1. 确认手机/电脑与路由器处于可互通的网络中，或先建立 VPN。
2. 在应用中添加路由器地址、用户名和密码。
3. 使用路由器当前启用的 LuCI/ubus 认证方式建立会话。
4. 连接成功后，仪表盘和各功能页面读取当前路由器数据。
5. 如果功能显示权限不足或不可用，检查对应 rpcd ACL、LuCI 组件和固件版本。

远程管理建议使用 WireGuard 等 VPN，不要把路由器管理接口直接暴露到公网。

## 高风险操作提示

- **网络配置：** 修改 WAN/LAN 地址、协议或 DNS 可能导致当前设备与路由器断开连接。建议先备份配置，并确保有备用访问方式。
- **防火墙：** 规则错误可能开放不必要的入口或阻断管理连接。修改前核对 zone、方向、协议和端口。
- **配置恢复：** 恢复操作可能覆盖当前配置并触发重启。请使用来自可信设备、适配当前固件的备份。
- **固件升级：** 只使用与设备型号、硬件版本和固件分支匹配的镜像。升级期间不要断电或拔网线；镜像校验不通过时不要尝试绕过保护。
- **WireGuard / SQM：** 只有在路由器安装并启用对应组件、且 ubus/UCI 权限允许时才能管理。

## 开发与测试

```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --reporter expanded
```

CI 覆盖 Flutter 分析与测试、Android APK/AAB、iOS Simulator、Windows/Linux/macOS 桌面包，以及 LuCI 主题 IPK 构建和安装/卸载脚本验证。自动化测试通过不等于已在每一种真实 OpenWrt 固件上完成端到端验证；首次部署请先在备用设备或可恢复环境测试。

## 安全原则

- 优先使用 HTTPS；不要为了自签名证书而全局关闭 TLS 校验。
- 路由器密码和会话标识应保存在平台安全存储中。
- 不要在日志、截图或问题反馈中泄露密码、Cookie 或 ubus session token。
- 通过 VPN 访问远程路由器，不要直接向公网开放管理端口。
- 运行时检测可选服务与权限，不把缺失数据伪装成真实状态。


## 当前验证状态

最新 CI 已通过 Flutter 静态分析与自动化测试，并完成 Android Release、未签名 iOS Simulator、Windows/Linux/macOS 桌面构建及 LuCI 主题 IPK 构建。**真实 OpenWrt 路由器端到端验收仍待现场测试**，请按[真实设备验收清单](REAL_DEVICE_TESTING.md)逐项验证。真实运行截图尚未提供，不会使用设计稿或模拟图代替；截图目录和命名规则见[截图说明](screenshots/README.md)。
