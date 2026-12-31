"""The grown island's shore, checked in the plan rather than in the engine.

Mirrors the maths of ``game/game/world/Diorama.gd`` - the rounded-rect outline,
the beach's slope, the seabed's clamp and the terrain grid - so that the shore
spots the launcher walks (``launcher/tests/ContentSmoke.gd``) can be proven dry
or wet, and covered by the mesh at all, without waiting for a release run to
find out the hard way. It also pins the promise the island was grown on: four
times the area, the old coastline filled in, nothing planted in the new ring.
"""

import json
import math
import os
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


def mesh_height(plan, point, cell=CELL, reach=SHORE_REACH):
    """The height she stands on: the mesh's own triangle, corner cut and all."""
    (x0, z0), (cols, rows), step = grid(plan, cell, reach)
    i = min(max(int(math.floor((point[0] - x0) / step)), 0), cols - 1)
    j = min(max(int(math.floor((point[1] - z0) / step)), 0), rows - 1)
    if not (x0 <= point[0] <= x0 + cols * step and z0 <= point[1] <= z0 + rows * step):
        return None  # off the mesh: nothing there to hit
    fx = (point[0] - (x0 + i * step)) / step
    fz = (point[1] - (z0 + j * step)) / step
    h00 = bare_ground(plan, (x0 + i * step, z0 + j * step))
    h10 = bare_ground(plan, (x0 + (i + 1) * step, z0 + j * step))
    h11 = bare_ground(plan, (x0 + (i + 1) * step, z0 + (j + 1) * step))
    h01 = bare_ground(plan, (x0 + i * step, z0 + (j + 1) * step))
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
        # trees all keep inside the shore the island already had.
        spots = [point[:2] for point in self.plan["solids"]]
        spots += [point[:2] for group in self.plan["props"].values() for point in group]
        for point in spots:
            self.assertLess(self.old_shore_distance(point), 0.0, "planted in the grown ring: %s" % (point,))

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
        for name, limit in (("sand", 2.0), ("berth", 999.0), ("gate", -15.0)):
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
        self.assertLess(shore_distance(self.plan, [self.plan["pier"]["x"], self.plan["pier"]["yard_z"]]), -6.0)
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
        point = (self.centre[0] + self.half[0], self.centre[1])  # the waterline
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
        self.assertEqual(len(re.findall(r"Vector2\(%.1f, %.1f\)" % (cx, cz), dia)), 1,
                         "Diorama's grass exclusion is not on plan.cafe")
        self.assertTrue("absf(pos.x %s %.1f)" % ("+" if cx < 0 else "-", abs(cx)) in dia
                        and "absf(pos.z %s %.1f)" % ("-" if cz > 0 else "+", abs(cz)) in dia,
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


if __name__ == "__main__":
    unittest.main()
