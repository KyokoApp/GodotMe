#!/usr/bin/env python3
"""0.5.137: pulau dibelah dua, semua lokasi dirapatkan ke sisi kanan.

Tahap 2 dari denah yang sama, penilaian HP pemilik 0.5.136:
  - kanal utara-selatan di x -105 membelah pulau; SM_Bridge_Stone (7,27 x 2,8 m,
    ting2,11 m, dari paket Drive pemilik) melintang di atasnya, dipakai apa adanya;
  - celah hutan di x 108 dari pantai utara ke z -26, SM_Bridge_Wood (4,4 x 2 m)
    jadi titian di atas jalan hutan, jadi hutan bisa dijelajahi;
  - sisi kiri (barat kanal) dibiarkan lapang: padang join + respawn (150 m);
  - rumah dan kafe berdempetan, tembok menyatu, tetap dua bangunan, hadap sama
    (dua-duanya pintu ke barat, pada garis x yang sama);
  - arena hanya digeser ke kanan (z tetap), stasiun ke ujung kanan, dermaga + feri
    dipindah ke pantai selatan-timur lewat transformasi kaku, bukan aset baru;
  - tiap jalan punya tujuan yang jelas: merah = padang -> jembatan -> pintu,
    oranye = pintu -> dermaga, biru = pintu -> stasiun, coklat = stasiun -> hutan
    -> titian kayu.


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

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from house_plans import house_plan  # denah per rumah, sumber yang sama dengan island.json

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

# the two cuts of water that split the island, each one exactly the span of a
# bridge from the owner's package: stone 7,27 m long, wood 4,40 m long
CUTS = [
    {"name": "belahan", "x": -105.0, "half_w": 3.65, "z0": -86.0, "z1": 86.0},
    # the second split, 65 m east of the first: the same wooden titian spans it,
    # so everything west of it - two thirds of the island - is one wide, empty
    # join field instead of a crowded shore
    {"name": "parit", "x": -28.0, "half_w": 2.20, "z0": -86.0, "z1": 86.0},
    # an inner channel: its head stops 15 m short of the north shore, so the wood
    # is split by water but never cut off from the island - no island in the island
    {"name": "celah_hutan", "x": 108.0, "half_w": 2.20, "z0": -66.0, "z1": -26.0},
]
BRIDGES = [
    # abut: how high the ground is built up under each end of the deck, so the
    # step from bank to bridge is a ramp she walks, not a wall. The stone bridge's
    # seat: tinggi tempat mesh itu diletakkan, dihitung dari profil mesh-nya
    # sendiri (SM_Bridge_Stone: jalanan M_Cobble 0,27..1,51 di atas tumpuan
    # 0..0,62 - permukaannya 0,80 di ujung dan 1,51 di punak, jadi diletakkan
    # -0,70: ujungnya 0,10 di atas pantai, punaknya 0,81, tanjakan 11 derajat;
    # SM_Bridge_Wood: lantai papan 0,66..0,72 di atas tiang 0..0,60, diletakkan
    # -0,50: lantainya 0,22 di atas pantai, tiangnya berdiri di air.)
    # abut: tinggi tanah yang dibangun di bawah tiap kepala jembatan, sampai ke
    # ujung lantai tersebut, dinaikkan 8 m pelan-pelan (<= 0,08 m per sel 1,5 m).
    {"model": "kitmodels/sm_bridge_stone.glb", "at": [-105.0, 7.0], "turn": 0.0,
     "span": 7.14, "deck": 2.11, "seat": -0.70, "deck_end": 0.80, "abut": 0.10,
     "carry": "road", "cut": "belahan"},
    {"model": "kitmodels/sm_bridge_wood.glb", "at": [-28.0, 10.0], "turn": 0.0,
     "span": 4.40, "deck": 0.72, "seat": -0.50, "deck_end": 0.72, "abut": 0.22,
     "carry": "road", "cut": "parit"},
    {"model": "kitmodels/sm_bridge_wood.glb", "at": [108.0, -44.0], "turn": 0.0,
     "span": 4.40, "deck": 0.72, "seat": -0.50, "deck_end": 0.72, "abut": 0.22,
     "carry": "path", "cut": "celah_hutan"},
]
# The harbour moves as one rigid body, so no piece of it is invented: every point
# of ShopShip is turned -90 deg about Y around the old pier's land end and slid to
# the east beach, where the pier now runs due east over the waterline at z 4.
HARBOUR_PIVOT = (-230.0, -73.0)
HARBOUR = {"turn": -90.0, "pivot": [HARBOUR_PIVOT[0], HARBOUR_PIVOT[1]],
           "at": [188.0, 4.0], "shift": [418.0, 77.0]}

RESPAWN = (-150.0, 7.0, 13.0)       # the left half: the join field, kept empty
TELEPORT_OLD = (-40.4, 14.4)        # where the painted teleport disc sits now
# The village street runs east from the second bridge, and every building stands
# on it: front wall 6 m off the centreline (3,6 m off the metalling), door onto the
# street, none of them at the water's edge. Numbers here are the plan, so Diorama,
# the mask, the picture and the tests all read the same street.
# the kit's wall module, measured from the GLB: 2,00 m wide, 3,12 m high
WALL_MODULE = 2.0

HOUSE = (26.0, 10.0, 1.0)           # Zhao's own house: 8 x 8 m, two storeys, door south
CAFE = (37.22, 8.78)                  # Kafe Lavender, 10 x 14: its west wall shares the
                                    # house's east wall plane at x 30, and both front
                                    # walls land on z 14 - two buildings, one wall line,
                                    # one shared facing, both doors on the street
OLD_HOUSE = (20.0, 15.0)            # where the old shell and its lane stood
OLD_CAFE = (23.14, 24.30)           # the shophouse's place in the 0.5.137 picture
JOIN_EAST = -28.0                   # west of this cut: the join field, kept empty
BUILDINGS = [
    # at, width, depth, storeys, roof, wall, door side, dressing - every piece of
    # these comes from the Medieval Village kit already shipped in kitmodels/
    # (KitBuilding.gd); kafe stays ShopHouse's own build, so it is listed here only
    # to tell the plan where its walls and its door stand
    {"name": "rumah", "at": [26.0, 10.0], "w": 8.0, "d": 8.0, "storeys": 2,
     "roof": "roundtiles_8x8", "wall": "plaster", "door": "+z",
     "porch": True, "balcony": True, "chimney": True, "player": True, "paddock": True},
    {"name": "kafe", "at": [37.22, 8.78], "w": 14.44, "d": 10.44, "storeys": 1,
     "roof": "roundtiles_8x14", "wall": "plaster", "door": "+z", "shop": True},
    {"name": "rumah-kecil", "at": [49.0, 10.0], "w": 6.0, "d": 6.0, "storeys": 1,
     "roof": "roundtiles_6x6", "wall": "wood", "door": "+z", "porch": True,
     "chimney": True, "paddock": True},
    {"name": "kios", "at": [62.0, 11.0], "w": 8.0, "d": 6.0, "storeys": 1,
     "roof": "roundtiles_6x8", "wall": "brick", "door": "+z", "awning": True,
     "crates": 2, "paddock": True},
    {"name": "pandai-besi", "at": [78.0, 10.0], "w": 8.0, "d": 8.0, "storeys": 2,
     "roof": "roundtiles_8x8", "wall": "stone", "door": "+z", "jetty": True,
     "chimney": True, "crates": 1, "paddock": True},
    {"name": "gudang", "at": [95.0, 10.0], "w": 10.0, "d": 6.0, "storeys": 2,
     "roof": "roundtiles_8x8", "wall": "stone", "door": "+z", "crates": 3,
     "wagon": True, "paddock": True},
    {"name": "rumah-besar", "at": [56.0, 30.0], "w": 8.0, "d": 8.0, "storeys": 2,
     "roof": "roundtiles_8x8", "wall": "plaster", "door": "-z", "balcony": True,
     "chimney": True, "paddock": True},
    {"name": "menara", "at": [68.0, 31.0], "w": 6.0, "d": 6.0, "storeys": 3,
     "roof": "tower_roundtiles", "wall": "stone", "door": "-z", "balcony": True, "paddock": True},
    {"name": "rumah-tangga", "at": [80.0, 31.0], "w": 8.0, "d": 6.0, "storeys": 2,
     "roof": "roundtiles_6x8", "wall": "brick", "door": "-z", "jetty": True,
     "balcony": True, "chimney": True, "crates": 1, "paddock": True},
    # Toko buah terbuka dan garasi mobil (0.5.144): dibangun sendiri oleh
    # TokoBuah.gd / GarasiMobil.gd dari potongan kit yang sama - di daftar
    # ini hanya supaya denah, apron tanah dan peta tahu petaknya berdiri.
    {"name": "toko-buah", "at": [34.0, 42.0], "w": 12.0, "d": 8.0, "stall": True,
     "door": "-z", "paddock": True},
    {"name": "garasi", "at": [54.0, 42.0], "w": 8.0, "d": 6.0, "garage": True,
     "door": "-z", "paddock": True},
]
OLD_SHOP = (-102.0, 16.0)
ARENA = (145.0, 39.0, 26.0)         # right, and low: only slid east from where it was
OLD_ARENA = (79.0, 39.0, 33.0)
ENEMIES = [(130.0, 30.0), (160.0, 34.0), (145.0, 52.0)]
OLD_ENEMY_PATCHES = [(70.0, 30.0), (92.0, 34.0), (84.0, 52.0)]
FOREST = (70.0, -32.0)              # the clearing the wood is built around
SAND = (188.0, 18.0)                # the south-east beach the orange road runs out to
STATION = (190.0, -25.0)            # the far right: the deck's centre, 7 m off the water
PIER = {"x": 203.0, "yard_z": 4.0, "z0": 188.0, "z1": 200.0, "berth": [203.0, 0.3], "basin": [197.5, -5.5, 208.0, 3.2, -1.8],
        "along": "x"}   # east beach: the deck runs from x 188 inland to x 200 over the sea
BELT = (40.0, 168.0, -62.0, -8.0)   # forest + rocks, right of the cut, split by the inlet
OLD_HALF = (122.8, 40.8)             # the shore the island had before it was grown
OLD_CORNER = 21.0                     # its corner went with the growth, x0.5
SEAT_GAP = 5.6

# the railway's own corridor (RailLine.gd: POINTS, x and z only): the wood is
# allowed to be walked through, but never to be grown across the tracks
RAIL = [ # the coastal circuit the railway lays: x, z and the rail's own height.
    # The same line as world/RailLine.gd (POINTS), measured 14 m off the waterline all
    # the way round so every metre of the formation stands on ground this island's mesh
    # actually has: two straight crossings over the east beach, then the deep water carried
    # on Railway's own trestles. The line this replaced wandered to z -158, sixty metres
    # past the meshed floor, which is why it read as rails lying in the open sea.
    (193.6, -29.6, -0.32),
    (174.0, -29.6, -0.32),
    (168.0, -42.0, 0.05),
    (177.0, -58.0, 0.8),
    (190.0, -74.0, 1.35),
    (201.8, -77.3, 1.6),
    (161.8, -95.6, 1.6),
    (122.4, -95.6, 1.6),
    (61.1, -95.6, 1.6),
    (12.0, -95.6, 1.6),
    (-39.0, -95.6, 1.6),
    (-87.8, -95.6, 1.6),
    (-138.8, -95.6, 1.6),
    (-193.3, -95.6, 1.6),
    (-248.2, -95.6, 1.6),
    (-265.9, -92.2, 1.6),
    (-278.6, -85.7, 1.6),
    (-288.2, -77.3, 1.6),
    (-295.3, -67.6, 1.6),
    (-300.0, -56.9, 1.6),
    (-302.5, -45.7, 1.6),
    (-302.8, -11.3, 1.6),
    (-302.5, 45.7, 1.6),
    (-300.0, 56.9, 1.6),
    (-295.3, 67.6, 1.6),
    (-288.2, 77.3, 1.6),
    (-278.6, 85.7, 1.6),
    (-265.9, 92.2, 1.6),
    (-248.2, 95.6, 1.6),
    (-208.8, 95.6, 1.6),
    (-147.5, 95.6, 1.6),
    (-98.4, 95.6, 1.6),
    (-47.4, 95.6, 1.6),
    (1.4, 95.6, 1.6),
    (52.4, 95.6, 1.6),
    (106.9, 95.6, 1.6),
    (161.8, 95.6, 1.6),
    (179.5, 92.2, 1.6),
    (192.2, 85.7, 1.6),
    (201.8, 77.3, 1.6),
    (208.9, 67.6, 1.6),
    (213.6, 56.9, 1.6),
    (216.1, 45.7, 2.2),
    (216.4, 20.0, 3.8),
    (216.4, 0.0, 5.2),
    (216.4, -16.0, 0.45),
    (216.4, -29.6, -0.32),
]
RAIL_BERM = [
    {"line": [[174.75, -54.0], [177.0, -58.0], [180.25, -62.0], [183.5, -66.0], [186.75, -70.0]], "top": 0.63, "half": 4.4},
    {"line": [[216.4, -22.0], [216.4, -29.6], [211.84, -29.6], [207.28, -29.6]], "top": -0.56, "half": 4.4},
]


ROADS = {
    # merah: jalan kedatangan - padang join, dua kali nyeberang air, lalu jadi
    # jalan desa dan berhenti di alun-alun (92,20) tempat tiga jalan bertemu
    "red": [(-150.0, 7.0), (-125.0, 7.0), (-105.0, 7.0), (-80.0, 7.5), (-28.0, 10.0),
            (2.0, 14.0), (16.0, 20.0), (44.0, 20.0), (70.0, 20.0), (92.0, 20.0)],
    # oranye: dari alun-alun ke dermaga timur dan ferinya; cabangnya ke pintu
    # arena, berhenti 2 m di luar pagarnya
    "orange": [(92.0, 20.0), (112.0, 15.0), (140.0, 10.0), (168.0, 6.0), (186.0, 4.0)],
    "orange_branch": [(112.0, 15.0), (124.0, 24.0)],
    # jalur selatan (0.5.144): cabang dari jalan merah ke selatan menuju
    # toko buah dan garasi, lalu membelok timur di depan keduanya
    "south_lane": [(42.0, 20.0), (42.0, 26.0), (44.0, 32.0), (48.0, 36.5),
                   (54.0, 38.0)],
    # biru: dari alun-alun ke stasiun paling ujung, lewat tepi utara hutan
    "blue": [(92.0, 20.0), (104.0, 8.0), (120.0, -4.0), (150.0, -12.0), (176.0, -18.0),
             (188.0, -23.0)],
    # coklat: lingkaran dalam hutan - kedua ujungnya menempel jalan biru, dan
    # menyeberangi celah air tepat di titian kayunya
    "brown": [(104.0, 8.0), (96.0, -6.0), (84.0, -20.0), (86.0, -36.0), (96.0, -44.0),
              (108.0, -44.0), (122.0, -46.0), (140.0, -50.0), (158.0, -40.0),
              (166.0, -24.0), (150.0, -12.0)],
    # padang join di kiri: lingkaran jalan kaki yang pulang ke pad, dan satu
    # lorong ke jembatan batu supaya orang berjalan punya arah
    "respawn": [(-150.0, 7.0), (-162.0, 20.0), (-150.0, 34.0), (-138.0, 20.0),
                (-150.0, 7.0)],
    "join_spur": [(-150.0, 7.0), (-150.0, -14.0), (-126.0, -16.0), (-112.0, 7.0)],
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


def disc_field(seats, to_px, shape, radius, blur):
    """A crown per seat as a soft disc, so the wood dapples instead of tiling."""
    h, w = shape
    field = np.zeros(shape)
    r = int(round(radius))
    yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
    disc = (xx * xx + yy * yy) <= radius * radius
    for x, z in seats:
        px, pz = int(round(to_px(x, z)[0])), int(round(to_px(x, z)[1]))
        x0, x1 = max(0, px - r), min(w, px + r + 1)
        z0, z1 = max(0, pz - r), min(h, pz + r + 1)
        if x1 > x0 and z1 > z0:
            field[z0:z1, x0:x1] = np.maximum(
                field[z0:z1, x0:x1], disc[z0 - pz + r:z1 - pz + r, x0 - px + r:x1 - px + r])
    if blur > 0.0:
        field = np.asarray(Image.fromarray((field * 255).astype(np.uint8)).filter(
            ImageFilter.GaussianBlur(blur)), float) / 255.0
    return field


def channel_field(gx, gz, grow=0.0):
    """How deep into a cut of water a grid stands: positive inside, negative inland."""
    best = np.full(gx.shape, -1e9)
    for c in CUTS:
        best = np.maximum(best, -rect_out(gx, gz, c["x"] - c["half_w"] - grow,
                                         c["x"] + c["half_w"] + grow, c["z0"], c["z1"]))
    return best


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


def door_of(b):
    """Where the door of a plot stands, in world metres, so that the plan, the
    painted map and the walls KitBuilding puts up all say the same place.

    A kit doorframe stands on the middle of a wall module of the kit's own 2 m
    grid, not on the middle of the plot: when an odd number of modules fits the
    face those two are the same point, and when an even number fits, the module
    nearest the middle sits half a module to the left. Kafe Lavender builds
    herself in ShopHouse.gd, so her doorway stays on her own centre."""
    x, z = b["at"]
    side = b["door"]
    out = 1.0 if side.startswith("+") else -1.0
    span = b["d"] * 0.5 if side in ("+z", "-z") else b["w"] * 0.5
    along = b["w"] if side in ("+z", "-z") else b["d"]
    shift = 0.0
    if not b.get("shop"):
        modules = max(2, int(round(along / WALL_MODULE)))
        shift = -WALL_MODULE * 0.5 if modules % 2 == 0 else 0.0
    if side in ("+z", "-z"):
        return [round(x + shift, 2), round(z + out * (span + 0.5), 2)]
    return [round(x + out * (span + 0.5), 2), round(z + shift, 2)]


def on_road(x, z, half_width):
    return max(max(1.0 - dist_seg(x, z, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1]) / half_width
                   for i in range(len(pts) - 1)) for pts in ROADS.values()) > 0.0


def keep_out(x, z):
    """Nothing may stand on a road, in the arena, under a building, or in a cut."""
    if on_road(x, z, 6.0):
        return True
    if x < JOIN_EAST:          # west of the second cut: the join field, open grass
        return True
    rail = min(dist_seg(x, z, RAIL[i][0], RAIL[i][1], RAIL[(i + 1) % len(RAIL)][0],
                        RAIL[(i + 1) % len(RAIL)][1]) for i in range(len(RAIL)))
    if rail < 6.0:             # never grow a tree across the tracks
        return True
    for c in CUTS:             # no tree roots in a channel
        if abs(x - c["x"]) < c["half_w"] + 4.0 and c["z0"] < z < c["z1"]:
            return True
    if abs(x - STATION[0]) < 12.0 and abs(z - STATION[1]) < 10.0:
        return True            # the station platform and its sand rise
    if np.hypot(x - (PIER["x"] - 10.0), z - PIER["yard_z"]) < 13.0:
        return True            # the harbour yard
    for b in BRIDGES:          # nor under a bridge's arch
        if abs(x - b["at"][0]) < 6.0 and abs(z - b["at"][1]) < 5.0:
            return True
    for b in BUILDINGS:        # no tree in a yard or under a wall
        bx, bz = b["at"]
        if abs(x - bx) < b["w"] * 0.5 + 5.5 and abs(z - bz) < b["d"] * 0.5 + 5.5:
            return True
    for cx, cz, r in ((RESPAWN[0], RESPAWN[1], RESPAWN[2] + 2.0),
                      (ARENA[0], ARENA[1], ARENA[2] + 1.0),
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
        if d_in(x, z) > -12.0 or keep_out(x, z):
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
    for b in BUILDINGS:                       # each plot: a yard, worn to earth
        bx, bz = b["at"]
        out = np.maximum(np.abs(gx - bx) - b["w"] * 0.5, np.abs(gz - bz) - b["d"] * 0.5)
        wear = np.maximum(wear, 1.0 - smooth(1.2, 6.0, out))
    al = np.where(dry_land, np.minimum(al, 255.0 - wear * 215.0), 255.0)

    # the two cuts of water: sand on the banks, no road and no blade in them
    chan = channel_field(gx, gz)
    banks = smooth(-3.6, -0.4, chan)
    r = np.maximum(r, banks * 255.0)

    g = worn_field(gx, gz, 1.7)
    rng = random.Random(31)
    g = np.clip(g + (np.array([rng.random() - 0.5 for _ in range(w * h)]).reshape(h, w)) * 0.08, 0.0, 1.0)
    g = np.where(dry_land & (chan < -1.2), g * 255.0, 0.0)

    # the wood's shade, with a border that is never ruled
    bx0, bx1, bz0, bz1 = BELT
    edge = rect_out(gx, gz, bx0, bx1, bz0, bz1) + wob(a.shape[:2], 26.0, 11, 9.0)
    band = smooth(3.0, -6.0, edge)
    band *= smooth(6.0, 13.0, np.hypot(gx - FOREST[0], gz - FOREST[1]))   # the clearing
    band *= smooth(-8.0, -13.0, d)                                         # never on the beach ring
    band *= 1.0 - smooth(3.0, 7.0, worn_field(gx, gz, 3.0))               # roads stay open
    band *= smooth(0.0, 2.4, -chan)                                       # not across a cut
    # the wood itself casts the shade: crowns dapple it, the way the old wood is
    # baked, instead of a flat rectangle of one tone
    crown = disc_field(seats, lambda x, z: ((x - sx[0]) / (sx[1] - sx[0]) * w,
                                            (z - sz[0]) / (sz[1] - sz[0]) * h), a.shape[:2], 5.0, 2.4)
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
    band *= smooth(-8.0, -13.0, d)          # the beach ring stays flat empty grass
    crown = disc_field(seats, w2p, snap.shape[:2], 3.4 * scale, 3.2)
    shade = np.clip(band * (0.34 + 0.66 * crown), 0.0, 1.0)
    out = out * (1.0 - shade * (1.0 - WOOD_RATIO))

    # the channel is open water: the picture's own sea grey, with a sand rim
    chan = channel_field(gx, gz)
    sea_tone = float(np.median(snap[d > 9.0])) if (d > 9.0).any() else 44.0
    water = smooth(-0.5, 0.9, chan)
    out = out * (1.0 - water) + sea_tone * water
    rim = smooth(-3.8, -0.5, chan) * (1.0 - water) * (1.0 - smooth(-7.0, -1.0, d))
    out = out * (1.0 - rim * 0.8) + SAND_TONE * (rim * 0.8)
    print("cut: %d px of water at tone %.0f, %d px of sand bank"
          % (int((water > 0.5).sum()), sea_tone, int((rim > 0.5).sum())))

    img = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "L")
    # the two things that were only moved get copied from the picture itself
    for (ox, oz), (nx, nz), rad in ((OLD_SHOP, CAFE, 11.0), (TELEPORT_OLD, (RESPAWN[0], RESPAWN[1]), 2.6),
                                    (OLD_HOUSE, (HOUSE[0], HOUSE[1]), 9.0), (OLD_CAFE, CAFE, 8.0)):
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
                                ((PIER["x"] - 7.0, PIER["yard_z"]), 8.0, SAND_TONE - 10)):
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
    # and the crossings: the deck is drawn over the water, rail to rail
    for b in BRIDGES:
        bx, bz = b["at"]
        px, pz = w2p(bx, bz)
        half_px = int(round((b["span"] * 0.5 + 1.1) * scale))
        deck_px = max(3, int(round((2.8 if "Stone" in b["model"] else 2.0) * scale)))
        draw.rectangle([px - half_px, pz - deck_px // 2, px + half_px, pz + deck_px // 2],
                       fill=int(ROAD_TONE + 14))
        draw.rectangle([px - half_px, pz - deck_px // 2, px + half_px, pz + deck_px // 2],
                       outline=int(ROAD_TONE - 22), width=max(2, int(scale)))
    # the plots, drawn the way the old painted village is: a yard, then a roof
    # with its ridge, then the eaves' shadow - no invented silhouette
    for b in BUILDINGS:
        bx, bz = b["at"]
        x0, z0, x1, z1 = box(bx - b["w"] * 0.5, bx + b["w"] * 0.5, bz - b["d"] * 0.5, bz + b["d"] * 0.5)
        yard = box(bx - b["w"] * 0.5 - 4.0, bx + b["w"] * 0.5 + 4.0,
                   bz - b["d"] * 0.5 - 4.0, bz + b["d"] * 0.5 + 4.0)
        img.paste(Image.new("L", (yard[2] - yard[0], yard[3] - yard[1]), int(SAND_TONE - 34)),
                  (yard[0], yard[1]))
        draw.rectangle([x0, z0, x1, z1], fill=int(ROAD_TONE - 66))
        draw.rectangle([x0, z0, x1, z1], outline=int(ROAD_TONE - 96), width=max(2, int(scale)))
        if b["door"] in ("+z", "-z"):
            mid = int((x0 + x1) / 2)
            draw.line([(mid - 3 * scale, z1 if b["door"] == "+z" else z0),
                       (mid + 3 * scale, z1 if b["door"] == "+z" else z0)],
                      fill=int(ROAD_TONE + 22), width=max(2, int(scale)))
        else:
            mid = int((z0 + z1) / 2)
            xw = x1 if b["door"] == "+x" else x0
            draw.line([(xw, mid - 3 * scale), (xw, mid + 3 * scale)],
                      fill=int(ROAD_TONE + 22), width=max(2, int(scale)))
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
    plan["station"] = {"deck": [STATION[0], STATION[1]], "gate": [STATION[0] + 5.5, STATION[1]]}
    plan["pier"] = dict(PIER, gate=[PIER["z0"], PIER["yard_z"]], harbour=dict(HARBOUR))
    plan["cuts"] = [dict(c) for c in CUTS]
    plan["bridges"] = [dict(b, walk=round(float(b["seat"]) + float(b["deck_end"]), 3))
                       for b in BRIDGES]
    plan["roads"] = {k: [[round(x, 2), round(z, 2)] for x, z in v] for k, v in ROADS.items()}
    plan["buildings"] = [dict(b, at=[float(b["at"][0]), float(b["at"][1])],
                              **({} if (b.get("shop") or b.get("stall") or b.get("garage")) else {"plan": house_plan(b)}))
                       for b in BUILDINGS]
    # every door, in world space: the street, the tests and ContentSmoke all walk
    # from these, so a door that is not near a road cannot hide in the plan
    plan["doors"] = [dict(name=b["name"], at=door_of(b)) for b in BUILDINGS
                     if not (b.get("stall") or b.get("garage"))]
    # the line and its roadbed, so the world, the paper map and the tests all measure
    # the same railway
    plan["rail"] = [[x, z, y] for x, z, y in RAIL]
    plan["rail_berm"] = [dict(b, line=[list(v) for v in b["line"]]) for b in RAIL_BERM]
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
