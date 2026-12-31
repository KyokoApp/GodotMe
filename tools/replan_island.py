#!/usr/bin/env python3
"""0.5.136: rapikan lokasi pulau utama menurut denah bergaris pemilik.

Satu spesifikasi (konstanta di bawah) dibaca, lalu dipakai untuk menggambar
ulang dua gambar dan satu rencana:

  game/game/world/station/ground.png  topeng zones pulau, 1296x528, 0.4 m/px
      R pasir · G jalan · B tera gelap · A tanah terinjak
      danau ditimbun, semua jalan digambar ulang dari poligon denah, tanah
      terinjak pindah ke arena, tera hutan pindah ke sabuk utara - tepinya
      bergelombang, bukan garis penggaris.
  game/game/hud/island.webp          gambarnya, 3888x1584, kelabu
      yang dipindah (toko, titik telepor) disalin dari gambarnya sendiri,
      yang dihapus (danau, arena lama, jaringan lama) ditimbun dengan butiran
      gambar itu sendiri dari tempat lain, hutan jadi gelapkan yang sama
      rasionya seperti hutan lama, jaringan baru digambar dengan gaya
      tools/repaint_old_road_link.py.
  game/game/world/island.json        rencana: danau hilang, home ke respawn,
      arena + musuh pindah, hutan ke sabuk utara, pantai ke timur, dan
      stasiun + dermaga tercatat di tempat barunya; props digeser ke sabuk.

Kedua gambar digambar ulang dari salinan di /tmp/replan sehingga aman dijalankan
berulang kali. Angka = meter dunia, sama seperti denah.

    python3 tools/replan_island.py [--dry]
"""
import json
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game", "game")
JSON_PATH = os.path.join(GAME, "world", "island.json")
MASK_PATH = os.path.join(GAME, "world", "station", "ground.png")
MAP_PATH = os.path.join(GAME, "hud", "island.webp")
SNAPSHOT = "/tmp/replan"

AT = (-43.2, 0.0)
WORLD = (518.4, 211.2)
HALF = (245.6, 81.6)
CORNER = 42.0
WIDTH = 4.8

LAKE = (3.4, -21.6, 16.4, 9.2)      # filled in: meadow from here on
RESPAWN = (-150.0, 7.0, 13.0)       # the grey band: home + the teleport disc
TELEPORT_OLD = (-40.4, 14.4)        # where the painted teleport disc sits now
HOUSE = (-57.6, 25.4, 1.35)
CAFE = (-50.0, 38.0)                # Kafe Lavender: north of the house, terrace onto the brown lane
OLD_SHOP = (-102.0, 16.0)
ARENA = (79.0, 39.0, 33.0)          # the green circle, hologram at the centre
OLD_ARENA = (52.8, 20.0, 13.6)
ENEMIES = [(70.0, 30.0), (92.0, 34.0), (84.0, 52.0)]
OLD_ENEMY_PATCHES = [(1.4, 19.2), (-9.2, 13.0), (-8.6, 24.4)]
FOREST = (-30.0, -30.0)             # the clearing the wood is built around
SAND = (199.0, 0.0)                 # the east beach: the sandy tip, the orange road's end
STATION = (85.0, -63.5)             # the yellow stroke: the deck's new centre
PIER = {"x": -230.0, "yard_z": -68.0, "z0": -73.0, "z1": -85.0, "berth": [-233.7, -88.0]}
BELT = (-78.0, 70.0, -48.0, -13.0)  # forest + rocks: the dark green dashes
OLD_HALF = (122.8, 40.8)             # the shore the island had before it was grown
OLD_CORNER = 21.0                     # its corner went with the growth, x0.5
SEAT_GAP = 5.6

ROADS = {
    "orange": [(-25.0, 4.0), (20.0, 0.0), (70.0, 2.0), (120.0, 4.0), (199.0, 0.0)],
    "blue": [(95.0, 2.0), (88.0, -20.0), (81.0, -39.0), (72.0, -58.0)],
    "red": [(-21.0, 2.0), (-60.0, -18.0), (-100.0, -34.0), (-142.0, -58.0), (-215.0, -56.0)],
    "red_branch": [(-100.0, -34.0), (-95.0, -58.0)],
    "brown": [(-18.0, 29.0), (-60.0, 30.0), (-104.0, 30.0), (-140.0, 38.0), (-158.0, 54.0),
              (-130.0, 66.0), (-92.0, 58.0), (-60.0, 44.0), (-18.0, 29.0)],
    "respawn": [(-150.0, 7.0), (-150.0, 26.0), (-140.0, 38.0)],
}

MEADOW_TONE = 90.0     # the picture's own open grass
ROAD_TONE = 150.0      # tools/repaint_old_road_link.py draws roads at this grey
SAND_TONE = 165.0      # the sand ring reads this bright
WOOD_RATIO = 0.66      # the old wood is this fraction of the grass tone


# ----------------------------------------------------------------- the fields
def shore_field(shape, sx, sz):
    """Rounded-rect distance to the shoreline on a grid: negative inland."""
    gx, gz = np.meshgrid(sx, sz)
    dx = np.abs(gx - AT[0]) - (HALF[0] - CORNER)
    dz = np.abs(gz - AT[1]) - (HALF[1] - CORNER)
    return gx, gz, (np.hypot(np.maximum(dx, 0.0), np.maximum(dz, 0.0))
                    + np.minimum(np.maximum(dx, dz), 0.0) - CORNER)


def axes(w, h):
    return ((np.arange(w) + 0.5) / w * WORLD[0] - WORLD[0] / 2 + AT[0],
            (np.arange(h) + 0.5) / h * WORLD[1] - WORLD[1] / 2 + AT[1])


def lake_metres(gx, gz):
    """Diorama.lake_distance for a grid: metres outside the old lake."""
    rx, rz = LAKE[2], LAKE[3]
    k = np.hypot((gx - LAKE[0]) / rx, (gz - LAKE[1]) / rz)
    scaled = np.maximum(np.hypot((gx - LAKE[0]) / (rx * rx), (gz - LAKE[1]) / (rz * rz)), 1e-9)
    return np.where(k > 0.001, (k - 1.0) * k / scaled, -min(rx, rz))


def worn_field(gx, gz, half_width):
    """The road network as a field: 1 along the middle, 0 half_width metres off."""
    best = np.full(gx.shape, 1e9)
    for pts in ROADS.values():
        for (ax, az), (bx, bz) in zip(pts, pts[1:]):
            vx, vz = bx - ax, bz - az
            t = np.clip(((gx - ax) * vx + (gz - az) * vz) / max(vx * vx + vz * vz, 1e-9), 0.0, 1.0)
            best = np.minimum(best, np.hypot(ax + t * vx - gx, az + t * vz - gz))
    return np.clip(1.0 - best / half_width, 0.0, 1.0)


def rect_out(gx, gz, x0, x1, z0, z1):
    """Distance outside a rectangle, negative inside."""
    ex = np.maximum(x0 - gx, gx - x1)
    ez = np.maximum(z0 - gz, gz - z1)
    return np.hypot(np.maximum(ex, 0.0), np.maximum(ez, 0.0)) + np.minimum(np.maximum(ex, ez), 0.0)


def smooth(a, b, v):
    """Smoothstep, on a number or on a whole field."""
    t = np.clip((np.asarray(v, dtype=float) - a) / (b - a), 0.0, 1.0)
    out = t * t * (3.0 - 2.0 * t)
    return float(out) if out.ndim == 0 else out


def wob(shape, scale, seed, amp):
    """Organic wobble in metres, so no painted border is ever a straight line."""
    rng = np.random.default_rng(seed)
    h, w = shape
    small = rng.random((int(h / scale) + 2, int(w / scale) + 2)) - 0.5
    big = rng.random((int(h / scale / 3) + 2, int(w / scale / 3) + 2)) - 0.5
    return (np.asarray(Image.fromarray((small * 255).astype(np.uint8)).resize(
                (w, h), Image.BICUBIC), float) / 255.0 - 0.5) * amp + \
        (np.asarray(Image.fromarray((big * 255).astype(np.uint8)).resize(
                (w, h), Image.BICUBIC), float) / 255.0 - 0.5) * amp * 1.8


def d_old(x, z):
    """Distance to the shore the island had before it was grown: negative inland."""
    qx = abs(x - AT[0]) - (OLD_HALF[0] - OLD_CORNER)
    qy = abs(z - AT[1]) - (OLD_HALF[1] - OLD_CORNER)
    return float(np.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - OLD_CORNER)


def old_clip(gx, gz):
    """1 on the island that was there before the growth, 0 in the grown ring.

    The owner's standing rule: the grown ring stays empty flat grass, so trees,
    rocks and their shade are only ever planted inside the old shoreline.
    """
    qx = np.abs(gx - AT[0]) - (OLD_HALF[0] - OLD_CORNER)
    qy = np.abs(gz - AT[1]) - (OLD_HALF[1] - OLD_CORNER)
    d = (np.hypot(np.maximum(qx, 0.0), np.maximum(qy, 0.0))
         + np.minimum(np.maximum(qx, qy), 0.0) - OLD_CORNER)
    return smooth(2.0, -6.0, d)


def dist_seg(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / max(dx * dx + dz * dz, 1e-9)))
    return float(np.hypot(px - (ax + t * dx), pz - (az + t * dz)))


def on_road(x, z, half_width):
    return max(max(1.0 - dist_seg(x, z, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1]) / half_width
                   for i in range(len(pts) - 1)) for pts in ROADS.values()) > 0.0


def keep_out(x, z):
    """Nothing may stand on a road, in the arena, under a building, or on the pier."""
    if on_road(x, z, 6.0):
        return True
    for cx, cz, r in ((RESPAWN[0], RESPAWN[1], RESPAWN[2] + 2.0),
                      (ARENA[0], ARENA[1], ARENA[2] + 1.0),
                      (CAFE[0], CAFE[1], 12.0), (HOUSE[0], HOUSE[1], 9.0),
                      (STATION[0], STATION[1], 17.0), (PIER["x"], PIER["yard_z"], 16.0)):
        if (x - cx) ** 2 + (z - cz) ** 2 < r * r:
            return True
    return False


def seats_for(d_in):
    """Where the wood stands: a jittered grid in the band, clearing kept open."""
    bx0, bx1, bz0, bz1 = BELT
    rng = random.Random(77)
    out = []
    for _ in range(2600):
        x = rng.uniform(bx0, bx1)
        z = rng.uniform(bz0, bz1)
        if d_in(x, z) > -3.0 or d_old(x, z) > -3.0 or keep_out(x, z):
            continue
        if (x - FOREST[0]) ** 2 + (z - FOREST[1]) ** 2 < 10.0 ** 2:
            continue
        if any((x - s[0]) ** 2 + (z - s[1]) ** 2 < SEAT_GAP * SEAT_GAP for s in out):
            continue
        out.append((round(x, 2), round(z, 2)))
    return out


# ----------------------------------------------------------------- the source
def sources():
    mask = os.path.join(SNAPSHOT, "ground.before.png")
    art = os.path.join(SNAPSHOT, "island.before.webp")
    plan = os.path.join(SNAPSHOT, "island.before.json")
    return (Image.open(mask if os.path.exists(mask) else MASK_PATH).convert("RGBA"),
            Image.open(art if os.path.exists(art) else MAP_PATH).convert("L"),
            json.load(open(plan if os.path.exists(plan) else JSON_PATH)))


# ------------------------------------------------------------------------ mask
def paint_mask(seats, mask_src, dry):
    img = mask_src.copy()
    w, h = img.size
    a = np.asarray(img).astype(np.float64)
    sx, sz = axes(w, h)
    gx, gz, d = shore_field(a.shape[:2], sx, sz)
    dry_land = d < -WIDTH * 0.5

    # the lake closes over, and its painted shore sand goes back to grass with it
    fill = smooth(6.0, -3.0, lake_metres(gx, gz))
    r = a[..., 0] * (1.0 - fill)
    al = a[..., 3] + (255.0 - a[..., 3]) * fill
    for ex, ez in OLD_ENEMY_PATCHES:                     # the old posts go back to grass
        k = smooth(4.0, 9.0, np.hypot(gx - ex, gz - ez))
        al = al + (255.0 - al) * k
    wear = 1.0 - smooth(ARENA[2] * 0.4, ARENA[2] * 0.95, np.hypot(gx - ARENA[0], gz - ARENA[1]))
    wear = np.maximum(wear, 1.0 - smooth(5.0, 11.0, np.hypot(gx - RESPAWN[0], gz - RESPAWN[1])))
    wear = np.maximum(wear, 1.0 - smooth(4.0, 10.0, np.hypot(gx - PIER["x"], gz - PIER["yard_z"])))
    al = np.where(dry_land, np.minimum(al, 255.0 - wear * 215.0), 255.0)

    g = worn_field(gx, gz, 1.7)
    rng = random.Random(31)
    g = np.clip(g + (np.array([rng.random() - 0.5 for _ in range(w * h)]).reshape(h, w)) * 0.08, 0.0, 1.0)
    g = np.where(dry_land, g * 255.0, 0.0)

    # the wood's shade, with a border that is never ruled
    bx0, bx1, bz0, bz1 = BELT
    edge = rect_out(gx, gz, bx0, bx1, bz0, bz1) + wob(a.shape[:2], 26.0, 11, 9.0)
    band = smooth(3.0, -6.0, edge)
    band *= smooth(6.0, 13.0, np.hypot(gx - FOREST[0], gz - FOREST[1]))   # the clearing
    band *= old_clip(gx, gz)                                               # not in the grown ring
    band *= 1.0 - smooth(3.0, 7.0, worn_field(gx, gz, 3.0))               # roads stay open
    # the wood itself casts the shade: crowns dapple it, the way the old wood is
    # baked, instead of a flat rectangle of one tone
    crown = np.zeros(a.shape[:2])
    for x, z in seats:
        px = int((x - sx[0]) / (sx[1] - sx[0]))
        pz = int((z - sz[0]) / (sz[1] - sz[0]))
        rad = 5
        crown[max(0, pz - rad):pz + rad, max(0, px - rad):px + rad] = 1.0
    crown = np.asarray(Image.fromarray((crown * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(1.4)), float) / 255.0
    b = a[..., 2] - (a[..., 2] - 218.0) * band * (0.30 + 0.70 * crown)

    # levels the shader cannot tell apart, so the picture stays a small file
    def quant(v, step):
        # round up a 255 and you get 256, which wraps to 0 in uint8: the whole
        # shade/trampled channel would vanish and no grass would be planted.
        return np.clip(np.round(np.clip(v, 0, 255) / step) * step, 0.0, 255.0)
    out = np.stack([np.clip(r, 0, 255), quant(g, 4), quant(b, 4), quant(al, 8)], -1).astype(np.uint8)
    img = Image.fromarray(out, "RGBA")
    print("mask: lake filled %d px, paths %d px, trampled %d px, shaded %d px"
          % (int((fill > 0.5).sum()), int((g > 90).sum()), int((al < 90).sum()), int((b < 250).sum())))
    if not dry:
        img.save(MASK_PATH, optimize=True)
    img.resize((int(w * 0.55), int(h * 0.55))).save(os.path.join(SNAPSHOT, "mask_after.png"))


# ------------------------------------------------------------------------- art
def paint_map(seats, art_src, dry):
    w, h = art_src.size
    snap = np.asarray(art_src).astype(np.float64)
    sx, sz = axes(w, h)
    gx, gz, d = shore_field(snap.shape[:2], sx, sz)
    inland = d < -14.0
    scale = w / WORLD[0]

    def w2p(x, z):
        return ((x - AT[0]) / WORLD[0] + 0.5) * w, ((z - AT[1]) / WORLD[1] + 0.5) * h

    def box(x0, x1, z0, z1):
        return (int((x0 - sx[0]) / (sx[1] - sx[0])), int((z0 - sz[0]) / (sz[1] - sz[0])),
                int((x1 - sx[0]) / (sx[1] - sx[0])), int((z1 - sz[0]) / (sz[1] - sz[0])))

    # what has to go back to open grass: the lake, the moved shop, the moved
    # teleport disc, the old arena floor, and every painted track inland
    # A painted track is a long bright run; the grass's own flowers are specks,
    # so only the big bright shapes are washed away.
    lit, n_lit = ndimage.label(inland & (snap > 118.0))
    sizes = np.bincount(lit.ravel())
    thin = np.zeros(snap.shape, bool)
    for lbl in range(1, n_lit + 1):
        if sizes[lbl] >= 400:
            thin[lit == lbl] = True
    bright = thin & inland
    erase = bright | (inland & (lake_metres(gx, gz) < 1.0))
    erase |= inland & (np.hypot(gx - OLD_ARENA[0], gz - OLD_ARENA[1]) < OLD_ARENA[2] + 2.0)
    erase |= inland & (np.hypot(gx - OLD_SHOP[0], gz - OLD_SHOP[1]) < 12.0)
    erase |= inland & (np.hypot(gx - TELEPORT_OLD[0], gz - TELEPORT_OLD[1]) < 4.6)

    # the picture's own grain, brought in from 55 m away so the fill is not flat
    grain = snap - ndimage.gaussian_filter(snap, 6.0)
    dz_px = int(40.0 / (sz[1] - sz[0]))
    dx_px = int(30.0 / (sx[1] - sx[0]))
    grain_src = np.roll(np.roll(grain, -dz_px, axis=0), -dx_px, axis=1)
    ok_src = np.roll(np.roll(inland, -dz_px, axis=0), -dx_px, axis=1)
    grain_src = np.clip(np.where(ok_src, grain_src, 0.0), -26.0, 26.0)
    # the local grass tone, so a filled patch matches the grass around it. The
    # window is wider than any filled shape and the tone is kept in range, or the
    # middle of a big wash would divide by nothing and go black.
    grass = inland & ~erase
    gm = ndimage.gaussian_filter(np.where(grass, snap, 0.0), 70.0)
    gd = ndimage.gaussian_filter(grass.astype(float), 70.0)
    tone = np.clip(np.where(gd > 0.02, gm / np.maximum(gd, 1e-6), MEADOW_TONE), 74.0, 116.0)
    out = np.where(erase, tone + grain_src * 1.15, snap)

    # the wood: the same ratio the old wood has to the open grass, ragged edges
    bx0, bx1, bz0, bz1 = BELT
    edge = rect_out(gx, gz, bx0, bx1, bz0, bz1) + wob(snap.shape[:2], 34.0, 11, 11.0)
    band = smooth(4.0, -8.0, edge)
    band *= smooth(7.0, 15.0, np.hypot(gx - FOREST[0], gz - FOREST[1]))
    band *= (d < 2.0) * old_clip(gx, gz)   # the grown ring stays flat empty grass
    crown = np.zeros(snap.shape)
    for x, z in seats:
        px, pz = int(round(w2p(x, z)[0])), int(round(w2p(x, z)[1]))
        r = int(round(3.2 * scale))
        crown[max(0, pz - r):pz + r, max(0, px - r):px + r] = 1.0
    crown = np.asarray(Image.fromarray((crown * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(2.2)), float) / 255.0
    shade = np.clip(band * (0.34 + 0.66 * crown), 0.0, 1.0)
    out = out * (1.0 - shade * (1.0 - WOOD_RATIO))

    img = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "L")
    # the two things that were only moved get copied from the picture itself
    for (ox, oz), (nx, nz), rad in ((OLD_SHOP, CAFE, 11.0), (TELEPORT_OLD, (RESPAWN[0], RESPAWN[1]), 2.6)):
        x0, z0, x1, z1 = box(ox - rad, ox + rad, oz - rad, oz + rad)
        patch = art_src.crop((x0, z0, x1, z1))
        if (ox, oz) != (nx, nz):
            patch = patch.transpose(Image.FLIP_TOP_BOTTOM)
        px, pz = w2p(nx, nz)
        paste = Image.new("L", patch.size, 128)
        mask = Image.new("L", patch.size, 0)
        ImageDraw.Draw(mask).ellipse([0, 0, patch.width - 1, patch.height - 1], fill=255)
        mask = mask.filter(ImageFilter.GaussianBlur(4.0))
        img.paste(patch, (int(px - patch.width / 2), int(pz - patch.height / 2)), mask)

    draw = ImageDraw.Draw(img)
    # the arena's worn floor, feathered, then the sand at the new jetty
    for (cx, cz), rr, tone_v in (((ARENA[0], ARENA[1]), ARENA[2], SAND_TONE - 3),
                                ((PIER["x"], -76.0), 8.0, SAND_TONE - 10)):
        px, pz = w2p(cx, cz)
        disc = Image.new("L", img.size, 0)
        ImageDraw.Draw(disc).ellipse([px - rr * scale, pz - rr * scale,
                                      px + rr * scale, pz + rr * scale], fill=255)
        disc = disc.filter(ImageFilter.GaussianBlur(2.2 * scale * 0.4))
        img.paste(Image.new("L", img.size, int(tone_v)), (0, 0), disc)
    draw = ImageDraw.Draw(img)
    # and the network: a worn shoulder, then a trodden middle, in the picture's greys
    rng3 = random.Random(9)
    jittered = {}
    for name, pts in ROADS.items():
        if name == "brown":   # closed loop: only the interior joints are free to wander
            pts = pts + [pts[1]]
        jittered[name] = [(x + (0.0 if i == 0 or i == len(pts) - 1 else rng3.uniform(-0.7, 0.7)),
                           z + (0.0 if i == 0 or i == len(pts) - 1 else rng3.uniform(-0.7, 0.7)))
                          for i, (x, z) in enumerate(pts)]
    for wide, tone_v in ((2.6, ROAD_TONE - 26), (1.5, ROAD_TONE + 4)):
        wpx = max(3, int(round(wide * scale)))
        for pts in jittered.values():
            draw.line([w2p(x, z) for x, z in pts], fill=int(tone_v), width=wpx, joint="curve")
    print("map: filled %d px of the old painting, wood %d px, roads %d and %d px wide"
          % (int(erase.sum()), int((shade > 0.5).sum()),
             max(3, int(round(2.6 * scale))), max(3, int(round(1.5 * scale)))))
    if not dry:
        img.save(MAP_PATH, quality=90)
    img.resize((int(w * 0.34), int(h * 0.34))).save(os.path.join(SNAPSHOT, "map_after_small.png"))
    x0, z0, x1, z1 = box(-95, 60, -55, 5)
    img.crop((x0, z0, x1, z1)).save(os.path.join(SNAPSHOT, "map_after_north.png"))


# ------------------------------------------------------------------------ plan
def patch_plan(seats, plan, dry):
    plan.pop("lake", None)
    plan["home"] = [RESPAWN[0], RESPAWN[1]]
    plan["house"] = list(HOUSE)
    plan["cafe"] = list(CAFE)
    plan["arena"] = list(ARENA)
    plan["enemies"] = [list(e) for e in ENEMIES]
    plan["forest"] = list(FOREST)
    plan["sand"] = list(SAND)
    plan["station"] = {"deck": [STATION[0], STATION[1]], "gate": [STATION[0] + 3.6, STATION[1] + 1.0]}
    plan["pier"] = dict(PIER, gate=[PIER["x"], PIER["z0"]])
    plan["roads"] = {k: [[round(x, 2), round(z, 2)] for x, z in v] for k, v in ROADS.items()}
    plan["forest_belt"] = list(BELT)
    props = {k: [list(v) for v in vs] for k, vs in plan["props"].items()}
    solids = [list(v) for v in plan["solids"]]
    before = sum(len(v) for v in props.values()) + len(solids)
    for group in list(props):
        props[group] = [e for e in props[group] if not keep_out(e[0], e[1])]
    solids = [v for v in solids if not keep_out(v[0], v[1])]
    cleared = before - (sum(len(v) for v in props.values()) + len(solids))
    # the wood on the north band is built from models the island already owns
    trees = (props["CommonTree_1"] + props["CommonTree_2"] + props["CommonTree_5"]
             + props["Bush_Common"])
    rocks = props["Rock_Medium_1"] + props["Rock_Medium_2"] + props["Rock_Medium_3"]
    for i, (x, z) in enumerate(seats):
        if i % 5 == 4 and rocks:
            src_e = rocks[i % len(rocks)]
            props["Rock_Medium_2"].append([x, z, src_e[2], src_e[3]])
            solids.append([x, z, 0.6, 4.3])
        elif trees:
            src_e = trees[i % len(trees)]
            props[("CommonTree_1", "CommonTree_2", "CommonTree_5")[i % 3]].append(
                [x, z, src_e[2], src_e[3]])
            solids.append([x, z, float(src_e[2]) * 1.35, 4.35])
    plan["props"] = props
    plan["solids"] = solids
    after = sum(len(v) for v in props.values()) + len(solids)
    print("plan: lake gone, %d trees and rocks seated in the wood, %d cleared off the new ground, "
          "props+solids %d -> %d" % (len(seats), cleared, before, after))
    if not dry:
        with open(JSON_PATH, "w") as f:
            json.dump(plan, f, indent=1, ensure_ascii=False)
            f.write("\n")


def main():
    dry = "--dry" in sys.argv
    mask_src, art_src, plan = sources()

    def d_in(x, z):
        dx = abs(x - AT[0]) - (HALF[0] - CORNER)
        dz = abs(z - AT[1]) - (HALF[1] - CORNER)
        return float(np.hypot(max(dx, 0.0), max(dz, 0.0)) + min(max(dx, dz), 0.0) - CORNER)

    seats = seats_for(d_in)
    print("wood: %d seats between x %g..%g and z %g..%g" % (len(seats), BELT[0], BELT[1], BELT[2], BELT[3]))
    paint_mask(seats, mask_src, dry)
    paint_map(seats, art_src, dry)
    patch_plan(seats, plan, dry)
    print("dry run - nothing written" if dry else "wrote island.json, station/ground.png, hud/island.webp")


if __name__ == "__main__":
    main()
