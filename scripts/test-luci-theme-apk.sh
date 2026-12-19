#!/usr/bin/env bash
# Verify a luci-theme-openwrt-app apk (apk-tools v3 / ADB format, OpenWrt 25.12+).
#
# Usage: APK_BIN=/path/to/apk scripts/test-luci-theme-apk.sh [package.apk]
#
# Checks: apk integrity, metadata, lifecycle scripts, payload contents, and an
# install/upgrade/remove run of the real scripts inside a throw-away chroot
# (needs root or passwordless sudo; skipped with a notice otherwise).
# Set OPENWRT_FUNCTIONS_SH=/path/to/openwrt/lib/functions.sh to use OpenWrt's
# own implementation instead of the built-in minimal stand-in.
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
APK_BIN="${APK_BIN:-apk}"
shopt -s nullglob
if [ "$#" -ge 1 ]; then PKG="$1"; else
  cands=("$ROOT"/dist/luci-theme-openwrt-app-*.apk)
  [ "${#cands[@]}" -eq 1 ] || { echo "Expected exactly one apk in dist/, found ${#cands[@]}" >&2; exit 1; }
  PKG="${cands[0]}"
fi
[ -f "$PKG" ] || { echo "Package not found: $PKG" >&2; exit 1; }
"$APK_BIN" --version | grep -q 'apk-tools 3\.' || { echo "apk-tools v3 required" >&2; exit 1; }

WORK="$(mktemp -d)"
SUDO=""
cleanup() { if [ "$SUDO" = "skip" ]; then SUDO=""; fi; $SUDO rm -rf "$WORK"; }
[ -n "${KEEP:-}" ] || trap cleanup EXIT HUP INT TERM
fail() { echo "FAIL: $*" >&2; exit 1; }
ok()   { echo "ok   - $*"; }

# 1. Format + integrity. An IPK or tarball renamed to .apk fails here.
[ "$(head -c 3 "$PKG")" = "ADB" ] || fail "not an apk-tools v3 (ADB) package: $PKG"
"$APK_BIN" --allow-untrusted verify "$PKG" >/dev/null 2>&1 || fail "apk verify failed"
ok "ADB format and integrity"

# 2. Metadata and scripts.
"$APK_BIN" adbdump --format json "$PKG" > "$WORK/pkg.json"
python3 - "$WORK/pkg.json" "$WORK" <<'PY'
import json, re, sys, os
d = json.load(open(sys.argv[1])); work = sys.argv[2]
i = d["info"]
def need(c, m):
    if not c: print("FAIL:", m, file=sys.stderr); sys.exit(1)
need(i["name"] == "luci-theme-openwrt-app", "name")
need(i["arch"] == "noarch", f"arch must be noarch, got {i['arch']}")
need(re.fullmatch(r"\d+(\.\d+)*-r\d+", i["version"]), f"version format: {i['version']}")
need({"luci-base", "luci-theme-bootstrap"} <= set(i.get("depends", [])), "depends")
s = d.get("scripts", {})
for k in ("post-install", "post-upgrade", "pre-deinstall", "post-deinstall"):
    need(k in s, f"missing script {k}")
    p = os.path.join(work, k); open(p, "w").write(s[k])
print("ok   - metadata:", i["name"], i["version"], i["arch"], "depends", ",".join(i["depends"]))
PY
for s in post-install post-upgrade pre-deinstall post-deinstall; do sh -n "$WORK/$s"; done
ok "lifecycle scripts present and syntactically valid"

# 3. Payload.
PAYLOAD="$WORK/payload"; mkdir "$PAYLOAD"
"$APK_BIN" extract --allow-untrusted --destination "$PAYLOAD" "$PKG" >/dev/null
for f in usr/share/ucode/luci/template/themes/openwrt-app/header.ut \
         usr/share/ucode/luci/template/themes/openwrt-app/footer.ut \
         www/luci-static/openwrt-app/cascade.css \
         www/luci-static/openwrt-app/tokens.css \
         www/luci-static/openwrt-app/mobile.css \
         etc/uci-defaults/99-luci-theme-openwrt-app \
         lib/apk/packages/luci-theme-openwrt-app.list; do
  [ -f "$PAYLOAD/$f" ] || fail "missing payload file: /$f"
done
[ -x "$PAYLOAD/etc/uci-defaults/99-luci-theme-openwrt-app" ] || fail "uci-defaults script not executable"
grep -qx '/etc/uci-defaults/99-luci-theme-openwrt-app' "$PAYLOAD/lib/apk/packages/luci-theme-openwrt-app.list" \
  || fail "file list does not contain the uci-defaults script (default_postinst would not run it)"
css="$PAYLOAD/www/luci-static/openwrt-app/cascade.css"
tokens="$PAYLOAD/www/luci-static/openwrt-app/tokens.css"
grep -Fq '/luci-static/openwrt-app/tokens.css' "$css" || fail "design tokens stylesheet is not loaded"
grep -Fq ':root[data-darkmode="true"]' "$tokens" || fail "dark-mode token set missing"
grep -Fq -- '--os-background: #141820;' "$tokens" || fail "Obsidian Signal dark surface token missing"
grep -Fq -- '--os-primary: #34D399;' "$tokens" || fail "Obsidian Signal dark jade token missing"
ok "payload files, uci-defaults registration, dark-mode tokens"

# 4. Lifecycle in a chroot (the on-device code path: IPKG_INSTROOT unset).
if [ "$(id -u)" -ne 0 ]; then SUDO="sudo -n"; $SUDO true 2>/dev/null || SUDO="skip"; fi
if [ "$SUDO" = "skip" ] || ! command -v chroot >/dev/null; then
  echo "SKIP - lifecycle test needs root or passwordless sudo, plus chroot"; exit 0
fi

R="$WORK/chroot"
mkdir -p "$R"/{bin,lib,lib64,usr/lib,tmp,etc,usr/bin}
copybin() {   # copy a binary plus every shared object (and the loader) it needs
  local src; src="$(command -v "$1")"; cp -L "$src" "$R/bin/$1"
  ldd "$src" 2>/dev/null | grep -o '/[^ ]*' | grep -v '^/proc' | sort -u | while read -r l; do
    [ -f "$l" ] || continue; mkdir -p "$R$(dirname "$l")"; cp -L "$l" "$R$l"; done
}
for b in sh grep rm mkdir dirname basename cat sed tr cut mv touch tail; do copybin "$b"; done
cp -a "$PAYLOAD/." "$R/"
mkdir -p "$R/dev"; $SUDO mknod -m 666 "$R/dev/null" c 1 3

# Fake uci: key=value store, enough for set/get/delete/commit.
cat > "$R/bin/uci" <<'UCI'
#!/bin/sh
DB=/tmp/uci.db; touch $DB
[ "$1" = "-q" ] && shift
cmd="$1"; shift
case "$cmd" in
  set)    k="${1%%=*}"; v="${1#*=}"; v="${v#\'}"; v="${v%\'}"; grep -v "^$k=" $DB > $DB.n; echo "$k=$v" >> $DB.n; mv $DB.n $DB ;;
  get)    v="$(grep "^$1=" $DB | tail -n1 | cut -d= -f2-)"; [ -n "$v" ] && echo "$v" || exit 1 ;;
  delete) grep -v "^$1=" $DB > $DB.n; mv $DB.n $DB ;;
  commit) : ;;
esac
UCI
chmod +x "$R/bin/uci"

if [ -n "${OPENWRT_FUNCTIONS_SH:-}" ]; then
  cp "$OPENWRT_FUNCTIONS_SH" "$R/lib/functions.sh"; echo "(using OpenWrt functions.sh)"
else
  cat > "$R/lib/functions.sh" <<'FN'
add_group_and_user() { :; }
default_prerm() { :; }
default_postinst() {
  local filelist="/lib/apk/packages/${pkgname}.list" i
  for i in $(grep -s "^/etc/uci-defaults/" "$filelist"); do
    ( [ -f "$i" ] && cd "$(dirname "$i")" && . "$i" ) && rm -f "$i"
  done
}
FN
fi

run() { $SUDO chroot "$R" /bin/sh "/tmp/$1" "0.1.0-r1"; }
uget() { $SUDO chroot "$R" /bin/uci -q get "$1" 2>/dev/null || true; }
for s in post-install post-upgrade pre-deinstall post-deinstall; do
  $SUDO cp "$WORK/$s" "$R/tmp/$s"; done

run post-install
[ "$(uget luci.main.mediaurlbase)" = "/luci-static/openwrt-app" ] || fail "post-install did not activate the theme"
[ "$(uget luci.themes.OpenWrtApp)" = "/luci-static/openwrt-app" ] || fail "post-install did not register the theme"
[ ! -e "$R/etc/uci-defaults/99-luci-theme-openwrt-app" ] || fail "uci-defaults script was not consumed"
ok "post-install registers and activates the theme"

$SUDO chroot "$R" /bin/uci set luci.main.mediaurlbase=/luci-static/argon
run pre-deinstall
[ "$(uget luci.main.mediaurlbase)" = "/luci-static/argon" ] || fail "pre-deinstall touched another active theme"
ok "pre-deinstall leaves a different active theme alone"

$SUDO chroot "$R" /bin/uci set luci.main.mediaurlbase=/luci-static/openwrt-app
run pre-deinstall
[ "$(uget luci.main.mediaurlbase)" = "/luci-static/bootstrap" ] || fail "pre-deinstall did not fall back to bootstrap (apk passes a version as \$1, not 'remove')"
run post-deinstall
[ -z "$(uget luci.themes.OpenWrtApp)" ] || fail "post-deinstall left the theme registered"
ok "removal falls back to Bootstrap and unregisters the theme"

echo "All apk checks passed for $(basename "$PKG")"
