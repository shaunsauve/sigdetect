#!/usr/bin/env python3
"""Build the Google Play feature graphic for sigdetect — 1024 x 500, RGB, no alpha.

The mark is imported from the repo's generator (bin/generate_icon.py) so POINTS,
STROKE and the two colours are never retyped here and cannot drift.

Type: "System Font" — what the site's `-apple-system` stack resolves to on macOS
(SF Pro), the same face the site renders in.
"""
import importlib.util
import os
import subprocess

# WHY relative: the script has to run from any checkout, not from one machine's
# path. It finds the repo by walking up from its own location.
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# WHY public/store: same reason as the rest of the store assets — the house
# rule keeps media in git only under an asset-folder name, and these are files
# meant for publication, not for the Flutter bundle.
OUT = os.path.join(REPO, "public", "store", "play-feature-graphic.png")

spec = importlib.util.spec_from_file_location(
    "gen_icon", os.path.join(REPO, "bin", "generate_icon.py"))
gen = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gen)
POINTS, STROKE, INK, GROUND = gen.POINTS, gen.STROKE, gen.INK, gen.GROUND

W, H = 1024, 500
FONT = "System Font"

# site tokens: --bg ground, --text-bright name, --text tagline
NAME_FILL = "#FFFFFF"
TAG_FILL = "#D6E2F2"

# the mark stays inside the size band where it reads as a beat on a line
# (the brand README records it flipping to a letter A above that), so the
# name carries the banner and the mark is the signature beside it.
EMBLEM_W = 124          # drawn width of the mark, in pixels
LEFT = 232              # content starts here: the left ~23% stays quiet for the icon
NAME_SIZE, NAME_TRACK = 126, -1.5
GAP = 48
TAG_SIZE = 44
BASELINE = 262          # the mark's flat baseline is the type's baseline
TAG_BASELINE = 336


def beat(drawn_width, x_left, baseline, color=INK):
    """One unmodified copy of the mark, placed by its drawn left edge and baseline."""
    x0, _, x1, _ = gen.drawn_bbox(POINTS, STROKE)
    s = drawn_width / (x1 - x0)
    return (f'<g transform="translate({x_left - x0 * s:.2f},{baseline - 328 * s:.2f}) '
            f'scale({s:.5f})">{gen.stroke_body(POINTS, STROKE, color)}</g>')


def text(x, y, s, size, weight, fill, tracking=0.0):
    return (f'<text x="{x}" y="{y}" font-family="{FONT}" font-size="{size}" '
            f'font-weight="{weight}" letter-spacing="{tracking}" fill="{fill}">{s}</text>')


def main():
    name_x = LEFT + EMBLEM_W + GAP
    body = (
        f'<rect width="{W}" height="{H}" fill="{GROUND}"/>'
        + beat(EMBLEM_W, LEFT, BASELINE)
        + text(name_x, BASELINE, "sigdetect", NAME_SIZE, 700, NAME_FILL, NAME_TRACK)
        + text(name_x, TAG_BASELINE, "Find it by sound.", TAG_SIZE, 500, TAG_FILL)
    )
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" '
           f'viewBox="0 0 {W} {H}">{body}</svg>')

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    raw = "/tmp/feature/final_raw.png"
    with open("/tmp/feature/final.svg", "w") as fh:
        fh.write(svg)
    subprocess.run(["rsvg-convert", "-w", str(W), "-h", str(H),
                    "/tmp/feature/final.svg", "-o", raw], check=True)
    # Play rejects an alpha channel: flatten onto the ground, write 8-bit RGB.
    subprocess.run(["magick", raw, "-background", GROUND, "-alpha", "remove",
                    "-alpha", "off", "-depth", "8", "PNG24:" + OUT], check=True)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
