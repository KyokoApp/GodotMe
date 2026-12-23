"""Trim the owner's monster sounds into game/game/audio/monsters/.

  python tools/build_monster_sounds.py UNPACKED_DIR REPO_DIR     (needs numpy, soundfile)

Every file becomes mono (they play from a point in the world), loses its silent
start, is cut to the length of its action with a fade, and is levelled: 0.26 RMS
for effects, 0.19 for growls. The script prints the table for MonsterSounds.gd:
seconds from the start of a file to its loudest moment, so the blow of the clip
and the blow of the sound fall together.
"""
import pathlib
import sys

import numpy as np
import soundfile

# First second and longest length by name; the first matching start wins.
CUTS = [
    ('dullahan', 'sfx_Hurt_L_End', None, 0.5),
    # These hold several takes in a row; one clear hit of each is kept.
    ('dullahan', 'sfx_Hurt_L_v1', 0.62, 0.95), ('dullahan', 'sfx_Hurt_L_v2', 0.12, 0.95),
    ('dullahan', 'sfx_Hurt_L_v3', 0.32, 0.95), ('dullahan', 'sfx_Hurt_L_v4', 1.98, 0.95),
    ('dullahan', 'sfx_Death_Back_B', 6.2, 3.0),   # 41 s of a repeating fall.
    ('dullahan', 'suara_Die', None, 1.6),
    ('dullahan', '', None, 2.0),
    ('complex-corrupted', 'suara_ChangePhase', 5.0, 3.0),   # The peak of an 11.6 s roar.
    ('complex-corrupted', 'suara_Common', None, 2.2),
    ('complex-corrupted', 'sfx_ChangePhase', None, 2.6),
    ('complex-corrupted', 'sfx_Attack_08_v2', None, 2.6),
    ('complex-corrupted', '', None, 2.0),
]


def loudness(x, rate, window=0.03):
    n = int(rate * window)
    return np.sqrt(np.convolve(x * x, np.ones(n) / n, 'same'))


def main():
    source, repo = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    total = 0
    print('const PEAKS := {')
    for path in sorted(source.glob('*/*/*.ogg')):
        monster = path.parts[-3]
        start, longest = next((s, l) for m, prefix, s, l in CUTS if m == monster and path.stem.startswith(prefix))
        x, rate = soundfile.read(path)
        x = x if x.ndim == 1 else x.mean(1)
        level = loudness(x, rate)
        if start is None:
            start = max(0.0, np.argmax(level > level.max() * 0.06) / rate - 0.01)
        x = x[int(start * rate):int((start + longest) * rate)]
        level = loudness(x, rate)
        end = min(len(x), len(x) - np.argmax(level[::-1] > level.max() * 0.04) + int(0.05 * rate))
        x = x[:end].copy()
        fade = min(int((0.35 if len(x) > rate else 0.08) * rate), len(x) // 2)
        x[-fade:] *= np.linspace(1, 0, fade) ** 1.5
        x[:int(0.004 * rate)] *= np.linspace(0, 1, int(0.004 * rate))
        level = loudness(x, rate, 0.05)
        want = 0.19 if path.stem.startswith('suara') else 0.26
        x *= min(want / level.max(), 0.97 / np.abs(x).max(), 16.0)
        target = repo / 'game/game/audio/monsters' / monster / path.name
        target.parent.mkdir(parents=True, exist_ok=True)
        soundfile.write(target, x, rate, format='OGG', subtype='VORBIS', compression_level=0.6)
        total += target.stat().st_size
        print('\t"%s/%s": %.2f, # %.1f s' % (monster, path.stem, np.argmax(loudness(x, rate)) / rate, len(x) / rate))
    print('}')
    print('%d bytes' % total, file=sys.stderr)


if __name__ == '__main__':
    main()
