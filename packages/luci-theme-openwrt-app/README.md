# luci-theme-openwrt-app

**Obsidian Signal** is the visual theme for the existing OpenWrt LuCI interface. It is a presentation-layer package: upstream LuCI controllers, menu definitions, forms, ACLs, ubus RPC calls, UCI configuration behavior and save/apply workflows remain responsible for all router operations.

The visual source of truth is the supplied Obsidian Signal design system:
- Dark Graphite and Light Porcelain palettes, with system preference support.
- Emerald Jade connectivity and primary-action accents; amber telemetry cues.
- Plus Jakarta Sans for interface typography and JetBrains Mono for network identifiers and telemetry.
- 240px desktop navigation rail and responsive mobile bottom navigation.
- Borderless tonal surfaces, 16–20px cards, 12px controls and a 4px/8px spacing rhythm.

The theme does not install a router-side daemon, replace LuCI with a separate dashboard, or change network/security configuration.

## Build and verify

From the repository root:

```sh
python3 scripts/generate_design_tokens.py
bash scripts/build-luci-theme-ipk.sh
bash scripts/test-luci-theme-ipk.sh
```

For OpenWrt 25.12+ (apk-tools v3 / ADB format):

```sh
export APK_BIN="$(scripts/install-apk-tools.sh)"
bash scripts/build-luci-theme-apk.sh
bash scripts/test-luci-theme-apk.sh
```

For SDK/buildroot builds, copy `packages/luci-theme-openwrt-app` into the LuCI feed and compile it with the SDK matching the router's OpenWrt release and target.

## Install

For opkg-based releases:

```sh
opkg install /tmp/luci-theme-openwrt-app_0.1.0-1_all.ipk
```

For OpenWrt 25.12+ test builds:

```sh
apk add --allow-untrusted /tmp/luci-theme-openwrt-app-0.1.0-r1.apk
```

The package registers and activates **OpenWrt App**. The package continues to depend on `luci-theme-bootstrap` for LuCI's upstream base assets and compatibility layer.

## Theme selection and removal

Use LuCI → System → System → Language and Style to select OpenWrt App or another installed theme. Removing this package restores Bootstrap if OpenWrt App is currently active; another active theme is left untouched.

## Fonts and offline operation

Plus Jakarta Sans and JetBrains Mono are requested from Google Fonts, matching the supplied HTML design references. System font fallbacks are included; if the router/browser has no external connectivity, the theme remains usable with local fallback fonts.

## Compatibility boundary

This package changes the LuCI presentation only. Every existing LuCI page remains rendered by its upstream controller and view. Visual differences between individual pages may remain where upstream pages use specialized widgets or third-party styles; those are handled as compatibility work without replacing their underlying behavior.
