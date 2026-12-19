#!/usr/bin/env bash
# Build apk-tools 3.0.5 -- the exact revision OpenWrt 25.12.6 ships in
# package/system/apk -- and print the path of the resulting `apk` binary on stdout.
# All progress output goes to stderr, so this works as:
#   export APK_BIN="$(scripts/install-apk-tools.sh)"
#
# Why: OpenWrt 25.12 packages use apk-tools v3 (ADB format). Alpine/Debian/Ubuntu
# ship apk 2.x, which can neither build nor read them. OpenWrt's upstream is on
# gitlab.alpinelinux.org; the official GitHub mirror carries the same commits.
#
# Build dependencies (Debian/Ubuntu): meson ninja-build pkg-config gcc
#                                      libssl-dev zlib1g-dev libzstd-dev
set -euo pipefail

REV="${APK_TOOLS_REV:-b5a31c0d865342ad80be10d68f1bb3d3ad9b0866}"   # v3.0.5
REPO="${APK_TOOLS_REPO:-https://github.com/alpinelinux/apk-tools.git}"
PREFIX="${APK_TOOLS_PREFIX:-${XDG_CACHE_HOME:-$HOME/.cache}/apk-tools-${REV:0:8}}"
log() { echo "[install-apk-tools] $*" >&2; }

if [ -x "$PREFIX/bin/apk" ] && "$PREFIX/bin/apk" --version 2>/dev/null | grep -q 'apk-tools 3\.'; then
  log "using cached $PREFIX/bin/apk"; echo "$PREFIX/bin/apk"; exit 0
fi

for t in git meson ninja pkg-config cc; do
  command -v "$t" >/dev/null 2>&1 || { log "missing build tool: $t"; exit 1; }
done
for l in libcrypto zlib libzstd; do
  pkg-config --exists "$l" || { log "missing development package for $l (libssl-dev zlib1g-dev libzstd-dev)"; exit 1; }
done

SRC="$(mktemp -d)"; trap 'rm -rf "$SRC"' EXIT
log "fetching apk-tools @ ${REV:0:8}"
git init -q "$SRC"
git -C "$SRC" fetch -q --depth 1 "$REPO" "$REV"
git -C "$SRC" checkout -q FETCH_HEAD

log "building into $PREFIX"
# rpath makes the installed binary find its own libapk without LD_LIBRARY_PATH.
meson setup "$SRC/build" "$SRC" --prefix="$PREFIX" --libdir=lib --buildtype=release \
  -Dlua=disabled -Dpython=disabled -Ddocs=disabled -Dhelp=disabled -Dtests=disabled \
  -Durl_backend=wget -Dc_link_args="-Wl,-rpath,$PREFIX/lib" >&2
ninja -C "$SRC/build" install >&2

"$PREFIX/bin/apk" --version >&2
"$PREFIX/bin/apk" --version | grep -q 'apk-tools 3\.0\.5' || { log "unexpected apk version"; exit 1; }
echo "$PREFIX/bin/apk"
