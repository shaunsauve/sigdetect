# Requirements

## Functional

### E1: Device Scanning
* **F001:** System shall scan for BLE devices and report device name + RSSI for each. [Epic: E1, Story: field tech partial name match]
* **F002:** System shall scan for WiFi APs and report SSID + RSSI for each (Android only). [Epic: E1, Story: field tech WiFi AP locate]
* **F003:** System shall filter scan results by case-insensitive substring match on device/AP name. [Epic: E1, Story: all scanning stories]
* **F004:** System shall merge BLE and WiFi results into a unified matched-device list. [Epic: E1]
* **F005:** System shall detect when a matched device first appears (discovery event). [Epic: E1/E2]
* **F006:** System shall detect when a previously matched device disappears (loss event). [Epic: E1/E2]

### E4: Operational Modes
* **F016:** System shall support two modes: "Basic" (Binary) and "Metal Detector" (Proximity).
* **F017:** In **Basic Mode**, the system shall display a large green "Pass" or red "Fail" status for WiFi and Bluetooth independently.
  - Scan state: Shows "Finding Signal..."
  - Result state: Split screen (Top: WiFi, Bottom: Bluetooth). Green background with "Pass" if found, Red with "Fail" if not.
* **F018:** In **Metal Detector Mode**, the system shall behave as a proximity tracker with device lists and signal indicators (as originally specified).
* **F019:** System shall allow mode selection in the configuration/input view.

### E2: Audio Proximity Feedback
* **F007:** System shall play a discovery tone when a matched device first appears. [Epic: E2, Story: discovery tone]
* **F008:** System shall play a loss tone (distinct from discovery) when a matched device disappears. [Epic: E2, Story: loss tone]
* **F009:** System shall provide a speaker toggle to enable/disable audio feedback. [Epic: E2, Story: speaker toggle]
* **F010:** System shall emit a repeating proximity pulse whose interval decreases as RSSI increases (closer = faster). [Epic: E2, Story: beep interval]
  - Acceptance: interval ranges from ~2500ms (RSSI -100) to ~200ms (RSSI -30), using a non-linear (quadratic) curve to improve close-range sensitivity.
* **F011:** System shall smooth RSSI values (e.g. exponential moving average) to prevent erratic pulse rate changes. [Epic: E2]

### E3: Minimal UX
* **F012:** System shall present a single screen with text input for substring and a scan-type selector (BLE / WiFi / Both). [Epic: E3, Story: simple screen]
* **F013:** System shall display matched devices with name, RSSI value, and signal strength indicator. [Epic: E3]
* **F014:** System shall allow the user to stop scanning and enter a new substring without restarting the app. [Epic: E3, Story: go back]
* **F015:** System shall request required permissions (Bluetooth, location) before scanning and handle denial gracefully. [Epic: E3]

### E5: Session Utility + Announcements
* **F020:** System shall persist the last query locally and prefill it on next launch.
* **F021:** System shall keep a short local search history and allow quick re-selection from configuration UI.
* **F022:** System shall support an informational announcement payload (`html`, `show_dialog`) fetched from a remote endpoint, with local cache fallback.
* **F023:** System shall show the startup announcement dialog at most once per announcement **date**, where the date is the server's `X-Announcement-Date` recorded verbatim. *Why not the content hash:* ADR-001 makes `newer_than` a date, so a same-day republication is invisible to an install that already saw that date; keying on content instead would let the user see a second dialog for the same date. The consequence is stated, not hidden: an announcement revised on a date the user has already seen is not shown again to that user.
* **F024:** System shall allow sharing app promo text via platform share sheet.

### E6: White-Label / Brand System
* **F025:** System shall support per-brand configuration via a compile-time brand config (`lib/config/brand.dart`) defining: name, tagline, `siteUrl`, page slugs (`aboutSlug`, `helpSlug`), legal notice, and commercial flag. [Epic: E6]
* **F026:** System shall gate commercial-only features behind `brand.commercial`: hidden debug panel, load/save config, hide config toggle. [Epic: E6]
* **F027:** Help dialog shall render compile-time brand defaults (name, tagline, legal) as fallback — always available regardless of network. [Epic: E6]
* **F028:** Help dialog shall render dynamic content from freeloadr announcement function below static content, with cache fallback and silent failure. [Epic: E6, E7]
* **F029:** System shall support per-brand Android `applicationId` and app name via `brand.properties`, enabling side-by-side installs of different customer builds. [Epic: E6]
* **F030:** Default brand config shall be a shippable free edition (`commercial: false`, name: "sigdetect", site: `default`) requiring no build flags. [Epic: E6]

### E7: Freeloadr Deployment
* **F031:** About page content shall be fetched from a freeloadr static page at `{siteUrl}/p/{aboutSlug}/`, rendered in-app via `flutter_html`, with local cache fallback in SharedPreferences. [Epic: E7, E6]
* **F032:** Help page content shall be fetched from a freeloadr static page at `{siteUrl}/p/{helpSlug}/`, rendered in-app via `flutter_html`, with local cache fallback in SharedPreferences. [Epic: E7, E6]
* **F033:** Announcement endpoint shall be a freeloadr function at `{siteUrl}/fn/latest_announcement`, accepting an **opt-in** install token (install ID, app version, platform, build, opt-in, and — only when opted in — OS major, locale, launch count, days since install, and two generic counters) in the `X-Install-Token` header, and returning `{html, show_dialog}` plus `X-Announcement-Date`. It shall not accept or carry the device model, the user's search queries, GPS coordinates, WiFi SSID/BSSID, or any other identifier of the user or their phone. [Epic: E7, E5, E9]
* **F034:** Brand config shall define `siteUrl`, `aboutSlug`, and `helpSlug` pointing to the brand's freeloadr site. All content URLs derive from `siteUrl`. [Epic: E7, E6]
* **F035:** A `ContentService` shall fetch and cache freeloadr page HTML in SharedPreferences, serving cached content when offline, with compile-time brand defaults as final fallback. [Epic: E7]
* **F036:** Each white-label brand shall map to a separate freeloadr site (site_id = directory name under `freeloadr/`), with brand-specific pages, functions, and PB schemas source-controlled in `freeloadr/{site}/`. [Epic: E7, E6]

## Non-Functional

* **N001:** App shall function without root, jailbreak, or special entitlements on stock Android (and iOS when supported). [UC7]
* **N002:** BLE device detection shall occur within 10 seconds of starting a scan. [Success metric]
* **N003:** Audio proximity pulse timing shall have <100ms latency from RSSI update to audible beep. [UX quality]
* **N004:** Core scanning and proximity features shall work fully local/offline; network is optional and limited to content/announcement retrieval when available.
* **N005:** App shall target Android API 21+ (Android 5.0) with Flutter minimum SDK. [Platform]
* **N006:** Discovery and loss tones shall be short (<500ms), non-jarring, and clearly distinct from each other. [UX quality]

## Dependency Map

```
F015 (permissions) ← F001, F002 (scanning requires permissions)
F001, F002 ← F003 (filtering requires scan results)
F003 ← F004 (merge requires filtered results)
F004 ← F005, F006 (discovery/loss requires merged list over time)
F005 ← F007 (discovery tone requires discovery event)
F006 ← F008 (loss tone requires loss event)
F003 ← F010 (proximity pulse requires matched device with RSSI)
F010 ← F011 (smoothing feeds into pulse interval)
F009 ← F007, F008, F010 (toggle gates all audio)
F012, F013, F014 (UI; parallel to scanning once state model exists)

F034 (brand siteUrl config) ← F031, F032 (pages need slugs from brand config)
F034 ← F033 (announcement function URL derives from siteUrl)
F035 (ContentService) ← F031, F032 (pages fetched via ContentService)
F036 (site-per-brand) ← F034 (brand config points to freeloadr site)
F022 ← F033 (announcement payload now served by freeloadr function)
F027, F028 ← F035 (help dialog renders freeloadr content with fallback)
```
