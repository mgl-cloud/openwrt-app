#!/usr/bin/env python3
"""Generate Flutter and LuCI tokens from the shared Obsidian Signal source."""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOKENS = json.loads((ROOT / "design/tokens.json").read_text(encoding="utf-8"))


def dart_color(value: str) -> str:
    return "0xFF" + value.lstrip("#").upper()


def generate_dart() -> str:
    lines = [
        "// GENERATED FILE — edit design/tokens.json, then run the generator.",
        "abstract final class DesignTokens {",
        f"  static const String fontFamily = {TOKENS['fontFamily']!r};",
        f"  static const String monoFontFamily = {TOKENS.get('monoFontFamily', 'monospace')!r};",
    ]
    for group in ("radius", "spacing"):
        for key, value in TOKENS[group].items():
            name = "radius" + key.title() if group == "radius" else key + "Spacing"
            lines.append(f"  static const double {name} = {float(value):.1f};")
    for key, value in TOKENS["surfaces"].items():
        lines.append(f"  static const int {key} = {dart_color(value)};")
    for name, colors in TOKENS["accents"].items():
        lines.append(f"  static const int {name}Light = {dart_color(colors['light'])};")
        lines.append(f"  static const int {name}Dark = {dart_color(colors['dark'])};")
    lines.extend(["}", ""])
    return "\n".join(lines)


def generate_css() -> str:
    s = TOKENS["surfaces"]
    jade = TOKENS["accents"]["jade"]
    lines = [
        "/* GENERATED FILE — edit design/tokens.json, then run the generator. */",
        ":root {",
        '  color-scheme: light;',
        f'  --os-font: "{TOKENS["fontFamily"]}", system-ui, sans-serif;',
        f'  --os-mono: "{TOKENS.get("monoFontFamily", "monospace")}", monospace;',
        f'  --os-radius-sm: 8px;',
        f'  --os-radius-md: {TOKENS["radius"]["control"]}px;',
        f'  --os-radius-lg: 16px;',
        f'  --os-radius-xl: {TOKENS["radius"]["card"]}px;',
        f'  --os-radius-full: {TOKENS["radius"]["pill"]}px;',
        f'  --os-page-gutter: {TOKENS["spacing"]["page"]}px;',
        f'  --os-section-gap: {TOKENS["spacing"]["section"]}px;',
        f'  --os-card-gap: 16px;',
        f'  --os-card-padding: {TOKENS["spacing"]["card"]}px;',
        '  --os-sidebar-width: 240px;',
        '  --os-motion-fast: 120ms ease-out;',
        '  --os-motion-enter: 240ms cubic-bezier(.2, 0, 0, 1);',
        f'  --os-primary: {jade["light"]};',
        '  --os-on-primary: #FFFFFF;',
        '  --os-secondary: #0F766E;',
        '  --os-tertiary: #B45309;',
        '  --os-error: #B91C1C;',
        f'  --os-background: {s["surfaceLight"]};',
        f'  --os-surface: {s["surfaceLight"]};',
        f'  --os-surface-dim: {s["surfaceLightDim"]};',
        f'  --os-surface-bright: {s["surfaceLightBright"]};',
        f'  --os-card: {s["surfaceLightLowest"]};',
        f'  --os-surface-low: {s["surfaceLightLow"]};',
        f'  --os-surface-mid: {s["surfaceLightContainer"]};',
        f'  --os-surface-high: {s["surfaceLightHigh"]};',
        f'  --os-text: {s["textLight"]};',
        f'  --os-muted: {s["mutedLight"]};',
        f'  --os-outline-variant: {s["borderLight"]};',
        f'  --os-success: {jade["light"]};',
        '  --os-warning: #B45309;',
        '  --os-danger: #B91C1C;',
        '  --os-accent-soft: #D1FAE5;',
        '  --wrt-font-family: var(--os-font);',
        '  --wrt-radius-card: var(--os-radius-xl);',
        '  --wrt-radius-control: var(--os-radius-md);',
        '  --wrt-radius-metric: var(--os-radius-md);',
        '  --wrt-radius-pill: var(--os-radius-full);',
        '  --wrt-accent-jade: #047857;',
        '  --wrt-accent-jade-dark: #34D399;',
        '  --wrt-accent: var(--os-primary);',
        '  --wrt-accent-dark: var(--os-secondary);',
        '}',
        '',
        ':root[data-darkmode="true"] {',
        '  color-scheme: dark;',
        f'  --os-primary: {jade["dark"]};',
        '  --os-on-primary: #022C22;',
        '  --os-secondary: #34D399;',
        '  --os-tertiary: #FBBF24;',
        '  --os-error: #FCA5A5;',
        f'  --os-background: {s["surfaceDark"]};',
        f'  --os-surface: {s["surfaceDark"]};',
        f'  --os-surface-dim: {s["surfaceDarkDim"]};',
        f'  --os-surface-bright: {s["surfaceDarkBright"]};',
        f'  --os-card: {s["surfaceDarkLowest"]};',
        f'  --os-surface-low: {s["surfaceDarkLow"]};',
        f'  --os-surface-mid: {s["surfaceDarkContainer"]};',
        f'  --os-surface-high: {s["surfaceDarkHigh"]};',
        f'  --os-text: {s["textDark"]};',
        f'  --os-muted: {s["mutedDark"]};',
        f'  --os-outline-variant: {s["borderDark"]};',
        f'  --os-success: {jade["dark"]};',
        '  --os-warning: #FBBF24;',
        '  --os-danger: #FCA5A5;',
        '  --os-accent-soft: #064E3B;',
        '  --wrt-accent: var(--wrt-accent-jade-dark);',
        '  --wrt-accent-dark: var(--wrt-accent-jade);',
        '}',
        '',
    ]
    return "\n".join(lines)


outputs = {
    ROOT / "lib/core/theme/design_tokens.dart": generate_dart(),
    ROOT / "packages/luci-theme-openwrt-app/htdocs/luci-static/openwrt-app/tokens.css": generate_css(),
}
for path, content in outputs.items():
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    print(f"generated {path.relative_to(ROOT)}")
