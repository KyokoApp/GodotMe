"""Makes the train, its track and the far island's mountain from the owner's package.

    python tools/build_railway.py TRAIN_PACKAGE STATION_PACKAGE     (Pillow, numpy and bpy)

Writes game/game/world/railway/train.glb and mountain.glb.
  Loco, Tender, Coach   Quaternius' engine, tender and passenger wagon (one style),
                        flat colours toned to the island, in vertex colours. The
                        wagon gets larger windows, a doorway in both sides, sliding
                        doors, panes and a simple room inside.
  Track, TrackFar       one straight piece of Kenney's track with its timber; the
                        game bends it along the line (station.gdshader)
  Peaks, PeaksFar, PeaksSolid
                        the twin peaks at their size in the game, without the disc
                        they stood on, a light far version and a coarse shape
                        to bump into
A car looks along -z and rolls on y = 0; its middle is at the origin.
"""
import io, json, math, os, random, re, struct, sys
import bpy
import bmesh  # Only there once bpy is.
import numpy as np
from PIL import Image

SRC, STATION_SRC = sys.argv[1:3]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "game", "world", "railway")
rng = random.Random(41)

# Colours as they are painted; the shaders square them to linear light.
SAGE, FRAME, ROOF, VENT, WOOD = (0.44, 0.53, 0.42), (0.30, 0.38, 0.31), (0.60, 0.32, 0.25), (0.62, 0.58, 0.53), (0.66, 0.50, 0.34)
IRON, STEEL, BRASS, RED = (0.20, 0.205, 0.22), (0.36, 0.35, 0.35), (0.72, 0.56, 0.30), (0.56, 0.24, 0.19)


# ------------------------------------------------------------------ geometry --
class Mesh:
    """Flat-shaded triangles with vertex colours, welded where all is equal."""
    def __init__(self):
        self.keys, self.i = {}, []

    def face(self, points, normal, colors):
        points = np.asarray(points, float)
        if len(np.shape(colors)) == 1:
            colors = [colors] * len(points)
        at = [self.keys.setdefault((*np.round(p, 4), *np.round(normal, 2), *np.round(np.clip(c, 0, 1), 3)), len(self.keys)) for p, c in zip(points, colors)]
        for k in range(1, len(at) - 1):
            t = [at[0], at[k], at[k + 1]]
            q = [points[0], points[k], points[k + 1]]
            if len(set(t)) < 3:
                continue
            if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), normal) < 0:
                t = [t[0], t[2], t[1]]
            self.i.append(t)

    def quad(self, a, b, c, d, color, way):
        """`way` only tells which side it looks to."""
        n = np.cross(np.subtract(b, a), np.subtract(d, a))
        n = n / np.linalg.norm(n)
        self.face([a, b, c, d], n if np.dot(n, way) > 0 else -n, color)

    def box(self, low, high, color, sides="xXyYzZ", shade=None):
        low, high = np.array(low, float), np.array(high, float)
        for axis in range(3):
            for side, letter in ((0, "xyz"[axis]), (1, "XYZ"[axis])):
                if letter not in sides:
                    continue
                u, v = (axis + 1) % 3, (axis + 2) % 3
                q = np.zeros((4, 3)); q[:, axis] = (low, high)[side][axis]
                q[:, u] = [low[u], high[u], high[u], low[u]]; q[:, v] = [low[v], low[v], high[v], high[v]]
                n = np.zeros(3); n[axis] = side * 2 - 1
                k = shade(q, n) if shade else np.ones(4)
                self.face(q, n, [np.array(color) * s for s in k])

    def arrays(self):
        t = np.array(list(self.keys))
        return t[:, :3], t[:, 3:6], np.column_stack([t[:, 6:9], np.ones(len(t))]), np.array(self.i)


def turned(p):
    """The package's x along, y across, z up to the game's x across, y up, z along."""
    p = np.asarray(p, float)
    return p[..., [1, 2, 0]]


def load(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.fbx_import(filepath=os.path.join(SRC, "kereta-quaternius", name + ".fbx"))
    bpy.context.view_layer.update()
    out = {}
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            b = bmesh.new(); b.from_mesh(o.data); b.transform(o.matrix_world)
            bmesh.ops.triangulate(b, faces=b.faces)  # Some faces have holes.
            out[o.name] = (b, [m.name for m in o.data.materials])
    return out


def loose_parts(b):
    """For every face the bounds (low, high) of the loose part it belongs to."""
    root = {}

    def find(k):
        while root.setdefault(k, k) != k:
            root[k] = root[root[k]]
            k = root[k]
        return k

    keys = [[tuple(round(x, 3) for x in v.co) for v in f.verts] for f in b.faces]
    for q in keys:
        for k in q[1:]:
            root[find(k)] = find(q[0])
    bounds = {}
    for k in list(root):
        low, high = bounds.setdefault(find(k), (np.array(k), np.array(k)))
        np.minimum(low, k, out=low); np.maximum(high, k, out=high)
    return [bounds[find(q[0])] for q in keys]


def paint(b, names, look):
    """look(material, middle, normal, part) gives a colour; the middle's height is
    that of the face's lowest corner, so both halves of a square agree."""
    mesh = Mesh()
    seen = set()  # Some faces lie there twice.
    for f, part in zip(b.faces, loose_parts(b)):
        key = frozenset(tuple(round(x, 3) for x in v.co) for v in f.verts)
        if key in seen or f.normal.length < 0.5:
            continue
        seen.add(key)
        c = np.array(f.calc_center_median())
        c[2] = min(v.co.z for v in f.verts)
        color = look(names[f.material_index], c, np.array(f.normal), part)
        mesh.face(turned([v.co for v in f.verts]), turned(f.normal), np.array(color))
    return mesh


def wheel(b, names, color):
    """Its mesh around the axle, and where the axle is."""
    p = np.array([v.co for v in b.verts])
    middle = (p.min(0) + p.max(0)) / 2
    mesh = Mesh()
    for f in b.faces:
        radius = np.hypot(*(np.array(f.calc_center_median()) - middle)[[0, 2]])
        size = (p.max(0) - p.min(0))[2] / 2
        mesh.face(turned([v.co - __import__("mathutils").Vector(middle) for v in f.verts]), turned(f.normal), np.array(STEEL if radius > size * 0.84 else color))
    return mesh, turned(middle)


# ------------------------------------------------------------ write a glb ----
class Glb:
    def __init__(self):
        self.blob, self.views, self.accessors, self.meshes, self.nodes, self.materials, self.images, self.textures = bytearray(), [], [], [], [], [], [], []

    def put(self, data, target=None):
        self.blob.extend(b"\0" * (-len(self.blob) % 4))
        self.views.append({"buffer": 0, "byteOffset": len(self.blob), "byteLength": len(data), **({"target": target} if target else {})})
        self.blob.extend(data)
        return len(self.views) - 1

    def accessor(self, a, kind, code, target, **more):
        self.accessors.append({"bufferView": self.put(a.tobytes(), target), "componentType": code, "count": len(a) if a.ndim > 1 else a.size, "type": kind, **more})
        return len(self.accessors) - 1

    def material(self, name, jpg=None):
        m = {"name": name, "pbrMetallicRoughness": {"metallicFactor": 0.0}}
        if jpg:
            self.images.append({"bufferView": self.put(jpg), "mimeType": "image/jpeg"})
            self.textures.append({"source": len(self.images) - 1, "sampler": 0})
            m["pbrMetallicRoughness"]["baseColorTexture"] = {"index": len(self.textures) - 1}
        self.materials.append(m)
        return len(self.materials) - 1

    def surface(self, p, n, i, material, uv=None, color=None):
        p = p.astype("<f4")
        at = {"POSITION": self.accessor(p, "VEC3", 5126, 34962, min=p.min(0).tolist(), max=p.max(0).tolist())}
        if n is not None:
            at["NORMAL"] = self.accessor((n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)).astype("<f4"), "VEC3", 5126, 34962)
        if uv is not None:
            at["TEXCOORD_0"] = self.accessor(uv.astype("<f4"), "VEC2", 5126, 34962)
        if color is not None:
            at["COLOR_0"] = self.accessor((np.clip(color, 0, 1) * 255).round().astype("u1"), "VEC4", 5121, 34962, normalized=True)
        small = len(p) < 65536
        return {"attributes": at, "indices": self.accessor(i.reshape(-1).astype("<u2" if small else "<u4"), "SCALAR", 5123 if small else 5125, 34963), "material": material}

    def node(self, name, surfaces, at=(0, 0, 0)):
        self.meshes.append({"name": name, "primitives": surfaces})
        self.nodes.append({"name": name, "mesh": len(self.meshes) - 1, "translation": [float(v) for v in at]})
        print("  %-14s %6d triangles" % (name, sum(self.accessors[s["indices"]]["count"] // 3 for s in surfaces)))

    def add(self, name, mesh, material, at=(0, 0, 0)):
        p, n, c, i = mesh.arrays()
        self.node(name, [self.surface(p, n, i, material, color=c)], at)

    def save(self, path):
        doc = {"asset": {"version": "2.0", "generator": "tools/build_railway.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(self.nodes)))}],
               "nodes": self.nodes, "meshes": self.meshes, "materials": self.materials, "bufferViews": self.views, "accessors": self.accessors, "buffers": [{"byteLength": 0}]}
        if self.images:
            doc.update(images=self.images, textures=self.textures, samplers=[{"magFilter": 9729, "minFilter": 9987}])
        self.blob.extend(b"\0" * (-len(self.blob) % 4))
        doc["buffers"][0]["byteLength"] = len(self.blob)
        text = json.dumps(doc, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(self.blob)) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(self.blob), b"BIN\0") + self.blob)
        print(path, os.path.getsize(path), "bytes")


os.makedirs(OUT, exist_ok=True)
train = Glb()
PAINT = train.material("TrainPaint")
INSIDE = train.material("TrainInside")
GLASS = train.material("TrainGlass")
TIMBER = train.material("StationTimber")

# ---------------------------------------------------------- engine and tender --
def engine_look(name, c, n, part):
    low, high = part
    size = high - low
    if 1.0 < c[0] and low[2] > 1.2 and size[0] > 2:  # The cab, with its roof.
        return ROOF if c[2] > 2.9 else (SAGE if abs(n[2]) < 0.5 else FRAME)
    if c[0] < -3.35 and c[2] < 0.75:  # Cow-catcher.
        return RED
    if low[2] > 2.2 and size[0] < 1.1:  # Domes, bell and chimney; brass where they are widest.
        if low[0] < -2.4:
            return BRASS if c[2] > 3.3 else IRON
        return BRASS if low[0] > -1.3 and c[2] > low[2] + size[2] * 0.55 or low[0] < -1.3 else IRON
    if low[2] > 2.05 and size[0] > 3:  # Hand rails.
        return BRASS
    if size[0] > 4 and low[2] > 0.7:  # Boiler, with its bands.
        return STEEL if name == "Grey" else (0.255, 0.30, 0.275)
    if low[0] < -3.0 and size[0] < 0.1:
        return BRASS
    return STEEL if name == "Grey" else IRON


def tender_look(name, c, n, part):
    low, high = part
    if name == "Grey" and high[0] - low[0] > 3:
        return SAGE if abs(n[2]) < 0.75 else FRAME
    if high[0] - low[0] > 4:
        return FRAME
    if low[0] > -0.9 and low[2] > 2:
        return (0.17, 0.165, 0.17)  # Coal.
    return FRAME if low[2] < 0.7 and high[2] > 1.6 else IRON


for name, file, body, look in (("Loco", "Locomotive_Front", "Locomotive", engine_look), ("Tender", "Locomotive_CoalTender", "CoalTender", tender_look)):
    parts = load(file)
    train.add(name, paint(*parts[body], look), PAINT)
    for k, wheels in enumerate(sorted(w for w in parts if "heel" in w)):
        mesh, at = wheel(*parts[wheels], RED if "Big" in wheels else IRON)
        train.add("%sWheels%d" % (name, k), mesh, PAINT, at)

# ----------------------------------------------------------------- the wagon --
WINDOWS = [-3.19, -2.28, -1.37, -0.46, 0.45, 1.36, 2.27, 3.175]
HALF, WIDER = 0.31, 0.405
SILL, LINTEL = 1.28, 2.10  # Of the opening, once stretched.
HOLE = 0.265 * WIDER / HALF
DOOR = 0.88

xs, xt = [-3.95], [-3.95]
for w in WINDOWS:
    xs += [w - HALF, w + HALF]; xt += [w - WIDER, w + WIDER]
xs.append(3.95); xt.append(3.95)

parts = load("Locomotive_PassengerWagon")
b, names = parts["Locomotive_PassengerWagon"]
for v in b.verts:
    if abs(v.co.y) > 0.55 and v.co.z < 2.345:
        v.co.x = np.interp(v.co.x, xs, xt)
        v.co.z = np.interp(v.co.z, [0.9, 1.41, 1.96, 2.33], [0.9, SILL, LINTEL, 2.33])
for x in (-DOOR, DOOR):
    bmesh.ops.bisect_plane(b, geom=list(b.verts) + list(b.edges) + list(b.faces), plane_co=(x, 0, 0), plane_no=(1, 0, 0))
for z in (0.55, 2.30):
    bmesh.ops.bisect_plane(b, geom=list(b.verts) + list(b.edges) + list(b.faces), plane_co=(0, 0, z), plane_no=(0, 0, 1))
def in_room(f):
    """Whether any part of it stands where the room comes: it had a corridor."""
    p = [np.array(v.co) for v in f.verts]
    if min(q[2] for q in p) < 0.62 and max(abs(q[0]) for q in p) > 3.5:
        return False  # The skirt's corners.
    for i in range(13):
        for k in range(13 - i):
            x, y, z = p[0] + (p[1] - p[0]) * i / 12 + (p[2] - p[0]) * k / 12
            if abs(x) < 3.46 and abs(y) < 0.825 and 0.62 < z < 2.27:
                return True
    return False


gone = []
for f in b.faces:
    c = f.calc_center_median()
    if names[f.material_index] == "Windows" or (abs(c.x) < DOOR and 0.55 < c.z < 2.30 and abs(c.y) > 0.5) \
            or in_room(f) \
            or (abs(c.x) > 3.5 and abs(c.z - 0.9) < 0.02 and f.normal.z < -0.9):
        gone.append(f)
bmesh.ops.delete(b, geom=gone, context="FACES")
coach = paint(b, names, lambda name, c, n, part: {"LightWood": WOOD, "Green": SAGE, "DarkGreen": FRAME, "Grey": VENT, "Red": ROOF if c[2] > 2.2 else (IRON if c[2] < 0.6 and abs(c[1]) < 0.4 else RED)}[name])
for side in (-1, 1):
    def y(a, z1, z2, c):  # A box given by its distance from the middle, on this side.
        low, high = sorted((side * a[0], side * a[1]))
        return (c[0], low, z1), (c[1], high, z2)
    def add(a, z1, z2, x1, x2, color):
        low, high = y(a, z1, z2, (x1, x2))
        q = turned([low, high]); coach.box(q.min(0), q.max(0), color)
    for x in (-DOOR, DOOR):
        add((0.84, 1.03), 0.52, 2.32, x - 0.03, x + 0.03, FRAME)
    add((0.84, 1.03), 0.50, 0.57, -DOOR + 0.03, DOOR - 0.03, WOOD)
    for x1, x2 in ((-3.5, -DOOR), (DOOR, 3.5)):  # Behind a gap in the skirt.
        add((0.86, 0.90), 0.44, 0.86, x1, x2, FRAME)
    add((0.84, 1.03), 2.26, 2.33, -DOOR + 0.03, DOOR - 0.03, FRAME)
    add((1.06, 1.10), 2.29, 2.35, -1.95, 1.95, FRAME)  # The rail the doors hang on.
    add((0.92, 1.17), 0.31, 0.36, -0.80, 0.80, WOOD)  # A step.
    for x in (-0.55, 0.55):
        add((0.90, 1.12), 0.25, 0.31, x - 0.03, x + 0.03, IRON)
train.add("Coach", coach, PAINT)

leaf = Mesh()  # Seen from both sides; its pane is in the glass.
def leaf_box(z1, z2, x1, x2, y1, y2, color):
    leaf.box((y1, z1, x1), (y2, z2, x2), color)
for x1, x2, z1, z2 in ((-0.47, -0.29, 0.56, 2.28), (0.29, 0.47, 0.56, 2.28), (-0.29, 0.29, 0.56, 1.24), (-0.29, 0.29, 2.10, 2.28)):
    leaf_box(z1, z2, x1, x2, -0.02, 0.02, SAGE)
for x1, x2, z1, z2 in ((-0.33, -0.29, 1.20, 2.14), (0.29, 0.33, 1.20, 2.14), (-0.33, 0.33, 1.20, 1.24), (-0.33, 0.33, 2.10, 2.14), (-0.36, 0.36, 0.66, 0.70), (-0.36, 0.36, 1.10, 1.14), (-0.36, -0.32, 0.66, 1.14), (0.32, 0.36, 0.66, 1.14)):
    leaf_box(z1, z2, x1, x2, -0.032, 0.032, FRAME)
leaf_box(1.36, 1.62, 0.355, 0.385, -0.06, 0.06, BRASS)
train.add("Leaf", leaf, PAINT)

# The room: unlit paint, so its light is put in here.
room = Mesh()
FLOOR, SEAT_Y = 0.60, 1.05
def light(q, n):
    up = np.clip((q[:, 1] - FLOOR) / 1.7, 0, 1)
    face = 1.0 if abs(n[0]) > 0.5 else (0.98 if n[1] < -0.5 else (0.90 if n[1] > 0.5 else 0.80))
    return face * (0.74 + 0.26 * up ** 0.8)
CREAM, PANEL, PLANK, CLOTH, CURTAIN = (0.88, 0.80, 0.66), (0.60, 0.43, 0.29), (0.50, 0.37, 0.27), (0.60, 0.33, 0.26), (0.84, 0.70, 0.46)
WALL = 0.835
def inner(x1, x2, z1, z2, side, color, out=WALL):
    q = np.array([[side * out, z1, x1], [side * out, z1, x2], [side * out, z2, x2], [side * out, z2, x1]])
    k = light(q, np.array([1, 0, 0]))
    room.face(q, (-side, 0, 0), [np.array(color) * s for s in k])
def inside_box(x1, x2, z1, z2, y1, y2, side, color):
    a, c = sorted((side * y1, side * y2))
    room.box((a, z1, x1), (c, z2, x2), color, shade=light)
for side in (-1, 1):
    edges = [-3.47]
    for w in WINDOWS:
        if abs(w) > DOOR:
            edges += [w - HOLE, w + HOLE]
    left = [e for e in edges if e < 0] + [-DOOR]
    right = [DOOR] + [e for e in edges if e > 0] + [3.47]
    for row in (left, right):
        for k in range(0, len(row), 2):
            inner(row[k], row[k + 1], 1.12, 2.30, side, CREAM)
        inner(row[0], row[-1], FLOOR, 1.12, side, PANEL)
        for k in range(1, len(row) - 1, 2):
            inner(row[k], row[k + 1], 1.12, SILL, side, CREAM)
            inner(row[k], row[k + 1], LINTEL, 2.30, side, CREAM)
            for x in (row[k], row[k + 1]):  # Gathered curtains at both sides.
                t = 1 if x == row[k] else -1
                for j in range(3):
                    x1 = x - 0.045 * t + j * 0.034 * t
                    inside_box(min(x1, x1 + 0.034 * t), max(x1, x1 + 0.034 * t), SILL - 0.06, LINTEL + 0.02, 0.79 - 0.012 * (j % 2), 0.825, side, np.array(CURTAIN) * (1.0, 0.86, 0.96)[j])
            inside_box(row[k] - 0.07, row[k + 1] + 0.07, LINTEL + 0.01, LINTEL + 0.035, 0.775, 0.80, side, BRASS)
            inside_box(row[k] - 0.05, row[k + 1] + 0.05, SILL - 0.05, SILL - 0.01, 0.76, WALL, side, WOOD)
        inside_box(row[0], row[-1], 1.10, 1.135, 0.80, WALL, side, WOOD)
        inside_box(row[0], row[-1], FLOOR, FLOOR + 0.08, 0.80, WALL, side, FRAME)
        # The rack for luggage.
        inside_box(row[0] + 0.05, row[-1] - 0.05, 2.215, 2.235, 0.56, 0.58, side, BRASS)
        inside_box(row[0] + 0.05, row[-1] - 0.05, 2.215, 2.235, 0.69, 0.71, side, BRASS)
        for x in np.linspace(row[0] + 0.1, row[-1] - 0.1, 4):
            inside_box(x - 0.012, x + 0.012, 2.20, 2.215, 0.56, WALL, side, BRASS)
    inner(-DOOR, DOOR, 2.28, 2.30, side, CREAM)
    inside_box(-DOOR, DOOR, FLOOR - 0.03, FLOOR, WALL, 1.03, side, PLANK)
    for x in (-DOOR - 0.04, DOOR + 0.0):
        inside_box(x, x + 0.04, FLOOR, 2.28, 0.80, 0.86, side, WOOD)
    # Benches for two rows of travellers, all looking ahead; one of them is hers.
    for x in (-3.02, -2.08, -1.17, 1.62, 2.53, 3.40):
        inside_box(x - 0.50, x - 0.06, 0.90, 1.04, 0.30, 0.80, side, CLOTH)
        inside_box(x - 0.46, x - 0.40, FLOOR, 0.90, 0.36, 0.42, side, WOOD)
        inside_box(x - 0.12, x - 0.06, FLOOR, 0.90, 0.36, 0.42, side, WOOD)
        inside_box(x - 0.08, x - 0.01, 0.98, 1.42, 0.30, 0.80, side, CLOTH)
        inside_box(x - 0.09, x + 0.00, 1.42, 1.46, 0.30, 0.80, side, WOOD)
        inside_box(x - 0.09, x + 0.00, 0.86, 1.46, 0.27, 0.30, side, WOOD)
        inside_box(x - 0.03, x + 0.01, 0.98, 1.40, 0.31, 0.79, side, WOOD)
# Floor boards, vaulted ceiling with ribs and lamps, the end walls with their doors.
for k in range(8):
    y1 = -WALL + k * WALL / 4
    room.quad((y1, FLOOR, -3.47), (y1 + WALL / 4, FLOOR, -3.47), (y1 + WALL / 4, FLOOR, 3.47), (y1, FLOOR, 3.47), np.array(PLANK) * (0.80 + 0.07 * (k % 2)), (0, 1, 0))
arch = [(WALL * math.sin(a), 2.29 + 0.36 * (math.cos(a) if abs(a) < 1.57 else 0)) for a in np.linspace(-math.pi / 2, math.pi / 2, 9)]
for (y1, z1), (y2, z2) in zip(arch, arch[1:]):
    k = 0.80 + 0.12 * abs(y1 + y2) / 2 / WALL
    room.quad((y1, z1, -3.47), (y2, z2, -3.47), (y2, z2, 3.47), (y1, z1, 3.47), np.array((0.92, 0.85, 0.72)) * k, (0, -1, 0))
    for x in (-2.75, -0.94, 0.94, 2.75):
        room.quad((y1 * 0.985, z1 - 0.03, x - 0.03), (y2 * 0.985, z2 - 0.03, x - 0.03), (y2 * 0.985, z2 - 0.03, x + 0.03), (y1 * 0.985, z1 - 0.03, x + 0.03), np.array(WOOD) * 0.85, (0, -1, 0))
        for d in (-0.03, 0.03):
            room.quad((y1 * 0.985, z1 - 0.03, x + d), (y2 * 0.985, z2 - 0.03, x + d), (y2, z2, x + d), (y1, z1, x + d), np.array(WOOD) * 0.7, (0, 0, d))
for end in (-1, 1):
    x = 3.47 * end
    q = [(-WALL, FLOOR, x), (WALL, FLOOR, x), (WALL, 1.12, x), (-WALL, 1.12, x)]
    room.face(q, (0, 0, -end), [np.array(PANEL) * s for s in (0.72, 0.72, 0.82, 0.82)])
    room.face([(-WALL, 1.12, x), (WALL, 1.12, x)] + [(y, z, x) for y, z in arch[::-1]], (0, 0, -end), np.array(CREAM) * 0.80)
    def on_wall(y1, y2, z1, z2, thick, color):
        a, c = sorted((x, x - end * thick)); room.box((y1, z1, a), (y2, z2, c), np.array(color) * 0.85)
    on_wall(-0.37, 0.37, FLOOR, 2.22, 0.035, WOOD)
    on_wall(-0.31, 0.31, FLOOR + 0.04, 2.16, 0.05, PANEL)
    on_wall(-0.21, 0.21, 1.36, 2.02, 0.055, (0.80, 0.82, 0.80))
    on_wall(0.22, 0.26, 1.18, 1.30, 0.09, BRASS)
for x in (-1.85, 0.0, 1.85):
    room.box((-0.10, 2.57, x - 0.10), (0.10, 2.63, x + 0.10), np.array(BRASS) * 0.8)
    room.box((-0.075, 2.49, x - 0.075), (0.075, 2.57, x + 0.075), (1.0, 0.95, 0.78))
train.add("CoachInside", room, INSIDE)

panes, leaf_pane = Mesh(), Mesh()
for side in (-1, 1):
    for w in WINDOWS:
        if abs(w) > DOOR:
            panes.quad((side * 0.875, SILL, w - HOLE), (side * 0.875, SILL, w + HOLE), (side * 0.875, LINTEL, w + HOLE), (side * 0.875, LINTEL, w - HOLE), (1, 1, 1), (side, 0, 0))
leaf_pane.quad((0, 1.24, -0.29), (0, 1.24, 0.29), (0, 2.10, 0.29), (0, 2.10, -0.29), (1, 1, 1), (1, 0, 0))
train.add("CoachGlass", panes, GLASS)
train.add("LeafGlass", leaf_pane, GLASS)
for k, wheels in enumerate(("FrontWheels", "BackWheels")):
    mesh, at = wheel(*parts[wheels], IRON)
    train.add("CoachWheels%d" % k, mesh, PAINT, at)

# ----------------------------------------------------------------- the track --
def read(path):
    data = open(path, "rb").read()
    n = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + n]), data[28 + n:]


def view(j, data, i):
    a = j["accessors"][i]
    v = j["bufferViews"][a["bufferView"]]
    t = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
    c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    size, start = np.dtype(t).itemsize * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)
    step = v.get("byteStride", size)  # Several kinds may lie woven into each other.
    rows = np.lib.stride_tricks.as_strided(np.frombuffer(data, "u1")[start:], (a["count"], size), (step, 1))
    return np.frombuffer(rows.tobytes(), t).reshape(-1, c)


SCALE, BASE = 1.7, 0.28
STRUT, PILE = (0.40, 0.31, 0.24), (0.33, 0.26, 0.21)
j, data = read(os.path.join(STATION_SRC, "rel-kenney", "railroad-straight.glb"))
q = j["meshes"][0]["primitives"][0]
P, N, UV = (view(j, data, q["attributes"][k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
I = view(j, data, q["indices"]).reshape(-1, 3)
palette = np.asarray(Image.open(os.path.join(STATION_SRC, "rel-kenney", "Textures", "colormap.png")).convert("RGB")).astype(float) / 255
own = palette[(UV[:, 1] * palette.shape[0]).astype(int) % palette.shape[0], (UV[:, 0] * palette.shape[1]).astype(int) % palette.shape[1]]
wood = own[:, 0] > own[:, 2]
look = np.where(wood[:, None], own * [0.60, 0.72, 0.80], own * [0.86, 0.84, 0.74])


def cut(points, normal, color, mesh, places):
    """A flat face, cut across the line so that it can follow a bend."""
    polygon = [np.array(p, float) for p in points]
    for z in places + [None]:
        if z is None or max(p[2] for p in polygon) <= z + 1e-6:
            mesh.face(polygon, normal, color)
            return
        if min(p[2] for p in polygon) >= z - 1e-6:
            continue
        near, far = [], []
        for a, b2 in zip(polygon, polygon[1:] + polygon[:1]):
            (near if a[2] <= z else far).append(a)
            if (a[2] - z) * (b2[2] - z) < 0:
                m = a + (b2 - a) * ((z - a[2]) / (b2[2] - a[2]))
                near.append(m); far.append(m)
        mesh.face(near, normal, color)
        polygon = far


def timber(mesh, z1, z2, places):
    for x in (-0.52, 0.52):
        for face in range(4):
            a, b2 = [(x - 0.08, -0.18), (x + 0.08, -0.18), (x + 0.08, 0.0), (x - 0.08, 0.0)][face], [(x + 0.08, -0.18), (x + 0.08, 0.0), (x - 0.08, 0.0), (x - 0.08, -0.18)][face]
            n = [(0, -1, 0), (1, 0, 0), (0, 1, 0), (-1, 0, 0)][face]
            cut([(a[0], BASE + a[1], z1), (b2[0], BASE + b2[1], z1), (b2[0], BASE + b2[1], z2), (a[0], BASE + a[1], z2)], n, STRUT, mesh, places)
    mesh.box((-0.95, BASE - 0.36, -0.10), (0.95, BASE - 0.18, 0.10), STRUT)
    for side in (-1, 1):  # Leaning piles, down into the sea's bed.
        t, u = np.array([side * 0.64, 0.05]), np.array([side * 0.88, -2.0])
        for dx, dz, n in ((0.1, None, (1, 0, 0)), (-0.1, None, (-1, 0, 0)), (None, 0.1, (0, 0, 1)), (None, -0.1, (0, 0, -1))):
            if dz is None:
                q4 = [(t[0] + dx, t[1], -0.1), (t[0] + dx, t[1], 0.1), (u[0] + dx, u[1], 0.1), (u[0] + dx, u[1], -0.1)]
            else:
                q4 = [(t[0] - 0.1, t[1], dz), (t[0] + 0.1, t[1], dz), (u[0] + 0.1, u[1], dz), (u[0] - 0.1, u[1], dz)]
            mesh.quad(*q4, PILE, n)


HALF_PIECE = 2 * SCALE
track = Mesh()
places = [-HALF_PIECE / 2, 0.0, HALF_PIECE / 2]
sleeper = {}
for t in I:
    p = P[t] * SCALE + [0, BASE, -HALF_PIECE]
    n = np.cross(p[1] - p[0], p[2] - p[0])
    if np.linalg.norm(n) < 1e-9:
        continue
    n = n / np.linalg.norm(n) * (1 if np.dot(n, N[t].sum(0)) > 0 else -1)
    c = look[t].mean(0)
    if wood[t[0]]:
        k = round((P[t][:, 2].mean() - 0.333) / 0.667)
        c = c * sleeper.setdefault(k, rng.uniform(0.86, 1.14))
        track.face(p, n, c)
    else:
        cut(p, n, c, track, places)
timber(track, -HALF_PIECE - 0.02, HALF_PIECE + 0.02, places)
train.add("Track", track, TIMBER)

far = Mesh()
steel, plank = look[~wood & (P[:, 1] > 0.09)].mean(0), look[wood].mean(0)
for x in (-0.30 * SCALE, 0.30 * SCALE):
    for y1, y2, x1, x2, n in ((0.17, 0.17, x - 0.085, x + 0.085, (0, 1, 0)), (0.0, 0.17, x - 0.085, x - 0.085, (-1, 0, 0)), (0.0, 0.17, x + 0.085, x + 0.085, (1, 0, 0))):
        cut([(x1, BASE + y1, -HALF_PIECE), (x2, BASE + y2, -HALF_PIECE), (x2, BASE + y2, HALF_PIECE), (x1, BASE + y1, HALF_PIECE)], n, steel, far, [0.0])
for k in range(6):
    z = (0.333 + 0.667 * k) * SCALE - HALF_PIECE
    far.quad((-0.85, BASE + 0.085, z - 0.21), (0.85, BASE + 0.085, z - 0.21), (0.85, BASE + 0.085, z + 0.21), (-0.85, BASE + 0.085, z + 0.21), plank, (0, 1, 0))
timber(far, -HALF_PIECE, HALF_PIECE, [0.0])
train.add("TrackFar", far, TIMBER)
train.save(os.path.join(OUT, "train.glb"))

# -------------------------------------------------------------- the mountain --
PEAK, TURN = 0.30, math.radians(55)  # The two summits stand side by side seen from the station.
j, data = read(os.path.join(SRC, "gunung", "model", "twin-peaks.glb"))
c, s = math.cos(TURN), math.sin(TURN)
spin = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
peaks = Glb()
surfaces, cloud, tris, seen = [], [], [], []
TINTS = {}  # As in FarIsland.gd: tint and share of meadow green, for the far version.
for line in open(os.path.join(OUT, "..", "FarIsland.gd")):
    for name, r, g, b, m in re.findall(r'"Peak(\w+)": \[Vector3\(([\d.]+), ([\d.]+), ([\d.]+)\), ([\d.]+)\]', line):
        TINTS[name] = (np.array([float(r), float(g), float(b)]), float(m))
# Where rock meets grass the two share corners: those are marked, and the shader
# lets the green run out into the rock instead of ending along the triangles.
lawn = set()
for q in j["meshes"][0]["primitives"]:
    if "Grass" in j["materials"][q["material"]]["name"]:
        lawn |= set(map(tuple, view(j, data, q["attributes"]["POSITION"])[np.unique(view(j, data, q["indices"]))].round(2).tolist()))
for q in j["meshes"][0]["primitives"]:
    name = j["materials"][q["material"]]["name"]
    if name == "Ground_Base":
        continue  # The island's own ground takes its place.
    p = view(j, data, q["attributes"]["POSITION"]) @ spin.T * PEAK
    n = view(j, data, q["attributes"]["NORMAL"]) @ spin.T
    i = view(j, data, q["indices"]).reshape(-1, 3)
    green = np.array([tuple(v) in lawn for v in view(j, data, q["attributes"]["POSITION"]).round(2).tolist()], float)
    print("  %-14s %5.1f %% of the corners on grass" % (name, green.mean() * 100))
    green = np.stack([green, green, green, np.ones(len(green))], 1)
    # Nothing of what lies deep under the ground is ever seen.
    i = i[p[i][:, :, 1].max(1) > -0.4]
    used, back = np.unique(i, return_inverse=True)
    image = j["images"][j["textures"][j["materials"][q["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]
    v = j["bufferViews"][image["bufferView"]]
    picture = Image.open(io.BytesIO(data[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]])).convert("RGB")
    picture = picture.resize((256, 256), Image.LANCZOS)
    jpg = io.BytesIO(); picture.save(jpg, "JPEG", quality=84, optimize=True)
    surfaces.append(peaks.surface(p[used], n[used], back.reshape(-1, 3), peaks.material("Peak" + name, jpg.getvalue()), uv=view(j, data, q["attributes"]["TEXCOORD_0"])[used], color=green[used]))
    # The far version has one colour per corner instead of a picture.
    soft = np.asarray(picture.resize((24, 24), Image.LANCZOS), float) / 255
    soft = np.where(soft <= 0.04045, soft / 12.92, ((soft + 0.055) / 1.055) ** 2.4)
    uv = view(j, data, q["attributes"]["TEXCOORD_0"])
    spot = np.floor((uv % 1.0) * 24).astype(int) % 24
    rgb = np.sqrt(np.clip(soft[spot[:, 1], spot[:, 0]] * TINTS[name][0], 0, 1))
    seen.append((p, i, np.concatenate([rgb, np.full((len(rgb), 1), TINTS[name][1])], 1)))
    tris.append(p[i])
peaks.node("Peaks", surfaces)

# Seen from the other island, a tenth of the triangles and one surface.
b = bmesh.new()
paint_layer = b.loops.layers.float_color.new("paint")
known = {}
for p, i, colors in seen:
    for t in i:
        corners = []
        for k in t:
            key = tuple(p[k].round(3).tolist())
            if key not in known:
                known[key] = b.verts.new(p[k].tolist())
            corners.append(known[key])
        if len(set(corners)) < 3 or b.faces.get(corners):
            continue
        f = b.faces.new(corners)
        for loop, k in zip(f.loops, t):
            loop[paint_layer] = colors[k].tolist()
far_mesh = bpy.data.meshes.new("far"); b.to_mesh(far_mesh); b.free()
thing = bpy.data.objects.new("far", far_mesh); bpy.context.scene.collection.objects.link(thing)
less = thing.modifiers.new("less", "DECIMATE"); less.ratio = 0.11
done = thing.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
done.calc_loop_triangles()
P2 = np.array([v.co for v in done.vertices]); N2 = np.array([v.normal for v in done.vertices])
paints = np.zeros((len(P2), 4)); share = np.zeros(len(P2))
layer = done.attributes["paint"].data
for loop in done.loops:
    paints[loop.vertex_index] += layer[loop.index].color; share[loop.vertex_index] += 1
paints /= np.maximum(share, 1)[:, None]
# Half flat, half round: the ridges stay crisp.
corner = np.array([t.vertices for t in done.loop_triangles])
flat = np.repeat(np.array([t.normal for t in done.loop_triangles]), 3, 0)
corner = corner.reshape(-1)
peaks.node("PeaksFar", [peaks.surface(P2[corner], flat * 0.7 + N2[corner] * 0.3, np.arange(len(corner)).reshape(-1, 3), peaks.material("PeakFar"), color=paints[corner])])

# Its height from above on a grid, for walking against it and for its foot.
tris = np.concatenate(tris)
STEP = 0.5
low = np.floor(tris.min((0, 1))[[0, 2]] / STEP) * STEP
size = (np.ceil((tris.max((0, 1))[[0, 2]] - low) / STEP)).astype(int) + 1
height = np.full(size, -1.0)
for t in tris:
    a, b2, c2 = t[:, [0, 2]]
    d = (b2[0] - a[0]) * (c2[1] - a[1]) - (c2[0] - a[0]) * (b2[1] - a[1])
    if abs(d) < 1e-9:
        continue
    lo = np.ceil((t[:, [0, 2]].min(0) - low) / STEP).astype(int); hi = np.floor((t[:, [0, 2]].max(0) - low) / STEP).astype(int)
    if (hi < lo).any():
        continue
    x, z = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1), indexing="ij")
    px, pz = low[0] + x * STEP, low[1] + z * STEP
    u = ((px - a[0]) * (c2[1] - a[1]) - (c2[0] - a[0]) * (pz - a[1])) / d
    w = ((b2[0] - a[0]) * (pz - a[1]) - (px - a[0]) * (b2[1] - a[1])) / d
    ok = (u >= -1e-6) & (w >= -1e-6) & (u + w <= 1 + 1e-6)
    y = t[0, 1] + u * (t[1, 1] - t[0, 1]) + w * (t[2, 1] - t[0, 1])
    height[x[ok], z[ok]] = np.maximum(height[x[ok], z[ok]], y[ok])


def height_at(x, z):
    i, k = round((x - low[0]) / STEP), round((z - low[1]) / STEP)
    return height[i, k] if 0 <= i < size[0] and 0 <= k < size[1] else -1.0


RAYS = 72
rim = []  # Metres from its middle to where it rises out of the ground, all around.
for k in range(RAYS):
    a = k / RAYS * math.tau
    r = 60.0
    while r > 5 and height_at(math.cos(a) * r, math.sin(a) * r) < 0.45:
        r -= 0.25
    rim.append(round(r, 2))
solid = np.zeros((0, 3)); index = []
COARSE = 5
nx, nz = (size[0] + COARSE - 1) // COARSE, (size[1] + COARSE - 1) // COARSE
grid = np.array([[(low[0] + x * COARSE * STEP, height[min(x * COARSE, size[0] - 1), min(z * COARSE, size[1] - 1)], low[1] + z * COARSE * STEP) for z in range(nz)] for x in range(nx)])
for x in range(nx - 1):
    for z in range(nz - 1):
        if max(grid[x, z, 1], grid[x + 1, z, 1], grid[x, z + 1, 1], grid[x + 1, z + 1, 1]) > 0.3:
            i = [x * nz + z, (x + 1) * nz + z, (x + 1) * nz + z + 1, x * nz + z + 1]
            index += [[i[0], i[2], i[1]], [i[0], i[3], i[2]]]
used, back = np.unique(np.array(index), return_inverse=True)
peaks.node("PeaksSolid", [peaks.surface(grid.reshape(-1, 3)[used], None, back.reshape(-1, 3), peaks.material("PeakSolid"))])
peaks.save(os.path.join(OUT, "mountain.glb"))
with open(os.path.join(OUT, "mountain.json"), "w") as f:
    json.dump({"rim": rim, "top": round(float(tris[:, :, 1].max()), 2)}, f, separators=(",", ":"))
print("summit", tris[:, :, 1].max(), "rim", min(rim), max(rim), "reach x", max(abs(rim[k] * math.cos(k / RAYS * math.tau)) for k in range(RAYS)), "z", max(abs(rim[k] * math.sin(k / RAYS * math.tau)) for k in range(RAYS)))
