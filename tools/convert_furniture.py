#!/usr/bin/env python3
"""Convert the Fantasy Props glTF exports (perabotan-shop.zip) to single-file
GLBs the game can load from its packs.

If the kit's trim PNGs (T_Trim_Furniture_*, T_Trim_Props_*, T_Trim_Metal_*)
sit next to the .gltf files or in ../Textures, they are embedded. Without
them each material keeps a flat tint of its own (wood for furniture trim,
grey for metal) so the piece still reads; re-running this once the PNGs are
unpacked swaps the real artwork in with no other change.

Usage: convert_furniture.py <folder-with-Exports/glTF> <out-dir> [piece ...]
With no piece list every .gltf in the folder is converted."""
import json
import os
import struct
import sys

TINTS = [
    ('metal', [0.48, 0.49, 0.53, 1.0], 0.85, 0.45),
    ('furniture', [0.40, 0.28, 0.17, 1.0], 0.0, 0.85),
    ('props', [0.48, 0.35, 0.21, 1.0], 0.0, 0.9),
]


def find_png(name, folders):
    for f in folders:
        p = os.path.join(f, name)
        if os.path.isfile(p):
            return p
    return None


def convert(gltf_path, out_path, folders):
    folder = os.path.dirname(gltf_path)
    g = json.load(open(gltf_path))
    bin_uri = g['buffers'][0].get('uri', '')
    data = bytearray(open(os.path.join(folder, bin_uri), 'rb').read()) if bin_uri else bytearray()
    while len(data) % 4:
        data.append(0)
    embedded = len(g.get('images', [])) > 0 and all(
        find_png(im.get('uri', ''), folders) for im in g.get('images', []))
    if embedded:
        for im in g['images']:
            raw = open(find_png(im['uri'], folders), 'rb').read()
            off = len(data)
            data += raw
            while len(data) % 4:
                data.append(0)
            im.pop('uri', None)
            im['bufferView'] = len(g['bufferViews'])
            g['bufferViews'].append({'buffer': 0, 'byteOffset': off, 'byteLength': len(raw)})
            im['mimeType'] = 'image/png'
        g['buffers'][0].pop('uri', None)
    else:
        g['buffers'][0].pop('uri', None)
        for m in g.get('materials', []):
            pbr = m.setdefault('pbrMetallicRoughness', {})
            pbr.pop('baseColorTexture', None)
            pbr.pop('metallicRoughnessTexture', None)
            m.pop('normalTexture', None)
            name = m.get('name', '').lower()
            for key, tint, metal, rough in TINTS:
                if key in name:
                    pbr['baseColorFactor'] = tint
                    pbr.setdefault('metallicFactor', metal)
                    pbr.setdefault('roughnessFactor', rough)
                    break
        g.pop('images', None)
        g.pop('textures', None)
    g['buffers'][0]['byteLength'] = len(data)
    js = json.dumps(g, separators=(',', ':')).encode()
    js += b' ' * ((4 - len(js) % 4) % 4)
    blob = bytearray(data)
    blob += b'\x00' * ((4 - len(blob) % 4) % 4)
    out = bytearray()
    out += struct.pack('<4sII', b'glTF', 2, 12 + 8 + len(js) + 8 + len(blob))
    out += struct.pack('<I4s', len(js), b'JSON') + js
    out += struct.pack('<I4s', len(blob), b'BIN\x00') + blob
    with open(out_path, 'wb') as f:
        f.write(bytes(out))
    print(('textured ' if embedded else 'tinted   ') + os.path.basename(out_path) + ' %d B' % len(out))


def main():
    src, out_dir = sys.argv[1], sys.argv[2]
    pieces = sys.argv[3:]
    gltf_dir = os.path.join(src, 'Exports', 'glTF')
    if not os.path.isdir(gltf_dir):
        gltf_dir = src
    folders = [gltf_dir, os.path.join(src, 'Exports', 'Textures'),
               os.path.join(src, 'Textures'), 'google_drive/trim-textures-shop']
    os.makedirs(out_dir, exist_ok=True)
    names = pieces or sorted(f[:-5] for f in os.listdir(gltf_dir) if f.endswith('.gltf'))
    for name in names:
        convert(os.path.join(gltf_dir, name + '.gltf'),
                os.path.join(out_dir, name.lower() + '.glb'), folders)


if __name__ == '__main__':
    main()
