# CI/CD

The GitHub Actions workflow at .github/workflows/ci.yml runs on pushes to main, pull requests targeting main, version tags matching v*, and manual dispatch.

## Validation

- Generate shared Flutter and LuCI design tokens from design/tokens.json and verify generated files are committed.
- Dart formatting.
- Flutter static analysis (including infos).
- Flutter unit/widget tests.

## Platform builds

- Android release APK and App Bundle.
- Unsigned iOS Simulator archive (not a device IPA).
- Windows x64 release bundle.
- Linux x64 release bundle.
- macOS release app bundle (not notarized; no Developer ID distribution signing).
- LuCI theme APK (apk-tools v3, OpenWrt 25.12+) and IPK (opkg-based releases) packages.

The repository keeps shared Flutter source at the root. CI generates Android/iOS and desktop native runner scaffolding with flutter create before each build. Native configuration that becomes product-specific must be committed deliberately and the generation step reviewed.

Linux desktop runners install GTK 3, Clang, CMake, Ninja and libsecret development packages. Windows uses the Visual Studio C++ workload provided by the hosted runner; macOS uses Xcode.

## Artifacts

Pull-request and branch runs retain platform artifacts for 14 days:
- Android APK/AAB.
- iOS Simulator ZIP.
- Windows, Linux and macOS desktop bundles.
- luci-theme-openwrt-app APK (`luci-theme-openwrt-app-apk-25.12`) and IPK (`luci-theme-openwrt-app-ipk`).

The Android builds are release-mode CI validation builds. They are not production Play Store signing credentials. The iOS Simulator output is unsigned. The macOS app bundle is not notarized or signed with a Developer ID distribution identity. A real-device iOS IPA still requires Apple signing assets.

The theme workflow (.github/workflows/luci-theme.yml) has two build jobs. The APK job builds apk-tools v3.0.5 (the revision OpenWrt 25.12.6 ships), assembles the package with `apk mkpkg` (no OpenWrt SDK is needed because the theme is static files), verifies the ADB format, metadata, payload and the install/upgrade/remove lifecycle scripts inside a chroot with a fake UCI client, and signs the package and feed index when the OPENWRT_APK_PRIVATE_KEY secret is set. The IPK job builds a standard IPK archive, checks its control/data members and installed LuCI template/static paths, runs shell syntax checks, and exercises the install/remove UCI lifecycle scripts against a fake UCI client. This verifies package structure and lifecycle logic; it is not a claim of installation on every physical router or OpenWrt release.

The theme package reuses stock LuCI Bootstrap templates and CSS as a base. It changes only theme presentation and depends on luci-theme-bootstrap. Its IPK targets opkg-based releases and its APK targets apk-based releases (OpenWrt 25.12+). The package is architecture-independent (`noarch`), so one APK serves every target. The package Makefile can still be built inside an OpenWrt SDK or buildroot feed if preferred.

## GitHub Releases

Push a tag such as v0.1.0 to trigger all validation and platform/package builds. A GitHub Release is created only after every required job succeeds. The release includes Android APK/AAB, iOS Simulator ZIP, desktop bundles and the LuCI theme IPK.

## Production signing (follow-up)

Do not commit signing materials to the repository.

For Android distribution, configure a dedicated upload keystore and GitHub Actions secrets, then wire them into Gradle signing configuration. Keep the keystore and passwords in GitHub Actions secrets.

For iOS device distribution, configure Apple Developer signing assets (distribution certificate/private key and provisioning profile), bundle identifier, and App Store Connect API credentials as GitHub Actions secrets. A macOS runner with Xcode is required. The current workflow intentionally does not claim to produce a signed IPA.

## Release procedure

~~~bash
git tag v0.1.0
git push origin v0.1.0
~~~

The tag should only be created after the main branch checks are green.

## Runtime UI verification

The workflow intentionally does not boot an Android emulator or auto-commit screenshots. Emulator startup on hosted Linux runners has been unreliable and adds substantial CI time. Capture screenshots manually from a real device or a locally running emulator when preparing release documentation; do not treat a generated mockup as a runtime screenshot.
