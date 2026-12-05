# Architecture

## Direction

Use a feature-first, layered Flutter architecture. UI widgets depend on application providers/controllers; feature logic depends on repository contracts; data sources implement those contracts. The UI must not call Dio or ubus directly.

## Layers

- **Presentation**: screens, reusable widgets, navigation, Riverpod providers.
- **Application**: use cases and orchestration for router operations.
- **Domain**: entities, value objects, repository contracts, capability definitions.
- **Data**: DTOs, repository implementations, OpenWrt RPC data sources.
- **Core**: HTTP transport, error mapping, secure storage, logging, theme, localization.

## OpenWrt integration

The initial integration target is the LuCI ubus endpoint, commonly `/ubus`, using JSON-RPC 2.0. Authentication is performed through the router's session login method and subsequent calls carry the returned session identifier in the ubus envelope.

Do not hard-code a universal method list. Discover or probe supported ubus objects and methods, and handle ACL denial, missing packages, and firmware differences as normal capability states.

Keep transport concerns separate:

1. `UbusTransport`: HTTP request/response and JSON envelope.
2. `UbusSessionManager`: login, expiry, renewal/re-authentication, logout.
3. Feature data sources: system, network, wireless, DHCP, firewall.
4. Repositories: map router-specific payloads into stable app domain models.

## Router profiles and security

A router profile contains a display name, base URL, username, and connection preferences. Passwords and session identifiers belong in platform secure storage, not ordinary preferences or source control. Do not disable TLS validation globally. If self-signed certificates need support, design an explicit, user-confirmed trust flow.

## Runtime capability detection

Optional services such as WireGuard, SQM, temperature sensors, and speed-test helpers are not guaranteed by OpenWrt itself. The app must detect availability and present unsupported/unavailable states rather than fabricated values.

## Initial feature boundaries

- router: profiles and connection lifecycle
- authentication: LuCI login and session state
- dashboard: system summary and interface telemetry
- devices: DHCP leases and wireless associations
- wireless: radios, SSIDs, encryption and status
- network: interfaces, addresses and routes
- firewall: rules and forwards, subject to ACLs
- traffic: counters and optional historical collection
- system: board, release, uptime, storage, reboot and upgrade
- settings: app appearance, localization and diagnostics
