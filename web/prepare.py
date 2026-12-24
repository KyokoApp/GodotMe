"""Create an isolated web project, leaving the Android game/plugin untouched."""
import pathlib, shutil, sys
root = pathlib.Path(__file__).resolve().parent.parent
out = pathlib.Path(sys.argv[1]).resolve()
if out.exists():
    shutil.rmtree(out)
shutil.copytree(root / 'game', out, ignore=shutil.ignore_patterns('.godot', '*.import', '*.uid'))
shutil.rmtree(out / 'addons', ignore_errors=True)
shutil.copy2(root / 'web/EffekseerSkill.gd', out / 'game/characters/EffekseerSkill.gd')
(out / 'export_presets.cfg').write_text('''[preset.0]
name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="*.gd,*.tscn,*.tres,*.res,*.gdshader,*.gdshaderinc,*.glb,*.fbx,*.png,*.wav,*.ogg,*.woff2,*.ttf,*.txt,*.json"
exclude_filter=""
export_path=""

[preset.0.options]
variant/extensions_support=false
variant/thread_support=false
html/export_icon=false
''')
