"""Generate the original, seamless stylized stone tile (Pillow required)."""
import math
import random
from pathlib import Path
from PIL import Image

N, CELLS = 256, 7
rng = random.Random(4402)
seeds = [(rng.uniform(.18, .82), rng.uniform(.18, .82), rng.uniform(-7, 7)) for _ in range(CELLS * CELLS)]
im = Image.new('RGB', (N, N))
pixels = im.load()
for y in range(N):
    for x in range(N):
        px, py = x * CELLS / N, y * CELLS / N
        ix, iy = int(px), int(py)
        nearest = []
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                cx, cy = ix + dx, iy + dy
                sx, sy, tone = seeds[(cy % CELLS) * CELLS + (cx % CELLS)]
                dist = math.hypot(px - cx - sx, py - cy - sy)
                nearest.append((dist, tone))
        nearest.sort()
        d, tone = nearest[0]
        gap = nearest[1][0] - d
        # Thin worn seams, broad restrained cel-shaded patches and fine speckle.
        seam = max(0.0, 1.0 - gap / 0.10) * 19
        bands = (4 if d < .22 else 1 if d < .47 else -3)
        speckle = rng.uniform(-1.8, 1.8)
        v = 153 + tone * .55 + bands - seam + speckle
        pixels[x, y] = tuple(max(0, min(255, round(v * c))) for c in (.96, .99, 1.02))
out = Path(__file__).resolve().parents[1] / 'game/game/world/textures/stone_anime.png'
im.save(out, optimize=True)
