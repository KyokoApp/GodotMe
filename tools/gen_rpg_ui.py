#!/usr/bin/env python3
"""Generate calm, mature, high-craft RPG UI icons and loading backdrop.

Crafted for Re - Traveller: restrained slate-pine, warm aged ivory, muted
antique brass, and quiet coastal sage. Supersampled 2x with balanced geometry,
clean interior breathing room inside the filigree ring, and zero slop.

Run:
  /tmp/venv/bin/python tools/gen_rpg_ui.py
"""
from __future__ import annotations

import math
import os
import shutil
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME_UI_DIR = os.path.join(ROOT, "game", "game", "ui")
GAME_ICON_DIR = os.path.join(GAME_UI_DIR, "icons")
LAUNCHER_TEX_DIR = os.path.join(ROOT, "launcher", "ui", "textures")
LAUNCHER_FONT_DIR = os.path.join(ROOT, "launcher", "ui", "fonts")

# Calm, restrained classic RPG palette
SLATE_DEEP = (20, 27, 25, 255)
SLATE_MID = (34, 45, 42, 255)
SLATE_LIGHT = (54, 68, 64, 255)
BRASS_DIM = (122, 107, 83, 255)
BRASS_MID = (166, 148, 116, 255)
BRASS_LIT = (208, 192, 156, 255)
IVORY_DIM = (180, 170, 150, 255)
IVORY = (232, 223, 205, 255)
IVORY_HI = (247, 241, 228, 255)
SAGE_MID = (110, 134, 120, 255)
SAGE_LIT = (150, 176, 160, 255)
CEDAR_MID = (144, 116, 92, 255)
CEDAR_LIT = (184, 156, 128, 255)
WATER_MID = (102, 130, 135, 255)
WATER_LIT = (148, 178, 180, 255)
RUST_CALM = (176, 118, 94, 255)


def rgba_lerp(c1, c2, t):
    t = max(0.0, min(1.0, t))
    return tuple(int(round(a + (b - a) * t)) for a, b in zip(c1, c2))


def polygon_grad(im, pts, col_top, col_bot):
    S = im.size[0]
    mask = Image.new("L", (S, S), 0)
    md = ImageDraw.Draw(mask)
    md.polygon(pts, fill=255)
    ys = [p[1] for p in pts]
    y0, y1 = int(min(ys)), int(max(ys))
    grad = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gp = grad.load()
    mp = mask.load()
    for y in range(max(0, y0), min(S, y1 + 1)):
        t = (y - y0) / max(1.0, float(y1 - y0))
        c = rgba_lerp(col_top, col_bot, t)
        for x in range(S):
            if mp[x, y]:
                gp[x, y] = c
    im.alpha_composite(grad)


def draw_star4(d, cx, cy, r_out, r_in, col, angle_deg=0.0):
    pts = []
    for i in range(8):
        a = math.radians(angle_deg + i * 45.0)
        r = r_out if i % 2 == 0 else r_in
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    d.polygon(pts, fill=col)
    return pts


def make_medallion_canvas(size=128, bg_alpha=244, accent=BRASS_MID):
    """Mature, restrained RPG emblem medallion base at 2x supersampling."""
    S = size * 2
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx = cy = S // 2

    # Subtle grounded shadow
    for k, a in ((3, 24), (2, 48), (1, 86)):
        r = int(S * 0.452) + k * 2
        d.ellipse((cx - r, cy - r + 2, cx + r, cy + r + 2), fill=(9, 13, 12, a))

    R = int(S * 0.442)
    d.ellipse((cx - R, cy - R, cx + R, cy + R), fill=SLATE_DEEP)

    # Antique bronze bevel rim
    R2 = int(S * 0.429)
    d.ellipse((cx - R2, cy - R2, cx + R2, cy + R2), fill=BRASS_DIM)
    d.arc((cx - R2, cy - R2, cx + R2, cy + R2), start=195, end=345, fill=BRASS_LIT, width=5)
    d.arc((cx - R2, cy - R2, cx + R2, cy + R2), start=15, end=165, fill=BRASS_DIM, width=5)

    # Recessed dark channel
    R3 = int(S * 0.398)
    d.ellipse((cx - R3, cy - R3, cx + R3, cy + R3), fill=(14, 19, 18, 255))

    # Matte slate-pine recessed interior
    R4 = int(S * 0.384)
    face = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    fp = face.load()
    for y in range(cy - R4, cy + R4 + 1):
        if 0 <= y < S:
            t = (y - (cy - R4)) / max(1, 2 * R4)
            col = rgba_lerp((40, 51, 48, bg_alpha), (21, 28, 26, bg_alpha), t)
            for x in range(cx - R4, cx + R4 + 1):
                if 0 <= x < S and (x - cx) ** 2 + (y - cy) ** 2 <= R4 * R4:
                    fp[x, y] = col
    im.alpha_composite(face)

    # Fine hairline inner filigree ring & 4 cardinal notches
    d = ImageDraw.Draw(im)
    R5 = int(S * 0.354)
    d.ellipse((cx - R5, cy - R5, cx + R5, cy + R5), outline=(*accent[:3], 118), width=2)
    for ang_deg in (0, 90, 180, 270):
        rad = math.radians(ang_deg)
        r_in = int(S * 0.362)
        r_out = int(S * 0.412)
        d.line((cx + math.cos(rad) * r_in, cy + math.sin(rad) * r_in,
                cx + math.cos(rad) * r_out, cy + math.sin(rad) * r_out), fill=BRASS_LIT, width=3)

    return im


def finish_icon(im_2x, out_path, size=128):
    im = im_2x.resize((size, size), Image.Resampling.LANCZOS)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    im.save(out_path)
    print(f"  wrote {os.path.relpath(out_path, ROOT)} ({size}x{size})")


def icon_island():
    """Mature RPG Compass Rose & Quiet Coastal Ridge."""
    im = make_medallion_canvas(128, accent=BRASS_MID)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    # Distant calm coastal mountains inside the lower half
    polygon_grad(im,
                 [(cx - 92, cy + 52), (cx - 36, cy + 6), (cx + 2, cy + 34),
                  (cx + 38, cy + 12), (cx + 88, cy + 52)],
                 rgba_lerp(IVORY_DIM, SAGE_LIT, 0.35),
                 rgba_lerp(SLATE_MID, SAGE_MID, 0.45))

    # Quiet calm sea lines beneath ridge (cleanly inside filigree circle)
    for dy, alpha, hw in ((60, 210, 80), (74, 140, 62)):
        pts = []
        for i in range(45):
            t = -1.0 + 2.0 * i / 44.0
            x = cx + t * hw
            y = cy + dy + math.sin(t * math.pi * 1.85) * 3.8
            pts.append((x, y))
        ImageDraw.Draw(im).line(pts, fill=(*WATER_LIT[:3], alpha), width=4)

    # Sculpted classic 8-point compass rose (even breathing room inside filigree!)
    d = ImageDraw.Draw(im)
    ccy = cy - 14
    # Diagonal short needles (restrained, well inside circle)
    for dx, dy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        p0 = (cx + dx * 13, ccy + dy * 13)
        p1 = (cx + dx * 38 - dy * 5, ccy + dy * 38 + dx * 5)
        p2 = (cx + dx * 46, ccy + dy * 46)
        p3 = (cx + dx * 38 + dy * 5, ccy + dy * 38 - dx * 5)
        d.polygon([p0, p1, p2, p3], fill=BRASS_MID if (dx * dy > 0) else BRASS_LIT)

    # Main 4-point faceted compass needles (classic RPG antique look)
    # North
    polygon_grad(im, [(cx, ccy - 78), (cx, ccy - 8), (cx - 15, ccy - 19)], IVORY_HI, IVORY)
    polygon_grad(im, [(cx, ccy - 78), (cx + 15, ccy - 19), (cx, ccy - 8)], IVORY_DIM, BRASS_MID)
    # South
    polygon_grad(im, [(cx, ccy + 56), (cx, ccy + 6), (cx - 13, ccy + 16)], BRASS_LIT, BRASS_DIM)
    polygon_grad(im, [(cx, ccy + 56), (cx + 13, ccy + 16), (cx, ccy + 6)], BRASS_DIM, SLATE_LIGHT)
    # West
    polygon_grad(im, [(cx - 68, ccy), (cx - 8, ccy), (cx - 18, ccy - 13)], IVORY_HI, IVORY_DIM)
    polygon_grad(im, [(cx - 68, ccy), (cx - 18, ccy + 13), (cx - 8, ccy)], IVORY_DIM, BRASS_MID)
    # East
    polygon_grad(im, [(cx + 68, ccy), (cx + 18, ccy - 13), (cx + 8, ccy)], IVORY_HI, IVORY)
    polygon_grad(im, [(cx + 68, ccy), (cx + 8, ccy), (cx + 18, ccy + 13)], IVORY_DIM, BRASS_DIM)

    # Center antique brass boss
    d = ImageDraw.Draw(im)
    d.ellipse((cx - 13, ccy - 13, cx + 13, ccy + 13), fill=BRASS_LIT, outline=SLATE_DEEP, width=3)
    d.ellipse((cx - 5, ccy - 5, cx + 5, ccy + 5), fill=SLATE_DEEP)
    return im


def icon_house():
    """Mature RPG Cottage & Warm Hearth emblem."""
    im = make_medallion_canvas(128, accent=CEDAR_MID)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    # Clean ground ledge
    d.line((cx - 84, cy + 70, cx + 84, cy + 70), fill=BRASS_MID, width=4)

    # Chimney on right behind roof
    polygon_grad(im, [(cx + 28, cy - 68), (cx + 54, cy - 68), (cx + 54, cy - 16), (cx + 28, cy - 16)], CEDAR_LIT, CEDAR_MID)
    d.rectangle((cx + 24, cy - 74, cx + 58, cy - 62), fill=IVORY_DIM, outline=SLATE_DEEP, width=2)

    # Main plastered cottage body
    polygon_grad(im, [(cx - 62, cy - 26), (cx + 62, cy - 26), (cx + 62, cy + 66), (cx - 62, cy + 66)], IVORY, IVORY_DIM)
    # Horizontal oak timber beam & base plinth
    d.line((cx - 62, cy - 16, cx + 62, cy - 16), fill=CEDAR_MID, width=5)
    d.rectangle((cx - 62, cy + 56, cx + 62, cy + 66), fill=CEDAR_MID)

    # Warm arched doorway with gentle interior lantern glow
    d.rounded_rectangle((cx - 22, cy + 12, cx + 22, cy + 66), radius=22, fill=SLATE_DEEP, outline=BRASS_MID, width=3)
    d.rounded_rectangle((cx - 14, cy + 22, cx + 14, cy + 64), radius=14, fill=(52, 43, 36, 255))
    d.rounded_rectangle((cx - 8, cy + 34, cx + 8, cy + 60), radius=6, fill=(208, 170, 118, 195))
    d.ellipse((cx - 13, cy + 38, cx - 6, cy + 46), fill=BRASS_LIT)

    # Twin warm paned cottage windows
    for wx in (cx - 48, cx + 26):
        d.rounded_rectangle((wx, cy - 2, wx + 22, cy + 28), radius=4, fill=(66, 76, 72, 255), outline=CEDAR_MID, width=3)
        d.rectangle((wx + 3, cy + 2, wx + 19, cy + 24), fill=(224, 206, 168, 155))
        d.line((wx + 11, cy + 1, wx + 11, cy + 25), fill=CEDAR_MID, width=2)
        d.line((wx + 2, cy + 13, wx + 20, cy + 13), fill=CEDAR_MID, width=2)

    # Solid, substantial pitched gable roof (no hollow arm look!)
    roof_poly = [(cx - 82, cy - 20), (cx, cy - 88), (cx + 82, cy - 20)]
    polygon_grad(im, roof_poly, CEDAR_LIT, CEDAR_MID)
    # Dark oak eave fascia beam along bottom edge of roof
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((cx - 84, cy - 26, cx + 84, cy - 12), radius=4, fill=(96, 74, 58, 255), outline=SLATE_DEEP, width=2)
    # Crisp warm ridge trim along roof slopes
    d.line((cx - 78, cy - 26, cx, cy - 88, cx + 78, cy - 26), fill=IVORY_HI, width=5)
    # Small brass diamond attic vent in gable
    draw_star4(d, cx, cy - 42, 12, 5, IVORY_HI)
    return im


def icon_railway():
    """Mature RPG Coastal Railway & Spoked Locomotive Wheel emblem."""
    im = make_medallion_canvas(128, accent=BRASS_MID)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    # Converging coastal railway sleepers & steel rails (cleanly inside filigree)
    top_y, bot_y = cy + 8, cy + 74
    for i in range(5):
        t = i / 4.0
        y = top_y + (bot_y - top_y) * (t ** 1.25)
        half_w = 24 + 52 * t
        thick = 5 + int(4 * t)
        col = rgba_lerp(CEDAR_LIT, IVORY_DIM, 0.25 + 0.45 * t)
        d.line((cx - half_w, y, cx + half_w, y), fill=col, width=thick)
        d.line((cx - half_w, y + 3, cx + half_w, y + 3), fill=(10, 14, 13, 195), width=2)

    d.line((cx - 22, top_y - 6, cx - 76, bot_y + 4), fill=SLATE_DEEP, width=12)
    d.line((cx + 22, top_y - 6, cx + 76, bot_y + 4), fill=SLATE_DEEP, width=12)
    d.line((cx - 22, top_y - 6, cx - 76, bot_y + 4), fill=IVORY_HI, width=7)
    d.line((cx + 22, top_y - 6, cx + 76, bot_y + 4), fill=IVORY_HI, width=7)
    d.line((cx - 18, top_y - 6, cx - 70, bot_y + 3), fill=BRASS_LIT, width=2)
    d.line((cx + 18, top_y - 6, cx + 70, bot_y + 3), fill=BRASS_LIT, width=2)

    # Classic spoked locomotive driving wheel
    wy = cy - 36
    wr = 54
    d.ellipse((cx - wr - 4, wy - wr - 4, cx + wr + 4, wy + wr + 4), fill=SLATE_DEEP)
    for k in range(8):
        a = math.radians(k * 45.0)
        d.line((cx + math.cos(a) * 13, wy + math.sin(a) * 13,
                cx + math.cos(a) * (wr - 6), wy + math.sin(a) * (wr - 6)), fill=IVORY, width=6)
    d.ellipse((cx - wr, wy - wr, cx + wr, wy + wr), outline=IVORY_HI, width=9)
    d.ellipse((cx - wr + 11, wy - wr + 11, cx + wr - 11, wy + wr - 11), outline=BRASS_LIT, width=4)
    d.ellipse((cx - 16, wy - 16, cx + 16, wy + 16), fill=BRASS_LIT, outline=SLATE_DEEP, width=3)
    d.ellipse((cx - 6, wy - 6, cx + 6, wy + 6), fill=SLATE_DEEP)
    return im


def icon_character():
    """Mature RPG Traveler's Heraldic Crest emblem (dignified, crafted, unmistakable)."""
    im = make_medallion_canvas(128, accent=BRASS_LIT)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    # Classic escutcheon shield with curved base
    shield = [
        (cx, cy - 88),
        (cx + 64, cy - 56),
        (cx + 58, cy + 24),
        (cx, cy + 84),
        (cx - 58, cy + 24),
        (cx - 64, cy - 56),
    ]
    polygon_grad(im, shield, (54, 71, 66, 255), (26, 35, 33, 255))
    d.polygon(shield, outline=BRASS_LIT, width=5)
    inner = [
        (cx, cy - 72),
        (cx + 50, cy - 46),
        (cx + 44, cy + 18),
        (cx, cy + 66),
        (cx - 44, cy + 18),
        (cx - 50, cy - 46),
    ]
    d.polygon(inner, outline=(*IVORY_DIM[:3], 130), width=2)

    # Sculpted noble wayfinder star & heraldic wings inside the shield
    # Stylized serene mountain & rising dawn star + balanced wing blades
    polygon_grad(im, [(cx - 44, cy + 22), (cx - 14, cy - 14), (cx + 4, cy + 6), (cx + 22, cy - 10), (cx + 44, cy + 22)],
                 SAGE_LIT, SAGE_MID)
    d.line((cx - 44, cy + 28, cx + 44, cy + 28), fill=BRASS_LIT, width=4)
    # Rising sun / traveler star crest above peaks
    d.ellipse((cx - 22, cy - 54, cx + 22, cy - 10), fill=(218, 198, 158, 95))
    draw_star4(d, cx, cy - 32, 22, 8, IVORY_HI)
    # Graceful flanking heraldic wing curves
    for s in (-1, 1):
        for k in range(3):
            y0 = cy - 24 + k * 14
            d.arc((cx + (12 if s > 0 else -54), y0 - 4, cx + (54 if s > 0 else -12), y0 + 22),
                  start=(285 if s > 0 else 180), end=(355 if s > 0 else 255),
                  fill=IVORY_DIM if k > 0 else IVORY_HI, width=4)
    return im


def icon_waypoint():
    """Mature RPG Teleport Waystone emblem."""
    im = make_medallion_canvas(128, accent=SAGE_LIT)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    # Carved stone stepped pedestal
    polygon_grad(im, [(cx - 62, cy + 56), (cx + 62, cy + 56), (cx + 52, cy + 74), (cx - 52, cy + 74)], IVORY_DIM, BRASS_DIM)
    d.line((cx - 62, cy + 56, cx + 62, cy + 56), fill=BRASS_LIT, width=3)
    d.line((cx - 74, cy + 76, cx + 74, cy + 76), fill=BRASS_MID, width=3)
    # Soft luminous ring on pedestal top
    d.ellipse((cx - 44, cy + 44, cx + 44, cy + 62), fill=(*SAGE_MID[:3], 175), outline=IVORY_HI, width=3)

    # Faceted floating waystone obelisk
    top = (cx, cy - 94)
    right = (cx + 44, cy - 14)
    bot = (cx, cy + 30)
    left = (cx - 44, cy - 14)
    mid = (cx, cy - 14)
    polygon_grad(im, [top, mid, bot, left], IVORY_HI, SAGE_LIT)
    polygon_grad(im, [top, right, bot, mid], rgba_lerp(SAGE_LIT, IVORY, 0.45), rgba_lerp(SLATE_LIGHT, SAGE_MID, 0.65))
    d = ImageDraw.Draw(im)
    d.line((top, right, bot, left, top), fill=BRASS_LIT, width=4)
    d.line((top, bot), fill=IVORY_HI, width=3)
    d.line((left, right), fill=IVORY_HI, width=3)

    # Calm flanking brass sparks
    for mx, my in ((cx - 62, cy - 34), (cx + 62, cy - 34)):
        draw_star4(d, mx, my, 9, 3, BRASS_LIT)
    return im


def icon_station():
    """Mature RPG Coastal Station Pavilion & Lantern emblem."""
    im = make_medallion_canvas(128, accent=BRASS_MID)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    # Platform deck & sleeper rail below (cleanly inside filigree)
    d.line((cx - 78, cy + 68, cx + 78, cy + 68), fill=BRASS_MID, width=5)
    d.line((cx - 68, cy + 78, cx + 68, cy + 78), fill=IVORY_DIM, width=3)

    # Slender timber pavilion pillars
    for px in (cx - 50, cx + 50):
        polygon_grad(im, [(px - 7, cy - 24), (px + 7, cy - 24), (px + 7, cy + 66), (px - 7, cy + 66)], IVORY_DIM, CEDAR_MID)

    # Solid curved pavilion roof canopy (breathing inside filigree)
    roof = [
        (cx - 76, cy - 24),
        (cx - 40, cy - 38),
        (cx, cy - 76),
        (cx + 40, cy - 38),
        (cx + 76, cy - 24),
        (cx + 58, cy - 16),
        (cx - 58, cy - 16),
    ]
    polygon_grad(im, roof, IVORY_HI, CEDAR_LIT)
    d.polygon(roof, outline=BRASS_LIT, width=4)
    d.line((cx - 78, cy - 23, cx + 78, cy - 23), fill=SLATE_DEEP, width=4)

    # Hanging warm brass station lantern
    d.line((cx, cy - 18, cx, cy + 6), fill=BRASS_LIT, width=4)
    d.rounded_rectangle((cx - 17, cy + 6, cx + 17, cy + 48), radius=12, fill=BRASS_LIT, outline=SLATE_DEEP, width=3)
    d.rounded_rectangle((cx - 9, cy + 14, cx + 9, cy + 40), radius=8, fill=IVORY_HI)
    d.line((cx - 21, cy + 6, cx + 21, cy + 6), fill=IVORY_HI, width=4)
    d.line((cx - 21, cy + 48, cx + 21, cy + 48), fill=BRASS_MID, width=4)
    return im


def icon_arena():
    """Mature RPG Crossed Blades emblem (classical restrained heraldry)."""
    im = make_medallion_canvas(128, accent=BRASS_MID)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    sh = [(cx, cy - 78), (cx + 64, cy - 46), (cx + 56, cy + 34), (cx, cy + 80), (cx - 56, cy + 34), (cx - 64, cy - 46)]
    d.polygon(sh, fill=(27, 36, 33, 210), outline=(*BRASS_DIM[:3], 175), width=3)

    def draw_sword(angle_deg, bright=True):
        sw = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        sd = ImageDraw.Draw(sw)
        tip_col = IVORY_HI if bright else IVORY
        body_col = IVORY if bright else IVORY_DIM
        polygon_grad(sw, [(cx, cy - 82), (cx + 11, cy - 58), (cx + 9, cy + 18), (cx - 9, cy + 18), (cx - 11, cy - 58)], tip_col, body_col)
        sd.line((cx, cy - 68, cx, cy + 14), fill=BRASS_LIT, width=2)
        sd.rounded_rectangle((cx - 27, cy + 16, cx + 27, cy + 27), radius=4, fill=BRASS_LIT, outline=SLATE_DEEP, width=2)
        sd.rectangle((cx - 5, cy + 27, cx + 5, cy + 58), fill=CEDAR_MID, outline=SLATE_DEEP, width=2)
        sd.ellipse((cx - 9, cy + 55, cx + 9, cy + 73), fill=BRASS_LIT, outline=SLATE_DEEP, width=2)
        im.alpha_composite(sw.rotate(angle_deg, resample=Image.Resampling.BICUBIC, center=(cx, cy)))

    draw_sword(-38, bright=False)
    draw_sword(38, bright=True)
    return im


def icon_lake():
    """Mature RPG Calm Water Wave emblem."""
    im = make_medallion_canvas(128, accent=WATER_LIT)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    d = ImageDraw.Draw(im)
    d.arc((cx - 54, cy - 76, cx + 54, cy + 28), start=195, end=345, fill=(*BRASS_LIT[:3], 210), width=5)
    for idx, (dy, amp, alpha) in enumerate(((-22, 11, 242), (14, 13, 218), (48, 11, 175))):
        pts = []
        for i in range(61):
            t = -1.0 + 2.0 * i / 60.0
            x = cx + t * (80 - idx * 8)
            y = cy + dy + math.sin(t * math.pi * 1.85 + idx * 0.25) * amp
            pts.append((x, y))
        col = rgba_lerp(IVORY_HI if idx == 0 else WATER_LIT, WATER_MID, idx * 0.32)
        d.line(pts, fill=(*col[:3], alpha), width=8 - idx)

    draw_star4(d, cx, cy - 50, 13, 5, BRASS_LIT)
    return im


def icon_bed():
    """Mature RPG Rest / Slumber Crescent & Cozy Bed emblem."""
    im = make_medallion_canvas(128, accent=BRASS_MID)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    # Warm carved oak headboard & footboard
    d.rounded_rectangle((cx - 78, cy + 8, cx - 56, cy + 68), radius=10, fill=CEDAR_LIT, outline=SLATE_DEEP, width=2)
    d.rounded_rectangle((cx + 56, cy + 34, cx + 76, cy + 68), radius=8, fill=CEDAR_MID, outline=SLATE_DEEP, width=2)
    # Wooden bed frame rail & legs
    d.rounded_rectangle((cx - 76, cy + 54, cx + 74, cy + 68), radius=4, fill=CEDAR_MID, outline=SLATE_DEEP, width=2)
    d.line((cx - 84, cy + 72, cx + 84, cy + 72), fill=BRASS_MID, width=4)

    # Plush rounded cream mattress
    d.rounded_rectangle((cx - 64, cy + 26, cx + 66, cy + 58), radius=12, fill=IVORY, outline=BRASS_DIM, width=2)
    # Soft folded sage quilt draped neatly over the bed
    d.rounded_rectangle((cx - 16, cy + 24, cx + 68, cy + 60), radius=10, fill=SAGE_MID, outline=SLATE_DEEP, width=2)
    d.rounded_rectangle((cx - 16, cy + 24, cx + 68, cy + 38), radius=7, fill=SAGE_LIT)
    # Soft plump pillow
    d.rounded_rectangle((cx - 56, cy + 10, cx - 16, cy + 36), radius=12, fill=IVORY_HI, outline=BRASS_DIM, width=2)

    # Serene crescent moon above the bed
    moon = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    md = ImageDraw.Draw(moon)
    md.ellipse((cx - 46, cy - 88, cx + 36, cy - 6), fill=IVORY_HI)
    md.ellipse((cx - 16, cy - 94, cx + 50, cy - 18), fill=(0, 0, 0, 0))
    im.alpha_composite(moon)
    d = ImageDraw.Draw(im)
    draw_star4(d, cx + 44, cy - 62, 10, 4, BRASS_LIT)
    draw_star4(d, cx + 66, cy - 32, 6, 3, IVORY_DIM)
    return im


def icon_map():
    """Mature RPG World Map emblem."""
    im = make_medallion_canvas(128, accent=BRASS_MID)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    p1 = [(cx - 78, cy - 48), (cx - 26, cy - 64), (cx - 26, cy + 58), (cx - 78, cy + 68)]
    p2 = [(cx - 26, cy - 64), (cx + 26, cy - 48), (cx + 26, cy + 68), (cx - 26, cy + 58)]
    p3 = [(cx + 26, cy - 48), (cx + 78, cy - 64), (cx + 78, cy + 58), (cx + 26, cy + 68)]
    polygon_grad(im, p1, IVORY_HI, IVORY_DIM)
    polygon_grad(im, p2, IVORY_DIM, rgba_lerp(IVORY_DIM, CEDAR_MID, 0.42))
    polygon_grad(im, p3, IVORY_HI, IVORY)
    d = ImageDraw.Draw(im)
    for p in (p1, p2, p3):
        d.polygon(p, outline=BRASS_LIT, width=3)
    # Subtle fold crease shadows
    d.line((cx - 26, cy - 62, cx - 26, cy + 56), fill=(80, 68, 54, 150), width=3)
    d.line((cx + 26, cy - 46, cx + 26, cy + 66), fill=(80, 68, 54, 130), width=3)
    # Calm trail & brass-sage destination diamond
    d.line([(cx - 52, cy + 30), (cx - 22, cy + 10), (cx + 8, cy + 18), (cx + 44, cy - 14)], fill=SLATE_MID, width=4)
    draw_star4(d, cx + 44, cy - 16, 16, 6, SAGE_MID)
    return im


def icon_play():
    """Mature RPG Forward Play Emblem."""
    im = make_medallion_canvas(128, accent=BRASS_LIT)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    tri = [(cx - 34, cy - 52), (cx + 50, cy), (cx - 34, cy + 52)]
    d.polygon([(cx - 30, cy - 47), (cx + 53, cy + 4), (cx - 30, cy + 55)], fill=(10, 14, 13, 175))
    polygon_grad(im, tri, IVORY_HI, IVORY_DIM)
    d.polygon(tri, outline=BRASS_LIT, width=4)
    return im


def icon_retry():
    """Mature RPG Refresh / Retry Emblem."""
    im = make_medallion_canvas(128, accent=BRASS_MID)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    R = 64
    d.arc((cx - R, cy - R, cx + R, cy + R), start=35, end=315, fill=SLATE_DEEP, width=15)
    d.arc((cx - R, cy - R, cx + R, cy + R), start=35, end=315, fill=IVORY_HI, width=10)
    d.arc((cx - R + 13, cy - R + 13, cx + R - 13, cy + R - 13), start=35, end=315, fill=BRASS_MID, width=4)
    ang = math.radians(35)
    tip_x, tip_y = cx + math.cos(ang) * R, cy + math.sin(ang) * R
    head = [(tip_x + 22, tip_y + 4), (tip_x - 14, tip_y - 20), (tip_x - 18, tip_y + 22)]
    d.polygon(head, fill=IVORY_HI, outline=BRASS_LIT, width=3)
    draw_star4(d, cx, cy, 15, 5, BRASS_LIT)
    return im


def icon_pause():
    """Mature RPG Pause Emblem."""
    im = make_medallion_canvas(128, accent=BRASS_MID)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    for bx in (cx - 40, cx + 10):
        polygon_grad(im, [(bx, cy - 50), (bx + 30, cy - 50), (bx + 30, cy + 50), (bx, cy + 50)], IVORY_HI, IVORY_DIM)
        d.rounded_rectangle((bx, cy - 50, bx + 30, cy + 50), radius=6, outline=BRASS_LIT, width=3)
        d.line((bx + 5, cy - 42, bx + 25, cy - 42), fill=IVORY_HI, width=2)
    return im


def icon_check():
    """Mature RPG Verified / Ready Seal."""
    im = make_medallion_canvas(128, accent=SAGE_LIT)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    pts = [(cx - 54, cy + 2), (cx - 18, cy + 40), (cx + 58, cy - 40)]
    d.line(pts, fill=SLATE_DEEP, width=20)
    d.line(pts, fill=IVORY_HI, width=12)
    d.line(pts, fill=SAGE_LIT, width=5)
    draw_star4(d, cx + 56, cy - 42, 11, 4, BRASS_LIT)
    return im


def icon_warn():
    """Mature RPG Calm Caution Crest."""
    im = make_medallion_canvas(128, accent=RUST_CALM)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    tri = [(cx, cy - 70), (cx + 68, cy + 56), (cx - 68, cy + 56)]
    polygon_grad(im, tri, IVORY_HI, IVORY_DIM)
    d.polygon(tri, outline=RUST_CALM, width=5)
    d.rounded_rectangle((cx - 7, cy - 30, cx + 7, cy + 14), radius=4, fill=SLATE_DEEP)
    d.ellipse((cx - 8, cy + 26, cx + 8, cy + 42), fill=SLATE_DEEP)
    return im


def icon_download():
    """Mature RPG Download / Prepare Emblem."""
    im = make_medallion_canvas(128, accent=BRASS_MID)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    d.line((cx, cy - 64, cx, cy + 22), fill=IVORY_HI, width=12)
    d.line([(cx - 40, cy - 6), (cx, cy + 34), (cx + 40, cy - 6)], fill=IVORY_HI, width=12)
    d.line((cx - 60, cy + 52, cx + 60, cy + 52), fill=BRASS_LIT, width=8)
    d.line((cx - 50, cy + 66, cx + 50, cy + 66), fill=BRASS_MID, width=5)
    return im


def icon_offline():
    """Mature RPG Calm Offline Rest Emblem."""
    im = make_medallion_canvas(128, accent=BRASS_DIM)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    d.rounded_rectangle((cx - 44, cy - 6, cx + 44, cy + 34), radius=18, fill=IVORY_DIM)
    d.ellipse((cx - 34, cy - 36, cx + 10, cy + 6), fill=IVORY)
    d.ellipse((cx - 4, cy - 28, cx + 38, cy + 12), fill=IVORY_HI)
    d.line((cx - 54, cy + 60, cx + 54, cy + 60), fill=BRASS_MID, width=5)
    d.line((cx - 42, cy - 48, cx + 42, cy + 42), fill=RUST_CALM, width=8)
    return im


def icon_scroll():
    """Mature RPG Travel Journal Emblem."""
    im = make_medallion_canvas(128, accent=BRASS_MID)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    polygon_grad(im, [(cx - 52, cy - 60), (cx + 52, cy - 60), (cx + 52, cy + 58), (cx - 52, cy + 58)], IVORY_HI, IVORY_DIM)
    d.rounded_rectangle((cx - 52, cy - 60, cx + 52, cy + 58), radius=8, outline=BRASS_LIT, width=4)
    d.rounded_rectangle((cx - 64, cy - 70, cx + 64, cy - 50), radius=6, fill=BRASS_LIT, outline=SLATE_DEEP, width=2)
    d.rounded_rectangle((cx - 64, cy + 48, cx + 64, cy + 68), radius=6, fill=BRASS_LIT, outline=SLATE_DEEP, width=2)
    for y, w in ((cy - 24, 62), (cy, 70), (cy + 24, 46)):
        d.line((cx - 32, y, cx - 32 + w, y), fill=SLATE_MID, width=6)
    return im


def icon_close():
    """Mature RPG Close Emblem."""
    im = make_medallion_canvas(128, accent=BRASS_DIM)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2
    r = 40
    d.line((cx - r, cy - r, cx + r, cy + r), fill=SLATE_DEEP, width=18)
    d.line((cx + r, cy - r, cx - r, cy + r), fill=SLATE_DEEP, width=18)
    d.line((cx - r, cy - r, cx + r, cy + r), fill=IVORY_HI, width=10)
    d.line((cx + r, cy - r, cx - r, cy + r), fill=IVORY_HI, width=10)
    return im


def icon_sit():
    """Mature RPG Carved Wooden Bench Seat Emblem (for train Duduk / Berdiri)."""
    im = make_medallion_canvas(128, accent=SAGE_LIT)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    # Ground line
    d.line((cx - 74, cy + 66, cx + 74, cy + 66), fill=BRASS_MID, width=4)
    # Carved wooden bench backrest (3 horizontal slats)
    for i, y in enumerate((cy - 44, cy - 16, cy + 12)):
        col = rgba_lerp(CEDAR_LIT, IVORY_DIM, 0.25 * i)
        polygon_grad(im, [(cx - 66, y), (cx + 66, y), (cx + 66, y + 18), (cx - 66, y + 18)], col, CEDAR_MID)
        d.rounded_rectangle((cx - 66, y, cx + 66, y + 18), radius=4, outline=SLATE_DEEP, width=2)
    # Bench seat plank (warm sage cushion accent on top for calm rest!)
    d.rounded_rectangle((cx - 74, cy + 28, cx + 74, cy + 44), radius=6, fill=SAGE_LIT, outline=SLATE_DEEP, width=2)
    # Left & right wooden bench legs & posts
    for lx in (cx - 54, cx + 54):
        d.rectangle((lx - 8, cy - 48, lx + 8, cy + 66), fill=CEDAR_MID, outline=SLATE_DEEP, width=2)
        d.line((lx - 4, cy - 42, lx - 4, cy + 62), fill=IVORY_DIM, width=2)
    return im


def icon_walk():
    """Mature RPG Forward Journey / Stride Emblem."""
    im = make_medallion_canvas(128, accent=BRASS_LIT)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2
    d.line((cx - 54, cy, cx + 42, cy), fill=SLATE_DEEP, width=16)
    d.line((cx - 54, cy, cx + 42, cy), fill=IVORY_HI, width=10)
    arrow = [(cx + 10, cy - 34), (cx + 50, cy), (cx + 10, cy + 34)]
    d.line(arrow, fill=SLATE_DEEP, width=16)
    d.line(arrow, fill=IVORY_HI, width=10)
    d.line((cx - 54, cy + 32, cx + 24, cy + 32), fill=BRASS_MID, width=5)
    d.line((cx - 42, cy - 32, cx + 24, cy - 32), fill=BRASS_DIM, width=4)
    return im


def icon_door():
    """Mature RPG Arched Timber Doorway Emblem (Enter / Exit House)."""
    im = make_medallion_canvas(128, accent=CEDAR_LIT)
    d = ImageDraw.Draw(im)
    S = im.size[0]
    cx, cy = S // 2, S // 2

    # Clean stone threshold step
    d.line((cx - 62, cy + 66, cx + 62, cy + 66), fill=BRASS_MID, width=5)
    # Soft warm light spill at the threshold
    d.polygon([(cx - 32, cy + 62), (cx + 32, cy + 62), (cx + 44, cy + 66), (cx - 44, cy + 66)], fill=(224, 198, 152, 175))

    # Symmetrical stone-and-oak arched frame
    d.rounded_rectangle((cx - 50, cy - 70, cx + 50, cy + 62), radius=46, fill=SLATE_DEEP, outline=IVORY_HI, width=6)
    # Warm recessed wood door inside the arch
    d.rounded_rectangle((cx - 38, cy - 58, cx + 38, cy + 62), radius=36, fill=CEDAR_MID, outline=BRASS_LIT, width=3)
    # Warm upper arched glass/transom window
    d.rounded_rectangle((cx - 24, cy - 42, cx + 24, cy + 6), radius=22, fill=(218, 194, 152, 185), outline=SLATE_DEEP, width=3)
    d.line((cx, cy - 40, cx, cy + 4), fill=CEDAR_MID, width=3)
    d.line((cx - 22, cy - 18, cx + 22, cy - 18), fill=CEDAR_MID, width=3)
    # Carved lower wood panels & antique brass doorknob
    d.rounded_rectangle((cx - 28, cy + 16, cx + 28, cy + 54), radius=6, fill=(124, 98, 78, 255), outline=SLATE_DEEP, width=2)
    d.ellipse((cx + 14, cy + 24, cx + 26, cy + 36), fill=BRASS_LIT, outline=SLATE_DEEP, width=2)
    return im


def generate_loading_backdrop(out_path, w=1280, h=720):
    """Calm, serene, matte RPG loading backdrop — quiet misty coastal horizon."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = xx / float(w)
    ny = yy / float(h)

    top_col = np.array([17.0, 24.0, 23.0])
    mid_col = np.array([29.0, 39.0, 37.0])
    hor_col = np.array([46.0, 57.0, 53.0])
    sea_col = np.array([19.0, 27.0, 26.0])

    horizon = 0.68
    sky_t = np.clip(ny / horizon, 0.0, 1.0)
    sky_mix = np.where(sky_t[..., None] < 0.58,
                       top_col + (mid_col - top_col) * (sky_t[..., None] / 0.58),
                       mid_col + (hor_col - mid_col) * ((sky_t[..., None] - 0.58) / 0.42))
    sea_t = np.clip((ny - horizon) / (1.0 - horizon), 0.0, 1.0)
    sea_mix = hor_col + (sea_col - hor_col) * (sea_t[..., None] ** 0.75)
    img = np.where(ny[..., None] < horizon, sky_mix, sea_mix)

    # Quiet diffused dusk glow centered above the horizon
    glow = np.exp(-(((nx - 0.50) * 1.95) ** 2 + ((ny - 0.55) * 4.0) ** 2)) * 15.0
    img += glow[..., None] * np.array([1.0, 0.94, 0.81])

    # Organic asymmetric coastal island silhouettes (left low wooded island + far right calm peak)
    h_px = int(h * horizon)
    xs = np.linspace(0.0, 1.0, w)
    s = h / 720.0
    ridge_l = (
        np.exp(-((xs - 0.15) / 0.12) ** 2) * 34
        + np.exp(-((xs - 0.25) / 0.075) ** 2) * 22
        + np.exp(-((xs - 0.08) / 0.07) ** 2) * 16
    )
    ridge_r = (
        np.exp(-((xs - 0.83) / 0.11) ** 2) * 44
        + np.exp(-((xs - 0.74) / 0.075) ** 2) * 18
        + np.exp(-((xs - 0.91) / 0.06) ** 2) * 20
    )
    ridge = (ridge_l + ridge_r) * s
    for x in range(w):
        if ridge[x] > 2:
            y0 = max(0, h_px - int(ridge[x]))
            for y in range(y0, h_px):
                k = (y - y0) / max(1.0, float(h_px - y0))
                rcol = np.array([26.0, 35.0, 33.0]) * (1.0 - 0.28 * k) + hor_col * (0.28 * k)
                img[y, x] = img[y, x] * 0.35 + rcol * 0.65

    # Soft mist veil right above the water line
    mist = np.exp(-((ny - (horizon - 0.015)) * 28.0) ** 2) * 6.0
    img += mist[..., None] * np.array([0.85, 0.92, 0.88])

    # Gentle still-water horizon line & soft horizontal sheen
    for y in range(h_px, min(h, h_px + 7)):
        a = 1.0 - (y - h_px) / 7.0
        img[y, :] = img[y, :] * (1.0 - 0.16 * a) + np.array([118.0, 132.0, 124.0]) * (0.16 * a)
    sea_band = np.sin((ny - horizon) * 130.0) * np.exp(-((ny - horizon - 0.08) * 5.8) ** 2) * 2.4
    img[h_px:, :] += sea_band[h_px:, :, None] * np.array([0.7, 0.85, 0.82])

    # Calm soft edge vignette
    vx = (nx - 0.5) * 2.0
    vy = (ny - 0.5) * 2.0
    vig = np.clip(1.0 - 0.22 * (vx ** 2 * 0.85 + vy ** 2 * 1.15), 0.68, 1.0)
    img *= vig[..., None]

    out = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), mode="RGB").convert("RGBA")

    # Restrained 1px antique-bronze inset frame + subtle corner ornaments
    d = ImageDraw.Draw(out)
    m = 28
    d.rectangle((m, m, w - m, h - m), outline=(158, 144, 118, 92), width=1)
    tick = 18
    tick_col = (198, 184, 152, 170)
    for cx, cy, sx, sy in ((m, m, 1, 1), (w - m, m, -1, 1), (m, h - m, 1, -1), (w - m, h - m, -1, -1)):
        d.line((cx, cy, cx + sx * tick, cy), fill=tick_col, width=2)
        d.line((cx, cy, cx, cy + sy * tick), fill=tick_col, width=2)
        dx, dy = cx + sx * 6, cy + sy * 6
        d.polygon([(dx, dy - 3), (dx + 3, dy), (dx, dy + 3), (dx - 3, dy)], fill=tick_col)

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    out.save(out_path)
    print(f"  wrote {os.path.relpath(out_path, ROOT)} ({w}x{h})")


def generate_launcher_chrome():
    generate_loading_backdrop(os.path.join(LAUNCHER_TEX_DIR, "bg_calm_rpg.png"), 1280, 720)
    generate_loading_backdrop(os.path.join(GAME_UI_DIR, "loading_backdrop.png"), 1280, 720)

    # Calm minimal ornament divider (384x28)
    W, H = 384, 28
    im = Image.new("RGBA", (W * 2, H * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy = W, H
    d.line((36, cy, cx - 28, cy), fill=(166, 150, 122, 170), width=2)
    d.line((cx + 28, cy, W * 2 - 36, cy), fill=(166, 150, 122, 170), width=2)
    d.line((60, cy + 4, cx - 36, cy + 4), fill=(166, 150, 122, 72), width=1)
    d.line((cx + 36, cy + 4, W * 2 - 60, cy + 4), fill=(166, 150, 122, 72), width=1)
    d.polygon([(cx, cy - 12), (cx + 12, cy), (cx, cy + 12), (cx - 12, cy)], fill=(32, 42, 39, 255), outline=BRASS_LIT, width=3)
    d.polygon([(cx, cy - 5), (cx + 5, cy), (cx, cy + 5), (cx - 5, cy)], fill=IVORY_HI)
    for dx in (-22, 22):
        d.polygon([(cx + dx, cy - 3), (cx + dx + 3, cy), (cx + dx, cy + 3), (cx + dx - 3, cy)], fill=BRASS_MID)
    im.resize((W, H), Image.Resampling.LANCZOS).save(os.path.join(LAUNCHER_TEX_DIR, "ornament_divider.png"))

    for name, is_fill in (("bar_track.png", False), ("bar_fill.png", True)):
        bw, bh = 64, 20
        bar = Image.new("RGBA", (bw * 2, bh * 2), (0, 0, 0, 0))
        bd = ImageDraw.Draw(bar)
        if not is_fill:
            bd.rounded_rectangle((0, 0, bw * 2 - 1, bh * 2 - 1), radius=12, fill=(16, 22, 21, 242), outline=(154, 138, 112, 150), width=3)
            bd.rounded_rectangle((6, 6, bw * 2 - 7, bh * 2 - 7), radius=8, fill=(22, 30, 28, 255))
        else:
            bd.rounded_rectangle((2, 2, bw * 2 - 3, bh * 2 - 3), radius=10, fill=(138, 160, 144, 255))
            bd.rounded_rectangle((4, 4, bw * 2 - 5, bh * 2 - 9), radius=8, fill=(176, 194, 178, 255))
        bar.resize((bw, bh), Image.Resampling.LANCZOS).save(os.path.join(LAUNCHER_TEX_DIR, name))

    pw, ph = 64, 64
    pan = Image.new("RGBA", (pw * 2, ph * 2), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pan)
    pd.rounded_rectangle((0, 0, pw * 2 - 1, ph * 2 - 1), radius=18, fill=(24, 32, 30, 232), outline=(154, 138, 112, 165), width=3)
    pd.rounded_rectangle((8, 8, pw * 2 - 9, ph * 2 - 9), radius=12, outline=(154, 138, 112, 58), width=2)
    pan.resize((pw, ph), Image.Resampling.LANCZOS).save(os.path.join(LAUNCHER_TEX_DIR, "panel_ink.png"))
    pan.resize((pw, ph), Image.Resampling.LANCZOS).save(os.path.join(LAUNCHER_TEX_DIR, "panel_parchment.png"))

    fr = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fr)
    fd.ellipse((4, 4, 123, 123), fill=(22, 29, 27, 244), outline=BRASS_MID, width=4)
    fd.ellipse((11, 11, 116, 116), outline=(*BRASS_LIT[:3], 118), width=2)
    fr.save(os.path.join(LAUNCHER_TEX_DIR, "icon_frame.png"))

    for state, bg_t, bg_b, border in (
        ("normal", (72, 90, 82, 246), (52, 68, 62, 246), (184, 168, 138, 230)),
        ("hover", (88, 108, 98, 250), (66, 84, 76, 250), (224, 208, 176, 255)),
        ("pressed", (46, 60, 55, 250), (38, 50, 46, 250), (154, 138, 112, 210)),
    ):
        for prefix in ("button_gold_", "button_wood_"):
            bw, bh = 96, 44
            b = Image.new("RGBA", (bw * 2, bh * 2), (0, 0, 0, 0))
            bd = ImageDraw.Draw(b)
            bd.rounded_rectangle((0, 0, bw * 2 - 1, bh * 2 - 1), radius=14, fill=bg_b, outline=border, width=4)
            bd.rounded_rectangle((5, 5, bw * 2 - 6, bh * 2 - 12), radius=10, fill=bg_t)
            b.resize((bw, bh), Image.Resampling.LANCZOS).save(os.path.join(LAUNCHER_TEX_DIR, f"{prefix}{state}.png"))

    src_font = os.path.join(ROOT, "game", "game", "hud", "hud_label.ttf")
    dst_font = os.path.join(LAUNCHER_FONT_DIR, "hud_label.ttf")
    if os.path.isfile(src_font):
        os.makedirs(LAUNCHER_FONT_DIR, exist_ok=True)
        shutil.copy2(src_font, dst_font)


def generate_contact_sheet(icon_paths, out_path):
    cols = 4
    rows = math.ceil(len(icon_paths) / cols)
    pad = 24
    cell = 128 + pad
    sheet = Image.new("RGB", (cols * cell + pad, rows * (cell + 20) + pad), (24, 31, 29))
    d = ImageDraw.Draw(sheet)
    for i, (label, path) in enumerate(icon_paths):
        r, c = divmod(i, cols)
        x = pad + c * cell
        y = pad + r * (cell + 20)
        ic = Image.open(path).convert("RGBA").resize((128, 128), Image.Resampling.LANCZOS)
        sheet.paste(ic, (x, y), ic)
        d.text((x + 4, y + 132), label, fill=(216, 206, 186))
    sheet.save(out_path)


def main():
    print("Generating refined mature RPG UI kit for Re - Traveller...")
    os.makedirs(GAME_ICON_DIR, exist_ok=True)
    os.makedirs(LAUNCHER_TEX_DIR, exist_ok=True)

    game_icons = [
        ("island", icon_island),
        ("house", icon_house),
        ("railway", icon_railway),
        ("character", icon_character),
        ("waypoint", icon_waypoint),
        ("station", icon_station),
        ("arena", icon_arena),
        ("lake", icon_lake),
        ("bed", icon_bed),
        ("map", icon_map),
        ("play", icon_play),
        ("close", icon_close),
        ("sit", icon_sit),
        ("walk", icon_walk),
        ("door", icon_door),
        ("check", icon_check),
        ("retry", icon_retry),
        ("pause", icon_pause),
    ]

    saved = []
    for name, fn in game_icons:
        im = fn()
        out = os.path.join(GAME_ICON_DIR, f"icon_{name}.png")
        finish_icon(im, out, 128)
        saved.append((name, out))

    launcher_map = {
        "logo_crest_128.png": icon_island,
        "icon_play.png": icon_play,
        "icon_retry.png": icon_retry,
        "icon_pause.png": icon_pause,
        "icon_check.png": icon_check,
        "icon_warn.png": icon_warn,
        "icon_download.png": icon_download,
        "icon_offline.png": icon_offline,
        "icon_scroll.png": icon_scroll,
    }
    for fname, fn in launcher_map.items():
        finish_icon(fn(), os.path.join(LAUNCHER_TEX_DIR, fname), 128 if "128" in fname else 64)

    generate_launcher_chrome()
    generate_contact_sheet(saved, "/tmp/rpg_icons_preview.png")
    Image.open(os.path.join(GAME_UI_DIR, "loading_backdrop.png")).resize((640, 360), Image.Resampling.LANCZOS).save("/tmp/rpg_backdrop_preview.png")


if __name__ == "__main__":
    main()
