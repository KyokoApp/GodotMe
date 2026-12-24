"""Plans the far island north of the first one.

    python tools/build_far_island.py [CHECK_IMAGE]        (Pillow and numpy)

Run tools/build_railway.py first: it measures the mountain's foot. Positions are
metres from the island's middle, x east, z south. Writes to game/game/world/railway/:
  far.json    outline, mountain, plants and solid bodies
  ground.png  R sand, G path, B light left by baked shade, A unused (white)
  map.webp    the island in the small map's greys, exactly the area of ground.png
"""
import json, math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "game", "world", "railway")
MIDDLE = (62.65, -190.0)
HALF, CORNER, BEACH = (90.0, 54.0), 42.0, 4.8
WORLD = (200.0, 128.0)
PIXELS = 4  # Per metre.
PEAK = (40.5, -1.0)
RIM = json.load(open(os.path.join(ROOT, "mountain.json")))["rim"]
# From the station's gate through the valley to the foot of the mountain, with a
# turn-off to the south beach, from where the first island can be seen.
PATH = [(-80.4, -3.6), (-76, -3.4), (-69, -1.0), (-60, 4.5), (-50, 7.0), (-40, 5.0), (-31, -1.0), (-22, -7.5), (-13, -10.0), (-5.5, -9.0)]
FORK = [(-50, 7.0), (-46, 13), (-44.5, 21), (-40, 29), (-33, 35), (-27, 41.5), (-25, 47)]
CLEARING = (-6.5, -9.0, 4.2)
GROVES = [((-52, -31), 11, 9), ((-66, 27), 9, 7), ((-18, 27), 9, 7), ((-20, -36), 8, 6)]  # Middle, reach, trees.
STATION = (-90.0, -14.0, -76.5, 14.0)  # Kept clear.
SHADE = (1.12, 0.24)
rng = random.Random(2209)


def outside(p, half=HALF, corner=CORNER):
    qx, qz = abs(p[0]) - half[0] + corner, abs(p[1]) - half[1] + corner
    return math.hypot(max(qx, 0), max(qz, 0)) + min(max(qx, qz), 0) - corner


def from_rim(p):
    """Metres outside the foot of the mountain."""
    x, z = p[0] - PEAK[0], p[1] - PEAK[1]
    a = (math.atan2(z, x) % math.tau) / math.tau * len(RIM)
    k = int(a) % len(RIM)
    return math.hypot(x, z) - (RIM[k] + (RIM[(k + 1) % len(RIM)] - RIM[k]) * (a - int(a)))


def smooth(points, steps=14):
    out = []
    p = [points[0]] + points + [points[-1]]
    for i in range(1, len(p) - 2):
        a, b, c, d = (np.array(q, float) for q in p[i - 1:i + 3])
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out + [points[-1]]


ROADS = smooth(PATH) + smooth(FORK)


def to_path(p):
    return min(math.dist(p, q) for q in ROADS)


def in_station(p):
    return STATION[0] < p[0] < STATION[2] and STATION[1] < p[1] < STATION[3]


def free(p, gap=0.0):
    return outside(p) < -8.5 - gap and from_rim(p) > 3 + gap and to_path(p) > 2.6 + gap and not in_station(p) and math.dist(p, CLEARING[:2]) > CLEARING[2] + 1.5 + gap


props, solids, shades = {}, [], []


def put(model, p, scale, solid=0.0, height=0.0, shade=None, sink=0.0):
    props.setdefault(model, []).append([round(p[0], 2), round(p[1], 2), round(rng.uniform(0, math.tau), 2), round(scale, 2)] + ([sink] if sink else []))
    if solid:
        solids.append([round(p[0], 2), round(p[1], 2), round(solid * scale, 2), round(height * scale, 2)])
    if shade:
        shades.append((p, scale, shade))


def scatter(count, spacing, test, taken, box):
    found = []
    for _ in range(30000):
        if len(found) == count:
            break
        p = (rng.uniform(box[0], box[2]), rng.uniform(box[1], box[3]))
        if test(p) and all(math.dist(p, q) > spacing for q in taken + found):
            found.append(p)
    return found


def around(gap):
    """A point `gap` metres outside the foot, anywhere around it."""
    a = rng.uniform(0, math.tau)
    k = a / math.tau * len(RIM)
    r = RIM[int(k) % len(RIM)] + gap
    return PEAK[0] + math.cos(a) * r, PEAK[1] + math.sin(a) * r


VALLEY = (-84, -48, 6, 48)
trees = []
for (x, z), reach, count in GROVES:
    for p in scatter(count, 4.2, lambda p: math.dist(p, (x, z)) < reach and free(p, 0.5), trees, (x - reach, z - reach, x + reach, z + reach)):
        trees.append(p)
trees += scatter(4, 16, lambda p: free(p, 2), trees, VALLEY)
for i, p in enumerate(trees):
    put(["CommonTree_5", "CommonTree_2", "CommonTree_1"][i % 3], p, rng.uniform(1.0, 1.4), solid=0.4, height=3.0, shade="tree")
# Pines climb a little way up the foot and thin out into the valley.
pines = []
for _ in range(4000):
    if len(pines) == 44:
        break
    p = around(rng.choice([-1.2, 0.6, 1.8, 3.2, 5.5]) + rng.uniform(-0.6, 0.6))
    if outside(p) < -6.5 and to_path(p) > 3 and math.dist(p, CLEARING[:2]) > CLEARING[2] + 2 and all(math.dist(p, q) > 2.6 for q in pines + trees) and math.sin(math.atan2(p[1] - PEAK[1], p[0] - PEAK[0]) * 5 + 1.0) > -0.45:
        pines.append(p)
for i, p in enumerate(pines):
    put("Pine_%d" % (i % 2 + 1), p, rng.uniform(0.75, 1.25), solid=0.38, height=3.0, shade="tree")
# Bushes, stones and grass hide the line where the slope begins.
foot = []
for _ in range(9000):
    if len(foot) == 96:
        break
    p = around(rng.uniform(-0.9, 1.0))
    if all(math.dist(p, q) > 1.5 for q in foot):
        foot.append(p)
for i, p in enumerate(foot):
    if i % 3 == 0:
        put("Rock_Medium_%d" % (i // 3 % 3 + 1), p, rng.uniform(0.35, 0.95), solid=1.1, height=1.4, shade="rock", sink=0.12)
    else:
        put("Bush_Common", p, rng.uniform(0.6, 1.15), shade="bush", sink=0.10)
for p in scatter(12, 9, lambda p: free(p) and min(math.dist(p, q) for q in trees) < 7, trees, VALLEY):
    put("Bush_Common", p, rng.uniform(0.7, 1.1), shade="bush")
for i, p in enumerate(scatter(9, 14, lambda p: free(p, 1), trees, VALLEY)):
    put("Rock_Medium_%d" % (i % 3 + 1), p, rng.uniform(0.4, 0.8), solid=1.1, height=1.4, shade="rock")
for i, p in enumerate(scatter(12, 22, lambda p: -3.6 < outside(p) < -1.6 and not in_station(p), [], (-90, -54, 90, 54))):
    put("Rock_Medium_%d" % (i % 3 + 1), p, rng.uniform(0.35, 0.8), solid=1.1, height=1.4, shade="rock")
# A ring of stones around the lookout, open to the path and to the mountain.
for k in range(9):
    a = k / 9 * math.tau + 0.35
    p = (CLEARING[0] + math.cos(a) * (CLEARING[2] + 0.4), CLEARING[1] + math.sin(a) * (CLEARING[2] + 0.4))
    if to_path(p) > 1.9:
        put("Rock_Medium_%d" % (k % 3 + 1), p, rng.uniform(0.22, 0.40), solid=1.1, height=1.4, shade="rock")
# Flowers in drifts, not evenly.
for x, z, reach, count in ((-64, -12, 8, 16), (-40, 17, 8, 16), (-34, -14, 8, 15), (-58, 16, 6, 10), (-8, 6, 7, 13), (-36, 41, 6, 8), (-70, 9, 5, 8)):
    for p in scatter(count, 1.0, lambda p: math.dist(p, (x, z)) < reach and free(p, -1.0), trees, (x - reach, z - reach, x + reach, z + reach)):
        put("Flower_3_Group" if rng.random() < 0.75 else "Flower_4_Single", p, rng.uniform(0.36, 0.54))
for p in scatter(46, 1.5, lambda p: 1.0 < to_path(p) < 1.7 and not in_station(p) and outside(p) < -4, [], VALLEY):
    put("Pebble_Round_1", p, rng.uniform(0.7, 1.5))

data = {"at": MIDDLE, "half": HALF, "corner": CORNER, "width": BEACH, "world": WORLD, "peak": PEAK, "rim": RIM, "clearing": CLEARING, "props": props, "solids": solids}
with open(os.path.join(ROOT, "far.json"), "w") as f:
    json.dump(data, f, separators=(",", ":"))

# ------------------------------------------------------------ ground picture --
S = 3
size = (int(WORLD[0] * PIXELS), int(WORLD[1] * PIXELS))
big = (size[0] * S, size[1] * S)
K = PIXELS * S


def at(p):
    return (p[0] + WORLD[0] / 2) * K, (p[1] + WORLD[1] / 2) * K


def layer(draw_on, blur):
    image = Image.new("L", big, 0)
    draw_on(ImageDraw.Draw(image))
    return image.filter(ImageFilter.GaussianBlur(blur * K)).resize(size, Image.LANCZOS)


def disc(d, p, r, fill=255):
    x, y = at(p)
    d.ellipse((x - r * K, y - r * K, x + r * K, y + r * K), fill=fill)


def meadow(d, fill, grow=0.0):
    """Its edge runs unevenly, in long bays."""
    points = []
    for k in range(720):
        a = k / 720 * math.tau
        way = (math.cos(a), math.sin(a))
        inset = 7.0 - grow + 1.1 * math.sin(a * 7 + 1) + 0.8 * math.sin(a * 13 + 2.2) + 0.5 * math.sin(a * 29)
        low, high = 0.0, 130.0
        for _ in range(26):
            r = (low + high) / 2
            low, high = (r, high) if outside((way[0] * r, way[1] * r)) < -inset else (low, r)
        points.append(at((way[0] * low, way[1] * low)))
    d.polygon(points, fill=fill)


def sand(d):
    d.rectangle((0, 0) + big, fill=255)
    meadow(d, 0)
    for z in range(-15, 16):  # The station stands on sand.
        disc(d, (-80.5 - 0.02 * z * z, z), 3.6 + math.sin(z * 0.9) * 0.6)
    disc(d, (-25, 47), 5.0)


def path(d):
    for i, p in enumerate(ROADS):
        disc(d, p, 1.45 * (1 + 0.10 * math.sin(i * 0.21)))
    disc(d, CLEARING[:2], CLEARING[2] - 0.3)


def shade(d):
    for p, scale, kind in shades:
        if kind == "tree":
            lift = 4.4 * scale
            disc(d, (p[0] + SHADE[0] * lift, p[1] + SHADE[1] * lift), 2.3 * scale, fill=138)
            for step in range(12):
                h = lift * step / 12
                disc(d, (p[0] + SHADE[0] * h, p[1] + SHADE[1] * h), 0.45 * scale, fill=138)
        else:
            r = {"bush": 0.9, "rock": 1.25}[kind] * scale
            disc(d, (p[0] + 0.42 * r, p[1] + 0.09 * r), r * 1.05, fill=130)
    corners = at((-89.2, -9.6)), at((-83.9, 2.0))
    d.rounded_rectangle(corners[0] + corners[1], 0.6 * K, fill=120)


zones = [layer(sand, 0.25), layer(path, 0.2), layer(shade, 0.35).point(lambda v: 255 - v), Image.new("L", size, 255)]
mask = Image.merge("RGBA", zones)
mask.save(os.path.join(ROOT, "ground.png"), optimize=True)

# The small map.
r, g, b = (np.asarray(c).astype(float) / 255 for c in zones[:3])
xs, zs = np.meshgrid((np.arange(size[0]) + 0.5) / PIXELS - WORLD[0] / 2, (np.arange(size[1]) + 0.5) / PIXELS - WORLD[1] / 2)
qx, qz = np.abs(xs) - HALF[0] + CORNER, np.abs(zs) - HALF[1] + CORNER
sea = np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0) - CORNER
noise = np.random.default_rng(5)
grain = np.asarray(Image.fromarray((noise.random((size[1] // 2, size[0] // 2)) * 255).astype("uint8")).resize(size, Image.BICUBIC)).astype(float) / 255
tone = 74 + (grain - 0.5) * 30
tone = tone * (1 - r) + (176 + (grain - 0.5) * 14) * r
tone = tone * (1 - g) + 132 * g
angle = (np.arctan2(zs - PEAK[1], xs - PEAK[0]) % math.tau) / math.tau * len(RIM)
rim = np.interp(angle, np.arange(len(RIM) + 1), RIM + RIM[:1])
climb = np.clip(1 - np.hypot(xs - PEAK[0], zs - PEAK[1]) / rim, 0, 1)
facet = 0.5 + 0.5 * np.sin(np.arctan2(zs - PEAK[1], xs - PEAK[0]) * 9 + climb * 9)
tone = np.where(climb > 0, 84 + 70 * climb + 34 * facet, tone)
tone = np.where(np.minimum(np.hypot(xs - PEAK[0] - 9, zs - PEAK[1] + 8), np.hypot(xs - PEAK[0] + 9, zs - PEAK[1] - 8)) < 9 + 2.5 * facet, 222 - 40 * (1 - facet), tone)
tone *= 0.55 + 0.45 * b
picture = Image.fromarray(np.clip(tone, 0, 255).astype("uint8")).convert("RGB")
d = ImageDraw.Draw(picture)
for p, scale, kind in shades:
    if kind == "tree":
        x, y = (p[0] + WORLD[0] / 2) * PIXELS, (p[1] + WORLD[1] / 2) * PIXELS
        t = 2.2 * scale * PIXELS * (0.75 if p in pines else 1.0)
        d.ellipse((x - t, y - t, x + t, y + t), fill=(52, 52, 52))
        d.ellipse((x - t * 0.85, y - t * 0.9, x + t * 0.5, y + t * 0.45), fill=(104, 104, 104))
water = Image.fromarray((np.clip((0.8 - sea) / 1.2, 0, 1) * 255).astype("uint8"))
out = Image.new("RGB", size, (44, 44, 44))
out.paste(picture, (0, 0), water)
out.save(os.path.join(ROOT, "map.webp"), quality=78, method=6)
for name in ("far.json", "ground.png", "map.webp"):
    print(name, os.path.getsize(os.path.join(ROOT, name)))
print({k: len(v) for k, v in props.items()}, len(solids), "solids", len(pines), "pines")
if len(sys.argv) > 1:
    base = np.array([110, 170, 80]) * (1 - r[..., None]) + np.array([230, 205, 150]) * r[..., None]
    base = (base * (1 - g[..., None]) + np.array([150, 105, 65]) * g[..., None]) * (0.45 + 0.55 * b[..., None])
    base = np.where(climb[..., None] > 0, base * 0.5 + 100, base)
    base = np.where(sea[..., None] > 0, np.array([70, 120, 150]), base)
    sheet = Image.new("RGB", (size[0], size[1] * 2))
    sheet.paste(Image.fromarray(base.astype("uint8")), (0, 0)); sheet.paste(out, (0, size[1]))
    sheet.save(sys.argv[1])
