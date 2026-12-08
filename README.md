# openwrt-app

[English](README.md) · [简体中文文档](docs/README.zh-CN.md)

![OpenWrt App running on Android](docs/screenshots/router-manager.png)

<sub>Screenshot captured from the app running in an Android emulator; this is the real app UI, shown before connecting a router.</sub>

A cross-platform Flutter client for managing OpenWrt routers on Android and iOS.

## Current capabilities

The app connects directly to an OpenWrt router through its existing ubus/JSON-RPC and UCI interfaces. It does not install a custom daemon or backend on the router.

- Router profiles, authenticated sessions and explicit disconnect
- System dashboard, resource status, interface state and DHCP renewal
- Connected devices, searchable device list and static DHCP reservations
- Wi-Fi radio, SSID, encryption and password management
- Firewall rule and port-forward CRUD
- WAN/LAN DHCP, static IPv4, DNS and PPPoE configuration
- Live interface throughput sampling and five-minute history charts
- Hostname, timezone and NTP server configuration
- Configuration backup export and validated restore
- Firmware upload, compatibility validation and sysupgrade
- Existing WireGuard interface up/down and SQM queue enable/disable

Optional OpenWrt packages and ubus permissions are detected at runtime. Some functions require the standard LuCI rpcd-mod-file access rules and the LuCI backup CGI endpoint. Firmware flashing is deliberately blocked when OpenWrt rejects the image; the app does not offer a force-flash bypass.

The file picker requires iOS 14 or newer. Android release builds and unsigned iOS Simulator builds are produced by GitHub Actions.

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

## Security

- Prefer HTTPS for router connections.
- Store router credentials and session tokens in platform secure storage.
- Never log passwords, cookies, or ubus session tokens.
- Do not expose router administration endpoints directly to the public internet; use a VPN for remote access.
- Treat router capabilities as runtime-detected rather than assuming every OpenWrt build exposes the same services.
