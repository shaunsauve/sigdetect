# Product Vision
<!-- What users want to accomplish; epic→story live here; use cases = creative catalog -->

## North Star
Find nearby wireless devices by name and home in on them using audio proximity feedback — like a metal detector for WiFi and Bluetooth.

## Target Users

### Primary: Field Technician
Someone debugging or locating wireless infrastructure — access points, beacons, IoT sensors. Needs to quickly locate a specific device among many by partial name match, then walk toward it using audio cues.

### Secondary: Curious Tinkerer
Hobbyist or home user who wants to find where a Bluetooth device is, check if a specific AP is in range, or explore what's broadcasting nearby.

## Use Cases

**Active/Prioritized:**
- UC1: Match a Bluetooth device by substring and see if it's in range with signal strength
- UC2: Match a WiFi AP by substring and see if it's in range with signal strength (Android only)
- UC3: Enable audio proximity mode that pulses faster as signal strengthens
- UC4: Hear a distinct discovery tone when a matched device first appears
- UC5: Hear a distinct loss tone when a matched device disappears
- UC6: Quickly go back and enter a new substring to search for a different device
- UC7: Work without root, jailbreak, or special permissions on stock devices

**Platform constraints (inform all use cases):**
- WiFi scanning: Android only (iOS has no public API for WiFi AP discovery/RSSI)
- Bluetooth (BLE) scanning: Android + iOS
- Android WiFi scan throttle: ~4 scans per 2 minutes on Android 9+ (limits real-time WiFi proximity pulsing)

**Status annotations:**
- No annotation = active/prioritized
- **PARKED** = not currently prioritized, may revisit
- **OUT OF SCOPE** = rejected or explicitly excluded, preserve for future review
- **FUTURE** = for later consideration
- **EXPLORED** = addressed by existing epic/feature

## Epics

- **E1: Device Scanning:** Core scan engine for BLE and WiFi, substring matching, signal strength reporting.
  - *As a field technician, I want to enter a partial device name and see matching devices with signal strength so that I can confirm a device is nearby.*
  - *As a tinkerer, I want to scan for Bluetooth devices matching a keyword so that I can find my lost speaker or headphones.*
  - *As a field technician, I want to scan for WiFi APs matching a substring (Android) so that I can locate a specific access point.*

- **E2: Audio Proximity Feedback:** Speaker toggle, proximity pulsing, discovery/loss tones.
  - *As a field technician, I want a speaker toggle that enables audio proximity beeping so that I can walk toward a device hands-free.*
  - *As a field technician, I want the beep interval to increase in speed as signal strength grows so that I can "home in" on the device like a metal detector.*
  - *As a field technician, I want a unique discovery tone when a device is first found so that I know the moment it appears.*
  - *As a field technician, I want a unique loss tone (inverse of discovery) when signal is lost so that I know the moment it disappears.*

- **E3: Minimal UX:** Single-screen flow — enter substring, see results, go back.
  - *As any user, I want a simple screen where I type a substring, tap search, and see found/not found with signal strength so that I don't have to learn a complex interface.*
  - *As any user, I want to easily go back and enter a new substring so that I can search for different devices without restarting the app.*

## Success Metrics
- App locates a known BLE device within 10 seconds of starting a scan
- Audio pulse rate noticeably correlates with physical proximity (closer = faster)
- User can go from app launch to proximity-beeping in under 15 seconds
- Works on stock Android and iOS without root or special entitlements

## Future Possibilities
- Signal strength history graph (RSSI over time)
- Save favorite search strings for quick re-scan
- Background scanning with notification when a saved device appears
- Export scan log (device name, RSSI, timestamp) for site surveys
- Classic Bluetooth (non-BLE) device scanning
- Vibration feedback as alternative to audio

## Non-Goals
- Not a network analyzer or packet inspector
- Not a WiFi password tool or security scanner
- Not a device management or configuration tool
- No mandatory cloud backend or account system for core scanning/proximity workflows
