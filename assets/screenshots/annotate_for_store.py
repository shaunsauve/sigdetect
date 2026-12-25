#!/usr/bin/env python3
"""Generate annotated screenshots for the Play Store listing.

Reads framed phone screenshots from assets/screenshots/framed/ and composites
them onto a 1080x1920 canvas with a title and subtitle.

Output: assets/screenshots/annotated/*.png  (1080x1920, 24-bit PNG)

The colours are the site's own, so the listing and the landing page are the
same product: ground #0B1220, accent #4FC3F7, bright text #FFFFFF, body text
#D6E2F2.
"""
import json
import os

from PIL import Image, ImageDraw, ImageFont

BASE = os.path.dirname(os.path.abspath(__file__))
FRAMED_DIR = os.path.join(BASE, "framed")
OUT_DIR = os.path.join(BASE, "annotated")
os.makedirs(OUT_DIR, exist_ok=True)

# Canvas dimensions (Play Store phone screenshot standard)
CANVAS_W = 1080
CANVAS_H = 1920

# Colours matching the site's palette (website/pages/style.css)
BG_TOP = (11, 18, 32)          # #0b1220
BG_MID = (12, 20, 35)          # a shade down
BG_BOT = (6, 10, 18)           # deeper still
TITLE_COLOR = (255, 255, 255)  # #ffffff
SUBTITLE_COLOR = (214, 226, 242)  # #d6e2f2
ACCENT = (79, 195, 247)        # #4fc3f7

# Fonts — the site's own stack, then the usual fallbacks.
FONT_CANDIDATES = [
    "/System/Library/Fonts/Supplemental/Arial.ttf",
    "/System/Library/Fonts/Helvetica.ttc",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
]
FONT_BOLD_CANDIDATES = [
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "/System/Library/Fonts/Helvetica.ttc",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
]


def load_font(size, candidates=None):
    for name in (candidates or FONT_CANDIDATES):
        try:
            return ImageFont.truetype(name, size)
        except (OSError, IOError):
            continue
    return ImageFont.load_default()


FONT_TITLE = load_font(52, FONT_BOLD_CANDIDATES)
FONT_SUBTITLE = load_font(32)

# The pages, in listing order: the file, the title, the subtitle.
PAGES = [
    ("proximity_match.png",
     "Find It By Ear",
     "The beep quickens as the signal gets stronger"),
    ("configuration.png",
     "Type Part of a Name",
     "It matches on part of a device name, not all of it"),
    ("privacy_promise.png",
     "Nothing Leaves Your Device",
     "Your searches and the devices you scan stay on your phone"),
]


def draw_gradient_bg(draw, w, h):
    """A vertical gradient background."""
    for y in range(h):
        t = y / h
        if t < 0.5:
            s = t * 2
            r = int(BG_TOP[0] + (BG_MID[0] - BG_TOP[0]) * s)
            g = int(BG_TOP[1] + (BG_MID[1] - BG_TOP[1]) * s)
            b = int(BG_TOP[2] + (BG_MID[2] - BG_TOP[2]) * s)
        else:
            s = (t - 0.5) * 2
            r = int(BG_MID[0] + (BG_BOT[0] - BG_MID[0]) * s)
            g = int(BG_MID[1] + (BG_BOT[1] - BG_MID[1]) * s)
            b = int(BG_MID[2] + (BG_BOT[2] - BG_MID[2]) * s)
        draw.line([(0, y), (w, y)], fill=(r, g, b))


def center_text(draw, text, font, y, color, canvas_w):
    """Draw centered text at y."""
    bbox = draw.textbbox((0, 0), text, font=font)
    x = (canvas_w - (bbox[2] - bbox[0])) // 2
    draw.text((x, y), text, fill=color, font=font)


def annotate(filename, title, subtitle):
    """One annotated page."""
    framed_path = os.path.join(FRAMED_DIR, filename)
    if not os.path.exists(framed_path):
        print(f"  SKIP {filename} (not framed yet)")
        return None

    phone = Image.open(framed_path).convert("RGBA")

    # Scale the phone to sit comfortably on the canvas.
    target_w = int(CANVAS_W * 0.62)
    scale = target_w / phone.width
    phone = phone.resize((target_w, int(phone.height * scale)), Image.LANCZOS)

    canvas = Image.new("RGBA", (CANVAS_W, CANVAS_H), BG_TOP + (255,))
    draw = ImageDraw.Draw(canvas)
    draw_gradient_bg(draw, CANVAS_W, CANVAS_H)

    title_y = 120
    center_text(draw, title, FONT_TITLE, title_y, TITLE_COLOR, CANVAS_W)

    subtitle_y = title_y + 70
    center_text(draw, subtitle, FONT_SUBTITLE, subtitle_y, SUBTITLE_COLOR, CANVAS_W)

    # The accent line under the subtitle — the app's own colour.
    line_y = subtitle_y + 52
    line_w = 60
    draw.line([(CANVAS_W // 2 - line_w, line_y), (CANVAS_W // 2 + line_w, line_y)],
              fill=ACCENT + (100,), width=2)

    phone_x = (CANVAS_W - phone.width) // 2
    phone_y = line_y + 40
    canvas.paste(phone, (phone_x, phone_y), phone)

    out_path = os.path.join(OUT_DIR, filename)
    canvas.convert("RGB").save(out_path, "PNG")
    print(f"  {filename}: {CANVAS_W}x{CANVAS_H}")
    return out_path


def main():
    print("Generating annotated screenshots...")
    print(f"  Source: {FRAMED_DIR}")
    print(f"  Output: {OUT_DIR}\n")

    generated = []
    for filename, title, subtitle in PAGES:
        if annotate(filename, title, subtitle):
            generated.append(filename)

    manifest = [{"file": f, "title": t, "subtitle": s}
                for f, t, s in PAGES if f in generated]
    manifest_path = os.path.join(OUT_DIR, "pages.json")
    with open(manifest_path, "w") as handle:
        json.dump(manifest, handle, indent=2)
    print(f"\n  Manifest: {manifest_path}")
    print(f"\nDone! {len(generated)} annotated screenshots ready for the listing.")


if __name__ == "__main__":
    main()
