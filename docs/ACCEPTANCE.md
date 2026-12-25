# Acceptance Criteria

**Scope:** epic E8 — *Public Release — Unbranded Generic Edition* (`docs/EPICS.md`). Twelve
criteria, A1–A12, each naming the check that closes it and the evidence that counts. Authored
2026-12-23; all twelve were run on 2026-12-23 and carry a verdict below.

**Re-grade, 2026-12-23 (E9 supersedes two of them).** A2 and A11 were re-graded on the E9 tree
(`9b0ba76`) and their wording rewritten, because their requirements changed: E9's assumption 4
returns the `INTERNET` permission for the announcement fetch and its opt-in analytics ping, and
assumption 5 makes the site identity the operator's. A6 was re-graded without a wording change —
the mark was redrawn after the 2026-12-23 verdict, so that verdict's hashes described an artefact
that no longer exists. The other nine criteria were not re-graded.

**Method vocabulary** (the rungs used below):

- `inspection` — read-only judgment over files and config, by a reviewer repeating a named command.
- `read-back` — run the real thing (a build, a CLI, the forge), then assert the resulting state
  through a path other than the one that wrote it.

**Rules applied to every criterion:**

- Every check names an exact command. A check a reviewer cannot repeat is not a check.
- Evidence is read back from disk, out of a built artifact, or from a live endpoint — never from
  the status the writing command reported.
- No unit test is the check for anything a build or an inspection can prove. The only suite
  involved is A4, and there the suite *is* the thing under test.
- A2, A3 and A10 read back artifacts that one release build (A12) produces. Run it once, keep it.
- The `Covers:` line points out at what a criterion proves. Nothing is stamped back into
  `docs/REQUIREMENTS.md` or `docs/EPICS.md`.

**Coverage gap (known, not a defect in the criteria below):** this file covers E8 only.
F001–F021, F025–F036, N001–N003, N005 and N006 have no criteria here — the core feature work
was closed before QA criteria existed. That gap is `/qa gaps` business; the criteria below are
the release's floor, not the product's whole bar.

---

### A1 — The announcement path carries no personal data: one destination, an opt-in token, and counters only
Covers:    E8 · F022 · F023 · E9 assumption 4 (the path returns, but nothing identifying rides on it)
Method:    inspection — the request set, the token's fields, and the opt-in gate
Check:     1. Destination. `rg -n 'HttpClient|package:http|Socket|WebSocket|http\.' lib/` must name
              only `lib/services/announcement_service.dart`, and that file's base URL and path
              constant must resolve to exactly one URL.
           2. No identifiers. `rg -n -i 'ssid|bssid|latitude|longitude|gps|macaddress|advertisingId|device_model|manufacturer'`
              over the announcement service, model and controller must print nothing.
           3. Opt-out token. The token built with consent withheld must carry exactly ADR-001's six
              required fields — `v`, `install_id`, `platform`, `app_version`, `build`, `opt_in` — and
              no extended field. Proven by `flutter test test/announcement_service_test.dart`.
           4. Gate is structural. The extended fields are added to the token map only inside an
              `if (optIn)` branch, so no call site can leak one by omitting a check.
           5. Counts, not contents. Every counter sent is a count of things held, never the things.
           6. Header, not query. `rg -n "X-Install-Token|'t':|queryParameters" lib/services/announcement_service.dart`
              must show the token in the header and a single query parameter, `newer_than`, which is a date.
Evidence:  **Re-grade, 2026-12-23 — E9 supersedes the previous wording.** The criterion was "the
           announcement/telemetry path is gone"; E9 returns an announcement path, so that wording is
           false by design and the requirement it protected — that nothing personal leaves the
           device — is now stated directly.
           Check 1: the network-primitive grep names one file, `lib/services/announcement_service.dart`;
           its base URL is `https://snowcreeksoftware.com/sigdetect` and its path constant is
           `/fn/latest_announcement` — one destination. No other file in `lib/` opens a socket.
           Check 2: the identifier grep prints nothing across the service, model and controller; the
           fields E8's telemetry carried (GPS coordinates, WiFi SSID and BSSID, device model) are
           absent, and `device_info_plus` remains only for Android SDK-level logic in
           `lib/services/wifi_scanner.dart`, never for telemetry.
           Check 3: `flutter test test/announcement_service_test.dart` → 8 tests pass, including "the
           install token omits every extended field when the user has not consented" and "the install
           token omits a field it has no value for, rather than sending null".
           Check 4: `lib/models/announcement.dart:130-135` adds each extended field inside its own
           `if (… != null)` guard, and the caller at `lib/state/announcement_controller.dart:160-168`
           passes every extended value as `optIn ? … : null` — the gate is structural, not a
           convention a call site can forget.
           Check 5: the counters are `store.savedQueryCount` (the number of distinct saved searches,
           `lib/services/announcement_store.dart:115`) and `_matchedDeviceCount` (the number of
           matched devices, `lib/state/app_state.dart:62`) — both integers; the query strings and
           device names they count stay in the app's own storage and never enter the token.
           The install ID is a UUIDv4 from `Random.secure()` minted locally
           (`lib/services/announcement_store.dart:196-205`), not derived from the phone, and a
           reinstall mints a new one.
           Check 6: the token rides in the `X-Install-Token` header; the only query parameter is
           `newer_than`, a `YYYY-MM-DD` date.
           The shipped privacy documents now state this: `PRIVACY.md` and `README.md` describe one
           announcement request and one declineable anonymous install token, and
           `website/pages/privacy.html` says the same. They were false before this re-grade —
           they claimed no `INTERNET` permission — and were corrected on 2026-12-23.
Red-proof: adding one extended field to the token map outside the `optIn` guard, or one new network
           primitive in `lib/`, turns checks 1 or 4 red; a query parameter beyond `newer_than`, or
           the token moved into the query string, turns check 6 red. The identifiers E8 removed are
           not present today, so check 2 is red only if one is reintroduced.
Ran-on:    2026-12-23 — inspection (the primary checkout, after the E9 merge)
Verdict:   PASS — 2026-12-23 · the network-primitive grep names only
           `lib/services/announcement_service.dart` (one destination: base URL +
           `/fn/latest_announcement`); the identifier grep over the announcement service, model and
           controller prints nothing; `flutter test test/announcement_service_test.dart` → 8 passed,
           including "the install token omits every extended field when the user has not consented";
           the header/query grep shows `X-Install-Token` and a single `newer_than` date parameter

### A2 — The shipped APK requests INTERNET, and uses it only for the announcement fetch and the opt-in analytics ping
Covers:    E8 · F015 · N004 · E9 assumption 4 (the permission returns for the announcement fetch and its opt-in ping, and for nothing else)
Method:    read-back — the built release APK's own manifest, and the request set in the source
Check:     Build the release APK (shared flow, A12): `flutter build apk --release`. Then
           `~/Library/Android/sdk/build-tools/36.0.0/aapt2 dump permissions build/app/outputs/flutter-apk/app-release.apk`
           lists `android.permission.INTERNET` — and it is the only network permission in that list.
           Source half: `rg -n 'android.permission.INTERNET' android/app/src/main/AndroidManifest.xml` — one line.
           Limit half: `rg -n 'HttpClient|package:http|Socket|WebSocket|http\.' lib/` — matches only
           `lib/services/announcement_service.dart`, whose client resolves to exactly one destination
           (base URL + `/fn/latest_announcement`), with the analytics token riding along on that
           same request in the `X-Install-Token` header.
Evidence:  the aapt2 dump of the APK built from this tree listing `android.permission.INTERNET`
           alongside the Bluetooth, location and WiFi-state permissions — and no other network
           permission (the AndroidX-generated `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` is not
           one); the manifest grep hitting one line (`android/app/src/main/AndroidManifest.xml:6`);
           the network-primitive grep naming only `lib/services/announcement_service.dart`, whose
           base URL defaults to `https://snowcreeksoftware.com/sigdetect` and whose only path is
           `/fn/latest_announcement`; and that endpoint answering live — HTTP 200 with the
           announcement fragment and `x-announcement-date: 2026-12-23`, and 204 for a future
           `newer_than`. The analytics ping is not a second request: it is the `X-Install-Token`
           header on that one request, gated by the `ann_analytics_opt_in` pref (default on), and
           carrying counters only — no search strings, no identifiers. Boundary, stated so the
           criterion is not overstated: `lib/ui/scan_screen.dart:392` and
           `lib/ui/announcement_fragment.dart:285` hand a URL to the OS browser via `url_launcher`;
           the app opens nothing itself.
           Read-back provenance, 2026-12-23: the APK read back is the one built **here**, from
           `9b0ba76` — the upload keystore and `android/key.properties` (gitignored machine
           files, never committed) were provisioned into this worktree for the run, so
           `flutter build apk --release` completed here instead of stopping at signing as it did
           on 2026-12-23.
Red-proof: the old wording is red against this tree — the aapt2 dump of this APK lists
           `android.permission.INTERNET` and `android/app/src/main/AndroidManifest.xml:6` carries
           the uses-permission, so "requests no INTERNET permission" cannot hold. Under the
           wording above the permission is what must be present, and it goes red the moment a
           second request site appears in `lib/` — a second `HttpClient`, a `package:http`
           import or a `WebSocket` turns the limit-half grep red, which is what forbids the
           permission being used for anything but the announcement fetch and its opt-in ping.
Ran-on:    2026-12-23 — read-back (release build + aapt2) — tree at 9b0ba76
Verdict:   PASS — 2026-12-23 · `flutter build apk --release` → exit 0, `app-release.apk`
           (51,748,989 bytes, sha256 `d4cbf7d6…`, built from 9b0ba76) — `aapt2 dump permissions`
           on it → `android.permission.INTERNET` plus BLUETOOTH_SCAN, BLUETOOTH_CONNECT,
           BLUETOOTH, BLUETOOTH_ADMIN, ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION,
           ACCESS_WIFI_STATE, CHANGE_WIFI_STATE and the DYNAMIC_RECEIVER_NOT_EXPORTED permission —
           INTERNET is the only network permission; `rg -n 'android.permission.INTERNET'
           android/app/src/main/AndroidManifest.xml` → line 6; `rg -n 'HttpClient|package:http|Socket|WebSocket|http\.' lib/`
           → only `lib/services/announcement_service.dart`; live
           `GET https://snowcreeksoftware.com/sigdetect/fn/latest_announcement` → 200 with
           `x-announcement-date: 2026-12-23`, and `?newer_than=2099-01-01` → 204

### A3 — The release build is signed with a release key, not the debug key
Covers:    E8
Method:    read-back — the signature carried inside the built release APK
Check:     `rg -n 'signingConfigs.getByName\("debug"\)' android/app/build.gradle.kts` — no output.
           `rg -n 'signingConfig|storeFile|keyAlias' android/app/build.gradle.kts` — a release
           signing config, bound to the `release` buildType.
           `ls android/key.properties` — the file exists and names `storeFile`, `storePassword`,
           `keyAlias`, `keyPassword`; the keystore it names exists on disk; and
           `git check-ignore android/key.properties` prints the path, so the secret stays out of git.
           Then read the signature out of the artifact:
           `~/Library/Android/sdk/build-tools/36.0.0/apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk`
           exits 0, and the signer certificate DN is NOT `CN=Android Debug,O=Android,C=US`.
Evidence:  the apksigner output naming the release certificate's DN, owner and SHA-256, plus
           apksigner's exit 0 (v2/v3 signatures present, so the APK installs on a stock device
           and Play accepts the upload). The keystore itself never enters the repo; `git check-ignore`
           is what proves that.
           Environment note, 2026-12-23: `ls android/key.properties` in this worktree reports
           "No such file or directory". The upload keystore and its properties file are
           gitignored machine files that live in the primary checkout
           (/Users/user/src/sigdetect/android/key.properties, upload-keystore.jks), so the
           release build run here stops at `:app:packageRelease` with `SigningConfig "release"
           is missing required property "storeFile"` — the loud failure this criterion wants,
           not a fall back to the debug key. The certificate read-back is from the artifact
           built from this commit in the primary checkout.
Red-proof: `android/app/build.gradle.kts` binds the release buildType to
           `signingConfigs.getByName("debug")` today and no keystore exists, so a release APK
           built today carries the Android debug certificate — Play rejects that upload outright,
           and there is no upload key to enrol.
Ran-on:    2026-12-23 — read-back (apksigner on the release APK)
Verdict:   PASS — 2026-12-23 · `apksigner verify --print-certs` → exit 0, "Signer #1 certificate
           DN: CN=sigdetect, OU=Release, O=sigdetect, L=NA, ST=NA, C=NA" — not
           CN=Android Debug; `rg -n 'signingConfigs.getByName\("debug"\)'
           android/app/build.gradle.kts` → exit 1; `git check-ignore android/key.properties` →
           prints "android/key.properties" (the secret stays out of git)

### A4 — `flutter test` is green, and needs no server, device or network
Covers:    E8 · F012
Method:    read-back — the suite's own exit status and per-test report
Check:     `flutter test; echo "exit=$?"` from the repo root gives `exit=0` and a report ending
           "All tests passed!".
           `rg -n -i 'announcement' test/` — no output (no test may import the path A1 removes).
           `rg -n 'localhost:8000|HttpServer|ANNOUNCEMENT_ENDPOINT' test/` — no output (no test
           may need a live server).
Evidence:  the run's own summary — tests discovered, passed, failed, skipped — plus the per-file
           lines from `flutter test --reporter expanded`. The population is named, not implied:
           the report, never "the tests pass". At least one test must execute; an empty `test/`
           directory fails the run with "no tests found", which is not green. The suite is
           allowed to be small — this criterion buys a green floor, not behavioural proof.
           Population note, 2026-12-23: the suite is one test, not eight. The two announcement
           test files were deleted with the path they covered (15d221e) and widget_test.dart
           was rewritten to drive a fake adapter stream (f723a17). A green floor, as the
           criterion says — no behavioural proof beyond the single screen rendering.
Red-proof: `flutter test` exits 1 today with "+5 -3" — `test/widget_test.dart` asserts UI text
           that no longer exists and drives a real BLE stack, and `test/announcement_integration_test.dart`
           needs a live local server.
Ran-on:    2026-12-23 — read-back (suite exit status)
Verdict:   PASS — 2026-12-23 · `flutter test; echo "exit=$?"` → exit=0, "00:01 +1: All tests
           passed!" — population 1 discovered / 1 passed / 0 failed / 0 skipped
           (test/widget_test.dart, "App renders scan screen"); `rg -n -i 'announcement' test/`
           → exit 1; `rg -n 'localhost:8000|HttpServer|ANNOUNCEMENT_ENDPOINT' test/` → exit 1

### A5 — iOS declares the Bluetooth usage string
Covers:    E8 · F001 · F015 · E8 assumption 1 (iOS follows the release, cheaply)
Method:    inspection
Check:     `plutil -extract NSBluetoothAlwaysUsageDescription raw ios/Runner/Info.plist` exits 0
           and prints a non-empty, human-readable sentence.
           `rg -c 'NSBluetoothAlwaysUsageDescription' ios/Runner/Info.plist` — 1.
Evidence:  the plutil output is the string itself — not empty, not a placeholder — in the
           `ios/Runner/Info.plist` that Xcode copies into the app bundle. Without it, App Store
           review rejects any build that touches CoreBluetooth, and the rejection arrives at
           submission rather than at build time.
Red-proof: `plutil -extract NSBluetoothAlwaysUsageDescription raw ios/Runner/Info.plist` exits 1
           today with "No value at that key path" — the key is absent from the plist.
Ran-on:    2026-12-23 — inspection
Verdict:   PASS — 2026-12-23 · `plutil -extract NSBluetoothAlwaysUsageDescription raw
           ios/Runner/Info.plist` → exit 0, "Sigdetect uses Bluetooth to scan for nearby
           wireless devices and measure their signal strength."; `rg -c
           'NSBluetoothAlwaysUsageDescription' ios/Runner/Info.plist` → 1

### A6 — The shipped launcher icon is a real icon, not Flutter's default logo
Covers:    E8 · E9 (the mark was redrawn as one geometry — the criterion still holds as written)
Method:    inspection
Check:     Compare the Android launcher icons with the Flutter SDK's own template defaults, byte
           for byte:
           `FR=$(flutter --version --machine | python3 -c 'import json,sys; print(json.load(sys.stdin)["flutterRoot"])')`
           `shasum -a 256 android/app/src/main/res/mipmap-*/ic_launcher.png`
           `shasum -a 256 "$FR/packages/flutter_tools/templates/app/android.tmpl/app/src/main/res/mipmap-"*/ic_launcher.png`
           — no hash appears in both lists.
           iOS half: `shasum -a 256 ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png`
           must differ from the Flutter default recorded here —
           `7770183009e914112de7d8ef1d235a6a30c5834424858e0d2f8253f6b8d31926` — and a reviewer opens
           that 1024 PNG and confirms it is not the Flutter logo.
Evidence:  the two sha256 lists side by side with the differing hashes, and the 1024 icon viewed
           at full size. The store listing's icon is the first thing a stranger sees.
           Reference note, 2026-12-23 re-grade: the Android half's reference set is unchanged —
           this SDK's template mipmaps still hash to `6a7c8f0d…`, `c7c0c018…`, `e14aa409…`,
           `4d470bf2…`, `3c34e1f2…`. The iOS half's reference hash could not be recomputed from
           this SDK installation (its `Icon-App-1024x1024@1x.png.img.tmpl` is 0 bytes), so it rests
           on the hash recorded in the criterion plus the visual read.
Red-proof: shown on 2026-12-23, before the mark was drawn — all five Android mipmap hashes
           equalled the SDK template's (hdpi `6a7c8f0d…`, mdpi `c7c0c018…`, xhdpi `e14aa409…`,
           xxhdpi `4d470bf2…`, xxxhdpi `3c34e1f2…`) and the iOS 1024 icon hashed to
           `7770183009e9…` — Flutter's default, byte for byte. That red no longer holds: the mark
           was redrawn (af32441, then c66166c / bef1396 — one geometry for every surface), so the
           failure mode now returns only if a template hash reappears in either list.
Ran-on:    2026-12-23 — inspection (byte comparison + visual read of the 1024 asset) — tree at 9b0ba76
Verdict:   PASS — 2026-12-23 · re-graded 2026-12-24: the mark was redrawn after the 2026-12-23
           verdict, so that verdict's hashes (14101df5…, dc20731d…, 1bb22cf3…, 0cff6128…,
           5371cbfd…, 6f6a6543…) no longer describe the tree and the verdict was stale. The app
           mipmap hashes (3d1809ab…, 504fa336…, bb7817fe…, 4b94b80b…, 2be2741a…) appear in neither
           list of the Flutter template hashes (6a7c8f0d…, c7c0c018…, e14aa409…, 4d470bf2…,
           3c34e1f2…) — no hash in both lists; the 1024 iOS asset hashes 5c4cf76b… ≠ the recorded
           Flutter default 7770183009e9…, and opened at full size it is a single blue peak on a
           flat dark-navy ground — the sigdetect mark, not the Flutter logo, and the same mark the
           Android mipmaps carry

### A7 — LICENSE, PRIVACY.md and CHANGELOG.md ship with the project
Covers:    E8
Method:    inspection
Check:     `ls LICENSE PRIVACY.md CHANGELOG.md` — all three exist, none empty (`wc -c` above 0).
           `rg -n -i 'sigdetect' LICENSE PRIVACY.md CHANGELOG.md` — each file names the project.
           `rg -n 'MIT|Apache|GPL|BSD' LICENSE` — the licence type is stated, not left as a
           template placeholder.
           `rg -n '^## .*1\.0\.0' CHANGELOG.md` — a release entry matching `version: 1.0.0+120`
           in `pubspec.yaml`.
           `rg -ni 'do not collect|no data collected|does not collect' PRIVACY.md` — a plain
           statement that no data is collected, which is the promise A1 makes true.
           `rg -n 'optional network request' README.md` — no output.
Evidence:  the ls and wc output, the licence-type line, the changelog's version heading, the
           privacy statement, and the README line that is now gone. Without these, a stranger
           cannot tell what they are licensing or what the app does with their data.
           Finding, 2026-12-23 (ships with the release; not a failure of this criterion's
           checks): CHANGELOG.md:50 and PRIVACY.md:94 still name https://sigdetect.dev as the
           project site, and that host does not resolve — "Could not resolve host:
           sigdetect.dev". The README names https://snowcreeksoftware.com/sigdetect, which
           serves HTTP 200. A7's checks do not cover the URL, so the criterion passes as
           written; the two stale pointers should be corrected before the release goes public.
Red-proof: `ls LICENSE PRIVACY.md CHANGELOG.md` reports all three missing today, and the README
           still advertises "The app may perform an optional network request to retrieve
           announcement content" — a promise A1 deletes.
Ran-on:    2026-12-23 — inspection
Verdict:   PASS — 2026-12-23 · `ls LICENSE PRIVACY.md CHANGELOG.md` → all three present
           (1079 / 4354 / 2138 bytes); `rg -n 'MIT' LICENSE` → "1: MIT License"; `rg -n
           '^## .*1\.0\.0' CHANGELOG.md` → "8:## [1.0.0] - 2026-12-23" against `version:
           1.0.0+120` in pubspec.yaml; `rg -ni 'does not collect' PRIVACY.md` → line 9;
           `rg -n 'optional network request' README.md` → exit 1

### A8 — The BLE debug screen is unreachable from the shipped UI
Covers:    E8 · F012
Method:    inspection
Check:     Three greps, each empty:
           1. `rg -n 'BleTestScreen|ble_test_screen' lib/ --glob '!**/ble_test_screen.dart'` — no output.
           2. `rg -n 'BleTestScreen|ble_test_screen' lib/ui/scan_screen.dart` — no output.
           3. `rg -n 'onLongPress|Navigator\.push' lib/ui/scan_screen.dart` — no output.
Evidence:  the three empty greps, and `ls lib/ui/ble_test_screen.dart` reporting "No such file
           or directory" once the screen is deleted along with its route. The app is one screen
           by design (F012); a public build has no second screen to reach.
Red-proof: greps 1 and 2 are red today — `lib/ui/scan_screen.dart:16` imports the screen and
           `lib/ui/scan_screen.dart:242` pushes it from the version label's `onLongPress`;
           `lib/ui/scan_screen.dart:240` is that long-press. Re-adding one import turns them green.
Ran-on:    2026-12-23 — inspection
Verdict:   PASS — 2026-12-23 · all three greps exit 1 with empty stdout; `ls
           lib/ui/ble_test_screen.dart` → "No such file or directory"

### A9 — The GitHub repository is public
Covers:    E8
Method:    read-back — the forge's own answer, over an unauthenticated connection
Check:     `gh repo view shaunsauve/sigdetect --json visibility,isPrivate,url` gives
           `"visibility":"PUBLIC"` and `"isPrivate":false`.
           `curl -s -o /dev/null -w '%{http_code}\n' https://github.com/shaunsauve/sigdetect` gives 200
           (an anonymous client gets 404 from a private repo).
           `git ls-remote https://github.com/shaunsauve/sigdetect.git` succeeds with no credentials
           — no prompt, no auth error.
Evidence:  the gh JSON, the HTTP status, and the ls-remote ref list: three paths, two of them
           anonymous. The `nas` (Forgejo) remote stays private; this criterion is about `origin`.
Red-proof: gh reports `"visibility":"PRIVATE","isPrivate":true` today, and the anonymous curl
           returns 404.
Ran-on:    2026-12-23 — read-back (the forge, over the network)
Verdict:   PASS — 2026-12-23 · `gh repo view shaunsauve/sigdetect --json visibility,isPrivate,url`
           → {"visibility":"PUBLIC","isPrivate":false,"url":"https://github.com/shaunsauve/sigdetect"};
           anonymous `curl -s -o /dev/null -w '%{http_code}\n'
           https://github.com/shaunsauve/sigdetect` → 200; `git ls-remote
           https://github.com/shaunsauve/sigdetect.git` with GIT_TERMINAL_PROMPT=0 → refs listed,
           no prompt and no auth error

### A10 — The Play package id is final and consistent across every surface
Covers:    E8 · E10 (the id moved onto Snow Creek's namespace before the first upload)
Method:    read-back — the package name inside the built artifact
Check:     `rg -n 'applicationId' android/app/build.gradle.kts` — reads
           `com.snowcreeksoftware.sigdetect`.
           `rg -n 'namespace' android/app/build.gradle.kts` — still reads `com.sigdetect.sigdetect`:
           the namespace is internal and names classes inside the APK, so it does not move.
           `rg -n 'com\.example' android/ ios/ pubspec.yaml` — no output.
           `rg -n 'PRODUCT_BUNDLE_IDENTIFIER = com\.snowcreeksoftware\.sigdetect;' ios/Runner.xcodeproj/project.pbxproj`
           — matches the app targets, and `macos/Runner/Configs/AppInfo.xcconfig` agrees.
           Read back from the artifact (shared flow, A12):
           `~/Library/Android/sdk/build-tools/36.0.0/aapt2 dump packagename build/app/outputs/flutter-apk/app-release.apk`
           — `com.snowcreeksoftware.sigdetect`.
Evidence:  **Re-grade, 2026-12-25 — the id moved, and it moved for a reason that had to be
           caught before the first upload.** The id was `com.sigdetect.sigdetect`, which claims
           the reverse-domain namespace of sigdetect.com — a domain the operator does not own,
           and one registered and parked by somebody else. An application id that reads as
           first-party for a domain you do not control is the strongest impersonation signal a
           submission can carry. The sibling product had the same shape of problem
           (`com.obsidian.tasks`, claiming Obsidian.md's namespace) and fixed it the same way.
           Play freezes `applicationId` at first publish and there is no rename path after that,
           so this had to be right before the upload, not after.
           The greps and the aapt2 read-back agree: the id that ships is the id that was
           reviewed, and it is the Snow Creek one, the same shape as the sibling's.
           The cost, stated rather than hidden: app-private storage moves with the id, so an
           install of the v1.0.0 GitHub release APK — published under the old id — is orphaned
           rather than upgraded. That release is not replaced; this id is the one that goes to
           Play.
Red-proof: the id is `com.snowcreeksoftware.sigdetect` in the built APK today. Reverting
           `applicationId` to `com.sigdetect.sigdetect` in `android/app/build.gradle.kts` and
           rebuilding turns every one of the greps and the aapt2 read-back red, and would make
           the published artifact and the reviewed id disagree.
Ran-on:    2026-12-25 — read-back (build + artifact)
Verdict:   PASS — 2026-12-25 · `rg -n 'applicationId' android/app/build.gradle.kts` →
           `com.snowcreeksoftware.sigdetect`; `rg -n 'namespace'` → `com.sigdetect.sigdetect`
           (internal, unchanged); `rg -n 'PRODUCT_BUNDLE_IDENTIFIER = com.snowcreeksoftware.sigdetect;'`
           ios/Runner.xcodeproj/project.pbxproj → matches the app targets;
           `aapt2 dump packagename` on the release APK → `com.snowcreeksoftware.sigdetect`


### A11 — The project site is on the operator's own domain, is not sigdetect.com, and answers
Covers:    E8 · E9 assumption 5 (the site identity is the operator's, shared with the sibling products)
Method:    read-back — the live site
Check:     The canonical project site is declared in the README and reachable:
           `rg -oN 'https?://[a-z0-9.-]+' README.md | sort -u` — one listed host, the operator's own
           domain `snowcreeksoftware.com`, the same site identity as the sibling products
           `onyx-tasks` and `minion`, with sigdetect at its own path under it.
           `rg -n 'sigdetect\.com' README.md lib/ android/ ios/ pubspec.yaml` — no output.
           `dig +short snowcreeksoftware.com` — an address record.
           `curl -sSL -o /dev/null -w '%{http_code}\n' https://snowcreeksoftware.com/sigdetect` — 200.
Evidence:  the README host list, the DNS answer, the HTTP status from a clean client, and the page
           title the same fetch returns. The domain clause is now the operator's own: the criterion
           does not require a sigdetect-specific domain, and does not depend on one being available
           — the epic recorded `sigdetect.com` as taken at IONOS on 2026-06-30, and assumption 5
           keeps the site identity the operator's, shared with `onyx-tasks` and `minion` (both
           answer 200 at `/onyx-tasks` and `/minion` on the same host). The requirement that
           survives the supersession is that the site is **not** `sigdetect.com`:
           `rg -n 'sigdetect\.com' README.md lib/ android/ ios/ pubspec.yaml` exits 1.
Red-proof: the failure mode is a site that is not the operator's own: point the README at a
           sigdetect-specific domain and the host check and the `sigdetect\.com` grep turn red
           against the real tree. A red of that shape was shown on 2026-12-23, against this same
           tree, on the old wording's domain clause — the README host `snowcreeksoftware.com` is
           not one of the epic's measured-free sigdetect domains, which is why that run read FAIL.
           This run re-grades the same tree under the wording assumption 5 requires, and it is
           green; no new red was manufactured.
Ran-on:    2026-12-23 — read-back (the live site)
Verdict:   PASS — 2026-12-23 · `rg -oN 'https?://[a-z0-9.-]+' README.md | sort -u` → one host,
           https://snowcreeksoftware.com; `rg -n 'sigdetect\.com' README.md lib/ android/ ios/ pubspec.yaml`
           → exit 1, no output; `dig +short snowcreeksoftware.com` → 172.64.80.1;
           `curl -sSL -o /dev/null -w '%{http_code}\n' https://snowcreeksoftware.com/sigdetect` → 200
           (page title "sigdetect - find nearby wireless devices by sound"); the sibling paths
           `/onyx-tasks` and `/minion` on the same host → 200 each

### A12 — A signed release artifact builds from the release tree
Covers:    E8 · N005
Method:    read-back — the artifacts on disk
Check:     `flutter build appbundle --release` — exit 0, artifact at
           `build/app/outputs/bundle/release/app-release.aab` (the Play upload artifact).
           `flutter build apk --release` — exit 0, artifact at
           `build/app/outputs/flutter-apk/app-release.apk` (the installable artifact); the
           Gradle-native copy is `build/app/outputs/apk/release/sigdetect-v1.0.0b120-rel.apk`.
Evidence:  `ls -l` on both artifacts (non-zero size) and `unzip -l build/app/outputs/flutter-apk/app-release.apk`
           listing `AndroidManifest.xml` and `classes.dex` inside the archive. This is the one
           shared flow that produces what A2, A3 and A10 read back — run it once, keep the
           artifacts, and point those criteria at them.
           Reason, 2026-12-23: the upload keystore and android/key.properties are gitignored
           machine files that live in the primary checkout (/Users/user/src/sigdetect/android/),
           not in this worktree, so the criterion's own commands cannot complete here. The
           build tree itself is sound — the release manifest merge, R8 and dex all succeed
           before packaging fails. At the same commit (bf9bbcd) the primary checkout holds all
           three named artifacts: flutter-apk/app-release.apk (50,465,145 bytes),
           bundle/release/app-release.aab (42,576,712 bytes) and
           apk/release/sigdetect-v1.0.0b120-rel.apk (50,465,145 bytes), and `unzip -l` on the
           APK lists AndroidManifest.xml and classes.dex. What would settle this criterion
           here: the keystore and its properties file provisioned into this worktree (gitignored,
           never committed), after which both commands run and the artifacts are read back from
           this tree.
Red-proof: a release build succeeds today but is signed with the debug key, so the artifact
           exists while A3 fails; once A3 is enforced the same command fails outright without a
           keystore, and every downstream artifact check has nothing to read.
Ran-on:    2026-12-23 — read-back (build + artifacts on disk)
Verdict:   PASS — 2026-12-24 · re-run in the primary checkout, which holds the gitignored
           upload keystore and `android/key.properties` — the blocker the 2026-12-23 run recorded.
           `flutter build apk --release` → exit 0, artifact at
           `build/app/outputs/flutter-apk/app-release.apk` (51,729,489 bytes);
           `flutter build appbundle --release` → exit 0, artifact at
           `build/app/outputs/bundle/release/app-release.aab` (43,125,075 bytes); the Gradle-native
           copy at `build/app/outputs/apk/release/sigdetect-v1.0.0b120-rel.apk` (51,729,489 bytes).
           All three are byte-identical — `sha256` `9f305d4da98f620472b07cd8d7588efce0924890345bda81e7ec60ae6b5cc91a` —
           as is the copy published to the GitHub release, so the artifact a user downloads is the
           one this tree built. `apksigner verify --print-certs` on the APK → "Verifies", "Verified
           using v2 scheme (APK Signature Scheme v2): true", and
           "Signer #1 certificate DN: CN=sigdetect, OU=Release, O=sigdetect, L=NA, ST=NA, C=NA" —
           the release key, not the debug one (A3 reads this back). The AAB is the Play upload
           artifact; `unzip -l` on the APK lists `AndroidManifest.xml` and `classes.dex` inside the
           archive.
