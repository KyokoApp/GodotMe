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

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter
from scipy import ndimage

WORLD = os.path.join("game", "game", "world")
JSON_PATH = os.path.join(WORLD, "island.json")
MASK_PATH = os.path.join(WORLD, "station", "ground.png")
MAP_PATH = os.path.join("game", "game", "hud", "island.webp")

LAND = 2.0  # twice each way = four times the area
MEADOW_TONE = (90, 90, 90)  # the picture's own grey for meadow
SAND_TONE = (165, 165, 165)  # and for sand
SEA_TONE = (44, 44, 44)  # and for sea
SUPERSAMPLE = 4  # painted four times larger and reduced, as build_island.py does
GRASS_REL = (-50.0, -5.0)  # a plain stretch of the island's own ground in the picture
SAND_REL = (111.0, -13.0)  # and its east dunes, for the new beach ring
TILE = (150, 90)  # pixels of each, about 20 x 12 m of ground
FADE = 20.0  # metres over which the old coast sinks into the new grass


def shrink(image, size):
    """Halve a picture band by band. Pillow resamples RGBA with the alpha
    premultiplied, so every channel lying under an empty alpha - the trampled
    earth round the enemies - collapses to nothing: the baked shade there fell
    from 255 to 17, which the shader paints as a dark bruise on the ground."""
    return Image.merge(image.mode, [band.resize(size, Image.LANCZOS)
                                    for band in image.split()])


def crop_at(image, rel, ppm, wh):
    """A window of a picture, given in metres from the island's centre."""
    cx = image.size[0] * 0.5 + rel[0] * ppm
    cy = image.size[1] * 0.5 + rel[1] * ppm
    return (int(cx - wh[0] / 2), int(cy - wh[1] / 2), int(cx + wh[0] / 2), int(cy + wh[1] / 2))


def mirror_detail(image, box, size, base):
    """Repeat the *grain* of a patch of the picture across a canvas, flipping every
    other copy so the joins never show, over a flat tone of the caller's choosing.
    The patch's own blotches come off first: taken raw, its soft dark patches
    repeat as a grid of smudges and the new land looks papered, not grown."""
    patch = np.asarray(image.crop(box)).astype(np.uint8)
    low = np.asarray(Image.fromarray(patch).filter(ImageFilter.BoxBlur(11))).astype(np.int16)
    grain = patch.astype(np.int16) - low
    h, w = grain.shape[:2]
    out = np.zeros((size[1], size[0], 3), dtype=np.int16)
    for y in range(0, size[1], h):
        for x in range(0, size[0], w):
            piece = grain[:, ::-1] if (x // w) % 2 else grain
            piece = piece[::-1] if (y // h) % 2 else piece
            dy, dx = min(h, size[1] - y), min(w, size[0] - x)
            out[y:y + dy, x:x + dx] = piece[:dy, :dx]
    flat = np.asarray(Image.new("RGB", size, base)).astype(np.int16)
    return Image.fromarray(np.clip(flat + out, 0, 255).astype(np.uint8))


def sdf(px_, pz_, hx, hz, corner):
    """Signed metres to a rounded rectangle's outline, negative inside: the same
    maths the game's shore runs, so a wash follows the waterline it replaces."""
    ax = np.abs(px_) - hx + corner
    az = np.abs(pz_) - hz + corner
    return (np.sqrt(np.maximum(ax, 0.0) ** 2 + np.maximum(az, 0.0) ** 2)
            + np.minimum(np.maximum(ax, az), 0.0) - corner)


def leak_sea(dark, shore):
    """Sea the render painted past its own waterline: the land stands high, so the
    far shore's water reaches inside the outline. A dark patch is washed only where
    it starts at that outline - an enclosed pool, the lake or the hollow by the
    wind park, is the island's own art and stays exactly as drawn."""
    if not dark.any():
        return np.zeros_like(dark)
    blobs = ndimage.label(dark)[0]
    at_the_shore = dark & (shore >= -8.0) & (shore <= 1.0)
    if not at_the_shore.any():
        return np.zeros_like(dark)
    return np.isin(blobs, np.unique(blobs[at_the_shore])) & (shore <= 1.0)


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
    # `sand` names a beach to stand on, not scenery: the old beach is inland
    # grass now, so the anchor moves to the new shore's sand band, 3 m inside it.
    plan["sand"] = [round(at[0] + new_half[0] - 3.0, 1), 6.0]
    with open(JSON_PATH, "w", encoding="utf-8") as handle:
        json.dump(plan, handle, separators=(",", ":"))

    # --------------------------------------------------------- ground mask
    # The canvas keeps its size and covers twice the world, so the old island's
    # path and baked shade come along at half their resolution while the new
    # land is painted from scratch.
    global span
    span = new_world
    small = shrink(mask, (mask.size[0] // 2, mask.size[1] // 2))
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
    # Twice the canvas at the same pixels per metre, so the old island goes back
    # at its own place and its own scale and nothing about it is resampled. The
    # land that grew around it is covered with the picture's own surfaces - the
    # grain of its ground and of its east dunes, mirrored into tiles over a flat
    # tone - so the new land is felt and sand rather than a grey sheet.
    size = (int(picture.size[0] * LAND), int(picture.size[1] * LAND))
    ppm = old_px_per_m
    offset = ((size[0] - picture.size[0]) // 2, (size[1] - picture.size[1]) // 2)
    meadow_tile = mirror_detail(picture, crop_at(picture, GRASS_REL, ppm, TILE), size,
                                MEADOW_TONE)
    sand_tile = mirror_detail(picture, crop_at(picture, SAND_REL, ppm, TILE), size,
                              SAND_TONE)
    grown = Image.new("RGB", size, SEA_TONE)

    def canvas_box(hx, hz):
        return (size[0] * 0.5 - hx * ppm, size[1] * 0.5 - hz * ppm,
                size[0] * 0.5 + hx * ppm, size[1] * 0.5 + hz * ppm)

    meadow = Image.new("L", size, 0)
    ImageDraw.Draw(meadow).rounded_rectangle(canvas_box(new_meadow[0], new_meadow[1]),
                                             new_meadow_corner * ppm, fill=255)
    beach_ring = Image.new("L", size, 0)
    ImageDraw.Draw(beach_ring).rounded_rectangle(canvas_box(new_half[0], new_half[1]),
                                                 new_corner * ppm, fill=255)
    grown.paste(meadow_tile, (0, 0), meadow)
    grown.paste(sand_tile, (0, 0), ImageChops.subtract(beach_ring, meadow))

    # ...and the old island over that, its beach taken away: that coastline is
    # grass now, so nothing may mark where it used to run.
    grey = np.asarray(picture.convert("L")).astype(np.int16)
    ys, xs = np.mgrid[0:picture.size[1], 0:picture.size[0]]
    rx = (xs - picture.size[0] * 0.5) / ppm
    rz = (ys - picture.size[1] * 0.5) / ppm
    shore = sdf(rx, rz, half[0], half[1], corner)
    arena = [float(v) for v in plan["arena"]]
    in_arena = ((rx - (arena[0] - at[0])) ** 2
                + (rz - (arena[1] - at[1])) ** 2 < 15.0 ** 2)
    # What the plan itself calls a beach: the mask's red channel is the game's own
    # sand, so the picture loses exactly the ground that stops being a beach - the
    # ring and the dunes - while the shop's smooth yard, the felt grass, the paths,
    # the lake and the arena keep the tones they have today. Only where the
    # picture really painted pale ground, and whatever the mask forgot within 20 m
    # of the old waterline.
    mask_r = np.asarray(mask.split()[0])
    mu = np.clip(((rx / world[0] + 0.5) * (mask_r.shape[1] - 1)).astype(int),
                 0, mask_r.shape[1] - 1)
    mv = np.clip(((rz / world[1] + 0.5) * (mask_r.shape[0] - 1)).astype(int),
                 0, mask_r.shape[0] - 1)
    washed = (((mask_r[mv, mu] >= 100) & (grey >= 110))
              | ((grey >= 150) & (shore >= -20.0) & (shore <= 0.0))) & ~in_arena
    washed |= leak_sea(grey <= 62, shore)
    old_land = Image.composite(
        picture,
        meadow_tile.crop((offset[0], offset[1],
                          offset[0] + picture.size[0], offset[1] + picture.size[1])),
        Image.fromarray(np.where(washed, 0, 255).astype(np.uint8)))
    # Faded out over the last twenty metres to the old waterline rather than cut
    # at it: the beach is gone, so the island's edge has to sink into the new
    # grass, and a hard line there would leave the outline of a coast that no
    # longer exists.
    ramp = np.clip(-shore / FADE, 0.0, 1.0)
    edge = Image.fromarray((ramp * 255.0).astype(np.uint8))
    grown.paste(old_land, offset, edge.filter(ImageFilter.GaussianBlur(2.0)))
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
