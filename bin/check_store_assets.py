#!/usr/bin/env python3
"""Check the store assets against Google Play's own rules.

WHY a script and not a checklist: the rules are exact numbers, and a listing
that is rejected for a 1023-pixel feature graphic costs a review cycle. This
reads the files and states pass or fail, so the answer is a measurement.

The rules checked here, and where they come from:

  App icon          512 x 512, PNG, 32-bit. No alpha.
  Feature graphic   1024 x 500, PNG or JPEG. No alpha — Play rejects it.
  Screenshots       2 to 8. Each 320 px to 3840 px on either side, and an
                    aspect ratio between 16:9 and 9:16 inclusive.

Run:  python3 bin/check_store_assets.py
Exit: 0 when every asset passes, 1 otherwise.
"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# WHY public/store: these files are published outside the repo — to the Play
# Console — and the house rule keeps media in git only when it lives under an
# asset folder. "public" is one of the names the pre-commit hook accepts; the
# Flutter bundled directory "assets/" is not usable here, because everything in
# it ships inside the app.
STORE = os.path.join(ROOT, "public", "store")

ICON = "play-icon-512.png"
FEATURE = "play-feature-graphic.png"
# The screenshots are the pipeline's output, not a folder of their own: they are
# built by assets/screenshots/annotate_for_store.py into a canvas that is both
# the Play listing image and the in-app Help page.
SCREENSHOT_DIR = os.path.join(ROOT, "assets", "screenshots", "annotated")
SCREENSHOT_PREFIX = ""


def probe(path):
    """(width, height, has_alpha) for a PNG, read from the file itself.

    WHY %[type] and not %[channels]: ImageMagick 7 prints %[channels] as two
    words ("srgb 3.0" — the channel list and the depth), and the depth word
    shifts the parse. %[type] is one word and names the alpha directly:
    "TrueColor" has none, "TrueColorMatte" has one.
    """
    out = subprocess.run(
        ["identify", "-format", "%w %h %[type]", path],
        capture_output=True, text=True, check=True).stdout.strip()
    width, height, kind = out.split()
    alpha = "matte" in kind.lower() or "alpha" in kind.lower()
    return int(width), int(height), alpha


def aspect_ok(width, height):
    """Play accepts 16:9 through 9:16 inclusive."""
    ratio = width / height
    return (9 / 16) - 1e-6 <= ratio <= (16 / 9) + 1e-6


def check():
    failures = []

    def require(path, predicate, description):
        if not os.path.exists(path):
            failures.append(f"{os.path.relpath(path, ROOT)}: missing")
            return None
        width, height, alpha = probe(path)
        ok, why = predicate(width, height, alpha)
        status = "ok  " if ok else "FAIL"
        print(f"  {status} {os.path.relpath(path, ROOT):38} "
              f"{width}x{height}{' +alpha' if alpha else ''}  {why}")
        if not ok:
            failures.append(f"{os.path.relpath(path, ROOT)}: {why}")
        return width, height

    print("App icon")
    require(os.path.join(STORE, ICON),
            lambda w, h, a: (w == 512 and h == 512 and not a,
                             "512x512, no alpha" if w == 512 and h == 512 and not a
                             else f"wants 512x512 with no alpha, has {w}x{h}"
                                  f"{' +alpha' if a else ''}"),
            "512x512 PNG")

    print("Feature graphic")
    require(os.path.join(STORE, FEATURE),
            lambda w, h, a: (w == 1024 and h == 500 and not a,
                             "1024x500, no alpha" if w == 1024 and h == 500 and not a
                             else f"wants 1024x500 with no alpha, has {w}x{h}"
                                  f"{' +alpha' if a else ''}"),
            "1024x500 PNG")

    print("Screenshots")
    if not os.path.isdir(SCREENSHOT_DIR):
        failures.append(f"{os.path.relpath(SCREENSHOT_DIR, ROOT)}: missing")
        shots = []
    else:
        shots = sorted(f for f in os.listdir(SCREENSHOT_DIR) if f.endswith(".png"))
    if not 2 <= len(shots) <= 8:
        failures.append(f"screenshots: Play takes 2 to 8, this listing has {len(shots)}")
    for name in shots:
        require(os.path.join(SCREENSHOT_DIR, name),
                lambda w, h, a: (320 <= w <= 3840 and 320 <= h <= 3840 and aspect_ok(w, h),
                                 f"{w}x{h}, aspect {w / h:.3f}"
                                 if 320 <= w <= 3840 and 320 <= h <= 3840 and aspect_ok(w, h)
                                 else "outside 320-3840px or outside 16:9..9:16"),
                "within Play's size and aspect rules")

    print()
    if failures:
        print(f"{len(failures)} problem(s):")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print("Every asset meets Play's rules.")
    return 0


if __name__ == "__main__":
    sys.exit(check())
