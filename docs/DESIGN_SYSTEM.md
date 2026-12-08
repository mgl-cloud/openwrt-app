# WrtPulse UI architecture

This document defines the UI boundaries for the Obsidian Signal design system.

## Layering

- `core/theme/theme_controller.dart` owns persisted appearance preferences: system/light/dark mode and the selected accent palette. Feature screens must not read or write the storage key directly.
- `core/theme/app_theme.dart` maps the selected palette and brightness into Flutter `ThemeData`. This is the only place where global colors, typography, component shapes and navigation styling are defined.
- `core/design_system/wrt_components.dart` contains reusable presentation primitives such as cards, section headers, status pills, metric cards and monospaced telemetry labels.
- `features/**/presentation` owns page composition and user interaction. Screens should consume `Theme.of(context)` and the shared components rather than embedding global color values or duplicating card styles.
- `features/**/data` and `core/network` own OpenWrt RPC and persistence. UI redesigns must not move network calls or router credentials into visual components.

## Design tokens

The current palette follows Obsidian Signal:

- Graphite dark surfaces: `#0F1115`, `#171A21`, `#1E222B`, `#242934`.
- Porcelain light surfaces: `#F5F7FA`, `#FFFFFF`, `#F1F5F9`, `#E2E8F0`.
- Default accent: emerald jade (`#34D399` dark / `#047857` light).
- Alternate accents: sapphire, amber, violet and coral.
- Primary cards use 20px corners; inputs and nested controls use 14px; status pills and primary buttons use pill geometry.
- Interface names, IP addresses, MAC addresses and numeric telemetry use a monospaced font with tabular figures.

## Adding or changing a theme

1. Add a palette entry to `AppAccent` in `theme_controller.dart`.
2. Define its light and dark seed colors there.
3. Do not add palette-specific values to feature screens or reusable components.
4. Verify both brightness modes and the live preview in Theme & appearance.
5. Add preference mapping tests if the palette adds a persisted enum value.

## Screen implementation rules

- Prefer `WrtCard`, `WrtSectionHeader`, `WrtStatusPill`, `WrtMetricCard` and `WrtMonoText` over one-off visual implementations.
- Use `ColorScheme` roles for semantic colors. Avoid hard-coded colors in feature pages.
- Never invent telemetry. Show an unavailable/empty state when the router does not return a field.
- Keep presentation state local to the feature unless it is a cross-screen preference.
- Keep data models and RPC contracts independent from widgets so the visual layer can be replaced without rewriting router integration.
