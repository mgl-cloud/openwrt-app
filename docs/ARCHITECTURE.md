# Architecture

## Direction

Use feature-first, layered architecture. Presentation depends on application services; application depends on domain contracts; data implementations depend on the core transport. Screens and feature data sources must never construct HTTP URLs or call Dio directly.

## Layers

- **Presentation**: screens, reusable widgets, navigation, Riverpod providers.
- **Application**: use cases and orchestration.
- **Domain**: entities, value objects, repository contracts, capability definitions.
- **Data**: DTOs, repository implementations, feature-specific RPC data sources.
- **Core**: endpoint configuration, HTTP transport, RPC protocol adapters, session management, error mapping, secure storage, logging, theme and localization.

## API boundary and change isolation

The app uses ports-and-adapters (hexagonal) boundaries for router communication:

1. Feature repositories depend on domain-facing repository contracts.
2. Feature data sources depend on a single `RouterRpcClient` contract, never on Dio or URL strings.
3. The OpenWrt adapter implements that contract using ubus JSON-RPC.
4. `UbusEndpointConfig` is the sole owner of the default RPC path and URL resolution.
5. The JSON-RPC envelope, ubus status mapping, and endpoint path live in the adapter layer.
6. Router-specific object/method names and payload DTOs live in feature data sources, not UI widgets.

A future firmware/API change should be handled by adding or replacing an adapter/profile and mapping its payloads into stable domain models. It should not require changing screens or every feature. Keep firmware-specific differences behind capability detection and adapter selection.

## OpenWrt integration

The initial adapter targets LuCI ubus over JSON-RPC 2.0. The default path is configured centrally and may be overridden per router profile. Do not assume every installation exposes identical methods, packages, ACLs, or response fields.

Keep these concerns separate:

- endpoint resolution and HTTP transport
- RPC protocol encoding/decoding
- authentication and session lifecycle
- feature data sources (system, network, wireless, DHCP, firewall)
- repositories mapping router payloads into stable app domain models

## Desktop and LuCI theme boundary

The same Flutter application, domain models, feature data sources and RouterRpcClient adapter are used by Android, iOS, Windows, Linux and macOS. Platform-specific storage and file selection remain behind Flutter plugins; desktop builds must not introduce a second router API or a router-side service.

The LuCI theme is a separate package inside this repository and uses LuCI's native ucode template and static-asset conventions. It reuses the stock Bootstrap theme templates and menu JavaScript, with a CSS token layer for visual alignment. It must not replace LuCI controllers, pages, ACLs, UCI behavior or ubus RPC endpoints.

## Router profiles and security

A router profile contains a display name, base URL, endpoint profile, username, and connection preferences. Passwords and session identifiers belong in platform secure storage, not ordinary preferences or source control. Do not disable TLS validation globally. If self-signed certificates need support, design an explicit, user-confirmed trust flow.

## Runtime capability detection

Optional services such as WireGuard, SQM, temperature sensors, and speed-test helpers are not guaranteed by OpenWrt itself. Detect availability and present unsupported/unavailable states rather than fabricated values.

## Initial feature boundaries

- router: profiles and connection lifecycle
- authentication: login and session state
- dashboard: system summary and interface telemetry
- devices: DHCP leases and wireless associations
- wireless: radios, SSIDs, encryption and status
- network: interfaces, addresses and routes
- firewall: rules and forwards, subject to ACLs
- traffic: counters and optional historical collection
- system: board, release, uptime, storage, reboot and upgrade
- settings: app appearance, localization and diagnostics
