"""Merge Quaternius UAL GLB animations for an identical named skeleton.

Usage: python3 tools/merge_ual_animations.py BASE.glb ANIMATIONS.glb OUTPUT.glb
Keeps BASE's mannequin/materials and copies unique clips from ANIMATIONS.
"""
import copy
import json
import struct
import sys
from pathlib import Path


def read_glb(path):
    data = Path(path).read_bytes()
    magic, version, size = struct.unpack_from('<4sII', data)
    assert (magic, version, size) == (b'glTF', 2, len(data))
    length, kind = struct.unpack_from('<I4s', data, 12)
    assert kind == b'JSON'
    obj = json.loads(data[20:20 + length])
    bsize, bkind = struct.unpack_from('<I4s', data, 20 + length)
    assert bkind == b'BIN\0'
    return obj, data[28 + length:28 + length + bsize]


def merge(base_path, source_path, out_path):
    base, binary = read_glb(base_path)
    source, extra = read_glb(source_path)
    assert len(base['buffers']) == len(source['buffers']) == 1
    assert not base.get('extensionsUsed') and not source.get('extensionsUsed')
    names = {node['name']: i for i, node in enumerate(base['nodes'])}
    assert len(names) == len(base['nodes'])
    assert len({node['name'] for node in source['nodes']}) == len(source['nodes'])
    source_indices = {}
    for i, node in enumerate(source['nodes']):
        if node['name'] in names:
            dest = base['nodes'][names[node['name']]]
            assert all(node.get(k) == dest.get(k) for k in ('translation', 'rotation', 'scale', 'matrix')), node['name']
            source_indices[i] = names[node['name']]
    assert {source_indices[i] for i in source['skins'][0]['joints']} == set(base['skins'][0]['joints'])
    offset = len(binary)
    assert offset % 4 == 0
    view_offset = len(base['bufferViews'])
    accessor_offset = len(base['accessors'])
    for view in source['bufferViews']:
        assert view['buffer'] == 0
        view = copy.deepcopy(view)
        view['byteOffset'] = view.get('byteOffset', 0) + offset
        base['bufferViews'].append(view)
    for accessor in source['accessors']:
        assert 'sparse' not in accessor and 'bufferView' in accessor
        accessor = copy.deepcopy(accessor)
        accessor['bufferView'] += view_offset
        base['accessors'].append(accessor)
    existing = {clip['name'] for clip in base['animations']}
    for clip in source['animations']:
        if clip['name'] in existing:
            continue
        clip = copy.deepcopy(clip)
        for sampler in clip['samplers']:
            sampler['input'] += accessor_offset
            sampler['output'] += accessor_offset
        for channel in clip['channels']:
            channel['target']['node'] = source_indices[channel['target']['node']]
        base['animations'].append(clip)
    binary += extra
    base['buffers'][0]['byteLength'] = len(binary)
    payload = json.dumps(base, separators=(',', ':')).encode('utf-8')
    payload += b' ' * (-len(payload) % 4)
    binary += b'\0' * (-len(binary) % 4)
    result = (struct.pack('<4sII', b'glTF', 2, 28 + len(payload) + len(binary))
              + struct.pack('<I4s', len(payload), b'JSON') + payload
              + struct.pack('<I4s', len(binary), b'BIN\0') + binary)
    Path(out_path).write_bytes(result)
    print(f"Wrote {len(base['animations'])} clips, {len(result)} bytes")


if __name__ == '__main__':
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    merge(*sys.argv[1:])
