#!/usr/bin/env python3
"""Draw the island plan that island.json carries, as pictures for the owner.

The engine's own screenshots show what she walks through; these show what was
planned: where the two cuts are, what each bridge is seated on, which plot every
house stands in and which door opens on which way, and how the railway's
formation comes ashore. Everything here is read from the plan of record, so the
pictures cannot drift from the world the game builds.

    python3 tools/draw_plan.py [out_dir]
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLAN = os.path.join(ROOT, "game", "game", "world", "island.json")
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "review-output", "desa")

GRASS = (122, 143, 84)
SAND = (214, 196, 148)
WATER = (74, 122, 150)
SEA = (58, 96, 124)
ROAD = (150, 142, 126)
PATH = (176, 166, 146)
ROOF = (166, 96, 74)
STONE = (196, 190, 178)
INK = (36, 34, 30)


def font(size):
    for path in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
        try:
            return ImageFont.load_default(size)
        except TypeError:
            return ImageFont.load_default()
    return ImageFont.load_default()


def shore(plan, x, z):
    b = plan["beach"]
    cx, cz = plan["at"]
    qx = abs(x - cx) - b["half"][0] + b["corner"]
    qy = abs(z - cz) - b["half"][1] + b["corner"]
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - b["corner"]


def channel(plan, x, z):
    best = -1000.0
    for c in plan["cuts"]:
        dx = c["half_w"] - abs(x - c["x"])
        dz = min(z - c["z0"], c["z1"] - z)
        best = max(best, min(dx, dz))
    return best


def ground_tone(plan, x, z):
    d = shore(plan, x, z)
    if d > 0.0:
        return SEA
    if d > -2.0:
        return SAND
    if channel(plan, x, z) > 0.0:
        return WATER
    if channel(plan, x, z) > -0.8:
        return SAND
    return GRASS


class View:
    """World metres to picture pixels: a crop, a scale, and z pointing up."""

    def __init__(self, plan, box, cell):
        self.x0, self.z0, self.x1, self.z1 = box
        self.cell = cell
        self.w = int(round((self.x1 - self.x0) / cell))
        self.h = int(round((self.z1 - self.z0) / cell))
        self.img = Image.new("RGB", (self.w, self.h), GRASS)
        px = self.img.load()
        for j in range(self.h):
            z = self.z1 - (j + 0.5) * cell
            for i in range(self.w):
                x = self.x0 + (i + 0.5) * cell
                px[i, j] = ground_tone(plan, x, z)

    def p(self, x, z):
        return ((x - self.x0) / self.cell, (self.z1 - z) / self.cell)

    def line(self, draw, pts, width, colour, closed=False):
        q = [self.p(x, z) for x, z in pts]
        if closed and len(q) > 2:
            q = q + [q[0]]
        if len(q) > 1:
            draw.line(q, fill=colour, width=width, joint="curve")

    def dot(self, draw, x, z, r, colour):
        cx, cz = self.p(x, z)
        draw.ellipse([cx - r, cz - r, cx + r, cz + r], fill=colour)

    def text(self, draw, x, z, label, size=15, colour=INK, dx=0, dy=0):
        cx, cz = self.p(x, z)
        cx += dx
        cz += dy
        shadow = (250, 248, 240)
        for ox, oy in ((1, 1), (-1, 1), (1, -1), (-1, -1), (0, 1), (1, 0)):
            draw.text((cx + ox, cz + oy), label, font=font(size), fill=shadow)
        draw.text((cx, cz), label, font=font(size), fill=colour)


def paint_ways(plan, view, draw, road_w, path_w):
    for name, pts in plan["roads"].items():
        wide = road_w if name in ("red", "orange", "blue", "brown") else path_w
        tone = ROAD if wide == road_w else PATH
        view.line(draw, [(x, z) for x, z in pts], wide, tone)


def paint_rail(plan, view, draw):
    rail = [(x, z) for x, z, _ in plan["rail"]]
    view.line(draw, rail, 7, (96, 88, 76), closed=True)
    view.line(draw, rail, 3, (206, 198, 178), closed=True)
    for leg in plan["rail_berm"]:
        view.line(draw, [tuple(v) for v in leg["line"]], 13, (198, 178, 134))
        view.line(draw, [tuple(v) for v in leg["line"]], 7, (96, 88, 76))
        view.line(draw, [tuple(v) for v in leg["line"]], 3, (206, 198, 178))


def paint_buildings(plan, view, draw, label=True):
    plots = {b["name"]: b for b in plan["buildings"]}
    for door in plan["doors"]:
        b = plots[door["name"]]
        x, z = b["at"]
        w, d = b["w"], b["d"]
        colour = STONE if b.get("shop") else ROOF
        corners = view.line
        rect = [(x - w * 0.5, z - d * 0.5), (x + w * 0.5, z - d * 0.5),
                (x + w * 0.5, z + d * 0.5), (x - w * 0.5, z + d * 0.5)]
        x0, z0 = view.p(*rect[0])
        x1, z1 = view.p(*rect[2])
        draw.rectangle([x0, z1, x1, z0], outline=(70, 52, 44), width=3)
        # the roof ridge: a line along the longer span, drawn where the kit puts it
        if w >= d:
            draw.line([(x0, (z0 + z1) / 2), (x1, (z0 + z1) / 2)], fill=colour, width=4)
        else:
            draw.line([((x0 + x1) / 2, z0), ((x0 + x1) / 2, z1)], fill=colour, width=4)
        dx, dz = door["at"]
        view.dot(draw, dx, dz, 5, (60, 42, 30))
        if label:
            view.text(draw, x, z, "%s\n%d tingkat" % (b["name"], b["storeys"]),
                      size=13, colour=(50, 36, 28), dy=-6)


def paint_fixed(plan, view, draw, size=15):
    st = plan["station"]["deck"]
    view.dot(draw, st[0], st[1], 9, (120, 74, 60))
    view.text(draw, st[0], st[1], "STASIUN", size=size, dy=-26)
    ar = plan["arena"]
    x0, y0 = view.p(ar[0] - ar[2], ar[1] + ar[2])
    x1, y1 = view.p(ar[0] + ar[2], ar[1] - ar[2])
    draw.ellipse([x0, y0, x1, y1], outline=(96, 72, 96), width=4)
    view.text(draw, ar[0], ar[1], "ARENA", size=size, dy=-8)
    pier = plan["pier"]
    gx, gz = pier["gate"]
    view.dot(draw, gx, gz, 7, (150, 120, 70))
    view.text(draw, gx, gz, "DERMAGA FERI", size=size, dy=16)
    for b in plan["bridges"]:
        view.dot(draw, b["at"][0], b["at"][1], 8, (236, 226, 200))
        view.dot(draw, b["at"][0], b["at"][1], 5, (110, 86, 58))
    for cut in plan["cuts"]:
        view.text(draw, cut["x"], cut["z1"] - 4.0, cut["name"].upper(), size=size,
                  colour=(24, 46, 62), dy=-22)


def whole(plan):
    view = View(plan, (plan["at"][0] - 300.0, -118.0, plan["at"][0] + 262.0, 118.0), 0.32)
    draw = ImageDraw.Draw(view.img)
    paint_ways(plan, view, draw, 9, 5)
    paint_rail(plan, view, draw)
    paint_buildings(plan, view, draw, label=False)
    paint_fixed(plan, view, draw, size=17)
    hx, hz = float(plan["house"][0]), float(plan["house"][1])
    view.text(draw, hx, hz + 8.0, "DESA", size=22, dy=6, dx=6)
    view.text(draw, -152.0, 7.0, "PADANG JOIN\n(yang masuk lewat sini)", size=19,
              colour=(30, 40, 60))
    view.text(draw, 108.0, -40.0, "HUTAN", size=19, colour=(36, 52, 34))
    view.text(draw, 20.0, 44.0, "jalan desa", size=15, colour=(60, 50, 40))
    view.text(draw, 186.0, -60.0, "lingkar rel 1,4 km\ndi atas air", size=15,
              colour=(40, 34, 28), dx=-70)
    return view.img


def village(plan):
    view = View(plan, (-2.0, 0.0, 112.0, 42.0), 0.075)
    draw = ImageDraw.Draw(view.img)
    paint_ways(plan, view, draw, 30, 16)
    paint_rail(plan, view, draw)
    paint_buildings(plan, view, draw, label=True)
    paint_fixed(plan, view, draw, size=22)
    for door in plan["doors"]:
        x, z = door["at"]
        view.text(draw, x, z, "pintu", size=14, colour=(48, 34, 26), dy=10)
    view.text(draw, 92.0, 20.0, "alun-alun:\nmerah, biru, oranye,\ncoklat bertemu", size=20,
              colour=(40, 34, 28), dx=18, dy=-60)
    view.text(draw, 20.0, 33.0, "barisan rumah, hadap jalan desa", size=20, dy=-40)
    return view.img


def canal(plan):
    view = View(plan, (-52.0, -22.0, 12.0, 40.0), 0.08)
    draw = ImageDraw.Draw(view.img)
    paint_ways(plan, view, draw, 26, 14)
    paint_rail(plan, view, draw)
    paint_buildings(plan, view, draw, label=True)
    paint_fixed(plan, view, draw, size=20)
    view.text(draw, -28.0, 18.0, "parit baru: jembatan kayu\ndi atas jalan merah", size=20,
              dx=-40, dy=-70)
    view.text(draw, -105.0 if -105.0 > view.x0 else view.x0 + 2, 14.0, "", size=18)
    return view.img


def railway(plan):
    view = View(plan, (120.0, -110.0, 236.0, 10.0), 0.09)
    draw = ImageDraw.Draw(view.img)
    paint_ways(plan, view, draw, 16, 9)
    paint_rail(plan, view, draw)
    paint_buildings(plan, view, draw, label=False)
    paint_fixed(plan, view, draw, size=20)
    view.text(draw, 180.0, -62.0, "tanjakan rel: tanah\ndibangun jadi badan\njalan (berm)",
              size=19, colour=(30, 26, 22), dx=-40, dy=10)
    view.text(draw, 208.0, -14.0, "masuk yard\nstasiun", size=18, dx=-40, dy=-6)
    return view.img


def main():
    with open(PLAN) as handle:
        plan = json.load(handle)
    os.makedirs(OUT, exist_ok=True)
    for name, image in (("peta", whole(plan)), ("desa", village(plan)),
                        ("parit", canal(plan)), ("rel", railway(plan))):
        path = os.path.join(OUT, name + ".png")
        image.save(path)
        print("wrote %s (%dx%d)" % (path, image.width, image.height))


if __name__ == "__main__":
    main()
