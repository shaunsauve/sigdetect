# Code Audit Report

## Summary
Full codebase audit of sigdetect BLE/WiFi scanner. Identified root cause of missing BLE devices and UI/UX issues in basic mode.

---

## Part 1: BLE Scanning Issue — Root Cause Analysis

### Issue: No BLE devices appear when scanning

### Scanning Flow (What Should Happen)
1. User grants permissions (`bluetoothScan`, `bluetoothConnect`, `locationWhenInUse`)
2. App checks Bluetooth adapter is ON (app_state.dart:406)
3. `BleScanner.startScan()` calls `FlutterBluePlus.startScan()`
4. Listener on `FlutterBluePlus.onScanResults` emits ScannedDevice stream
5. `AppState._processResults()` filters by query substring
6. Matched devices appear on screen

### Root Causes Identified

#### **CRITICAL: Location Services Must Be ON**
- **File**: `app_state.dart:296-310` and `permission_handler.dart:14-18`
- **Issue**: App requests `Permission.locationWhenInUse` but doesn't verify Location Services is **enabled**
- **Android Behavior**: Permission granted ≠ Location Services toggle is ON
  - User can grant location permission but disable the system Location Services toggle
  - BLE scanning requires both: permission + Location Services enabled
- **Current Code**: Only checks permission status, not service status
- **Impact**: BLE scan runs but receives no advertisements

#### **Secondary: 8-Second Timeout May Hide Real Issues**
- **File**: `app_state.dart:296-310` (`_startBleFirstCallbackTimeoutWatch`)
- **Issue**: Error shown only if NO callbacks within 8 seconds
- **Problem**: If Location Services is off, no callbacks arrive → generic error message "Check Nearby Devices permission, Bluetooth, and Location services"
  - Error message mentions Location Services but doesn't say "Location Services toggle"
  - User might have permission granted and think they're good

#### **No Explicit Location Service Status Check**
- **File**: `permission_handler.dart:36-46`
- **Missing**: No call to `Permission.locationWhenInUse.serviceStatus` before scanning
  - This property tells us if the system Location Services toggle is ON/OFF
  - Should be checked in `ensurePermissions()` or early in `startScan()`

### What the Debug UI Already Shows
- **File**: `scan_screen.dart:659-742` (`_showBleDebugDialog`)
- **Already tracking**: Adapter state, scan/connect/location permissions, location service status
- **Good**: This data exists but is hidden behind the "BLE Debug" toggle

### Recommendation
Add explicit Location Service status check before scan and show clearer error message if it's disabled.

---

## Part 2: Basic Mode Progress Indicator — Missing Visual Feedback

### Issue: No continuous animated indicator during "Finding Signal" state

### Current Behavior
- **File**: `scan_screen.dart:776-856` (`_buildBasicResults`)
- WiFi and Bluetooth status sections show:
  - **Finding**: Plain black background (line 932: `if (isFinding) return Container(color: Colors.black);`)
  - **Pass/Fail**: Green/Red background with large text (line 934-955)
  - **No activity**: Disabled grey background

### Problem
- When scanning, status section is completely black with no animation
- User has no visual indication that scan is active/ongoing
- Button text changes to "Finding Signal..." but status area is silent
- Poor UX for patience/feedback

### Proximity Mode Already Has This
- **File**: `scan_screen.dart:879: CircularProgressIndicator(color: Colors.white54)`
- Shows animated spinner while searching
- Has supporting text "Finding Signal..."
- **Good pattern to copy**

### Recommendation
Add CircularProgressIndicator or animated border/pulsing element in basic mode status sections during finding state.

---

## Part 3: Architecture Review — Strengths

### ✅ BLE Scanning Implementation
- **File**: `ble_scanner.dart`
- Correct use of `continuousUpdates: true` (emits as ads arrive)
- Proper deduplication of device name sources (advName + platformName)
- Good debug event streaming for diagnostics

### ✅ Permissions Handling
- **File**: `permission_handler.dart`
- Correctly identifies required permissions per platform
- Deduplicates location (added for both BLE and WiFi)
- Uses modern permission_handler API

### ✅ WiFi Scanner
- **File**: `wifi_scanner.dart`
- Respects Android OS throttling constraints
- Caches results + pushes fresh results
- Connected WiFi RSSI via EventChannel (good latency)
- Proper cadence tuning per API level

### ✅ Match Engine
- **File**: `match_engine.dart`
- Clean discovery/loss tracking across cycles
- Case-insensitive substring matching
- Unique keying (source:id) prevents collisions

### ✅ State Management
- **File**: `app_state.dart`
- Comprehensive BLE debug state tracking
- RSSI smoothing via EMA (prevents jittery pulse)
- Clear error propagation

---

## Part 4: Non-Critical Issues

### Analyzer Warnings
- **File**: `bin/generate_tones.dart` (mentioned in TODO.md)
- Should be cleared but not blocking functionality

### Android Manifest
- **File**: `android/app/src/main/AndroidManifest.xml`
- All permissions declared correctly
- No issues found

---

## Audit Conclusion

| Category | Status | Notes |
|----------|--------|-------|
| BLE Scanning | ⚠️ **Works but UX Issue** | Location Services toggle not explicitly checked; error message could be clearer |
| WiFi Scanning | ✅ **Solid** | Respects OS throttling, proper cadence tuning |
| Permissions | ✅ **Correct** | All required permissions declared; just missing Location Service check |
| Progress UI | ❌ **Missing** | Basic mode has no animated indicator during scan; should match Proximity mode |
| Audio/Pulse | ✅ **Working** | RSSI smoothing good; discovery/loss tones distinct |
| Code Quality | ✅ **Good** | Clear structure, WHY comments present, minimal debt |

---

## Next Steps
1. **Fix BLE + Location Service Check** → Explicit service status check + improved error message
2. **Add Progress Indicator to Basic Mode** → Animated spinner in status sections during finding state
3. **Optional**: Clear analyzer warnings in `bin/generate_tones.dart`
