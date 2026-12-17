#!/usr/bin/env python3
"""Generate Flutter and LuCI theme tokens from design/tokens.json."""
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
    lines = [
        "/* GENERATED FILE — edit design/tokens.json, then run the generator. */",
        ":root {",
        f"  --wrt-font-family: '{TOKENS['fontFamily']}', system-ui, sans-serif;",
    ]
    for group, suffix in (("radius", "px"), ("spacing", "px")):
        for key, value in TOKENS[group].items():
            lines.append(f"  --wrt-{group}-{key}: {value}{suffix};")
    for key, value in TOKENS["surfaces"].items():
        css_key = re.sub(r"(?<!^)(?=[A-Z])", "-", key).lower()
        lines.append(f"  --wrt-{css_key}: {value};")
    for name, colors in TOKENS["accents"].items():
        lines.append(f"  --wrt-accent-{name}: {colors['light']};")
        lines.append(f"  --wrt-accent-{name}-dark: {colors['dark']};")
    lines.extend([
        "  --wrt-accent: var(--wrt-accent-jade);",
        "  --wrt-accent-dark: var(--wrt-accent-jade-dark);",
        "}",
        "",
    ])
    return "\n".join(lines)


outputs = {
    ROOT / "lib/core/theme/design_tokens.dart": generate_dart(),
    ROOT / "packages/luci-theme-openwrt-app/htdocs/luci-static/openwrt-app/tokens.css": generate_css(),
}
for path, content in outputs.items():
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    print(f"generated {path.relative_to(ROOT)}")
