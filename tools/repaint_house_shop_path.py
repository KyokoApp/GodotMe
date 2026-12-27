"""Move the worn path between the house and Toko Lavender (0.5.112).

The house door now faces west and the shop door east, so the dirt path
runs doorstep to doorstep instead of along the old south doors. Repaints
the worn channel of the station ground mask and the path/shop marks on
the HUD island picture, in the same colours and worn falloffs the west
expansion used. Run once; the repo keeps the result.
"""
import math
import random

from PIL import Image, ImageDraw

AT = (-43.2, 0.0)
WORLD = (259.2, 105.6)
MASK = 'game/game/world/station/ground.png'
MAP = 'game/game/hud/island.webp'

# New route: house doorstep (west side) to shop doorstep (east side).
PATH2 = [(-61.5, 25.4), (-73.0, 22.3), (-85.0, 19.3), (-93.5, 16.2)]
# Old route along the south doors, painted out below.
PATH1 = [(-57.5, 30.5), (-68.0, 28.5), (-82.0, 27.8), (-95.0, 27.8), (-102.0, 27.4)]
SHOP = (-102.0, 16.0)
# Worn yard around the rotated shop (footprint now 14 m east-west) and its
# east terrace, replacing the old south yard.
YARD2 = (-110.0, 9.0, -92.5, 23.0)


def dist_seg(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / max(dx * dx + dz * dz, 1e-9)))
    return math.hypot(px - (ax + t * dx), pz - (az + t * dz))


def path_dist(x, z, path):
    return min(dist_seg(x, z, *path[i], *path[i + 1]) for i in range(len(path) - 1))


def rect_dist(x, z, r):
    dx = max(r[0] - x, 0.0, x - r[2])
    dz = max(r[1] - z, 0.0, z - r[3])
    inside = r[0] <= x <= r[2] and r[1] <= z <= r[3]
    return 0.0 if inside else math.hypot(dx, dz)


def smooth(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def worn_new(x, z):
    worn = max(0.0, 1.0 - path_dist(x, z, PATH2) / 1.7)
    worn = max(worn, 0.55 * (1.0 - smooth(0.0, 2.5, rect_dist(x, z, YARD2))))
    return worn


def repaint_mask():
    img = Image.open(MASK).convert('RGBA')
    w, h = img.size
    px = img.load()
    rng = random.Random(11)
    # Region covering the old path/yard and the new one, feathered at the rim.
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
            worn = worn_new(x, z)
            worn = max(0.0, min(1.0, worn + (rng.random() - 0.5) * 0.08))
            g_new = int(round(255 * worn))
            r, g, b, a = px[qx, py]
            px[qx, py] = (r, int(round(g * (1.0 - f) + g_new * f)), b, a)
    img.save(MASK)
    print('mask repainted:', img.size)


def repaint_map():
    old = Image.open(MAP).convert('RGB')
    w, h = old.size
    img = old.copy()
    src = img.load()
    dst = img.load()

    def w2p(x, z):
        return ((x - AT[0]) / WORLD[0] + 0.5) * w, ((z - AT[1]) / WORLD[1] + 0.5) * h

    def sample(x, z):
        px_, py_ = w2p(x, z)
        px_ = max(0, min(w - 1, int(round(px_))))
        py_ = max(0, min(h - 1, int(round(py_))))
        return old.getpixel((px_, py_))

    # Paint meadow back over the old path line (sampled 3.2 m north of it).
    for py in range(h):
        z = (py + 0.5) / h * WORLD[1] - WORLD[1] / 2 + AT[1]
        if z < 24.0 or z > 34.0:
            continue
        for qx in range(w):
            x = (qx + 0.5) / w * WORLD[0] - WORLD[0] / 2 + AT[0]
            if x < -106.0 or x > -52.0:
                continue
            if path_dist(x, z, PATH1) < 1.15:
                dst[qx, py] = sample(x, z - 3.2)
    # Paint meadow back over the old shop rectangle (sampled 16 m north).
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
    # The rotated shop footprint: 14 m east-west, ridge now along z.
    sx, sz = w2p(*SHOP)
    bw, bd = 7.0 * scale, 5.0 * scale
    draw.rectangle([sx - bw, sz - bd, sx + bw, sz + bd], fill=(128, 128, 128))
    draw.line([(sx, sz - bd), (sx, sz + bd)], fill=(168, 168, 168), width=max(2, int(round(0.5 * scale))))
    pts = [w2p(x, z) for x, z in PATH2]
    draw.line(pts, fill=(150, 150, 150), width=max(2, int(round(1.6 * scale))))
    img.save(MAP, quality=90)
    print('map repainted:', img.size, 'scale', round(scale, 3))


if __name__ == '__main__':
    repaint_mask()
    repaint_map()
