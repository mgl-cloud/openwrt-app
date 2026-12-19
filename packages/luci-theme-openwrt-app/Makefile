#
# OpenWrt App LuCI theme package.
#
include $(TOPDIR)/rules.mk

# Pin the package identity: feed indexing evaluates this Makefile through a
# feed symlink, where CURDIR may not reliably identify the source directory.
PKG_NAME:=luci-theme-openwrt-app
LUCI_NAME:=luci-theme-openwrt-app
PKG_VERSION:=0.1.0
PKG_RELEASE:=3
LUCI_TYPE:=theme

LUCI_TITLE:=OpenWrt App Theme
LUCI_DEPENDS:=+luci-base +luci-theme-bootstrap
LUCI_PKGARCH:=all
PKG_LICENSE:=Apache-2.0

define Package/luci-theme-openwrt-app/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
uci set luci.themes.OpenWrtApp=/luci-static/openwrt-app
uci set luci.main.mediaurlbase=/luci-static/openwrt-app
uci commit luci
exit 0
endef

define Package/luci-theme-openwrt-app/prerm
#!/bin/sh
# opkg passes "remove"/"upgrade"; apk passes a version and only runs this on removal.
[ "$$1" = "upgrade" ] && exit 0
[ -n "$${IPKG_INSTROOT}" ] && exit 0
current="$$(uci -q get luci.main.mediaurlbase 2>/dev/null || true)"
if [ "$$current" = "/luci-static/openwrt-app" ]; then
  uci set luci.main.mediaurlbase=/luci-static/bootstrap
fi
uci commit luci
exit 0
endef

define Package/luci-theme-openwrt-app/postrm
#!/bin/sh
# opkg passes "remove"/"upgrade"; apk passes a version and only runs this on removal.
[ "$$1" = "upgrade" ] && exit 0
[ -n "$${IPKG_INSTROOT}" ] && exit 0
uci -q delete luci.themes.OpenWrtApp
uci commit luci
exit 0
endef

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature
