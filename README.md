# openwrt-app

[English](README.md) · [简体中文文档](docs/README.zh-CN.md) · [Real-device test checklist](docs/REAL_DEVICE_TESTING.md)

A cross-platform Flutter client for managing OpenWrt routers on Android, iOS, Windows, Linux and macOS.

## Current capabilities

The LuCI theme is packaged separately: CI provides a legacy IPK for opkg-based releases and a native OpenWrt 25.12 APK (apk-tools v3 format, built without an SDK) for apk-based releases. Never rename an IPK to `.apk`.

The app connects directly to an OpenWrt router through its existing ubus/JSON-RPC and UCI interfaces. It does not install a custom daemon or backend on the router.

- Router profiles, authenticated sessions and explicit disconnect
- System dashboard, resource status, interface state and DHCP renewal
- Connected devices from DHCP leases and active Wi-Fi associations, searchable inventory and static DHCP reservations
- DHCP server pool, lease duration and service enable/disable management
- Wi-Fi radio band, channel, channel width, SSID, encryption and password management
- Firewall rule and port-forward CRUD
- WAN/LAN DHCP, static IPv4, DNS and PPPoE configuration
- Live interface throughput sampling and five-minute history charts
- Hostname, timezone and NTP server configuration
- Configuration backup export, archive-content/path validation and restore
- Firmware upload, compatibility validation and sysupgrade
- Existing WireGuard interface up/down and SQM queue enable/disable

Optional OpenWrt packages and ubus permissions are detected at runtime. Some functions require the standard LuCI rpcd-mod-file access rules and the LuCI backup CGI endpoint. Firmware flashing is deliberately blocked when OpenWrt rejects the image; the app does not offer a force-flash bypass.

The file picker requires iOS 14 or newer. GitHub Actions builds Android APK/AAB, unsigned iOS Simulator, and Windows/Linux/macOS desktop bundles. The LuCI theme IPK is built as a separate artifact for opkg-based OpenWrt releases.

## Architecture

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) and [docs/UI_DESIGN.md](docs/UI_DESIGN.md).

## Development

Requires a current stable Flutter SDK.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## Desktop builds

Generate the native runner projects once, then run or build the selected desktop target:

~~~bash
flutter create --platforms=windows,linux,macos --org com.mglcloud --project-name openwrt_app .
flutter run -d linux
flutter build linux --release
flutter build windows --release
flutter build macos --release
~~~

Windows builds require Visual Studio with the Desktop development with C++ workload. Linux builds require GTK 3, Clang, CMake and Ninja. macOS builds require Xcode.

## LuCI theme package

The repository also contains packages/luci-theme-openwrt-app, a CSS-first LuCI theme package. It reuses the stock LuCI Bootstrap templates and menu behavior; it does not add a router daemon, custom backend, or new permissions. Build the apk package with scripts/build-luci-theme-apk.sh (needs apk-tools v3; scripts/install-apk-tools.sh builds it) and the opkg package with scripts/build-luci-theme-ipk.sh. Installation and removal instructions are in the package README.

## Security

- Prefer HTTPS for router connections.
- Store router credentials and session tokens in platform secure storage.
- Never log passwords, cookies, or ubus session tokens.
- Do not expose router administration endpoints directly to the public internet; use a VPN for remote access.
- Treat router capabilities as runtime-detected rather than assuming every OpenWrt build exposes the same services.


## LuCI theme package formats

Use the `.apk` artifact named `luci-theme-openwrt-app-apk-25.12` on OpenWrt 25.12 systems using `apk`. Use the `.ipk` artifact only on older `opkg`-based releases. The two formats are not interchangeable.

## Verification status

The latest CI run passed automated tests and builds for Android, unsigned iOS Simulator, Windows, Linux, macOS, and the LuCI theme IPK. Real-router end-to-end acceptance is still pending; see the [real-device test checklist](docs/REAL_DEVICE_TESTING.md). Genuine runtime screenshots are intentionally not fabricated; capture instructions are in [docs/screenshots](docs/screenshots/README.md).
