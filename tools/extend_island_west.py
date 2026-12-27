#!/usr/bin/env python3
"""Extend the main island westward by half its old width (86.4 m), for the
0.5.109 shop stage. The island centre moves to (-43.2, 0) so the east shore
and every old coordinate stay put; both painted textures (the ground mask
and the map picture) gain a western canvas painted to match the old shore,
meadow and path. Run once; the old pictures are read from the repo."""
import math
import random
from PIL import Image, ImageDraw

AT = (-43.2, 0.0)
HALF = (122.8, 40.8)
CORNER = 21.0
WORLD = (259.2, 105.6)
SHOP = (-102.0, 16.0)  # building centre; door faces south (+z)
PATH = [(-57.5, 30.5), (-68.0, 28.5), (-82.0, 27.8), (-95.0, 27.8), (-102.0, 27.4)]
YARD = (-108.5, 8.0, -95.5, 28.0)  # x0, z0, x1, z1: shop + terrace clearing


def sdf(x, z):
    qx, qz = abs(x - AT[0]) - HALF[0] + CORNER, abs(z - AT[1]) - HALF[1] + CORNER
    ax, az = max(qx, 0.0), max(qz, 0.0)
    return math.hypot(ax, az) + min(max(qx, qz), 0.0) - CORNER


def dist_seg(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz)))
    return math.hypot(px - (ax + t * dx), pz - (az + t * dz))


def path_dist(x, z):
    return min(dist_seg(x, z, *PATH[i], *PATH[i + 1]) for i in range(len(PATH) - 1))


def rect_dist(x, z, r):
    dx = max(r[0] - x, 0.0, x - r[2])
    dz = max(r[1] - z, 0.0, z - r[3])
    inside = r[0] <= x <= r[2] and r[1] <= z <= r[3]
    return 0.0 if inside else math.hypot(dx, dz)


def smooth(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def extend_mask():
    old = Image.open('game/game/world/station/ground.png').convert('RGBA')
    w, h = 1296, 528  # 259.2 m / 0.2 m-per-pixel
    img = Image.new('RGBA', (w, h), (0, 0, 255, 255))
    img.paste(old, (432, 0))
    px = img.load()
    rng = random.Random(7)
    seam = int(((-79.0 - AT[0]) / WORLD[0] + 0.5) * w)  # repaint sand past the old west edge
    for py in range(h):
        z = (py + 0.5) / h * WORLD[1] - WORLD[1] / 2 + AT[1]
        for qx in range(seam):
            x = (qx + 0.5) / w * WORLD[0] - WORLD[0] / 2 + AT[0]
            d = sdf(x, z)
            r = int(255 * smooth(-6.5, -3.5, d))
            if qx < 432:
                worn = max(0.0, 1.0 - path_dist(x, z) / 1.7)
                worn = max(worn, 0.55 * (1.0 - smooth(0.0, 2.5, rect_dist(x, z, YARD))))
                worn = max(0.0, min(1.0, worn + (rng.random() - 0.5) * 0.08))
                px[qx, py] = (r, int(255 * worn), 255, 255)
            else:
                rr, gg, bb, aa = px[qx, py]
                px[qx, py] = (r, gg, bb, aa)
    img.save('game/game/world/station/ground.png')
    print('ground.png extended:', img.size)


def extend_map():
    old = Image.open('game/game/hud/island.webp').convert('RGB')
    ow, oh = old.size
    scale = ow / 172.8  # pixels per metre of the old picture
    w, h = int(round(WORLD[0] * scale)), oh
    ox = int(round(86.4 * scale))
    img = Image.new('RGB', (w, h), (41, 41, 41))
    img.paste(old, (ox, 0))
    # Meadow painted to match the old picture's grain: broad drift, fine
    # tooth and flower specks, instead of a repeated patch.
    rng = random.Random(11)
    cells = Image.new('L', (max(2, w // 60), max(2, h // 60)))
    for cy in range(cells.size[1]):
        for cx in range(cells.size[0]):
            cells.putpixel((cx, cy), rng.randint(74, 110))
    broad = cells.resize((w, h), Image.BILINEAR).load()
    draw = ImageDraw.Draw(img)
    px = img.load()
    seam = int(round(((-79.6 - AT[0]) / WORLD[0] + 0.5) * w))

    def w2p(x, z):
        return ((x - AT[0]) / WORLD[0] + 0.5) * w, ((z - AT[1]) / WORLD[1] + 0.5) * h

    for py in range(h):
        z = (py + 0.5) / h * WORLD[1] - WORLD[1] / 2 + AT[1]
        for qx in range(seam):
            x = (qx + 0.5) / w * WORLD[0] - WORLD[0] / 2 + AT[0]
            d = sdf(x, z)
            if d > 0.8:
                v = 41 + rng.randint(-5, 5)
            elif d > -3.5:
                v = 168 + rng.randint(-8, 8)
            else:
                v = broad[qx, py] + rng.randint(-13, 13)
                grove = math.hypot(x + 122.0, z + 4.0)
                if grove < 16.0:
                    v = int(v * smooth(4.0, 16.0, grove) + 58 * (1.0 - smooth(4.0, 16.0, grove)))
                if rng.random() < 0.0028:
                    v = 215  # a flower speck
            v = max(0, min(255, v))
            px[qx, py] = (v, v, v)
    # Soften the join: three columns each side share their neighbours.
    for py in range(h):
        row = [px[qx, py][0] for qx in range(seam - 3, seam + 4)]
        avg = sum(row) / len(row)
        for i, qx in enumerate(range(seam - 3, seam + 4)):
            v = int(row[i] * 0.55 + avg * 0.45)
            px[qx, py] = (v, v, v)
    # Path and the shop roof, drawn over the meadow.
    pts = [w2p(x, z) for x, z in PATH]
    draw.line(pts, fill=(150, 150, 150), width=max(2, int(round(1.6 * scale))))
    sx, sz = w2p(*SHOP)
    bw, bd = 5.0 * scale, 7.0 * scale
    draw.rectangle([sx - bw, sz - bd, sx + bw, sz + bd], fill=(128, 128, 128))
    draw.line([(sx - bw, sz), (sx + bw, sz)], fill=(168, 168, 168), width=max(2, int(round(0.5 * scale))))
    img.save('game/game/hud/island.webp', quality=90)
    print('island.webp extended:', img.size)


if __name__ == '__main__':
    extend_mask()
    extend_map()
