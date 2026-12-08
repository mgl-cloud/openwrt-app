# CI/CD

The GitHub Actions workflow at `.github/workflows/ci.yml` runs on pushes to `main`, pull requests targeting `main`, version tags matching `v*`, and manual dispatch.

## Checks

- Dart formatting
- Flutter static analysis (including infos)
- Flutter unit/widget tests
- Android release-mode APK build
- Android release-mode App Bundle build
- iOS Simulator build without code signing

Because this repository initially contains only shared Flutter source, CI generates the Android/iOS platform scaffolding with `flutter create` before building. Once platform-specific configuration is committed, review this generation step and remove it if it would overwrite intentional native project configuration.

## Artifacts

Push and pull-request runs retain build artifacts for 14 days. Android APK/AAB outputs are CI validation builds; the default Flutter Android template may use a debug signing configuration for release-mode builds. They are not production Play Store signing credentials.

The iOS output is an unsigned Simulator app archive, not an installable device IPA.

## GitHub Releases

Push a tag such as `v0.1.0` to trigger all checks and builds. A GitHub Release is created only after validation and both platform build jobs succeed. The release includes Android APK/AAB and the iOS Simulator ZIP.

## Production signing (follow-up)

Do not commit signing materials to the repository.

For Android distribution, configure a dedicated upload keystore and GitHub Actions secrets, then wire them into Gradle signing configuration. Keep the keystore and passwords in GitHub Actions secrets.

For iOS device distribution, configure Apple Developer signing assets (distribution certificate/private key and provisioning profile), bundle identifier, and App Store Connect API credentials as GitHub Actions secrets. A macOS runner with Xcode is required. The current workflow intentionally does not claim to produce a signed IPA.

## Release procedure

```bash
git tag v0.1.0
git push origin v0.1.0
```

The tag should only be created after the main branch checks are green.

## Runtime UI verification

The workflow intentionally does not boot an Android emulator or auto-commit screenshots. Emulator startup on hosted Linux runners has been unreliable and adds substantial CI time. Capture screenshots manually from a real device or a locally running emulator when preparing release documentation; do not treat a generated mockup as a runtime screenshot.
