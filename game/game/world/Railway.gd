extends Node3D
## The track of the loop on its timber piles and tall trestles where the line
## climbs and dives over the sea, with rings of ripples where they stand in
## the water, and the edge that keeps her off the line on the beaches.

const RailLine = preload("res://game/world/RailLine.gd")
const Train = preload("res://game/world/Train.gd")
const PIECE := 6.8 # Metres of track in one instance.
const CHUNK := 6
const NEAR := 55.0
const EDGE := 1.05 # From the middle of the track to where she is stopped.
const SOLID := 8
const SLEEPER_BOTTOM := 0.30 # The bed of the track piece under its origin.
const LANE := Rect2(212.0, -2.0, 9.0, 4.6) # The ferry's water where her lane (z 0,3) crosses the raised east span: no bent, no foam ring stands in her way under the bed.
const TRESTLE_MIN := 2.0 # Clear height over ground where a bent is built.

var line := RailLine.new()
var train: Node3D
var _world: Node3D

# The line carries its own height (RailLine.gd): low on the beaches, climbing
# to the cave mouth, through the tunnel and down to the far island.
func track_y_at(s: float) -> float:
	return line.height_at(s)

func track_transform_at(s: float, y_offset: float = 0.0) -> Transform3D:
	var a: Vector2 = line.at(s - 0.5)
	var b: Vector2 = line.at(s + 0.5)
	var ya: float = track_y_at(s - 0.5)
	var yb: float = track_y_at(s + 0.5)
	var y: float = track_y_at(s) + y_offset
	var dist: float = maxf(a.distance_to(b), 0.001)
	var pitch: float = atan2(yb - ya, dist)
	var flat: Transform3D = line.frame(s, y)
	var basis: Basis = flat.basis * Basis(Vector3.RIGHT, pitch)
	return Transform3D(basis, flat.origin)

func build(world: Node3D) -> void:
	name = "Railway"
	_world = world
	var model: Node3D = world._load_model("railway/train.glb")
	if model == null:
		return
	var timber := ShaderMaterial.new()
	timber.shader = load("res://game/world/station.gdshader")
	timber.set_shader_parameter("horizon", world.HORIZON)
	world._share_ground(timber)
	_build_track(model, timber)
	_build_trestles(world, timber)
	_build_rings(world)
	_build_edge(world)
	train = Train.new()
	add_child(train)
	train.build(world, line, model, self)
	model.free()

func _build_track(model: Node3D, timber: Material) -> void:
	var count := roundi(line.length / PIECE)
	var span := line.length / count
	for look: Array in [["Track", 0.0, NEAR], ["TrackFar", NEAR, 0.0]]:
		var mesh: Mesh = (model.find_child(look[0], true, false) as MeshInstance3D).mesh
		mesh.surface_set_material(0, timber)
		for first in range(0, count, CHUNK):
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_colors = true # Without them the vertex colours count as black.
			many.use_custom_data = true
			many.mesh = mesh
			many.instance_count = mini(CHUNK, count - first)
			# The chunk stands at its own place, so its distance can be told.
			var s_mid := (first + many.instance_count * 0.5) * span
			var origin := line.frame(s_mid, track_y_at(s_mid))
			for i in many.instance_count:
				var s := (first + i + 0.5) * span
				var xf := track_transform_at(s, 0.0).scaled_local(Vector3(1, 1, span / PIECE))
				many.set_instance_transform(i, origin.affine_inverse() * xf)
				many.set_instance_color(i, Color.WHITE)
				# How much this piece bends; the shader curves it.
				many.set_instance_custom_data(i, Color(angle_difference(line.turn(s - span * 0.5 + 0.01), line.turn(s + span * 0.5 - 0.01)) / span, 0, 0, 0))
			var chunk := MultiMeshInstance3D.new()
			chunk.name = "%s%d" % [look[0], first / CHUNK]
			chunk.multimesh = many
			chunk.transform = origin
			chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			chunk.visibility_range_begin = look[1]
			chunk.visibility_range_end = look[2]
			chunk.visibility_range_begin_margin = 1.0 if look[1] > 0.0 else 0.0
			chunk.visibility_range_end_margin = 1.0 if look[2] > 0.0 else 0.0
			add_child(chunk)

func _build_rings(world: Node3D) -> void:
	var count := roundi(line.length / PIECE)
	var places: Array[Transform3D] = []
	for i in count:
		var s := (i + 0.5) * line.length / count
		var p2: Vector2 = line.at(s)
		if LANE.has_point(p2):
			continue # open water for the ferry: no foam ring in her lane
		if world.shore_distance(p2) > 1.2:
			places.append(line.frame(s, world.SEA_LEVEL + 0.02))
	var card := PlaneMesh.new()
	card.size = Vector2(4.6, 2.8)
	var foam := ShaderMaterial.new()
	foam.shader = load("res://game/world/pile_rings.gdshader")
	foam.set_shader_parameter("noise_tex", world.WorldArtwork.tex(world.TEX_DIR + "noise.png"))
	card.material = foam
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = card
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var rings := MultiMeshInstance3D.new()
	rings.name = "PileRings"
	rings.multimesh = many
	rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rings)

# Tall timber bents under the high line: where the track rides more than
# TRESTLE_MIN over the ground or the sea floor, a bent of posts and beams
# stands under it every piece length. The mesh is one bent, a metre tall
# from its top beam to its feet; each instance stretches to its ground.
func _build_trestles(world: Node3D, timber: Material) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	_box(verts, normals, colors, indices, Vector3(-1.12, -0.5, 0.0), Vector3(0.34, 1.0, 0.34), Basis.IDENTITY, Color(0.40, 0.32, 0.23))
	_box(verts, normals, colors, indices, Vector3(1.12, -0.5, 0.0), Vector3(0.34, 1.0, 0.34), Basis.IDENTITY, Color(0.40, 0.32, 0.23))
	_box(verts, normals, colors, indices, Vector3(0.0, -0.20, 0.0), Vector3(3.1, 0.3, 0.4), Basis.IDENTITY, Color(0.47, 0.38, 0.27))
	_box(verts, normals, colors, indices, Vector3(0.0, -0.60, 0.0), Vector3(2.7, 0.2, 0.3), Basis.IDENTITY, Color(0.44, 0.35, 0.25))
	for side: float in [-1.0, 1.0]:
		for zz: float in [-0.21, 0.21]:
			_box(verts, normals, colors, indices, Vector3(side * 0.52, -0.5, zz), Vector3(0.15, 1.2, 0.12), Basis(Vector3.BACK, side * 0.68), Color(0.37, 0.29, 0.21))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var bent := ArrayMesh.new()
	bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	bent.surface_set_material(0, timber)
	var count := roundi(line.length / PIECE)
	var span := line.length / count
	var places: Array[Transform3D] = []
	for i in count:
		var s := (i + 0.5) * span
		var p: Vector2 = line.at(s)
		var top: float = line.height_at(s) - SLEEPER_BOTTOM
		var ground: float = world.ground_at(p)
		if LANE.has_point(p):
			continue # the ferry's clear span: no bent stands in her lane
		if top - ground > TRESTLE_MIN:
			places.append(track_transform_at(s, -SLEEPER_BOTTOM).scaled_local(Vector3(1.0, top - ground + 1.2, 1.0)))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = bent
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var trestles := MultiMeshInstance3D.new()
	trestles.name = "Trestles"
	trestles.multimesh = many
	trestles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trestles)

# One box of the bent, flat-shaded in its own timber colour.
func _box(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array, center: Vector3, size: Vector3, rot: Basis, color: Color) -> void:
	var xf := Transform3D(rot, center).scaled_local(size)
	var faces := [
		[Vector3(-0.5, -0.5, 0.5), Vector3(0.5, -0.5, 0.5), Vector3(0.5, 0.5, 0.5), Vector3(-0.5, 0.5, 0.5), Vector3.BACK],
		[Vector3(0.5, -0.5, -0.5), Vector3(-0.5, -0.5, -0.5), Vector3(-0.5, 0.5, -0.5), Vector3(0.5, 0.5, -0.5), Vector3.FORWARD],
		[Vector3(0.5, -0.5, 0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, 0.5, -0.5), Vector3(0.5, 0.5, 0.5), Vector3.RIGHT],
		[Vector3(-0.5, -0.5, -0.5), Vector3(-0.5, -0.5, 0.5), Vector3(-0.5, 0.5, 0.5), Vector3(-0.5, 0.5, -0.5), Vector3.LEFT],
		[Vector3(-0.5, 0.5, 0.5), Vector3(0.5, 0.5, 0.5), Vector3(0.5, 0.5, -0.5), Vector3(-0.5, 0.5, -0.5), Vector3.UP],
		[Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, -0.5, 0.5), Vector3(-0.5, -0.5, 0.5), Vector3.DOWN],
	]
	for face in faces:
		var base := verts.size()
		var n: Vector3 = (xf.basis * (face[4] as Vector3)).normalized()
		for corner_v in face.slice(0, 4):
			verts.append(xf * (corner_v as Vector3))
			normals.append(n)
			colors.append(color)
		indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

# The train needs its track free: where the line runs over a beach, a low unseen
# edge on the land side ends her way.
func _build_edge(world: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "LineEdge"
	body.collision_layer = SOLID
	body.collision_mask = 0
	add_child(body)
	var s := 0.0
	while s < line.length:
		var seg: float = s + 1.5
		# A gap at each platform stop: the edge must not wall off the open
		# coach door, or she could never walk in herself.
		var near_stop: float = minf(absf(seg), absf(seg - float(line.length)))
		for stop_s: float in line.stops:
			near_stop = minf(near_stop, absf(seg - stop_s))
		var middle: Vector2 = line.at(seg)
		if near_stop > 3.4 and float(world.shore_distance(middle)) < 4.0:
			var way: Vector2 = line.ahead(s + 1.5)
			var right := Vector2(-way.y, way.x)
			var land: Vector2 = right if float(world.shore_distance(middle + right)) < float(world.shore_distance(middle - right)) else -right
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.1, 5.0, 3.3)
			shape.shape = box
			var place := middle + land * EDGE
			shape.transform = Transform3D(Basis.looking_at(Vector3(way.x, 0.0, way.y)), Vector3(place.x, 1.0, place.y))
			body.add_child(shape)
		s += 3.0
