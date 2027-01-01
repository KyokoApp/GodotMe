extends Node3D
## A little station: the owner's model sunk into a rise of sand, a fence with a
## gate and plants at its feet. Shapes come from station.glb (tools/build_station.py),
## in metres of the first island, where it stands on the north beach; every number
## here counts in those. On the far island the same station is turned as a whole.
##
## The denah moved it again, to the far right of the island: it stands as one
## rigid body at SHIFT and every number below keeps counting in the model's own
## frame, so the deck now lies at x 178,4..189,6 and z -26,9..-21,1: the furthest
## east anything standing on the island is, seven metres from the waterline.

const SHIFT := Vector2(150.0, 11.5) # Metres the platform moved: the east end.
# x and z of the platform. The track-side edge reaches to -39,75 (the old model
# edge is FRONT): on the shifted line (z -29,60) the coach side stands 0,18 m
# clear of it and the ties end before it, so the ballast neither meets the
# wood nor strands the boarding gap (0.5.139 HP pass, ContentSmoke walk).
const DECK := Rect2(34.4, -39.75, 11.2, 6.22)
const DECK_Y := 0.62
const GATE_X := 43.6
const FRONT := -38.35
const PATCH := Rect2(30.0, -41.4, 21.0, 13.4) # The finer sand around it.
const PATCH_CELL := 0.42
const SOLID := 8 # Stops her, never the camera.
const RIM := 1.6
const HOUSE := AABB(Vector3(37.8, 0.7, -37.05), Vector3(5.1, 3.5, 2.75))
# Model, x, z, size. Heights come from the ground.
const PLANTS := [
	# Corners of the platform, where its base would show.
	["Bush_Common", 33.95, -38.0, 0.50], ["Bush_Common", 34.05, -36.7, 0.40], ["Bush_Common", 33.95, -33.35, 0.62], ["Bush_Common", 35.2, -32.95, 0.46],
	["Bush_Common", 46.15, -38.05, 0.52], ["Bush_Common", 46.2, -36.6, 0.42], ["Bush_Common", 46.2, -33.3, 0.60], ["Bush_Common", 45.35, -32.95, 0.40],
	["Bush_Common", 38.1, -32.95, 0.48], ["Bush_Common", 41.75, -32.95, 0.46], ["Bush_Common", 32.75, -32.6, 0.42], ["Bush_Common", 47.7, -31.3, 0.46],
	# Flowers between them.
	["Flower_3_Group", 36.3, -32.85, 0.34], ["Flower_3_Group", 37.15, -32.7, 0.30], ["Flower_3_Group", 39.4, -32.9, 0.36], ["Flower_3_Group", 40.6, -32.75, 0.32],
	["Flower_3_Group", 42.35, -32.75, 0.28], ["Flower_3_Group", 44.85, -32.75, 0.30], ["Flower_3_Group", 33.95, -35.3, 0.34], ["Flower_3_Group", 46.1, -34.9, 0.36],
	["Flower_3_Group", 33.6, -31.35, 0.30], ["Flower_3_Group", 42.2, -31.4, 0.30], ["Flower_3_Group", 45.1, -31.4, 0.30], ["Flower_4_Single", 38.9, -32.6, 0.30],
	["Flower_4_Single", 46.35, -35.7, 0.30], ["Flower_4_Single", 34.0, -34.4, 0.28],
	# Beach grass along the fence, the walls and the first piles.
	["Grass_Common_Short", 34.6, -31.6, 0.46], ["Grass_Common_Short", 35.7, -32.15, 0.40], ["Grass_Common_Short", 36.9, -31.65, 0.50], ["Grass_Common_Short", 38.3, -32.1, 0.38],
	["Grass_Common_Short", 39.5, -31.6, 0.46], ["Grass_Common_Short", 40.7, -32.1, 0.42], ["Grass_Common_Short", 41.6, -31.6, 0.44], ["Grass_Common_Short", 45.3, -32.15, 0.42],
	["Grass_Common_Short", 46.4, -31.6, 0.48], ["Grass_Common_Short", 47.35, -32.9, 0.44], ["Grass_Common_Short", 47.4, -34.6, 0.48], ["Grass_Common_Short", 47.3, -36.4, 0.42],
	["Grass_Common_Short", 33.2, -32.9, 0.42], ["Grass_Common_Short", 33.2, -34.9, 0.46], ["Grass_Common_Short", 33.25, -36.6, 0.40], ["Grass_Common_Short", 33.7, -37.5, 0.36],
	["Grass_Common_Short", 34.7, -38.62, 0.30], ["Grass_Common_Short", 36.9, -38.60, 0.24], ["Grass_Common_Short", 39.7, -38.62, 0.28], ["Grass_Common_Short", 42.6, -38.60, 0.24],
	["Grass_Common_Short", 45.2, -38.62, 0.30],
	# Stones at the fence, and the corners.
	["Rock_Medium_1", 33.55, -38.65, 0.20], ["Rock_Medium_2", 46.55, -38.7, 0.24], ["Rock_Medium_2", 47.55, -37.7, 0.18],
	["Rock_Medium_1", 33.0, -37.9, 0.17], ["Rock_Medium_3", 38.0, -38.62, 0.09], ["Rock_Medium_1", 41.2, -38.64, 0.10], ["Rock_Medium_2", 44.1, -38.62, 0.09],
	["Pebble_Round_1", 35.9, -38.7, 1.2], ["Pebble_Round_1", 40.4, -38.75, 1.0], ["Pebble_Round_1", 43.2, -38.75, 1.3], ["Pebble_Round_1", 36.2, -31.3, 1.3],
	["Pebble_Round_1", 40.1, -31.3, 1.1], ["Pebble_Round_1", 42.5, -30.8, 1.5], ["Pebble_Round_1", 44.8, -30.6, 1.2], ["Pebble_Round_1", 44.6, -29.0, 1.4],
	["Pebble_Round_1", 42.4, -28.3, 1.2], ["Pebble_Round_1", 47.6, -35.4, 1.3], ["Pebble_Round_1", 33.0, -34.0, 1.2],
]

var _world: Node3D
var _model: Node3D
var _house: MeshInstance3D
var _faded: ShaderMaterial # Its paint while the camera looks through it.
var _gone := 0.0

static func covers(p: Vector2, shift := Vector2.ZERO) -> bool:
	return PATCH.has_point(p - shift)

## Whether one of the plan's own things would stand in the station or on its line.
static func in_the_way(p: Vector2, shift := Vector2.ZERO) -> bool:
	var q := p - shift
	# The yard itself (deck, house, fence) and the track corridor past it:
	# nothing rooted here may stand on the wood or foul the line.
	if PATCH.grow(1.5).has_point(q):
		return true
	return q.x > 15.0 and q.x < 75.0 and q.y > -43.0 and q.y < -37.5

## Height of the sand here, or of the deck. `bare` is the beach without it.
static func height_at(p: Vector2, bare: float, shift := Vector2.ZERO) -> float:
	var q := p - shift
	return DECK_Y if DECK.has_point(q) else sand_at(q, bare)

# The sand leans against the walls: high on the land side, only to the foot of
# the stone wall at the front.
## Takes the platform's own frame; the world entry points subtract SHIFT first.
static func sand_at(p: Vector2, bare: float) -> float:
	if not PATCH.has_point(p):
		return bare
	var out := Vector2(maxf(maxf(DECK.position.x - p.x, p.x - DECK.end.x), 0.0), maxf(maxf(DECK.position.y - p.y, p.y - DECK.end.y), 0.0))
	var landward := smoothstep(FRONT - 0.2, FRONT + 2.4, p.y)
	var uneven := sin(p.x * 1.31 + p.y * 0.7) * 0.05 + sin(p.x * 0.57 - p.y * 1.9 + 2.0) * 0.045
	var top := lerpf(0.03, 0.40, landward) + uneven * (0.4 + 0.6 * landward)
	# Lower under the steps, so both stay in sight.
	top -= 0.17 * exp(-pow((p.x - GATE_X) / 0.95, 2.0)) * landward
	var fall := clampf(1.0 - out.length() / lerpf(1.3, 3.3, landward), 0.0, 1.0)
	var height := bare + maxf(top - bare, 0.0) * fall * fall * (3.0 - 2.0 * fall)
	var edge := minf(minf(p.x - PATCH.position.x, PATCH.end.x - p.x), minf(p.y - PATCH.position.y, PATCH.end.y - p.y))
	return lerpf(bare - 0.05, height + 0.012, smoothstep(0.0, RIM, edge))

## `like` is a finished station whose shapes this one shares.
func build(world: Node3D, ground: Material, like: Node3D = null) -> void:
	_world = world
	name = "Station"
	# The denah moved this station to the north-east beach. The far island hands
	# over its own transform, so only a platform still standing at the origin is
	# the main island's and only that one moves.
	if transform.origin == Vector3.ZERO:
		position = Vector3(SHIFT.x, 0.0, SHIFT.y)
	_build_sand(ground)
	if like != null and like._model != null:
		_copy_model(like)
	else:
		_build_model()
	_build_plants()
	_build_solids()

func _bare(p: Vector2) -> float:
	var at := transform * Vector3(p.x, 0.0, p.y)
	return _world.bare_ground_at(Vector2(at.x, at.z)) - transform.origin.y

func _build_sand(ground: Material) -> void:
	var cells := Vector2i((PATCH.size / PATCH_CELL).round())
	var step := PATCH.size / Vector2(cells)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for z in cells.y + 1:
		for x in cells.x + 1:
			var at := (PATCH.position + Vector2(x, z) * step).clamp(PATCH.position, PATCH.end - Vector2.ONE * 0.001)
			points.append(Vector3(at.x, sand_at(at, _bare(at)), at.y))
			var east := at + Vector2(0.2, 0)
			var south := at + Vector2(0, 0.2)
			var west := at - Vector2(0.2, 0)
			var north := at - Vector2(0, 0.2)
			normals.append(Vector3(sand_at(west, _bare(west)) - sand_at(east, _bare(east)), 0.4, sand_at(north, _bare(north)) - sand_at(south, _bare(south))).normalized())
			if x < cells.x and z < cells.y:
				var i := z * (cells.x + 1) + x
				var below := i + cells.x + 1
				indices.append_array([i, i + 1, below + 1, i, below + 1, below])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var sand := MeshInstance3D.new()
	sand.name = "StationSand"
	sand.mesh = mesh
	sand.material_override = ground # The island's own paint: same colours, same waves.
	sand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sand)
	var body := StaticBody3D.new()
	body.name = "SandCollision"
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)

func _build_model() -> void:
	var model: Node3D = _world._load_model("station/station.glb")
	if model == null:
		return
	var timber := ShaderMaterial.new()
	timber.shader = load("res://game/world/station.gdshader")
	timber.set_shader_parameter("horizon", _world.HORIZON)
	_world._share_ground(timber)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if String(part.name).begins_with("Track"): # The loop's own track (Railway.gd) runs here now.
			part.free()
			continue
		if String(part.name) == "Timber":
			part.mesh = _without_buffer_stop(part.mesh)
		var own: bool = String(part.name) == "Station"
		# From afar a version with a sixth of the triangles stands in.
		var turn := 48.0
		if String(part.name).ends_with("Far"):
			_world._dress(part.mesh)
			part.visibility_range_begin = turn
			part.visibility_range_begin_margin = 1.0
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		if String(part.name) != "Timber":
			part.visibility_range_end = turn
			part.visibility_range_end_margin = 1.0
		if own:
			_world._dress(part.mesh)
			part.mesh = _world.WorldArtwork.with_far_versions(part.mesh, [0.05, 0.12, 0.25])
			_house = part
			_faded = part.mesh.surface_get_material(0).duplicate()
			_faded.shader = load("res://game/world/station_house.gdshader")
			_ready_paint()
		else:
			part.mesh.surface_set_material(0, timber)
			part.mesh = _world.WorldArtwork.with_far_versions(part.mesh, [0.05, 0.12])
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if own or String(part.name) == "Timber" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
	_model = model

func _copy_model(like: Node3D) -> void:
	_model = like._model.duplicate()
	add_child(_model)
	_house = _model.find_child("Station", true, false) as MeshInstance3D
	_house.material_override = null
	_faded = like._faded.duplicate()
	_ready_paint()

# A speck under the floor in the same paint, so that it is ready when needed.
func _ready_paint() -> void:
	var speck := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.02
	speck.mesh = cube
	speck.material_override = _faded
	speck.position = Vector3(40.0, 0.3, -36.0)
	speck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(speck)

# The line used to end beside the platform; trains pass there now.
func _without_buffer_stop(source: Mesh) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var tri := [points[indices[i]], points[indices[i + 1]], points[indices[i + 2]]]
		var centre: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
		# Past the buffer stop (x 48.8) and north of the deck edge lie the old
		# model's own track bed and buffer remnants; the loop's ballast now
		# passes clear of the deck, so they go. (The old test read only the
		# first vertex, so triangles straddling the cut survived whole.)
		if centre.x < 48.8 and centre.z >= FRONT:
			kept.append_array([indices[i], indices[i + 1], indices[i + 2]])
	arrays[Mesh.ARRAY_INDEX] = kept
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, source.surface_get_material(0))
	return mesh

## The platform is narrow: with her back to the house the camera is inside it.
func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var player: Node3D = _world.player as Node3D
	if _house == null or camera == null or player == null:
		return
	var near := camera.global_position.distance_squared_to(player.global_position) < 81.0
	var eye := to_local(camera.global_position)
	var hidden := near and (HOUSE.grow(0.5).has_point(eye) or HOUSE.intersects_segment(eye, to_local(player.global_position + Vector3.UP * 1.1)) != null)
	var before := _gone
	_gone = move_toward(_gone, 1.0 if hidden else 0.0, delta * 5.0)
	if _gone != before:
		_faded.set_shader_parameter("gone", _gone)
		_house.material_override = _faded if _gone > 0.0 else null

func _build_plants() -> void:
	if _world._nature == null:
		return
	var garden := Node3D.new()
	garden.name = "Garden"
	add_child(garden)
	var random := RandomNumberGenerator.new()
	random.seed = 4117
	var places := {}
	for plant: Array in PLANTS:
		var at := Vector2(plant[1], plant[2])
		# Nothing grows on the wood any more (0.5.139 HP pass): vegetation
		# keeps off the whole yard; stones keep off the deck and the line.
		var kind := String(plant[0])
		if kind in ["Bush_Common", "Flower_3_Group", "Flower_4_Single", "Grass_Common_Short"]:
			if PATCH.grow(1.2).has_point(at):
				continue
		elif DECK.grow(0.8).has_point(at) or (at.x > 15.0 and at.x < 75.0 and at.y > -43.0 and at.y < -37.5):
			continue
		if not places.has(plant[0]):
			places[plant[0]] = [] as Array[Transform3D]
		var size: float = plant[3]
		var sunk: float = {"Bush_Common": 0.10, "Pebble_Round_1": 0.01}.get(plant[0], 0.04)
		places[plant[0]].append(Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size), Vector3(at.x, sand_at(at, _bare(at)) - sunk, at.y)))
	for model: String in places:
		_world._plant(garden, model, places[model])
	for plant: GeometryInstance3D in garden.get_children(): # Knee-high things; nobody sees them from the forest.
		plant.visibility_range_end = 70.0

# ----------------------------------------------------------------- to walk on --
func _build_solids() -> void:
	var ground := StaticBody3D.new() # Also keeps the camera out.
	ground.name = "PlatformCollision"
	add_child(ground)
	_box(ground, Vector3(DECK.get_center().x, DECK_Y - 0.75, DECK.get_center().y), Vector3(DECK.size.x, 1.5, DECK.size.y))
	var things := StaticBody3D.new()
	things.name = "StationSolids"
	things.collision_layer = SOLID
	things.collision_mask = 0
	add_child(things)
	# The steps are one easy slope to her, wider than they look.
	_slope(things, Vector3(GATE_X, DECK_Y, DECK.end.y - 0.02), Vector3(GATE_X, 0.16, DECK.end.y + 1.35), 1.65)
	# So are the other edges: whoever steps off a side walks straight back up.
	_slope(things, Vector3(DECK.get_center().x, DECK_Y, DECK.end.y - 0.02), Vector3(DECK.get_center().x, 0.22, DECK.end.y + 0.75), DECK.size.x)
	for side: float in [-1.0, 1.0]:
		var edge := DECK.get_center().x + side * DECK.size.x * 0.5
		_slope(things, Vector3(edge - side * 0.02, DECK_Y, DECK.get_center().y), Vector3(edge + side * 0.75, 0.22, DECK.get_center().y), DECK.size.y, Vector3.BACK)
	_box(things, Vector3(40.42, 2.0, -35.65), Vector3(4.95, 2.8, 2.75)) # The house; it fades before the camera.
	# The bench stands flush against the house's front wall: no slot between
	# them for her to wedge into sideways and get stuck tilted.
	_box(things, Vector3(39.35, 1.0, -37.30), Vector3(2.0, 0.8, 0.55)) # Bench.
	_box(things, Vector3(36.85, 1.5, -36.75), Vector3(1.45, 1.8, 0.26)) # Notice board.
	_box(things, Vector3(44.42, 2.0, -36.0), Vector3(0.28, 2.8, 0.28)) # Poles.
	_box(things, Vector3(35.75, 2.0, -36.0), Vector3(0.28, 2.8, 0.28))
	for fence: Array in [[33.5, -31.9, 42.75, -31.9], [44.45, -31.9, 47.1, -31.9], [33.5, -31.9, 33.5, -37.6], [47.1, -31.9, 47.1, -37.6]]:
		var middle := Vector3((fence[0] + fence[2]) * 0.5, 0.4, (fence[1] + fence[3]) * 0.5)
		_box(things, middle, Vector3(absf(fence[2] - fence[0]) + 0.12, 1.8, absf(fence[3] - fence[1]) + 0.12))

func _box(body: StaticBody3D, middle: Vector3, size: Vector3, turn := 0.0) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = middle
	shape.rotation.y = turn
	body.add_child(shape)

# A plate from one edge to another, both running along `across`.
func _slope(body: StaticBody3D, high: Vector3, low: Vector3, width: float, across := Vector3.RIGHT) -> void:
	var points := PackedVector3Array()
	for x: float in [-width * 0.5, width * 0.5]:
		for end: Vector3 in [high, low]:
			points.append(end + across * x)
			points.append(end + across * x + Vector3.DOWN * 0.8)
	var shape := CollisionShape3D.new()
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = points
	shape.shape = wedge
	body.add_child(shape)
