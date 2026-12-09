"""Renders MeraBiKE's legacy launcher PNGs and the splash wordmark.

The gauge here mirrors android/app/src/main/res/drawable/
ic_launcher_foreground.xml: change both together. Needs Python 3 with
Pillow. From the project folder:

  python tool/brand/render_icons.py android/app/src/main/res
      assets/fonts/BarlowSemiCondensed-Bold.ttf build/brand-preview

Args: <res dir> <Barlow Bold ttf> <preview dir>
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

RES, FONT, PREVIEW = sys.argv[1], sys.argv[2], sys.argv[3]

GRAPHITE = (16, 19, 21, 255)
TRACK = (44, 50, 54, 255)
LIME = (200, 240, 60, 255)
TEXT = (242, 243, 239, 255)
SS = 8  # supersampling


def arc_points(cx, cy, r, a0, a1, steps=400):
    return [
        (cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / steps)),
         cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / steps)))
        for i in range(steps + 1)
    ]


def stroke(draw, pts, width, color):
    draw.line(pts, fill=color, width=round(width), joint="curve")
    rr = width / 2
    for x, y in (pts[0], pts[-1]):
        draw.ellipse((x - rr, y - rr, x + rr, y + rr), fill=color)


def ring(draw, cx, cy, r, a0, a1, width, color):
    """A thick arc as one polygon, with round ends."""
    outer = arc_points(cx, cy, r + width / 2, a0, a1)
    inner = arc_points(cx, cy, r - width / 2, a1, a0)
    draw.polygon(outer + inner, fill=color)
    rr = width / 2
    for a in (a0, a1):
        x = cx + r * math.cos(math.radians(a))
        y = cy + r * math.sin(math.radians(a))
        draw.ellipse((x - rr, y - rr, x + rr, y + rr), fill=color)


def mark(draw, map_xy, scale):
    """The 108-unit adaptive foreground, drawn through map_xy."""
    cx, cy = map_xy(54, 56)
    r = 24 * scale
    ring(draw, cx, cy, r, 135, 405, 7 * scale, TRACK)
    ring(draw, cx, cy, r, 135, 329.4, 7 * scale, LIME)
    nx, ny = map_xy(68.63, 47.35)
    stroke(draw, [(cx, cy), (nx, ny)], 4.5 * scale, TEXT)
    for rad, col in ((5.5, LIME), (2.2, GRAPHITE)):
        rr = rad * scale
        draw.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=col)


def legacy_icon(px):
    big = px * SS
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    inset = big * 0.04
    d.rounded_rectangle(
        (inset, inset, big - inset, big - inset),
        radius=big * 0.2,
        fill=GRAPHITE,
    )
    # The adaptive icon's visible 72 units (18..90) fill the rounded square.
    side = big - 2 * inset
    scale = side / 72

    def map_xy(x, y):
        return inset + (x - 18) * scale, inset + (y - 18) * scale

    mark(d, map_xy, scale)
    return img.resize((px, px), Image.LANCZOS)


def wordmark(dp_scale):
    w, h = round(200 * dp_scale), round(80 * dp_scale)
    big = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    font = ImageFont.truetype(FONT, round(34 * dp_scale * SS))
    parts = [("Mera", TEXT), ("BiKE", LIME)]
    widths = [d.textlength(t, font=font) for t, _ in parts]
    total = sum(widths)
    x = (w * SS - total) / 2
    ascent, descent = font.getmetrics()
    y = (h * SS - (ascent + descent)) / 2
    for (t, col), tw in zip(parts, widths):
        d.text((x, y), t, font=font, fill=col)
        x += tw
    return big.resize((w, h), Image.LANCZOS)


DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}

os.makedirs(PREVIEW, exist_ok=True)
for name, s in DENSITIES.items():
    icon = legacy_icon(round(48 * s))
    icon.save(os.path.join(RES, f"mipmap-{name}", "ic_launcher.png"))
    folder = os.path.join(RES, f"drawable-{name}")
    os.makedirs(folder, exist_ok=True)
    wordmark(s).save(os.path.join(folder, "splash_wordmark.png"))

# A preview of the large icon and wordmark on graphite, to look at.
prev = Image.new("RGBA", (900, 520), GRAPHITE)
prev.alpha_composite(legacy_icon(192), (40, 40))
prev.alpha_composite(legacy_icon(96), (260, 88))
prev.alpha_composite(legacy_icon(48), (380, 112))
prev.alpha_composite(wordmark(3), (40, 260))
light = Image.new("RGBA", (220, 220), (238, 241, 236, 255))
light.alpha_composite(legacy_icon(144), (38, 38))
prev.alpha_composite(light, (640, 40))
prev.save(os.path.join(PREVIEW, "icon_preview.png"))
print("done")
