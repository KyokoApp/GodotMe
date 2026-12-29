#!/usr/bin/env python3
"""Dump the top raw quantized colors of the foreground so we can see the actual
palette of the rendered Zhao vs the preview (diagnosis of hair/outfit color)."""
import os
from collections import Counter
from PIL import Image

ROOT = os.path.dirname(os.path.abspath(__file__))
SHOTS = os.path.join(ROOT, "shots")

def fg_colors(path, is_preview):
    im = Image.open(path).convert("RGBA")
    px = list(im.getdata())
    fg = []
    for (r, g, b, a) in px:
        if is_preview:
            if a < 60:
                continue
        else:
            if g > 25 and g >= r and g >= b and (g - max(r, b)) > 15:
                continue
        fg.append((r, g, b))
    return fg

def quantize(c):
    return ((c[0] // 24) * 24, (c[1] // 24) * 24, (c[2] // 24) * 24)

def top(name, path, is_preview, n=14):
    fg = fg_colors(path, is_preview)
    cnt = Counter(quantize(c) for c in fg)
    total = len(fg)
    print(f"\n=== {name} (fg={total}) ===")
    for col, cntv in cnt.most_common(n):
        print(f"  {col}  {100.0*cntv/total:5.1f}%")

top("PREVIEW", os.path.join(ROOT, "preview.png"), True)
for s in ["zhao_day_front", "zhao_day_right", "zhao_night_front"]:
    top(s, os.path.join(SHOTS, s + ".jpg"), False)
