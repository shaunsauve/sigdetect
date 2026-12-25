# Icon contact sheet — sigdetect

One metaphor: **a single beat on a flat baseline** — the audio pulse you hunt by.
The app's whole promise is that you home in on a device by ear, not by eye, so the
mark is a sound, not a signal icon. One weight, one viewpoint, no letters, no caption.

The beat is ONE peak, not a waveform. The old mark (a flat line, an up-spike, a
down-spike below the line, then flat again) carried three events; at 16 px they
merged into a scribble. One event survives.

## Files

| File | What it is |
|---|---|
| `master.svg` | The square master. Full bleed, the mark on the app's dark ground. No squircle, no shadow, no gloss, no baked mask — the OS draws those. |
| `logo.svg` | The mark alone on transparency, for the website. Same path data as the master. |
| `foreground.svg` | Android adaptive foreground, 108×108 viewBox. The master path, `translate(15.6 15.6) scale(0.15)`. |
| `background.svg` | Android adaptive background, 108×108 viewBox, solid `#0B1220`. |
| `monochrome.svg` | The themed-icon layer: the foreground's own path in one ink. Not a new drawing. |
| `play-store-512.png` | The Play listing icon — this mark, not a second interpretation. |

## Geometry

One path, everywhere:

    d="M 92 328 L 200 328 L 256 184 L 312 328 L 420 328"   stroke-width 56, round cap and join

- Master grid: 512×512. Ink bounds `x 64..448`, `y 156..356` — the box is centred on
  (256, 256), so the mark sits optically centred in the tile.
- Adaptive foreground: the same path scaled 0.15 and shifted by (15.6, 15.6). The ink
  lands in `x 25.2..82.8`, `y 39..69` — 57.6 × 30 dp, inside the 72 dp masked viewport
  and entirely within the 66 dp safe circle (farthest ink point 31.8 dp from the centre,
  radius 33). No OEM mask can clip it.
- `logo.svg` uses the master path with the ground dropped; its viewBox is cropped to the
  ink with 12 units of padding.

## The sheet

| View | File |
|---|---|
| 16 px, one colour — the favicon | `sheet/sheet_16mono.png` |
| 16 px, the monochrome layer in one ink | `sheet/sheet_16mono_ink.png` |
| 48 dp on a light ground | `sheet/sheet_48light.png` |
| 48 dp on a dark ground | `sheet/sheet_48dark.png` |
| the art under a circle mask | `sheet/sheet_circle.png` |
| the art under a squircle mask | `sheet/sheet_squircle.png` |
| the monochrome layer alone | `sheet/sheet_mono.png` |
| the adaptive icon under the 66 dp circle | `sheet/sheet_adaptive_circle.png` |

<p align="center">
  <img src="sheet/sheet_16mono.png" width="16" height="16" alt="16 px favicon">
  <img src="sheet/sheet_16mono_ink.png" width="16" height="16" alt="16 px monochrome">
  <img src="sheet/sheet_48light.png" width="48" height="48" alt="48 dp on a light ground">
  <img src="sheet/sheet_48dark.png" width="48" height="48" alt="48 dp on a dark ground">
  <img src="sheet/sheet_circle.png" width="48" height="48" alt="under a circle mask">
  <img src="sheet/sheet_squircle.png" width="48" height="48" alt="under a squircle mask">
  <img src="sheet/sheet_adaptive_circle.png" width="108" height="108" alt="adaptive icon under the 66 dp circle">
  <img src="sheet/sheet_mono.png" width="108" height="108" alt="the monochrome layer alone">
</p>

### What the renders show

- **16 px** — one peak on one line. The apex reads as a single filled tip with a thin
  notch under it; the arms read as one continuous baseline. Nothing breaks, nothing
  doubles, and the whole thing is one gesture.
- **48 dp, dark ground** — the peak is unmistakable, the baseline settles the shape, and
  the accent is strong against `#0B1220` (about 9:1).
- **48 dp, light ground** — the geometry is still crisp, but `#4FC3F7` on white is only
  about 2:1, so the mark reads soft. That is expected and is why the product's ground is
  dark everywhere it ships; on a light ground the mark is the monochrome layer's job.
- **Circle and squircle masks** — nothing is clipped. The mark clears the mask edge on
  both sides with the arms' tips well inside.
- **66 dp adaptive circle** — the mark is centred with a clear margin all round; the
  peak's tip reaches 15 dp above centre, the arm tips 24 dp either side.
- **Monochrome alone** — the same silhouette in one ink, no extra shapes. A themed
  icon is a recolour of this layer, not a redraw.

## Directions rejected, and why

- **The WiFi fan** (a dot under radiating arcs) — the category cliché for a wireless
  tool. At 16 px it is indistinguishable from every other WiFi app on the phone. It
  names the category, not the product.
- **Concentric rings / a radar sweep** — every signal tool already uses a screen of
  rings, and a bare arc over a dot is the WiFi fan again.
- **A bullseye** — legible, but it says "target", and the app's promise is proximity,
  not a goal to hit. It also reads as a dartboard at small sizes.
- **An accelerating waveform** — the honest version of "the beat quickens", but at
  16 px five beats merge into one smear. One beat carries the same idea and survives.
- **An ECG trace with an S-wave** — the mark that was here before. Three events, and
  at 16 px it is a scribble rather than one shape.

## Colour

`#0B1220` ground, `#4FC3F7` mark — the app's own palette, so the mark belongs to this
product rather than to a category. The ground is a flat dark square rather than a
gradient: a launcher mask crops unpredictably and a flat fill cannot band.

Monochrome is `#000000` — the themed-icon layer is tinted by the OS, so it ships as a
silhouette and takes the system's colour.
