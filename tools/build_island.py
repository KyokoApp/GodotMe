"""Turns the owner's map plan into the data the game reads.

    python tools/build_island.py [CHECK_IMAGE]        (Pillow and numpy)

Every position below is a pixel of the plan (1080x855, north up); one pixel is
0.2 m. The plan is drawn with DX=432 spare pixels on each side: metres()
adds DX so the old island keeps its exact metre positions while the world
grows by one old island to the west and east (same shore, same meadow). Writes to game/game/world/:
  island.json             zones, props and solid bodies in metres, x east, z south
  station/ground.png      R sand, G path, B light left by baked shade, A 1 - enemy ground
  textures/map.png        the small map
  textures/noise.png      tileable soft noise, 16 cells, for ground and clouds
"""
import json, math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "game", "world")
METRES = 0.2
DX = 432  # spare plan pixels each side; metres() adds this to x
CENTRE = (972, 297)
WATER = (108 - DX, 33, 972 + DX, 561)  # the part of the plan that is world
BEACH = (142 - DX, 93, 938 + DX, 501)
GRASS = (166 - DX, 117, 914 + DX, 477)
GRASS_OLD = (166, 117, 914, 477)  # the original island's meadow, for its own scatters
BEACH_OLD = (142, 93, 938, 501)
CORNER = 105
LAKE = (557, 189, 82, 46)
HOUSE = (252, 424, 1.35)  # its door ends on the path at (252, 447)
HOME = (338, 369)
ENEMIES = [(547, 393), (494, 362), (497, 419)]  # the first one is the large one
ENEMY_GROUND = [(473, 330), (517, 311), (535, 340), (580, 345), (568, 385), (595, 421), (553, 432), (540, 468), (499, 443), (453, 459), (463, 406), (441, 389), (474, 372)]
ARENA = (804, 397, 68)
TREES = [(257, 244), (324, 220), (391, 235), (233, 321), (305, 297), (372, 302)]
FOREST = [(205, 200), (262, 165), (345, 150), (415, 165), (425, 235), (405, 300), (372, 322), (305, 325), (225, 335), (198, 300)]
PATH = [(252, 447), (268, 460), (310, 466), (355, 455), (385, 435), (402, 408), (410, 370), (420, 325), (440, 290), (470, 270), (497, 267), (530, 272), (560, 285), (590, 312), (610, 335), (630, 357), (653, 366), (682, 357), (705, 335), (722, 300), (735, 265), (750, 238), (775, 215), (824, 191)]
PATH_WIDTH = 17
# The turn-off to the station's gate, and the platform's footprint in metres
# (Station.gd). Both only colour the ground: the plan itself stays as it was.
STATION_PATH = [(740, 254), (743, 236), (741, 214), (739, 194), (745, 172), (755, 156), (758, 146), (758, 139)]
STATION_PATH_WIDTH = 11
STATION = (34.4, -38.35, 45.6, -33.53)
SAND = [(680, 117), (686, 145), (700, 170), (725, 199), (745, 222), (757, 240), (768, 262), (790, 283), (822, 297), (860, 301), (890, 299), (914, 292), (945, 292), (945, 88), (680, 88)]
# Shade falls away from the game's sun, per metre of height; shorter than the
# low sun would really throw it, or the forest floor turns black.
SHADE = (1.12, 0.24)

rng = random.Random(3107)


def metres(x, y):
    return [round((x + DX - CENTRE[0]) * METRES, 2), round((y - CENTRE[1]) * METRES, 2)]


def smooth(points, steps=10):
    out = []
    p = [points[0]] + points + [points[-1]]
    for i in range(1, len(p) - 2):
        a, b, c, d = (np.array(q, float) for q in p[i - 1:i + 3])
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out + [points[-1]]


def inside(p, polygon):
    hit = False
    for (x1, y1), (x2, y2) in zip(polygon, polygon[1:] + polygon[:1]):
        if (y1 > p[1]) != (y2 > p[1]) and p[0] < (x2 - x1) * (p[1] - y1) / (y2 - y1) + x1:
            hit = not hit
    return hit


ROAD = smooth(PATH)


def to_path(p):
    return min(math.dist(p, q) for q in ROAD)


def to_lake(p):
    """Pixels outside the lake's edge."""
    a, b = (p[0] - LAKE[0]) / LAKE[2], (p[1] - LAKE[1]) / LAKE[3]
    k = math.hypot(a, b)
    return (k - 1) * k / max(math.hypot(a / LAKE[2], b / LAKE[3]), 1e-6)


def to_rect(p, rect):
    """Signed pixels outside a rounded rectangle."""
    r = CORNER if rect in (BEACH, BEACH_OLD) else CORNER - 24
    cx, cy = (rect[0] + rect[2]) / 2, (rect[1] + rect[3]) / 2
    qx = abs(p[0] - cx) - (rect[2] - rect[0]) / 2 + r
    qy = abs(p[1] - cy) - (rect[3] - rect[1]) / 2 + r
    return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r


def free(p, gap=0, rect=None):
    """On the meadow, clear of everything the plan names."""
    return (to_rect(p, rect or GRASS) < -6 - gap and to_lake(p) > 10 + gap and to_path(p) > 13 + gap and not inside(p, SAND)
            and math.dist(p, HOUSE[:2]) > 42 + gap and math.dist(p, HOME) > 22 + gap
            and math.dist(p, ARENA[:2]) > ARENA[2] + 8 + gap and math.dist(p, (518, 390)) > 84 + gap)


props, solids, shades = {}, [], []


def put(model, p, scale, turn=None, solid=0.0, height=0.0, shade=None):
    x, z = metres(*p)
    props.setdefault(model, []).append([x, z, round(rng.uniform(0, math.tau) if turn is None else turn, 2), round(scale, 2)])
    if solid:
        solids.append([x, z, round(solid * scale, 2), round(height * scale, 2)])
    if shade:
        shades.append((p, scale, shade))


def scatter(count, spacing, test, taken, box=GRASS):
    found = []
    for _ in range(20000):
        if len(found) == count:
            break
        p = (rng.uniform(box[0], box[2]), rng.uniform(box[1], box[3]))
        if test(p) and all(math.dist(p, q) > spacing for q in taken + found):
            found.append(p)
    return found


# The six trees of the plan are the big ones; the others fill the same forest.
for i, p in enumerate(TREES):
    put(["CommonTree_1", "CommonTree_2"][i % 2], p, 1.45, solid=0.42, height=3.0, shade="tree")
fill = scatter(26, 21, lambda p: inside(p, FOREST) and free(p, 0, GRASS_OLD), TREES, (195, 145, 430, 340))
for i, p in enumerate(fill):
    put(["CommonTree_5", "CommonTree_5", "CommonTree_2", "CommonTree_1"][i % 4], p, rng.uniform(0.95, 1.25), solid=0.4, height=3.0, shade="tree")
trees = TREES + fill
for p in scatter(12, 16, lambda p: inside(p, FOREST) and free(p, 0, GRASS_OLD), trees, (195, 145, 430, 340)):
    put("Bush_Common", p, rng.uniform(0.7, 1.1), shade="bush")
for p in scatter(6, 60, lambda p: free(p, 4, GRASS_OLD) and not inside(p, FOREST), [], GRASS_OLD):
    put("Bush_Common", p, rng.uniform(0.7, 1.0), shade="bush")
for p in [(222, 398), (287, 392), (291, 436), (216, 440)]:  # beside the house
    put("Bush_Common", p, 0.75, shade="bush")
# Stones around the water, on the beach and between the trees.
for i in range(11):
    a = i / 11 * math.tau + rng.uniform(-0.2, 0.2)
    put("Rock_Medium_%d" % (i % 3 + 1), (LAKE[0] + math.cos(a) * (LAKE[2] + 7), LAKE[1] + math.sin(a) * (LAKE[3] + 7)), rng.uniform(0.3, 0.6), solid=1.1, height=1.4, shade="rock")
for i, p in enumerate([(700, 128), (790, 132), (880, 150), (892, 262), (822, 268), (752, 196)]):
    put("Rock_Medium_%d" % (i % 3 + 1), p, rng.uniform(0.55, 1.0), solid=1.1, height=1.4, shade="rock")
for i, p in enumerate(scatter(9, 90, lambda p: -14 < to_rect(p, BEACH_OLD) < -5, [], BEACH_OLD)):
    put("Rock_Medium_%d" % (i % 3 + 1), p, rng.uniform(0.35, 0.8), solid=1.1, height=1.4, shade="rock")
for i, p in enumerate(scatter(4, 40, lambda p: inside(p, FOREST) and free(p, 0, GRASS_OLD), trees, (195, 145, 430, 340))):
    put("Rock_Medium_%d" % (i % 3 + 1), p, rng.uniform(0.5, 0.8), solid=1.1, height=1.4, shade="rock")
for p in scatter(60, 9, lambda p: 9 < to_path(p) < 13 and to_rect(p, GRASS_OLD) < 0, [], GRASS_OLD):
    put("Pebble_Round_1", p, rng.uniform(0.7, 1.5))
for p in scatter(26, 14, lambda p: free(p, -3, GRASS_OLD), trees, GRASS_OLD):
    put("Flower_3_Group", p, rng.uniform(0.4, 0.55))
for p in scatter(12, 25, lambda p: free(p, -3, GRASS_OLD), trees, GRASS_OLD):
    put("Flower_4_Single", p, rng.uniform(0.45, 0.6))

# The added west and east country: the same beach curve and meadow, a forest
# each way, scattered after the old island so its placements do not move.
WEST = (-266, 117, 150, 477)
EAST = (930, 117, 1346, 477)
FOREST_W = [(-250, 185), (-150, 155), (-40, 175), (25, 235), (45, 305), (-25, 345), (-140, 335), (-225, 275)]
FOREST_E = [(975, 185), (1075, 155), (1180, 180), (1245, 245), (1225, 315), (1130, 345), (1015, 325), (965, 265)]
new_trees = []
for box, forest in ((WEST, FOREST_W), (EAST, FOREST_E)):
    for i, p in enumerate(scatter(13, 21, lambda p: inside(p, forest) and free(p), trees + new_trees, box)):
        put(["CommonTree_5", "CommonTree_5", "CommonTree_2", "CommonTree_1"][i % 4], p, rng.uniform(0.95, 1.25), solid=0.4, height=3.0, shade="tree")
        new_trees.append(p)
    for p in scatter(6, 16, lambda p: inside(p, forest) and free(p), trees + new_trees, box):
        put("Bush_Common", p, rng.uniform(0.7, 1.1), shade="bush")
    for p in scatter(3, 60, lambda p: free(p, 4) and not inside(p, forest), [], box):
        put("Bush_Common", p, rng.uniform(0.7, 1.0), shade="bush")
    for i, p in enumerate(scatter(4, 40, lambda p: inside(p, forest) and free(p), trees + new_trees, box)):
        put("Rock_Medium_%d" % (i % 3 + 1), p, rng.uniform(0.5, 0.8), solid=1.1, height=1.4, shade="rock")
    beach_box = (BEACH[0], BEACH[1], 150, BEACH[3]) if box is WEST else (930, BEACH[1], BEACH[2], BEACH[3])
    for i, p in enumerate(scatter(8, 90, lambda p: -14 < to_rect(p, BEACH) < -5, [], beach_box)):
        put("Rock_Medium_%d" % (i % 3 + 1), p, rng.uniform(0.35, 0.8), solid=1.1, height=1.4, shade="rock")
    for p in scatter(30, 9, lambda p: to_rect(p, GRASS) < -6 and free(p, -3), [], box):
        put("Pebble_Round_1", p, rng.uniform(0.7, 1.5))
    for p in scatter(13, 14, lambda p: free(p, -3), trees + new_trees, box):
        put("Flower_3_Group", p, rng.uniform(0.4, 0.55))
    for p in scatter(6, 25, lambda p: free(p, -3), trees + new_trees, box):
        put("Flower_4_Single", p, rng.uniform(0.45, 0.6))
trees = trees + new_trees

data = {
    "metres_per_pixel": METRES,
    "world": [round((WATER[2] - WATER[0]) * METRES, 2), round((WATER[3] - WATER[1]) * METRES, 2)],
    "beach": {"half": [round((BEACH[2] - BEACH[0]) / 2 * METRES, 2), round((BEACH[3] - BEACH[1]) / 2 * METRES, 2)], "corner": CORNER * METRES, "width": round((GRASS[0] - BEACH[0]) * METRES, 2)},
    "lake": metres(*LAKE[:2]) + [round(LAKE[2] * METRES, 2), round(LAKE[3] * METRES, 2)],
    "house": metres(*HOUSE[:2]) + [HOUSE[2]],
    "home": metres(*HOME),
    "enemies": [metres(*p) for p in ENEMIES],
    "arena": metres(*ARENA[:2]) + [round(ARENA[2] * METRES, 2)],
    "forest": metres(312, 262),
    "sand": metres(824, 200),
    "props": props,
    "solids": solids,
}
with open(os.path.join(ROOT, "island.json"), "w") as f:
    json.dump(data, f, separators=(",", ":"))

# Ground picture, drawn four times larger and reduced.
S = 4
size = ((WATER[2] - WATER[0]) * S, (WATER[3] - WATER[1]) * S)


def at(p):
    return ((p[0] - WATER[0]) * S, (p[1] - WATER[1]) * S)


def layer(draw_on, blur):
    image = Image.new("L", size, 0)
    draw_on(ImageDraw.Draw(image))
    return image.filter(ImageFilter.GaussianBlur(blur * S)).resize((size[0] // S, size[1] // S), Image.LANCZOS)


def disc(d, p, rx, ry=None, fill=255):
    x, y = at(p)
    ry = rx if ry is None else ry
    d.ellipse((x - rx * S, y - ry * S, x + rx * S, y + ry * S), fill=fill)


def sand(d):
    d.rectangle((0, 0) + size, fill=255)
    (x1, y1), (x2, y2) = at(GRASS[:2]), at(GRASS[2:])
    d.rounded_rectangle((x1, y1, x2, y2), (CORNER - 24) * S, fill=0)
    d.polygon([at(p) for p in smooth(SAND[:12]) + SAND[12:]], fill=255)
    disc(d, LAKE[:2], LAKE[2] + 5, LAKE[3] + 5)


def path(d):
    for p in smooth(PATH, 60):
        disc(d, p, PATH_WIDTH / 2)
    for i, p in enumerate(smooth(STATION_PATH, 60)):
        disc(d, p, STATION_PATH_WIDTH / 2 * (1 + 0.10 * math.sin(i * 0.11)))


def shade(d):
    for p, scale, kind in shades:
        if kind == "tree":
            lift = 4.4 * scale
            disc(d, (p[0] + SHADE[0] * lift / METRES, p[1] + SHADE[1] * lift / METRES), 2.3 * scale / METRES, fill=138)
            for step in range(12):
                h = lift * step / 12
                disc(d, (p[0] + SHADE[0] * h / METRES, p[1] + SHADE[1] * h / METRES), 0.45 * scale / METRES, fill=138)
        else:
            r = {"bush": 0.9, "rock": 1.25}[kind] * scale / METRES
            disc(d, (p[0] + 0.42 * r, p[1] + 0.09 * r), r * 1.05, fill=130)
    # The platform's own shade on the sand it is sunk into.
    corners = [at((CENTRE[0] - DX + STATION[i] / METRES, CENTRE[1] + STATION[i + 1] / METRES)) for i in (0, 2)]
    d.rounded_rectangle((corners[0][0] - 2 * S, corners[0][1] - 1 * S, corners[1][0] + 4 * S, corners[1][1] + 3 * S), 3 * S, fill=120)


mask = Image.merge("RGBA", (
    layer(sand, 1.2), layer(path, 1.0),
    layer(shade, 1.7).point(lambda v: 255 - v),
    layer(lambda d: d.polygon([at(p) for p in ENEMY_GROUND], fill=255), 2.0).point(lambda v: 255 - v)))
mask.save(os.path.join(ROOT, "station", "ground.png"), optimize=True)

# The small map: the plan's own colours, without the labels.
small = Image.new("RGBA", size, (0, 0, 0, 0))
d = ImageDraw.Draw(small)
d.rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), 40 * S, fill=(94, 160, 201, 235))


def rounded(rect, r, color):
    d.rounded_rectangle(at(rect[:2]) + at(rect[2:]), r * S, fill=color)


rounded(BEACH, CORNER, (240, 222, 170, 255))
rounded(GRASS, CORNER - 24, (138, 190, 104, 255))
corner = Image.new("L", size, 0)
c = ImageDraw.Draw(corner)
c.polygon([at(p) for p in smooth(SAND[:12]) + SAND[12:]], fill=255)
beach = Image.new("L", size, 0)
ImageDraw.Draw(beach).rounded_rectangle(at(BEACH[:2]) + at(BEACH[2:]), CORNER * S, fill=255)
small.paste((240, 222, 170, 255), (0, 0), Image.fromarray(np.minimum(np.asarray(corner), np.asarray(beach))))
disc(d, LAKE[:2], LAKE[2], LAKE[3], (84, 165, 214, 255))
for p in smooth(PATH, 60):
    disc(d, p, PATH_WIDTH / 2, fill=(168, 124, 78, 255))
for p in trees:
    disc(d, p, 13, fill=(56, 118, 66, 255))
for p in trees:
    disc(d, (p[0] - 2, p[1] - 3), 8, fill=(82, 152, 88, 255))
d.polygon([at(p) for p in ENEMY_GROUND], fill=(226, 142, 104, 255), outline=(150, 62, 34, 255), width=3 * S)
disc(d, ARENA[:2], ARENA[2], fill=(196, 52, 42, 255))
disc(d, ARENA[:2], ARENA[2] - 6, fill=(214, 182, 136, 255))
x, y = at((HOUSE[0], 418))
d.rectangle((x - 24 * S, y - 8 * S, x + 24 * S, y + 24 * S), fill=(246, 230, 198, 255), outline=(110, 76, 40, 255), width=3 * S)
d.polygon([(x - 34 * S, y - 6 * S), (x, y - 38 * S), (x + 34 * S, y - 6 * S)], fill=(196, 78, 58, 255))
x, y = at(HOME)
for r, color in ((30, (255, 255, 255, 255)), (24, (28, 122, 204, 255))):
    d.polygon([(x, y - r * 1.25 * S), (x + r * 0.8 * S, y), (x, y + r * 1.25 * S), (x - r * 0.8 * S, y)], fill=color)
small.resize((864, 264), Image.LANCZOS).quantize(128, method=Image.FASTOCTREE).convert("RGBA").save(os.path.join(ROOT, "textures", "map.png"), optimize=True)
lattice = np.random.default_rng(12).random((16, 16))
t = np.arange(128) / 8
cell, part = t.astype(int), t % 1
part = part * part * (3 - 2 * part)
rows = lattice[cell] * (1 - part)[:, None] + lattice[(cell + 1) % 16] * part[:, None]
soft = rows[:, cell] * (1 - part) + rows[:, (cell + 1) % 16] * part
Image.fromarray((soft * 255).round().astype("uint8")).convert("RGB").save(os.path.join(ROOT, "textures", "noise.png"), optimize=True)
for name in ("island.json", "station/ground.png", "textures/map.png", "textures/noise.png"):
    print(name, os.path.getsize(os.path.join(ROOT, name)))
print({k: len(v) for k, v in props.items()}, len(solids), "solids")
if len(sys.argv) > 1:
    out = Image.new("RGB", (864, 528 * 2 + 264), (40, 40, 40))
    r, g, b, a = (np.asarray(c).astype(float)[..., None] / 255 for c in mask.split())
    base = np.array([110, 170, 80]) * (1 - r) + np.array([230, 205, 150]) * r
    base = base * a + np.array([190, 110, 75]) * (1 - a)
    base = (base * (1 - g) + np.array([150, 105, 65]) * g) * (0.45 + 0.55 * b)
    out.paste(Image.fromarray(base.astype("uint8")), (0, 0))
    picture = Image.open(os.path.join(ROOT, "textures", "map.png"))
    out.paste(picture, (0, 1056), picture)
    out.paste(picture.resize((864, 528)), (0, 528))
    out.save(sys.argv[1])
