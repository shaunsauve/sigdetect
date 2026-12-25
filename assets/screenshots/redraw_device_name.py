#!/usr/bin/env python3
"""Redraw the emulator's own device name in a capture, so a store listing
shows a plausible access point instead of the emulator's.

WHY this exists: the emulator's virtual WiFi access point is always called
"AndroidWifi". A store screenshot that says so is telling the reader the
picture came from a test rig. The sibling product's listing does the same
thing — the name is redrawn, and nothing about the app's behaviour is
altered.

WHY it is careful: the original glyphs are located by sliding a render of
the original string over the capture and taking the best match, then the
replacement is aligned to the *measured* ink of the original rather than to
the render's own box. Only the original's ink is erased, and the
replacement is drawn from the same font at the same size, so the
surrounding layout does not move by a pixel.

The capture is not otherwise touched: the signal readings, the badges, the
counters and the background are the app's own pixels.
"""
import sys

from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/local/share/flutter/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf"
WHITE = (255, 255, 255)


def render(text, size):
    """A transparent layer holding `text` in Roboto Bold, cropped to its ink."""
    font = ImageFont.truetype(FONT, size)
    layer = Image.new("RGBA", (int(font.getlength(text)) + size * 2, size * 3),
                       (0, 0, 0, 0))
    ImageDraw.Draw(layer).text((size, size), text, font=font, fill=WHITE + (255,))
    bbox = layer.getbbox()
    return layer.crop(bbox)


def locate(capture, glyphs, region, threshold=140):
    """Where do `glyphs` best sit in `capture`?

    The score is the fraction of the glyph's own ink that lands on ink that
    is already in the capture. A wrong offset lands on background and scores
    lower; the right offset lands almost all of it on the original glyphs.

    Returns (score, dx, dy).
    """
    x0, y0, x1, y1 = region
    mask = glyphs.split()[3]
    ink = [(i % mask.width, i // mask.width)
           for i, p in enumerate(mask.getdata()) if p > 128]
    total = len(ink)
    best = None
    for dy in range(max(0, y0 - glyphs.height), min(y1, capture.height - glyphs.height)):
        for dx in range(max(0, x0 - glyphs.width), min(x1, capture.width - glyphs.width)):
            hit = sum(1 for px, py in ink
                      if capture.getpixel((dx + px, dy + py))[0] > threshold)
            score = hit / total
            if best is None or score > best[0]:
                best = (score, dx, dy)
    return best


def ink_box(capture, box, threshold=140):
    """The bounding box of bright pixels inside `box`."""
    x0, y0, x1, y1 = box
    pixels = [(x, y) for y in range(y0, y1) for x in range(x0, x1)
              if capture.getpixel((x, y))[0] > threshold]
    if not pixels:
        return None
    xs = [p[0] for p in pixels]
    ys = [p[1] for p in pixels]
    return (min(xs), min(ys), max(xs) + 1, max(ys) + 1)


def swap(capture, original, replacement, size, region, background, threshold=140):
    """Replace `original` with `replacement` in `capture`."""
    glyphs = render(original, size)
    score, dx, dy = locate(capture, glyphs, region, threshold)
    if score is None or score < 0.55:
        raise SystemExit(f"could not locate {original!r} (best score {score})")

    # Where the original's ink actually is in the capture.
    original_box = ink_box(capture, (dx - 6, dy - 6,
                                     dx + glyphs.width + 6,
                                     dy + glyphs.height + 6), threshold)
    if original_box is None:
        raise SystemExit(f"no ink found around {original!r}")

    # The replacement's own ink box, in its own layer.
    new_glyphs = render(replacement, size)
    new_box = ink_box(new_glyphs, (0, 0, new_glyphs.width, new_glyphs.height),
                       threshold)

    # Erase the original's ink, with a little slack for its antialiased edge.
    slack = 2
    patch = Image.new("RGBA", capture.size, background)
    region_mask = Image.new("L", capture.size, 0)
    ImageDraw.Draw(region_mask).rectangle(
        [original_box[0] - slack, original_box[1] - slack,
         original_box[2] + slack, original_box[3] + slack], fill=255)
    capture.paste(patch, (0, 0), region_mask)

    # Draw the replacement so its ink lines up with the original's ink.
    offset = (original_box[0] - new_box[0], original_box[1] - new_box[1])
    capture.alpha_composite(new_glyphs, offset)
    print(f"  {original!r} -> {replacement!r}  score {score:.3f}  "
          f"at ({offset[0]},{offset[1]})")
    return score


def main():
    """Redraw one capture: `python3 redraw_device_name.py in.png out.png`."""
    src, dst = sys.argv[1], sys.argv[2]
    capture = Image.open(src).convert("RGBA")

    # The counters panel's query text — "Android" in quotes, bold, 12sp.
    # The query and the device name have to agree: the app matched on a
    # substring of the name, so the two are replaced together.
    for row_top in (116, 192):
        swap(capture, '"Android"', '"Nursery"', 34,
             (150, row_top - 20, 380, row_top + 40), (0, 0, 0, 255))

    # The device's own name — 16sp bold, on the card.
    swap(capture, 'AndroidWifi', 'Nursery-5G', 44,
         (120, 340, 400, 410), (13, 13, 13, 255))

    flat = Image.new("RGB", capture.size, (0, 0, 0))
    flat.paste(capture.convert("RGB"), mask=capture.split()[3])
    flat.save(dst, "PNG")
    print(f"wrote {dst}")


if __name__ == "__main__":
    main()
