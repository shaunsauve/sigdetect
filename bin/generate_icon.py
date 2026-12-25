#!/usr/bin/env python3
"""Generate every sigdetect icon artefact from one geometry.

The mark: a single pulse on a flat baseline — the beat that quickens as you close in
on a device. One metaphor, one weight, one viewpoint, no letters.

This file is the only place the geometry is written down. Every layer, every platform
export and every contact-sheet view is derived from it here, so no two artefacts can
drift into two interpretations of the same mark.

Run:  python3 bin/generate_icon.py
"""
from __future__ import annotations

import math
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICON = os.path.join(ROOT, "assets", "icon")
SHEET = os.path.join(ICON, "sheet")
ANDROID_RES = os.path.join(ROOT, "android", "app", "src", "main", "res")
IOS_ICONSET = os.path.join(ROOT, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset")
SITE_ASSETS = os.path.join(ROOT, "website", "pages", "assets")

# ---------------------------------------------------------------- the mark ----
# Master grid: 512 x 512 square, construction grid 4 units. Every coordinate is a
# whole pixel and a multiple of 4; the stroke is one weight in every artefact.
#
# ONE BEAT ON A FLAT BASELINE — a single symmetric peak. The mark that was here
# first carried three events (flat, up-spike, down-spike below the line, flat);
# at 16 px those merged into a scribble. One event survives the smallest size
# this ships at, and one event is still a beat — the pulse you hunt by.
MASTER = 512
POINTS = [(92, 328), (200, 328), (256, 184), (312, 328), (420, 328)]
STROKE = 56

GROUND = "#0B1220"   # the app's dark ground (site --bg)
INK = "#4FC3F7"      # the app's accent (site --accent)
MONO = "#000000"     # the themed-icon layer is tinted by the OS

# Android adaptive icon: 108 dp canvas, 72 dp masked viewport, 66 dp safe circle.
ADAPTIVE = 108
SAFE_DIAG = 33.0     # radius of the 66 dp circle that OEM masks cut to


# ------------------------------------------------------------- geometry ------
def drawn_bbox(points, stroke):
    half = stroke / 2.0
    xs = [x for x, _ in points]
    ys = [y for _, y in points]
    return (min(xs) - half, min(ys) - half, max(xs) + half, max(ys) + half)


def fit_adaptive():
    """Scale the master geometry into the 108 dp adaptive canvas, inside the 66 dp
    safe circle, with whole-pixel coordinates. Returns (points, stroke_width)."""
    x0, y0, x1, y1 = drawn_bbox(POINTS, STROKE)
    hw, hh = (x1 - x0) / 2.0, (y1 - y0) / 2.0
    scale = SAFE_DIAG / math.hypot(hw, hh)
    for _ in range(24):
        pts = [(round(ADAPTIVE / 2 + (x - MASTER / 2) * scale),
                round(ADAPTIVE / 2 + (y - MASTER / 2) * scale)) for x, y in POINTS]
        sw = max(2, round(STROKE * scale))
        bx0, by0, bx1, by1 = drawn_bbox(pts, sw)
        if math.hypot((bx1 - bx0) / 2.0, (by1 - by0) / 2.0) <= SAFE_DIAG:
            return pts, sw
        scale *= 0.99
    raise RuntimeError("no adaptive fit found")


ADAPTIVE_POINTS, ADAPTIVE_STROKE = fit_adaptive()


# ------------------------------------------------------------------ svg -------
def path_data(points):
    return "M " + " L ".join(f"{x} {y}" for x, y in points)


def svg_doc(width, height, body, comment=""):
    head = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" width="{width}" height="{height}">'
    if comment:
        head = f"<!-- {comment} -->\n" + head
    return head + body + "</svg>\n"


def write(path, text, note=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as handle:
        handle.write(text)
    print("wrote", os.path.relpath(path, ROOT), f"— {note}" if note else "")


def stroke_body(points, stroke, color, caps="round"):
    return (f'<path d="{path_data(points)}" fill="none" stroke="{color}" stroke-width="{stroke}" '
            f'stroke-linecap="{caps}" stroke-linejoin="round"/>')


def render(svg_text, out_png, size):
    """Rasterise an SVG string to a PNG of the given pixel size."""
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    tmp = os.path.join(SHEET, ".tmp.svg")
    with open(tmp, "w") as handle:
        handle.write(svg_text)
    subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), tmp, "-o", out_png],
                   check=True)
    os.remove(tmp)
    print("wrote", os.path.relpath(out_png, ROOT), f"({size}px)")


def superellipse_path(size, exponent=5.0, steps=96):
    """An iOS-style squircle: |x/a|^n + |y/b|^n = 1, sampled into a path."""
    a = b = size / 2.0
    points = []
    for i in range(steps * 4):
        t = 2 * math.pi * i / (steps * 4)
        ct, st = math.cos(t), math.sin(t)
        x = a * math.copysign(abs(ct) ** (2 / exponent), ct)
        y = b * math.copysign(abs(st) ** (2 / exponent), st)
        points.append((round(x, 2), round(y, 2)))
    d = f"M {points[0][0]} {points[0][1]}" + "".join(f" L {x} {y}" for x, y in points[1:])
    return d + " Z"


def masked_tile_svg(size, mask):
    """The square master, clipped by 'circle' or 'squircle'."""
    body = (f'<defs><clipPath id="m" clipPathUnits="userSpaceOnUse">'
            f'<path d="{mask}"/></clipPath></defs>'
            f'<g clip-path="url(#m)">'
            f'<rect width="{MASTER}" height="{MASTER}" fill="{GROUND}"/>'
            f'{stroke_body(POINTS, STROKE, INK)}'
            f'</g>')
    return svg_doc(size, size, body)


# --------------------------------------------------------------- artefacts ---
def build_layers():
    """The vector layers: mark, Android foreground/background/monochrome, master."""
    write(os.path.join(ICON, "background.svg"),
          svg_doc(ADAPTIVE, ADAPTIVE, f'<rect width="{ADAPTIVE}" height="{ADAPTIVE}" fill="{GROUND}"/>',
                  "Android adaptive background layer — the app's dark ground."))
    write(os.path.join(ICON, "foreground.svg"),
          svg_doc(ADAPTIVE, ADAPTIVE, stroke_body(ADAPTIVE_POINTS, ADAPTIVE_STROKE, INK),
                  "Android adaptive foreground layer — the same mark, inside the 66 dp safe circle."))
    write(os.path.join(ICON, "monochrome.svg"),
          svg_doc(ADAPTIVE, ADAPTIVE, stroke_body(ADAPTIVE_POINTS, ADAPTIVE_STROKE, MONO),
                  "Android monochrome layer — the foreground's silhouette, one ink, tinted by the OS."))
    write(os.path.join(ICON, "master.svg"),
          svg_doc(MASTER, MASTER,
                  f'<rect width="{MASTER}" height="{MASTER}" fill="{GROUND}"/>'
                  + stroke_body(POINTS, STROKE, INK),
                  "Square full-bleed master — the ground and the mark. No mask, no shadow: the OS draws those."))


def build_rasters():
    """The Play listing icon, the platform slots, and the site assets."""
    master = svg_doc(MASTER, MASTER,
                     f'<rect width="{MASTER}" height="{MASTER}" fill="{GROUND}"/>'
                     + stroke_body(POINTS, STROKE, INK))
    render(master, os.path.join(ICON, "play-store-512.png"), 512)

    for folder, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                          ("xxhdpi", 144), ("xxxhdpi", 192)):
        render(master, os.path.join(ANDROID_RES, f"mipmap-{folder}", "ic_launcher.png"), size)

    ios_slots = {
        "Icon-App-20x20@1x.png": 20, "Icon-App-20x20@2x.png": 40, "Icon-App-20x20@3x.png": 60,
        "Icon-App-29x29@1x.png": 29, "Icon-App-29x29@2x.png": 58, "Icon-App-29x29@3x.png": 87,
        "Icon-App-40x40@1x.png": 40, "Icon-App-40x40@2x.png": 80, "Icon-App-40x40@3x.png": 120,
        "Icon-App-60x60@2x.png": 120, "Icon-App-60x60@3x.png": 180,
        "Icon-App-76x76@1x.png": 76, "Icon-App-76x76@2x.png": 152,
        "Icon-App-83.5x83.5@2x.png": 167, "Icon-App-1024x1024@1x.png": 1024,
    }
    for name, size in ios_slots.items():
        render(master, os.path.join(IOS_ICONSET, name), size)

    # The site: the mark alone is the logo; the square master is the favicon.
    # The tile icon (on the Snow Creek homepage and the more-apps listing) is the
    # same master, so the mark cannot be two interpretations across repos.
    x0, y0, x1, y1 = drawn_bbox(POINTS, STROKE)
    pad = 8
    view = f"{x0 - pad} {y0 - pad} {x1 - x0 + 2 * pad} {y1 - y0 + 2 * pad}"
    logo = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view}" width="512" '
            f'height="{round((y1 - y0 + 2 * pad) / (x1 - x0 + 2 * pad) * 512)}">'
            f'{stroke_body(POINTS, STROKE, INK)}</svg>\n')
    write(os.path.join(SITE_ASSETS, "sigdetect_icon.svg"), logo)
    write(os.path.join(SITE_ASSETS, "sigdetect_favicon.svg"), master)

    # The Snow Creek tile icon, if that workspace is a sibling checkout.
    tile = os.path.join(os.path.dirname(ROOT), "snowcreeksoftware", "website", "pages",
                        "assets", "images", "projects", "sigdetect_icon.png")
    if os.path.isdir(os.path.dirname(tile)):
        render(master, tile, 256)
        print(f"wrote {tile} (256px)")


def build_android_adaptive():
    """The adaptive icon: the layers as vector drawables, so themed icons exist."""
    def vector(path_data_text, stroke_color=None, fill_color=None, stroke_width=None):
        attrs = [f'android:pathData="{path_data_text}"']
        if stroke_color:
            attrs.append(f'android:strokeColor="{stroke_color}"')
            attrs.append(f'android:strokeWidth="{stroke_width}"')
            attrs.append('android:strokeLineCap="round"')
            attrs.append('android:strokeLineJoin="round"')
        else:
            attrs.append(f'android:fillColor="{fill_color}"')
        return ('<?xml version="1.0" encoding="utf-8"?>\n'
                '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
                f'    android:width="{ADAPTIVE}dp"\n    android:height="{ADAPTIVE}dp"\n'
                f'    android:viewportWidth="{ADAPTIVE}"\n    android:viewportHeight="{ADAPTIVE}">\n'
                '    <path\n        ' + "\n        ".join(attrs) + ' />\n</vector>\n')

    d = path_data(ADAPTIVE_POINTS)
    write(os.path.join(ANDROID_RES, "drawable", "ic_launcher_background.xml"),
          vector("M0,0h108v108h-108z", fill_color=GROUND))
    write(os.path.join(ANDROID_RES, "drawable", "ic_launcher_foreground.xml"),
          vector(d, stroke_color=INK, stroke_width=ADAPTIVE_STROKE))
    write(os.path.join(ANDROID_RES, "drawable", "ic_launcher_monochrome.xml"),
          vector(d, stroke_color=MONO, stroke_width=ADAPTIVE_STROKE))

    adaptive = ('<?xml version="1.0" encoding="utf-8"?>\n'
                '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
                '    <background android:drawable="@drawable/ic_launcher_background"/>\n'
                '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
                '    <monochrome android:drawable="@drawable/ic_launcher_monochrome"/>\n'
                '</adaptive-icon>\n')
    write(os.path.join(ANDROID_RES, "mipmap-anydpi-v26", "ic_launcher.xml"), adaptive)


def build_sheet():
    """The contact sheet the leaf names: 16 px one colour, 48 dp on a light and a
    dark ground, the art under a circle and a squircle mask, the monochrome alone."""
    mark_512 = stroke_body(POINTS, STROKE, INK)

    # 16 px, one ink, the mark alone (the favicon's smallest view).
    render(svg_doc(16, 16, stroke_body(POINTS, STROKE, MONO)),
           os.path.join(SHEET, "sheet_16mono.png"), 16)

    # 48 dp tile on a light ground and on a dark ground.
    for name, page in (("sheet_48light.png", "#F4F6FA"), ("sheet_48dark.png", "#0E1117")):
        body = (f'<rect width="96" height="96" fill="{page}"/>'
                f'<g transform="translate(24,24)">'
                f'<rect width="48" height="48" fill="{GROUND}"/>'
                f'<g transform="scale(0.09375)">{stroke_body(POINTS, STROKE, INK)}</g>'
                f'</g>')
        render(svg_doc(96, 96, body), os.path.join(SHEET, name), 96)

    # The same art under a circle mask and under a squircle mask.
    circle = f"M 256 0 A 256 256 0 1 0 256 512 A 256 256 0 1 0 256 512 Z"
    render(masked_tile_svg(48, circle), os.path.join(SHEET, "sheet_circle.png"), 48)
    render(masked_tile_svg(48, superellipse_path(512)), os.path.join(SHEET, "sheet_squircle.png"), 48)

    # The monochrome layer alone.
    render(svg_doc(48, 48, f'<rect width="48" height="48" fill="#FFFFFF"/>'
                            f'<g transform="scale(0.09375)">'
                            f'{stroke_body(ADAPTIVE_POINTS, ADAPTIVE_STROKE, MONO)}</g>'),
           os.path.join(SHEET, "sheet_mono.png"), 48)

    # The adaptive icon under a circle mask (Android's worst-case OEM mask).
    adaptive_body = (f'<defs><clipPath id="m" clipPathUnits="userSpaceOnUse">'
                     f'<path d="{circle}"/></clipPath></defs>'
                     f'<g clip-path="url(#m)">'
                     f'<rect width="{ADAPTIVE}" height="{ADAPTIVE}" fill="{GROUND}"/>'
                     f'{stroke_body(ADAPTIVE_POINTS, ADAPTIVE_STROKE, INK)}'
                     f'</g>')
    render(svg_doc(ADAPTIVE, ADAPTIVE, adaptive_body),
           os.path.join(SHEET, "sheet_adaptive_circle.png"), ADAPTIVE)

    # The site's logo: the mark alone on the site's own ground.
    x0, y0, x1, y1 = drawn_bbox(POINTS, STROKE)
    logo_body = (f'<rect width="96" height="96" fill="{GROUND}"/>'
                 f'<g transform="translate({48 - (x0 + x1) / 2 * 96 / MASTER:.2f},'
                 f'{48 - (y0 + y1) / 2 * 96 / MASTER:.2f}) scale(0.1875)">{mark_512}</g>')
    render(svg_doc(96, 96, logo_body), os.path.join(SHEET, "sheet_logo.png"), 96)


def build_brand_panel():
    """The brand pack: six vector surfaces and a contact sheet, all from the one
    geometry. The panel is the reference, so every surface here is a render of
    POINTS/STROKE — nothing in it is drawn twice."""
    brand = os.path.join(ROOT, "docs", "brand")
    vector = os.path.join(brand, "vector")
    os.makedirs(vector, exist_ok=True)

    x0, y0, x1, y1 = drawn_bbox(POINTS, STROKE)
    pad = 8
    view = f"{x0 - pad} {y0 - pad} {x1 - x0 + 2 * pad} {y1 - y0 + 2 * pad}"
    aspect = (y1 - y0 + 2 * pad) / (x1 - x0 + 2 * pad)

    def mark_svg(stroke_color, width, height):
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view}" '
                f'width="{width}" height="{height}">'
                f'{stroke_body(POINTS, STROKE, stroke_color)}</svg>\n')

    # Transparent: the mark alone, for a page or a document that supplies its own
    # ground. Colour on transparent, because the mark's accent is the brand.
    write(os.path.join(vector, "sigdetect-mark-dark-transparent.svg"),
          mark_svg(INK, 512, round(512 * aspect)),
          "The mark alone, no ground — for a dark surface that supplies its own.")
    write(os.path.join(vector, "sigdetect-mark-light-transparent.svg"),
          mark_svg(INK, 512, round(512 * aspect)),
          "The mark alone, no ground — the accent holds on a light surface too.")

    # Solid: the ground baked in, for a favicon or a tile that has no ground of
    # its own to inherit.
    solid_dark = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {MASTER} {MASTER}" '
                  f'width="{MASTER}" height="{MASTER}">'
                  f'<rect width="{MASTER}" height="{MASTER}" fill="{GROUND}"/>'
                  f'{stroke_body(POINTS, STROKE, INK)}</svg>\n')
    write(os.path.join(vector, "sigdetect-mark-solid-dark.svg"), solid_dark,
          "The mark on the app's dark ground — the favicon and the store tile.")
    solid_light = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {MASTER} {MASTER}" '
                   f'width="{MASTER}" height="{MASTER}">'
                   f'<rect width="{MASTER}" height="{MASTER}" fill="#F4F6F8"/>'
                   f'{stroke_body(POINTS, STROKE, "#0B1220")}</svg>\n')
    write(os.path.join(vector, "sigdetect-mark-solid-light.svg"), solid_light,
          "The mark on a light ground — the inverted surface.")

    # Monochrome: one ink, no ground. The themed-icon layer and any one-colour
    # reproduction are this file.
    write(os.path.join(vector, "sigdetect-mark-mono-black.svg"),
          mark_svg("#000000", 512, round(512 * aspect)),
          "The silhouette in one ink, for black on a light surface.")
    write(os.path.join(vector, "sigdetect-mark-mono-white.svg"),
          mark_svg("#FFFFFF", 512, round(512 * aspect)),
          "The silhouette in one ink, for white on a dark surface.")

    # The contact sheet: every surface side by side, so a drift in one of them is
    # visible rather than argued about. Every cell is drawn in the SAME tight
    # view, so a surface is never shown larger or smaller than its neighbour.
    def cell_body(stroke_color, bg, ground=None):
        body = (f'<rect x="{x0 - pad}" y="{y0 - pad}" width="{x1 - x0 + 2 * pad}" '
                f'height="{y1 - y0 + 2 * pad}" fill="{bg}"/>')
        if ground:
            body += (f'<rect x="{x0 - pad}" y="{y0 - pad}" width="{x1 - x0 + 2 * pad}" '
                     f'height="{y1 - y0 + 2 * pad}" fill="{ground}"/>')
        body += stroke_body(POINTS, STROKE, stroke_color)
        return body

    cells = [
        ("solid dark", cell_body(INK, GROUND, GROUND)),
        ("solid light", cell_body("#0B1220", "#F4F6F8", "#F4F6F8")),
        ("transparent on dark", cell_body(INK, GROUND)),
        ("transparent on light", cell_body(INK, "#F4F6F8")),
        ("mono black", cell_body("#000000", "#F4F6F8")),
        ("mono white", cell_body("#FFFFFF", GROUND)),
    ]
    cell = 180
    width = x1 - x0 + 2 * pad
    height = y1 - y0 + 2 * pad
    scale = cell * 0.82 / width
    # The drawing's origin is the tight view's corner, not zero — shift it back
    # so the mark lands centred in its cell rather than pushed off the bottom.
    tx = (cell - width * scale) / 2.0
    ty = (cell - height * scale) / 2.0
    sheet = svg_doc(cell * len(cells), cell,
                    "".join(f'<g transform="translate({i * cell},0)">'
                            f'<g transform="translate({tx},{ty}) scale({scale}) '
                            f'translate({-(x0 - pad)},{-(y0 - pad)})">{body}</g></g>'
                            for i, (_, body) in enumerate(cells)))
    render(sheet, os.path.join(brand, "contact-sheet.png"), cell * len(cells))
    print(f"wrote {os.path.relpath(os.path.join(brand, 'contact-sheet.png'), ROOT)}")


def main():
    build_layers()
    build_android_adaptive()
    build_rasters()
    build_sheet()
    build_brand_panel()
    x0, y0, x1, y1 = drawn_bbox(ADAPTIVE_POINTS, ADAPTIVE_STROKE)
    print(f"\nadaptive symbol: {x1 - x0:.0f} x {y1 - y0:.0f} dp, stroke {ADAPTIVE_STROKE} dp, "
          f"points {ADAPTIVE_POINTS}")
    print("master art: "
          f"{drawn_bbox(POINTS, STROKE)[2] - drawn_bbox(POINTS, STROKE)[0]:.0f} x "
          f"{drawn_bbox(POINTS, STROKE)[3] - drawn_bbox(POINTS, STROKE)[1]:.0f} of {MASTER}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
