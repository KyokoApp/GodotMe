"""House-to-shop road network (0.5.113): keep the old roads, add the branch.

The first repaint (0.5.112) replaced the whole worn area between house
and shop with one diagonal, severing the old north-south road past the
house and the east-west road south of it. This version starts from the
0.5.111 pictures and only adds: a branch from the house's west door to
the east-west road, and a spur from that road north to the shop terrace
gate. The old south shop yard is dropped (the terrace is on the east
side now); everything else keeps its painted worn ground. Run once on
the restored 0.5.111 pictures; the repo keeps the result.
"""
import math
import random

from PIL import Image, ImageDraw

AT = (-43.2, 0.0)
WORLD = (259.2, 105.6)
MASK = 'game/game/world/station/ground.png'
MAP = 'game/game/hud/island.webp'

SHOP = (-102.0, 16.0)
# The old painted roads, restated so the old yard can be recomputed
# against them: an east-west patch in front of the old shop frontage
# and a short north-south stub past the house's north side.
PATH1 = [(-89.5, 27.8), (-102.0, 27.4)]
NS = [(-57.5, 34.5), (-57.5, 28.0)]
# The branch: down the north-south stub to the house's west door, then
# west joining the old east-west patch (a continuous road, not a cut).
BRANCH = [(-57.5, 28.6), (-61.5, 25.4), (-68.0, 26.6), (-76.0, 27.9), (-84.0, 27.9), (-95.0, 27.8)]
# East-west road north to the shop terrace gate (east side, centre).
SPUR = [(-95.0, 27.8), (-92.5, 22.0), (-90.8, 16.6)]
OLD_YARD = (-108.5, 8.0, -95.5, 28.0)
YARD2 = (-93.5, 13.0, -88.0, 20.0)


def dist_seg(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / max(dx * dx + dz * dz, 1e-9)))
    return math.hypot(px - (ax + t * dx), pz - (az + t * dz))


def path_worn(x, z, path):
    d = min(dist_seg(x, z, *path[i], *path[i + 1]) for i in range(len(path) - 1))
    return max(0.0, 1.0 - d / 1.7)


def rect_dist(x, z, r):
    dx = max(r[0] - x, 0.0, x - r[2])
    dz = max(r[1] - z, 0.0, z - r[3])
    inside = r[0] <= x <= r[2] and r[1] <= z <= r[3]
    return 0.0 if inside else math.hypot(dx, dz)


def smooth(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def yard_worn(x, z):
    return 0.55 * (1.0 - smooth(0.0, 2.5, rect_dist(x, z, YARD2)))


def main_worn(x, z):
    return max(path_worn(x, z, PATH1), path_worn(x, z, NS))


def repaint_mask():
    img = Image.open(MASK).convert('RGBA')
    w, h = img.size
    px = img.load()
    rng = random.Random(23)
    x0, x1, z0, z1 = -113.0, -47.0, 3.0, 35.0
    for py in range(h):
        z = (py + 0.5) / h * WORLD[1] - WORLD[1] / 2 + AT[1]
        if z < z0 - 2.0 or z > z1 + 2.0:
            continue
        for qx in range(w):
            x = (qx + 0.5) / w * WORLD[0] - WORLD[0] / 2 + AT[0]
            if x < x0 - 2.0 or x > x1 + 2.0:
                continue
            rim = min(x - x0, x1 - x, z - z0, z1 - z)
            f = smooth(0.0, 2.0, rim)
            if f <= 0.0:
                continue
            r, g_old, b, a = px[qx, py]
            if rect_dist(x, z, OLD_YARD) <= 0.0:
                base = 255.0 * main_worn(x, z)
            else:
                base = float(g_old)
            add = max(path_worn(x, z, BRANCH), path_worn(x, z, SPUR), yard_worn(x, z))
            add = max(0.0, min(1.0, add + (rng.random() - 0.5) * 0.08))
            g_new = max(base, 255.0 * add)
            px[qx, py] = (r, int(round(g_old * (1.0 - f) + g_new * f)), b, a)
    img.save(MASK)
    print('mask repainted:', img.size)


def repaint_map():
    old = Image.open(MAP).convert('RGB')
    w, h = old.size
    img = old.copy()
    dst = img.load()

    def w2p(x, z):
        return ((x - AT[0]) / WORLD[0] + 0.5) * w, ((z - AT[1]) / WORLD[1] + 0.5) * h

    def sample(x, z):
        px_, py_ = w2p(x, z)
        px_ = max(0, min(w - 1, int(round(px_))))
        py_ = max(0, min(h - 1, int(round(py_))))
        return old.getpixel((px_, py_))

    # Paint meadow back over the old (south) shop rectangle.
    for py in range(h):
        z = (py + 0.5) / h * WORLD[1] - WORLD[1] / 2 + AT[1]
        if z < 8.0 or z > 24.0:
            continue
        for qx in range(w):
            x = (qx + 0.5) / w * WORLD[0] - WORLD[0] / 2 + AT[0]
            if abs(x - SHOP[0]) < 5.6 and abs(z - SHOP[1]) < 7.6:
                dst[qx, py] = sample(x, z - 16.0)
    draw = ImageDraw.Draw(img)
    scale = w / WORLD[0]
    sx, sz = w2p(*SHOP)
    bw, bd = 7.0 * scale, 5.0 * scale
    draw.rectangle([sx - bw, sz - bd, sx + bw, sz + bd], fill=(128, 128, 128))
    draw.line([(sx, sz - bd), (sx, sz + bd)], fill=(168, 168, 168), width=max(2, int(round(0.5 * scale))))
    width = max(2, int(round(1.6 * scale)))
    for line in (BRANCH, SPUR):
        draw.line([w2p(x, z) for x, z in line], fill=(150, 150, 150), width=width)
    img.save(MAP, quality=90)
    print('map repainted:', img.size, 'scale', round(scale, 3))


if __name__ == '__main__':
    repaint_mask()
    repaint_map()
