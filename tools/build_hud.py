"""Builds the HUD art in game/game/hud from the owner's mockups in tools/hud.

frame.webp    minimap ring, portrait and both bars on one cream body, with a hole
              for the map; below it the two bar fillings (see RECTS, copied to TouchOverlay.gd)
btn_*.webp    the four action buttons
island.webp   the island seen from above, exactly the area of island.json "world"
"""
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "game", "game", "hud")
SRC = os.path.join(HERE, "hud")
SCALE = 0.85  # Mockup pixels to texture pixels.
W, H, X0 = 1792, 520, 20  # Part of the mockup used, and where it starts.
MAP, MAP_R, HOLE = (271.0, 263.0), 215.0, 190.5
FACE, FACE_R = (676.0, 206.0), 161.0
HP_BOX, HP_IN = (852, 45, 1777, 147), (873, 62, 1756, 128)
ULT_BOX, ULT_IN = (853, 164, 1647, 231), (868, 176, 1634, 218)
MARGIN = 17.0

mock = np.asarray(Image.open(os.path.join(SRC, "mockup-ui-map-bulat.webp")).convert("RGB")).astype(float)
yy, xx = np.mgrid[0:H, 0:W].astype(float)
xx += X0
rgb = mock[:H, X0:X0 + W]


def circle(c, r):
    return np.hypot(xx - c[0], yy - c[1]) - r


def box(b, r=None):
    x0, y0, x1, y1 = b
    r = (y1 - y0) / 2 if r is None else r
    dx = np.abs(xx - (x0 + x1) / 2) - (x1 - x0) / 2 + r
    dy = np.abs(yy - (y0 + y1) / 2) - (y1 - y0) / 2 + r
    return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - r


def melt(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def cover(d):
    return np.clip(0.5 - d, 0, 1)


def blur(a, r):
    n = int(np.ceil(r * 3))
    k = np.exp(-0.5 * (np.arange(-n, n + 1) / r) ** 2)
    a = np.pad(a, n, mode="edge")
    a = np.apply_along_axis(np.convolve, 0, a, k / k.sum(), "valid")
    return np.apply_along_axis(np.convolve, 1, a, k / k.sum(), "valid")


color = np.zeros((H, W, 3))
alpha = np.zeros((H, W))


def over(src, a):
    global color, alpha
    total = a + alpha * (1 - a)
    color = (src * a[..., None] + color * (alpha * (1 - a))[..., None]) / np.maximum(total, 1e-6)[..., None]
    alpha = total


# The body everything sits on.
body = melt(circle(MAP, MAP_R + MARGIN), circle(FACE, FACE_R + MARGIN), 46)
body = melt(body, box((740, 45 - MARGIN, 1777 + MARGIN, 231 + MARGIN), 66), 40)
body = melt(body, box((835, 200, 1262, 300), 30), 14)
over(np.array([60.0, 42, 22]), blur(cover(np.roll(body, 5, 0)), 6) * 0.38)
depth = np.clip(-body, 0, 15) / 15
height = np.sqrt(np.clip(1 - (1 - depth) ** 2, 0, 1)) * 15
gy, gx = np.gradient(blur(height, 1.2))
light = np.clip((gx * 0.45 + gy * 0.9) * -1.0, -1, 1)
cream = np.array([253.0, 243, 222]) * np.ones((H, W, 3))
warm = np.clip((yy - 30) / 420, 0, 1)[..., None]
cream = cream * (1 - warm * 0.5) + np.array([249.0, 228, 196]) * warm * 0.5
cream = cream + np.where(light > 0, light * 16, light * 62)[..., None] * np.array([0.75, 0.95, 1.15])
over(np.clip(cream, 0, 255), cover(body))
rim = np.array([190.0, 118, 62]) * np.ones((H, W, 3)) + (light * -14)[..., None]
over(rim, cover(np.abs(body + 2.0) - 2.0))
# Soft contact shadow under the rings and bars.
parts = np.minimum(np.minimum(circle(MAP, MAP_R), circle(FACE, FACE_R)), np.minimum(box(HP_BOX), box(ULT_BOX)))
over(np.array([120.0, 78, 40]), blur(cover(np.roll(parts, 3, 0)), 4) * cover(body) * 0.45)


def region(x0, y0, x1, y1):
    return (xx >= x0) & (xx < x1) & (yy >= y0) & (yy < y1)


def grown(a):
    return np.clip(blur(a, 0.8), 0, 1)


r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
leaf = grown(np.clip((r - g - 34) / 20, 0, 1) * region(262, 26, 350, 74))
over(rgb, np.maximum(cover(circle(MAP, MAP_R - 1.5)), leaf))
ears = np.where(xx < 680, (r - g + 24) / 16, (r - g + 8) / 14)
ears = grown(np.clip(ears, 0, 1) * region(565, 6, 782, 100))
bloom = grown(np.clip((r - g - 12) / 14, 0, 1) * region(742, 258, 838, 334))
over(rgb, np.maximum(np.maximum(cover(circle(FACE, FACE_R - 1.5)), ears), bloom))
for outer, inner in ((HP_BOX, HP_IN), (ULT_BOX, ULT_IN)):
    over(rgb, cover(box(outer) + 1.5))
    d = box(inner) - 2.0
    trough = np.array([84.0, 66, 52]) + np.clip(-d / 14, 0, 1)[..., None] * np.array([34.0, 28, 22])
    over(trough, cover(d))
# See-through where the map goes, but for the shadow of the ring.
hole = cover(circle(MAP, HOLE))
alpha = alpha * (1 - hole) + hole * np.clip(1 + circle(MAP, HOLE) / 10, 0, 1) * 0.42
color = np.where((hole > 0.5)[..., None], np.array([60.0, 36, 16]), color)


def image(c, a):
    return Image.fromarray(np.dstack([np.clip(c, 0, 255), a * 255]).round().astype("uint8"), "RGBA")


def small(im, size):
    # Premultiplied, so no dark or bright seams appear.
    return im.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def scaled(rect):
    return [round(v * SCALE) for v in rect]


frame_h = 500
sheet = Image.new("RGBA", (round(W * SCALE), round(frame_h * SCALE) + 104))
sheet.paste(small(image(color, alpha).crop((0, 0, W, frame_h)), (round(W * SCALE), round(frame_h * SCALE))))
y = round(frame_h * SCALE) + 2
rects = {}
for name, b in (("hp", HP_IN), ("ult", ULT_IN)):
    x0, y0, x1, y1 = b
    fill = image(rgb, cover(box(b)))
    fill = fill.crop((x0 - X0 - 1, y0 - 1, x1 - X0 + 1, y1 + 1))
    size = (round(fill.width * SCALE), round(fill.height * SCALE))
    sheet.paste(small(fill, size), (2, y))
    rects[name] = (2, y) + size
    y += size[1] + 3
os.makedirs(OUT, exist_ok=True)
sheet.save(os.path.join(OUT, "frame.webp"), quality=92, method=6, alpha_quality=100)
print("frame", sheet.size, "frame height", round(frame_h * SCALE), "fills", rects)

icons = np.asarray(Image.open(os.path.join(SRC, "mockup-ui-ikon-tombol.webp")).convert("RGB")).astype(float)
F = 2288 / 1568
for name, x, size in (("atk", 227, 288), ("ult", 599, 208), ("evade", 972, 208), ("skill", 1341, 208)):
    # The white ring's own outline gives centre and radius.
    cx, cy, half = x * F, 367.5 * F, 250
    part = icons[int(cy) - half:int(cy) + half, int(cx) - half:int(cx) + half]
    white = part.min(axis=2) > 150
    cols, rows = np.where(white.sum(0) > 12)[0], np.where(white.sum(1) > 12)[0]
    cols, rows = cols[np.abs(cols - half) < 240], rows[np.abs(rows - half) < 240]
    mx, my = (cols[0] + cols[-1]) / 2, (rows[0] + rows[-1]) / 2
    radius = min(cols[-1] - cols[0], rows[-1] - rows[0]) / 2 + 1
    v, u = np.mgrid[0:2 * half, 0:2 * half]
    disc = image(part, cover(np.hypot(u - mx, v - my) - radius))
    k = int(np.ceil(radius)) + 1
    disc = disc.crop((round(mx) - k, round(my) - k, round(mx) + k, round(my) + k))
    small(disc, (size, size)).save(os.path.join(OUT, "btn_%s.webp" % name), quality=92, method=6, alpha_quality=100)
    print(name, "centre", mx, my, "radius", radius)

island = Image.open(os.path.join(SRC, "island_painted.webp")).convert("RGB").resize((1296, 792), Image.LANCZOS)
a = np.asarray(island).astype(float) / 255
a = np.clip(a ** 0.82 * np.array([1.03, 1.06, 0.98]), 0, 1) * 255
# The sea becomes one plain colour at the edge, because the map can look past it.
v, u = np.mgrid[0:792, 0:1296]
edge = np.clip(np.minimum(np.minimum(u, 1295 - u), np.minimum(v, 791 - v)) / 34.0, 0, 1)[..., None]
sea = np.median(a[:40].reshape(-1, 3), axis=0)
a = a * edge + sea * (1 - edge)
Image.fromarray(a.round().astype("uint8")).save(os.path.join(OUT, "island.webp"), quality=86, method=6)
print("sea", sea.round())
for f in sorted(os.listdir(OUT)):
    print(f, os.path.getsize(os.path.join(OUT, f)))
