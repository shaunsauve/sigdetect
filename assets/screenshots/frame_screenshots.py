#!/usr/bin/env python3
"""Wrap a raw capture in a clean phone frame.

Input:  assets/screenshots/raw/*.png
Output: assets/screenshots/framed/*.png

WHY the frame: a Play Store screenshot set that shows bare app screens reads
as a debugging artefact. The same frame the sibling product uses makes the
set read as one product's photographs.

The raw captures are already 1080x1920 with the emulator's chrome removed —
this stage only adds the bezel, the camera dot and the gesture bar.
"""
import os

from PIL import Image, ImageDraw

BASE = os.path.dirname(os.path.abspath(__file__))
RAW_DIR = os.path.join(BASE, "raw")
OUT_DIR = os.path.join(BASE, "framed")
os.makedirs(OUT_DIR, exist_ok=True)

# --- Config ---
BEZEL_COLOR = (18, 18, 20)        # the frame's own dark, a shade off the app's
BEZEL_SIDE = 12                   # Side bezel width
BEZEL_TOP = 28                    # Top bezel (room for camera dot)
BEZEL_BOTTOM = 28                 # Bottom bezel
CORNER_RADIUS = 28                # Outer frame corner radius
INNER_CORNER_RADIUS = 16          # Inner screen corner radius
NOTCH_RADIUS = 4                  # Camera dot radius

# The raw captures are already clean — no emulator chrome to crop.
CROP_TOP = 0
CROP_BOTTOM = 0


def round_corners(img, radius):
    """Apply rounded corners with transparency."""
    w, h = img.size
    mask = Image.new('L', (w, h), 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, fill=255)
    out = img.copy()
    out.putalpha(mask)
    return out


def frame(raw_path, out_path):
    """Wrap one raw capture in the phone frame."""
    screen = Image.open(raw_path).convert("RGBA")
    if CROP_TOP or CROP_BOTTOM:
        screen = screen.crop((0, CROP_TOP, screen.width,
                               screen.height - CROP_BOTTOM))
    screen = round_corners(screen, INNER_CORNER_RADIUS)

    fw = screen.width + BEZEL_SIDE * 2
    fh = screen.height + BEZEL_TOP + BEZEL_BOTTOM
    frame_img = Image.new("RGBA", (fw, fh), BEZEL_COLOR + (255,))
    frame_draw = ImageDraw.Draw(frame_img)
    frame_draw.rounded_rectangle([0, 0, fw - 1, fh - 1],
                                 radius=CORNER_RADIUS,
                                 fill=BEZEL_COLOR + (255,))

    # The screen, inset by the bezel.
    frame_img.alpha_composite(screen, (BEZEL_SIDE, BEZEL_TOP))

    # Camera dot, top bezel.
    cx = fw // 2
    cy = BEZEL_TOP // 2
    frame_draw.ellipse([cx - NOTCH_RADIUS, cy - NOTCH_RADIUS,
                        cx + NOTCH_RADIUS, cy + NOTCH_RADIUS],
                       fill=(35, 35, 38, 255))

    # Gesture bar, bottom bezel.
    bar_w, bar_h = 60, 4
    bar_x = (fw - bar_w) // 2
    bar_y = BEZEL_TOP + screen.height + (BEZEL_BOTTOM - bar_h) // 2
    frame_draw.rounded_rectangle([bar_x, bar_y, bar_x + bar_w, bar_y + bar_h],
                                 radius=bar_h // 2, fill=(90, 90, 95, 255))

    frame_img.save(out_path, "PNG")
    print(f"  {os.path.basename(out_path)}: {fw}x{fh}")
    return out_path


def main():
    print("Framing raw captures...")
    if not os.path.isdir(RAW_DIR):
        raise SystemExit(f"no raw directory at {RAW_DIR}")
    names = sorted(n for n in os.listdir(RAW_DIR) if n.endswith(".png"))
    if not names:
        raise SystemExit(f"no raw captures in {RAW_DIR}")
    for name in names:
        frame(os.path.join(RAW_DIR, name), os.path.join(OUT_DIR, name))
    print(f"\nDone! {len(names)} framed captures in {OUT_DIR}")


if __name__ == "__main__":
    main()
