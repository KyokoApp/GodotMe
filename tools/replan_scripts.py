#!/usr/bin/env python3
"""0.5.136: move the scripts that hold the old layout.

Every replacement is asserted: the tool stops if an anchor is missing or
matches twice, so nothing is quietly skipped. Run once.
"""
import sys

EDITS = []


def sub(path, old, new, count=1):
    EDITS.append((path, old, new, count))


D = "game/game/world/"

# ------------------------------------------------------------------- Station
# The whole station slides to the north-east beach; its own numbers stay the
# model's, and the world entry points take the shift.
sub(D + "Station.gd",
    "## here counts in those. On the far island the same station is turned as a whole.",
    "## here counts in those. On the far island the same station is turned as a whole.\n"
    "##\n"
    "## The denah moved this one to the north-east beach, so it stands as a whole at\n"
    "## SHIFT and every number below keeps counting in the model's own frame.")
sub(D + "Station.gd", "const DECK := Rect2(34.4, -38.35, 11.2, 4.82)",
    "const SHIFT := Vector2(45.0, -27.0) # Metres the platform moved: north-east beach.\n"
    "const DECK := Rect2(34.4, -38.35, 11.2, 4.82)")
sub(D + "Station.gd", "static func covers(p: Vector2) -> bool:\n\treturn PATCH.has_point(p)",
    "static func covers(p: Vector2, shift := Vector2.ZERO) -> bool:\n\treturn PATCH.has_point(p - shift)")
sub(D + "Station.gd",
    "static func in_the_way(p: Vector2) -> bool:\n\treturn p.x > 8.0 and p.x < 72.0 and p.y < -37.0",
    "static func in_the_way(p: Vector2, shift := Vector2.ZERO) -> bool:\n"
    "\tvar q := p - shift\n\treturn q.x > 8.0 and q.x < 72.0 and q.y < -37.0")
sub(D + "Station.gd",
    "static func height_at(p: Vector2, bare: float) -> float:\n"
    "\treturn DECK_Y if DECK.has_point(p) else sand_at(p, bare)",
    "static func height_at(p: Vector2, bare: float, shift := Vector2.ZERO) -> float:\n"
    "\tvar q := p - shift\n\treturn DECK_Y if DECK.has_point(q) else sand_at(q, bare)")
sub(D + "Station.gd", "static func sand_at(p: Vector2, bare: float) -> float:",
    "## Takes the platform's own frame; the world entry points subtract SHIFT first.\n"
    "static func sand_at(p: Vector2, bare: float) -> float:")
sub(D + "Station.gd", 'name = "Station"\n\t_build_sand(ground)',
    'name = "Station"\n\tposition = Vector3(SHIFT.x, 0.0, SHIFT.y) # The denah moved the site.\n\t_build_sand(ground)')

# ------------------------------------------------------------------- Diorama
sub(D + "Diorama.gd",
    "## The island from the owner's map plan: forest, lake, sand, a winding path, the",
    "## The island from the owner's map plan: forest, meadow, sand, a winding path, the")
sub(D + "Diorama.gd", "var _lake := Vector4.ZERO # Centre x, centre z, radius x, radius z.",
    "var _lake := Vector4.ZERO # Centre x, centre z, radius x, radius z; zero when filled in.")
sub(D + "Diorama.gd", "\t_lake = Vector4(_plan.lake[0], _plan.lake[1], _plan.lake[2], _plan.lake[3])",
    "\t# The lake was filled in to meadow: without the key it stays empty, and the\n"
    "\t# ground closes over it.\n"
    "\tif _plan.has(\"lake\"):\n"
    "\t\t_lake = Vector4(_plan.lake[0], _plan.lake[1], _plan.lake[2], _plan.lake[3])")
sub(D + "Diorama.gd", "# Metres outside the lake; negative in it.\nfunc lake_distance(point: Vector2) -> float:\n\tvar radii := Vector2(_lake.z, _lake.w)",
    "# Metres outside the lake; negative in it. Past a filled-in lake it is always dry.\n"
    "func lake_distance(point: Vector2) -> float:\n"
    "\tvar radii := Vector2(_lake.z, _lake.w)\n"
    "\tif radii.x <= 0.0 or radii.y <= 0.0:\n\t\treturn 10000.0")
sub(D + "Diorama.gd",
    "\treturn StationPlace.height_at(point, bare) if StationPlace.covers(point) else bare",
    "\treturn (StationPlace.height_at(point, bare, StationPlace.SHIFT)\n"
    "\t\tif StationPlace.covers(point, StationPlace.SHIFT) else bare)")
sub(D + "Diorama.gd",
    "\t# The field behind Toko Lavender (west of the shop) stays dead flat\n"
    "\t# for the crops to come, blended in over a couple of metres so no\n"
    "\t# step ever shows; the lane along its south edge leads to the pier.\n"
    "\tvar fw := smoothstep(-123.0, -120.5, point.x) * (1.0 - smoothstep(-110.0, -108.0, point.x))\n"
    "\tfw *= smoothstep(4.5, 7.0, point.y) * (1.0 - smoothstep(25.0, 27.5, point.y))\n"
    "\tif fw > 0.0:\n\t\tbase = lerpf(base, 0.0, fw)\n",
    "")
sub(D + "Diorama.gd",
    "\t# The harbour yard south of the field is flat at deck height too\n"
    "\t# (0.10, the ShopShip apron top), so the deck tiles lie on real\n"
    "\t# ground she walks on: no buried deck, no hidden step at its edge.\n"
    "\t# The field above stays untouched.\n"
    "\tvar yw := smoothstep(-127.0, -125.5, point.x) * (1.0 - smoothstep(-110.5, -109.0, point.x))\n"
    "\tyw *= smoothstep(27.0, 28.5, point.y) * (1.0 - smoothstep(37.5, 39.0, point.y))\n",
    "\t# The harbour yard at the new jetty (ShopShip: centreline x -230,\n"
    "\t# deck from z -73 inland to z -63) is flat at deck height (0.10, the\n"
    "\t# apron top), so the deck tiles lie on real ground she walks on: no\n"
    "\t# buried deck, no hidden step at its edge.\n"
    "\tvar yw := smoothstep(-239.0, -237.5, point.x) * (1.0 - smoothstep(-221.5, -220.0, point.x))\n"
    "\tyw *= smoothstep(-74.0, -72.5, point.y) * (1.0 - smoothstep(-63.5, -62.0, point.y))\n")
sub(D + "Diorama.gd",
    "\t# The fishing pier (ShopShip: centreline x -118, deck z 38..47)\n"
    "\t# juts past the shore clamp; its corridor stays walkable to the\n"
    "\t# pier end instead of stopping her ankle-deep at the waterline.\n"
    "\tif point.x > -120.2 and point.x < -115.8 and point.y > 37.5 and point.y < 47.6:",
    "\t# The fishing pier (ShopShip: centreline x -230, deck z -85..-73)\n"
    "\t# juts past the shore clamp; its corridor stays walkable to the\n"
    "\t# pier end instead of stopping her ankle-deep at the waterline.\n"
    "\tif point.x > -232.2 and point.x < -227.8 and point.y > -85.6 and point.y < -72.4:")
sub(D + "Diorama.gd",
    "\tvar middle := Vector2(_lake.x, _lake.y)\n\tvar radii := Vector2(_lake.z, _lake.w) - Vector2.ONE * 0.6\n"
    "\tvar l := (point - middle) / radii\n\tif l.length() < 1.0:",
    "\tif _lake.z <= 0.0 or _lake.w <= 0.0:\n\t\treturn point # No lake to keep her out of.\n"
    "\tvar middle := Vector2(_lake.x, _lake.y)\n\tvar radii := Vector2(_lake.z, _lake.w) - Vector2.ONE * 0.6\n"
    "\tvar l := (point - middle) / radii\n\tif l.length() < 1.0:")
sub(D + "Diorama.gd", '\twater_mat.set_shader_parameter("lake", _lake)',
    '\t# No pond any more: a tiny one far off the map keeps the shader whole.\n'
    '\twater_mat.set_shader_parameter("lake", _lake if _lake.z > 0.0 else Vector4(-4000.0, 0.0, 8.0, 8.0))')
sub(D + "Diorama.gd", "Vector2(-99.4, 16.0), Vector2(9.8, 5.6), Vector2(-118.0, 37.5), Vector2(8.4, 9.7))",
    "Vector2(-57.6, 36.2), Vector2(6.2, 7.8), Vector2(-230.0, -68.0), Vector2(9.0, 6.0))")
sub(D + "Diorama.gd", "\t\t\tif StationPlace.in_the_way(at):",
    "\t\t\tif StationPlace.in_the_way(at, StationPlace.SHIFT):")
sub(D + "Diorama.gd", "\t\tif StationPlace.in_the_way(solid_at):",
    "\t\tif StationPlace.in_the_way(solid_at, StationPlace.SHIFT):")
sub(D + "Diorama.gd", "\t# The door faces west, toward Toko Lavender across the yard path.",
    "\t# The door faces west, toward the lane that runs down to the respawn ground.")
sub(D + "Diorama.gd", "var shop_house: Node3D # Toko Lavender; loaded by path (packs have no class cache).",
    "var shop_house: Node3D # Kafe Lavender; loaded by path (packs have no class cache).")

# ------------------------------------------------------------------ RailLine
sub(D + "RailLine.gd", """const POINTS: Array[Vector3] = [
	Vector3(43.60, -0.32, -39.45),
	Vector3(-30.00, -0.32, -39.45),
	Vector3(-90.00, -0.65, -42.00),""",
    """const POINTS: Array[Vector3] = [
	Vector3(88.60, -0.32, -66.45),
	Vector3(20.00, -0.32, -66.45),
	Vector3(-40.00, -0.55, -60.00),
	Vector3(-90.00, -0.65, -50.00),""")
sub(D + "RailLine.gd", "\tVector3(104.00, -0.70, -80.00),\n\tVector3(82.00, -0.62, -44.00),\n\tVector3(64.00, -0.32, -39.45),",
    "\tVector3(104.00, -0.70, -80.00),\n\tVector3(96.00, -0.45, -71.00),")

# ------------------------------------------------------------------- MiniMap
sub(D + "MiniMap.gd",
    "const STATION_PATH: Array[Vector2] = [Vector2(40, -8.6), Vector2(40.6, -12.2), Vector2(40.2, -16.6), Vector2(39.8, -20.6), Vector2(41, -25), Vector2(43, -28.2), Vector2(43.6, -31.6)]",
    "const STATION_PATH: Array[Vector2] = [Vector2(85, -8.6), Vector2(85.6, -14.2), Vector2(85.2, -20.6), Vector2(84.8, -27.6), Vector2(86, -38), Vector2(88, -50.2), Vector2(88.6, -58.6)]")

# ------------------------------------------------------------------ ShopShip
sub(D + "ShopShip.gd", "## The little harbour beside Toko Lavender: Fish Shop, yard, pier and",
    "## The little harbour on the north-west coast: Fish Shop, yard, pier and")
sub(D + "ShopShip.gd", 'const PIER_X := -118.0 # Centreline of yard and pier (due south).',
    'const PIER_X := -230.0 # Centreline of yard and pier (due north to the sea).')
sub(D + "ShopShip.gd", "const PIER_Z0 := 38.0 # Apron south edge: the ramp starts here.",
    "const PIER_Z0 := -73.0 # Apron seaward edge: the ramp starts here.")
sub(D + "ShopShip.gd", "const PIER_Z1 := 47.0 # Sea end of the pier.",
    "const PIER_Z1 := -85.0 # Sea end of the pier, past the waterline.")
sub(D + "ShopShip.gd", "const BERTH2 := Vector2(-114.3, 46.0) # East side of the pier end, deep water.",
    "const BERTH2 := Vector2(-233.7, -88.0) # West side of the pier end, deep water.")
sub(D + "ShopShip.gd", "const BOAT_YAW := PI # Bow (-Z world) north, toward the pier while arriving.",
    "const BOAT_YAW := 0.0 # Bow (+Z world) south, toward the pier while arriving.")
sub(D + "ShopShip.gd", "const FAR_OFF := 170.0 # How far out to sea (due south) she starts.",
    "const FAR_OFF := 170.0 # How far out to sea (due north) she starts.")
sub(D + "ShopShip.gd", "var _off := FAR_OFF # Distance from the berth along +Z (seaward, south).",
    "var _off := FAR_OFF # Distance from the berth along -Z (seaward, north).")
sub(D + "ShopShip.gd", "_boat.position = Vector3(BERTH2.x, BOAT_Y, BERTH2.y + _off)",
    "_boat.position = Vector3(BERTH2.x, BOAT_Y, BERTH2.y - _off)")
sub(D + "ShopShip.gd", "var slope := atan2(0.55 - APRON_TOP, PIER_Z1 - PIER_Z0)",
    "var slope := atan2(0.55 - APRON_TOP, absf(PIER_Z1 - PIER_Z0))")
sub(D + "ShopShip.gd", "Vector3(0.16, 0.18, PIER_Z1 - PIER_Z0 + 0.8)",
    "Vector3(0.16, 0.18, absf(PIER_Z1 - PIER_Z0) + 0.8)")
sub(D + "ShopShip.gd", "Vector3(PIER_X, APRON_TOP - 0.285, 33.0)", "Vector3(PIER_X, APRON_TOP - 0.285, -68.0)")
sub(D + "ShopShip.gd", "Vector3(-125.0 + float(ix) * 2.0, APRON_TOP, 29.0 + float(iz) * 2.0)",
    "Vector3(-237.0 + float(ix) * 2.0, APRON_TOP, -71.0 + float(iz) * -2.0)")
sub(D + "ShopShip.gd", "\tvar north_z := 28.15\n\tvar west_x := -125.9\n\tvar east_x := -110.1\n\tvar south_z := 38.05",
    "\tvar north_z := -63.15\n\tvar west_x := -237.9\n\tvar east_x := -222.1\n\tvar south_z := -73.05")
sub(D + "ShopShip.gd", "_fence_run(Vector2(-125.9, north_z), Vector2(-119.7, north_z), wood_mat)",
    "_fence_run(Vector2(-237.9, north_z), Vector2(-231.7, north_z), wood_mat)")
sub(D + "ShopShip.gd", "_fence_run(Vector2(-117.7, north_z), Vector2(-110.1, north_z), wood_mat)",
    "_fence_run(Vector2(-229.7, north_z), Vector2(-222.1, north_z), wood_mat)")
sub(D + "ShopShip.gd", "_fence_run(Vector2(west_x, north_z), Vector2(west_x, 29.9), wood_mat)",
    "_fence_run(Vector2(west_x, north_z), Vector2(west_x, -64.9), wood_mat)")
sub(D + "ShopShip.gd", "_fence_run(Vector2(west_x, 32.5), Vector2(west_x, south_z), wood_mat)",
    "_fence_run(Vector2(west_x, -67.5), Vector2(west_x, south_z), wood_mat)")
sub(D + "ShopShip.gd", "holder.position = Vector3(-114.0, APRON_TOP, 31.5)",
    "holder.position = Vector3(-226.0, APRON_TOP, -66.5)")
sub(D + "ShopShip.gd", "\t_container(Vector2(-123.5, 31.2))", "\t_container(Vector2(-235.5, -66.2))")
sub(D + "ShopShip.gd", "_piece(\"shophouse/bench.glb\", Vector3(-114.7, APRON_TOP, 36.6), 0.0)",
    "_piece(\"shophouse/bench.glb\", Vector3(-226.7, APRON_TOP, -71.6), 0.0)")
sub(D + "ShopShip.gd", "\tfor bx in [-125.4, -124.2, -123.0]:", "\tfor bx in [-237.4, -236.2, -235.0]:")
sub(D + "ShopShip.gd", 'shophouse/barrel_apples.glb\" if bx == -124.2 else \"shophouse/barrel.glb\", Vector3(float(bx), APRON_TOP, 32.8), 0.0)',
    'shophouse/barrel_apples.glb\" if bx == -236.2 else \"shophouse/barrel.glb\", Vector3(float(bx), APRON_TOP, -67.8), 0.0)')
sub(D + "ShopShip.gd", "_piece(\"shophouse/crate_wooden.glb\", Vector3(-112.7, APRON_TOP, 34.4), 0.0)",
    "_piece(\"shophouse/crate_wooden.glb\", Vector3(-224.7, APRON_TOP, -69.4), 0.0)")
sub(D + "ShopShip.gd", "_piece(\"shophouse/farmcrate_apple.glb\", Vector3(-112.7, APRON_TOP + 0.55, 34.4), 0.0)",
    "_piece(\"shophouse/farmcrate_apple.glb\", Vector3(-224.7, APRON_TOP + 0.55, -69.4), 0.0)")
sub(D + "ShopShip.gd", "_piece(\"shophouse/farmcrate_carrot.glb\", Vector3(-111.6, APRON_TOP, 34.4), 0.0)",
    "_piece(\"shophouse/farmcrate_carrot.glb\", Vector3(-223.6, APRON_TOP, -69.4), 0.0)")
sub(D + "ShopShip.gd", "var trap_at := Vector2(-124.6, 36.3)", "var trap_at := Vector2(-236.6, -71.3)")
sub(D + "ShopShip.gd", "_rope_coil(Vector3(-111.9, APRON_TOP, 35.7), APRON_TOP, 1.25)",
    "_rope_coil(Vector3(-223.9, APRON_TOP, -70.7), APRON_TOP, 1.25)")
sub(D + "ShopShip.gd", "_rope_coil(Vector3(PIER_X + 1.2, _deck_y(44.9), 44.9), _deck_y(44.9), 1.0)",
    "_rope_coil(Vector3(PIER_X + 1.2, _deck_y(-79.9), -79.9), _deck_y(-79.9), 1.0)")
sub(D + "ShopShip.gd", "\tfor bx in [-124.5, PIER_X - 1.9, PIER_X + 1.9, -111.5]:",
    "\tfor bx in [-236.5, PIER_X - 1.9, PIER_X + 1.9, -223.5]:")
sub(D + "ShopShip.gd", "_bollard(Vector3(float(bx), APRON_TOP, 37.6), APRON_TOP, bol_mat)",
    "_bollard(Vector3(float(bx), APRON_TOP, -72.6), APRON_TOP, bol_mat)")
sub(D + "ShopShip.gd", "\tfor bz in [40.5, 43.5, 46.3]:", "\tfor bz in [-75.5, -78.5, -81.3]:")
sub(D + "ShopShip.gd", "for spec in [Vector3(-125.4, APRON_TOP, 37.4), Vector3(-110.6, APRON_TOP, 37.4)]:",
    "for spec in [Vector3(-237.4, APRON_TOP, -72.4), Vector3(-222.6, APRON_TOP, -72.4)]:")
sub(D + "ShopShip.gd", "_lamp(Vector3(PIER_X + float(side), _deck_y(46.4), 46.4))",
    "_lamp(Vector3(PIER_X + float(side), _deck_y(-81.4), -81.4))")
sub(D + "ShopShip.gd", "_piece(\"models/rowboat.glb\", Vector3(-121.6, BOAT_Y, 42.0), 0.0)",
    "_piece(\"models/rowboat.glb\", Vector3(-233.6, BOAT_Y, -77.0), 0.0)")
sub(D + "ShopShip.gd", "for spec in [[Vector2(-122.0, 50.5), 0.0], [Vector2(-118.0, 50.5), 1.3], [Vector2(-114.0, 50.5), 2.6], [Vector2(-114.3, 55.0), 0.7]]:",
    "for spec in [[Vector2(-234.0, -85.5), 0.0], [Vector2(-230.0, -85.5), 1.3], [Vector2(-226.0, -85.5), 2.6], [Vector2(-226.3, -90.0), 0.7]]:")
sub(D + "ShopShip.gd", "\t# Medieval pieces as Toko Lavender; the door leaf stays closed,",
    "\t# Medieval pieces as the fish stall; the door leaf stays closed,")

# ----------------------------------------------------------------- ShopHouse
sub(D + "ShopHouse.gd", "## Toko Lavender: the food-and-drink shophouse on the west meadow, built",
    "## Kafe Lavender: the food-and-drink shophouse beside the house, built")
sub(D + "ShopHouse.gd", "const CENTER := Vector2(-102.0, 16.0)", "const CENTER := Vector2(-57.6, 36.2)")
sub(D + "ShopHouse.gd", "\trotation.y = PI * 0.5 # The door faces east, toward the house across the yard path.",
    "\trotation.y = PI # The door faces north, up the steps to the house; the walls share a line.")

# -------------------------------------------------------------------- FullMap
sub(D + "FullMap.gd", '\t\t"name": "Rumah",\n\t\t"note": "Titik pulang di dekat rumah",\n\t\t"pos": Vector2(-40.4, 16.8),',
    '\t\t"name": "Rumah",\n\t\t"note": "Titik pulang di padang barat",\n\t\t"pos": Vector2(-150.0, 7.0),')
sub(D + "FullMap.gd", '\t\t"name": "Stasiun Pantai",\n\t\t"note": "Peron kereta pesisir utara",\n\t\t"pos": Vector2(43.6, -35.6),',
    '\t\t"name": "Stasiun Pantai",\n\t\t"note": "Peron kereta di pantai timur laut",\n\t\t"pos": Vector2(88.6, -62.5),')
sub(D + "FullMap.gd", """	{
		"id": "lake",
		"name": "Tepi Danau",
		"note": "Pesisir danau yang tenang",
		"pos": Vector2(3.4, -9.2),
		"icon": "lake",
		"island": "Pulau Awal",
		"lbl_side": "br",
	},
""", "")
sub(D + "FullMap.gd", '\t\t"name": "Arena",\n\t\t"note": "Pelataran tenggara",\n\t\t"pos": Vector2(52.8, 28.5),',
    '\t\t"name": "Arena",\n\t\t"note": "Pelataran tenggara, artifacts di tengah",\n\t\t"pos": Vector2(79.0, 52.0),')
sub(D + "FullMap.gd", '\t\t"id": "shop",\n\t\t"name": "Toko Lavender",\n\t\t"note": "Rumah toko di padang barat; makanan dan minuman",\n\t\t"pos": Vector2(-102.0, 28.8),',
    '\t\t"id": "shop",\n\t\t"name": "Kafe Lavender",\n\t\t"note": "Kafe di samping rumah; makanan dan minuman",\n\t\t"pos": Vector2(-57.6, 45.6),')

# --------------------------------------------------------------- ContentSmoke
sub("launcher/tests/ContentSmoke.gd", "\t\t\t[Vector2(3.4, -21.6), false]]:",
    "\t\t\t[Vector2(3.4, -21.6), true]]: # The filled lake is dry ground now.")


def main():
    dry = "--dry" in sys.argv
    files = {}
    failed = 0
    for path, old, new, count in EDITS:
        text = files.get(path)
        if text is None:
            text = open(path).read()
            files[path] = text
        hits = text.count(old)
        if hits != count:
            print("MISS (%d) %s :: %s" % (hits, path, old.splitlines()[0][:70]))
            failed += 1
            continue
        files[path] = text.replace(old, new)
    if failed:
        print("%d anchor(s) not found; nothing written" % failed)
        return 1
    for path, text in files.items():
        if not dry:
            open(path, "w").write(text)
        print("wrote %s" % path)
    print("%d edits over %d files%s" % (len(EDITS), len(files), " (dry)" if dry else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
