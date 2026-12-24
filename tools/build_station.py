"""Makes the little seaside station from the owner's package.

    python tools/build_station.py PACKAGE_DIR        (Pillow, numpy and bpy)

Reads stasiun/anime-train-station-platform-tanpa-rel.glb and Kenney's
rel-kenney/railroad-straight.glb. Writes game/game/world/station/station.glb:
  Station   the owner's model at its game size, its picture smaller and calmer
  Track*    Kenney's straight pieces in a row, bent along the line out to sea,
            on timber piles; vertex colours, alpha 0 at the far end
  Timber    fence, steps and buffer stop, in vertex colours
  *Far      the same with a sixth of the triangles, for whoever is far away
All in world metres; Station.gd holds the same numbers for walking on it, and
tools/build_island.py paints the path to it.
"""
import io, json, math, os, random, struct, sys
import numpy as np
from PIL import Image

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "game", "world", "station", "station.glb")
SCALE = 5.8  # The door then stands 1.88 m high, Zhao 1.65 m.
MIDDLE = np.array([40.0, 0.62 + 0.339 * SCALE, -36.913])  # Turned to face the sea (-z).
TRACK_SCALE = 1.7
PIECES = 25
TRACK_Z, TRACK_BASE = -39.32, 0.28
rng = random.Random(77)


def read(path):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), b[28 + n:]


def view(j, b, i):
    a = j["accessors"][i]
    v = j["bufferViews"][a["bufferView"]]
    t = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
    c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    return np.frombuffer(b, t, a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)


# ------------------------------------------------------------------ the line --
# West past the platform, then a long easy bend out to sea; the next stage can
# turn it on to the west from where it ends.
def line(steps=0.25):
    x, z, turn, out, s = 49.6, TRACK_Z, 0.0, [], 0.0
    while s <= PIECES * 4 * TRACK_SCALE + 1:
        out.append((x, z, turn, s))
        t = min(max((s - 17.0) / 50.0, 0.0), 1.0)
        turn = math.radians(68) * t * t * (3 - 2 * t)
        x -= math.cos(turn) * steps
        z -= math.sin(turn) * steps
        s += steps
    return np.array(out)


LINE = line()
LENGTH = PIECES * 4 * TRACK_SCALE


def on_line(s):
    return [np.interp(s, LINE[:, 3], LINE[:, i]) for i in range(3)]


class Mesh:
    def __init__(self):
        self.p, self.n, self.c, self.i, self.count = [], [], [], [], 0

    def add(self, p, n, c, i):
        self.p.append(np.asarray(p, float)); self.n.append(np.asarray(n, float)); self.c.append(np.asarray(c, float))
        self.i.append(np.asarray(i) + self.count); self.count += len(p)

    def box(self, middle, size, color, turn=0.0, tilt=0.0, alpha=1.0, lean=0.0):
        """A plank: size x, y, z; turned about y, tilted about its own z, leaned about its x."""
        h = np.array(size) / 2
        a, b, c = math.cos(turn), math.sin(turn), math.cos(tilt)
        d, e, f = math.sin(tilt), math.cos(lean), math.sin(lean)
        m = np.array([[a, 0, b], [0, 1, 0], [-b, 0, a]]) @ np.array([[c, -d, 0], [d, c, 0], [0, 0, 1]]) @ np.array([[1, 0, 0], [0, e, -f], [0, f, e]])
        tone = rng.uniform(0.84, 1.14)
        for axis in range(3):
            for side in (-1, 1):
                u, v = (axis + 1) % 3, (axis + 2) % 3
                q = np.zeros((4, 3)); q[:, axis] = side * h[axis]
                q[:, u] = np.array([-1, 1, 1, -1]) * h[u]; q[:, v] = np.array([-1, -1, 1, 1]) * h[v]
                n = np.zeros(3); n[axis] = side
                shade = np.clip(np.array(color) * tone * rng.uniform(0.94, 1.06), 0, 1)
                self.add(q @ m.T + middle, np.tile(m @ n, (4, 1)), np.tile(np.append(shade, alpha), (4, 1)),
                         [0, 2, 1, 0, 3, 2] if side > 0 else [0, 1, 2, 0, 2, 3])  # Godot and glTF: see flip below.

    def arrays(self):
        p, n, c = np.concatenate(self.p), np.concatenate(self.n), np.concatenate(self.c)
        i = np.concatenate([np.asarray(x).reshape(-1) for x in self.i]).reshape(-1, 3)
        # Every triangle winds the way its normals look.
        face = np.cross(p[i[:, 1]] - p[i[:, 0]], p[i[:, 2]] - p[i[:, 0]])
        wrong = (face * n[i].sum(1)).sum(1) < 0
        i[wrong] = i[wrong][:, [0, 2, 1]]
        return p, n, c, i


# --------------------------------------------------------------- the station --
j, b = read(os.path.join(SRC, "stasiun", "anime-train-station-platform-tanpa-rel.glb"))
q = j["meshes"][0]["primitives"][0]
P, N, UV = (view(j, b, q["attributes"][k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
station = (P * [-SCALE, SCALE, -SCALE] + MIDDLE, N * [-1, 1, -1], UV, view(j, b, q["indices"]).reshape(-1, 3))
v = j["bufferViews"][j["images"][0]["bufferView"]]
picture = Image.open(io.BytesIO(b[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]])).convert("RGB").resize((1024, 1024), Image.LANCZOS)
c = np.asarray(picture).astype(float) / 255
grey = (c @ [0.30, 0.59, 0.11])[..., None]
c = grey + (c - grey) * 0.86  # The roof stays blue, only less loud.
paper = np.clip((grey - 0.72) / 0.28, 0, 1)
c = c * (1 - paper) + np.array([0.86, 0.80, 0.68]) * (0.80 + 0.20 * grey) * paper  # Pure white windows would glare.
c = np.clip(c * [1.0, 0.965, 0.92], 0, 1)
jpg = io.BytesIO()
Image.fromarray((c * 255).round().astype("uint8")).save(jpg, "JPEG", quality=88, optimize=True)

# ----------------------------------------------------------------- the track --
j, b = read(os.path.join(SRC, "rel-kenney", "railroad-straight.glb"))
q = j["meshes"][0]["primitives"][0]
P, N, UV = (view(j, b, q["attributes"][k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
I = view(j, b, q["indices"]).reshape(-1, 3)
palette = np.asarray(Image.open(os.path.join(SRC, "rel-kenney", "Textures", "colormap.png")).convert("RGB")).astype(float) / 255
own = palette[(UV[:, 1] * palette.shape[0]).astype(int) % palette.shape[0], (UV[:, 0] * palette.shape[1]).astype(int) % palette.shape[1]]
wood = own[:, 0] > own[:, 2]
# Kenney's light and dark of each part stay; wood weathers, steel loses its violet.
look = np.where(wood[:, None], own * [0.60, 0.72, 0.80], own * [0.86, 0.84, 0.74])
# The long rails get cuts every quarter of a piece, or the bend would show corners.
at = [np.concatenate([P[i], N[i], look[i], [wood[i]]]) for i in range(len(P))]
todo, I = [[at[i] for i in t] for t in I], []
flat = []
while todo:
    t = todo.pop()
    z = [v[2] for v in t]
    cut = next((k for k in (1.0, 2.0, 3.0) if min(z) < k - 1e-4 and max(z) > k + 1e-4), None)
    if cut is None or t[0][9] > 0.5:
        flat.append(t)
        continue
    low = [v[2] <= cut for v in t]
    lone = next(i for i in range(3) if low.count(low[i]) == 1)
    a, b2, c2 = t[lone], t[(lone + 1) % 3], t[(lone + 2) % 3]
    if abs(b2[2] - cut) < 1e-6 or abs(c2[2] - cut) < 1e-6:
        d = b2 if abs(b2[2] - cut) < 1e-6 else c2
        e = c2 if d is b2 else b2
        m = a + (e - a) * ((cut - a[2]) / (e[2] - a[2]))
        todo += [[a, b2, m], [m, b2, c2]] if d is b2 else [[a, m, c2], [m, b2, c2]]
    else:
        m, n = (a + (o - a) * ((cut - a[2]) / (o[2] - a[2])) for o in (b2, c2))
        todo += [[a, m, n], [m, b2, c2], [m, c2, n]]
keys = {}
for t in flat:
    I.append([keys.setdefault(tuple(np.round(v, 5)), len(keys)) for v in t])
table = np.array(list(keys))
P, N, look, wood, I = table[:, :3], table[:, 3:6], table[:, 6:9], table[:, 9] > 0.5, np.array(I)
STRUT = (0.40, 0.31, 0.24)


def fade(s):
    return np.clip((LENGTH - 2.0 - np.asarray(s, float)) / 58.0, 0, 1)


tracks = []
for piece in range(PIECES):
    if piece % 4 == 0:
        tracks.append(Mesh())
    mesh = tracks[-1]
    s = (piece * 4 + P[:, 2]) * TRACK_SCALE
    x, z, turn = on_line(s)
    side = P[:, 0] * TRACK_SCALE
    right = np.stack([np.sin(turn), 0 * turn, -np.cos(turn)], 1)  # Sea side of a train going west.
    ahead = np.stack([-np.cos(turn), 0 * turn, -np.sin(turn)], 1)
    p = np.stack([x, TRACK_BASE + P[:, 1] * TRACK_SCALE, z], 1) + right * side[:, None]
    n = right * N[:, :1] + ahead * N[:, 2:] + np.array([0, 1, 0]) * N[:, 1:2]
    jitter = np.where(wood, 0.86 + 0.28 * np.modf(np.abs(np.sin(np.floor(s / 0.68) * 12.9898)) * 43758.5)[0], 1.0)
    mesh.add(p, n, np.column_stack([np.clip(look * jitter[:, None], 0, 1), fade(s)]), I)
    # Timber below: two long beams and a pair of leaning piles.
    for part in (0.25, 0.75):
        s0 = (piece + part) * 4 * TRACK_SCALE
        x, z, turn = on_line(s0)
        for d in (-0.52, 0.52):
            mesh.box([x + math.sin(turn) * d, TRACK_BASE - 0.09, z - math.cos(turn) * d], (2 * TRACK_SCALE + 0.05, 0.18, 0.16), STRUT, turn=-turn, alpha=float(fade(s0)))
    s0 = (piece + 0.5) * 4 * TRACK_SCALE
    x, z, turn = on_line(s0)
    a = float(fade(s0))
    mesh.box([x, TRACK_BASE - 0.27, z], (0.20, 0.18, 1.9), STRUT, turn=-turn, alpha=a)
    for d in (-0.62, 0.62):
        mesh.box([x + math.sin(turn) * d * 1.22, -0.95, z - math.cos(turn) * d * 1.22], (0.20, 2.0, 0.20), (0.33, 0.26, 0.21), turn=-turn, alpha=a, lean=0.12 * np.sign(d))

# ---------------------------------------------------------------- the timber --
timber = Mesh()
FENCE = (0.55, 0.44, 0.33)


def fence(x1, z1, x2, z2, ground):
    span = math.hypot(x2 - x1, z2 - z1)
    turn = -math.atan2(z2 - z1, x2 - x1)
    posts = max(1, round(span / 1.25))
    at = [(x1 + (x2 - x1) * i / posts, z1 + (z2 - z1) * i / posts) for i in range(posts + 1)]
    for x, z in at:
        top = rng.uniform(0.70, 0.80)
        timber.box([x, ground(x, z) + top / 2 - 0.2, z], (0.11, top + 0.4, 0.11), FENCE, turn=turn + rng.uniform(-0.12, 0.12), lean=rng.uniform(-0.04, 0.04))
    for (xa, za), (xb, zb) in zip(at, at[1:]):
        for up in (0.30, 0.58):
            ga, gb = ground(xa, za) + up + rng.uniform(-0.025, 0.025), ground(xb, zb) + up + rng.uniform(-0.025, 0.025)
            timber.box([(xa + xb) / 2, (ga + gb) / 2, (za + zb) / 2], (span / posts + 0.14, 0.085, 0.045), FENCE, turn=turn, tilt=math.atan2(gb - ga, span / posts))


def slope(x, z):  # Close to Diorama.ground_at(); the posts go 0.4 m deep.
    return max(-2.2, -0.5 * max(0.0, 1 + (-z - 40.8) / 4.8) ** 1.5) + 0.03


fence(33.5, -31.9, 42.75, -31.9, slope)
fence(44.45, -31.9, 47.1, -31.9, slope)
fence(33.5, -31.9, 33.5, -37.6, slope)
fence(47.1, -31.9, 47.1, -37.6, slope)
for x in (42.75, 44.45):  # Gate posts.
    timber.box([x, 0.42, -31.9], (0.17, 1.35, 0.17), (0.46, 0.35, 0.26), turn=0.05)
    timber.box([x, 1.12, -31.9], (0.25, 0.06, 0.25), (0.40, 0.30, 0.22), turn=0.05)
# Two steps up to the deck, on stringers.
for top, z in ((0.43, -33.33), (0.24, -32.93)):
    timber.box([43.6, top - 0.04, z], (1.55, 0.08, 0.44), (0.58, 0.45, 0.33))
    timber.box([43.6, top - 0.20, z + 0.17], (1.45, 0.26, 0.05), (0.40, 0.30, 0.22))
for x in (42.90, 44.30):
    timber.box([x, 0.12, -33.15], (0.08, 0.62, 0.80), (0.42, 0.32, 0.23))
# The buffer stop at the land end of the line.
x = 49.75
for z in (TRACK_Z - 0.55, TRACK_Z + 0.55):
    timber.box([x, 0.30, z], (0.22, 1.9, 0.22), (0.42, 0.32, 0.24))
    timber.box([x + 0.45, 0.20, z], (0.16, 1.5, 0.14), (0.38, 0.29, 0.22), tilt=0.62)
timber.box([x - 0.05, 0.92, TRACK_Z], (0.20, 0.30, 1.75), (0.50, 0.25, 0.19))
timber.box([x - 0.05, 0.60, TRACK_Z], (0.14, 0.16, 1.45), (0.42, 0.32, 0.24))

# ------------------------------------------------------- the same, from afar --
def far_station(share):
    import bpy
    p, _, uv, tri = station
    data = bpy.data.meshes.new("far")
    data.from_pydata(p.tolist(), [], tri.tolist())
    layer = data.uv_layers.new(name="UV")
    corner = np.zeros(len(data.loops), int)
    data.loops.foreach_get("vertex_index", corner)
    layer.data.foreach_set("uv", uv[corner].astype("f4").ravel())
    thing = bpy.data.objects.new("far", data)
    bpy.context.scene.collection.objects.link(thing)
    weld = thing.modifiers.new("weld", "WELD")
    weld.merge_threshold = 0.004
    less = thing.modifiers.new("less", "DECIMATE")
    less.ratio = share
    less.use_collapse_triangulate = True
    done = thing.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    done.calc_loop_triangles()
    points = np.array([v.co for v in done.vertices])
    uvs = np.array([c.uv for c in done.uv_layers[0].data])
    out = {}
    index = []
    for t in done.loop_triangles:
        q = points[list(t.vertices)]
        n = np.cross(q[1] - q[0], q[2] - q[0])
        size = np.linalg.norm(n)
        if size < 1e-7:
            continue
        n = np.round(n / size, 2)
        index.append([out.setdefault((*q[k].round(4), *n, *uvs[t.loops[k]].round(5)), len(out)) for k in range(3)])
    table = np.array(list(out))
    return table[:, :3], table[:, 3:6], table[:, 6:8], np.array(index)


def far_track(first, last):
    mesh = Mesh()
    steel, plank = (look[~wood & (P[:, 1] > 0.09)].mean(0), look[wood].mean(0))
    edges = np.unique(np.round(P[wood & (P[:, 0] < -0.499) & (P[:, 1] > 0.04)][:, 2], 3))
    sleepers = []
    for z in edges:  # Runs of plank edges closer than a hand are one sleeper.
        if sleepers and z - sleepers[-1][1] < 0.30:
            sleepers[-1][1] = z
        else:
            sleepers.append([z, z])

    def quad(s1, s2, d1, d2, y1, y2, way, color):
        """From s1 to s2 along the line; d is the way to its sea side."""
        q, alpha = [], []
        for s, d, y in ((s1, d1, y1), (s2, d1 if s1 != s2 else d2, y1 if s1 != s2 else y2), (s2, d2, y2), (s1, d2 if s1 != s2 else d1, y2 if s1 != s2 else y1)):
            x, z, turn = on_line(s)
            q.append([x + math.sin(turn) * d, TRACK_BASE + y, z - math.cos(turn) * d]); alpha.append(float(fade(s)))
        turn = on_line((s1 + s2) / 2)[2]
        n = [math.sin(turn) * way[0] - math.cos(turn) * way[2], way[1], -math.cos(turn) * way[0] - math.sin(turn) * way[2]]
        mesh.add(q, np.tile(n, (4, 1)), np.column_stack([np.tile(color, (4, 1)), alpha]), [0, 1, 2, 0, 2, 3])

    k = TRACK_SCALE
    for piece in range(first, last):
        for half in (0, 2):
            s1, s2 = (piece * 4 + half) * k, (piece * 4 + half + 2) * k
            for d in (-0.30 * k, 0.30 * k):
                quad(s1, s2, d - 0.05 * k, d + 0.05 * k, 0.1 * k, 0.1 * k, (0, 1, 0), steel)
                for side in (-1, 1):
                    quad(s1, s2, d + side * 0.05 * k, d + side * 0.05 * k, 0.0, 0.1 * k, (side, 0, 0), steel)
        for z1, z2 in sleepers:
            s1, s2 = (piece * 4 + z1) * k, (piece * 4 + z2) * k
            quad(s1, s2, -0.5 * k, 0.5 * k, 0.05 * k, 0.05 * k, (0, 1, 0), plank)
        s0 = (piece + 0.5) * 4 * k
        x, z, turn = on_line(s0)
        a = float(fade(s0))
        for d in (-0.52, 0.52):
            mesh.box([x + math.sin(turn) * d, TRACK_BASE - 0.09, z - math.cos(turn) * d], (4 * k + 0.05, 0.18, 0.16), STRUT, turn=-turn, alpha=a)
        for d in (-0.62, 0.62):
            mesh.box([x + math.sin(turn) * d * 1.22, -0.95, z - math.cos(turn) * d * 1.22], (0.20, 2.0, 0.20), (0.33, 0.26, 0.21), turn=-turn, alpha=a, lean=0.12 * np.sign(d))
    return mesh.arrays()


# ----------------------------------------------------------------- write glb --
blob, views, accessors, meshes, nodes = bytearray(), [], [], [], []


def put(data, target=None):
    while len(blob) % 4:
        blob.append(0)
    views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), **({"target": target} if target else {})})
    blob.extend(data)
    return len(views) - 1


def accessor(a, kind, code, target, **more):
    accessors.append({"bufferView": put(a.tobytes(), target), "componentType": code, "count": len(a) if a.ndim > 1 else a.size, "type": kind, **more})
    return len(accessors) - 1


def mesh(name, p, n, i, material, uv=None, color=None):
    p = p.astype("<f4")
    n = (n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)).astype("<f4")
    at = {"POSITION": accessor(p, "VEC3", 5126, 34962, min=p.min(0).tolist(), max=p.max(0).tolist()), "NORMAL": accessor(n, "VEC3", 5126, 34962)}
    if uv is not None:
        at["TEXCOORD_0"] = accessor(uv.astype("<f4"), "VEC2", 5126, 34962)
    if color is not None:
        at["COLOR_0"] = accessor((np.clip(color, 0, 1) * 255).round().astype("u1"), "VEC4", 5121, 34962, normalized=True)
    small = len(p) < 65536
    meshes.append({"name": name, "primitives": [{"attributes": at, "indices": accessor(i.reshape(-1).astype("<u2" if small else "<u4"), "SCALAR", 5123 if small else 5125, 34963), "material": material}]})
    nodes.append({"name": name, "mesh": len(meshes) - 1})
    print(name, len(p), "vertices", len(i), "triangles")


mesh("Station", station[0], station[1], station[3], 0, uv=station[2])
for k, t in enumerate(tracks):
    p, n, c, i = t.arrays()
    mesh("Track%d" % k, p, n, i, 1, color=c)
p, n, c, i = timber.arrays()
mesh("Timber", p, n, i, 1, color=c)
p, n, uv, i = far_station(0.13)
mesh("StationFar", p, n, i, 0, uv=uv)
for k in range(len(tracks)):
    p, n, c, i = far_track(k * 4, min(k * 4 + 4, PIECES))
    mesh("Track%dFar" % k, p, n, i, 1, color=c)
image = put(jpg.getvalue())
doc = {
    "asset": {"version": "2.0", "generator": "tools/build_station.py"},
    "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes,
    "materials": [{"name": "Station", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0}},
                  {"name": "StationTimber", "pbrMetallicRoughness": {"metallicFactor": 0.0}}],
    "textures": [{"source": 0, "sampler": 0}], "samplers": [{"magFilter": 9729, "minFilter": 9987}],
    "images": [{"bufferView": image, "mimeType": "image/jpeg"}],
    "bufferViews": views, "accessors": accessors, "buffers": [{"byteLength": len(blob)}],
}
text = json.dumps(doc, separators=(",", ":")).encode()
text += b" " * (-len(text) % 4)
blob.extend(b"\0" * (-len(blob) % 4))
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "wb") as f:
    f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
print(OUT, os.path.getsize(OUT), "bytes, line of", round(LENGTH), "m ends at", [round(float(v), 2) for v in on_line(LENGTH)])
print("LINE", [[round(float(v), 2) for v in on_line(s)[:2]] for s in np.arange(0, 80, 6.8)])
