#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
PACKAGE_ARG="${1:-$ROOT/dist/luci-theme-openwrt-app*.apk}"
# Expand a caller-supplied glob without evaluating arbitrary shell text.
set -- $PACKAGE_ARG
[ "$#" -eq 1 ] || { echo "Expected exactly one APK package, got $#" >&2; exit 1; }
PACKAGE="$1"
[ -f "$PACKAGE" ] || { echo "APK package not found: $PACKAGE" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

# OpenWrt 25.12 uses apk-tools packages, not Debian-format IPK archives.
tar -tzf "$PACKAGE" > "$WORK/members"
grep -Eq '(^|/)\.PKGINFO$' "$WORK/members" || {
  echo "Missing .PKGINFO; this is not an OpenWrt apk-tools package." >&2
  exit 1
}
tar -xOzf "$PACKAGE" .PKGINFO > "$WORK/pkginfo" 2>/dev/null || \
  tar -xOzf "$PACKAGE" ./.PKGINFO > "$WORK/pkginfo"
grep -Eq '^pkgname = luci-theme-openwrt-app$' "$WORK/pkginfo"
grep -Eq '^arch = (noarch|all)$' "$WORK/pkginfo"

tar -xzf "$PACKAGE" -C "$WORK"
find "$WORK" -path '*/usr/share/ucode/luci/template/themes/openwrt-app/header.ut' -print -quit | grep -q .
find "$WORK" -path '*/usr/share/ucode/luci/template/themes/openwrt-app/footer.ut' -print -quit | grep -q .
find "$WORK" -path '*/www/luci-static/openwrt-app/cascade.css' -print -quit | grep -q .
find "$WORK" -path '*/www/luci-static/openwrt-app/tokens.css' -print -quit | grep -q .
find "$WORK" -path '*/etc/uci-defaults/99-luci-theme-openwrt-app' -print -quit | grep -q .

echo "OpenWrt apk-tools package metadata and theme payload checks passed."
