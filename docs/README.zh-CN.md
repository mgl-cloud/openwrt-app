# OpenWrt App 中文说明

> OpenWrt App 是面向 Android、iOS、Windows、Linux 与 macOS 的 Flutter 路由器管理客户端。应用直接连接路由器已有的 LuCI ubus/JSON-RPC 与 UCI 接口，不会在路由器上安装自定义守护进程或额外后台服务。

[English README](../README.md) · [架构说明](ARCHITECTURE.md) · [UI 设计说明](UI_DESIGN.md) · [OpenWrt RPC 说明](OPENWRT_RPC.md)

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

从仓库的 GitHub Actions 构建产物下载 Android Release APK，传到手机安装。首次安装时，Android 可能要求允许当前来源安装应用。

也可以在本地 Flutter 环境构建：

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

APK 输出位置：`build/app/outputs/flutter-apk/app-release.apk`。

### iOS

仓库 CI 会构建未签名的 iOS Simulator 产物，用于模拟器验证。安装到 iPhone 真机需要 Apple 开发者签名、证书和 provisioning profile；模拟器包不能直接安装到真机。

本地构建：

```bash
flutter pub get
flutter build ios --release
```

请在 Xcode 中配置正确的 Team、Bundle Identifier 和签名后再部署到真机。

## 首次连接

1. 确认手机与路由器处于可互通的网络中，或先建立 VPN。
2. 在应用中添加路由器地址、用户名和密码。
3. 使用路由器当前启用的 LuCI/ubus 认证方式建立会话。
4. 连接成功后，仪表盘和各功能页面读取当前路由器数据。
5. 如果功能显示权限不足或不可用，检查对应 rpcd ACL、LuCI 组件和固件版本。

远程管理建议使用 WireGuard 等 VPN，不要把路由器管理接口直接暴露到公网。

## 高风险操作提示

- **网络配置：** 修改 WAN/LAN 地址、协议或 DNS 可能导致当前手机与路由器断开连接。建议先备份配置，并确保有备用访问方式。
- **防火墙：** 规则错误可能开放不必要的入口或阻断管理连接。修改前核对 zone、方向、协议和端口。
- **配置恢复：** 恢复操作可能覆盖当前配置并触发重启。请使用来自可信设备、适配当前固件的备份。
- **固件升级：** 只使用与设备型号、硬件版本和固件分支匹配的镜像。升级期间不要断电或拔网线；镜像校验不通过时不要尝试绕过保护。
- **WireGuard / SQM：** 只有在路由器安装并启用对应组件、且 ubus/UCI 权限允许时才能管理。

## 桌面端构建

桌面端复用同一 Flutter/Dart 业务层：

~~~bash
flutter create --platforms=windows,linux,macos --org com.mglcloud --project-name openwrt_app .
flutter pub get
flutter run -d linux
flutter build linux --release
flutter build windows --release
flutter build macos --release --no-codesign
~~~

Windows 需要 Visual Studio 的 C++ 桌面开发工作负载；Linux 需要 GTK 3、Clang、CMake、Ninja；macOS 需要 Xcode。GitHub Actions 会分别构建三个桌面目标并保存产物。

## LuCI 主题 IPK

仓库内的 packages/luci-theme-openwrt-app 是独立 LuCI 主题包，只替换主题外观，继续使用 LuCI 原有菜单、页面、表单、权限和 RPC。它不安装额外守护进程或管理后端。

~~~bash
bash scripts/build-luci-theme-ipk.sh
bash scripts/test-luci-theme-ipk.sh dist/luci-theme-openwrt-app_0.1.0-1_all.ipk
~~~

IPK 用于 opkg 软件包管理的 OpenWrt 版本。安装后可在 LuCI 外观设置中切换；卸载时若当前正在使用该主题，会恢复 Bootstrap 默认主题。具体安装步骤见主题包目录中的 README。

## 开发与测试

```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --reporter expanded
flutter build apk --release
```

CI 还会构建 iOS Simulator 版本。自动化测试和平台构建通过不等于已经在每一种真实 OpenWrt 固件上完成端到端验证；首次部署请先在备用设备或可恢复环境测试。

## 项目结构与设计

- [架构说明](ARCHITECTURE.md)
- [UI 设计说明](UI_DESIGN.md)
- [OpenWrt RPC 说明](OPENWRT_RPC.md)
- [CI/CD 说明](CI_CD.md)

## 安全原则

- 优先使用 HTTPS；不要为了自签名证书而全局关闭 TLS 校验。
- 路由器密码和会话标识应保存在平台安全存储中。
- 不要在日志、截图或问题反馈中泄露密码、Cookie 或 ubus session token。
- 通过 VPN 访问远程路由器，不要直接向公网开放管理端口。
- 运行时检测可选服务与权限，不把缺失数据伪装成真实状态。
