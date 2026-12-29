#!/usr/bin/env python3
"""Compare Zhao review screenshots against the owner preview.

Framing differs (preview is a tight portrait, sheets are full-body), so we
normalize by cropping each image to its foreground bounding box, then compare
the normalized RGB histograms (histogram intersection + cosine similarity).
Also report presence of the preview's key palette colors in each shot.
"""
import os, math
from collections import Counter
from PIL import Image

ROOT = os.path.dirname(os.path.abspath(__file__))
SHOTS = os.path.join(ROOT, "shots")
PREVIEW = os.path.join(ROOT, "preview.png")
NB = 6  # bins per RGB channel


def is_bg(r, g, b, is_preview):
    if is_preview:
        # transparent background: handled by alpha in load
        return False
    return g > 25 and g >= r and g >= b and (g - max(r, b)) > 15


def load_fg(path, is_preview):
    im = Image.open(path).convert("RGBA")
    px = im.load()
    w, h = im.size
    xs, ys = [], []
    fg = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if is_preview:
                if a < 60:
                    continue
            else:
                if is_bg(r, g, b, False):
                    continue
            xs.append(x); ys.append(y); fg.append((r, g, b))
    if not xs:
        return None, None
    return (min(xs), min(ys), max(xs), max(ys)), fg


def hist(fg, nb=NB):
    h = [0] * (nb ** 3)
    step = 256 // nb
    for (r, g, b) in fg:
        idx = (r // step) * (nb * nb) + (g // step) * nb + (b // step)
        h[idx] += 1
    n = len(fg) or 1
    return [c / n for c in h]


def cosine(a, b):
    dot = sum(x * y for x, y in zip(a, b))
    na = math.sqrt(sum(x * x for x in a))
    nb = math.sqrt(sum(x * x for x in b))
    return dot / (na * nb) if na and nb else 0.0


def intersect(a, b):
    return sum(min(x, y) for x, y in zip(a, b))


def bbox_crop_stats(fg, bbox):
    x0, y0, x1, y1 = bbox
    return (x1 - x0 + 1) * (y1 - y0 + 1)


def main():
    pbbox, pfg = load_fg(PREVIEW, True)
    ph = hist(pfg)
    print("=== Preview ===")
    print(f"  fg_pixels={len(pfg)} bbox={pbbox} size={bbox_crop_stats(pfg, pbbox)}")

    order = ["zhao_day_front", "zhao_day_right", "zhao_day_left", "zhao_day_back",
             "zhao_night_front", "zhao_night_right", "zhao_night_left", "zhao_night_back"]
    print("\n=== Shot vs preview (bbox-normalized histogram) ===")
    print(f"  {'shot':<20} {'fg':>7} {'cosine':>7} {'intersect':>9}  top-colors")
    for name in order:
        p = os.path.join(SHOTS, name + ".jpg")
        if not os.path.exists(p):
            print(f"  {name}: MISSING")
            continue
        bbox, fg = load_fg(p, False)
        if not fg:
            print(f"  {name}: no foreground")
            continue
        sh = hist(fg)
        co = cosine(ph, sh)
        it = intersect(ph, sh)
        # top 4 raw quantized colors
        cnt = Counter(((c[0] // 32) * 32, (c[1] // 32) * 32, (c[2] // 32) * 32) for c in fg)
        top = ", ".join("%s:%.0f%%" % (c, 100.0 * v / len(fg)) for c, v in cnt.most_common(4))
        print(f"  {name:<20} {len(fg):>7} {co:7.3f} {it:9.3f}  {top}")

    # Key palette presence: fraction of fg pixels close to preview-dominant colors.
    print("\n=== Key palette presence (fraction of fg near preview-dominant colors) ===")
    pcnt = Counter(((c[0] // 32) * 32, (c[1] // 32) * 32, (c[2] // 32) * 32) for c in pfg)
    keys = [c for c, _ in pcnt.most_common(8)]
    for name in ["zhao_day_front", "zhao_night_front"]:
        p = os.path.join(SHOTS, name + ".jpg")
        if not os.path.exists(p):
            continue
        _, fg = load_fg(p, False)
        if not fg:
            continue
        n = len(fg)
        line = []
        for k in keys:
            near = sum(1 for c in fg if abs(c[0]-k[0])<40 and abs(c[1]-k[1])<40 and abs(c[2]-k[2])<40)
            line.append("%s:%.1f%%" % (k, 100.0 * near / n))
        print(f"  {name}: " + "  ".join(line))


if __name__ == "__main__":
    main()
