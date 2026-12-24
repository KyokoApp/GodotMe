"""Water sounds of WaterMonster: python tools/build_water_sounds.py UNPACKED_DIR OUT_DIR  (numpy, scipy, soundfile)

The package holds two sounds (appear and die, copied unchanged). The attacks and
the hits are made here: water is heard as many small bubbles, each a short sine
that rises while it dies away, over band-limited noise for the spray.
Prints the loudest moment of each file for MonsterSounds.PEAKS.
"""
import pathlib
import shutil
import sys

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

RATE = 44100
rng = np.random.default_rng(7)


def silence(seconds):
    return np.zeros(int(seconds * RATE))


def add(track, sound, at, gain=1.0):
    start = int(at * RATE)
    end = min(len(track), start + len(sound))
    track[start:end] += sound[:end - start] * gain


def bubble(pitch, seconds, rise=1.6):
    t = np.arange(int(seconds * RATE)) / RATE
    f = pitch * (1.0 + (rise - 1.0) * (t / seconds) ** 1.5)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 5.0 / seconds) * np.minimum(1.0, t * 700)


def spray(seconds, low, high, attack, fall):
    t = np.arange(int(seconds * RATE)) / RATE
    noise = sosfilt(butter(2, [low, high], 'band', fs=RATE, output='sos'), rng.normal(size=len(t)))
    slow = sosfilt(butter(1, 30, 'low', fs=RATE, output='sos'), rng.normal(size=len(t)))
    noise *= 1.0 + 0.5 * slow / (abs(slow).max() + 1e-9)
    noise /= abs(noise).max()
    return noise * np.minimum(1.0, t / attack) * np.exp(-np.maximum(0.0, t - attack) / fall)


def drops(track, count, start, end, pitch, gain, bias=1.0):
    for _ in range(count):
        at = start + (end - start) * rng.random() ** bias
        add(track, bubble(rng.uniform(*pitch), rng.uniform(0.025, 0.09), rng.uniform(1.2, 2.2)), at, gain * rng.uniform(0.3, 1.0))


def shot(k):
    x = silence(0.45)
    add(x, bubble(300 * k, 0.16, 2.6), 0.0, 1.0)
    add(x, bubble(520 * k, 0.09, 1.9), 0.07, 0.5)
    add(x, spray(0.3, 900, 5000, 0.01, 0.06), 0.02, 0.28)
    drops(x, 7, 0.08, 0.32, (700, 1900), 0.18)
    return x


def pop(k):
    x = silence(0.65)
    add(x, spray(0.6, 500 * k, 7500, 0.004, 0.09), 0.0, 0.9)
    add(x, bubble(240 * k, 0.12, 0.6), 0.0, 0.6)
    drops(x, 26, 0.03, 0.5, (600, 2400), 0.28, 1.6)
    return x


def slap(k):  # Her blade in the water of its body.
    x = silence(0.5)
    add(x, spray(0.4, 350 * k, 4200, 0.003, 0.055), 0.0, 1.0)
    add(x, bubble(150 * k, 0.14, 0.7), 0.0, 0.9)
    drops(x, 14, 0.04, 0.36, (450, 1500), 0.32, 1.4)
    return x


def jet():
    x = silence(2.45)
    t = np.arange(len(x)) / RATE
    x += spray(2.45, 700, 6500, 0.12, 50.0) * 0.55 + spray(2.45, 160, 700, 0.18, 50.0) * 0.5
    drops(x, 150, 0.05, 2.25, (350, 1700), 0.22)
    return x * np.clip((2.4 - t) / 0.3, 0.0, 1.0) ** 1.5


def big_shot():
    x = silence(0.7)
    add(x, bubble(120, 0.32, 2.7), 0.0, 1.0)
    add(x, bubble(210, 0.2, 2.2), 0.05, 0.6)
    add(x, spray(0.6, 300, 3500, 0.03, 0.14), 0.02, 0.45)
    drops(x, 14, 0.12, 0.5, (400, 1300), 0.22)
    return x


def blast():
    x = silence(1.5)
    add(x, spray(1.4, 90, 900, 0.004, 0.16), 0.0, 1.0)
    add(x, spray(1.4, 700, 9000, 0.012, 0.28), 0.0, 0.8)
    add(x, bubble(75, 0.4, 0.55), 0.0, 1.1)
    drops(x, 80, 0.08, 1.3, (400, 2300), 0.26, 1.7)
    return x


def wave():
    x = silence(1.2)
    add(x, spray(1.1, 180, 2600, 0.13, 0.24), 0.0, 1.0)
    add(x, spray(1.0, 2000, 8000, 0.18, 0.2), 0.03, 0.35)
    add(x, bubble(105, 0.3, 1.8), 0.02, 0.7)
    drops(x, 34, 0.2, 1.0, (450, 1700), 0.22, 1.3)
    return x


def gather(seconds, top):  # Water drawn together: the bubbles come faster and higher.
    x = silence(seconds + 0.1)
    at = 0.0
    while at < seconds - 0.04:
        s = at / seconds
        add(x, bubble(rng.uniform(0.85, 1.15) * (190 + top * s ** 1.4), 0.085, 1.7), at, 0.35 + 0.65 * s)
        at += 0.085 - 0.05 * s
    add(x, spray(seconds, 400, 2600, seconds * 0.9, 0.03), 0.0, 0.25)
    return x


def loudness(x, rate):  # Over 20 ms.
    n = int(rate * 0.02)
    return np.sqrt(np.convolve(x ** 2, np.ones(n) / n, 'same'))


def main():
    package, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for name in ('necalevia-select', 'necalevia-die'):
        shutil.copy(package / 'suara' / (name + '.ogg'), out)
    made = {'air_tembak_v1': shot(1.0), 'air_tembak_v2': shot(1.13), 'air_tembak_v3': shot(0.9),
            'air_pecah_v1': pop(1.0), 'air_pecah_v2': pop(1.25), 'air_kena_v1': slap(1.0), 'air_kena_v2': slap(1.2), 'air_kena_v3': slap(0.85),
            'air_semburan': jet(), 'air_bola_besar': big_shot(), 'air_ledakan': blast(), 'air_gelombang': wave(),
            'air_ancang': gather(0.7, 420), 'air_marah': gather(1.0, 800)}
    for name, x in made.items():
        x = np.tanh(x / abs(x).max() * 1.4)
        x[-300:] *= np.linspace(1.0, 0.0, 300)
        x *= min(0.9 / abs(x).max(), 10 ** (-9.5 / 20) / loudness(x, RATE).max())  # As loud as the other monsters.
        sf.write(out / (name + '.ogg'), x.astype('float32'), RATE, format='OGG', subtype='VORBIS')
    for path in sorted(out.glob('*.ogg')):
        x, rate = sf.read(path)
        x = x.mean(1) if x.ndim > 1 else x
        level = loudness(x, rate)
        print('\t"%s/%s": %.2f,  # %.2f s, %.1f dB, %d bytes' % (out.name, path.stem, level.argmax() / rate, len(x) / rate, 20 * np.log10(level.max()), path.stat().st_size))


main()
