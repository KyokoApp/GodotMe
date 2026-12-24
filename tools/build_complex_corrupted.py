"""Build game/game/enemies/ComplexCorrupted.glb from the owner's Unity package.

  python tools/build_complex_corrupted.py UNPACKED_DIR OUT.glb     (needs bpy, numpy, pillow)

One mesh, one material and one texture atlas, so the enemy is one draw call.
Eight clips: six authored ones, trimmed and with redundant keys removed. The package
has no walk clip and its idle is a one-frame additive offset, so Idle and Walk
are generated here from the authored standing pose (feet planted with IK).
Everything is in the armature's own space: Y up, facing +Z, metres after SCALE.
"""
import io
import json
import pathlib
import re
import struct
import sys
import zlib

import bpy  # Must come first: it provides bmesh and mathutils.
import bmesh
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from PIL import Image

SCALE = 0.21
KEEP_TRIANGLES = 0.45
# The straight-bound tail needs every ring to bend; the torso and arms most of them.
KEEP_MORE = {'ComplexCorrupted_Body_03': 1.0, 'ComplexCorrupted_Body_02': 0.6}
FPS = 30
CELL = 768
MAPS = ['Body_01', 'Body_02', 'Body_03', 'Body_04', 'Leg', 'Weapon']
WALK_SPEED = 1.5   # m/s; ComplexCorrupted.gd scales playback from this.
WALK_TIME = 0.72
IDLE_TIME = 3.2
UP = Vector((0, 1, 0))


# ------------------------------------------------------------------ clips ----
def read_clip(path):
    section, out, times, values, now = None, {'r': {}, 'p': {}, 's': {}}, [], [], 0.0
    for line in open(path):
        if line.startswith('  m_'):
            section = {'  m_RotationCurves:': 'r', '  m_PositionCurves:': 'p', '  m_ScaleCurves:': 's'}.get(line.rstrip())
            times, values = [], []
        elif section and line.startswith('        time: '):
            now = float(line[14:])
        elif section and line.startswith('        value: {'):
            times.append(now)
            values.append([float(x) for x in re.findall(r'[xyzw]: ([^,}]+)', line)])
        elif section and line.startswith('    path: path_'):
            out[section][int(line.split('path_')[1])] = (np.array(times), np.array(values))
            times, values = [], []
    return out


def at(curve, time):
    times, values = curve
    i = int(np.searchsorted(times, time))
    if i <= 0:
        return values[0]
    if i >= len(times):
        return values[-1]
    a, b = values[i - 1], values[i]
    if len(a) == 4 and np.dot(a, b) < 0:
        b = -b
    v = a + (b - a) * (time - times[i - 1]) / (times[i] - times[i - 1])
    return v / np.linalg.norm(v) if len(a) == 4 else v


class Rig:
    def __init__(self, armature):
        self.names = [b.name for b in armature.data.bones]
        self.parent = {b.name: b.parent.name if b.parent else None for b in armature.data.bones}
        self.bind = {b.name: b.matrix_local.copy() for b in armature.data.bones}
        self.rest = {n: self.bind[p].inverted() @ self.bind[n] if p else self.bind[n].copy() for n, p in self.parent.items()}
        self.hashes = {}
        for name in self.names:
            chain, at_bone = [], name
            while at_bone:
                chain.append(at_bone)
                at_bone = self.parent[at_bone]
            self.hashes[zlib.crc32('/'.join(chain[::-1][1:]).encode())] = name

    # Unity is left handed: mirror X.
    def sample(self, clip, time):
        pose = {n: self.rest[n].copy() for n in self.names}
        for key, name in self.hashes.items():
            if key in clip['r']:
                q = at(clip['r'][key], time)
                p = at(clip['p'][key], time)
                s = at(clip['s'][key], time)
                pose[name] = Matrix.LocRotScale(Vector((-p[0], p[1], p[2])), Quaternion((q[3], q[0], -q[1], -q[2])), Vector([float(x) for x in s]))
        return pose

    def world(self, pose):
        out = {}
        for n in self.names:   # Blender lists parents first.
            p = self.parent[n]
            out[n] = out[p] @ pose[n] if p else pose[n].copy()
        return out

    def turn(self, pose, bone, axis, angle, shift=None):
        """Rotate a bone about its own joint; the axis is in armature space."""
        w = self.world(pose)
        joint = w[bone].translation.copy()
        w[bone] = Matrix.Translation(joint + (shift or Vector())) @ Matrix.Rotation(angle, 4, axis) @ Matrix.Translation(-joint) @ w[bone]
        p = self.parent[bone]
        pose[bone] = w[p].inverted() @ w[bone] if p else w[bone]


def blend(a, b, f):
    out = {}
    for n in a:
        la, qa, sa = a[n].decompose()
        lb, qb, sb = b[n].decompose()
        out[n] = Matrix.LocRotScale(la.lerp(lb, f), qa.slerp(qb, f), sa.lerp(sb, f))
    return out


def smooth(x):
    x = min(max(x, 0.0), 1.0)
    return x * x * (3 - 2 * x)


def through(points, t):
    for (t0, v0), (t1, v1) in zip(points, points[1:]):
        if t <= t1:
            return v0 + (v1 - v0) * smooth((t - t0) / (t1 - t0))
    return points[-1][1]


def plant(rig, pose, side, leg, target):
    """Put a foot on target: yaw the leg, then solve three hinges in its plane."""
    root, hip, knee, shin, ankle, foot = [f'Ctr_{side}_Leg_{leg}_01'] + [f'Skn_{side}_Leg_{leg}{i:02d}' for i in (1, 2, 3, 4, 5)]
    for _ in range(2):
        w = rig.world(pose)
        o, f = w[root].translation, w[foot].translation
        a, b = f - o, target - o
        rig.turn(pose, root, UP, np.arctan2(b.x, b.z) - np.arctan2(a.x, a.z))
    w = rig.world(pose)
    out = w[foot].translation - w[root].translation
    out.y = 0
    axis = UP.cross(out.normalized())
    foot_before = w[foot].to_quaternion()
    for _ in range(30):
        w = rig.world(pose)
        f = w[foot].translation
        miss = Vector(target) - f
        if miss.length < 0.004:
            break
        flat = out.normalized()
        moves = [axis.cross(f - w[j].translation) for j in (hip, knee, shin)]
        jac = np.array([[m.dot(flat) for m in moves], [m.y for m in moves]])
        step = np.linalg.lstsq(jac, np.array([miss.dot(flat), miss.y]), rcond=0.02)[0]
        for joint, angle in zip((hip, knee, shin), step):
            rig.turn(pose, joint, axis, float(np.clip(angle, -0.3, 0.3)))
    w = rig.world(pose)
    d = foot_before @ w[foot].to_quaternion().inverted()
    if d.angle > 1e-4:   # Soles stay flat; the ankle takes the difference.
        rig.turn(pose, ankle, d.axis, d.angle)
    return (rig.world(pose)[foot].translation - Vector(target)).length


LEGS = [(s, l) for s in 'LR' for l in 'ABC']


def sway(rig, pose, phase, amount):
    side = Vector((1, 0, 0))
    for i in range(2, 13):
        rig.turn(pose, f'Skn_Tail_{i:02d}', side if i % 2 else UP, amount * 0.02 * np.sin(phase - i * 0.35))
    rig.turn(pose, 'Skn_L_Arm_01', side, amount * 0.05 * np.sin(phase + 0.6))
    rig.turn(pose, 'Skn_R_Arm_01', side, amount * 0.05 * np.sin(phase + 2.4))


def make_idle(rig, stand):
    feet = {k: rig.world(stand)[f'Skn_{k[0]}_Leg_{k[1]}05'].translation.copy() for k in LEGS}
    frames = []
    for i in range(int(IDLE_TIME * FPS) + 1):
        phase = 2 * np.pi * i / int(IDLE_TIME * FPS)
        pose = {n: m.copy() for n, m in stand.items()}
        rig.turn(pose, 'Ctr_Body_Base', Vector((1, 0, 0)), 0.012 * np.sin(phase + 1), Vector((0.05 * np.sin(phase), 0.16 * np.sin(phase) - 0.1, 0)))
        rig.turn(pose, 'Ctr_Body_Spine', UP, 0.05 * np.sin(phase))
        sway(rig, pose, phase, 1.4)
        for leg in LEGS:
            plant(rig, pose, *leg, feet[leg])
        frames.append(pose)
    return frames


def make_walk(rig, stand):
    """Tripod gait: L-A, L-C, R-B move together, then the other three."""
    feet = {k: rig.world(stand)[f'Skn_{k[0]}_Leg_{k[1]}05'].translation.copy() for k in LEGS}
    stride = WALK_SPEED / SCALE * WALK_TIME * 0.5
    count = int(round(WALK_TIME * FPS))
    frames, worst = [], 0.0
    for i in range(count + 1):
        u = i / count
        phase = 2 * np.pi * u
        pose = {n: m.copy() for n, m in stand.items()}
        rig.turn(pose, 'Ctr_Body_Base', Vector((0, 0, 1)), 0.035 * np.sin(phase), Vector((0.14 * np.sin(phase), 0.16 * np.sin(2 * phase + 0.6) - 0.22, 0)))
        rig.turn(pose, 'Ctr_Body_Spine', UP, -0.10 * np.sin(phase))
        sway(rig, pose, 2 * phase, 1.8)
        for leg in LEGS:
            first = leg in (('L', 'A'), ('L', 'C'), ('R', 'B'))
            v = (u + (0.0 if first else 0.5)) % 1.0
            target = feet[leg].copy()
            if v < 0.5:   # On the ground, moving back at walking speed.
                target.z += stride * (0.5 - v / 0.5)
            else:
                k = (v - 0.5) / 0.5
                target.z += stride * (smooth(k) - 0.5)
                target.y += 1.15 * np.sin(np.pi * k)
            plant(rig, pose, *leg, target)
            worst = max(worst, plant(rig, pose, *leg, target))
        frames.append(pose)
    print('walk: worst foot error %.3f m' % (worst * SCALE))
    return frames


def strike(rig, clip, sign):
    """The authored slam, with the torso twisting so the arm lands in front."""
    frames = []
    for i in range(int(2.36 * FPS) + 1):
        t = i / FPS
        pose = rig.sample(clip, t)
        turn = through([(0, 0), (0.45, 0.35), (0.62, 0.3), (0.80, -0.95), (1.05, -0.95), (1.75, 0)], t)
        rig.turn(pose, 'Ctr_Body_Spine', UP, sign * turn)
        frames.append(pose)
    return frames


def recoil(rig, clip, stand, length, peak):
    """The first beat of an authored reaction, then straight back to standing."""
    return [blend(rig.sample(clip, i / FPS), stand, smooth((i / FPS - peak) / (length - peak))) for i in range(int(length * FPS) + 1)]


def timed(rig, clip, points):
    """points: (output time, source time)."""
    out = []
    for i in range(int(round(points[-1][0] * FPS)) + 1):
        t = i / FPS
        for (t0, s0), (t1, s1) in zip(points, points[1:]):
            if t <= t1 + 1e-6:
                out.append(rig.sample(clip, s0 + (s1 - s0) * (t - t0) / (t1 - t0)))
                break
    return out


def build_clips(rig, folder):
    get = lambda n: read_clip(folder / (n + '.anim'))
    left = get('ComplexCorrupted_Ani_Base_Attack_L')
    stand = rig.sample(left, 0.0)
    return {
        'Idle': make_idle(rig, stand),
        'Walk': make_walk(rig, stand),
        'Attack_L': strike(rig, left, 1),
        'Attack_R': strike(rig, get('ComplexCorrupted_Ani_Base_Attack_R'), -1),
        # The tail lashes out 1.7 s in: wind-up and recovery are shortened.
        'Range_Attack': timed(rig, get('ComplexCorrupted_Ani_Range_Attack_03'), [(0, 0), (0.8, 0.8), (1.2, 2.2), (2.2, 3.2), (3.3, 5.4)]),
        'Hit': recoil(rig, get('ComplexCorrupted_Ani_Hit_H'), stand, 0.9, 0.35),
        'Death': timed(rig, get('Monster_ComplexCorrupted_Ani_Death_Stay'), [(0, 0), (3.4, 4.5)]),
        'Born': timed(rig, get('Monster_ComplexCorrupted_Ani_Born'), [(0, 0), (3.2, 4.8)]),
    }


# ------------------------------------------------------------------- mesh ----
def build_mesh(armature, rig):
    index = {n: i for i, n in enumerate(rig.names)}
    P, N, S, T, J, W, I = [], [], [], [], [], [], []
    base = 0
    for obj in [o for o in bpy.data.objects if o.type == 'MESH']:
        cell = next(i for i, m in enumerate(MAPS) if obj.data.materials[0].name.startswith('MAT_ComplexCorrupted_' + m))
        bpy.context.view_layer.objects.active = obj
        obj.modifiers.clear()
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        uv = bm.loops.layers.uv[0]
        for face in bm.faces:   # Some claw faces lie on a repeated tile.
            shift = Vector((np.floor(sum(l[uv].uv.x for l in face.loops) / len(face.loops)), np.floor(sum(l[uv].uv.y for l in face.loops) / len(face.loops))))
            for loop in face.loops:
                loop[uv].uv -= shift
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bm.to_mesh(obj.data)
        bm.free()
        ratio = KEEP_MORE.get(obj.name, KEEP_TRIANGLES)
        if ratio < 1:
            m = obj.modifiers.new('d', 'DECIMATE')
            m.ratio = ratio
            m.use_collapse_triangulate = True
            bpy.ops.object.select_all(action='DESELECT')
            obj.select_set(True)
            bpy.ops.object.modifier_apply(modifier='d')
        mesh = obj.data
        for p in mesh.polygons:
            p.use_smooth = True
        if mesh.has_custom_normals:
            mesh.attributes.remove(mesh.attributes['custom_normal'])
        mesh.set_sharp_from_angle(angle=np.radians(42))
        to_arm = armature.matrix_world.inverted() @ obj.matrix_world
        turn = to_arm.to_3x3().inverted().transposed()
        mesh.calc_loop_triangles()
        groups = [g.name for g in obj.vertex_groups]
        weights = []
        for v in mesh.vertices:
            g = sorted(((e.weight, index[groups[e.group]]) for e in v.groups if e.weight > 0.001), reverse=True)[:4]
            total = sum(x for x, _ in g)
            raw = [round(x / total * 255) for x, _ in g] + [0] * (4 - len(g))
            raw[0] += 255 - sum(raw)
            weights.append((raw, [b for _, b in g] + [0] * (4 - len(g))))
        seen, corners = {}, mesh.corner_normals
        layer = mesh.uv_layers[0].data
        for tri in mesh.loop_triangles:
            for li, vi in zip(tri.loops, tri.vertices):
                n = (turn @ corners[li].vector).normalized()
                u = layer[li].uv
                key = (vi, round(u.x, 5), round(u.y, 5), round(n.x, 2), round(n.y, 2), round(n.z, 2))
                if key not in seen:
                    seen[key] = base + len(seen)
                    P.append(tuple(to_arm @ mesh.vertices[vi].co * SCALE))
                    N.append(tuple(n))
                    s = (turn @ mesh.vertices[vi].normal).normalized()
                    S.append((s.x, s.y, s.z, 1.0))
                    inset = lambda x: min(max(x, 0.0), 1.0) * (CELL - 4) + 2
                    T.append(((cell % 3 * CELL + inset(u.x)) / (3 * CELL), (cell // 3 * CELL + inset(1 - u.y)) / (2 * CELL)))
                    W.append(weights[vi][0])
                    J.append(weights[vi][1])
                I.append(seen[key])
        base += len(seen)
    print('mesh: %d vertices, %d triangles' % (len(P), len(I) // 3))
    return (np.array(P, 'f4'), np.array(N, 'f4'), np.array(S, 'f4'), np.array(T, 'f4'), np.array(J, 'u1'), np.array(W, 'u1'), np.array(I, 'u4' if len(P) > 65535 else 'u2'))


def atlas(folder):
    sheet = Image.new('RGB', (3 * CELL, 2 * CELL))
    for i, name in enumerate(MAPS):
        with Image.open(folder / f'ComplexCorrupted_{name}_D.png') as image:
            sheet.paste(image.convert('RGB').resize((CELL, CELL), Image.LANCZOS), (i % 3 * CELL, i // 3 * CELL))
    data = io.BytesIO()
    sheet.save(data, 'JPEG', quality=90, subsampling=0)
    return data.getvalue()


# -------------------------------------------------------------------- glb ----
def thin(values, tolerance):
    """Indices of the keys that linear interpolation cannot do without."""
    keep, stack = {0, len(values) - 1}, [(0, len(values) - 1)]
    while stack:
        a, b = stack.pop()
        if b - a < 2:
            continue
        f = np.linspace(0, 1, b - a + 1)[1:-1, None]
        off = np.abs(values[a] + (values[b] - values[a]) * f - values[a + 1:b]).max(1)
        k = int(off.argmax())
        if off[k] > tolerance:
            keep.add(a + 1 + k)
            stack += [(a, a + 1 + k), (a + 1 + k, b)]
    return sorted(keep)


def write_glb(path, rig, mesh, clips, image, title='ComplexCorrupted', stand=None, SCALE=SCALE):
    blob, views, accessors = bytearray(), [], []

    def add(array, kind, target=None, normalized=False):
        while len(blob) % 4:
            blob.append(0)
        views.append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': array.nbytes} | ({'target': target} if target else {}))
        blob.extend(array.tobytes())
        code = {'f4': 5126, 'u1': 5121, 'u2': 5123, 'u4': 5125}[array.dtype.str[1:]]
        entry = {'bufferView': len(views) - 1, 'componentType': code, 'count': len(array), 'type': kind}
        if normalized:
            entry['normalized'] = True
        if array.dtype.kind == 'f' and kind in ('SCALAR', 'VEC3'):
            flat = array.reshape(len(array), -1)
            entry |= {'min': flat.min(0).tolist(), 'max': flat.max(0).tolist()}
        accessors.append(entry)
        return len(accessors) - 1

    P, N, S, T, J, W, I = mesh
    attributes = {'POSITION': add(P, 'VEC3', 34962), 'NORMAL': add(N, 'VEC3', 34962), 'TANGENT': add(S, 'VEC4', 34962),
                  'TEXCOORD_0': add(T, 'VEC2', 34962), 'JOINTS_0': add(J, 'VEC4', 34962), 'WEIGHTS_0': add(W, 'VEC4', 34962, True)}
    indices = add(I, 'SCALAR', 34963)
    index = {n: i for i, n in enumerate(rig.names)}
    nodes = []

    def trs(matrix):
        l, q, s = matrix.decompose()
        return (l.x * SCALE, l.y * SCALE, l.z * SCALE), (q.x, q.y, q.z, q.w), tuple(s)
    # The authored standing pose is the rest, so untouched bones need no tracks.
    stand = stand or clips['Attack_L'][0]
    for n in rig.names:
        l, q, s = trs(stand[n])
        nodes.append({'name': n, 'translation': l, 'rotation': q, 'scale': s})
        children = [index[c] for c in rig.names if rig.parent[c] == n]
        if children:
            nodes[-1]['children'] = children
    inverse = []
    for n in rig.names:
        m = rig.bind[n].copy()
        m.translation *= SCALE
        inverse.append(np.array(m.inverted(), 'f4').T.reshape(16))
    skin = {'joints': list(range(len(rig.names))), 'inverseBindMatrices': add(np.array(inverse, 'f4'), 'MAT4')}
    nodes.append({'name': title, 'mesh': 0, 'skin': 0})
    animations = []
    for name, frames in clips.items():
        times = np.arange(len(frames), dtype='f4') / FPS
        samplers, channels = [], []
        for bone in rig.names:
            parts = [np.array(x) for x in zip(*[trs(f[bone]) for f in frames])]
            for i in range(1, len(frames)):
                if np.dot(parts[1][i], parts[1][i - 1]) < 0:
                    parts[1][i] *= -1
            still = [np.array(x) for x in trs(stand[bone])]
            for kind, track, base, tolerance in zip(('translation', 'rotation', 'scale'), parts, still, (0.0012, 0.0014, 0.002)):
                gap = np.minimum(np.abs(track - base).max(), np.abs(track + base).max()) if kind == 'rotation' else np.abs(track - base).max()
                if gap < tolerance:
                    continue
                keep = thin(track, tolerance)
                if len(keep) == 2 and np.abs(track[0] - track[-1]).max() < tolerance:
                    keep = keep[:1]
                samplers.append({'input': add(times[keep], 'SCALAR'), 'output': add(track[keep].astype('f4'), 'VEC4' if kind == 'rotation' else 'VEC3')})
                channels.append({'sampler': len(samplers) - 1, 'target': {'node': index[bone], 'path': kind}})
        animations.append({'name': name, 'samplers': samplers, 'channels': channels})
        print('clip %-12s %.2f s, %d tracks' % (name, times[-1], len(channels)))
    while len(blob) % 4:
        blob.append(0)
    views.append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': len(image)})
    blob.extend(image)
    while len(blob) % 4:
        blob.append(0)
    doc = {'asset': {'version': '2.0', 'generator': 'tools/build_complex_corrupted.py'}, 'scene': 0,
           'scenes': [{'nodes': [i for i, n in enumerate(rig.names) if not rig.parent[n]] + [len(nodes) - 1]}],
           'nodes': nodes, 'skins': [skin], 'animations': animations,
           'meshes': [{'name': title, 'primitives': [{'attributes': attributes, 'indices': indices, 'material': 0}]}],
           'materials': [{'name': title, 'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}, 'metallicFactor': 0}}],
           'textures': [{'source': 0}], 'images': [{'name': title + '_atlas', 'mimeType': 'image/jpeg', 'bufferView': len(views) - 1}],
           'buffers': [{'byteLength': len(blob)}], 'bufferViews': views, 'accessors': accessors}
    text = json.dumps(doc, separators=(',', ':')).encode()
    text += b' ' * (-len(text) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(text) + len(blob)))
        f.write(struct.pack('<I4s', len(text), b'JSON') + text + struct.pack('<I4s', len(blob), b'BIN\0') + blob)
    print('glb: %d bytes (json %d, image %d)' % (28 + len(text) + len(blob), len(text), len(image)))


def main():
    source, out = pathlib.Path(sys.argv[1]), sys.argv[2]
    if (source / 'Monster_ComplexCorrupted').is_dir():
        source /= 'Monster_ComplexCorrupted'
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(source / 'Animator/Monster_ComplexCorrupted_Model.fbx'), ignore_leaf_bones=False, automatic_bone_orientation=False)
    armature = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    rig = Rig(armature)
    clips = build_clips(rig, source / 'AnimationClip')
    write_glb(out, rig, build_mesh(armature, rig), clips, atlas(source / 'Texture2D'))


if __name__ == '__main__':
    main()
