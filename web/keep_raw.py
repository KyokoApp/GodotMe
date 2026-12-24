"""Keep runtime-decoded sources in the web pack, not just imported remaps."""
import pathlib, sys
root = pathlib.Path(sys.argv[1])
for p in root.rglob('*.import'):
    source = pathlib.Path(str(p)[:-len('.import')])
    if source.suffix.lower() in {'.png', '.fbx', '.glb', '.wav', '.ogg', '.woff2', '.ttf'}:
        p.write_text('[remap]\nimporter="keep"\n')
