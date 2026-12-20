"""Package the user-provided Quaternius base glTFs as self-contained GLBs."""
import json, struct, sys, zipfile
from pathlib import Path

z = zipfile.ZipFile(sys.argv[1])
base = 'Universal Base Characters[Standard]/Base Characters/Godot - UE/'
out = Path('game/game/characters/skins')
out.mkdir(parents=True, exist_ok=True)
for gender in ('Male', 'Female'):
    name = f'Superhero_{gender}_FullBody'
    doc = json.loads(z.read(base + name + '.gltf'))
    binary = bytearray(z.read(base + name + '.bin'))
    doc['buffers'][0].pop('uri', None)
    for image in doc['images']:
        # Two published glTFs refer to non-existent *_png.png normal maps.
        uri = image.pop('uri')
        try:
            image_data = z.read(base + uri)
        except KeyError:
            image_data = z.read(base + uri.replace('_png.png', '.png'))
        binary.extend(b'\0' * (-len(binary) % 4))
        image['bufferView'] = len(doc['bufferViews'])
        doc['bufferViews'].append({'buffer': 0, 'byteOffset': len(binary), 'byteLength': len(image_data)})
        binary.extend(image_data)
    binary.extend(b'\0' * (-len(binary) % 4))
    doc['buffers'][0]['byteLength'] = len(binary)
    data = json.dumps(doc, separators=(',', ':')).encode()
    data += b' ' * (-len(data) % 4)
    result = struct.pack('<4sII', b'glTF', 2, 28 + len(data) + len(binary))
    result += struct.pack('<I4s', len(data), b'JSON') + data
    result += struct.pack('<I4s', len(binary), b'BIN\0') + binary
    (out / (gender.lower() + '.glb')).write_bytes(result)
    print(gender, len(result))
(out / 'LICENSE.txt').write_bytes(z.read('Universal Base Characters[Standard]/License_Standard.txt'))
