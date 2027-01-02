"""The grown island's shore, checked in the plan rather than in the engine.

Mirrors the maths of ``game/game/world/Diorama.gd`` - the rounded-rect outline,
the beach's slope, the seabed's clamp and the terrain grid - so that the shore
spots the launcher walks (``launcher/tests/ContentSmoke.gd``) can be proven dry
or wet, and covered by the mesh at all, without waiting for a release run to
find out the hard way. It also pins the promise the island was grown on: four
times the area, the old coastline filled in, nothing planted in the new ring.
"""

import importlib.util
import json
import math
import os
import re
try:  # the mask check below needs them; the runner may not carry them
    import numpy as np
    from PIL import Image
    HAVE_PIL = True
except ImportError:
    HAVE_PIL = False
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLAN_PATH = os.path.join(ROOT, "game", "game", "world", "island.json")

# Diorama.gd
SEA_LEVEL = -0.5
CELL = 1.5  # the terrain grid, in metres
SEABED = -2.2  # the floor the sea never digs past
CANAL_BED = -1.3  # Diorama.CANAL_BED: the floor of the two cuts
SHORE_REACH = 24.0  # metres of sea floor meshed past the waterline

# ContentSmoke.gd's shore walk, in metres from the outline.
DRY_INSET = 12.0
WET_OUTSET = 16.0


def load_plan():
    with open(PLAN_PATH) as handle:
        return json.load(handle)


def shore_distance(plan, point, half=None, corner=None):
    """Signed metres from the island's outline: negative inland."""
    centre = plan["at"]
    half = half or plan["beach"]["half"]
    corner = plan["beach"]["corner"] if corner is None else corner
    qx = abs(point[0] - centre[0]) - half[0] + corner
    qy = abs(point[1] - centre[1]) - half[1] + corner
    outside = math.hypot(max(qx, 0.0), max(qy, 0.0))
    return outside + min(max(qx, qy), 0.0) - corner


def statement(code):
    """The part of a line the engine reads: its trailing comment, if any, is gone."""
    quote = ""
    for index, char in enumerate(code):
        if quote:
            if char == quote:
                quote = ""
        elif char in ('"', "'"):
            quote = char
        elif char == "#":
            return code[:index].rstrip()
    return code


def indent_problems(text):
    """Where a .gd file stops indenting the way GDScript reads blocks.

    Godot calls this a parse error, and a script that cannot be parsed cannot be
    preloaded at all, which takes every script that depends on it down with it.
    The rule is the familiar one: a statement begins at a level already in play,
    and the line after a colon goes deeper than the line that opened the block.
    A statement written over several lines - inside brackets, or after a backslash
    - keeps the level of the line it began on.
    """
    problems = []
    stack = [0]
    opens_block = False
    depth = 0
    header = 0
    previous = 0
    carried = False
    for number, raw in enumerate(text.split("\n"), 1):
        line = raw.rstrip()
        stripped = line.lstrip()
        if not stripped or stripped.startswith("#"):
            continue
        indent = len(line) - len(stripped)
        code = statement(stripped)
        if carried or depth > 0:
            # the tail of a statement written on more than one line: no level of its own
            if carried:
                carried = code.endswith("\\")
                if carried:
                    continue
            else:
                tail = statement(raw)
                depth += tail.count("(") - tail.count(")")
                depth += tail.count("[") - tail.count("]")
                depth += tail.count("{") - tail.count("}")
                if depth > 0:
                    continue
            indent = header
        if line.startswith(" "):
            problems.append((number, "indented with spaces"))
        if opens_block:
            if indent <= previous:
                problems.append((number, "opens a block at %d, this line is at %d"
                                 % (previous, indent)))
            stack = [level for level in stack if level <= previous] + [indent]
            opens_block = False
        else:
            while len(stack) > 1 and stack[-1] > indent:
                stack.pop()
            if indent != stack[-1]:
                problems.append((number, "indent %d belongs to no open block" % indent))
        previous = indent
        if code.endswith(":"):
            opens_block = True
            header = indent
            continue
        if code.endswith("\\"):
            carried = True
            header = indent
            continue
        depth = (code.count("(") - code.count(")") + code.count("[") - code.count("]")
                 + code.count("{") - code.count("}"))
        header = indent
    return problems

def seg_dist(px, pz, ax, az, bx, bz):
    """Metres from (px, pz) to the segment a-b: how far a spot stands from a way."""
    abx, abz = bx - ax, bz - az
    len2 = abx * abx + abz * abz
    if len2 <= 1e-9:
        return math.hypot(px - ax, pz - az)
    t = max(0.0, min(1.0, ((px - ax) * abx + (pz - az) * abz) / len2))
    return math.hypot(px - (ax + abx * t), pz - (az + abz * t))


def lake_distance(plan, point):
    if "lake" not in plan:
        return 10000.0  # filled in to meadow; Diorama's guard, the same number
    lake = plan["lake"]
    rx, rz = lake[2], lake[3]
    lx = (point[0] - lake[0]) / rx
    lz = (point[1] - lake[1]) / rz
    k = math.hypot(lx, lz)
    if k <= 0.001:
        return -min(rx, rz)
    return (k - 1.0) * k / math.hypot(lx / rx, lz / rz)


def _smooth(edge_a, edge_b, value):
    t = min(max((value - edge_a) / (edge_b - edge_a), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def bare_ground(plan, point):
    """The height the terrain is meshed from, before the station's yard."""
    sea = shore_distance(plan, point)
    lake = lake_distance(plan, point)
    width = plan["beach"]["width"]
    beach = max(0.0, 1.0 + sea / width) ** 1.5
    bank = max(0.0, 1.0 - lake / 1.7) ** 1.5
    return max(SEABED, SEA_LEVEL * (beach + bank))


def grid(plan, cell=CELL, reach=SHORE_REACH):
    """The terrain grid as ``land_mesh`` lays it: (corner, cells, step)."""
    half = plan["beach"]["half"]
    centre = plan["at"]
    cells = (
        math.ceil(2.0 * (half[0] + reach) / cell),
        math.ceil(2.0 * (half[1] + reach) / cell),
    )
    corner = (centre[0] - cells[0] * cell * 0.5, centre[1] - cells[1] * cell * 0.5)
    return corner, cells, cell


def island_ground(plan, point):
    """Diorama.bare_ground_at now: the shore's slope, the harbour's yard, the two
    cuts dug into it and the abutments built back up under the bridge decks."""
    base = bare_ground(plan, point)
    yw = (_smooth(177.0, 178.5, point[0]) * (1.0 - _smooth(187.5, 189.0, point[0]))
          * _smooth(-5.0, -3.5, point[1]) * (1.0 - _smooth(12.5, 14.0, point[1])))
    if yw > 0.0:
        base = base + (0.10 - base) * yw
    basin = plan.get("pier", {}).get("basin")
    if basin:
        bx = (_smooth(basin[0], basin[0] + 1.5, point[0])
              * (1.0 - _smooth(basin[2] - 1.5, basin[2], point[0])))
        bz = (_smooth(basin[1], basin[1] + 1.5, point[1])
              * (1.0 - _smooth(basin[3] - 1.5, basin[3], point[1])))
        if bx * bz > 0.0:
            base = base + (basin[4] - base) * bx * bz
    base = canalise(plan, point, base)
    return max(base, crossing(plan, point))


def channel_at(cut, point):
    dx = cut["half_w"] - abs(point[0] - cut["x"])
    dz = min(point[1] - cut["z0"], cut["z1"] - point[1])
    return min(dx, dz)


def channel_distance(plan, point):
    return max([channel_at(c, point) for c in plan["cuts"]] or [-1000.0])


def canalise(plan, point, base):
    """The cuts are water: the ground is dug down to the bed inside them."""
    chan = channel_distance(plan, point)
    t = _smooth(-0.6, 2.0, chan)
    return base + (CANAL_BED - base) * t


def crossing(plan, point):
    """How high the ground is built up under each bridge's ends."""
    top = -1000.0
    for b in plan["bridges"]:
        hw = 1.7 if b["carry"] == "road" else 1.3
        corridor = 1.0 - _smooth(hw, hw + 0.7, abs(point[1] - b["at"][1]))
        if corridor <= 0.0:
            continue
        ax = abs(point[0] - b["at"][0])
        half = b["span"] * 0.5
        band = _smooth(half - 1.6, half + 0.2, ax) * _smooth(half + 8.0, half + 0.4, ax)
        if band <= 0.001:
            continue
        top = max(top, b["abut"] * band * corridor)
    return top


def mesh_height(plan, point, cell=CELL, reach=SHORE_REACH):
    """The height she stands on: the mesh's own triangle, corner cut and all."""
    (x0, z0), (cols, rows), step = grid(plan, cell, reach)
    i = min(max(int(math.floor((point[0] - x0) / step)), 0), cols - 1)
    j = min(max(int(math.floor((point[1] - z0) / step)), 0), rows - 1)
    if not (x0 <= point[0] <= x0 + cols * step and z0 <= point[1] <= z0 + rows * step):
        return None  # off the mesh: nothing there to hit
    fx = (point[0] - (x0 + i * step)) / step
    fz = (point[1] - (z0 + j * step)) / step
    h00 = island_ground(plan, (x0 + i * step, z0 + j * step))
    h10 = island_ground(plan, (x0 + (i + 1) * step, z0 + j * step))
    h11 = island_ground(plan, (x0 + (i + 1) * step, z0 + (j + 1) * step))
    h01 = island_ground(plan, (x0 + i * step, z0 + (j + 1) * step))
    # land_mesh runs each quad's diagonal from (i, j) to (i + 1, j + 1), so the
    # surface is two triangles: flat within one, and only the corner between them.
    if fx >= fz:
        return h00 + (h10 - h00) * fx + (h11 - h10) * fz
    return h00 + (h11 - h00) * fx + (h01 - h11) * (fz - fx)


def seabed_knee(plan):
    """How far out the beach's slope reaches the seabed's clamp, in metres."""
    width = plan["beach"]["width"]
    return width * ((2.0 * -SEABED) ** (2.0 / 3.0) - 1.0)


class IslandShoreTest(unittest.TestCase):
    def setUp(self):
        self.plan = load_plan()
        self.centre = self.plan["at"]
        self.half = self.plan["beach"]["half"]
        self.meadow = self.plan["meadow"]

    def test_grown_to_four_times_the_area(self):
        # Two times every way: the outline is the old island, doubled.
        self.assertAlmostEqual(self.half[0], 2.0 * self.meadow[0], places=6)
        self.assertAlmostEqual(self.half[1], 2.0 * self.meadow[1], places=6)
        self.assertAlmostEqual(
            self.half[0] * self.half[1], 4.0 * self.meadow[0] * self.meadow[1], places=6
        )

    def test_old_coast_is_inland_now(self):
        # The beach the island used to end at became meadow, so the old outline
        # has to sit well inside the new one - far from any water. The narrow gap
        # is north and south, where the island grew by forty metres: the old
        # beach there is meadow, and the new one is forty past it.
        for point in [
            (self.centre[0] + self.meadow[0], self.centre[1]),
            (self.centre[0] - self.meadow[0], self.centre[1]),
            (self.centre[0], self.centre[1] + self.meadow[1]),
            (self.centre[0], self.centre[1] - self.meadow[1]),
            (self.centre[0] + self.meadow[0] - 30.0, self.centre[1] + self.meadow[1] - 12.0),
            (self.centre[0] - self.meadow[0] + 30.0, self.centre[1] - self.meadow[1] + 12.0),
        ]:
            self.assertLess(shore_distance(self.plan, point), -40.0, "old coast still at the water")

    def test_painted_texture_reaches_the_new_shore(self):
        # The world rectangle is the ground picture's frame: the waterline and its
        # wet slope have to lie inside it, or the shore runs off the painting.
        width = self.plan["beach"]["width"]
        for axis in (0, 1):
            painted = self.plan["world"][axis]
            self.assertGreaterEqual(painted, 2.0 * self.half[axis] + 2.0 * (width + 4.0))

    def test_shore_spots_are_dry_and_wet_as_claimed(self):
        inset = DRY_INSET
        outset = WET_OUTSET
        dry = [
            (self.centre[0] + self.half[0] - inset, self.centre[1]),
            (self.centre[0] - self.half[0] + inset, self.centre[1]),
            (self.centre[0], self.centre[1] + self.half[1] - inset),
            (self.centre[0], self.centre[1] - self.half[1] + inset),
        ]
        wet = [
            (self.centre[0] + self.half[0] + outset, self.centre[1]),
            (self.centre[0] - self.half[0] - outset, self.centre[1]),
            (self.centre[0], self.centre[1] + self.half[1] + outset),
            (self.centre[0], self.centre[1] - self.half[1] - outset),
        ]
        for point in dry:
            self.assertLess(shore_distance(self.plan, point), -self.plan["beach"]["width"])
            self.assertAlmostEqual(bare_ground(self.plan, point), 0.0, places=6)
        for point in wet:
            self.assertLess(bare_ground(self.plan, point), SEA_LEVEL - 1.0)

    def test_shore_spots_are_not_on_a_cut_corner(self):
        # The probe compares the physics mesh with the height function and forgives
        # eight centimetres. Where the slope meets the seabed's clamp the mesh has
        # to cut that corner, so the spots are kept clear of the knee on both sides.
        knee = seabed_knee(self.plan)
        self.assertLess(knee, SHORE_REACH - 4.0, "mesh has to run past the seabed's floor")
        self.assertGreater(WET_OUTSET, knee + 4.0, "wet spot sits on the slope, not the floor")
        for point in [
            (self.centre[0] + self.half[0] + WET_OUTSET, self.centre[1]),
            (self.centre[0], self.centre[1] - self.half[1] - WET_OUTSET),
        ]:
            self.assertIsNotNone(mesh_height(self.plan, point))
            self.assertLess(abs(mesh_height(self.plan, point) - bare_ground(self.plan, point)), 0.02)

    def test_mesh_covers_every_spot_the_shore_walk_uses(self):
        for spot in [
            (self.centre[0] + self.half[0] - DRY_INSET, self.centre[1]),
            (self.centre[0] - self.half[0] + DRY_INSET, self.centre[1]),
            (self.centre[0], self.centre[1] + self.half[1] - DRY_INSET),
            (self.centre[0], self.centre[1] - self.half[1] - WET_OUTSET),
            (self.centre[0] + self.half[0] + WET_OUTSET, self.centre[1]),
            (3.4, -21.6),  # the filled lake bed: dry ground, and it must be meshed
            tuple(self.plan["sand"]),  # the east beach, where the road runs out
        ]:
            self.assertIsNotNone(mesh_height(self.plan, spot), "off the mesh: %s" % (spot,))
            self.assertLess(
                abs(mesh_height(self.plan, spot) - bare_ground(self.plan, spot)),
                0.08,
                "mesh and height function disagree by too much at %s" % (spot,),
            )

    def test_seabed_floor_hides_where_the_mesh_stops(self):
        # The mesh ends; the sea does not. Where it stops the floor has to be
        # buried, so no edge of it can ever show through the water.
        reach = self.half[0] + SHORE_REACH - 0.5
        point = (self.centre[0] + reach, self.centre[1])
        self.assertIsNotNone(mesh_height(self.plan, point))
        self.assertLess(mesh_height(self.plan, point), SEA_LEVEL - 1.0)

    def old_shore_distance(self, point):
        # The outline the island had before it was grown (half and corner both
        # doubled with it): the ring outside is the owner's empty flat grass, so
        # nothing may be planted there.
        half = [self.half[0] * 0.5, self.half[1] * 0.5]
        return shore_distance(self.plan, point, half=half, corner=self.plan["beach"]["corner"] * 0.5)

    def test_new_ring_stays_empty(self):
        # Nothing the plan plants goes out in the grown meadow: props, rocks and
        # trees all keep inside the shore the island already had - except the wood
        # the denah asked for, which is allowed to stand where the new ground is,
        # because the owner wants a forest that can be walked through on the right
        # of the canal. Nowhere may anything stand in the water or in a cut.
        bx0, bx1, bz0, bz1 = self.plan["forest_belt"]
        spots = [point[:2] for point in self.plan["solids"]]
        spots += [point[:2] for group in self.plan["props"].values() for point in group]
        for point in spots:
            in_wood = bx0 < point[0] < bx1 and bz0 < point[1] < bz1
            self.assertTrue(self.old_shore_distance(point) < 0.0 or in_wood,
                            "planted in the grown ring, outside the wood: %s" % (point,))
            self.assertLess(shore_distance(self.plan, point), -6.0,
                            "planted where she swims: %s" % (point,))
            self.assertLess(channel_distance(self.plan, point), 0.0,
                            "planted in a cut of water: %s" % (point,))

    def test_the_denah_places_stay_on_firm_ground(self):
        # The denah moved the arena and its monster posts out into the new ground,
        # so they may cross the old shore - but nothing may stand near the water.
        spots = [self.plan["home"], self.plan["house"][:2], list(self.plan["cafe"]),
                 list(self.plan["forest"]), list(self.plan["arena"])]
        spots += [list(enemy[:2]) for enemy in self.plan["enemies"]]
        for point in spots:
            self.assertLess(shore_distance(self.plan, point[:2]), -20.0, "in the wet: %s" % (point,))
        # Two places are the water's edge by definition: the beach the road runs
        # out to, and the boat's berth, which is meant to float.
        # The station's gate moved with it to the island's right edge, so it is
        # seven metres off the water rather than fifteen: still dry, still inland.
        for name, limit in (("sand", 2.0), ("berth", 999.0), ("gate", -6.0)):
            # The beach the road runs out to, the boat's berth (meant to float in
            # the sea) and the station's gate, which stands on its own beach.
            if name == "berth":
                point = list(self.plan["pier"]["berth"])
            elif name == "gate":
                point = list(self.plan["station"]["gate"])
            else:
                point = list(self.plan[name])
            self.assertLess(shore_distance(self.plan, point), limit, "%s is not where it should be" % name)

        # The pier itself runs past the waterline on purpose, so only its yard
        # is checked here; and the arena floor, which the owner drew out into the
        # grown meadow, stays well clear of it at its centre.
        self.assertLess(shore_distance(self.plan, self.plan["pier"]["gate"]), -6.0)
        self.assertLess(shore_distance(self.plan, self.plan["arena"][:2]), -10.0)

    def test_one_mesh_is_all_the_island_needs(self):
        # A single grid over the whole outline: no second band to line up with it,
        # and it stays a fraction of what a finer grid anywhere would cost.
        _corner, (cols, rows), step = grid(self.plan)
        self.assertEqual(cols, math.ceil(2.0 * (self.half[0] + SHORE_REACH) / step))
        self.assertLess(cols * rows, 52000)

    def test_coarse_grid_is_not_enough_for_the_slope(self):
        # Why the shore keeps the old metre and a half: mesh the whole island on
        # an eleven metre grid instead and the waterline is cut a fifth of a metre
        # out of true - a step she would see, and stumble on.
        # The east waterline point itself now carries the dredged berth basin,
        # so the pure-shore probe stands 12 m north along the same straight edge.
        point = (self.centre[0] + self.half[0], self.centre[1] + 12.0)  # the waterline
        fine = mesh_height(self.plan, point)
        coarse = mesh_height(self.plan, point, cell=11.0)
        self.assertLess(abs(fine - bare_ground(self.plan, point)), 0.02)
        self.assertGreater(abs(coarse - bare_ground(self.plan, point)), 0.15)


    def test_the_front_door_can_be_walked_up_to(self):
        # CI caught this once: a relocated building's terrace fence landed right
        # on Zhao's doorstep, so she could open her front door but never walk
        # through it. Every building footprint is measured from its own script
        # (centre, turn, local extents) and the approach corridor has to be free.
        import math
        import re
        with open(os.path.join(ROOT, "game/game/world/ShopHouse.gd")) as handle:
            src = handle.read()
        cx, cz = (float(v) for v in re.search(
            r"const CENTER := Vector2\(([-\d.]+), ([-\d.]+)\)", src).groups())
        turn = re.search(r"rotation\.y = ([^\n#]+)", src).group(1).strip()
        theta = eval(turn.replace("PI", repr(math.pi)), {"math": math})
        # walls 10.44 x 14.44 plus the terrace rails, which run to local z 11.18
        local = [(-5.22, -7.22), (5.22, -7.22), (-5.22, 11.18), (5.22, 11.18)]
        world = [((x * math.cos(theta) + z * math.sin(theta)) + cx,
                  (-x * math.sin(theta) + z * math.cos(theta)) + cz) for x, z in local]
        xs, zs = [p[0] for p in world], [p[1] for p in world]
        hx, hz, hscale = (float(v) for v in self.plan["house"])
        x_door = hx - 3.0 * hscale - 1.35
        # she is walked in from 1.6 m west of the door and back out again, so the
        # corridor is that line with her capsule and a little room to spare
        lane = (x_door - 2.4 - 0.5, x_door + 0.5, hz - 0.9, hz + 0.9)
        self.assertFalse(xs[0] < lane[1] and xs[1] > lane[0] and zs[0] < lane[3] and zs[1] > lane[2],
                         "Kafe Lavender at (%.1f, %.1f) stands in the front door's lane %s" % (cx, cz, lane))


    def test_the_shop_literals_follow_the_plan(self):
        # Diorama and ShopHouse repeat the cafe's rect as literals (grass
        # exclusion, rain gate). island.json is the plan of record, so a drift
        # between them is a bug - catch it here instead of in the smoke test.
        import re
        cx, cz = (float(v) for v in self.plan["cafe"])
        with open(os.path.join(ROOT, "game/game/world/ShopHouse.gd")) as handle:
            shop = handle.read()
        centre = [float(v) for v in re.search(
            r"const CENTER := Vector2\(([-\d.]+), ([-\d.]+)\)", shop).groups()]
        self.assertEqual(centre, [cx, cz], "ShopHouse.CENTER drifted from plan.cafe")
        with open(os.path.join(ROOT, "game/game/world/Diorama.gd")) as handle:
            dia = handle.read()
        # the rect is written as an offset from the centre, so the signs flip
        self.assertEqual(len(re.findall(r"Vector2\(%.2f, %.2f\)" % (cx, cz), dia)), 1,
                         "Diorama's grass exclusion is not on plan.cafe")
        self.assertTrue("absf(pos.x %s %.2f)" % ("+" if cx < 0 else "-", abs(cx)) in dia
                        and "absf(pos.z %s %.2f)" % ("-" if cz > 0 else "+", abs(cz)) in dia,
                        "is_in_shop is not on plan.cafe")


    @unittest.skipUnless(HAVE_PIL, "pillow/numpy are not installed here")
    def test_the_zones_mask_still_grows_grass(self):
        # Painting the mask quantised its channels, and 255 rounded up to 256,
        # which wraps to zero in uint8: the shade and trampled channels vanished,
        # Grass._grows (r < 0.4, g < 0.45, a > 0.55) found nothing, and the whole
        # meadow went bare. The smoke test only notices near the house, so check
        # the file itself: land keeps its alpha and the lawn keeps its share.
        with Image.open(os.path.join(ROOT, "game", "game", "world", "station", "ground.png")) as handle:
            zones = np.asarray(handle.convert("RGBA"), float)
        self.assertGreater(float(zones[..., 3].mean()), 200.0, "the zones mask lost its alpha")
        self.assertGreater(float(zones[..., 2].mean()), 200.0, "the zones mask lost its shade")
        grows = (zones[..., 0] < 102) & (zones[..., 1] < 115) & (zones[..., 3] > 140)
        self.assertGreater(float(grows.mean()), 0.55, "almost nothing is grass-eligible any more")
        self.assertLess(float((zones[..., 3] < 8).mean()), 0.06, "barely any alpha: a channel wrapped past 255")


    # ------------------------------------------------------ the split island --
    def _channel(self, point):
        """Diorama.channel_distance: metres inside a cut of water."""
        best = -1000.0
        for cut in self.plan["cuts"]:
            dx = cut["half_w"] - abs(point[0] - cut["x"])
            dz = min(point[1] - cut["z0"], cut["z1"] - point[1])
            best = max(best, min(dx, dz))
        return best

    def _crossing(self, point):
        """Diorama._crossing_height: the abutment built up under each bridge."""
        top = -1000.0
        for b in self.plan["bridges"]:
            hw = 1.7 if b["carry"] == "road" else 1.3
            corridor = 1.0 - _smooth(hw, hw + 0.7, abs(point[1] - b["at"][1]))
            if corridor <= 0.0:
                continue
            ax = abs(point[0] - b["at"][0])
            reach = b["span"] * 0.5 + 0.4
            top = max(top, b["abut"] * _smooth(reach + 2.8, reach, ax) * corridor)
        return top

    def ground(self, point):
        """The height the terrain is meshed from, cuts and bridge abutments in."""
        return max(bare_ground(self.plan, point),
                   CANAL_BED * _smooth(-0.6, 2.0, self._channel(point))
                   + (0.0 if self._channel(point) <= -0.6 else 0.0),
                   self._crossing(point))

    def test_the_canal_splits_the_island_and_meets_the_sea(self):
        cut = [c for c in self.plan["cuts"] if c["name"] == "belahan"][0]
        bridge = [b for b in self.plan["bridges"] if b["cut"] == "belahan"][0]
        # one unscaled stone bridge spans it: the cut is the span, not wider
        self.assertAlmostEqual(2.0 * cut["half_w"], bridge["span"], delta=0.2)
        self.assertEqual(bridge["model"], "kitmodels/sm_bridge_stone.glb")
        # it runs right through the island, water meeting water at both ends
        self.assertGreater(shore_distance(self.plan, (cut["x"], cut["z0"])), 0.0)
        self.assertGreater(shore_distance(self.plan, (cut["x"], cut["z1"])), 0.0)
        for z in (-60.0, -20.0, 40.0, 70.0):  # away from the bridge's abutments
            at = (cut["x"], z)
            self.assertGreater(self._channel(at), 2.0, "no water at %s" % (at,))
            self.assertLess(mesh_height(self.plan, at), SEA_LEVEL, "not dug at %s" % (at,))
            bank = (cut["x"] + cut["half_w"] + 3.0, z)
            self.assertGreater(mesh_height(self.plan, bank), -0.25, "no bank at %s" % (bank,))
        # where the road crosses, the ground is built up to the deck instead
        for sign in (-1.0, 1.0):
            abut = (cut["x"] + sign * (bridge["span"] * 0.5 + 2.0), 7.0)
            self.assertGreater(self.ground(abut), -0.15, "no approach at %s" % (abut,))

    def test_the_walk_up_to_each_bridge_is_a_ramp_not_a_wall(self):
        for bridge in self.plan["bridges"]:
            z = bridge["at"][1]
            # the mesh she actually walks on: no cell-to-cell rise she cannot step
            worst = 0.0
            before = None
            for i in range(13):
                # walked from the bank inward, and only while the ground is dry:
                # past the abutment the mesh drops into the canal on purpose
                here = mesh_height(self.plan, (bridge["at"][0] - 12.0 + i * CELL, z))
                # uphill only, and only over ground she can stand on: the wall
                # that drops into the canal is the waterway, not a step
                if before is not None and min(before, here) > SEA_LEVEL and here > before:
                    worst = max(worst, here - before)
                before = here
            # 0,45 m over a 1,5 m cell is a 17 degree slope: walked, not climbed
            self.assertLess(worst, 0.45, "%s: the mesh steps %.2f m uphill" % (bridge["cut"], worst))
            # the deck's end sits within one stride of the ground under it
            for sign in (-1.0, 1.0):
                end = bridge["at"][0] + sign * (bridge["span"] * 0.5 + 0.4)
                self.assertLess(abs(mesh_height(self.plan, (end, z)) - bridge["abut"]), 0.30,
                                "%s: the deck ends float over a hole" % bridge["cut"])

    def test_the_forest_inlet_is_water_inside_the_island(self):
        cut = [c for c in self.plan["cuts"] if c["name"] == "celah_hutan"][0]
        bridge = [b for b in self.plan["bridges"] if b["cut"] == "celah_hutan"][0]
        self.assertEqual(bridge["model"], "kitmodels/sm_bridge_wood.glb")
        self.assertLessEqual(2.0 * cut["half_w"], bridge["span"] + 0.2)
        # both ends stay well inland: the wood is split, never cut off
        for end in (cut["z0"], cut["z1"]):
            self.assertLess(shore_distance(self.plan, (cut["x"], end)), -8.0,
                            "the inlet reaches the sea: an island inside the island")
        for z in (-60.0, -52.0, -34.0, -29.0):  # the whole inlet, but the crossing
            self.assertLess(mesh_height(self.plan, (cut["x"], z)), SEA_LEVEL,
                            "the inlet is not dug at z %.0f" % z)
        # and the wood stands on both sides of it
        props = self.plan["props"]
        trees = [v for group in ("CommonTree_1", "CommonTree_2", "CommonTree_5")
                 for v in props.get(group, [])]
        west = len([t for t in trees if cut["x"] - 26.0 < t[0] < cut["x"] - 4.0])
        east = len([t for t in trees if cut["x"] + 4.0 < t[0] < cut["x"] + 26.0])
        self.assertGreater(west, 4, "no wood west of the inlet")
        self.assertGreater(east, 4, "no wood east of the inlet")

    def test_house_and_cafe_are_two_buildings_with_one_wall(self):
        # The village plan gives every plot its own width, depth and facing, so the
        # pair is measured against the plots instead of against a model's size: her
        # front wall and the cafe's front wall are one line, the cafe's west wall is
        # her east wall, and both doors open on the same street.
        plots = {b["name"]: b for b in self.plan["buildings"]}
        home = plots["rumah"]
        hx, hz = (float(v) for v in home["at"])
        half_x, half_z = home["w"] * 0.5, home["d"] * 0.5
        self.assertEqual(home["door"], "+z", "her door does not face the street")
        cx, cz = (float(v) for v in self.plan["cafe"])
        cx_half, cz_half = 7.22, 5.22  # ShopHouse walls 14,44 x 10,44, square to the street
        self.assertAlmostEqual(hz + half_z, cz + cz_half, delta=0.06,
                              msg="the two front walls are not in one line")
        self.assertAlmostEqual(hx + half_x, cx - cx_half, delta=0.06,
                              msg="the two buildings do not touch")
        self.assertGreater(cx + cx_half, hx + half_x, "the cafe is not the wider building")
        doors = {d["name"]: [float(v) for v in d["at"]] for d in self.plan["doors"]}
        self.assertAlmostEqual(doors["rumah"][1], doors["kafe"][1], delta=0.06,
                              msg="the two doors do not open on one street")
        with open(os.path.join(ROOT, "game/game/world/ShopHouse.gd")) as handle:
            shop = handle.read()
        self.assertIn("rotation.y = 0.0", shop, "the cafe does not face the same way")

    def test_everything_stands_on_the_right_of_the_canal(self):
        cut_x = self.plan["cuts"][0]["x"]
        deck = self.plan["station"]["deck"]
        home = self.plan["home"]
        # the pier's deck juts out over the sea on purpose, so what counts as the
        # furthest right *place* is where its yard meets the land
        east = {"station": deck[0], "arena": self.plan["arena"][0],
                "cafe": self.plan["cafe"][0], "forest": self.plan["forest"][0],
                "pier": self.plan["pier"]["gate"][0]}
        self.assertEqual(max(east, key=lambda k: east[k]), "station",
                         "the station is not the furthest right: %s" % east)
        self.assertLess(home[0], cut_x, "the join field is not on the left half")
        for spot in self.plan["enemies"] + [self.plan["sand"], self.plan["house"],
                                            self.plan["cafe"], self.plan["forest"], deck]:
            self.assertGreater(spot[0], cut_x, "%s is stranded on the left half" % (spot,))
        # the left half is deliberately empty: nothing planted west of the cut
        for group, entries in self.plan["props"].items():
            for entry in entries:
                self.assertGreater(entry[0], cut_x - 1.0, "a %s stands in the meadow" % group)
        # and the arena only slid east: it is still low on the island, right side
        self.assertAlmostEqual(self.plan["arena"][1], 39.0, delta=1.0,
                              msg="the arena was moved north instead of east")
        self.assertGreater(self.plan["arena"][0], 79.0, "the arena never moved right")

    def test_every_road_leads_somewhere_and_crosses_water_only_once(self):
        # a place with a radius is reached as soon as she stands in it
        radii = {"arena": float(self.plan["arena"][2]), "hutan": 14.0, "dermaga": 12.0,
                 "stasiun": 8.0}
        targets = {
            "padang join": self.plan["home"],
            "pintu rumah": [self.plan["house"][0] - 3.0 * self.plan["house"][2] - 1.35,
                            self.plan["house"][1]],
            "pintu kafe": [self.plan["cafe"][0] - 7.22, self.plan["cafe"][1]],
            "stasiun": self.plan["station"]["gate"],
            "dermaga": self.plan["pier"]["gate"],
            "arena": self.plan["arena"][:2],
            "hutan": self.plan["forest"],
        }
        # the south lane's destinations (0.5.144): the open fruit stall
        # and the car garage south of the village, each reached at the
        # mouth of its own plot
        for b in self.plan["buildings"]:
            if b.get("stall") or b.get("garage"):
                targets["pintu " + b["name"]] = [b["at"][0],
                                                   b["at"][1] - b["d"] * 0.5 - 1.0]
        for name, points in self.plan["roads"].items():
            others = [q for other, pts in self.plan["roads"].items() if other != name
                      for q in pts]
            for end in (points[0], points[-1]):
                near = min(targets, key=lambda k: math.hypot(end[0] - targets[k][0],
                                                            end[1] - targets[k][1]))
                walk = math.hypot(end[0] - targets[near][0], end[1] - targets[near][1])
                walk = max(0.0, walk - radii.get(near, 0.0))
                # a lane may also begin where another road passes: that is a
                # junction, and from it she can still reach a destination
                turn = min([math.hypot(end[0] - q[0], end[1] - q[1]) for q in others]
                           or [1e9])
                self.assertLess(min(walk, turn), 9.0,
                                "%s ends in open ground, %d m from anywhere" % (name, walk))
            # where a road meets a cut it must be at a bridge
            for cut in self.plan["cuts"]:
                for i in range(len(points) - 1):
                    for t in range(41):
                        x = points[i][0] + (points[i + 1][0] - points[i][0]) * t / 40.0
                        z = points[i][1] + (points[i + 1][1] - points[i][1]) * t / 40.0
                        if self._channel_at(cut, (x, z)) > 0.5:
                            over = [b for b in self.plan["bridges"] if b["cut"] == cut["name"]
                                    and abs(z - b["at"][1]) < 3.0
                                    and abs(x - b["at"][0]) < b["span"] * 0.5 + 1.0]
                            self.assertTrue(over, "%s wades the %s at (%.0f, %.0f)"
                                            % (name, cut["name"], x, z))

    def _channel_at(self, cut, point):
        dx = cut["half_w"] - abs(point[0] - cut["x"])
        dz = min(point[1] - cut["z0"], cut["z1"] - point[1])
        return min(dx, dz)

    def test_the_railway_reaches_the_platform_the_way_the_coach_expects(self):
        # Station.gd puts its platform 1,15 m south of the track and the coach's
        # door turns on the line's own direction, so the first leg of the loop has
        # to run due west past that platform and the tangent at s = 0 has to be
        # westward too, or she can no longer walk into the coach.
        import re
        with open(os.path.join(ROOT, "game/game/world/RailLine.gd")) as handle:
            rail = handle.read()
        pts = [(float(a), float(c)) for a, _, c in re.findall(
            r"Vector3\(([-\d.]+), ([-\d.]+), ([-\d.]+)\)", rail)]
        self.assertGreaterEqual(len(pts), 8, "the loop lost its shape")
        p0, p1, plast = pts[0], pts[1], pts[-1]
        self.assertAlmostEqual(p0[1], p1[1], delta=0.01, msg="the platform leg is not straight")
        self.assertAlmostEqual(p0[1], plast[1], delta=0.01,
                              msg="the approach to the platform is not straight")
        tangent = (p1[0] - plast[0], p1[1] - plast[1])
        self.assertLess(abs(tangent[1]) / abs(tangent[0]), 0.02, "the train does not run west")
        # and the stop belongs to the station: the platform lies 4 m north of the
        # station's own datum, so the leg has to pass just south of it, on land
        deck = self.plan["station"]["deck"]
        self.assertLess(abs(p0[0] - deck[0]), 12.0, "the stop drifted off the station")
        self.assertLess(p0[1] - deck[1], 0.0, "the track runs north of the platform")
        self.assertGreater(p0[1] - deck[1], -10.0, "the track is too far south of the platform")
        self.assertGreater(shore_distance(self.plan, p0), -40.0, "the stop is out at sea")
        # The line may run over water - it always has, and the owner wants it to - but
        # it may never lie loose: every metre of it either stands in trestles (Railway
        # builds them wherever the bed clears the floor by two metres), or rests on
        # ground, or sits on the embankment the plan gives its two beach crossings. The
        # band in between is what the owner photographed: rails standing in the surf.
        laid = self.plan["rail"]
        berm = self.plan["rail_berm"]
        n = len(laid)
        for i in range(n):
            x0, z0, y0 = laid[i]
            x1, z1, y1 = laid[(i + 1) % n]
            steps = max(1, int(round(math.hypot(x1 - x0, z1 - z0) / 4.0)))
            for k in range(steps):
                t = k / float(steps)
                x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
                y = y0 + (y1 - y0) * t
                bed = y - 0.30  # Railway.SLEEPER_BOTTOM: where the bed itself sits
                ground = bare_ground(self.plan, (x, z))
                for leg in berm:
                    for j in range(len(leg["line"]) - 1):
                        ax, az = leg["line"][j]
                        bx, bz = leg["line"][j + 1]
                        if seg_dist(x, z, ax, az, bx, bz) < leg["half"]:
                            ground = max(ground, float(leg["top"]))
                clear = bed - ground
                self.assertTrue(clear <= 0.55 or clear >= 2.0 or self._channel((x, z)) > 0.0,
                                "the bed floats %.2f m over the ground at (%.0f, %.0f)"
                                % (clear, x, z))

    def test_the_plan_and_the_rails_measure_the_same_line(self):
        # island.json: rail is the line of record; RailLine.gd: POINTS is the same
        # centreline with its heights. A drift between them puts the train on ground
        # the plan never measured, which is how the last one ended up in the surf.
        with open(os.path.join(ROOT, "game/game/world/RailLine.gd")) as handle:
            rail = handle.read()
        start = rail.index("const POINTS")
        block = rail[start:rail.index("\n]", start) + 2]
        laid_by_godot = [(float(a), float(c)) for a, _, c in re.findall(
            r"Vector3\(([-\d.]+), ([-\d.]+), ([-\d.]+)\)", block)]
        laid = [(float(x), float(z)) for x, z, _ in self.plan["rail"]]
        self.assertEqual(laid_by_godot, laid, "the laid line is not the planned line")
        for x, z, y in self.plan["rail"]:
            d = shore_distance(self.plan, (x, z))
            if d > 4.0:  # the part out at sea has to stand clear of the floor
                self.assertGreater(y - 0.30 - max(SEABED, SEA_LEVEL * (1.0 + d / 4.8) ** 1.5),
                                   -0.05, "the rails sink into the floor at (%.0f, %.0f)" % (x, z))

    def test_the_berth_is_dredged_and_every_house_fenced(self):
        # The boat floats or she does not: the berth pocket is dug below her keel,
        # every house plot carries its own yard fence in the plan, and the raised
        # east span clears the ferry's mast where her lane crosses (z 0,3).
        self.assertLess(island_ground(self.plan, self.plan["pier"]["berth"]), -1.5)
        for b in self.plan["buildings"]:
            if not b.get("shop"):
                self.assertTrue(b.get("paddock"), "%s has no yard fence in the plan" % b["name"])
        laid = self.plan["rail"]
        _, z0, y0 = laid[43]
        _, z1, y1 = laid[44]
        t = (z0 - 0.3) / (z0 - z1)
        bed = y0 + (y1 - y0) * t - 0.30
        self.assertGreaterEqual(bed, 4.4, "the bed over the ferry lane is %.2f m" % bed)

    def test_every_door_opens_on_a_way_that_reaches_a_road(self):
        # Nothing stands where it cannot be walked to: each plot's door has to sit at
        # the edge of a metalled way, and the street in front of it has to run to the
        # square, the bridge or the station - the owner's "jangan asal pasang".
        roads = self.plan["roads"]
        for door in self.plan["doors"]:
            x, z = (float(v) for v in door["at"])
            near = min(seg_dist(x, z, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1])
                       for pts in roads.values() for i in range(len(pts) - 1))
            self.assertLess(near, 8.5, "%s's door is %.0f m from any road" % (door["name"], near))
            self.assertLess(shore_distance(self.plan, (x, z)), -14.0,
                            "%s's door stands on the beach" % door["name"])
        for plot in self.plan["buildings"]:
            cx, cz = (float(v) for v in plot["at"])
            half = max(float(plot["w"]), float(plot["d"])) * 0.5
            for corner in ((cx - half, cz - half), (cx + half, cz + half)):
                self.assertLess(shore_distance(self.plan, corner), -14.0,
                                "%s is built on the shore" % plot["name"])
            for other in self.plan["bridges"]:
                bx, bz = (float(v) for v in other["at"])
                straddles = (abs(bx - cx) <= plot["w"] * 0.5 + 1.5
                             and abs(bz - cz) <= plot["d"] * 0.5 + 1.5)
                self.assertFalse(straddles, "%s is stood on a bridge" % plot["name"])


    def test_the_coach_floor_stands_a_step_above_its_platform(self):
        # Train.gd sits the coach at track_y + RAIL, and its floor is COACH_FLOOR_Y
        # above that; Station.gd's deck is DECK_Y. The sill ramp only works while the
        # floor lands a hand's width above the deck - raise the line by 0,4 m and the
        # ramp itself becomes a wall across the platform, so she can never walk in.
        with open(os.path.join(ROOT, "game/game/world/RailLine.gd")) as handle:
            rail = handle.read()
        with open(os.path.join(ROOT, "game/game/world/Train.gd")) as handle:
            train = handle.read()
        with open(os.path.join(ROOT, "game/game/world/Station.gd")) as handle:
            station = handle.read()
        ys = [float(y) for _, y, _ in re.findall(
            r"Vector3\(([-\d.]+), ([-\d.]+), ([-\d.]+)\)", rail)]
        rail_top = float(re.search(r"const RAIL := ([-\d.]+)", train).group(1))
        floor_y = float(re.search(r"const COACH_FLOOR_Y := ([-\d.]+)", train).group(1))
        deck_y = float(re.search(r"const DECK_Y := ([-\d.]+)", station).group(1))
        sill = ys[0] + rail_top + floor_y - deck_y
        self.assertGreater(sill, 0.0, "the coach floor sits below the platform")
        self.assertLess(sill, 0.25, "the step up into the coach is %.2f m" % sill)
        self.assertLess(abs(ys[1] - ys[0]), 0.05, "the platform leg of the track is not level")
        self.assertLess(abs(ys[-1] - ys[0]), 0.15, "the train comes into the stop on a slope")

    def test_the_harbour_was_moved_as_one_rigid_body(self):
        # ShopShip keeps every number it was built with and turns as a whole, so
        # the ferry's new home is that same rigid transform, not a new harbour.
        with open(os.path.join(ROOT, "game/game/world/ShopShip.gd")) as handle:
            ship = handle.read()
        self.assertIn("const HARBOUR_TURN := -90.0", ship)
        self.assertIn("const HARBOUR_AT := Vector2(188.0, 4.0)", ship)
        harbour = self.plan["pier"]["harbour"]
        self.assertEqual([harbour["turn"], harbour["at"]], [-90.0, [188.0, 4.0]])
        # the east beach is where the water is: gate inland, berth just off it
        self.assertLess(shore_distance(self.plan, self.plan["pier"]["gate"]), 0.0)
        self.assertGreater(shore_distance(self.plan, self.plan["pier"]["berth"]), 0.0)
        # and the west beach, now the join field, holds nothing at all
        cut_x = self.plan["cuts"][0]["x"]
        self.assertGreater(min(p[0] for p in self.plan["solids"]), cut_x,
                           "something solid is still planted west of the canal")
        self.assertGreater(min(p[0] for p in self.plan["solids"]), -200.0,
                           "the old harbour's yard is still standing in the meadow")


class FloorApronTest(unittest.TestCase):
    """Lantai tidak ngeglitch (penilaian HP 0.5.143): puncak ubin lantai
    adalah bidang datar, sedangkan bare_ground_at adalah heightfield
    1,5 m yang naik-turun beberapa cm di bawah rumah - segitiga terrain
    menembus ubin berbercak dan berkedip saat kamera bergerak. Tanah di
    bawah setiap petak (dan kafé beserta terasnya) diturunkan ke apron
    tetap di Diorama, ubin kafé dinaikkan relatif datumnya, dan kafé
    mendapat pelat tumbukan lantai seperti rumah. Ubin rumah sendiri
    tidak diubah: datum kakinya sudah benar sejak 0.5.141."""

    def test_apron_under_plots(self):
        diorama = open(os.path.join(ROOT, "game/game/world/Diorama.gd")).read()
        self.assertIn("func _plot_depress", diorama)
        self.assertIn("base = lerpf(base, -0.08, depress)", diorama)
        self.assertIn('bool(b.get("shop", false))', diorama)

    def test_cafe_tiles_clear_and_slab(self):
        shop = open(os.path.join(ROOT, "game/game/world/ShopHouse.gd")).read()
        self.assertIn('shop_floor_wooddark.glb", Vector3(-4.0 + ix * 2.0, -0.01,', shop)
        self.assertIn('shop_floor_woodlight.glb", Vector3(-4.0 + ix * 2.0, -0.01, 7.4)', shop)
        self.assertIn('"CafeFloor"', shop)
        self.assertNotIn(", -0.03, -6.0 + iz", shop)

    def test_house_tiles_untouched(self):
        kit = open(os.path.join(ROOT, "game/game/world/KitBuilding.gd")).read()
        self.assertIn("Vector3(-span_x * 0.5 + MOD * (float(ix) + 0.5), -0.01,", kit)


class HousePlanTest(unittest.TestCase):
    """Denah rumah-rumah: aturan arsitektur (keterjangkauan ruangan,
    jendela per ruangan, tangga yang nyaman, perabot tidak menembus)
    diperiksa di atas kertas sebelum Godot menyusun satu pun papan.
    Aturannya diadaptasi dari skill agen terbuka
    architectural-concept-design (Mhrnqaruni, MIT); denahnya ditulis
    tools/house_plans.py dan dimakan KitBuilding.gd apa adanya."""

    @classmethod
    def setUpClass(cls):
        cls.plan = load_plan()
        spec = importlib.util.spec_from_file_location(
            "check_house_plans", os.path.join(ROOT, "tools", "check_house_plans.py"))
        cls.checker = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cls.checker)
        with open(os.path.join(ROOT, "game/game/world/KitBuilding.gd")) as handle:
            cls.kit = handle.read()
        with open(os.path.join(ROOT, "game/game/world/HouseInterior.gd")) as handle:
            cls.interior = handle.read()

    def test_every_house_plan_passes_the_architectural_rules(self):
        findings = self.checker.check_island(self.plan)
        self.assertEqual(findings.items, [],
                         "house plan findings: %s" % findings.items)

    def test_the_builder_speaks_plan(self):
        for needle in ("_read_plan()", "_plan_walls()", "_plan_stairs()",
                       "_plan_window(", "_balcony_door()",
                       "shop_stair_interior_simple.glb"):
            self.assertIn(needle, self.kit)

    def test_the_bed_and_table_stand_where_the_plan_says(self):
        rumah = {b["name"]: b for b in self.plan["buildings"]}["rumah"]
        furn = {f["name"]: f["rect"] for f in rumah["plan"]["levels"][0]["furniture"]}

        def vec(name):
            m = re.search(r"%s := Vector3\(([-0-9.]+), ([-0-9.]+), ([-0-9.]+)\)" % name, self.interior)
            self.assertIsNotNone(m, name)
            return float(m.group(1)), float(m.group(3))

        bx, bz = vec("BED_CENTER")
        self.assertAlmostEqual(bx, (furn["bed"][0] + furn["bed"][2]) / 2)
        self.assertAlmostEqual(bz, (furn["bed"][1] + furn["bed"][3]) / 2)
        m = re.search(r"table\.position = Vector3\(([-0-9.]+), 0\.0, ([-0-9.]+)\)", self.interior)
        self.assertIsNotNone(m)
        self.assertAlmostEqual(float(m.group(1)), (furn["table"][0] + furn["table"][2]) / 2)
        self.assertAlmostEqual(float(m.group(2)), (furn["table"][1] + furn["table"][3]) / 2)

    def test_replan_regenerates_the_same_plans(self):
        with open(os.path.join(ROOT, "tools/replan_island.py")) as handle:
            replan = handle.read()
        self.assertIn("from house_plans import house_plan", replan)
        self.assertIn('"plan": house_plan(b)', replan)


class VillageKitTest(unittest.TestCase):
    """The village's own papers, checked the way the engine would check them.

    Godot compiles these scripts the moment the world loads, and a compile error
    there is not a warning: the island simply does not appear. So the parts of
    the village that live in .gd - the kit builder, the plan it reads, the file
    that lays the rails - are read here and held against the kit's contents.
    """

    @classmethod
    def setUpClass(cls):
        with open(os.path.join(ROOT, "game/game/world/island.json")) as handle:
            cls.plan = json.load(handle)
        with open(os.path.join(ROOT, "game/game/world/KitBuilding.gd")) as handle:
            cls.kit = handle.read()

    def test_no_shipped_script_borrows_a_name_from_javascript(self):
        # Godot spells these ends_with / starts_with / find, and a wrong one is a
        # parse error that takes the whole world down with it, not a warning.
        bad = ("endsWith(", "startsWith(", "indexOf(", "charAt(", "toFixed(", "Math.")
        world = os.path.join(ROOT, "game/game")
        for folder, _, files in os.walk(world):
            for name in sorted(files):
                if not name.endswith(".gd"):
                    continue
                path = os.path.join(folder, name)
                with open(path, encoding="utf-8", errors="ignore") as handle:
                    text = handle.read()
                for word in bad:
                    self.assertNotIn(word, text,
                                     "%s calls String.%s, which Godot has not got"
                                     % (os.path.relpath(path, ROOT), word))

    def test_the_builder_only_names_parts_the_kit_actually_ships(self):
        # A missing part is not a fallback: _load_model answers null and the wall
        # simply is not there, with an ERROR line the review fails on.
        parts = set(re.findall(r"kitmodels/[a-z0-9_]+\.glb", self.kit))
        for kind in ("window_wide_flat", "window_thin_round", "door_flat"):
            for family in ("plaster", "unevenbrick"):
                parts.add("kitmodels/shop_wall_%s_%s.glb" % (family, kind))
        for plot in self.plan["buildings"]:
            parts.add("kitmodels/shop_roof_%s.glb" % plot.get("roof", "roundtiles_8x8"))
        for part in sorted(parts):
            self.assertTrue(os.path.exists(os.path.join(ROOT, "game/game/world", part)),
                            "the kit builder names a part that is not in kitmodels/: " + part)

    def test_the_village_is_spawned_by_path_not_by_class_name(self):
        # A packed build carries no global class list, which is why every
        # collaborator of the world is loaded by its res:// path.
        with open(os.path.join(ROOT, "game/game/world/Diorama.gd")) as handle:
            world = handle.read()
        self.assertIn('preload("res://game/world/KitBuilding.gd")', world)
        self.assertNotIn("KitBuilding.new()", world)

    def test_every_plot_stands_on_ground_the_map_painted(self):
        # The plots are placed at y = 0, so the painted map has to be flat and dry
        # under every one of them, and under the doorway in front of it.
        for plot in self.plan["buildings"]:
            at = (float(plot["at"][0]), float(plot["at"][1]))
            self.assertLess(shore_distance(self.plan, at), -12.0,
                            "%s stands on the beach" % plot["name"])
            self.assertEqual(mesh_height(self.plan, at), 0.0,
                             "%s stands on ground %.1f m off the plot floor"
                             % (plot["name"], mesh_height(self.plan, at)))
        for door in self.plan["doors"]:
            at = (float(door["at"][0]), float(door["at"][1]))
            self.assertEqual(mesh_height(self.plan, at), 0.0,
                             "%s's door opens on a slope" % door["name"])

    def test_the_rail_file_is_a_whole_file(self):
        # The line of rails is written from the plan by hand. A splice that leaves
        # half of the old list behind reads as a stray list, Godot cannot compile
        # the file, and every script that preloads it falls over in a heap.
        with open(os.path.join(ROOT, "game/game/world/RailLine.gd")) as handle:
            rail = handle.read()
        self.assertEqual(rail.count("["), rail.count("]"), "a bracket is left over")
        self.assertEqual(rail.count("("), rail.count(")"), "a parenthesis is left over")
        self.assertNotIn("\n = [", rail, "a list is hanging off nothing")
        self.assertEqual(len(re.findall(r"const POINTS", rail)), 1,
                         "the line of rails is declared more than once")

    def test_the_scripts_indent_the_way_the_engine_reads_them(self):
        # A wrong level is not cosmetic: GDScript cannot parse it, and a script
        # that cannot be parsed takes every script that preloads it with it. This
        # is how the village failed twice - a splice that kept one tab too few.
        for folder in ("game/game", "game/tests", "launcher"):
            root = os.path.join(ROOT, folder)
            for base, _, files in os.walk(root):
                for name in sorted(files):
                    if not name.endswith(".gd"):
                        continue
                    path = os.path.join(base, name)
                    with open(path, encoding="utf-8", errors="ignore") as handle:
                        bad = indent_problems(handle.read())
                    self.assertEqual(bad, [], "%s indents %s"
                                     % (os.path.relpath(path, ROOT), bad[:3]))

    def test_the_shops_terrace_furniture_keeps_off_the_road(self):
        # ShopHouse places its furniture in metres of its own plan, so a prop that
        # reaches the street is invisible until someone walks into it. It was the
        # terrace fence at z 19,9 and an apple crate at 19,2 that stopped her twelve
        # metres short of the square - both standing on the red road's own metalling.
        # A piece blocks a way when it overlaps that way's painted strip plus the
        # room a walker needs, so each piece is measured against the road it faces.
        mpp = float(self.plan["metres_per_pixel"])
        with open(os.path.join(ROOT, "game/game/world/ShopHouse.gd")) as handle:
            shop = handle.read()
        start = shop.index("func _build_terrace")
        body = shop[start:shop.index("\nfunc ", start + 10)]
        centre = (float(self.plan["cafe"][0]), float(self.plan["cafe"][1]))
        pieces = []  # each: world x, world z, half width, half depth
        for size, at in re.findall(
                r'_box\(Vector3\(([^)]+)\), Vector3\(([^)]+)\)', body):
            sx, _, sz = (float(v) for v in size.split(","))
            x, y, z = (float(v.strip()) if re.fullmatch(r" ?[-\d.]+", v.strip()) else 5.0
                       for v in at.split(","))
            if y <= 1.0:
                pieces.append((centre[0] + x, centre[1] + z, sx * 0.5, sz * 0.5))
        for at, radius in re.findall(
                r'_furn_cyl\("[^"]+", Vector3\(([^)]+)\), ([\d.]+)', body):
            x, y, z = (float(v.strip()) if re.fullmatch(r" ?[-\d.]+", v.strip()) else 5.0
                       for v in at.split(","))
            if y <= 1.0:
                r = float(radius)
                pieces.append((centre[0] + x, centre[1] + z, r, r))
        for at in re.findall(r'_piece\("[^"]+", Vector3\(([^)]+)\)', body):
            x, y, z = (float(v.strip()) if re.fullmatch(r" ?[-\d.]+", v.strip()) else 5.0
                       for v in at.split(","))
            if y <= 1.0:
                pieces.append((centre[0] + x, centre[1] + z, 0.6, 0.6))
        self.assertGreater(len(pieces), 8, "the terrace's pieces are not readable")
        for wx, wz, hx, hz in pieces:
            for name, pts in self.plan["roads"].items():
                # the painted width of the way: 20 px for a road, 11 px for a path
                half = (10.0 if name in ("red", "orange", "blue", "brown") else 5.5) * mpp
                for i in range(len(pts) - 1):
                    ax, az = float(pts[i][0]), float(pts[i][1])
                    bx, bz = float(pts[i + 1][0]), float(pts[i + 1][1])
                    dx, dz = bx - ax, bz - az
                    length = math.hypot(dx, dz)
                    if length <= 0.001:
                        continue
                    nx, nz = -dz / length, dx / length
                    # how far the piece reaches sideways from its own centre
                    reach = abs(hx * nx) + abs(hz * nz)
                    near = seg_dist(wx, wz, ax, az, bx, bz)
                    self.assertGreater(near, half + reach + 0.3,
                                       "a shop piece at (%.1f, %.1f) stands in the %s road"
                                       % (wx, wz, name))


if __name__ == "__main__":
    unittest.main()
