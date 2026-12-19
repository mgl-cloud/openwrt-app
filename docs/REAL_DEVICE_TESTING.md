# Real-device acceptance checklist

This checklist is the hand-off boundary between CI validation and testing on a real OpenWrt installation. A green CI run does **not** mean every router model, OpenWrt release, package set, or rpcd ACL has passed end-to-end testing.

## Tested build

- Repository: https://github.com/mgl-cloud/openwrt-app
- Branch: `main`
- CI baseline commit: `0d5baab49929619bcea79f5edac047c723cdcc56`
- CI run: https://github.com/mgl-cloud/openwrt-app/actions/runs/50197397968
- Build artifacts are attached to that run. They expire according to GitHub Actions artifact retention; download and keep the files before expiry.
- Android APK/AAB and desktop packages are release-mode CI builds, but are not signed with the owner's production signing identities.
- iOS output is an unsigned Simulator build, not an installable iPhone IPA.
- LuCI outputs: a legacy IPK for opkg-based releases and a native `noarch` APK (apk-tools v3) for apk-based systems. Use the APK on OpenWrt 25.12; do not rename an IPK to `.apk`.

Record the exact router model, hardware revision, OpenWrt version/revision, installed LuCI/rpcd packages, app platform/version, and test date with every test report.

## Before testing

- [ ] Use a spare router or a recoverable test installation. Do not begin with the only router that provides network access.
- [ ] Confirm serial/recovery access or another reliable recovery method.
- [ ] Export a configuration backup from LuCI and copy it off the router.
- [ ] Record the router LAN address and keep a second management path available.
- [ ] Confirm the test account's rpcd ACLs; do not grant unrestricted access merely to make a test pass.
- [ ] Confirm optional packages (for example WireGuard and SQM) and record whether each is installed.
- [ ] Use a trusted LAN or VPN. Do not expose LuCI/ubus directly to the public internet.
- [ ] Use a non-production SSID and test clients where possible.

## Flutter client acceptance

### Connection and session

- [ ] Add a router using its LAN address and valid credentials.
- [ ] Connect, disconnect, and reconnect.
- [ ] Verify invalid credentials and unreachable router errors are visible and do not leave a false connected state.
- [ ] Verify credentials/session identifiers are not exposed in logs or UI.

### Dashboard and devices

- [ ] Compare system uptime, load, memory, storage, and interface status with LuCI.
- [ ] Verify DHCP leases against LuCI.
- [ ] Verify Wi-Fi associated clients where the router exposes that data.
- [ ] Search/filter devices and inspect missing optional fields.
- [ ] Create a static DHCP reservation for a test client; verify it in LuCI and after DHCP renewal.
- [ ] Remove the test reservation and verify the change.

### Wi-Fi

- [ ] Read the current radio, channel, width, SSID, encryption, and country settings.
- [ ] Change one low-risk setting on a test SSID and verify it in LuCI.
- [ ] Verify the client reconnects as expected.
- [ ] Test invalid values and confirm they are rejected before applying.
- [ ] Restore the original test SSID settings.

### Firewall and port forwarding

- [ ] Read existing rules and port forwards; compare them with LuCI.
- [ ] Create a temporary rule limited to a test host/port.
- [ ] Edit it, disable/enable it, and delete it.
- [ ] Create, edit, disable/enable, and delete a temporary port forward.
- [ ] Verify protocol, source/destination zone, address, and port fields in LuCI.
- [ ] Confirm invalid or conflicting values are rejected.
- [ ] Confirm the temporary rule/forward is removed after testing.

### WAN, LAN, DHCP, DNS and PPPoE

- [ ] Read WAN/LAN protocol and current values without changing them.
- [ ] On an isolated test router, test DHCP client and static IPv4 configuration.
- [ ] Verify DNS server changes and DHCP pool/lease-time changes in LuCI.
- [ ] Test PPPoE only with a test account and a recovery path.
- [ ] Verify apply progress, success/failure feedback, and reconnect behavior.
- [ ] Deliberately test an invalid configuration on an isolated device and confirm rollback/recovery restores management access.
- [ ] Never change the production router's management subnet as an initial test.

### Traffic and history

- [ ] Compare upload/download rates with LuCI or interface counters while generating known traffic.
- [ ] Verify units, direction, interface selection, and zero/no-data behavior.
- [ ] Leave sampling running and verify the five-minute history advances.
- [ ] Confirm stale/missing counters are not presented as live traffic.

### System maintenance

- [ ] Read and change hostname, timezone, and NTP settings on the test router.
- [ ] Export a configuration backup and verify the downloaded archive opens.
- [ ] Restore only to the same test router or a compatible test installation; verify completion and post-restore connectivity.
- [ ] Upload a known compatible firmware image and verify compatibility/integrity checks without starting an upgrade.
- [ ] Verify a rejected/incompatible image is blocked.
- [ ] Perform an actual sysupgrade only after recovery access and a verified backup are available.
- [ ] Verify WireGuard and SQM status/actions only when the corresponding packages are installed; confirm graceful unavailable/permission-denied states otherwise.

## LuCI theme acceptance

For OpenWrt 25.12 (apk package manager), download the `luci-theme-openwrt-app-apk-25.12` Actions artifact and upload its `.apk` file through LuCI Software. The equivalent shell command for a locally uploaded package is:

```sh
apk add --allow-untrusted /tmp/luci-theme-openwrt-app-*.apk
```

Do **not** upload the legacy `.ipk` artifact to an OpenWrt 25.12 system. For older opkg-based releases, use the IPK artifact:

```sh
opkg install /tmp/luci-theme-openwrt-app_0.1.0-1_all.ipk
```

- [ ] Switch to the theme using LuCI's appearance setting.
- [ ] Verify desktop navigation, menus, forms, tables, dialogs, login, and status pages.
- [ ] Verify mobile layout at narrow viewport widths.
- [ ] Verify stock LuCI pages and actions still work; this package must remain a theme replacement, not a new backend.
- [ ] Verify no new daemon, service, RPC permission, or custom backend was installed.
- [ ] Switch back to Bootstrap before removal, or verify the package's removal script restores the default theme.
- [ ] Remove the theme and verify LuCI remains accessible.

```sh
# apk-based OpenWrt 25.12
apk del luci-theme-openwrt-app

# opkg-based older releases
opkg remove luci-theme-openwrt-app
```

## Results and issue reports

For each failed or unverified item, report:

1. Router model and hardware revision.
2. OpenWrt version/revision and relevant package versions.
3. Client platform and app build/commit.
4. Exact steps, expected result, and actual result.
5. Sanitized logs or screenshots. Redact passwords, cookies, ubus tokens, public IPs, serial numbers, MAC addresses, and private SSIDs.

Attach genuine runtime screenshots under `docs/screenshots/mobile/`, `docs/screenshots/desktop/`, or `docs/screenshots/luci/`. Use the filenames in [the screenshot guide](screenshots/README.md). Do not submit mockups or operating-system error dialogs as product screenshots.

## Current acceptance status

- [x] CI analysis and automated tests passed for the baseline commit.
- [x] Android release-mode APK/AAB build completed.
- [x] Unsigned iOS Simulator build completed.
- [x] Windows, Linux, and macOS desktop builds completed.
- [x] Legacy LuCI theme IPK build and package-script checks completed.
- [x] Native OpenWrt 25.12 APK build, signature/index and install/remove lifecycle validation (apk-tools 3.0.5).
- [ ] Real OpenWrt router end-to-end acceptance — pending owner testing.
- [ ] Real iOS device signing/installation — pending Apple signing credentials.
- [ ] Production Android signing — pending owner signing credentials.
- [ ] Genuine runtime screenshots — pending capture from running devices.
