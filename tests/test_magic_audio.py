"""Basic integrity and click/headroom checks, not a substitute for listening."""
import math
from pathlib import Path
import struct
import unittest
import wave


class MagicAudioTest(unittest.TestCase):
    def test_pcm_format_fades_and_headroom(self):
        for name, duration in [('magic_charge', .25), ('magic_release', .52), ('fire_impact', .68)]:
            path = Path('game/game/audio/sfx') / (name + '.wav')
            with wave.open(str(path), 'rb') as wav:
                self.assertEqual((wav.getnchannels(), wav.getsampwidth(), wav.getframerate()), (1, 2, 22050))
                self.assertAlmostEqual(wav.getnframes() / wav.getframerate(), duration, places=3)
                samples = struct.unpack('<%dh' % wav.getnframes(), wav.readframes(wav.getnframes()))
            peak = max(map(abs, samples))
            rms = math.sqrt(sum(x*x for x in samples) / len(samples))
            self.assertGreater(rms, 100)
            self.assertLess(peak, 0.8 * 32767)
            self.assertLess(abs(samples[0]), 10)
            self.assertLess(abs(samples[-1]), 100)


if __name__ == '__main__':
    unittest.main()
