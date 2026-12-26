extends Node3D
## The track of the loop on its timber piles, with rings of ripples where they
## stand in the sea, and the edge that keeps her off the line on both beaches.

const RailLine = preload("res://game/world/RailLine.gd")
const Train = preload("res://game/world/Train.gd")
const PIECE := 6.8 # Metres of track in one instance.
const CHUNK := 6
const NEAR := 55.0
const EDGE := 1.05 # From the middle of the track to where she is stopped.
const SOLID := 8
# Lowered track elevation: on beach/stations it sits low and flush with the land
# while preserving platform clearance, and over the sea the wooden sleepers sit
# right at the water surface (flush with SEA_LEVEL = -0.50, never deeply submerged).
const BEACH_TRACK_Y := -0.32
const SLEEPER_BOTTOM := 0.280
const SLEEPER_WATER_CLEARANCE := 0.015

var line := RailLine.new()
var train: Node3D
var _world: Node3D

func track_y_at(s: float) -> float:
	if _world == null:
		return 0.0
	var p: Vector2 = line.at(s)
	var wet: float = smoothstep(-1.0, 1.8, float(_world.shore_distance(p)))
	var water_y: float = _world.SEA_LEVEL - SLEEPER_BOTTOM + SLEEPER_WATER_CLEARANCE
	return lerpf(BEACH_TRACK_Y, water_y, wet)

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
		if world.shore_distance(line.at(s)) > 1.2:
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
		var near_stop: float = minf(minf(absf(seg), absf(seg - float(line.far_stop))), absf(seg - float(line.length)))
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
