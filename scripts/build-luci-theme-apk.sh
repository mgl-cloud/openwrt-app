#!/usr/bin/env bash
# Build luci-theme-openwrt-app as a native OpenWrt 25.12+ apk (apk-tools v3, ADB
# format) WITHOUT the OpenWrt SDK. The theme is static files only (CSS, ucode
# templates, a uci-defaults script), so no compilation is needed; the package is
# assembled with `apk mkpkg` using exactly the metadata OpenWrt's
# include/package-pack.mk generates for an `all` architecture package.
#
# Usage:
#   APK_BIN=/path/to/apk scripts/build-luci-theme-apk.sh [-o OUTDIR]
#
# Environment:
#   APK_BIN       apk-tools 3.x binary (default: `apk` from PATH)
#   PKG_VERSION   upstream version        (default: read from package Makefile, else 0.1.0)
#   PKG_RELEASE   package release number  (default: read from package Makefile, else 1)
#   SOURCE_DATE_EPOCH  reproducible build timestamp (default: last git commit)
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
SRC="$ROOT/packages/luci-theme-openwrt-app"
OUTDIR="$ROOT/dist"
while getopts "o:" opt; do
  case "$opt" in
    o) OUTDIR="$OPTARG" ;;
    *) echo "usage: $0 [-o outdir]" >&2; exit 2 ;;
  esac
done

NAME="luci-theme-openwrt-app"
APK_BIN="${APK_BIN:-apk}"
command -v "$APK_BIN" >/dev/null 2>&1 || [ -x "$APK_BIN" ] || {
  echo "apk-tools 3.x not found. Set APK_BIN, or see scripts/install-apk-tools.sh" >&2; exit 1; }
"$APK_BIN" --version | grep -q 'apk-tools 3\.' || {
  echo "apk-tools v3 is required (OpenWrt 25.12 uses the ADB format; Alpine/Debian apk 2.x cannot build it)." >&2
  "$APK_BIN" --version >&2 || true; exit 1; }

PKG_RELEASE="${PKG_RELEASE:-$(sed -n 's/^PKG_RELEASE:=//p' "$SRC/Makefile" | head -n1)}"
PKG_RELEASE="${PKG_RELEASE:-1}"
if [ -z "${PKG_VERSION:-}" ]; then
  PKG_VERSION="$(sed -n 's/^PKG_VERSION:=//p' "$SRC/Makefile" | head -n1)"
  PKG_VERSION="${PKG_VERSION:-0.1.0}"
fi
# apk version syntax: <ver>-r<release>  (OpenWrt: VERSION = PKG_VERSION-rPKG_RELEASE)
VERSION="${PKG_VERSION}-r${PKG_RELEASE}"

: "${SOURCE_DATE_EPOCH:=$(git -C "$ROOT" log -1 --format=%ct 2>/dev/null || date +%s)}"
export SOURCE_DATE_EPOCH

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT HUP INT TERM
IDIR="$WORK/root"        # package payload (what lands on the router)
ADIR="$WORK/scripts"     # apk lifecycle scripts

# ---- payload (same layout luci.mk produces for LUCI_TYPE:=theme) -----------
install -d "$IDIR/etc/uci-defaults" \
           "$IDIR/usr/share/ucode/luci/template/themes/openwrt-app" \
           "$IDIR/www/luci-static/openwrt-app" \
           "$IDIR/lib/apk/packages" "$ADIR"
install -m 0755 "$SRC/root/etc/uci-defaults/99-luci-theme-openwrt-app" "$IDIR/etc/uci-defaults/"
cp -R "$SRC/ucode/template/themes/openwrt-app/." "$IDIR/usr/share/ucode/luci/template/themes/openwrt-app/"
cp -R "$SRC/htdocs/luci-static/openwrt-app/."    "$IDIR/www/luci-static/openwrt-app/"
find "$IDIR" -type d -exec chmod 0755 {} +
find "$IDIR" -type f ! -path '*/etc/uci-defaults/*' -exec chmod 0644 {} +
find "$IDIR" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +

# apk's installed-file list, used by OpenWrt's default_postinst to find and run
# /etc/uci-defaults/* scripts that belong to this package.
( cd "$IDIR" && find . -type f,l -printf '/%P\n' | sort ) > "$WORK/pkg.list"
install -m 0644 "$WORK/pkg.list" "$IDIR/lib/apk/packages/$NAME.list"
touch -d "@$SOURCE_DATE_EPOCH" "$IDIR/lib/apk/packages/$NAME.list"

# ---- lifecycle scripts (mirror include/package-pack.mk for apk) -------------
# NOTE: apk passes the *version* as $1 to every script, never "remove"/"upgrade".
header() {
  echo '#!/bin/sh'
  echo '[ "${IPKG_NO_SCRIPT}" = "1" ] && exit 0'
  echo '[ -s "${IPKG_INSTROOT}/lib/functions.sh" ] || exit 0'
  echo '. ${IPKG_INSTROOT}/lib/functions.sh'
  echo 'export root="${IPKG_INSTROOT}"'
  echo "export pkgname=\"$NAME\""
}

{
  header
  echo 'add_group_and_user'
  echo 'default_postinst'     # runs + removes /etc/uci-defaults/99-luci-theme-openwrt-app
  cat <<'POST'
[ -n "${IPKG_INSTROOT}" ] && exit 0
rm -rf /tmp/luci-indexcache* /tmp/luci-modulecache 2>/dev/null
exit 0
POST
} > "$ADIR/post-install"

{ echo '#!/bin/sh'; echo 'export PKG_UPGRADE=1'; sed '/^\s*#!/d' "$ADIR/post-install"; } > "$ADIR/post-upgrade"

{
  header
  echo 'default_prerm'
  cat <<'PRE'
[ -n "${IPKG_INSTROOT}" ] && exit 0
# Only runs on real removal (apk uses pre-upgrade for upgrades): fall back to
# Bootstrap if our theme is the active one, so LuCI never points at a missing path.
current="$(uci -q get luci.main.mediaurlbase 2>/dev/null || true)"
if [ "$current" = "/luci-static/openwrt-app" ]; then
  uci -q set luci.main.mediaurlbase='/luci-static/bootstrap'
  uci -q commit luci
fi
exit 0
PRE
} > "$ADIR/pre-deinstall"

cat > "$ADIR/post-deinstall" <<'POSTRM'
#!/bin/sh
[ -n "${IPKG_INSTROOT}" ] && exit 0
uci -q delete luci.themes.OpenWrtApp
uci -q commit luci
rm -rf /tmp/luci-indexcache* /tmp/luci-modulecache 2>/dev/null
exit 0
POSTRM
chmod 0755 "$ADIR"/*
for s in "$ADIR"/*; do sh -n "$s"; done

# ---- build ------------------------------------------------------------------
mkdir -p "$OUTDIR"
OUT="$OUTDIR/$NAME-$VERSION.apk"
rm -f "$OUT"

"$APK_BIN" mkpkg \
  --info "name:$NAME" \
  --info "version:$VERSION" \
  --info "description:CSS-first OpenWrt App theme for the existing LuCI interface." \
  --info "arch:noarch" \
  --info "license:Apache-2.0" \
  --info "origin:feeds/openwrt_app/$NAME" \
  --info "url:https://github.com/mgl-cloud/openwrt-app" \
  --info "maintainer:mgl-cloud" \
  --info "depends:luci-base luci-theme-bootstrap" \
  --script "post-install:$ADIR/post-install" \
  --script "post-upgrade:$ADIR/post-upgrade" \
  --script "pre-deinstall:$ADIR/pre-deinstall" \
  --script "post-deinstall:$ADIR/post-deinstall" \
  --files "$IDIR" \
  --output "$OUT"

[ -s "$OUT" ] || { echo "apk was not produced" >&2; exit 1; }
echo "Built $OUT"
