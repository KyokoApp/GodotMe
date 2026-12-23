"""Build game/game/enemies/Dullahan.glb from the owner's Unity package.

  python tools/build_dullahan.py UNPACKED_DIR OUT.glb     (needs bpy, numpy, pillow)

The package holds skin weights for its smallest mesh only. The sharper LOD1 shape
is used here and takes its weights from the nearest spot of that small mesh.
One mesh, one material and one texture atlas, so the enemy is one draw call.
Clips are the authored ones: trimmed to the part the game plays, redundant keys
removed, and the body kept over its own spot (the game moves it).
Everything is in the armature's own space: Y up, facing +Z, metres after SCALE.
"""
import io
import pathlib
import sys
import zlib

import bpy  # Must come first: it provides bmesh and mathutils.
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
from PIL import Image

import build_complex_corrupted as shared

SCALE = 0.92
FPS = 30
CELL = 768
MAPS = ['Monster_Durahan_01', 'Monster_Durahan_02', 'Monster_Durahan_Weapon']
MESH = 'SeparateMesh_Monster_Durahan_Model_Monster_Durahan'
# Part, its small weighted version, atlas cell of each submesh.
PARTS = [('', 'Monster_Durahan_LOD3', [1, 0]), ('_Head', 'Monster_Durahan_Head_LOD3', [1]),
         ('_Break_01', 'Monster_Durahan_Break_01_LOD3', [2]), ('_Break_02', 'Monster_Durahan_Break_02_LOD3', [2])]
# Name in the game: (clip of the package, first second, last second).
CLIPS = {
    'Idle': ('Monster_Durahan_Ani_Idle', 0, 4.0),
    'Walk': ('Monster_Durahan_Ani_Walk_F_Loop', 0, 1.6667),
    'Run': ('Monster_Durahan_Ani_Run_Loop', 0, 0.9),
    # Chains: the next clip starts from the pose the previous one is left in.
    'Attack_01_01': ('Monster_Durahan_Ani_Attack_01_01', 0, 1.0),
    'Attack_01_02': ('Monster_Durahan_Ani_Attack_01_02', 0, 0.95),
    'Attack_01_03': ('Monster_Durahan_Ani_Attack_01_03', 0, 2.8),
    'Attack_02': ('Monster_Durahan_Ani_Attack_02', 0, 3.5),
    'Attack_03': ('Monster_Durahan_Ani_Attack_03', 0, 2.7),
    'Attack_04_01': ('Monster_Durahan_Ani_Attack_04_01', 0, 1.3),
    'Attack_04_02': ('Monster_Durahan_Ani_Attack_04_02', 0, 1.3),
    'Attack_04_03': ('Monster_Durahan_Ani_Attack_04_03', 0, 2.4),
    'Attack_05': ('Monster_Durahan_Ani_Attack_05', 0, 3.1),
    'Attack_06_01': ('Monster_Durahan_Ani_Attack_06_01', 0, 1.25),
    'Attack_06_02': ('Monster_Durahan_Ani_Attack_06_02', 0, 2.2),
    'Skill_Charge': ('Monster_Durahan_Ani_Skill_01_Charge', 0, 1.7),
    'Skill_Attack': ('Monster_Durahan_Ani_Skill_01_Attack', 0, 2.5),
    'Skill_Counter': ('Monster_Durahan_Ani_Skill_01_Counter', 0, 2.0),
    'Skill_Revenge': ('Monster_Durahan_Ani_Skill_01_Revenge', 0, 2.5),
    'Hit_Front': ('Monster_Durahan_Ani_Hit_H_Front', 0, 1.2),
    'Hit_Back': ('Monster_Durahan_Ani_Hit_H_Back', 0, 1.2),
    'Hit_Left': ('Durahan_Ani_Hit_L_Front_Left', 0, 1.2),
    'Hit_Right': ('Durahan_Ani_Hit_L_Front_Right', 0, 1.2),
    'Death_Front': ('Durahan_Ani_Death_Front', 0, 2.1),
    'Death_Back': ('Durahan_Ani_Death_Back', 0, 2.1),
    'Born': ('Monster_Durahan_Ani_Born_01', 0, 2.6),
}
STEP = 1 / 15   # Between two values of the printed MOTION table.


class Rig(shared.Rig):
    """Here the top bone is part of the path that Unity hashes."""
    def __init__(self, armature):
        super().__init__(armature)
        self.hashes = {}
        for name in self.names:
            chain, at_bone = [], name
            while at_bone:
                chain.append(at_bone)
                at_bone = self.parent[at_bone]
            self.hashes[zlib.crc32('/'.join(chain[::-1]).encode())] = name


def read_obj(path):
    """Points, uvs, normals and per submesh a list of corner triples."""
    v, vt, vn, groups = [], [], [], []
    for line in open(path):
        w = line.split()
        if not w:
            continue
        if w[0] == 'v':
            v.append([float(x) for x in w[1:4]])
        elif w[0] == 'vt':
            vt.append([float(x) for x in w[1:3]])
        elif w[0] == 'vn':
            vn.append([float(x) for x in w[1:4]])
        elif w[0] == 'g':
            groups.append([])
        elif w[0] == 'f':
            groups[-1].append([int(c.split('/')[0]) - 1 for c in w[1:4]])
    return np.array(v), np.array(vt), np.array(vn), [g for g in groups if g]


def rigid(source, target):
    """Rotation, scale and shift that lays one point list on the other."""
    a, b = source.mean(0), target.mean(0)
    u, s, vt = np.linalg.svd((source - a).T @ (target - b))
    turn = (vt.T * [1, 1, np.sign(np.linalg.det(vt.T @ u.T))]) @ u.T
    size = s.sum() / ((source - a) ** 2).sum()
    error = np.abs((source - a) @ turn.T * size + b - target).max()
    return turn, size, b - turn @ a * size, error


def build_mesh(armature, rig, folder):
    index = {n: i for i, n in enumerate(rig.names)}
    P, N, S, T, J, W, I = [], [], [], [], [], [], []
    for part, small, cells in PARTS:
        obj = next(o for o in bpy.data.objects if o.type == 'MESH' and o.name.split('.')[0] == small)
        to_arm = armature.matrix_world.inverted() @ obj.matrix_world
        points = [to_arm @ v.co for v in obj.data.vertices]
        turn, size, shift, error = rigid(read_obj(folder / f'{small}.obj')[0], np.array(points))
        assert error < 0.002, (small, error)
        faces = [tuple(p.vertices) for p in obj.data.polygons]
        tree = BVHTree.FromPolygons(points, faces)
        names = [g.name for g in obj.vertex_groups]
        held = []
        for vertex in obj.data.vertices:
            row = np.zeros(len(rig.names))
            for g in vertex.groups:
                row[index[names[g.group]]] = g.weight
            held.append(row / row.sum())
        v, vt, vn, groups = read_obj(folder / f'{MESH}{part}_LOD1.obj')
        if part == '':
            v = v * 1.15   # This level alone is stored before the prefab's own scale.
        base = len(P)
        cell_of = np.zeros(len(v), int)
        for cell, triangles in zip(cells, groups):
            for triangle in triangles:
                cell_of[triangle] = cell
                I.extend(base + i for i in triangle)
        far = 0.0
        for i, point in enumerate(v):
            point = turn @ point * size + shift
            near, _, face, gap = tree.find_nearest(Vector(point))
            far = max(far, gap)
            a, b, c = faces[face]
            share = barycentric_transform(near, points[a], points[b], points[c], Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)))
            row = sum(held[k] * max(s, 0.0) for k, s in zip((a, b, c), share))
            best = np.argsort(row)[::-1][:4]
            kept = row[best] / row[best].sum()
            raw = [int(round(x * 255)) for x in kept]
            raw[0] += 255 - sum(raw)
            W.append(raw)
            J.append([int(b) if r else 0 for b, r in zip(best, raw)])
            P.append(point * SCALE)
            N.append(turn @ vn[i])
            inset = lambda x: min(max(x % 1.0 if not 0 <= x <= 1 else x, 0.0), 1.0) * (CELL - 4) + 2
            T.append(((cell_of[i] * CELL + inset(vt[i][0])) / (len(MAPS) * CELL), inset(1 - vt[i][1]) / CELL))
        print('%s: weights from at most %.3f m away' % (part or 'body', far))
        # The outline pushes along the mean normal of a spot, so hard edges stay closed.
        spots = {}
        for i in range(base, len(P)):
            spots.setdefault(tuple(np.round(P[i], 3)), []).append(i)
        S += [None] * (len(P) - base)
        for group in spots.values():
            mean = sum(N[i] for i in group)
            mean = mean / max(np.linalg.norm(mean), 1e-6)
            for i in group:
                S[i] = (*mean, 1.0)
    N = np.array(N)
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    I = np.array(I).reshape(-1, 3)
    # Triangles must turn the way their normals point.
    P = np.array(P)
    facing = np.einsum('ij,ij->i', np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]), N[I].sum(1))
    print('mesh: %d vertices, %d triangles, %d turned' % (len(P), len(I), (facing < 0).sum()))
    I[facing < 0] = I[facing < 0][:, ::-1]
    return (P.astype('f4'), N.astype('f4'), np.array(S, 'f4'), np.array(T, 'f4'), np.array(J, 'u1'), np.array(W, 'u1'), I.reshape(-1).astype('u2'))


def atlas(folder):
    sheet = Image.new('RGB', (len(MAPS) * CELL, CELL))
    for i, name in enumerate(MAPS):
        with Image.open(folder / f'{name}_D.png') as image:
            sheet.paste(image.convert('RGB').resize((CELL, CELL), Image.LANCZOS), (i * CELL, 0))
    data = io.BytesIO()
    sheet.save(data, 'JPEG', quality=90, subsampling=0)
    return data.getvalue()


def build_clips(rig, folder):
    out = {}
    for name, (source, first, last) in CLIPS.items():
        clip = shared.read_clip(folder / f'{source}.anim')
        out[name] = [rig.sample(clip, first + i / FPS) for i in range(int(round((last - first) * FPS)) + 1)]
    return out


def split_motion(clips):
    """Take the walk of the body out of the clips; the game applies it itself."""
    out = {}
    for name, frames in clips.items():
        path = [pose['Bip001'].translation.z for pose in frames]
        for pose in frames:
            pose['Bip001'].translation.z = 0
        if name.startswith(('Attack', 'Skill')):
            out[name] = [(z - path[0]) * SCALE for z in path[::int(round(STEP * FPS))]]
    return out


def main():
    source, out = pathlib.Path(sys.argv[1]), sys.argv[2]
    if (source / 'Monster_Durahan').is_dir():
        source /= 'Monster_Durahan'
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(source / 'Animator/Monster_Durahan_LOD3.fbx'), ignore_leaf_bones=False, automatic_bone_orientation=False)
    armature = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    rig = Rig(armature)
    clips = build_clips(rig, source / 'AnimationClip')
    motion = split_motion(clips)
    shared.write_glb(out, rig, build_mesh(armature, rig, source / 'Mesh'), clips, atlas(source / 'Texture2D'), 'Dullahan', clips['Idle'][0], SCALE)
    print('const MOTION := {   # For Dullahan.gd: metres forward, 15 values a second.')
    for name, path in motion.items():
        print('\t"%s": [%s],' % (name, ', '.join('%.2f' % z for z in path)))
    print('}')


if __name__ == '__main__':
    main()
