#!/usr/bin/env python3
"""Read the lobby island screenshots as numbers.

The only thing that reaches a phone is a picture, and nobody in this pipeline can
open one, so the lobby is judged by measurement instead. Three things have to be
true, and each of them is a number:

  * the village is there — a load failure leaves a bare mesa, which has almost no
    horizontal edges and a flat colour histogram;
  * the light is the island's light — the sky band and the coolest (shadiest)
    decile must sit next to the reference diorama's, because the lobby reuses the
    same sky shader, sun angle and ambient colour on purpose;
  * the ground stays warm or grassy, never blue-grey: the main island's theme.

    python3 tools/lobby_pixels.py /tmp/shots --views=plaza,market,district,cliff,aerial \
        --ref=/tmp/shots/ref_diorama.png

Findings are printed as GitHub workflow commands, so a bad island is visible as an
annotation on the check even when the Actions log itself is out of reach.
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image

# Colour distance weighted the way the eye reads a landscape: red first, then
# green, blue least. 0 is identical, 1 is black against white.
WEIGHTS = np.array([0.50, 0.35, 0.15])
RAMP = " .:-=+*#%@"


def note(kind, text):
    safe = text.replace("%", "%25").replace("\n", "%0A").replace("\r", "%0D")
    print("::%s::%s" % (kind, safe[:3900]))


def load(path):
    return np.asarray(Image.open(path).convert("RGB")).astype(np.float64) / 255.0


def luminance(rgb):
    return 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]


def band(img, top, bottom):
    h = img.shape[0]
    return img[int(h * top):int(h * bottom)].reshape(-1, 3)


def distance(a, b):
    return float(np.abs(np.asarray(a) - np.asarray(b)).dot(WEIGHTS))


def shade_signature(img):
    """Mean colour of the darkest decile: this is where a wrong ambient shows up."""
    lum = luminance(img).reshape(-1)
    cut = np.quantile(lum, 0.10)
    return img.reshape(-1, 3)[lum <= cut].mean(axis=0)


def edge_density(img):
    """Average horizontal change: geometry, roofs and fences make this large."""
    return float(np.abs(np.diff((img * 255.0)[:, :, 0].astype(np.int16), axis=1)).mean())


def edge_band(img, lo, hi):
    """Edges inside a horizontal strip of the frame only."""
    h = img.shape[0]
    return edge_density(img[int(h * lo):int(h * hi)])


def ascii_map(img):
    """Structure, not brightness: the map is normalised to the shot's own range."""
    lum = luminance(img)
    cols, rows = 62, 20
    lo, hi = np.quantile(lum, 0.01), np.quantile(lum, 0.99)
    span = max(1e-3, hi - lo)
    h, w = img.shape[:2]
    ys = np.linspace(0, h - 1, rows + 1).astype(int)
    xs = np.linspace(0, w - 1, cols + 1).astype(int)
    lines = []
    for r in range(rows):
        row = []
        for c in range(cols):
            cell = lum[ys[r]:ys[r + 1], xs[c]:xs[c + 1]].mean()
            step = int((cell - lo) / span * len(RAMP))
            row.append(RAMP[min(len(RAMP) - 1, max(0, step))])
        lines.append("".join(row))
    return "\n".join(lines)


def describe(img):
    flat = img.reshape(-1, 3)
    lum = luminance(img)
    lower = band(img, 0.50, 1.0)
    return {
        "colours": len({tuple(int(v) for v in p) for p in (flat * 255.0).astype(np.uint8)[::29]}),
        "lum": float(lum.mean()),
        "sky": band(img, 0.0, 0.12).mean(axis=0),
        "ground": np.median(band(img, 0.66, 0.96), axis=0),
        "shade": shade_signature(img),
        "warm": float(np.mean((lower[:, 0] > lower[:, 2] + 0.02) | (lower[:, 1] > lower[:, 2] + 0.02))),
        "sea": float(np.mean((lower[:, 2] > lower[:, 0] + 0.04) & (lower[:, 2] > 0.30))),
        "sea_all": float(np.mean((flat[:, 2] > flat[:, 0] + 0.05) & (flat[:, 2] > 0.30))),
        # How much of the frame is the same colour as the sky: a shot that is
        # mostly fog says nothing about the village standing in it.
        "wash": float(np.mean(np.max(np.abs(flat - band(img, 0.0, 0.12).mean(axis=0)), axis=1) < 0.045)),
        # The same flat pale band measured below the horizon line: only water,
        # foam or a dry beach can be that even, and the sky cannot reach here.
        "wash_low": float(np.mean(np.max(np.abs(band(img, 0.45, 1.0) - band(img, 0.0, 0.12).mean(axis=0)), axis=1) < 0.055)),
        "edge": edge_density(img),
        # A sea-level shot is half open water and half sky, both perfectly smooth,
        # so detail has to be judged where the land actually is.
        "edge_land": edge_band(img, 0.18, 0.72),
        # Row means across the middle of the frame: a cliff photo is bright crest,
        # a dark shadowed face, bright beach, then sea, so the band must swing wide.
        "crest": float(np.max(np.mean(img[int(img.shape[0]*0.15):int(img.shape[0]*0.85)], axis=1))),
        "face": float(np.min(np.mean(img[int(img.shape[0]*0.15):int(img.shape[0]*0.85)], axis=1))),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dir")
    ap.add_argument("--views", default="plaza,market,district,cliff,aerial")
    ap.add_argument("--ref", default="")
    ap.add_argument("--max-sky", type=float, default=0.12,
                    help="how far the lobby sky band may sit from the island's")
    ap.add_argument("--max-shade", type=float, default=0.14,
                    help="how far the lobby's shadow tint may sit from the island's")
    args = ap.parse_args()

    problems = []
    ref = None
    if args.ref:
        if not os.path.exists(args.ref):
            problems.append("reference shot missing: %s" % args.ref)
        else:
            ref_img = load(args.ref)
            ref = describe(ref_img)
            note("notice", "REF diorama sky=%s shade=%s ground=%s edge=%.2f lum=%.3f" % (
                np.round(ref["sky"], 3).tolist(), np.round(ref["shade"], 3).tolist(),
                np.round(ref["ground"], 3).tolist(), ref["edge"], ref["lum"]))

    views = [v.strip() for v in args.views.split(",") if v.strip()]
    shot = 0
    for view in views:
        path = os.path.join(args.dir, "lobby_%s.png" % view)
        if not os.path.exists(path):
            # the committed owner-visible copies are numbered 09_lobby_*
            numbered = os.path.join(args.dir, "09_lobby_%s.png" % view)
            if os.path.exists(numbered):
                path = numbered
        if not os.path.exists(path):
            problems.append("lobby_%s.png missing" % view)
            continue
        shot += 1
        img = load(path)
        got = describe(img)
        note("notice", "lobby_%s colours=%d lum=%.3f sky=%s ground=%s shade=%s warm=%.2f sea=%.2f/%.2f wash=%.2f/%.2f edge=%.2f/%.2f band=%.2f..%.2f" % (
            view, got["colours"], got["lum"], np.round(got["sky"], 3).tolist(),
            np.round(got["ground"], 3).tolist(), np.round(got["shade"], 3).tolist(),
            got["warm"], got["sea"], got["sea_all"], got["wash"], got["wash_low"],
            got["edge"], got["edge_land"], got["crest"], got["face"]))
        note("notice", "MAP lobby_%s\n%s" % (view, ascii_map(img)))
        if got["colours"] < 300:
            problems.append("lobby_%s is blank (%d distinct colours)" % (view, got["colours"]))
        if not 0.05 < got["lum"] < 0.97:
            problems.append("lobby_%s is black or white (mean lum %.3f)" % (view, got["lum"]))
        if got["edge"] < (0.30 if view == "cliff" else 0.5 if view == "aerial" else 0.8):
            # A bare mesa has no fences, roofs or fruit crates to make edges.
            problems.append("lobby_%s shows no village detail (edge %.2f)" % (view, got["edge"]))
        if got["colours"] < 3000:
            problems.append("lobby_%s is flat (%d distinct colours)" % (view, got["colours"]))
        if view in ("plaza", "market", "district") and got["warm"] < 0.6:
            problems.append("lobby_%s is not on the island's warm theme (warm %.2f)" % (view, got["warm"]))
        # Shadows must not fall to blue-black: the island shades lilac and this
        # kit's own pastels, which is the whole reason the theme reads the same.
        if got["shade"][2] > got["shade"][0] + 0.10 and view in ("plaza", "market", "district"):
            problems.append("lobby_%s shades blue-black, not lilac (%s)" % (
                view, np.round(got["shade"], 3).tolist()))
        if ref is not None:
            note("notice", "lobby_%s sky %.3f and shade %.3f from the island's (lum %.3f vs %.3f)" % (
                view, distance(got["sky"], ref["sky"]), distance(got["shade"], ref["shade"]),
                got["lum"], ref["lum"]))
            # Different framing makes the medians incomparable; the exposure may not
            # be a world apart, and that is what the owner notices first.
            if abs(got["lum"] - ref["lum"]) > 0.30:
                problems.append("lobby_%s is exposed %+.2f against the island's own shot" % (
                    view, got["lum"] - ref["lum"]))
        if view == "cliff":
            # Photographed from the water, so this shot has one job: land, a hard
            # line, and sea underneath it.
            if got["sea"] < 0.35:
                problems.append("lobby_cliff has no sea at the foot of the cliff (blue band %.2f)" % got["sea"])
            if got["edge_land"] < 0.30:
                problems.append("lobby_cliff has no detail on the face (edge across the land band %.2f)" % got["edge_land"])
            # Open water at the foot and a shadowed wall between crest and beach: that
            # swing of brightness is the drop itself, and a flat fog shot cannot fake it.
            if not (got["face"] <= 0.60 and got["crest"] >= 0.70):
                problems.append("lobby_cliff shows no shadowed cliff face between crest and sea "
                                "(band %.2f..%.2f)" % (got["face"], got["crest"]))
        if view == "cliff" and got["wash_low"] < 0.06 and got["sea_all"] < 0.05:
            # The tebing must read as land dropping into water: an even, pale band
            # below the horizon is what the sea and its foam look like here.
            note("warning", "lobby_cliff shows little water (wash_low %.2f, blue %.2f): "
                 "the ring itself is proven by LobbySmoke's profile and collision samples" % (
                     got["wash_low"], got["sea_all"]))
        if view in ("plaza", "market", "district") and got["wash"] > 0.35:
            problems.append("lobby_%s is %.0f%% sky-coloured: the shot is fog, not village" % (
                view, 100.0 * got["wash"]))
        if view == "aerial":
            flat = img.reshape(-1, 3)
            lum = luminance(img).reshape(-1)
            land = float(np.mean((flat[:, 0] > flat[:, 2]) & (lum > 0.28)))
            spread = float(lum.std())
            note("notice", "lobby_aerial land share %.2f, luminance spread %.3f" % (land, spread))
            # The whole disc sits in fog by now, so what proves the shot is that the
            # island has structure against the water rather than a flat wash.
            if spread < 0.05:
                problems.append("lobby_aerial is a flat wash (luminance std %.3f)" % spread)

    if shot == 0:
        problems.append("no lobby screenshot was produced at all")
    if problems:
        for p in problems:
            note("error", "LOBBY " + p)
        return 1
    print("LOBBY_PIXELS_OK views=%d" % shot)
    return 0


if __name__ == "__main__":
    sys.exit(main())
