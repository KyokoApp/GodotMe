"""0.5.115: link the old house road visibly around the house corner.

The old painted road (north-south stub south of the house, east-west
band, diagonal track) was reconnected to the door branch in 0.5.113,
but the joining segment runs underneath the house footprint, so from
the south-west corner the old road still looks severed at the wall.
This paints a worn connector around the south-west corner from the
stub to the door path, and extends the diagonal track's dead end to
the lake shore. Max-blend on the current pictures; safe to re-run.
"""
import math
import random

from PIL import Image, ImageDraw

AT = (-43.2, 0.0)
WORLD = (259.2, 105.6)
MASK = 'game/game/world/station/ground.png'
MAP = 'game/game/hud/island.webp'

LINK = [(-57.5, 30.8), (-60.0, 29.6), (-62.2, 27.8), (-62.9, 26.2)]
TAIL = [(0.5, -6.5), (2.0, -9.0), (3.0, -11.8)]
REGIONS = [(-66.0, -52.0, 22.0, 34.0), (-4.0, 8.0, -14.0, -3.0)]


def dist_seg(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / max(dx * dx + dz * dz, 1e-9)))
    return math.hypot(px - (ax + t * dx), pz - (az + t * dz))


def path_worn(x, z, path):
    d = min(dist_seg(x, z, *path[i], *path[i + 1]) for i in range(len(path) - 1))
    return max(0.0, 1.0 - d / 1.7)


def smooth(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def main():
    img = Image.open(MASK).convert('RGBA')
    w, h = img.size
    px = img.load()
    rng = random.Random(31)
    for (x0, x1, z0, z1) in REGIONS:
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
                add = max(path_worn(x, z, LINK), path_worn(x, z, TAIL))
                add = max(0.0, min(1.0, add + (rng.random() - 0.5) * 0.08))
                g_new = max(float(g_old), 255.0 * add)
                px[qx, py] = (r, int(round(g_old * (1.0 - f) + g_new * f)), b, a)
    img.save(MASK)
    print('mask linked:', img.size)

    img = Image.open(MAP).convert('RGB')
    w, h = img.size
    draw = ImageDraw.Draw(img)
    scale = w / WORLD[0]

    def w2p(x, z):
        return ((x - AT[0]) / WORLD[0] + 0.5) * w, ((z - AT[1]) / WORLD[1] + 0.5) * h

    width = max(2, int(round(1.6 * scale)))
    for line in (LINK, TAIL):
        draw.line([w2p(x, z) for x, z in line], fill=(150, 150, 150), width=width)
    img.save(MAP, quality=90)
    print('map linked:', img.size)


if __name__ == '__main__':
    main()
