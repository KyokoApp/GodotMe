"""Generate deterministic, original mono PCM magic sounds (no sample library).

Charge: airy rising shimmer, 0.25 s. Release: soft attack, low body, airy
falling tail, 0.52 s. Both are click-faded and peak-limited with headroom.
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path('game/game/audio/sfx')
OUT.mkdir(parents=True, exist_ok=True)


def render(name, duration, fn):
    rng = random.Random(1729)
    phase = 0.0
    filtered = 0.0
    samples = []
    for n in range(round(duration * RATE)):
        t = n / RATE
        u = t / duration
        frequency, tonal, noise_level, amp = fn(t, u)
        phase += 2 * math.pi * frequency / RATE
        filtered += 0.14 * (rng.uniform(-1, 1) - filtered)
        edge = min(1.0, t / 0.012, (duration - t) / 0.035)
        sample = max(-0.8, min(0.8, amp * edge * (tonal * (math.sin(phase) + 0.22 * math.sin(phase * 2.01)) + noise_level * filtered)))
        samples.append(round(sample * 32767))
    with wave.open(str(OUT / (name + '.wav')), 'wb') as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        wav.writeframes(struct.pack('<%dh' % len(samples), *samples))
    print(name, 'duration', duration, 'peak', max(abs(x) for x in samples) / 32767)


render('magic_charge', 0.25, lambda t, u: (330 + 250 * u * u, 0.35, 0.8, 0.32 * (0.25 + 0.75 * u)))
render('magic_release', 0.52, lambda t, u: (610 * math.exp(-t * 3.1) + 120, 0.60, 1.3, 0.42 * math.exp(-t * 6.2)))
# Ground impact: seeded noise transient layered with a low falling body and tail.
render('fire_impact', 0.68, lambda t, u: (120 * math.exp(-t * 9) + 55, 0.9, 1.9, 0.48 * math.exp(-t * 7)))
