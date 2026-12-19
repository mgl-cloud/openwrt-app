#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
PACKAGE_DIR="$ROOT/packages/luci-theme-openwrt-app"
NAME="luci-theme-openwrt-app"
PKG_VERSION="$(sed -n 's/^PKG_VERSION:=//p' "$PACKAGE_DIR/Makefile" | head -n1)"
PKG_RELEASE="$(sed -n 's/^PKG_RELEASE:=//p' "$PACKAGE_DIR/Makefile" | head -n1)"
VERSION="${PKG_VERSION:-0.1.0}-${PKG_RELEASE:-1}"
ARCH="all"
OUTPUT_DIR="$ROOT/dist"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

command -v ar >/dev/null 2>&1 || { echo "GNU ar is required (install binutils)." >&2; exit 1; }
command -v tar >/dev/null 2>&1 || { echo "tar is required." >&2; exit 1; }

mkdir -p "$WORK/control" "$WORK/data/etc/uci-defaults"
mkdir -p "$WORK/data/usr/share/ucode/luci/template/themes/openwrt-app"
mkdir -p "$WORK/data/www/luci-static/openwrt-app"

cp "$PACKAGE_DIR/ipkg/postinst" "$WORK/control/postinst"
cp "$PACKAGE_DIR/ipkg/prerm" "$WORK/control/prerm"
cp "$PACKAGE_DIR/ipkg/postrm" "$WORK/control/postrm"
cp "$PACKAGE_DIR/root/etc/uci-defaults/99-luci-theme-openwrt-app" "$WORK/data/etc/uci-defaults/"
cp -R "$PACKAGE_DIR/ucode/template/themes/openwrt-app/." "$WORK/data/usr/share/ucode/luci/template/themes/openwrt-app/"
cp -R "$PACKAGE_DIR/htdocs/luci-static/openwrt-app/." "$WORK/data/www/luci-static/openwrt-app/"

cat > "$WORK/control/control" <<EOF
Package: $NAME
Version: $VERSION
Depends: luci-base, luci-theme-bootstrap
Architecture: $ARCH
Section: luci
Priority: optional
Maintainer: mgl-cloud
Description: CSS-first WrtPulse theme for the existing LuCI interface.
EOF

chmod 755 "$WORK/control/postinst" "$WORK/control/prerm" "$WORK/control/postrm"
chmod 755 "$WORK/data/etc/uci-defaults/99-luci-theme-openwrt-app"

tar --sort=name --mtime='@0' --owner=0 --group=0 --numeric-owner \
  -czf "$WORK/control.tar.gz" -C "$WORK/control" .
tar --sort=name --mtime='@0' --owner=0 --group=0 --numeric-owner \
  -czf "$WORK/data.tar.gz" -C "$WORK/data" .

printf '2.0\n' > "$WORK/debian-binary"
mkdir -p "$OUTPUT_DIR"
OUTPUT="$OUTPUT_DIR/${NAME}_${VERSION}_${ARCH}.ipk"
rm -f "$OUTPUT"
(cd "$WORK" && ar rD "$OUTPUT" debian-binary control.tar.gz data.tar.gz >/dev/null)
echo "Built $OUTPUT"
