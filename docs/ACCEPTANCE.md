# Acceptance Criteria

**Scope:** epic E8 — *Public Release — Unbranded Generic Edition* (`docs/EPICS.md`). Twelve
criteria, A1–A12, each naming the check that closes it and the evidence that counts. Authored
2026-12-23; all twelve were run on 2026-12-23 and carry a verdict below.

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

### A1 — The announcement/telemetry path is gone; nothing leaves the device
Covers:    E8 · F022 · F023 · E8 assumption 2 (the hook is removed, not repointed at a backend)
Method:    inspection
Check:     Run all four greps; each must print nothing and exit 1.
           1. `rg -n 'AnnouncementService|announcement_service|checkForAnnouncement' lib/ test/` — no output.
           2. `rg -n 'package:http|package:geolocator|package:network_info_plus|example\.com' lib/` — no output.
           3. `rg -n '^  (http|flutter_html|geolocator|network_info_plus):' pubspec.yaml` — no output.
           4. `rg -n 'ann_install_id|ann_invocation_count|ann_cached_html|ann_dismissed_html' lib/` — no output.
Evidence:  the four greps exit 1 with empty stdout; `ls lib/services/announcement_service.dart`
           reports "No such file or directory"; `rg -n -i 'announcement' lib/ui/scan_screen.dart`
           is empty — the startup announcement dialog goes with the path that fed it, and with it
           the last `flutter_html` use. Grep 3 deliberately excludes `device_info_plus`: it stays,
           because `lib/services/wifi_scanner.dart` and `lib/state/app_state.dart` use it for
           Android SDK-level logic, not telemetry.
Red-proof: the greps are red today — they name `lib/services/announcement_service.dart`, the
           `AnnouncementService.checkForAnnouncement` call in `lib/state/app_state.dart:219`, the
           `http` / `flutter_html` / `geolocator` / `network_info_plus` entries in `pubspec.yaml`,
           and the `ann_install_id` pref keys. Re-adding one import turns any of them non-empty.
Ran-on:    2026-12-23 — inspection (this worktree)
Verdict:   PASS — 2026-12-23 · `rg -n 'AnnouncementService|announcement_service|checkForAnnouncement' lib/ test/`
           → exit 1, empty stdout; all four greps exit 1 empty, `ls lib/services/announcement_service.dart`
           → "No such file or directory", `rg -n -i 'announcement' lib/ui/scan_screen.dart` → exit 1

### A2 — The shipped APK requests no INTERNET permission
Covers:    E8 · F015 · N004
Method:    read-back — the built release APK's own manifest
Check:     Build the release APK (shared flow, A12): `flutter build apk --release`. Then
           `~/Library/Android/sdk/build-tools/36.0.0/aapt2 dump permissions build/app/outputs/flutter-apk/app-release.apk`
           lists no `android.permission.INTERNET`.
           Source half: `rg -n 'android.permission.INTERNET' android/app/src/main/AndroidManifest.xml` — no output.
Evidence:  the aapt2 dump lists only the Bluetooth, location and WiFi-state permissions. That
           makes A1's claim platform-enforced: an app with no INTERNET permission cannot open a
           socket, so no telemetry can escape even if a call site were missed. Flutter's own
           `android/app/src/debug/AndroidManifest.xml` and `android/app/src/profile/AndroidManifest.xml`
           keep INTERNET for hot reload — correct, and in no release artifact.
           Read-back provenance, 2026-12-23: the release APK read back is the one built from
           this commit (bf9bbcd) in the primary checkout — the release build run in this worktree
           stops at signing (A12) — and the release build run here did produce
           `build/app/intermediates/merged_manifests/release/processReleaseManifest/AndroidManifest.xml`,
           whose permission set is identical to the APK's and carries no INTERNET.
           Amendment, 2026-12-23 (E9 supersedes this criterion): the verdict holds the tree as
           it stands. E9 adds server-driven announcements and an opt-in analytics ping, and
           both need INTERNET, so "requests no INTERNET permission" will become false by design.
           The criterion must then say: "the release APK requests INTERNET, and the app makes
           no network request other than the announcement fetch and the opt-in analytics ping" —
           checked by `aapt2 dump permissions` showing INTERNET present, and by the request set
           being limited to those two paths. It must not keep the absolute wording, which would
           forbid the feature E9 adds.
Red-proof: `android/app/src/main/AndroidManifest.xml:19` carries the INTERNET uses-permission
           today, and the aapt2 dump of any release APK lists it.
Ran-on:    2026-12-23 — read-back (release build + aapt2)
Verdict:   PASS — 2026-12-23 · `aapt2 dump permissions` on the release APK → lists
           BLUETOOTH_SCAN, BLUETOOTH_CONNECT, BLUETOOTH, BLUETOOTH_ADMIN, ACCESS_FINE_LOCATION,
           ACCESS_COARSE_LOCATION, ACCESS_WIFI_STATE, CHANGE_WIFI_STATE only — no
           android.permission.INTERNET; `rg -n 'android.permission.INTERNET'
           android/app/src/main/AndroidManifest.xml` → exit 1, no output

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
Covers:    E8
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
Red-proof: all five Android mipmap hashes equal the SDK template's today (hdpi `6a7c8f0d…`,
           mdpi `c7c0c018…`, xhdpi `e14aa409…`, xxhdpi `4d470bf2…`, xxxhdpi `3c34e1f2…`), and the
           iOS 1024 icon hashes to `7770183009e9…` — Flutter's default, byte for byte.
Ran-on:    2026-12-23 — inspection (byte comparison + visual read of the 1024 asset)
Verdict:   PASS — 2026-12-23 · the app mipmap hashes (14101df5…, dc20731d…, 1bb22cf3…,
           0cff6128…, 5371cbfd…) appear in neither list of the Flutter template hashes
           (6a7c8f0d…, c7c0c018…, e14aa409…, 4d470bf2…, 3c34e1f2…) — no hash in both lists;
           the 1024 iOS asset hashes 6f6a6543… ≠ the recorded Flutter default 7770183009e9…,
           and opened at full size it is a blue signal-wave mark on dark navy, not the Flutter
           logo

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
Covers:    E8
Method:    read-back — the package name inside the built artifact
Check:     `rg -n 'applicationId|namespace' android/app/build.gradle.kts` — both read
           `com.sigdetect.sigdetect`.
           `rg -n 'com\.example' android/ ios/ pubspec.yaml` — no output.
           `rg -n 'TODO.*(application ?id|package ?id)' android/app/build.gradle.kts ios/Runner.xcodeproj/project.pbxproj` — no output.
           `rg -n 'PRODUCT_BUNDLE_IDENTIFIER = com\.sigdetect\.sigdetect;' ios/Runner.xcodeproj/project.pbxproj` — matches the app targets.
           Read back from the artifact (shared flow, A12):
           `~/Library/Android/sdk/build-tools/36.0.0/aapt2 dump packagename build/app/outputs/flutter-apk/app-release.apk`
           — `com.sigdetect.sigdetect`.
Evidence:  the four greps plus the aapt2 packagename read-back, which proves the id that ships
           is the id that was reviewed. A Play package id is permanent once the first upload
           lands, so this is the last moment to change it.
           Read-back provenance, 2026-12-23: the APK read back is the one built from this commit
           (bf9bbcd) in the primary checkout (the release build run in this worktree stops at
           signing — A12); the release build run here did produce
           `build/app/intermediates/merged_manifests/release/processReleaseManifest/AndroidManifest.xml`,
           whose package attribute is `com.sigdetect.sigdetect` — the same id the APK reports.
Red-proof: the id itself is already right, but the check is still red today —
           `rg -n 'TODO.*(application ?id|package ?id)'` still matches the "Specify your own
           unique Application ID" comment in `android/app/build.gradle.kts`, and no signed
           artifact exists to read the packagename back from.
Ran-on:    2026-12-23 — read-back (merged release manifest + aapt2 packagename)
Verdict:   PASS — 2026-12-23 · `aapt2 dump packagename` on the release APK →
           com.sigdetect.sigdetect; the release manifest merged by the build run here carries
           package="com.sigdetect.sigdetect"; `rg -n 'applicationId|namespace'
           android/app/build.gradle.kts` → both com.sigdetect.sigdetect; `rg -n 'com\.example'
           android/ ios/ pubspec.yaml` → exit 1; `rg -n 'TODO.*(application ?id|package ?id)'` →
           exit 1; `PRODUCT_BUNDLE_IDENTIFIER = com.sigdetect.sigdetect;` matches at
           ios/Runner.xcodeproj/project.pbxproj:498,680,702

### A11 — The project site lives on a domain that is not sigdetect.com
Covers:    E8
Method:    read-back — the live site
Check:     The canonical project site is declared in the README and reachable:
           `rg -oN 'https?://[a-z0-9.-]+' README.md | sort -u` — one listed host is the project
           site, on a domain from the epic's measured-free set (.app .dev .io .net .org .tech
           .tools .sh), not github.com and not a store URL.
           `rg -n 'sigdetect\.com' README.md lib/ android/ ios/ pubspec.yaml` — no output.
           `dig +short <host>` — an address record.
           `curl -sSL -o /dev/null -w '%{http_code}\n' https://<host>/` — 200.
Evidence:  the README host list, the DNS answer and the HTTP status from a clean client.
           Assumption: the epic fixes no TLD — it measured sigdetect.com as taken at IONOS on
           2026-06-30 and the eight alternatives above as free, so the host must come from that
           set. The epic's own mention of sigdetect.com is a record of the research, not a link,
           and sits outside this grep's scope.
           Amendment, 2026-12-23 (stale criterion, not a defect in the work): the criterion
           encoded an assumption the epic no longer holds — that sigdetect needs a domain of
           its own from the measured-free set. E9's assumption 5 supersedes it: the site
           identity is the operator's. snowcreeksoftware.com is where the sibling products
           onyx-tasks and minion live, the site was published at
           https://snowcreeksoftware.com/sigdetect, and the README names that URL. The
           criterion should say instead: "The canonical project site is declared in the README
           and reachable — on the operator's own domain, the same site identity as the sibling
           products onyx-tasks and minion, at the sigdetect path; the site must not be
           sigdetect.com and must not depend on a sigdetect-specific domain being available."
           Its checks then become: the README names one project-site host; that host is the
           operator's domain; `dig +short` resolves it; `curl` returns 200; and
           `rg -n 'sigdetect\.com' README.md lib/ android/ ios/ pubspec.yaml` stays empty.
Red-proof: the README names no URL at all today (`rg -c 'https?://' README.md` exits 1), so the
           first grep is empty and there is no host for the DNS or HTTP checks to hit.
Ran-on:    2026-12-23 — read-back (the live site)
Verdict:   FAIL — 2026-12-23 · `rg -oN 'https?://[a-z0-9.-]+' README.md | sort -u` → one host,
           https://snowcreeksoftware.com — not a domain from the epic's measured-free set
           (.app .dev .io .net .org .tech .sh), so the domain clause fails; every other clause
           passes: `rg -n 'sigdetect\.com' README.md lib/ android/ ios/ pubspec.yaml` → exit 1,
           `dig +short snowcreeksoftware.com` → 172.64.80.1, `curl -sSL -o /dev/null -w
           '%{http_code}\n' https://snowcreeksoftware.com/sigdetect` → 200 (page title
           "sigdetect - find nearby wireless devices by sound")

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
Verdict:   UNPROVEN — 2026-12-23 · `flutter build apk --release` → exit 1 at
           `:app:packageRelease`, "SigningConfig \"release\" is missing required property
           \"storeFile\""; `flutter build appbundle --release` → exit 1 at bundleRelease; no
           artifact is produced in this worktree, so nothing here can be read back
