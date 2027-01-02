#!/usr/bin/env python3
"""Repaint the south lane (0.5.144) into the ground mask and the
minimap from the current island.json road data.

Writes only two things:
  - game/game/world/station/ground.png  G channel along south_lane
    (worn path, drawn exactly like build_island.path(): disc of radius
    PATH_WIDTH/2 in G, at 4x then blurred 1.0 and downscaled),
  - game/hud/island.webp                the same lane as a light track
    on the picture MiniMap.gd actually loads.

Both are repainted in place from their current pixels, so nothing
already painted moves. Run: python3 tools/repaint_south_lane.py
"""
import json
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLAN = json.load(open(os.path.join(ROOT, "game/game/world/island.json")))
AT = PLAN["at"]                      # pixel anchor of world 0,0
WORLD = PLAN["world"]                # [W, H] metres
MPP = PLAN["metres_per_pixel"]
LANE = [tuple(map(float, p)) for p in PLAN["roads"]["south_lane"]]
PATH_WIDTH = 4.8                     # same as build_island.PATH_WIDTH

GROUND = os.path.join(ROOT, "game/game/world/station/ground.png")
MINIMAP = os.path.join(ROOT, "game/game/hud/island.webp")


def to_px(x, z, scale):
    """World -> image pixels at the given supersample scale."""
    return ((x + WORLD[0] * 0.5) / MPP * scale,
            (z + WORLD[1] * 0.5) / MPP * scale)


def repaint_ground():
    img = Image.open(GROUND).convert("RGBA")
    back = img.split()
    g = back[1]
    # Lane stamp exactly like build_island.path(): a white disc of
    # PATH_WIDTH/2 swept along the polyline at 4x, blurred 1.0,
    # downscaled, then max-blended into G so old paint never fades.
    big = Image.new("L", (g.width * 4, g.height * 4), 0)
    draw = ImageDraw.Draw(big)
    pts = [to_px(x, z, 4.0) for x, z in LANE]
    r = PATH_WIDTH * 0.5 / MPP * 4.0
    for a, b in zip(pts, pts[1:]):
        draw.line([a, b], fill=255, width=int(r * 2))
    for p in pts:
        draw.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=255)
    lane_small = big.filter(ImageFilter.GaussianBlur(1.0)).resize(
        (g.width, g.height), Image.LANCZOS)
    g = ImageChops.lighter(g, lane_small)
    out = Image.merge("RGBA", (back[0], g, back[2], back[3]))
    out.save(GROUND)
    print("ground.png repainted along south_lane")


def repaint_minimap():
    img = Image.open(MINIMAP).convert("RGB")
    w, h = img.size
    big = img.resize((w * 4, h * 4), Image.LANCZOS)
    draw = ImageDraw.Draw(big)
    sx = big.width / (WORLD[0] / MPP)
    sy = big.height / (WORLD[1] / MPP)

    def mp(x, z):
        return (((x + WORLD[0] * 0.5) / MPP) * sx,
                ((z + WORLD[1] * 0.5) / MPP) * sy)
    pts = [mp(x, z) for x, z in LANE]
    r = PATH_WIDTH * 0.5 / MPP * sx
    draw.line(pts, fill=(232, 222, 190), width=max(2, int(r * 2)))
    for p in pts:
        draw.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r],
                     fill=(232, 222, 190))
    small = big.resize((w, h), Image.LANCZOS)
    small.save(MINIMAP, "WEBP", quality=88)
    print("island.webp repainted along south_lane")


if __name__ == "__main__":
    repaint_ground()
    repaint_minimap()
