# sigdetect mark

The selected symbol. Masters are the SVGs in `vector/`. `tokens.json` is the pack's geometry and the two surfaces.

**One beat on a flat baseline.** A single symmetric peak, resting on a flat line — the pulse you hunt by. The mark that was here first carried three events (flat, up-spike, down-spike below the line, flat); at 16 px those merged into a scribble. One event survives the smallest size this ships at, and one event is still a beat.

Master canvas `512 × 512`, construction grid `4`. The trace is `92 328 → 200 328 → 256 184 → 312 328 → 420 328`, one stroke weight `56`, round caps and joins. The drawn bounds are `384 × 200` of the `512`.

| Surface | Ground | Mark |
|---|---|---|
| Dark | `#0B1220` | `#4FC3F7` |
| Light | `#F4F6F8` | `#0B1220` |

The accent holds on both grounds; the light surface inverts to the ground colour.

Monochrome is the trace in one ink, with no ground — that is the themed-icon layer and any one-colour reproduction.

**The adaptive icon does not use the pack's master.** That drawing is translated onto a `108 dp` canvas, so the OEM mask clips the thin side. The shipped layers in `android/app/src/main/res/drawable/ic_launcher_foreground.xml` fit the same geometry inside the `66 dp` safe circle: trace `29 65 → 46 65 → 54 43 → 62 65 → 79 65`, stroke `8 dp`. No baked squircle, shadow, or gloss. The store and web PNGs are rendered from that master.

## One geometry, written once

`bin/generate_icon.py` is the only place these numbers appear. Every artefact is a render of it:

- the five Android mipmap slots,
- the nineteen iOS icon slots,
- the Play Store 512,
- the site's logo (the mark alone) and favicon (the square master),
- the Snow Creek homepage tile,
- the six surfaces in `vector/`.

Nothing in the pack is drawn twice, so nothing in it can drift. An earlier version of this repo did have the geometry written down twice — in the committed SVGs and in the generator that renders the platform slots — and they had drifted: the adaptive layers still carried the old three-event pulse while the master carried the new single peak, so the app and the site would have shown two different marks.

Run it with `python3 bin/generate_icon.py`. It rewrites every artefact and the contact sheet; check the tree afterwards and commit what changed.

## Surfaces

| File | Use |
|---|---|
| `sigdetect-mark-dark-transparent.svg` | the mark alone on a dark surface that supplies its own ground |
| `sigdetect-mark-light-transparent.svg` | the mark alone on a light surface |
| `sigdetect-mark-solid-dark.svg` | the mark on the app's dark ground — the favicon, the store tile |
| `sigdetect-mark-solid-light.svg` | the mark on a light ground |
| `sigdetect-mark-mono-black.svg` | the silhouette in one ink, black on light |
| `sigdetect-mark-mono-white.svg` | the silhouette in one ink, white on dark |

`contact-sheet.png` shows all six side by side at one scale.

## Rules

Do not add a second or third event to the trace. Do not split the peak into two. Do not change the stroke weight in any one artefact — the weight is the same in all of them. Do not add gloss, gradient or shadow. Do not bake a squircle or any other mask into the mark.

## One measured caveat, recorded rather than fixed

The mark reads as a pulse — a beat on a line — at every size it ships at. Rendered large, the void between the rising and falling strokes reads instead as the counter of a capital letter **A**.

The boundary was measured, not guessed, and it is worth stating in the **mark's own drawn width** rather than the canvas, because that is the unit anyone actually specifies a size in.

At a drawn width of 96, 120 and 144 px the mark is unmistakably a pulse. At 192 px the void between the rising and falling strokes has opened enough to suggest a letter, and at 256 px it is a capital **A**. The flip is therefore at roughly **190 px of drawn width** — which is a 256 px canvas, because the mark occupies 384 of the 512.

Every surface the mark appears on displays it at **144 px of drawn width or below** — the launcher slots are 16–192 px, the site's hero logo is 84 px wide, the site's favicon is 32 px, the tile icon on the Snow Creek homepage is 36 px, and the Play and App Store listings display the icon well under 192 px even though the submitted master is 512 px and 1024 px.

So the A reading is a property of the submission masters and of the contact sheet in this folder, not of anything a person sees.

The Play feature graphic holds the mark at **124 px of drawn width**, which is below the threshold and was chosen for exactly this reason. It is recorded here so that the next person to notice it does not "fix" it: the geometry was reviewed against the shipped sizes, and the mark is correct as it stands. Should a surface ever want the mark wider than about 190 px, this is the question to reopen — and the answer would be a lower, wider peak, not a second event.
