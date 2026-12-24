"""Builds the two pictures of the HUD in game/game/hud from tools/hud. All else on
the HUD is drawn by TouchOverlay.gd, MiniMap.gd and HudStyle.gd.

portrait.webp  Zhao's own model in greys (zhao_model.webp is made by
               game/tests/portrait_capture.gd, with a magenta background)
island.webp    the island seen from above in dark greys, exactly the area of
               island.json "world"
"""
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "game", "game", "hud")
SRC = os.path.join(HERE, "hud")
GREY = np.array([0.30, 0.55, 0.15])


def picture(a):
    return Image.fromarray(np.clip(a, 0, 255).round().astype("uint8")).convert("RGB")


face = np.asarray(Image.open(os.path.join(SRC, "zhao_model.webp")).convert("RGB")).astype(float) / 255
r, g, b = face[..., 0], face[..., 1], face[..., 2]
back = np.clip((np.minimum(r, b) - g - 0.25) / 0.35, 0, 1)
tone = (face @ GREY) ** 1.25
tone = np.where(back > 0, tone * (1 - back) + 0.15 * back, tone)
picture(tone * 250).crop((158, 58, 618, 518)).resize((176, 176), Image.LANCZOS).save(os.path.join(OUT, "portrait.webp"), quality=90, method=6)

island = Image.open(os.path.join(SRC, "island_painted.webp")).convert("RGB").resize((1296, 792), Image.LANCZOS)
a = np.asarray(island).astype(float) / 255
# The sea is told by its blue, since in grey it would be as bright as the land.
wet = np.clip((np.minimum(a[..., 1], a[..., 2]) - a[..., 0] - 0.02) / 0.14, 0, 1)
land = 0.16 + 0.62 * (a @ GREY)
tone = land * (1 - wet) + (0.10 + 0.13 * (a @ GREY)) * wet
# The sea becomes one plain tone at the edge, because the map can look past it.
v, u = np.mgrid[0:792, 0:1296]
edge = np.clip(np.minimum(np.minimum(u, 1295 - u), np.minimum(v, 791 - v)) / 34.0, 0, 1)
sea = np.median(tone[:40])
tone = tone * edge + sea * (1 - edge)
picture(tone * 255).save(os.path.join(OUT, "island.webp"), quality=80, method=6)
print("sea", round(sea * 255))
for f in sorted(os.listdir(OUT)):
    print(f, os.path.getsize(os.path.join(OUT, f)))
