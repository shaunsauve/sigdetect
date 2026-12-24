# Icon contact sheet — sigdetect

The launcher mark. One metaphor: **a pulse on a flat baseline** — the audio beat that
quickens as you close in on a device. The app's whole promise is that you hunt by ear, not
by eye, so the mark is a sound, not a signal.

Read as one thing at every size, one weight, one viewpoint, no letters.

## Files

| File | What it is |
|---|---|
| `master.svg` | The square master. Full bleed, no squircle, no shadow, no baked mask — the OS draws those. |
| `foreground.svg` | Android adaptive foreground, 108×108 viewBox. The same pulse, 64 dp wide, centred at 54,54. |
| `background.svg` | Android adaptive background, 108×108 viewBox, solid `#0B1220`. |
| `monochrome.svg` | The monochrome layer for themed icons: the same silhouette, one colour. |
| `play-store-512.png` | The Play listing icon — this mark, not a second interpretation. |

## The sheet

| View | File |
|---|---|
| 16 px, one colour | `sheet/sheet_16mono.png` |
| 48 dp on a light ground | `sheet/sheet_48light.png` |
| 48 dp on a dark ground | `sheet/sheet_48dark.png` |
| under a circle mask | `sheet/sheet_circle.png` |
| under a squircle mask | `sheet/sheet_squircle.png` |
| the monochrome layer alone | `sheet/sheet_mono.png` |
| the adaptive icon under a circle mask | `sheet/sheet_adaptive_circle.png` |

## Directions rejected, and why

- **The WiFi fan** (a dot under radiating arcs) — it is the category cliché for a wireless
  tool, and at 16 px it is indistinguishable from every other WiFi app on the phone. It
  names the category, not the product.
- **Concentric rings / a radar sweep** — a screen of rings is what every signal tool
  already uses, and a bare arc over a dot is the WiFi fan again.
- **A bullseye** — legible, but it says "target", and the app's promise is proximity, not
  a goal to hit. It also reads as a dartboard at small sizes.
- **An accelerating waveform** — the honest version of "the beat quickens", but at 16 px
  five beats merge into one smear. The single pulse carries the same idea and survives.

## Colour

`#0B1220` ground, `#4FC3F7` mark. The app's UI is dark with a blue accent, so the mark
belongs to its own product rather than to a category. The ground is a solid dark square
rather than a gradient: a launcher mask crops unpredictably, and a flat fill cannot band.

Monochrome is `#000000` — the themed-icon layer is tinted by the OS, so it ships as a
silhouette and takes the system's colour.
