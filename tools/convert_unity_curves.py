"""Extract Unity YAML transform keyframes to compact gzip JSON, streaming per clip.

This is an intermediate interchange file, not a completed Godot animation.
Unity paths, quaternion components, and sample times are preserved unchanged;
coordinate-system conversion must be validated against the imported rig.
"""
import argparse
import gzip
import io
import json
import math
import pathlib
import re
import zipfile

PREFIX = 'Avatar_Female_Size00_XiaoZhao_Ani_'
VALUE = re.compile(r'^        value: \{x: ([^,]+), y: ([^,]+), z: ([^,}]+)(?:, w: ([^}]+))?\}')


def extract(stream):
    section = None
    keys = []
    current_time = None
    result = {'rotation': {}, 'position': {}, 'scale': {}}
    for line in stream:
        if line.startswith('  m_'):
            section = {'  m_RotationCurves:': 'rotation', '  m_PositionCurves:': 'position', '  m_ScaleCurves:': 'scale'}.get(line.rstrip())
            keys = []
        elif section and line.startswith('        time: '):
            current_time = float(line[14:])
        elif section and line.startswith('        value: '):
            m = VALUE.match(line)
            if not m or current_time is None:
                raise ValueError('Invalid transform key: ' + line[:200])
            vals = [float(x) for x in m.groups() if x is not None]
            if len(vals) != (4 if section == 'rotation' else 3) or not all(math.isfinite(x) for x in [current_time, *vals]):
                raise ValueError('Invalid key dimensions or non-finite values')
            keys.append([current_time, *vals])
            current_time = None
        elif section and line.startswith('    path: '):
            path = line[10:].strip()
            if path in result[section]:
                raise ValueError('Duplicate transform curve: ' + path)
            if keys:
                result[section][path] = keys
            keys = []
    if not result['rotation']:
        raise ValueError('No rotation curves found')
    return result


def convert(source, out, selected=None):
    out.mkdir(parents=True, exist_ok=True)
    selected = set(selected or [])
    with zipfile.ZipFile(source) as archive:
        clips = [i for i in archive.infolist() if i.filename.endswith('.anim')]
        if not clips:
            raise ValueError('Archive contains no .anim files')
        found = set()
        for info in clips:
            name = pathlib.PurePosixPath(info.filename).name.removesuffix('.anim')
            if not name.startswith(PREFIX):
                raise ValueError('Unexpected clip name: ' + name)
            name = name.removeprefix(PREFIX)
            if selected and name not in selected:
                continue
            found.add(name)
            path = out / (name + '.json.gz')
            if path.exists():
                raise ValueError('Duplicate clip: ' + name)
            with archive.open(info) as raw, io.TextIOWrapper(raw, encoding='utf-8-sig') as text:
                clip = extract(text)
            encoded = json.dumps(clip, separators=(',', ':'), allow_nan=False).encode()
            path.write_bytes(gzip.compress(encoded, compresslevel=9, mtime=0))
            print(name, len(encoded), path.stat().st_size, flush=True)
        missing = selected - found
        if missing:
            raise ValueError('Requested clips missing from archive: ' + ', '.join(sorted(missing)))

if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('archive', type=pathlib.Path)
    p.add_argument('output', type=pathlib.Path)
    p.add_argument('--clip', action='append', default=[], help='extract only this clip name; repeatable')
    args = p.parse_args()
    convert(args.archive, args.output, args.clip)
