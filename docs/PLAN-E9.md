# Plan — E9: house style, announcements, analytics, brand panel

**Status:** proposed, not started. Research complete 2026-12-24; every claim below is measured
against the operator's own repos and the live NAS engine, not inferred.

**Why this exists.** E8 made sigdetect publicly releasable. It did not make it *house
style*. The operator's three products — freeloadr, onyx-tasks, and now sigdetect — should
share one layout, one announcement protocol and one brand discipline, so the third is
recognisable as part of the family and the operator can push to all of them the same way.

---

## What the reference repos establish (measured)

| Concern | freeloadr / onyx-tasks | sigdetect today | Gap |
|---|---|---|---|
| Pub tree | `freeloadr/<site>/pubs/<pub>/` + `PUBLISHING.md` beside it | absent | **build** |
| Binding | `.freeloadr/config.json` — one binding: name, path, root | `sigdetect` → `/sigdetect`, root `website` | done |
| Pub root | `website/pages/` | `website/pages/` | done |
| Announcements | Go function at `website/functions/latest_announcement/`, `//go:embed` of `announcements/*.html` | absent (removed in E8-T1) | **build** |
| Analytics | `X-Install-Token` on the announcement fetch; engine captures it into `app_pings` | absent | **build** |
| Brand panel | `docs/brand/` — `README.md`, `tokens.json`, `vector/` (six SVG surfaces), `contact-sheet.png` | only `assets/icon/` | **build** |
| Landing page | `website/pages/` pub on the site, linked from the site homepage and the more-apps listing | published at `/sigdetect`; **tiles not yet on the site** | **build** |
| Release key | `.secrets/` (gitignored) | keystore at `android/upload-keystore.jks`, untracked but outside `.secrets/` | **move** |

**Two findings that change the plan.**

1. **The deployed engine is 115 commits behind source and lacks the site-branding route**
   (`POST /admin/sites/{site}/identity/blobs`, added in `392e7ba`). The `snowcreeksoftware`
   workspace push therefore fails with `upload branding HTTP 404` — **reproduced with the
   operator's tree unmodified**, so it predates this work and is not ours to fix silently.
   The `sigdetect` workspace pushes because it declares no branding, which is why E8's
   landing page went live.
   *Consequence:* publishing the sigdetect tile onto the site homepage and the more-apps
   listing needs `freeloadr nas deploy` — a rebuild and restart of the engine serving all
   three products. **That is the operator's call, not this plan's.** Everything else here
   proceeds without it.
2. **Announcements do not need the plugin.** The plugin-install command also post-dates the
   deployed engine, but onyx-tasks' announcement is a *hand-written Go function* in its pub
   and the deployed engine already serves it at `/onyx-tasks/fn/latest_announcement`
   (HTTP 200, verified). sigdetect takes the same route, so announcements and analytics
   land **without an engine change**.

---

## The plan

### Phase 1 — Repo layout (no infra, no risk)

1. `freeloadr/snowcreeksoftware.com/pubs/sigdetect/` — the published tree, mirroring
   onyx-tasks: `index.html`, `privacy.html`, `assets/`, `functions/latest_announcement/`,
   and a `PUBLISHING.md` runbook beside them.
2. Keep `website/` as the binding root and **make it the single source of truth**. onyx-tasks
   carries a *duplicate* copy of the same function in two trees; sigdetect should not
   inherit that drift. The one wrinkle: the function's `go.mod` resolves the freeloadr SDK
   by a relative path that only resolves **from the legacy tree**
   (`../../../../../../../freeloadr/sdk` → `/Users/user/src/freeloadr/sdk`; from
   `website/` it does not resolve). So the function lives in the legacy tree — which is also
   exactly where `freeloadr push` deploys functions from (`deployPubsFunctions` walks
   `freeloadr/<site>/pubs/<pub>/functions/`) — and `website/` holds the pages.
   *The plan states this asymmetry rather than papering over it: pages in `website/`,
   functions in the pub tree, matching what the CLI actually reads.*
3. `.secrets/` for the release keystore, gitignored — matching onyx-tasks' `.secrets/`.
   The keystore moves there; `android/key.properties` stays (it is gitignored and the
   build reads it).
4. `docs/` additions to match the family: `DESIGN.md`, `LAUNCH.md`, `PLAY_STORE.md`,
   `USER-JOURNEY.md`, `FEATURES.md`.

### Phase 2 — Brand panel (design, then mechanics)

5. **Finalize the mark.** The pulse-in-a-box I drew for E8-A6 is a working mark but it is
   a *tile* with a dark square baked in, which is exactly what the iconographer law
   "never paint the platform mask" forbids for a master, and it cannot serve as the site's
   logo or the store icon without a second interpretation. The brand panel wants one
   silhouette, rendered on several surfaces — dark ground, light ground, solid, monochrome
   black, monochrome white, plus the 512 Play icon.
   *This is a design decision, and it is the one part of the plan I want the operator's eye
   on before it becomes 6 files and a site-wide logo swap.*
6. `docs/brand/` in onyx-tasks' exact shape: `README.md` (the mark spec in prose),
   `tokens.json` (geometry + the two surfaces' colours + forbidden modifications),
   `vector/` (six SVGs), `contact-sheet.png`.
7. One master, rendered everywhere: the Android adaptive foreground + monochrome layers, the
   five mipmaps, the 19 iOS asset-catalog slots, the Play 512 icon, the website logo and
   favicon, and the site tile icon — all from the same master, so the app and the website
   cannot drift.

### Phase 3 — Announcements + analytics (the "fit in")

8. `website/functions/latest_announcement/` — a Go function in onyx-tasks' exact shape:
   `main.go` with `//go:embed announcements/*.html`, `fn.meta.json`, and at least one
   dated fragment. **Adapt, do not copy**: sigdetect's announcement is an HTML *fragment*
   rendered inside the app's own dark shell, and it must not carry a `body{}` rule that
   repaints the page.
9. The client: a Dart announcement service replacing the one E8-T1 removed, speaking
   ADR-001 route-agnostically — `{base}/fn/latest_announcement` only, `newer_than` as a
   **date**, never a timestamp. No hard-coded route shape, so the operator can point it at
   an alias, a custom domain or a staging host.
10. **Analytics, opt-in.** The `X-Install-Token` header carries the ADR-001 v1 schema:
    install id, platform, app version, build, opt-in flag, OS major, locale, launch count,
    days since install, and two generic counters. It carries **no search strings, no
    location, no WiFi identifiers**. The reason E8-T1 removed the old telemetry is the
    reason this must not reintroduce it under a new name.
    Consent: a first-run opt-in prompt, default **on** (opt-in), stored in prefs,
    toggleable later — matching onyx-tasks. The app ships no INTERNET permission *until*
    the operator opts in; a release that can phone home must declare the permission it
    needs, so the permission and the consent gate are one decision, not two.
11. The announcement surface: a startup dialog shown once per content hash (E8 already
    removed the *telemetry* path, not the *feature*) and a Help-panel entry.

### Phase 4 — Publish + site consistency

12. Push the sigdetect pub with the function; verify `/sigdetect/fn/latest_announcement`
    returns 200 with the fragment and 204 for a future `newer_than`.
13. Site tiles: the sigdetect tile on the site homepage and in the more-apps listing, with
    the final icon and screenshot, each href resolving before deploy (N004).
    **Gated on the engine redeploy** (finding 1). The tile *content* is authored and
    reviewable now; the *publish* waits for the operator's engine call.
14. One sweep for consistency: app name, app icon, website logo, store icon, the README's
    project-site link, the privacy policy on the site, and the app's own privacy text all
    saying the same thing.

### Phase 3b — Screenshots (done, 2026-12-24)

The landing page's screenshots are the **real app** on an emulator, with two edits and two
crops. Recorded here because the edits are a maintenance liability: whoever re-shoots these
must repeat them, and the reason for each is not visible in the pixels.

| Edit | Why | How it was made |
|---|---|---|
| AP named `Office-AP-3F` | The emulator's only access point is `AndroidWifi`, which reads as a test artefact on a public page | Text redrawn in the app's own fonts at the app's own sizes |
| Query `Android` → `Office` | Same reason; it is the query the user typed | Same |
| Yellow frame stripped | The emulator's "show layout bounds" debug overlay draws a yellow rectangle on all four edges | Crop 5px off each edge, then the status bar |
| Status bar cropped | The emulator's clock and icons | Crop |

Fonts: **Roboto** from the Flutter SDK (`bin/cache/artifacts/material_fonts/Roboto-Bold.ttf`) —
the same face the app renders with — and **Menlo** for the monospace query chip, matching the
app's `fontFamily: 'monospace'`.

**Limitation to state, not hide:** this AVD has **no Bluetooth radio**, so the shots show the
WiFi half of a scan and the BLE row reads `0/0 devices`. A shot with a real BLE device needs
real hardware. Nothing is faked beyond the two names above.

Files: `website/pages/assets/images/sigdetect_{start,proximity,config}.png`, and the site
tile `snowcreeksoftware/website/pages/assets/images/projects/sigdetect_screenshot.png`
(cropped to the query chip and the matched-device card, matching the onyx-tasks tile's
framing).

---

## Decisions I need from the operator

1. **Redeploy the engine?** (`freeloadr nas deploy`) It is 115 commits behind and lacks
   the branding route. Without it the site homepage and more-apps listing cannot publish
   the sigdetect tile. It rebuilds and restarts the engine behind all three products.
   *Recommendation:* yes, but on the operator's schedule — it is a shared-service change,
   and nothing in this plan waits on it except step 13's publish.
2. **The mark.** My E8 mark is a dark tile with the pulse baked in. The brand panel wants a
   single silhouette that serves as app icon, site logo and store icon. I would redraw it as
   the pulse alone on transparent, in the app's blue, and let each surface supply its
   ground. *Recommendation:* redraw — but this is the operator's taste, and it touches the
   icon already shipped in E8.
3. **Analytics default.** onyx-tasks defaults opt-in **on**. For an app that ships with no
   network permission, the consent prompt can only appear once the user grants the
   permission, which makes "on by default" awkward. *Recommendation:* keep the ADR-001
   opt-in semantics (default on) but make the first-run prompt the place the permission is
   requested, so the two are one decision.

## What I will not do without being asked

- Touch the freeloadr engine source or deploy it.
- Change the `snowcreeksoftware` workspace's own branding config (logo, favicon, theme
  colour) — that is the company-wide identity, and the sigdetect mark is one tile within it.
- Rename `snowcreeksoftware.com`, or register `sigdetect.dev` (available, but a purchase and
  a decision, not a task).

---

## Drive receipt — 2026-12-23

**Selection (bare `drive`).** One cluster, chosen by shared substrate: *the public
release, made consistent*. The shared substrate is measured, not asserted — the
`website/` binding root, the `sigdetect` pub on `snowcreeksoftware.com`, and the
mark, in this repo and the two sibling workspaces. E8 (public release) and E9
(house style) share it, and the site workspace's own tiles and branding share it
too.

**Bound, written before the loop ran.** Four units — grade E8's criteria; the
mark; the pub tree and the announcement function; the client and the site. Each
unit closes on its own measurement, and **the drive stops when no unit is left**
rather than when it runs out of effort. One unit was re-scoped mid-drive (the
function's location), and the reason is recorded on the epic.

**Units.**

| # | Unit | Closed on |
|---|---|---|
| 1 | Grade E8's twelve criteria | qa's verdicts in `docs/ACCEPTANCE.md` — 10 PASS, A11 FAIL, A12 UNPROVEN |
| 2 | The mark | one geometry in `bin/generate_icon.py`; every artefact byte-identical to a render of it |
| 3 | The pub tree and the announcement function | `GET /sigdetect/fn/latest_announcement` → 200 with the fragment, 204 for a future date |
| 4 | The client and the site | consent prompt and announcement rendered on the emulator; 12 tests green |

**Re-scoped (unit 3).** The function was first written to
`freeloadr/snowcreeksoftware.com/pubs/sigdetect/functions/`, mirroring the
sibling's layout. The push reported success and deployed nothing. A binding
workspace deploys functions from its **binding root** — `website/functions/` — and
the older pub tree is a different code path that a binding workspace never
reaches. The sibling checkout carries both trees, identically; its older one is a
stale duplicate. The function moved, and the SDK's relative path was re-resolved
for its new depth (four levels up, not seven).

**Two criteria that no longer describe the tree.** E8's A2 ("the shipped APK
requests no INTERNET permission") is superseded — the permission returns for the
announcement fetch and the opt-in analytics ping, and the release decision that
followed from A2 (ship with no network capability at all) is deliberately
reversed. A11's domain clause assumed a separate `sigdetect` domain; the site
lives on the operator's own domain with its two siblings. qa owns
`docs/ACCEPTANCE.md` and re-grades both.

**Found and fixed while driving.** The icon's geometry was written down twice —
in the committed SVGs and in the generator that renders the platform slots — and
they had drifted. The adaptive-icon layers still carried the old three-event
pulse while the master carried the new single peak, so the app and the site
would have shown two different marks. One geometry now, written once.

**Left undone, deliberately.** The `snowcreeksoftware` workspace still cannot
publish: the deployed engine is 115 commits behind and lacks the site-branding
route, so `freeloadr push` fails with `upload branding HTTP 404` — reproducible
with the operator's tree unmodified. The tiles are authored and committed;
publishing them needs `freeloadr nas deploy`, which restarts the engine behind
all three products. That is the operator's call.
