#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
if [ "$#" -gt 0 ]; then
  PACKAGE="$1"
else
  PACKAGE="$(ls "$ROOT"/dist/luci-theme-openwrt-app_*_all.ipk | head -n1)"
fi
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

[ -f "$PACKAGE" ] || { echo "Package not found: $PACKAGE" >&2; exit 1; }
ar t "$PACKAGE" > "$WORK/members"
grep -qx 'debian-binary' "$WORK/members"
grep -qx 'control.tar.gz' "$WORK/members"
grep -qx 'data.tar.gz' "$WORK/members"
[ "$(ar p "$PACKAGE" debian-binary)" = "2.0" ]

mkdir -p "$WORK/control" "$WORK/data"
ar p "$PACKAGE" control.tar.gz | tar -xz -C "$WORK/control"
ar p "$PACKAGE" data.tar.gz | tar -xz -C "$WORK/data"

grep -q '^Package: luci-theme-openwrt-app$' "$WORK/control/control"
grep -q '^Architecture: all$' "$WORK/control/control"
test -f "$WORK/data/usr/share/ucode/luci/template/themes/openwrt-app/header.ut"
test -f "$WORK/data/usr/share/ucode/luci/template/themes/openwrt-app/footer.ut"
test -f "$WORK/data/www/luci-static/openwrt-app/cascade.css"
test -f "$WORK/data/www/luci-static/openwrt-app/tokens.css"
test -f "$WORK/data/etc/uci-defaults/99-luci-theme-openwrt-app"

# Assert the Obsidian Signal token sheet is loaded and contains both palettes.
THEME_CSS="$WORK/data/www/luci-static/openwrt-app/cascade.css"
TOKENS_CSS="$WORK/data/www/luci-static/openwrt-app/tokens.css"
grep -Fq '/luci-static/openwrt-app/tokens.css' "$THEME_CSS"
grep -Fq ':root[data-darkmode="true"]' "$TOKENS_CSS"
grep -Fq -- '--os-background: #141820;' "$TOKENS_CSS"
grep -Fq -- '--os-primary: #34D399;' "$TOKENS_CSS"

sh -n "$WORK/control/postinst"
sh -n "$WORK/control/prerm"
sh -n "$WORK/control/postrm"
sh -n "$WORK/data/etc/uci-defaults/99-luci-theme-openwrt-app"

# Exercise install/remove lifecycle scripts with a fake UCI client.
mkdir -p "$WORK/fakebin"
cat > "$WORK/fakebin/uci" <<'UCI'
#!/bin/sh
[ "$1" = "-q" ] && shift
case "$1" in
  set)
    case "$2" in
      luci.main.mediaurlbase=*) printf '%s' "$(printf '%s' "$2" | cut -d= -f2-)" > "$UCI_STATE" ;;
    esac
    ;;
  get)
    [ "$2" = "luci.main.mediaurlbase" ] && cat "$UCI_STATE"
    ;;
  delete|commit)
    ;;
esac
UCI
chmod 755 "$WORK/fakebin/uci"
export UCI_STATE="$WORK/mediaurlbase"
export PATH="$WORK/fakebin:$PATH"
printf '%s' '/luci-static/bootstrap' > "$UCI_STATE"
sh "$WORK/control/postinst" configure
[ "$(cat "$UCI_STATE")" = "/luci-static/openwrt-app" ]
sh "$WORK/control/prerm" remove
[ "$(cat "$UCI_STATE")" = "/luci-static/bootstrap" ]
sh "$WORK/control/postrm" remove

echo "IPK structure, dark-mode tokens and theme install/remove lifecycle checks passed."
