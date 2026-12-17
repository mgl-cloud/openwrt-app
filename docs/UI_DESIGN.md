# UI design reference

The supplied Stitch archive is a visual reference, not a binding product specification.

## Design system to retain

- Design name: WrtPulse
- Default accent: Emerald Jade `#047857` (dark-mode accent `#34D399`); Sapphire, Amber, Violet and Coral remain selectable in the app
- Light-first surfaces with a complete dark theme
- Material 3 component behavior
- 4px/8px spacing rhythm; 16px page gutters
- 20px primary card corners; 12px metric tile corners; pill controls
- Tonal surfaces and subtle borders instead of heavy shadows
- Monospace typography for IP addresses, MAC addresses, interface names and throughput
- Calm, technically precise copy and sentence-case labels

The HTML reference names Space Grotesk, Instrument Sans and Space Mono. Until font files and licenses are deliberately added, use platform sans-serif and monospace fallbacks; do not make the app depend on remote font loading.

## Screen references reviewed

- Router status dashboard (English, Spanish and Chinese)
- Connected devices
- Wi-Fi management
- System and theme settings
- Theme appearance
- Router login
- Account and password
- WAN speed test

## Product corrections

1. All telemetry, device counts, IP addresses, radio settings and firmware versions must be sourced from the active router. Never ship the sample values from the HTML as live values.
2. Optional modules (WireGuard, SQM, temperature, speed-test service) are capability-gated.
3. Device inventory may combine DHCP lease information and wireless association information. The UI should communicate the source and avoid claiming that every discovered device is currently reachable.
4. Separate app appearance preferences from router system settings.
5. Changing the router administrator password is a high-impact operation and must clearly explain whether the router's LuCI and SSH credentials are affected. Do not assume they are always the same.
6. A WAN speed test requires a defined test implementation and external service. It is not a standard ubus capability; keep it out of the first milestone.
7. Use clear loading, empty, stale-data, permission-denied and unsupported states.

## Navigation proposal

Bottom navigation:
- Status
- Devices
- Wi-Fi
- System

Router selection and app settings live in the app bar / settings entry. Detail screens use normal back navigation.

## Shared design tokens

The source of truth is design/tokens.json. scripts/generate_design_tokens.py generates the Flutter constants and LuCI CSS custom properties from the same token file. Keep color, typography, spacing and radius changes in that source rather than maintaining unrelated platform palettes.

The LuCI theme uses the same accent, surface, border and radius tokens while retaining stock LuCI components and interaction patterns.

## Localization

Use Flutter localization resources. The supplied Chinese dashboard is a useful terminology reference, but all screens should be localized consistently rather than mixing hard-coded Chinese and English strings.

