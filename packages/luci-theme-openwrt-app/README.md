# luci-theme-openwrt-app

A CSS-first LuCI theme package for opkg-based OpenWrt releases. It reuses the upstream LuCI Bootstrap header/footer templates and menu JavaScript, then applies the shared WrtPulse design tokens.

This package changes presentation only. It does not replace LuCI controllers, menu definitions, forms, ACLs, ubus RPC endpoints, UCI behavior, or install a router-side daemon.

## Build

From the repository root:

~~~sh
bash scripts/build-luci-theme-ipk.sh
bash scripts/test-luci-theme-ipk.sh dist/luci-theme-openwrt-app_0.1.0-1_all.ipk
~~~

The IPK targets OpenWrt releases using opkg. For an SDK or full buildroot (including apk-based branches), copy this package into the LuCI feed and build it with the matching OpenWrt tree:

~~~sh
cp -a packages/luci-theme-openwrt-app /path/to/openwrt/feeds/luci/themes/
make package/feeds/luci/luci-theme-openwrt-app/compile V=s
~~~

Use the SDK/buildroot matching the router release and target. The repository's standalone IPK builder is intended for opkg-based releases.

## Install

Copy the IPK to the router, then run:

~~~sh
opkg install /tmp/luci-theme-openwrt-app_0.1.0-1_all.ipk
~~~

The package registers and activates **OpenWrt App**. It depends on luci-theme-bootstrap for the base CSS and existing LuCI assets.

## Switch and uninstall

To switch themes, use LuCI → System → System → Language and Style (wording varies by LuCI version), then select the desired theme.

When uninstalling, if OpenWrt App is active the package restores the Bootstrap theme before removing its theme registration:

~~~sh
opkg remove luci-theme-openwrt-app
~~~

No network, firewall, DHCP, system, or authentication configuration is changed by the theme.
