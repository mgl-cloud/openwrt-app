# WrtPulse design system

WrtPulse is the shared visual language for the Flutter clients and the LuCI theme. Flutter and LuCI keep their native rendering technologies; they share design tokens rather than sharing UI components or runtime code.

## Source of truth

- `design/tokens.json` owns typography, spacing, radii, surfaces and accent palettes.
- `scripts/generate_design_tokens.py` generates `lib/core/theme/design_tokens.dart` and the LuCI `tokens.css`.
- Run `python3 scripts/generate_design_tokens.py` after editing tokens, then commit both generated outputs with the source JSON.
- CI regenerates the outputs and fails if the committed files are stale.

## Visual language

- Default accent: Emerald Jade, `#047857` in light mode and `#34D399` in dark mode.
- Alternate accents: Sapphire, Amber, Violet and Coral.
- Graphite dark surfaces: `#0F1115`, `#171A21`, `#1E222B`, `#242934`.
- Porcelain light surfaces: `#F5F7FA`, `#FFFFFF`, `#F1F5F9`, `#E2E8F0`.
- Primary cards use 20px corners; controls use 14px; metric tiles use 12px; pills use fully rounded geometry.
- Page gutters use 16px and the spacing scale follows an approximately 4px rhythm.
- The font-family token is Plus Jakarta Sans. No remote font download is required; system sans-serif and monospace fallbacks remain available when the font is not bundled.
- IP addresses, MAC addresses, interface names and numeric telemetry use monospaced text with tabular figures.

## Flutter implementation

- `core/theme/theme_controller.dart` owns persisted system/light/dark mode and accent preferences.
- `core/theme/app_theme.dart` maps those preferences to Material 3 `ThemeData`.
- `core/design_system/wrt_components.dart` provides shared cards, section headers, status pills, metric cards and telemetry labels.
- Feature screens compose these primitives and use `Theme.of(context)`; avoid duplicating global color, typography and shape values in individual screens.
- Keep router RPC, credentials and persistence outside presentation components.

## LuCI implementation

- The theme package is under `packages/luci-theme-openwrt-app`.
- It reuses LuCI's stock Bootstrap template structure, menu JavaScript, forms, controllers, ACLs and RPC endpoints.
- CSS and generated token variables change presentation only. The package does not install a daemon, add permissions, replace LuCI pages or change router configuration outside registering/selecting the theme.
- Both light and dark modes must use the corresponding token values, including the light/dark Jade accent.
- Verify desktop and narrow-screen layouts without changing native LuCI interaction behavior.

## Change procedure

1. Edit `design/tokens.json` for shared color, spacing, typography or radius changes.
2. Regenerate both platform token files.
3. Update Flutter theme mappings or LuCI CSS only where a token needs a semantic mapping.
4. Add/update tests for persisted preferences or package-level CSS behavior.
5. Verify light and dark modes, plus mobile and desktop widths.
