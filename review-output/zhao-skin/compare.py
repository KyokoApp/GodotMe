#!/usr/bin/env python3
"""Same-pose side-by-side proof: Dust Bunny reference vs in-game render.

Masks the green capture background, crops both figures to their bounding box,
scales them to a common height and places them next to each other. Also prints
a palette comparison so a colour mismatch cannot hide behind a histogram.
"""
import os
from PIL import Image, ImageDraw
import numpy as np

ROOT = os.path.dirname(os.path.abspath(__file__))
SHOTS = os.path.join(ROOT, "shots")
REF = os.path.join(ROOT, "reference.png")
BG = (247, 245, 242)


def ref_rgba():
    im = Image.open(REF).convert("RGBA")
    a = np.asarray(im)[:, :, 3]
    ys, xs = np.nonzero(a > 60)
    return im, (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)


def game_rgba(path):
    im = Image.open(path).convert("RGBA")
    a = np.asarray(im.convert("RGB")).astype(np.int16)
    r, g, b = a[:, :, 0], a[:, :, 1], a[:, :, 2]
    green = (g > 25) & (g >= r) & (g >= b) & ((g - np.maximum(r, b)) > 15)
    # Green spill on anti-aliased edges: fade alpha where green still dominates.
    spill = (g > r + 6) & (g > b + 6) & (g > 18)
    alpha = np.where(green, 0, np.where(spill, 90, 255)).astype(np.uint8)
    rgba = np.asarray(im).copy()
    rgba[:, :, 3] = alpha
    im = Image.fromarray(rgba, "RGBA")
    keep = alpha > 40
    ys, xs = np.nonzero(keep)
    if len(xs) == 0:
        raise RuntimeError("no character foreground in " + path)
    # Lone specks (lens dirt, decals, anti-aliased HUD edges) must not widen the
    # crop, so take the longest contiguous run of rows/columns that still carry
    # real body pixels instead of the raw min/max.
    def longest_run(flags, min_hits):
        hits = np.nonzero(flags >= min_hits)[0]
        if len(hits) == 0:
            return 0, len(flags) - 1
        best = (hits[0], hits[0])
        start = prev = hits[0]
        for v in hits[1:]:
            if v - prev > 3:
                if start == best[0] and prev - start > best[1] - best[0]:
                    best = (start, prev)
                start = v
            prev = v
        if start == best[0] and prev - start > best[1] - best[0]:
            best = (start, prev)
        return best
    row_lo, row_hi = longest_run(keep.sum(1), 2)
    col_lo, col_hi = longest_run(keep.sum(0), 2)
    return im, (int(col_lo), int(row_lo), int(col_hi) + 1, int(row_hi) + 1)


def palette(label, rgba, bbox):
    crop = np.asarray(rgba.crop(bbox)).astype(np.float32) / 255.0
    a = crop[:, :, 3]
    c = crop[:, :, :3][a > 0.6]
    if len(c) == 0:
        return
    r, g, b = c[:, 0], c[:, 1], c[:, 2]
    mx = c.max(1)
    sat = (mx - c.min(1)) / np.maximum(mx, 1e-6)
    stats = {
        "white": ((mx > 0.8) & (sat < 0.16)).mean(),
        "skin": ((r > 0.7) & (g > 0.55) & (b > 0.45) & (sat < 0.35) & (r >= g) & (g >= b)).mean(),
        "pink": ((r > 0.75) & (r > g * 1.12) & (g >= b * 0.95) & (b > 0.55)).mean(),
        "yellow": ((r > 0.75) & (g > 0.62) & (b < 0.55) & (sat > 0.3)).mean(),
        "orange": ((r > 0.75) & (g > 0.25) & (g < 0.62) & (b < 0.35)).mean(),
        "purple": ((b > 0.25) & (r > 0.2) & (b > g * 1.2) & (r > g * 1.05)).mean(),
        "green": ((g > r * 1.12) & (g > b * 1.12) & (g > 0.2)).mean(),
        "black": ((mx < 0.14)).mean(),
    }
    print(label, "  ".join("%s=%.1f%%" % (k, v * 100.0) for k, v in stats.items()))


def fit(im, bbox, height):
    crop = im.crop(bbox)
    w = max(1, int(round(crop.width * height / crop.height)))
    return crop.resize((w, height), Image.LANCZOS)


def sheet(items, out_path, height=720):
    pad = 24
    label_h = 44
    parts = []
    for label, im, bbox in items:
        parts.append((label, fit(im, bbox, height)))
    total_w = sum(p[1].width for p in parts) + pad * (len(parts) + 1)
    canvas = Image.new("RGB", (total_w, height + label_h + pad * 2), BG)
    draw = ImageDraw.Draw(canvas)
    x = pad
    for label, part in parts:
        draw.text((x, 10), label, fill=(30, 32, 36))
        canvas.paste(part, (x, label_h + pad), part)
        x += part.width + pad
    canvas.save(out_path, quality=93)
    print("WROTE", out_path, canvas.size)


def main():
    ref, rbbox = ref_rgba()
    palette("reference", ref, rbbox)
    panels = [("Referensi Dust Bunny (tanpa background)", ref, rbbox)]
    for name, label in [("zhao_portrait_front", "Game: Zhao Idle_Loop, plate studio")]:
        p = os.path.join(SHOTS, name + ".jpg")
        if os.path.exists(p):
            im, bbox = game_rgba(p)
            palette(name, im, bbox)
            panels.append((label, im, bbox))
    if len(panels) > 1:
        sheet(panels, os.path.join(ROOT, "compare_same_pose.jpg"))
    # The real screenshot needs no mask: show it exactly as the phone renders it.
    ingame = os.path.join(SHOTS, "zhao_ingame_day_front.jpg")
    if os.path.exists(ingame):
        raw = Image.open(ingame).convert("RGBA")
        sheet([("Referensi Dust Bunny (tanpa background)", ref, rbbox),
               ("Game: Zhao siang, dunia asli (tanpa mask)", raw,
                (0, 0, raw.width, raw.height))],
              os.path.join(ROOT, "compare_ingame.jpg"))
    for name in ["zhao_night_front", "zhao_ingame_day_front", "zhao_ingame_night_front"]:
        p = os.path.join(SHOTS, name + ".jpg")
        if os.path.exists(p):
            im, bbox = game_rgba(p)
            palette(name, im, bbox)
    views = []
    for name in ["zhao_day_front", "zhao_day_right", "zhao_day_left", "zhao_day_back"]:
        p = os.path.join(SHOTS, name + ".jpg")
        if os.path.exists(p):
            im, bbox = game_rgba(p)
            views.append((name.replace("zhao_day_", "Game ").title(), im, bbox))
    if views:
        sheet([("Referensi", ref, rbbox)] + views,
              os.path.join(ROOT, "compare_views.jpg"), height=540)


if __name__ == "__main__":
    main()
