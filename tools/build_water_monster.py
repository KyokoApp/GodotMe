"""Build game/game/enemies/WaterMonster.glb from the owner's musuh-phantasm-ringan.zip.

  python tools/build_water_monster.py UNPACKED_DIR OUT.glb     (needs bpy, numpy, pillow)

The FBX keeps the limbs, the cannon and the ring laid out beside the body and has
no clips. Here they are put where they belong, on fifteen bones that
WaterMonster.gd moves. One mesh, one material: the enemy is one draw call.
The eye is the base colour; the water patterns share a small second image.
Second UV: x 1 on the body (it shows the vortex), y 1 on the cannon.
"""
import pathlib
import sys

import bpy  # Must come first: it provides bmesh and mathutils.
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image

SCALE = 0.74
KEEP_TRIANGLES = 0.5
SOURCE = pathlib.Path(sys.argv[1])
OUT = pathlib.Path(sys.argv[2]).resolve()
TEXTURES = SOURCE / 'model/Textures'

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(SOURCE / 'model/Monster_Necalevia_Big_01_Model.fbx'))
source = bpy.data.objects['Body_Big_01']


def turn(axis, degrees):
    return Matrix.Rotation(np.radians(degrees), 4, axis)


def about(pivot, *steps, to=None):
    """Scale and turn a part about `pivot`, then set that pivot down at `to`."""
    m = Matrix.Translation(-Vector(pivot))
    for step in steps:
        m = step @ m
    return Matrix.Translation(Vector(to or pivot)) @ m


def size(x):
    return Matrix.Diagonal((x, x, x, 1.0))


# Blender's axes: Z up, she looks along -Y. Part -> its place on the assembled body.
SHOULDER_L, SHOULDER_R = (0.44, 0, 1.85), (-0.44, 0, 1.85)
ARM_L = about(SHOULDER_L, size(0.72), turn('Y', 38), turn('Z', -14), to=(0.40, 0, 1.80))
ARM_R = about(SHOULDER_R, size(0.72), turn('Y', -38), turn('Z', 14), to=(-0.40, 0, 1.80))
HAND_L, HAND_R = ARM_L @ Vector((1.80, 0, 1.85)), ARM_R @ Vector((-1.80, 0, 1.85))
HEAD = (0, 0, 2.18)
HEAD_AT = about(HEAD, size(1.45), to=(0, 0, 2.24))
PARTS = {
    'BigBody': about((0, 0, 1.3), Matrix.Diagonal((1.12, 1.12, 1.0, 1.0))),
    'BigHead': HEAD_AT, 'BigSphereA': HEAD_AT,
    'BigHand_L': ARM_L, 'BigHand_R': ARM_R,
    'BigSphere_L': about((1.01, 0, 0.67), size(1.75), to=HAND_L),
    'BigSphere_R': about((-1.01, 0, 0.67), size(1.75), to=HAND_R),
    'BigSphere_M': about((0, 0, 0.09), size(1.2)),
    'BigGun_L': about((1.88, 0, 1.46), size(0.62), turn('Z', -90), to=(0.60, 0.12, 1.12)),
    'BigGun_R': about((-2.15, 0, 1.43), size(0.62), turn('Z', 8), to=(-0.72, 0, 1.12)),
    'BigWreath': about((0, 0, 3.3), size(0.50), to=(0, 0.30, 2.42)),
}
# New bone -> (parent, where it turns).
BONES = {
    'Root': (None, (0, 0, 0)), 'Body': ('Root', (0, 0, 1.25)), 'BodyLow': ('Body', (0, 0, 0.85)),
    'BodyTop': ('Body', (0, 0, 1.65)), 'Head': ('BodyTop', (0, 0, 2.24)), 'Halo': ('Head', (0, 0.30, 2.50)),
    'ArmL': ('BodyTop', (0.40, 0, 1.80)), 'ArmR': ('BodyTop', (-0.40, 0, 1.80)),
    'HandL': ('ArmL', tuple(HAND_L)), 'HandR': ('ArmR', tuple(HAND_R)),
    'Gun': ('Body', (0.60, 0.12, 1.12)), 'Shield': ('Body', (-0.72, 0, 1.12)), 'Drop': ('BodyLow', (0, 0, 0.09)),
    'BeadL': ('Head', tuple(HEAD_AT @ Vector((0.3, 0.26, 2.42)))), 'BeadR': ('Head', tuple(HEAD_AT @ Vector((-0.26, 0.1, 2.26)))),
}


def part_of(name):
    base = name.replace('Bone_', '')
    for key in PARTS:
        stem, _, side = key.partition('_')
        letter = base[len(stem):len(stem) + 1]
        if base.startswith(stem) and (letter.isdigit() or letter == 'R' and stem == 'BigWreath') and (not side or base.endswith('_' + side)):
            return key
    raise SystemExit('no place for ' + name)


def bone_of(name, part):
    number = name.split('_')[1].lstrip('BigBodySphereHandGunHeadWreathRootA')[:2]
    if part == 'BigBody':
        return {'01': 'BodyTop', '02': 'BodyTop', '03': 'Body', '04': 'BodyLow', '05': 'BodyLow'}[number]
    if part == 'BigSphereA':
        return 'BeadL' if name.endswith('_L') else 'BeadR'
    return {'BigHead': 'Head', 'BigHand_L': 'ArmL', 'BigHand_R': 'ArmR', 'BigSphere_L': 'HandL', 'BigSphere_R': 'HandR',
            'BigSphere_M': 'Drop', 'BigGun_L': 'Gun', 'BigGun_R': 'Shield', 'BigWreath': 'Halo'}[part]


mesh = source.data
names = {g.index: g.name for g in source.vertex_groups}
place = [None] * len(mesh.vertices)
weights = [None] * len(mesh.vertices)
for vertex in mesh.vertices:
    loads = [(g.weight, names[g.group]) for g in vertex.groups if g.weight > 0.0001]
    place[vertex.index] = part_of(max(loads)[1])
    shares = {}
    for weight, name in loads:
        bone = bone_of(name, part_of(name))
        shares[bone] = shares.get(bone, 0.0) + weight
    total = sum(shares.values())
    weights[vertex.index] = {b: w / total for b, w in shares.items()}

body = bpy.data.objects.new('WaterMonster', bpy.data.meshes.new('WaterMonster'))
bpy.context.scene.collection.objects.link(body)
bm = bmesh.new()
uv = bm.loops.layers.uv.new('UVMap')
mark = bm.loops.layers.uv.new('Part')
deform = bm.verts.layers.deform.verify()
order = list(BONES)
for bone in order:
    body.vertex_groups.new(name=bone)
points = []
for vertex in mesh.vertices:
    at = PARTS[place[vertex.index]] @ (source.matrix_world @ vertex.co)
    new = bm.verts.new(at * SCALE)
    for bone, weight in weights[vertex.index].items():
        new[deform][order.index(bone)] = weight
    points.append(new)
old_uv = mesh.uv_layers['UV0'].data
for polygon in mesh.polygons:
    try:
        face = bm.faces.new([points[i] for i in polygon.vertices])
    except ValueError:
        continue
    face.smooth = True
    for loop, index in zip(face.loops, polygon.loop_indices):
        loop[uv].uv = old_uv[index].uv
        part = place[mesh.loops[index].vertex_index]
        loop[mark].uv = (float(part == 'BigBody'), 1.0 - float(part == 'BigGun_L'))  # glTF turns V over.
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(body.data)
bm.free()

bpy.context.view_layer.objects.active = body
thin = body.modifiers.new('thin', 'DECIMATE')
thin.ratio = KEEP_TRIANGLES
bpy.ops.object.modifier_apply(modifier='thin')
bpy.ops.object.select_all(action='DESELECT')
for other in list(bpy.data.objects):
    if other != body:
        bpy.data.objects.remove(other)

armature = bpy.data.objects.new('Rig', bpy.data.armatures.new('Rig'))
bpy.context.scene.collection.objects.link(armature)
bpy.context.view_layer.objects.active = armature
bpy.ops.object.mode_set(mode='EDIT')
for bone, (parent, at) in BONES.items():
    edit = armature.data.edit_bones.new(bone)
    edit.head = Vector(at) * SCALE
    edit.tail = edit.head + Vector((0, 0, 0.1))  # Straight up: the bones keep the game's axes.
    if parent:
        edit.parent = armature.data.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
body.parent = armature
body.modifiers.new('rig', 'ARMATURE').object = armature

# Eye, and one image with veins (red), blobs (green) and waves (blue).
work = OUT.parent
eye = Image.open(TEXTURES / 'Monster_Necalevia_Big_01_Tex_Diffuse.png').convert('RGBA')
eye.save('/tmp/water_eye.png', optimize=True)
veins = Image.open(TEXTURES / 'Monster_Necalevia_Common_Tex_Detail.png').convert('RGB').split()[0].resize((256, 256), Image.LANCZOS)
blobs = Image.open(TEXTURES / 'Monster_Necalevia_Common_Tex_Pattern.png').convert('RGB').split()[1].resize((256, 256), Image.LANCZOS)
waves = Image.open(TEXTURES / 'Eff_Water_LargeWaves_Normal.png').convert('RGB').split()[0].resize((256, 256), Image.BICUBIC)
waves = waves.point(lambda v: max(0, min(255, int((v - 77) * 2.6))))
Image.merge('RGB', (veins, blobs, waves)).save('/tmp/water_map.png', optimize=True)
material = bpy.data.materials.new('Water')
material.use_nodes = True
nodes, links = material.node_tree.nodes, material.node_tree.links
shade = nodes['Principled BSDF']
for path, socket, output in [('/tmp/water_eye.png', 'Base Color', 'Color'), ('/tmp/water_map.png', 'Emission Color', 'Color')]:
    node = nodes.new('ShaderNodeTexImage')
    node.image = bpy.data.images.load(path)
    links.new(node.outputs[output], shade.inputs[socket])
    if socket == 'Base Color':
        links.new(node.outputs['Alpha'], shade.inputs['Alpha'])
shade.inputs['Emission Strength'].default_value = 1.0
body.data.materials.append(material)

bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format='GLB', export_animations=False, export_yup=True, export_tangents=False)
body.data.calc_loop_triangles()
print('vertices', len(body.data.vertices), 'triangles', len(body.data.loop_triangles), 'bytes', OUT.stat().st_size)
