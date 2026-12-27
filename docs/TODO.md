# Tasks

## Current
* [IN PROGRESS] Consistency + Stabilization Pass
  - [DONE] Reconcile docs with implemented code paths and dependencies
  - [DONE] Align app build metadata (`lib/main.dart`) with `pubspec.yaml`
  - [DONE] Keep top-right action icons stable across main/basic/proximity screens
  - [DONE] Add live connected-WiFi RSSI integration and `LIVE` badge
  - [DONE] Add user-facing WiFi performance guidance in help/about (`?`)
  - [DONE] Improve stale WiFi scan age readability
  - [DONE] Perform full code audit + identify BLE device scanning issue
  - [DONE] Add explicit Location Services status check before BLE scan + clearer error message
  - [DONE] Add continuous animated progress indicator in basic mode during scan
  - [DONE] Validate announcement API endpoint/config for production
    - The announcement is a freeloadr function at `{siteUrl}/fn/latest_announcement`,
      speaking ADR-001. Deployed and live; 200 with the fragment, 204 for a future
      `newer_than`. The old `ANNOUNCEMENT_ENDPOINT` env var and the local test
      server are gone with the E8 telemetry removal.
  - [TODO] Physical Android validation: BLE, WiFi, discovery/loss tones, pulse + haptics
    - The only thing left in the app that has never run on real hardware. Needs a
      phone with a Bluetooth radio; the emulator has none.
  - [DONE] Run `flutter analyze` and `flutter test` in a writable Flutter SDK environment
  - [DONE] Harden send workflow: conditional version bump, prune old artifacts, skip identical resend
  - [DONE] Validate announcement API endpoint/config for production
    - Superseded by the entry above: this one described the removed placeholder
      endpoint, and the local test server and testing guide went with it.

## Previous
* [DONE] M3: Polish & Edge Cases
  - [DONE] Handle hardware states (Bluetooth/WiFi off)
  - [DONE] Permission refinement (Open Settings flow)
  - [DONE] UI polish (Finding Signal state, error display)
* [DONE] M2: Audio Feedback
  - [DONE] Create tone assets
  - [DONE] Implement AudioEngine
  - [DONE] RSSI smoothing (EMA)
  - [DONE] Wire AudioEngine to AppState
* [DONE] M1: Scaffold + Scan (Refined)
  - [DONE] Dual modes (Basic/Proximity)
  - [DONE] Dark theme UI with settings cog
  - [DONE] Signal strength bar in proximity mode
* [DONE] Fix: Scan button not enabling on text input (controller listener missing)
* [DONE] iOS build setup — CocoaPods installed (brew), pod install, simulator verified
* [DONE] Create Flutter project scaffold
* [DONE] Add dependencies: flutter_blue_plus, wifi_scan, audioplayers, provider, permission_handler
* [DONE] Configure Android permissions (BLE, WiFi, location)
* [DONE] Implement ScannedDevice + MatchResult models
* [DONE] Implement BleScanner service (F001)
* [DONE] Implement WifiScanner service — Android only (F002)
* [DONE] Implement MatchEngine — substring filter + discovery/loss detection (F003, F004, F005, F006)
* [DONE] Implement PermissionHandler (F015)
* [DONE] Basic UI — text input, scan type selector, device list (F012, F013, F014)
* [DONE] Wire up AppState with Provider (ChangeNotifier)

## Release (E8 — Public Release)
- [x] **T-E8-01**: Remove the announcement/telemetry path (A1, A2) — stream: release
  - DONE — telemetry path removed; release APK carries no INTERNET permission
  - Delete `lib/services/announcement_service.dart`, its model, its prefs keys and its UI surfaces
  - Drop `http`, `flutter_html`, `geolocator`, `network_info_plus` from pubspec; keep `device_info_plus`
  - Remove the `INTERNET` permission from the release manifest
- [x] **T-E8-02**: Configure release signing (A3) — stream: release
  - DONE — release signing configured; apksigner shows CN=sigdetect, not the debug cert
  - Generate an upload keystore, add `key.properties` (gitignored), bind the release buildType to it
- [x] **T-E8-03**: Green the test suite (A4) — stream: release
  - DONE — flutter test green (1 passed); no test needs a server or device
  - Fix `widget_test.dart` (stale UI text, real BLE stack on the test platform)
  - Delete the announcement tests A1 removes; no test may need a live server
- [x] **T-E8-04**: iOS Bluetooth usage string (A5) — stream: release
  - DONE — NSBluetoothAlwaysUsageDescription added to ios/Runner/Info.plist
- [x] **T-E8-05**: Replace the Flutter default app icon (A6) — stream: release
  - DONE — every launcher slot re-rendered from the new mark; no hash equals a Flutter default
- [x] **T-E8-06**: Ship LICENSE, PRIVACY.md, CHANGELOG.md; fix the README network claim (A7) — stream: release
  - DONE — LICENSE, PRIVACY.md, CHANGELOG.md shipped; README no longer claims a network request
- [x] **T-E8-07**: Make the BLE debug screen unreachable (A8) — stream: release
  - DONE — ble_test_screen.dart deleted and unreachable from the shipped UI
- [x] **T-E8-08**: Make the GitHub repo public (A9) — stream: release
  - DONE — github.com/shaunsauve/sigdetect is PUBLIC; anonymous ls-remote resolves
- [x] **T-E8-09**: Finalize the Play package id across Gradle + Xcode (A10) — stream: release
  - DONE — package id com.sigdetect.sigdetect consistent across Gradle and Xcode
- [x] **T-E8-10**: Stand up the project site on a non-sigdetect.com domain (A11) — stream: release
  - DONE — published at https://snowcreeksoftware.com/sigdetect (HTTP 200)
- [x] **T-E8-11**: Build the signed release artifacts (A12) — stream: release
  - DONE — signed app-release.aab and app-release.apk build from the release tree

### Parked 2026-12-27
- [ ] **T-PLAY-STORE-SUBMISSION — In /Users/user/src/sigdetect, create the Play Console app for com.snowcreeksoftware.sigdetect under Snow Creek Software (developer 8545151346145845523), upload build/app/outputs/bundle/release/app-release.aab (sha256 0d01bd78fb7a8c2fa993807efcba963a7acb13311d8bb4db182393ac949ee905), and fill the listing, Data Safety form and location-permission justification from docs/PLAY_STORE.md — done means the app exists in the Console with a draft release uploaded; branch main, committed not landed is not applicable, the tree is clean**
