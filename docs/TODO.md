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
  - [TODO] Validate announcement API endpoint/config for production
  - [TODO] Physical Android validation: BLE, WiFi, discovery/loss tones, pulse + haptics
  - [DONE] Run `flutter analyze` and `flutter test` in a writable Flutter SDK environment
  - [DONE] Harden send workflow: conditional version bump, prune old artifacts, skip identical resend
  - [DONE] Validate announcement API endpoint/config for production
    - Made endpoint configurable via ANNOUNCEMENT_ENDPOINT env var
    - Created local test server (`tests/announcement_server.py`)
    - Created testing guide (`tests/ANNOUNCEMENT_TESTING.md`)
    - Added unit tests for announcement service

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
