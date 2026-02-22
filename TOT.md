# Thread of Thought

## Session 1 — Project Bootstrap + M1

- Bootstrapped sigdetect as Tech archetype via /setup
- Visionary: drafted VISION.md — "metal detector for WiFi and Bluetooth"
  - Key constraint: WiFi scanning Android-only (iOS blocks it), BLE cross-platform
  - Android WiFi scan throttle (~4/2min) limits real-time proximity for WiFi
  - Decision: WiFi = Android bonus, BLE = core cross-platform feature
- User chose Flutter over native Kotlin (iOS future goal)
- Architect: designed reactive pipeline (Scan → Match → Display + Audio)
  - 6 components: BleScanner, WifiScanner, MatchEngine, AudioEngine, AppState, UI
  - Pre-recorded WAV tones via audioplayers (simple, low-latency)
  - Provider + ChangeNotifier (sufficient for single-screen app)
  - RSSI smoothing via EMA flagged as must-have for M2
- Coder M1: all scan infrastructure built
  - flutter_blue_plus for BLE, wifi_scan for WiFi (15s poll respecting throttle)
  - MatchEngine tracks discovery/loss across cycles via previous ID set
  - Single screen with input/scanning states, scan type chips, signal bars
  - dart analyze clean
- **Next session:** test on device, then M2 (AudioEngine, tones, pulsing)
- Audio approach TBD: audioplayers with pre-rendered WAVs is the plan, need to create the actual tone files

## Session 2 — Bug Fix + iOS/Android Build Verification

- Fixed Scan button bug: TextField controller doesn't trigger rebuilds; added `addListener(() => setState(() {}))` in initState
- iOS setup: installed CocoaPods via brew (system Ruby 2.6 too old for gem install); pod install successful
- iOS simulator (iPhone 17 Pro, iOS 26.2): app launches, UI renders, scan lifecycle runs without crash
  - No real BLE/WiFi results on simulator (expected)
- Android emulator (Pixel 2 API 35): debug APK builds clean, same emulator limitations
- Cleaned up system: removed stale gem CocoaPods fragments, brew is sole source for pod
- **Next session:** deploy to physical Android device (USB debugging), verify real BLE + WiFi scan results — gate M2 on this

## Session 3 — Post-M3 Feature Additions + Consistency Pass

- Added lightweight utility features:
  - Search history persisted via `SharedPreferences`
  - Optional remote announcement payload fetch with local cache fallback
  - About dialog/share flow and startup announcement dialog behavior
- Updated app metadata constants (`appBuild`) to align with `pubspec.yaml`
- Reconciled stale docs that still described pre-M2 or fully-offline assumptions
- Remaining focus: physical Android validation and announcement endpoint production verification

## Session 4 — WiFi Responsiveness + Release Workflow Hardening

- Investigated WiFi update latency and confirmed Android OS scan throttling as primary constraint on AP-list refresh cadence
- Implemented fast connected-WiFi RSSI path via Android `RSSI_CHANGED_ACTION` + EventChannel; AP list remains throttled while connected RSSI updates live
- Added UI support for signal-source clarity:
  - Stable top-right icon rail across all screen modes
  - `LIVE` badge on connected WiFi device row
  - clearer stale WiFi scan timestamp and in-app performance tips under `?`
- Hardened send workflow in `agent_skills/send`:
  - conditional build-number bump
  - prune older destination artifacts (keep previous + new)
  - checksum-based no-resend when destination already matches
