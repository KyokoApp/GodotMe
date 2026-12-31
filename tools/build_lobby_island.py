"""Plans the lobby island (Pulau Lobby) from the owner's round map sketch.

    python tools/build_lobby_island.py

Reads the real Medieval Village kit meshes in game/game/world/kitmodels and the
low-poly fruit pack exports in game/game/world/fruitmodels, measures their
bounding boxes, and writes the island as pure data the game only instances:

  game/game/world/lobby/lobby.json    zones, piece transforms, plots, props
  game/game/world/lobby/ground.png    R sand, G path, B baked shade, A 1-earth

Every offset in the output is derived from a mesh the game already owns, so the
joints between walls, roofs, gables and chimneys are measured, not guessed.
The layout follows the plan: a round mesa ringed by a cliff (Tebing), the
teleport tower in the middle (her respawn point), the housing district
(Perumahan) along ring roads and alleys, and the market (Pasar) at bottom
right, i.e. east and south of the tower.
"""

import json
import math
import os
import random
import struct

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "game", "world")
KIT = os.path.join(ROOT, "kitmodels")
OUT_DIR = os.path.join(ROOT, "lobby")
WORLD = 300.0          # metres the mask and the ground shader span
MASK_METRES = 0.4      # ground.png pixels per metre
PREVIEW = "/tmp/lobby_preview.png"

# ---------------------------------------------------------------- geometry --
PLATEAU = 2.2          # the flat village floor
RIM = 8.6              # top of the cliff ring; walkable, so it is the overlook
RAMP = (86.0, 103.0)   # meadow rises to the rim
RIM_RING = (103.0, 107.4)
FACE = (107.4, 111.6)  # the cliff itself
WATERLINE = 112.0      # beach_half = beach_corner = radius gives a circle
BEACH_WIDTH = 5.0
WALK_LIMIT = 107.0     # she may reach the lip, not go over it

WALL_H = 3.12          # one kit wall course
DIP = 0.55             # how far a roof's eave hangs below the wall top
GABLE_LIFT = 0.05      # brick gable front sits this far under the wall top
PAVE_LIFT = 0.10       # paving tiles above the plateau
FLOOR_LIFT = 0.16      # interior planks above the plateau

rng = random.Random(20261230)

# ------------------------------------------------------------------- meshes --

_CACHE = {}
_POINTS = {}


def read_positions(path):
    """Every mesh vertex of a single-file glb, as a list of (x, y, z)."""
    if path in _POINTS:
        return _POINTS[path]
    with open(path, "rb") as handle:
        data = handle.read()
    if data[:4] != b"glTF":
        raise ValueError("not a glb: " + path)
    json_len = struct.unpack_from("<I", data, 12)[0]
    spec = json.loads(data[20:20 + json_len])
    cursor = 20 + json_len  # header, the json chunk's own header, then its body
    bin_body = b""
    while cursor + 8 <= len(data):
        chunk_len, chunk_type = struct.unpack_from("<II", data, cursor)
        if chunk_type == 0x004E4942:  # 'BIN'
            bin_body = data[cursor + 8:cursor + 8 + chunk_len]
        cursor += 8 + chunk_len + ((-chunk_len) % 4)
    base = 0
    for buf in spec.get("buffers", []):
        if "uri" not in buf:
            base = buf.get("byteOffset", 0)
    points = []
    for mesh in spec.get("meshes", []):
        for prim in mesh["primitives"]:
            acc = spec["accessors"][prim["attributes"]["POSITION"]]
            if acc.get("componentType") != 5126 or acc.get("type") != "VEC3":
                continue
            view = spec["bufferViews"][acc["bufferView"]]
            start = base + view.get("byteOffset", 0) + acc.get("byteOffset", 0)
            stride = view.get("byteStride") or 12
            for i in range(acc["count"]):
                points.append(struct.unpack_from("<fff", bin_body, start + i * stride))
    _POINTS[path] = points
    return points


def box(name):
    """(mins, maxs) of a kit module, measured once."""
    if name not in _CACHE:
        points = read_positions(os.path.join(KIT, name + ".glb"))
        mins = [min(p[i] for p in points) for i in range(3)]
        maxs = [max(p[i] for p in points) for i in range(3)]
        _CACHE[name] = (mins, maxs)
    return _CACHE[name]


def surface_y(name, x, z, radius=1.6):
    """Highest point of a roof mesh near (x, z): where a chimney may stand."""
    points = read_positions(os.path.join(KIT, name + ".glb"))
    best = None
    for px, py, pz in points:
        if abs(px - x) <= radius and abs(pz - z) <= radius:
            if best is None or py > best:
                best = py
    return best


# ------------------------------------------------------------------- output --

pieces = []   # {"m": path, "p": [x, y, z], "r": yaw, "s": scale}
plots = []    # [x, z, half_x, half_z, height, yaw] for wall collision
solids = []   # [x, z, radius, height] for trunks and rocks
props = {}    # nature model -> [[x, z, yaw, scale], ...]
shade = []    # (x, z, radius, strength) baked blobs on the ground
FRUIT_SCALE = 1.0


def add(module, pos, yaw=0.0, scale=1.0):
    pieces.append({
        "m": "kitmodels/%s.glb" % module,
        "p": [round(pos[0], 3), round(pos[1], 3), round(pos[2], 3)],
        "r": round(yaw, 4),
        "s": round(scale, 3),
    })


def add_fruit(file_name, pos, yaw, scale):
    pieces.append({
        "m": "fruitmodels/%s" % file_name,
        "p": [round(pos[0], 3), round(pos[1], 3), round(pos[2], 3)],
        "r": round(yaw, 4),
        "s": round(scale, 3),
    })


def put(model, at, scale, solid=0.0, height=0.0, blob=2.2):
    x, z = at
    props.setdefault(model, []).append([round(x, 2), round(z, 2), round(rng.uniform(0, math.tau), 2), round(scale, 2)])
    if solid:
        solids.append([round(x, 2), round(z, 2), round(solid * scale, 2), round(height * scale, 2)])
    shade.append((x, z, blob + 2.2 * scale, 0.5))


# ------------------------------------------------------------------ streets --

PLAZA_R = 19.0
RINGS = [(52.0, 2.6), (78.0, 2.2)]
ALLEYS = [math.radians(a) for a in (0, 45, 90, 135, 180, 225, 270, 315)]
MARKET = (46.0, 44.0, 15.0, 12.0)  # east and south: the plan's bottom-right


def angle_gap(a, b):
    return abs((a - b + math.pi) % math.tau - math.pi)


def in_market(x, z, pad=0.0):
    return abs(x - MARKET[0]) < MARKET[2] + pad and abs(z - MARKET[1]) < MARKET[3] + pad


def in_plaza(x, z, pad=0.0):
    return math.hypot(x, z) < PLAZA_R + pad


def in_alley(x, z):
    r = math.hypot(x, z)
    if not 17.0 < r < 96.0:
        return False
    a = math.atan2(z, x)
    return any(angle_gap(a, alley) * r < 1.8 for alley in ALLEYS)


def in_ring(x, z, radius, half_width, pad=0.0):
    return abs(math.hypot(x, z) - radius) < half_width + pad


def on_road(x, z):
    if in_plaza(x, z, 1.2) or in_market(x, z, 1.5) or in_alley(x, z):
        return True
    return any(in_ring(x, z, radius, half_w, 1.2) for radius, half_w in RINGS)


def pave(shape, module, limit, lift=PAVE_LIFT, step=2.0):
    """One kit floor tile per grid cell the shape covers."""
    cells = int(limit / step)
    count = 0
    for gx in range(-cells, cells + 1):
        for gz in range(-cells, cells + 1):
            x, z = gx * step, gz * step
            if shape(x, z):
                add(module, (x, PLATEAU + lift, z))
                count += 1
    return count


def road_shape(x, z):
    if in_market(x, z):
        return True
    if any(in_ring(x, z, radius, half_w) for radius, half_w in RINGS):
        return True
    return in_alley(x, z)


def build_streets():
    # Plaza: a red brick halo around the tower, brick field, uneven border.
    def plaza_core(x, z):
        return in_plaza(x, z, -0.2)

    def plaza_ring(x, z):
        return in_ring(x, z, PLAZA_R - 1.4, 1.4)

    def tower_floor(x, z):
        return math.hypot(x, z) < 5.4

    pave(tower_floor, "shop_floor_redbrick", 4, PAVE_LIFT + 0.01)
    pave(plaza_core, "shop_floor_brick", int(PLAZA_R / 2) + 1)
    pave(plaza_ring, "shop_floor_unevenbrick", int(PLAZA_R / 2) + 1)
    pave(road_shape, "shop_floor_unevenbrick", 50)
    # Kerb stones along both ring roads, from the kit's own borders.
    for k in range(72):
        a = math.tau * k / 72.0
        for radius, half_w in RINGS:
            for side in (-1, 1):
                r = radius + side * (half_w + 0.5)
                x, z = math.cos(a) * r, math.sin(a) * r
                if in_market(x, z, 0.5):
                    continue
                add("shop_prop_exteriorborder_straight1", (x, PLATEAU + PAVE_LIFT, z), a + math.pi / 2.0)


# -------------------------------------------------------------------- tower --


def build_tower():
    """The teleport tower: a stone drum, a plaster stage above it, and the kit's
    conical tower roof. It is the middle of the plan and her respawn point."""
    base = PLATEAU + 0.12
    apothem = 3.4
    circum = apothem / math.cos(math.pi / 8.0)
    for stage, (module, courses) in enumerate((("shop_stone_wall", 1), ("shop_wall_plaster_straight", 2))):
        y0 = base + WALL_H * (0 if stage == 0 else 1)
        for c in range(courses):
            for k in range(8):
                a = math.tau * k / 8.0 + math.pi / 8.0
                x, z = math.cos(a) * apothem, math.sin(a) * apothem
                add(module, (x, y0 + WALL_H * c, z), a + math.pi / 2.0)
        for k in range(8):
            a = math.tau * k / 8.0
            x, z = math.cos(a) * circum, math.sin(a) * circum
            add("shop_corner_exterior_brick", (x, y0 + WALL_H * (courses - 1), z))
    top = base + WALL_H * 3
    # Entrance on the south face, facing the spawn: arch, frame, leaf, steps.
    add("shop_wall_arch", (0.0, base, apothem))
    add("shop_doorframe_round_brick", (0.0, base, apothem + 0.28), math.pi)
    add("shop_door_1_round", (0.62, base, apothem + 0.24), math.pi * 0.5)
    add("shop_stairs_exterior_straight", (0.0, base - 0.06, apothem + 2.3), math.pi)
    add("shop_balcony_simple_straight", (0.0, base + WALL_H * 2 + 0.1, apothem + 0.42), math.pi)
    for k in (0, 2, 4, 6):
        a = math.tau * k / 8.0 + math.pi / 8.0
        x, z = math.cos(a) * (apothem - 0.12), math.sin(a) * (apothem - 0.12)
        add("shop_window_wide_round1", (x, base + WALL_H * 2 + 1.45, z), a + math.pi / 2.0)
    # The conical roof, dropped so its rim beds into the top wall course.
    mins, maxs = box("shop_roof_tower_roundtiles")
    add("shop_roof_tower_roundtiles", (0.0, top - mins[1] - DIP + 0.35, 0.0))
    plots.append([0.0, 0.0, apothem + 0.6, apothem + 0.6, WALL_H * 3 + 1.0, 0.0])
    shade.append((0.0, 0.0, 9.5, 0.6))
    # Four posts with lantern caps on the plaza edge, so the tower reads at night.
    for k in range(4):
        a = math.tau * k / 4.0 + math.pi / 4.0
        x, z = math.cos(a) * (PLAZA_R - 2.2), math.sin(a) * (PLAZA_R - 2.2)
        add("shop_prop_support", (x, PLATEAU + PAVE_LIFT, z))
        add("shop_prop_chimney2", (x, PLATEAU + 3.5, z), scale=0.5)


# ------------------------------------------------------------------- houses --

HOUSE_TYPES = [
    {"name": "cottage", "w": 4, "d": 6, "storeys": 1, "roof": "shop_roof_roundtiles_4x6", "weight": 3},
    {"name": "hall", "w": 6, "d": 8, "storeys": 1, "roof": "shop_roof_roundtiles_6x8", "weight": 4},
    {"name": "hall_b", "w": 6, "d": 6, "storeys": 1, "roof": "shop_roof_roundtiles_6x6", "weight": 2},
    {"name": "wide", "w": 8, "d": 8, "storeys": 1, "roof": "shop_roof_roundtiles_8x8", "weight": 2},
    {"name": "long", "w": 6, "d": 12, "storeys": 1, "roof": "shop_roof_roundtiles_6x12", "weight": 3},
    {"name": "grange", "w": 6, "d": 14, "storeys": 1, "roof": "shop_roof_roundtiles_6x14", "weight": 2},
    {"name": "tall", "w": 6, "d": 8, "storeys": 2, "roof": "shop_roof_roundtiles_6x8", "weight": 4},
    {"name": "tall_wide", "w": 8, "d": 10, "storeys": 2, "roof": "shop_roof_roundtiles_8x10", "weight": 3},
    {"name": "loft", "w": 4, "d": 8, "storeys": 2, "roof": "shop_roof_roundtiles_4x8", "weight": 3},
]
GABLES = {4: "shop_roof_front_brick4", 6: "shop_roof_front_brick6", 8: "shop_roof_front_brick8"}
STYLES = ("plaster", "plaster", "brick", "plaster", "brick")
FRONT = ("straight", "window_wide_flat", "straight", "window_wide_round")
SIDE = ("straight", "window_wide_round", "straight", "window_wide_flat")
BACK = ("window_wide_flat", "straight", "window_wide_round", "straight")
POOL = [t for t in HOUSE_TYPES for _ in range(t["weight"])]


def wall_module(style, kind):
    """The kit's own wall piece, with a fallback that always exists: the brick
    set has no plain straight panel, so its straight runs use stone walls."""
    if style == "brick":
        name = "shop_stone_wall" if kind == "straight" else "shop_wall_unevenbrick_%s" % kind
        if not os.path.exists(os.path.join(KIT, name + ".glb")):
            return "shop_stone_wall"
        return name
    name = "shop_wall_plaster_%s" % kind
    if not os.path.exists(os.path.join(KIT, name + ".glb")):
        return "shop_wall_plaster_straight"
    return name


def house_walls(w, d, storeys, style):
    """Wall runs of one house in its own frame, front side is +z."""
    out = []
    cells = w // 2
    side_cells = max(1, d // 2 - 1)
    door = cells // 2
    for course in range(storeys):
        y = PLATEAU + 0.12 + WALL_H * course
        for i in range(cells):
            x = -w / 2.0 + 1.0 + i * 2.0
            if course == 0 and i == door:
                out.append((wall_module(style, "door_flat"), (x, y, d / 2.0), 0.0))
                continue
            kinds = FRONT if course == 0 else SIDE
            out.append((wall_module(style, kinds[i % len(kinds)]), (x, y, d / 2.0), 0.0))
        for i in range(cells):
            x = -w / 2.0 + 1.0 + i * 2.0
            out.append((wall_module(style, BACK[i % len(BACK)]), (x, y, -d / 2.0), math.pi))
        for i in range(side_cells):
            z = -d / 2.0 + 2.0 + i * 2.0
            out.append((wall_module(style, SIDE[i % len(SIDE)]), (w / 2.0, y, z), -math.pi / 2.0))
            out.append((wall_module(style, SIDE[(i + 2) % len(SIDE)]), (-w / 2.0, y, z), math.pi / 2.0))
    return out


def build_house(at, yaw, spec, style):
    w, d, storeys = spec["w"], spec["d"], spec["storeys"]
    cx, cz = at
    cos_a, sin_a = math.cos(yaw), math.sin(yaw)

    def to_world(lx, lz):
        return (cx + lx * cos_a + lz * sin_a, cz - lx * sin_a + lz * cos_a)

    def place(module, local, y, extra_yaw=0.0, scale=1.0):
        x, z = to_world(local[0], local[1])
        add(module, (x, y, z), yaw + extra_yaw, scale)

    # Interior planks, so no bare ground shows through the windows.
    for gx in range(w // 2):
        for gz in range(d // 2):
            place("shop_floor_wooddark", (-w / 2.0 + 1.0 + gx * 2.0, -d / 2.0 + 1.0 + gz * 2.0), PLATEAU + FLOOR_LIFT)
    for module, local, extra in house_walls(w, d, storeys, style):
        place(module, (local[0], local[2]), local[1], extra)
    corner = "shop_corner_exterior_brick" if style == "brick" else "shop_corner_exterior_wood"
    for sx in (-w / 2.0, w / 2.0):
        for sz in (-d / 2.0, d / 2.0):
            place(corner, (sx, sz), PLATEAU + 0.10)
    if storeys > 1:
        for i in range(w // 2):
            place("shop_wall_bottomcover", (-w / 2.0 + 1.0 + i * 2.0, d / 2.0), PLATEAU + 0.12 + WALL_H)
    top = PLATEAU + 0.12 + WALL_H * storeys
    mins, maxs = box(spec["roof"])
    place(spec["roof"], (0.0, 0.0), top - mins[1] - DIP)
    ridge = top - mins[1] - DIP + maxs[1]
    if storeys == 1 and spec["w"] in GABLES:
        for sz in (-d / 2.0 - 0.06, d / 2.0 + 0.06):
            place(GABLES[spec["w"]], (0.0, sz), top - GABLE_LIFT, 0.0 if sz > 0 else math.pi)
    if spec["name"] in ("long", "grange"):
        place("shop_roof_log", (0.0, 0.0), ridge - 0.18, math.pi / 2.0)
    if spec["name"] != "grange":
        surf = surface_y(spec["roof"], w / 2.0 - 1.0, -d / 4.0)
        if surf is not None:
            place("shop_prop_chimney", (w / 2.0 - 1.0, -d / 4.0), PLATEAU + 0.12 + surf - 0.6)
    if storeys > 1:
        place("shop_balcony_simple_straight", (-(w / 4.0), d / 2.0 + 0.30), top - WALL_H + 0.4, math.pi)
    place(("shop_doorframe_flat_brick" if style == "brick" else "shop_doorframe_flat_wooddark"),
          (0.0, d / 2.0 + 0.10), PLATEAU + 0.12, math.pi)
    place("shop_stairs_exterior_straight", (0.0, d / 2.0 + 1.30), PLATEAU + 0.02, math.pi)
    # Yard: a low fence with a gate on the street side, never flush walls.
    span_w = w / 2.0 + 3.4
    span_d = d / 2.0 + 3.4
    for i in range(int(span_w * 2 / 2.0) + 1):
        lx = -span_w + i * 2.0
        for lz, extra in ((span_d, 0.0), (-span_d, math.pi)):
            if abs(lx) > span_w + 0.1:
                continue
            if extra == 0.0 and abs(lx) < 1.3:
                continue  # the gate gap faces the street
            place("shop_fence", (lx, lz), PLATEAU + PAVE_LIFT, extra)
    for k in range(int(span_d * 2 / 2.0) + 1):
        lz = -span_d + k * 2.0
        if abs(lz) > span_d + 0.1:
            continue
        for lx in (-span_w, span_w):
            place("shop_fence", (lx, lz), PLATEAU + PAVE_LIFT, math.pi / 2.0 if lx > 0 else -math.pi / 2.0)
    # Yard dressing, kept different for every plot.
    if rng.random() < 0.6:
        place("shop_prop_vine%d" % rng.choice((1, 2, 4, 5, 6, 9)), (-w / 2.0, -d / 4.0), PLATEAU + 0.3, math.pi / 2.0)
    if rng.random() < 0.55:
        place("shop_crate", (-w / 2.0 - 1.8, d / 2.0 - 1.4), PLATEAU + 0.14, rng.uniform(-0.6, 0.6))
    if rng.random() < 0.35:
        place("shop_prop_brick2", (w / 2.0 + 2.0, -d / 2.0 + 1.2), PLATEAU + 0.14, rng.uniform(-0.4, 0.4))
    if storeys == 1 and rng.random() < 0.4:
        place("shop_prop_support", (w / 2.0 + 2.4, d / 2.0 - 0.6), PLATEAU + PAVE_LIFT)
    plots.append([cx, cz, w / 2.0 + 0.4, d / 2.0 + 0.4, WALL_H * storeys + 0.4, yaw])
    shade.append((cx, cz, max(w, d) * 0.8, 0.5))


def far_from_plots(x, z, gap):
    for px, pz, hw, hd, _h, _y in plots:
        if abs(x - px) < hw + gap and abs(z - pz) < hd + gap:
            return False
    return True


def build_district():
    """Houses along the ring roads and the alleys: no two alike, none stacked."""
    placed = []
    rows = ((34.0, 24.0, 22), (64.0, 26.0, 10), (88.0, 24.0, 34))
    for radius, step, offset in rows:
        for k in range(int(360 / step)):
            if len(placed) >= 20:
                continue
            a = math.radians(offset + k * step + rng.uniform(-5.0, 5.0))
            r = radius + rng.uniform(-2.5, 2.5)
            x, z = math.cos(a) * r, math.sin(a) * r
            if in_market(x, z, 3.0) or on_road(x, z) or in_plaza(x, z, 3.0):
                continue
            if r > 92.0:
                continue
            spec = rng.choice(POOL)
            # No repeated silhouette inside 28 m, and no plot on top of another.
            guard = 0
            while any(math.hypot(x - px, z - pz) < 28.0 and name == spec["name"] for px, pz, name in placed) and guard < 12:
                spec = rng.choice(POOL)
                guard += 1
            guard = 0
            while not far_from_plots(x, z, 4.0) and guard < 20:
                a += math.radians(6.0)
                x, z = math.cos(a) * r, math.sin(a) * r
                guard += 1
            if on_road(x, z) or not far_from_plots(x, z, 4.0) or math.hypot(x, z) > 93.0:
                continue
            yaw = math.atan2(-x, -z)  # the door faces the street toward the plaza
            build_house((x, z), yaw, spec, rng.choice(STYLES))
            placed.append((x, z, spec["name"]))
    return len(placed)


# ------------------------------------------------------------------- market --

STALL_FRUIT = ["Apple.glb", "Banana.glb", "Orange.glb", "Lemon.glb", "Cherries.glb",
               "Strawberry.glb", "Grapes.glb", "Watermelon_Slice.glb", "Pineapple.glb",
               "Kiwi_Half.glb", "Pear.glb", "Orange_Half.glb", "Lemon_Slice.glb",
               "Kiwi_Slice.glb", "Apple_Slice.glb", "Pineapple_Ring.glb"]


def build_stall(at, yaw, index):
    """One stall: kit crates as the counter, a plank top, kit awning, and the
    fruit pack's own meshes laid on the counter."""
    cx, cz = at
    cos_a, sin_a = math.cos(yaw), math.sin(yaw)

    def to_world(lx, lz):
        return (cx + lx * cos_a + lz * sin_a, cz - lx * sin_a + lz * cos_a)

    def place(module, local, y, extra=0.0, scale=1.0):
        x, z = to_world(local[0], local[1])
        add(module, (x, y, z), yaw + extra, scale)

    for lx in (-1.5, 0.0, 1.5):
        place("shop_crate", (lx, 0.0), PLATEAU + 0.14, rng.uniform(-0.2, 0.2))
    place("shop_floor_woodlight", (0.0, 0.0), PLATEAU + 1.02, 0.0, 2.2)
    for lx in (-2.1, 2.1):
        for lz in (-0.8, 0.8):
            place("shop_prop_support", (lx, lz), PLATEAU + PAVE_LIFT)
    place("shop_roof_wooden_2x1", (0.0, 0.3), PLATEAU + 2.62, 0.0, 1.5)
    place("shop_prop_exteriorborder_straight1", (0.0, 1.0), PLATEAU + 1.02)
    kinds = [STALL_FRUIT[(index * 4 + k) % len(STALL_FRUIT)] for k in range(4)]
    for k, fruit in enumerate(kinds):
        count = 2 if k % 2 == 0 else 1
        for n in range(count):
            x, z = to_world(-1.5 + k * 1.0, -0.1 + n * 0.28)
            add_fruit(fruit, (x, PLATEAU + 1.14, z), yaw + rng.uniform(-0.8, 0.8), rng.uniform(1.0, 1.5))
    x, z = to_world(-2.9, 1.4)
    add_fruit(kinds[0], (x, PLATEAU + 0.14, z), rng.uniform(0, math.tau), 1.7)
    place("shop_crate", (-3.0, -1.2), PLATEAU + 0.14, 0.6, 0.9)


def build_market():
    cx, cz, hx, hz = MARKET
    spots = []
    for i in range(3):
        spots.append((cx - 9.5 + i * 9.5, cz - hz + 3.4, 0.0))
    for i in range(3):
        spots.append((cx - 9.5 + i * 9.5, cz + hz - 3.4, math.pi))
    spots.append((cx - hx + 2.6, cz, math.pi / 2.0))
    for i, (sx, sz, yaw) in enumerate(spots):
        build_stall((sx, sz), yaw, i)
    add("shop_prop_wagon", (cx + hx - 3.4, PLATEAU + PAVE_LIFT, cz + 1.6), math.radians(118))
    for k in range(5):
        a = math.radians(30 + k * 25)
        add("shop_crate", (cx + math.cos(a) * (hx - 1.8), PLATEAU + 0.14, cz + math.sin(a) * (hz - 1.8)), a)
    add("shop_prop_brick3", (cx - hx + 1.4, PLATEAU + 0.14, cz + hz - 1.4), 0.4)
    shade.append((cx, cz, max(hx, hz) * 0.75, 0.3))


# -------------------------------------------------------------------- green --


def spot_ok(x, z, gap):
    r = math.hypot(x, z)
    if r > 96.0 or r < PLAZA_R + 2.0:
        return False
    if on_road(x, z):
        return False
    return far_from_plots(x, z, gap)


def build_greenery():
    """Trees in the housing district, pines along the cliff, and rock on the rim."""
    trees = []
    count = 0
    for _ in range(12000):
        if count >= 30:
            break
        a = rng.uniform(0, math.tau)
        r = rng.uniform(PLAZA_R + 5.0, 94.0)
        x, z = math.cos(a) * r, math.sin(a) * r
        if not spot_ok(x, z, 5.5) or any(math.hypot(x - tx, z - tz) < 10.0 for tx, tz in trees):
            continue
        trees.append((x, z))
        put(rng.choice(("CommonTree_1", "CommonTree_2", "CommonTree_5")), (x, z), rng.uniform(0.95, 1.22),
            solid=0.34, height=4.4)
        count += 1
    for _ in range(9000):
        if len(props.get("Bush_Common", [])) >= 56:
            break
        a = rng.uniform(0, math.tau)
        r = rng.uniform(PLAZA_R + 4.0, 97.0)
        x, z = math.cos(a) * r, math.sin(a) * r
        if spot_ok(x, z, 2.6):
            put("Bush_Common", (x, z), rng.uniform(0.8, 1.3), blob=1.0)
    for _ in range(9000):
        if len(props.get("Flower_3_Group", [])) >= 40:
            break
        a = rng.uniform(0, math.tau)
        r = rng.uniform(PLAZA_R + 3.0, 96.0)
        x, z = math.cos(a) * r, math.sin(a) * r
        if spot_ok(x, z, 2.0):
            put("Flower_3_Group", (x, z), rng.uniform(0.40, 0.62), blob=0.0)
    for k in range(30):
        a = math.tau * k / 30.0 + rng.uniform(-0.04, 0.04)
        r = rng.uniform(90.0, 101.0)
        x, z = math.cos(a) * r, math.sin(a) * r
        put(rng.choice(("Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3")), (x, z), rng.uniform(0.8, 1.25),
            solid=0.42, height=1.1, blob=1.2)
    for k in range(34):
        a = math.tau * k / 34.0 + rng.uniform(-0.06, 0.06)
        r = rng.uniform(82.0, 100.0)
        x, z = math.cos(a) * r, math.sin(a) * r
        if not spot_ok(x, z, 4.0):
            continue
        put("Pine_1" if k % 3 else "Pine_2", (x, z), rng.uniform(0.9, 1.2), solid=0.32, height=4.0)


# --------------------------------------------------------------------- mask --


def smoothstep(edge0, edge1, value):
    """Works on a number and on a numpy array alike."""
    span = (edge1 - edge0) or 1.0
    t = (value - edge0) / span
    if hasattr(t, "clip"):
        t = t.clip(0.0, 1.0)
    else:
        t = min(max(t, 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def build_mask():
    import numpy as np
    from PIL import Image, ImageFilter
    size = int(WORLD / MASK_METRES)
    ys, xs = np.mgrid[0:size, 0:size].astype(float)
    wx = (xs - size / 2.0 + 0.5) * MASK_METRES
    wz = (ys - size / 2.0 + 0.5) * MASK_METRES
    rad = np.hypot(wx, wz)

    # R: sand from the cliff lip outward, so the face and beach read sandy.
    sand = (smoothstep(94.0, 106.0, rad) * 255).astype(np.uint8)

    # G: the streets and the market square, so no blade grows over the paving.
    lanes = np.zeros_like(rad)
    # The tower's square is paved brick from its foot to the kerb: without this
    # the lawn would come up between the floor tiles she boots on.
    lanes = np.maximum(lanes, 1.0 - smoothstep(PLAZA_R - 2.0, PLAZA_R + 1.2, rad))
    for radius, half_w in RINGS:
        lanes = np.maximum(lanes, 1.0 - smoothstep(half_w, half_w + 1.3, np.abs(rad - radius)))
    ang = np.arctan2(wz, wx)
    for alley in ALLEYS:
        side = np.abs(((ang - alley + math.pi) % math.tau) - math.pi) * np.maximum(rad, 1.0)
        band = (1.0 - smoothstep(1.5, 2.6, side)) * (rad > 17.0) * (rad < 97.0)
        lanes = np.maximum(lanes, band)
    market = ((np.abs(wx - MARKET[0]) < MARKET[2] + 0.8) & (np.abs(wz - MARKET[1]) < MARKET[3] + 0.8))
    lanes = np.maximum(lanes, market * 0.92)
    # Trodden ground under every wall, so no blade stands inside a room and the
    # houses sit on the island instead of floating in the meadow.
    for px, pz, hw, hd, _h, _yaw in plots:
        if math.hypot(px, pz) < 2.0:
            continue  # the tower already stands in the paved square
        reach = max(hw, hd) * 1.25
        lanes = np.maximum(lanes, 0.78 * (1.0 - smoothstep(reach * 0.55, reach,
                                                           np.hypot(wx - px, wz - pz))))
    lanes[rad > 100.0] = 0.0
    path = (lanes * 255).astype(np.uint8)

    # B: baked shade under every building, tree and rock, in place of SSAO.
    shade_img = np.full_like(rad, 255.0)
    for sx, sz, sradius, strength in shade:
        half = max(3.0, sradius / MASK_METRES)
        i0 = max(0, int(sz / MASK_METRES + size / 2.0 - half))
        i1 = min(size, int(sz / MASK_METRES + size / 2.0 + half) + 1)
        j0 = max(0, int(sx / MASK_METRES + size / 2.0 - half))
        j1 = min(size, int(sx / MASK_METRES + size / 2.0 + half) + 1)
        if i1 <= i0 or j1 <= j0:
            continue
        sub = np.hypot(wx[i0:i1, j0:j1] - sx, wz[i0:i1, j0:j1] - sz) / sradius
        shade_img[i0:i1, j0:j1] = np.minimum(shade_img[i0:i1, j0:j1], 255.0 * (1.0 - strength * np.exp(-sub * 1.6)))
    baked = shade_img.astype(np.uint8)

    # A: 1 - enemy ground. Meadow is opaque; the market is trampled earth.
    earth = np.full_like(rad, 255.0)
    earth[market] = 40.0
    earth[rad < PLAZA_R] = np.where(rad[rad < PLAZA_R] < 8.0, 150.0, 120.0)
    alpha = earth.astype(np.uint8)

    mask = Image.merge("RGBA", (
        Image.fromarray(sand).filter(ImageFilter.GaussianBlur(2.0)),
        Image.fromarray(path).filter(ImageFilter.GaussianBlur(1.2)),
        Image.fromarray(baked).filter(ImageFilter.GaussianBlur(3.0)),
        Image.fromarray(alpha).filter(ImageFilter.GaussianBlur(2.0)),
    ))
    os.makedirs(OUT_DIR, exist_ok=True)
    mask.save(os.path.join(OUT_DIR, "ground.png"), optimize=True)
    return mask


def preview(mask):
    from PIL import Image, ImageDraw
    size = 760
    import numpy as np
    ys, xs = np.mgrid[0:size, 0:size].astype(float)
    wx = (xs - size / 2.0) / size * WORLD
    wz = (ys - size / 2.0) / size * WORLD
    rad = np.hypot(wx, wz)
    arr = np.zeros((size, size, 3), np.uint8)
    arr[..., 1] = 110
    arr[rad > 96] = (150, 132, 92)
    arr[rad > 107.4] = (110, 100, 92)
    arr[rad > 112] = (60, 110, 160)
    img = Image.fromarray(arr)
    draw = ImageDraw.Draw(img)

    def px(x, z):
        return (size / 2.0 + x / WORLD * size, size / 2.0 + z / WORLD * size)

    g = np.asarray(mask.getchannel("G").resize((size, size)))
    draw.point([], fill=None)
    for radius, half_w in RINGS:
        draw.ellipse([px(-radius - half_w, 0)[0], px(0, -radius - half_w)[1],
                      px(radius + half_w, 0)[0], px(0, radius + half_w)[1]], outline=(230, 200, 120), width=2)
    draw.ellipse([px(-PLAZA_R, -PLAZA_R)[0], px(-PLAZA_R, -PLAZA_R)[1],
                  px(PLAZA_R, PLAZA_R)[0], px(PLAZA_R, PLAZA_R)[1]], outline=(240, 240, 240), width=2)
    draw.rectangle([px(MARKET[0] - MARKET[2], MARKET[1] - MARKET[3]), px(MARKET[0] + MARKET[2], MARKET[1] + MARKET[3])],
                   outline=(250, 120, 40), width=3)
    for model, items in props.items():
        if not model.startswith(("CommonTree", "Pine")):
            continue
        for item in items:
            x, y = px(item[0], item[1])
            draw.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(20, 80, 30))
    for pxc, pzc, hw, hd, _h, yaw in plots:
        corners = [px(pxc + lx * math.cos(yaw) + lz * math.sin(yaw),
                      pzc - lx * math.sin(yaw) + lz * math.cos(yaw))
                   for lx, lz in ((-hw, -hd), (hw, -hd), (hw, hd), (-hw, hd))]
        draw.polygon(corners, fill=(210, 60, 60), outline=(255, 225, 225))
    img.save(PREVIEW)
    print("wrote %s (red = plot, orange = market, grey rings = plaza and streets)" % PREVIEW)
    return int(g.mean())


# --------------------------------------------------------------------- main --


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    build_streets()
    build_tower()
    houses = build_district()
    build_market()
    build_greenery()
    mask = build_mask()
    preview(mask)
    plan = {
        "comment": "Pulau Lobby: dibuat tools/build_lobby_island.py; transform dihitung dari mesh kit.",
        "world": [WORLD, WORLD],
        "at": [0.0, 0.0],
        "beach": {"half": [WATERLINE, WATERLINE], "corner": WATERLINE, "width": BEACH_WIDTH},
        "lake": [900.0, 900.0, 4.0, 3.0],
        "levels": {"plateau": PLATEAU, "rim": RIM, "ramp": list(RAMP), "rim_ring": list(RIM_RING),
                   "face": list(FACE), "walk": WALK_LIMIT, "plaza": PLAZA_R},
        "home": [0.0, 6.4],
        "house": [0.0, 0.0, 4.4],
        "tower": [0.0, 0.0],
        "market": [MARKET[0], MARKET[1]],
        "arena": [900.0, 900.0, 1.0],
        "enemies": [],
        "pieces": pieces,
        "plots": plots,
        "props": props,
        "solids": solids,
    }
    with open(os.path.join(OUT_DIR, "lobby.json"), "w") as handle:
        json.dump(plan, handle, separators=(",", ":"))
    modules = {}
    for p in pieces:
        modules[p["m"]] = modules.get(p["m"], 0) + 1
    print("pieces %d in %d modules, plots %d, houses %d, solids %d, props %d" % (
        len(pieces), len(modules), len(plots), houses, len(solids), sum(len(v) for v in props.values())))
    print("mask %dx%d, json %d KB" % (mask.size[0], mask.size[1],
                                      os.path.getsize(os.path.join(OUT_DIR, "lobby.json")) // 1024))
    biggest = sorted(modules.items(), key=lambda kv: -kv[1])[:8]
    print("busiest modules:", ", ".join("%s x%d" % (k.split("/")[-1], v) for k, v in biggest))


main()
