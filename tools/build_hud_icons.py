#!/usr/bin/env python3
"""Draw the HUD artwork: four round action discs, their painterly white glyphs, the
two top-right icons, the round medallion ring and the tiny ascension shards.

Everything is drawn 4x and shrunk, so every edge is smooth on a phone screen.
The PNGs land in game/game/hud/icons/ and are packed into the ui pack; the game
reads them from the pack at run time (no .import files exist).

    python3 tools/build_hud_icons.py
"""
from PIL import Image, ImageDraw, ImageFilter
import math
import os

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "game", "game", "hud", "icons")
S = 1024          # drawing canvas
SCALE = 4         # supersampling
SIZE = S // SCALE  # final size


def canvas():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


def finish(img, name, blur=1.2):
    if blur:
        img = img.filter(ImageFilter.GaussianBlur(blur))
    img = img.resize((SIZE, SIZE), Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name))
    print("wrote", os.path.join(OUT, name))


def white():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


def poly(draw, points, fill):
    draw.polygon([(x * S, y * S) for x, y in points], fill=fill)


def round_line(draw, points, fill, width):
    pts = [(x * S, y * S) for x, y in points]
    draw.line(pts, fill=fill, width=int(width * S), joint="curve")
    for p in (pts[0], pts[-1]):
        draw.ellipse([p[0] - width * S / 2, p[1] - width * S / 2, p[0] + width * S / 2, p[1] + width * S / 2], fill=fill)


def rotate(points, cx, cy, degrees):
    a = math.radians(degrees)
    out = []
    for x, y in points:
        dx, dy = x - cx, y - cy
        out.append((cx + dx * math.cos(a) - dy * math.sin(a), cy + dx * math.sin(a) + dy * math.cos(a)))
    return out


# --------------------------------------------------------------- action glyphs --
def sword(draw, fill, scale=1.0, cx=0.5, cy=0.5, angle=-38.0):
    """A broad blade with a guard, a grip and a pommel, pointing up."""
    def s(pts):
        return [(cx + (x - 0.5) * scale, cy + (y - 0.5) * scale) for x, y in pts]
    blade = [(0.5, 0.06), (0.575, 0.20), (0.565, 0.60), (0.5, 0.655), (0.435, 0.60), (0.425, 0.20)]
    guard = [(0.325, 0.655), (0.675, 0.655), (0.675, 0.705), (0.325, 0.705)]
    grip = [(0.468, 0.70), (0.532, 0.70), (0.532, 0.865), (0.468, 0.865)]
    pommel = [(0.5, 0.875), (0.548, 0.92), (0.5, 0.965), (0.452, 0.92)]
    for pts in (blade, guard, grip, pommel):
        poly(draw, rotate(s(pts), cx, cy, angle), fill)


def glyph_attack():
    img = white()
    d = ImageDraw.Draw(img)
    # Two ghost blades behind the bright one: the reference's swung-through look.
    ghost = (255, 255, 255, 78)
    sword(d, ghost, 0.86, 0.40, 0.46, -70.0)
    sword(d, ghost, 0.72, 0.62, 0.40, -8.0)
    sword(d, (255, 255, 255, 255), 1.0, 0.5, 0.52, -38.0)
    return img


def glyph_ult():
    img = white()
    d = ImageDraw.Draw(img)
    for angle in (-38.0, 38.0):
        sword(d, (255, 255, 255, 255), 1.02, 0.5, 0.58, angle)
    d.ellipse([0.435 * S, 0.435 * S, 0.565 * S, 0.565 * S], fill=(255, 255, 255, 240))
    return img


def glyph_skill():
    img = white()
    d = ImageDraw.Draw(img)
    # A flame that curls: the body, then a lighter tail sweeping left.
    body = [(0.46, 0.05), (0.58, 0.20), (0.60, 0.35), (0.70, 0.46), (0.78, 0.62),
            (0.72, 0.82), (0.56, 0.93), (0.38, 0.91), (0.25, 0.80), (0.22, 0.64),
            (0.30, 0.52), (0.40, 0.50), (0.36, 0.62), (0.40, 0.74), (0.52, 0.78),
            (0.62, 0.72), (0.63, 0.62), (0.55, 0.55), (0.47, 0.50), (0.38, 0.40),
            (0.36, 0.22)]
    poly(d, body, (255, 255, 255, 255))
    # The swirl inside the flame, in a softer white so it reads as a curl of light.
    round_line(d, [(0.50, 0.40), (0.40, 0.45), (0.34, 0.56), (0.38, 0.68), (0.50, 0.72), (0.60, 0.66), (0.62, 0.56)],
               (255, 255, 255, 150), 0.06)
    return img


def glyph_dash():
    img = white()
    d = ImageDraw.Draw(img)
    # Three chevrons running right, each a touch smaller: speed, not a label.
    for i, x in enumerate((0.30, 0.50, 0.70)):
        w = 0.11 - 0.012 * i
        pts = [(x, 0.20 + 0.06 * i), (x + w, 0.50), (x, 0.80 - 0.06 * i)]
        round_line(d, pts, (255, 255, 255, 255 - 26 * i), 0.085)
    return img


def glyph_gear():
    img = white()
    d = ImageDraw.Draw(img)
    cx = cy = 0.5
    teeth = 8
    outer, inner = 0.46, 0.35
    for i in range(teeth):
        a = math.tau * i / teeth
        w = math.tau / teeth * 0.30
        pts = [(cx + math.cos(a - w) * inner, cy + math.sin(a - w) * inner),
               (cx + math.cos(a - w * 0.75) * outer, cy + math.sin(a - w * 0.75) * outer),
               (cx + math.cos(a + w * 0.75) * outer, cy + math.sin(a + w * 0.75) * outer),
               (cx + math.cos(a + w) * inner, cy + math.sin(a + w) * inner)]
        poly(d, pts, (255, 255, 255, 255))
    d.ellipse([(cx - 0.345) * S, (cy - 0.345) * S, (cx + 0.345) * S, (cy + 0.345) * S], fill=(255, 255, 255, 255))
    d.ellipse([(cx - 0.16) * S, (cy - 0.16) * S, (cx + 0.16) * S, (cy + 0.16) * S], fill=(0, 0, 0, 0))
    return img


def glyph_character():
    img = white()
    d = ImageDraw.Draw(img)
    d.ellipse([0.29 * S, 0.13 * S, 0.71 * S, 0.55 * S], fill=(255, 255, 255, 255))
    body = [(0.14, 0.90), (0.18, 0.72), (0.28, 0.62), (0.42, 0.585), (0.58, 0.585),
            (0.72, 0.62), (0.82, 0.72), (0.86, 0.90), (0.86, 0.93), (0.14, 0.93)]
    poly(d, body, (255, 255, 255, 255))
    return img


def shard():
    img = canvas()
    d = ImageDraw.Draw(img)
    star = []
    for i in range(8):
        a = math.tau * i / 8 - math.pi / 2
        r = 0.46 if i % 2 == 0 else 0.15
        star.append((0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r))
    poly(d, star, (255, 255, 255, 255))
    img = img.filter(ImageFilter.GaussianBlur(1.0))
    img = img.resize((SIZE, SIZE), Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, "shard.png"))
    print("wrote shard")
    return img


# ------------------------------------------------------------------- surfaces --
def disc(name, inner, outer, radius, highlight=0.0):
    """A round button face: soft vertical gradient with a faint top light."""
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    step = 1.0 / SIZE
    for i in range(SIZE):
        t = i / (SIZE - 1)
        col = tuple(int(round(inner[k] + (outer[k] - inner[k]) * t)) for k in range(3))
        alpha = int(round(inner[3] + (outer[3] - inner[3]) * t))
        d.rectangle([0, i, SIZE, i + 1], fill=col + (alpha,))
    mask = Image.new("L", (SIZE * 4, SIZE * 4), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, SIZE * 4 - 1, SIZE * 4 - 1], fill=255)
    mask = mask.resize((SIZE, SIZE), Image.LANCZOS)
    img.putalpha(Image.composite(img.getchannel("A"), Image.new("L", (SIZE, SIZE), 0), mask))
    if highlight > 0.0:
        glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        ImageDraw.Draw(glow).ellipse([SIZE * 0.18, SIZE * 0.08, SIZE * 0.82, SIZE * 0.6],
                                     fill=(255, 255, 255, int(255 * highlight)))
        glow = glow.filter(ImageFilter.GaussianBlur(SIZE * 0.10))
        glow.putalpha(Image.composite(glow.getchannel("A"), Image.new("L", (SIZE, SIZE), 0), mask))
        img = Image.alpha_composite(img, glow)
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name))
    print("wrote", name)
    return img


def main():
    finish(glyph_attack(), "glyph_attack.png")
    finish(glyph_ult(), "glyph_ult.png")
    finish(glyph_skill(), "glyph_skill.png")
    finish(glyph_dash(), "glyph_dash.png")
    finish(glyph_gear(), "icon_gear.png", blur=0.9)
    finish(glyph_character(), "icon_character.png", blur=0.9)
    shard()
    # Faces are premultiplied by nothing: plain straight alpha, drawn over the world.
    disc("disc_action.png", (52, 60, 63, 128), (30, 36, 39, 158), 0.5, 0.06)
    disc("disc_stick.png", (44, 50, 53, 104), (26, 31, 34, 132), 0.5, 0.05)
    disc("knob.png", (86, 94, 98, 168), (56, 63, 67, 196), 0.5, 0.10)


if __name__ == "__main__":
    main()
