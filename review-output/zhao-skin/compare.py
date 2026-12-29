#!/usr/bin/env python3
"""Per-pixel / color-statistics comparison of Zhao review screenshots vs the owner preview.

The preview has a transparent background; the clean sheets have a plain green
camera-Environment background. We mask the background in both, then compare the
foreground color distribution and key palette buckets (hair / outfit / apron /
orange-red accents / red weapon) so the skin match can be judged quantitatively.
"""
import sys, os, math
from collections import Counter
from PIL import Image

ROOT = os.path.dirname(os.path.abspath(__file__))
SHOTS = os.path.join(ROOT, "shots")
PREVIEW = os.path.join(ROOT, "preview.png")

# Target palette buckets derived from the preview reference.
def bucket(c):
    r, g, b = c[0], c[1], c[2]
    # hair: pink/blonde/golden (high R, high-ish G, lower B; warm)
    if r > 180 and g > 120 and b < 200 and r >= g and (r - b) > 20:
        return "hair_warm"
    # blonde/white-ish hair (very bright, low saturation, warm/neutral)
    if r > 200 and g > 200 and b > 170 and (r - b) < 60:
        return "hair_blonde"
    # black outfit
    if r < 70 and g < 70 and b < 70:
        return "outfit_black"
    # white apron / cream body
    if r > 200 and g > 200 and b > 200:
        return "white"
    # orange/red accents (sword hilt, trim)
    if r > 180 and g < 150 and b < 120 and r - g > 60:
        return "accent_orangered"
    # red weapon
    if r > 150 and g < 90 and b < 90 and r - g > 70:
        return "weapon_red"
    # skin
    if r > 200 and 150 < g < 220 and 120 < b < 200 and r - b > 40:
        return "skin"
    return "other"


def load_masked(path, is_preview):
    im = Image.open(path).convert("RGBA")
    px = list(im.getdata())
    fg = []
    for (r, g, b, a) in px:
        if is_preview:
            if a < 60:
                continue
        else:
            # remove green background (Environment background_color ~ (0,1,0)),
            # including dark green and anti-aliased greenish fringe.
            if g > 25 and g >= r and g >= b and (g - max(r, b)) > 15:
                continue
        fg.append((r, g, b))
    return fg


def stats(fg):
    if not fg:
        return {"n": 0}
    n = len(fg)
    mr = sum(c[0] for c in fg) / n
    mg = sum(c[1] for c in fg) / n
    mb = sum(c[2] for c in fg) / n
    cnt = Counter(bucket(c) for c in fg)
    return {"n": n, "mean": (round(mr), round(mg), round(mb)),
            "buckets": {k: round(100.0 * v / n, 2) for k, v in cnt.most_common()}}


def main():
    print("=== Preview reference ===")
    pf = load_masked(PREVIEW, True)
    ps = stats(pf)
    print(f"  pixels={ps['n']} mean={ps.get('mean')}")
    for k, v in ps.get("buckets", {}).items():
        print(f"    {k}: {v}%")

    print("\n=== Clean sheets (green bg masked) ===")
    order = ["zhao_day_front", "zhao_day_right", "zhao_day_left", "zhao_day_back",
             "zhao_night_front", "zhao_night_right", "zhao_night_left", "zhao_night_back"]
    sheets = {}
    for name in order:
        p = os.path.join(SHOTS, name + ".jpg")
        if not os.path.exists(p):
            print(f"  {name}: MISSING")
            continue
        fg = load_masked(p, False)
        s = stats(fg)
        sheets[name] = s
        print(f"  {name}: pixels={s['n']} mean={s.get('mean')}")
        for k, v in s.get("buckets", {}).items():
            print(f"      {k}: {v}%")

    # Compare day_front against preview: how much of the foreground lands in
    # the same palette buckets as the preview (a coarse but meaningful match).
    if "zhao_day_front" in sheets and ps.get("n"):
        print("\n=== Day-front vs preview bucket overlap ===")
        pb = ps["buckets"]
        sb = sheets["zhao_day_front"]["buckets"]
        allb = sorted(set(pb) | set(sb))
        for k in allb:
            print(f"    {k}: preview={pb.get(k,0)}%  shot={sb.get(k,0)}%")
        # simple match score: sum of min share per bucket
        score = sum(min(pb.get(k, 0), sb.get(k, 0)) for k in allb)
        print(f"    bucket_match_score={round(score, 2)}% (higher = closer)")


if __name__ == "__main__":
    main()
