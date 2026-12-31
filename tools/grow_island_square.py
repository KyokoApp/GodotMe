#!/usr/bin/env python3
"""Grow the main island to four times its area: twice as far in every
direction, evenly, so the outline stays the same shape instead of stretching.
Followed the way `extend_island_west.py` grew it westward once: the live
pictures are repainted and the plan's own content is left exactly where it is.

    python3 tools/grow_island_square.py            (Pillow)

The added land stays empty on purpose - flat meadow, no trees, no rocks, no
props: the owner decides what goes in it later. `tools/build_island.py` is NOT
run: it still describes the plan before the westward growth, so running it here
would replace the island's pictures with a different island.

Writes:
  game/game/world/island.json      beach.half and beach.corner twice as far out,
                                   world twice as wide, `meadow` holding the old
                                   island's own half (the grass, trees and rocks
                                   stay inside it). Every path, zone, house,
                                   prop and solid keeps its metre position.
  game/game/world/station/ground.png  the ground mask. Same canvas and the same
                                   number of pixels, now covering the whole new
                                   island, so 0.4 m per pixel: the new sand ring
                                   is painted, the old coastline's sand is
                                   washed back to meadow, and everything outside
                                   the canvas reads as plain land.
  game/game/hud/island.webp        the map picture: canvas twice as large at the
                                   same 7.5 px per metre, so the old island
                                   stays pixel for pixel what it is today and
                                   only the new land is painted to match.
"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter

WORLD = os.path.join("game", "game", "world")
JSON_PATH = os.path.join(WORLD, "island.json")
MASK_PATH = os.path.join(WORLD, "station", "ground.png")
MAP_PATH = os.path.join("game", "game", "hud", "island.webp")

LAND = 2.0  # twice each way = four times the area
MEADOW_TONE = (90, 90, 90)  # the picture's own grey for meadow
SAND_TONE = (165, 165, 165)  # and for sand
SEA_TONE = (44, 44, 44)  # and for sea
SUPERSAMPLE = 4  # painted four times larger and reduced, as build_island.py does


def paint_land(size, centre, span, meadow_half, meadow_corner, lake):
    """The mask's red channel: sand everywhere, meadow cut out of it, the lake's
    own beach back on top. Painted four times larger and blurred, so the border
    stays as soft as the one the plan paints."""
    ss = SUPERSAMPLE
    big = (size[0] * ss, size[1] * ss)
    sx = big[0] / span[0]  # pixels per metre, both ways (the canvas is square)
    sy = big[1] / span[1]

    def px(v):
        return (v - centre[0]) * sx + big[0] * 0.5

    def py(v):
        return (v - centre[1]) * sy + big[1] * 0.5

    layer = Image.new("L", big, 255)
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle((px(centre[0] - meadow_half[0]), py(centre[1] - meadow_half[1]),
                         px(centre[0] + meadow_half[0]), py(centre[1] + meadow_half[1])),
                        meadow_corner * sx, fill=0)
    # The lake keeps a beach of its own, exactly as the plan paints it.
    if lake:
        rx = (lake[2] + 5.0) * sx
        ry = (lake[3] + 5.0) * sy
        lx, ly = px(lake[0]), py(lake[1])
        d.ellipse((lx - rx, ly - ry, lx + rx, ly + ry), fill=255)
    return layer.filter(ImageFilter.GaussianBlur(1.2 * ss)).resize(size, Image.LANCZOS)


def main():
    with open(JSON_PATH, encoding="utf-8") as handle:
        plan = json.load(handle)

    half = [float(plan["beach"]["half"][0]), float(plan["beach"]["half"][1])]
    corner = float(plan["beach"]["corner"])
    width = float(plan["beach"]["width"])
    at = [float(plan["at"][0]), float(plan["at"][1])]
    world = [float(plan["world"][0]), float(plan["world"][1])]
    lake = [float(v) for v in plan["lake"]]
    if half[0] > 200.0:
        print("the island is already grown (half %.1f m); nothing to do" % half[0])
        return

    mask = Image.open(MASK_PATH).convert("RGBA")
    picture = Image.open(MAP_PATH).convert("RGB")
    old_px_per_m = picture.size[0] / world[0]

    new_half = [half[0] * LAND, half[1] * LAND]
    new_corner = corner * LAND
    new_meadow = [new_half[0] - width, new_half[1] - width]
    new_meadow_corner = new_corner - width
    new_world = [world[0] * LAND, world[1] * LAND]

    # ------------------------------------------------------------- island.json
    plan["beach"]["half"] = [round(v, 2) for v in new_half]
    plan["beach"]["corner"] = round(new_corner, 2)
    plan["world"] = [round(v, 2) for v in new_world]
    # The old island's own half: where its grass, trees and rocks stay.
    plan["meadow"] = [round(v, 2) for v in half]
    with open(JSON_PATH, "w", encoding="utf-8") as handle:
        json.dump(plan, handle, separators=(",", ":"))

    # --------------------------------------------------------- ground mask
    # The canvas keeps its size and covers twice the world, so the old island's
    # path and baked shade come along at half their resolution while the new
    # land is painted from scratch.
    global span
    span = new_world
    small = mask.resize((mask.size[0] // 2, mask.size[1] // 2), Image.LANCZOS)
    canvas = Image.new("RGBA", mask.size, (0, 0, 255, 255))  # plain land: no sand,
    # no path, no baked shade, no trampled earth - and that is also what lies
    # beyond the canvas, because the shader clamps its sampling there.
    canvas.paste(small, ((mask.size[0] - small.size[0]) // 2,
                         (mask.size[1] - small.size[1]) // 2))
    sand = paint_land(mask.size, at, new_world, new_meadow, new_meadow_corner, lake)
    channels = list(canvas.split())
    channels[0] = sand
    Image.merge("RGBA", channels).save(MASK_PATH, optimize=True)

    # ------------------------------------------------------------ map picture
    # Twice the canvas at the same pixels per metre: the old island is pasted
    # back 1:1, so nothing about it is resampled.
    size = (int(picture.size[0] * LAND), int(picture.size[1] * LAND))
    grown = Image.new("RGB", size, SEA_TONE)
    draw = ImageDraw.Draw(grown)

    def box(hx, hz):
        cx, cy = size[0] * 0.5, size[1] * 0.5
        return (cx - hx * old_px_per_m, cy - hz * old_px_per_m,
                cx + hx * old_px_per_m, cy + hz * old_px_per_m)

    # The new land: sand out to the new shore, meadow within a beach's width.
    grown.paste(SEA_TONE, (0, 0, size[0], size[1]))
    draw.rounded_rectangle(box(new_half[0], new_half[1]), new_corner * old_px_per_m,
                           fill=SAND_TONE)
    draw.rounded_rectangle(box(new_meadow[0], new_meadow[1]),
                           new_meadow_corner * old_px_per_m, fill=MEADOW_TONE)
    # The old island's picture goes back inside its own meadow - a hand's width
    # in from its old coast, so none of the sea it used to paint can show as a
    # dark patch inland - plus the station's own yard, which sits on that coast.
    # The sand of the old shore and the old sand spit wash back to meadow: that
    # coastline is grass now. The arena's clay floor keeps its tone.
    import numpy as np

    ppm = old_px_per_m
    grey = np.asarray(picture.convert("L")).astype(np.int16)
    arena = [float(v) for v in plan["arena"]]
    ys, xs = np.mgrid[0:picture.size[1], 0:picture.size[0]]
    ax = picture.size[0] * 0.5 + (arena[0] - at[0]) * ppm
    ay = picture.size[1] * 0.5 + (arena[1] - at[1]) * ppm
    in_arena = (xs - ax) ** 2 + (ys - ay) ** 2 < (15.0 * ppm) ** 2
    px = np.asarray(picture).astype(np.uint8)
    sandy = (grey >= 148) & (grey <= 186) & ~in_arena
    px[sandy] = MEADOW_TONE
    old = Image.fromarray(px)

    meadow_half = [half[0] - width, half[1] - width]
    land_only = Image.new("L", picture.size, 0)
    edge = ImageDraw.Draw(land_only)

    def world_rect(x0, z0, x1, z1, radius=0.0):
        return (picture.size[0] * 0.5 + (x0 - at[0]) * ppm,
                picture.size[1] * 0.5 + (z0 - at[1]) * ppm,
                picture.size[0] * 0.5 + (x1 - at[0]) * ppm,
                picture.size[1] * 0.5 + (z1 - at[1]) * ppm, radius * ppm)

    edge.rounded_rectangle(world_rect(-meadow_half[0], -meadow_half[1],
                                      meadow_half[0], meadow_half[1])[:4],
                           (corner - width) * ppm, fill=255)
    # (The beach station's own yard is left out on purpose: in the old picture
    # that corner was sea, and its dark tone would sit as a patch inland.)
    paste = land_only.filter(ImageFilter.GaussianBlur(3.0))
    grown.paste(old, ((size[0] - picture.size[0]) // 2, (size[1] - picture.size[1]) // 2),
                paste)
    grown.save(MAP_PATH, quality=90, method=6)

    print("island half %.1f x %.1f m (was %.1f x %.1f), corner %.1f m, world %.1f x %.1f m"
          % (new_half[0], new_half[1], half[0], half[1], new_corner,
             new_world[0], new_world[1]))
    print("mask %s at %.2f m per pixel; map %s at %.2f px per metre"
          % (mask.size, new_world[0] / mask.size[0], grown.size, old_px_per_m))
    print("kept: %d props, %d solids, paths, lake, house, arena, enemies - all at their own metres"
          % (len(plan["props"]), len(plan["solids"])))


if __name__ == "__main__":
    main()
