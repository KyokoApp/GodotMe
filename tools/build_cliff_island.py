"""Plans the cliff island, the big island in the north-west (Pulau Tebing).

    python tools/build_cliff_island.py [CHECK_IMAGE]        (Pillow and numpy)

Run tools/build_railway.py first: it measures the mountain's foot. Positions are
metres from the island's middle, x east, z south. Writes to game/game/world/railway/:
  cliff.json          outline, peak, lake, viewpoints, plants and solid bodies
  cliff_ground.png    R sand, G path, B light left by baked shade, A unused (white)
  cliff_map.webp      the island in the small map's greys, exactly the area of cliff_ground.png

The terrain heights themselves live in CliffIsland.gd; this file only decides
what stands where, keeping clear of the lake, the ring road, the station, the
two tunnel mouths and the open track's cutting across the south-east.
"""
import json, math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "game", "world", "railway")
MIDDLE = (-160.0, -830.0)
HALF, CORNER, BEACH = (155.0, 100.0), 55.0, 4.8
WORLD = (340.0, 230.0)
PIXELS = 4  # Per metre.
PEAK = (-20.0, -55.0)
PEAK_SCALE = 1.15
RIM = [r * PEAK_SCALE for r in json.load(open(os.path.join(ROOT, "mountain.json")))["rim"]]
LAKE = (68.0, 2.0, 17.0, 10.0)  # Centre and radii, island-local like everything here.
STATION = (78.0, 62.0, 128.0, 100.0)  # Kept clear: x0, z0, x1, z1.
PORTAL_A = (-123.0, 78.0)
PORTAL_B = (56.0, 64.0)
VIEWPOINTS = [(82.0, 56.0), (115.0, 18.0), (-30.0, 50.0)]  # South spur, east ring, south-west ring.
RING_C, RING_R = (30.0, 18.0), (85.0, 45.0)
RING = [(RING_C[0] + RING_R[0] * math.cos(k / 72 * math.tau), RING_C[1] + RING_R[1] * math.sin(k / 72 * math.tau)) for k in range(72)]
SPUR = [(78.0, 48.0), (88.0, 64.0), (97.0, 78.0), (100.0, 86.0)]
# The open track on this island's land: into the cave mouth and out past the
# station to the south-east coast. The tunnel's own line is under the ridge,
# where trees may stand.
TRACK_A = [PORTAL_A, (-122.0, 110.0)]
TRACK_B = [PORTAL_B, (75.0, 80.0), (100.0, 86.0), (160.0, 92.0), (215.0, 104.0)]
TRACK = TRACK_A + TRACK_B
SHADE = (1.12, 0.24)
rng = random.Random(3311)


def outside(p, half=HALF, corner=CORNER):
    qx, qz = abs(p[0]) - half[0] + corner, abs(p[1]) - half[1] + corner
    return math.hypot(max(qx, 0), max(qz, 0)) + min(max(qx, qz), 0) - corner


def rim_at(p):
    """Metres from the peak's middle to its foot, in this direction."""
    x, z = p[0] - PEAK[0], p[1] - PEAK[1]
    a = (math.atan2(z, x) % math.tau) / math.tau * len(RIM)
    k = int(a) % len(RIM)
    return RIM[k] + (RIM[(k + 1) % len(RIM)] - RIM[k]) * (a - int(a))


def lake_out(p):
    """About metres outside the lake ellipse; negative in it."""
    l = ((p[0] - LAKE[0]) / LAKE[2], (p[1] - LAKE[1]) / LAKE[3])
    k = math.hypot(*l)
    return (k - 1.0) * k / max(math.hypot(l[0] / LAKE[2], l[1] / LAKE[3]), 1e-4) if k > 0.001 else -min(LAKE[2], LAKE[3])


def seg_dist(p, a, b):
    vx, vz = b[0] - a[0], b[1] - a[1]
    wx, wz = p[0] - a[0], p[1] - a[1]
    t = max(0.0, min(1.0, (wx * vx + wz * vz) / max(vx * vx + vz * vz, 1e-9)))
    return math.dist(p, (a[0] + vx * t, a[1] + vz * t))


def to_ring(p):
    return min(math.dist(p, q) for q in RING)


def to_spur(p):
    return min(seg_dist(p, SPUR[i], SPUR[i + 1]) for i in range(len(SPUR) - 1))


def to_track(p):
    return min(seg_dist(p, TRACK[i], TRACK[i + 1]) for i in range(len(TRACK) - 1) if TRACK[i + 1] != TRACK_A[0] or i == 0)


def in_station(p):
    return STATION[0] < p[0] < STATION[2] and STATION[1] < p[1] < STATION[3]


def free(p, gap=0.0):
    return (outside(p) < -12.0 - gap
            and math.dist(p, PEAK) > rim_at(p) + 5.0 + gap
            and lake_out(p) > 2.2 + gap
            and to_ring(p) > 3.4 + gap and to_spur(p) > 3.0 + gap
            and not in_station(p)
            and to_track(p) > 5.0 + gap
            and all(math.dist(p, v) > 4.5 + gap for v in VIEWPOINTS)
            and math.dist(p, PORTAL_A) > 10.0 and math.dist(p, PORTAL_B) > 9.0)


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
    """A point `gap` metres outside the peak's foot, anywhere around it."""
    a = rng.uniform(0, math.tau)
    return PEAK[0] + math.cos(a) * (rim_at((PEAK[0] + math.cos(a), PEAK[1] + math.sin(a))) + gap), PEAK[1] + math.sin(a) * (rim_at((PEAK[0] + math.cos(a), PEAK[1] + math.sin(a))) + gap)


PLATEAU = (-150, -95, 150, 95)
trees = []
for (x, z), reach, count in [((-95, -25), 36, 13), ((-100, 32), 28, 9), ((0, 58), 26, 8), ((108, 22), 24, 8)]:
    for p in scatter(count, 4.4, lambda p: math.dist(p, (x, z)) < reach and free(p, 0.5), trees, (x - reach, z - reach, x + reach, z + reach)):
        trees.append(p)
trees += scatter(8, 15, lambda p: free(p, 2), trees, PLATEAU)
for i, p in enumerate(trees):
    put(["CommonTree_5", "CommonTree_2", "CommonTree_1"][i % 3], p, rng.uniform(1.0, 1.4), solid=0.4, height=3.0, shade="tree")
# Pines: a grove in the north-east and a thinning ring at the peak's foot.
pines = []
for p in scatter(11, 4.4, lambda p: math.dist(p, (100, -42)) < 30 and free(p, 0.5), trees, (70, -72, 130, -12)):
    pines.append(p)
for _ in range(6000):
    if len(pines) == 37:
        break
    p = around(rng.choice([-1.0, 0.8, 2.0, 3.5, 6.0]) + rng.uniform(-0.6, 0.6))
    if outside(p) < -7.0 and to_ring(p) > 3.5 and to_track(p) > 5 and lake_out(p) > 2 and all(math.dist(p, q) > 2.6 for q in pines + trees) and math.sin(math.atan2(p[1] - PEAK[1], p[0] - PEAK[0]) * 5 + 1.0) > -0.45:
        pines.append(p)
for i, p in enumerate(pines):
    put("Pine_%d" % (i % 2 + 1), p, rng.uniform(0.75, 1.25), solid=0.38, height=3.0, shade="tree")
# Boulders on the cliff slope itself, the peak's foot and the plateau.
for p in scatter(24, 6, lambda p: -10.5 < outside(p) < -2.5 and to_track(p) > 6 and math.dist(p, PORTAL_A) > 8, [], PLATEAU):
    put("Rock_Medium_%d" % rng.randint(1, 3), p, rng.uniform(0.9, 2.4), solid=1.1, height=1.4, shade="rock", sink=0.25)
for _ in range(4000):
    p = around(rng.uniform(-1.5, 1.5))
    if outside(p) < -4 and all(math.dist(p, q) > 3 for q in pines):
        put("Rock_Medium_%d" % rng.randint(1, 3), p, rng.uniform(0.5, 1.3), solid=1.1, height=1.4, shade="rock", sink=0.15)
        break
foot_rocks = []
for _ in range(9000):
    if len(foot_rocks) == 15:
        break
    p = around(rng.uniform(-1.5, 1.5))
    if outside(p) < -4 and all(math.dist(p, q) > 3 for q in pines + foot_rocks):
        foot_rocks.append(p)
for p in foot_rocks:
    put("Rock_Medium_%d" % rng.randint(1, 3), p, rng.uniform(0.5, 1.3), solid=1.1, height=1.4, shade="rock", sink=0.15)
for i, p in enumerate(scatter(10, 12, lambda p: free(p, 1), trees + pines, PLATEAU)):
    put("Rock_Medium_%d" % (i % 3 + 1), p, rng.uniform(1.0, 2.0), solid=1.1, height=1.4, shade="rock")
# Big stones framing the two tunnel mouths, clear of the track through them.
for base, way in [(PORTAL_A, (0.0, 1.0)), (PORTAL_B, (0.72, 0.69))]:
    side = (-way[1], way[0])
    for off, back in [(-6.5, -1), (6.5, -1), (-7.5, 2.5), (7.5, 2.5), (-5.5, 5.5), (5.5, 5.5)]:
        p = (base[0] + side[0] * off - way[0] * back + rng.uniform(-0.8, 0.8), base[1] + side[1] * off - way[1] * back + rng.uniform(-0.8, 0.8))
        put("Rock_Medium_%d" % rng.randint(1, 3), p, rng.uniform(1.6, 2.6), solid=1.2, height=1.5, shade="rock", sink=0.3)
# Bushes along the road, the lake shore and the peak's foot; flowers in drifts.
for p in scatter(26, 3.5, lambda p: outside(p) < -6 and 2.2 < to_ring(p) < 5.5 and lake_out(p) > 1.5 and math.dist(p, PEAK) > rim_at(p) + 3, trees, PLATEAU):
    put("Bush_Common", p, rng.uniform(0.7, 1.2), shade="bush", sink=0.10)
for p in scatter(12, 4, lambda p: lake_out(p) > 1.2 and lake_out(p) < 4.5 and outside(p) < -12, trees, (LAKE[0] - 26, LAKE[1] - 18, LAKE[0] + 26, LAKE[1] + 18)):
    put("Bush_Common", p, rng.uniform(0.6, 1.1), shade="bush")
for p in scatter(14, 6, lambda p: free(p, -2), trees, PLATEAU):
    put("Bush_Common", p, rng.uniform(0.7, 1.1), shade="bush")
for (x, z), reach, count in [((55, 62), 9, 16), ((-60, -10), 8, 14), ((-120, 45), 8, 14), ((95, -25), 8, 14), ((30, 45), 7, 12)]:
    for p in scatter(count, 1.0, lambda p: math.dist(p, (x, z)) < reach and free(p, -3.0), trees, (x - reach, z - reach, x + reach, z + reach)):
        put("Flower_3_Group" if rng.random() < 0.75 else "Flower_4_Single", p, rng.uniform(0.36, 0.54))
for p in scatter(40, 1.6, lambda p: 1.3 < to_ring(p) < 2.4 and outside(p) < -6, [], PLATEAU):
    put("Pebble_Round_1", p, rng.uniform(0.7, 1.5))

data = {"at": MIDDLE, "half": HALF, "corner": CORNER, "width": BEACH, "world": WORLD, "peak": PEAK, "peak_scale": PEAK_SCALE,
        "rim": RIM, "lake": [MIDDLE[0] + LAKE[0], MIDDLE[1] + LAKE[1], LAKE[2], LAKE[3]],
        "viewpoints": [[MIDDLE[0] + v[0], MIDDLE[1] + v[1]] for v in VIEWPOINTS],
        "props": props, "solids": solids}
with open(os.path.join(ROOT, "cliff.json"), "w") as f:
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


def ellipse(d, p, rx, rz, fill=255):
    x, y = at(p)
    d.ellipse((x - rx * K, y - rz * K, x + rx * K, y + rz * K), fill=fill)


def meadow(d, fill, grow=0.0):
    """Its edge runs unevenly, in long bays."""
    points = []
    for k in range(720):
        a = k / 720 * math.tau
        way = (math.cos(a), math.sin(a))
        inset = 7.0 - grow + 1.1 * math.sin(a * 7 + 1) + 0.8 * math.sin(a * 13 + 2.2) + 0.5 * math.sin(a * 29)
        low, high = 0.0, 260.0
        for _ in range(26):
            r = (low + high) / 2
            low, high = (r, high) if outside((way[0] * r, way[1] * r)) < -inset else (low, r)
        points.append(at((way[0] * low, way[1] * low)))
    d.polygon(points, fill=fill)


def sand(d):
    d.rectangle((0, 0) + big, fill=255)
    meadow(d, 0)
    ellipse(d, LAKE[:2], LAKE[2] + 3.0, LAKE[3] + 3.0)
    disc(d, (100, 86), 4.2)
    disc(d, PORTAL_A, 5.0)


def path(d):
    for p in RING:
        disc(d, p, 1.7)
    dense = []
    for i in range(len(RING)):
        a, b = RING[i], RING[(i + 1) % len(RING)]
        for s in range(6):
            t = s / 6
            dense.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    for p in dense:
        disc(d, p, 1.55)
    for i in range(len(SPUR) - 1):
        a, b = SPUR[i], SPUR[i + 1]
        for s in range(10):
            t = s / 10
            disc(d, (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), 1.5)
    for v in VIEWPOINTS:
        disc(d, v, 3.2)
    disc(d, (100, 86), 3.4)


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
    corners = at((93, 76)), at((113, 90))
    d.rounded_rectangle(corners[0] + corners[1], 0.6 * K, fill=120)
    ellipse(d, (PEAK[0] + 16, PEAK[1] + 5), 30, 23, fill=64)


zones = [layer(sand, 0.25), layer(path, 0.2), layer(shade, 0.35).point(lambda v: 255 - v), Image.new("L", size, 255)]
mask = Image.merge("RGBA", zones)
mask.save(os.path.join(ROOT, "cliff_ground.png"), optimize=True)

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
tone = np.where(np.minimum(np.hypot(xs - PEAK[0] - 11, zs - PEAK[1] + 7), np.hypot(xs - PEAK[0] + 11, zs - PEAK[1] - 7)) < 10 + 2.5 * facet, 222 - 40 * (1 - facet), tone)
lake_l = np.hypot((xs - LAKE[0]) / LAKE[2], (zs - LAKE[1]) / LAKE[3])
tone *= 0.55 + 0.45 * b
picture = Image.fromarray(np.clip(tone, 0, 255).astype("uint8")).convert("RGB")
d = ImageDraw.Draw(picture)
for p, scale, kind in shades:
    if kind == "tree":
        x, y = (p[0] + WORLD[0] / 2) * PIXELS, (p[1] + WORLD[1] / 2) * PIXELS
        t = 2.2 * scale * PIXELS * (0.75 if p in pines else 1.0)
        d.ellipse((x - t, y - t, x + t, y + t), fill=(52, 52, 52))
        d.ellipse((x - t * 0.85, y - t * 0.9, x + t * 0.5, y + t * 0.45), fill=(104, 104, 104))
water = Image.fromarray((np.maximum(np.clip((0.8 - sea) / 1.2, 0, 1), np.clip((1.0 - lake_l) * 4.0 + 0.5, 0, 1)) * 255).astype("uint8"))
out = Image.new("RGB", size, (44, 44, 44))
out.paste(picture, (0, 0), water)
out.save(os.path.join(ROOT, "cliff_map.webp"), quality=78, method=6)
for name in ("cliff.json", "cliff_ground.png", "cliff_map.webp"):
    print(name, os.path.getsize(os.path.join(ROOT, name)))
print({k: len(v) for k, v in props.items()}, len(solids), "solids", len(pines), "pines")
if len(sys.argv) > 1:
    base = (np.array([110, 170, 80]) * (1 - r[..., None]) + np.array([230, 205, 150]) * r[..., None])
    base = (base * (1 - g[..., None]) + np.array([150, 105, 65]) * g[..., None]) * (0.45 + 0.55 * b[..., None])
    base = np.where(climb[..., None] > 0, base * 0.5 + 100, base)
    base = np.where(lake_l[..., None] < 1.0, np.array([70, 120, 150]), base)
    base = np.where(sea[..., None] > 0, np.array([70, 120, 150]), base)
    sheet = Image.new("RGB", (size[0], size[1] * 2))
    sheet.paste(Image.fromarray(base.astype("uint8")), (0, 0)); sheet.paste(out, (0, size[1]))
    sheet.save(sys.argv[1])
