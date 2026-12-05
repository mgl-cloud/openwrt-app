# openwrt-app

A cross-platform Flutter client for managing OpenWrt routers on Android and iOS.

## Project status

The repository is being initialized. The first milestone establishes the Flutter application shell, WrtPulse-inspired design tokens, and the feature-first architecture. Router data must come from the connected router; demo values must never be presented as live telemetry.

## Planned capabilities

- Router profiles and LuCI/ubus authentication
- System dashboard and interface status
- Connected devices
- Wi-Fi and wireless radio management
- Network, firewall, and traffic information
- System maintenance and firmware operations
- Optional integrations such as WireGuard and SQM when detected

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
