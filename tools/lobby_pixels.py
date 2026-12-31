#!/usr/bin/env python3
"""Read the lobby island screenshots as numbers.

The only thing that reaches a phone is a picture, and nobody in this pipeline can
open one, so the lobby is judged by measurement instead: the ground must be drawn
in the main island's colours, the village must be there as texture rather than a
flat wash, and the cliff view must show an island ringed by sea.

    python3 tools/lobby_pixels.py /tmp/lobby --views=plaza,market,district,cliff,aerial \
        --ref=/tmp/lobby/ref_diorama.png

Every finding is printed as a GitHub workflow command, so a failing island shows
up as an annotation on the check even when the log itself is out of reach.
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image

# Colour distance weighted the way the eye reads a landscape: red first, then
# green, blue least. 0 is identical, 1 is black against white.
WEIGHTS = np.array([0.50, 0.35, 0.15])


def note(kind, text):
    safe = text.replace("%", "%25").replace("\n", "%0A").replace("\r", "%0D")
    print("::%s::%s" % (kind, safe[:3900]))


def load(path):
    return np.asarray(Image.open(path).convert("RGB"))


def band(img, top, bottom):
    h = img.shape[0]
    return img[int(h * top):int(h * bottom)].reshape(-1, 3).astype(np.float64) / 255.0


def ground_signature(img):
    """Median colour of the lower third: the ground she actually walks on."""
    return np.median(band(img, 0.66, 0.96), axis=0)


def ascii_map(img, cols=62, rows=20):
    h, w = img.shape[:2]
    ys = np.linspace(0, h - 1, rows + 1).astype(int)
    xs = np.linspace(0, w - 1, cols + 1).astype(int)
    ramp = " .:-=+*#%@"
    lines = []
    for r in range(rows):
        row = []
        for c in range(cols):
            cell = img[ys[r]:ys[r + 1], xs[c]:xs[c + 1]].reshape(-1, 3).mean(axis=0)
            lum = 0.2126 * cell[0] + 0.7152 * cell[1] + 0.0722 * cell[2]
            row.append(ramp[min(len(ramp) - 1, int(lum * len(ramp) * 1.30))])
        lines.append("".join(row))
    return "\n".join(lines)


def distance(a, b):
    return float(np.abs(np.asarray(a) - np.asarray(b)).dot(WEIGHTS))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dir")
    ap.add_argument("--views", default="plaza,market,district,cliff,aerial")
    ap.add_argument("--ref", default="")
    ap.add_argument("--max-palette", type=float, default=0.22,
                    help="how far a lobby ground colour may sit from the island's")
    args = ap.parse_args()

    problems = []
    ref_sig = None
    if args.ref and os.path.exists(args.ref):
        ref_sig = ground_signature(load(args.ref))
        note("notice", "REF ground=%s" % np.round(ref_sig, 3).tolist())
    elif args.ref:
        problems.append("reference shot missing: %s" % args.ref)

    for view in [v.strip() for v in args.views.split(",") if v.strip()]:
        path = os.path.join(args.dir, "lobby_%s.png" % view)
        if not os.path.exists(path):
            problems.append("lobby_%s.png missing" % view)
            continue
        img = load(path)
        flat = img.reshape(-1, 3).astype(np.float64) / 255.0
        lum = 0.2126 * flat[:, 0] + 0.7152 * flat[:, 1] + 0.0722 * flat[:, 2]
        colours = len({tuple(int(v) for v in p) for p in img.reshape(-1, 3)[::29]})
        sky = band(img, 0.0, 0.12)
        lower = band(img, 0.50, 1.0)
        ground = ground_signature(img)
        # Warm ground under the horizon and a bright, flat sky above it: the
        # island's own palette (0.815, 0.785, 0.755) reads the same way.
        green = float(np.mean((lower[:, 1] > lower[:, 2] + 0.02) & (lower[:, 1] > 0.14)))
        sea = float(np.mean((lower[:, 2] > lower[:, 0] + 0.04) & (lower[:, 2] > 0.30)))
        edges = float(np.abs(np.diff(img[:, :, 0].astype(np.int16), axis=1)).mean())
        note("notice", "lobby_%s colours=%d lum=%.3f sky=%s ground=%s green=%.2f sea=%.2f edge=%.2f" % (
            view, colours, lum.mean(), np.round(sky.mean(axis=0), 3).tolist(),
            np.round(ground, 3).tolist(), green, sea, edges))
        note("notice", "MAP lobby_%s\n%s" % (view, ascii_map(img)))
        if colours < 300:
            problems.append("lobby_%s is blank (%d distinct colours)" % (view, colours))
        if not 0.05 < lum.mean() < 0.95:
            problems.append("lobby_%s is black or white (mean lum %.3f)" % (view, lum.mean()))
        if lum.std() < 0.04:
            problems.append("lobby_%s has no depth (luminance std %.3f)" % (view, lum.std()))
        if ref_sig is not None and view in ("plaza", "market", "district"):
            delta = distance(ground, ref_sig)
            note("notice", "lobby_%s ground is %.3f from the main island's ground" % (view, delta))
            if delta > args.max_palette:
                problems.append("lobby_%s breaks the island's palette (delta %.3f)" % (view, delta))
        if view == "cliff" and sea < 0.05:
            problems.append("lobby_cliff shows no sea: the tebing is not readable")
        if view in ("plaza", "market", "district") and edges < 0.6:
            # A village of 2700 kit pieces has edges everywhere; a flat wash has
            # none, which is what happens when a module fails to load.
            problems.append("lobby_%s shows no village detail (edge %.2f)" % (view, edges))
        if view == "aerial":
            land = float(np.mean((flat[:, 0] > flat[:, 2]) & (lum > 0.28)))
            note("notice", "lobby_aerial land share %.2f" % land)
            if not 0.05 < land < 0.9:
                problems.append("lobby_aerial is not an island in the sea (land %.2f)" % land)

    if problems:
        for p in problems:
            note("error", "LOBBY " + p)
        return 1
    print("LOBBY_PIXELS_OK views=%d" % len([v for v in args.views.split(",") if v.strip()]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
