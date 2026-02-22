# Project Status

## Milestones
| # | Milestone | Scope | Status |
|---|-----------|-------|--------|
| M1 | Scaffold + Scan | Flutter project, BLE/WiFi scanning, modes (Basic/Proximity), UI | **Done** |
| M2 | Audio Feedback | Discovery/loss tones, proximity pulsing, RSSI smoothing | **Done** |
| M3 | Polish | Signal indicator, hardware states, error handling, UI refinement | **Done** |

## MVP Scope
M1 + M2 = functional app that scans, matches, and beeps. M3 is quality-of-life.

## Current Focus
**Status:** Core MVP (M1–M3) implemented, plus post-M3 additions (search history, announcement content, share flow, UI diagnostics). Current phase is consistency/stabilization with release workflow hardening.

**Next:**
- Validate on physical Android device (BLE/WiFi behavior, audio/haptics, permission flows)
- Verify announcement endpoint/config and production behavior
- Optional: clear remaining non-blocking analyzer info in `bin/generate_tones.dart`

## Setup
- Flutter 3.38.8 / Dart 3.10.7
- Android Studio with Android SDK
- `flutter pub get && flutter run`
