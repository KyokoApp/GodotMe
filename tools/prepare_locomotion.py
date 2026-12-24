"""Curves of Zhao's movement clips, made small and ready for the game.

Reads the Unity package, writes one JSON per clip for
game/tests/convert_zhao_animations.gd. Three changes to the authored data:

* keys a straight line reproduces (0.15 degrees, 0.4 mm) are dropped;
* in the turns, the turn itself moves from the hips to a "turn" curve (0..1 at
  60 per second), so the game can aim it and blend out of it without a spin;
* the unarmed MainCity clips park the sword metres away. It is held in the hand
  instead (and hidden by the game), so blending to an armed clip never throws it.
"""
import argparse
import gzip
import json
import math
import pathlib
import sys
import tempfile
import zlib

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
from tools.convert_unity_curves import convert

# Run_Start, Run_Loop and Run_End of the package equal the installed ones.
CLIPS = """TurnBack Walk_Start Walk_End MainCity_Idle_Loop MainCity_Stand_Idle01_Loop
MainCity_Run_Start MainCity_Run_Loop MainCity_Sprint_Loop MainCity_Run_End_L MainCity_Run_End_R
MainCity_Run_TurnBack MainCity_RunToWalk MainCity_Walk_Start MainCity_Walk_Loop
MainCity_Walk_End_L MainCity_Walk_End_R MainCity_TurnAround_L MainCity_TurnAround_R""".split()
TURNS = {"TurnBack": 180.0, "MainCity_Run_TurnBack": 180.0, "MainCity_TurnAround_L": -90.0, "MainCity_TurnAround_R": 90.0}
HIPS = "Bone_Root/Bip001"
PROP = "Bip001 Prop1"
TOLERANCE = {"rotation": math.sin(math.radians(0.15) / 2), "position": 0.0004, "scale": 0.001}


def product(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return [aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz]


def thin(keys, tolerance, rotation):
    """Douglas-Peucker over time: keep only keys that interpolation misses."""
    if rotation:
        last = None
        for key in keys:
            if last and sum(a * b for a, b in zip(last[1:], key[1:])) < 0:
                key[1:] = [-v for v in key[1:]]
            last = key
    keep = {0, len(keys) - 1}
    spans = [(0, len(keys) - 1)]
    while spans:
        a, b = spans.pop()
        worst, at = tolerance, None
        for i in range(a + 1, b):
            f = (keys[i][0] - keys[a][0]) / (keys[b][0] - keys[a][0])
            miss = max(abs(p + (q - p) * f - v) for p, q, v in zip(keys[a][1:], keys[b][1:], keys[i][1:]))
            if miss > worst:
                worst, at = miss, i
        if at is not None:
            keep.add(at)
            spans += [(a, at), (at, b)]
    if len(keep) == 2 and all(abs(p - q) <= tolerance for p, q in zip(keys[0][1:], keys[-1][1:])):
        keep = {0}
    return [[round(v, 6) for v in keys[i]] for i in sorted(keep)]


def take_turn(hips, total):
    """Split a smooth, one-way turn off the hips; what is left stays in the clip."""
    first = [-v for v in hips[0][1:4]] + [hips[0][4]]
    angles, last = [], 0.0
    for key in hips:
        x, y, z, w = product(key[1:], first)
        angle = math.degrees(2 * math.atan2(y, w))
        while angle - last > 180:
            angle -= 360
        while angle - last < -180:
            angle += 360
        last = angle
        angles.append(angle)
    sign = math.copysign(1.0, total)
    done, share = [], 0.0
    for angle in angles:
        share = max(share, min(1.0, angle * sign / (0.92 * abs(total))))
        done.append(share)
    for _ in range(3):  # round the corners
        done = [sum(done[max(0, i - 3):i + 4]) / len(done[max(0, i - 3):i + 4]) for i in range(len(done))]
    done = [(v - done[0]) / (done[-1] - done[0]) for v in done]
    for key, part in zip(hips, done):
        half = -math.radians(total * part) / 2
        key[1:] = product([0.0, math.sin(half), 0.0, math.cos(half)], key[1:])
    return [round(v, 4) for v in done]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("archive", type=pathlib.Path)
    parser.add_argument("output", type=pathlib.Path)
    parser.add_argument("--clips", nargs="*", default=CLIPS, help="Name, or Name:seconds to keep only its beginning")
    parser.add_argument("--names", type=pathlib.Path, help="paths.json of an earlier run, for clips without spelled-out bones")
    args = parser.parse_args()
    until = {name.partition(":")[0]: float(name.partition(":")[2] or "inf") for name in args.clips}
    args.clips = list(until)
    args.output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        folder = pathlib.Path(folder)
        convert(args.archive, folder, args.clips)
        clips = {name: json.loads(gzip.decompress((folder / (name + ".json.gz")).read_bytes())) for name in args.clips}
    # Most clips name their bones by CRC32 only; Walk_Start spells them out.
    names = {"path_%d" % zlib.crc32(path.encode()): path for clip in clips.values() for path in clip["rotation"] if not path.startswith("path_")}
    if args.names:
        names = json.loads(args.names.read_text()) | names
    held = {}
    for name, clip in clips.items():
        for kind in ("rotation", "position", "scale"):
            clip[kind] = {names.get(path, path): keys for path, keys in clip[kind].items()}
            if name == "Walk_Start":
                held[kind] = {path: [keys[0]] for path, keys in clip[kind].items() if PROP in path}
    for name, clip in clips.items():
        for kind in ("rotation", "position", "scale"):
            clip[kind] = {path: [key for key in keys if key[0] <= until[name]] or keys[:1] for path, keys in clip[kind].items()}
        if name in TURNS:
            clip["turn"] = take_turn(clip["rotation"][HIPS], TURNS[name])
        before = after = 0
        for kind in ("rotation", "position", "scale"):
            if name.startswith("MainCity"):
                clip[kind] = {path: keys for path, keys in clip[kind].items() if PROP not in path} | held[kind]
            for path, keys in clip[kind].items():
                before += len(keys)
                if len(keys) > 1:
                    clip[kind][path] = thin(keys, TOLERANCE[kind], kind == "rotation")
                after += len(clip[kind][path])
        data = json.dumps(clip, separators=(",", ":"), allow_nan=False).encode()
        (args.output / (name + ".json.gz")).write_bytes(gzip.compress(data, 9, mtime=0))
        print(f"{name}: {before} -> {after} keys", flush=True)
    (args.output / "paths.json").write_text(json.dumps(names))


if __name__ == "__main__":
    main()
