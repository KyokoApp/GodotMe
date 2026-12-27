extends Node3D
## The far island: a station on its west beach, a wide green valley to walk in
## and the twin peaks at its east end. Its plan is far.json, made by
## tools/build_far_island.py; ground, water, plants and light are the first island's.

const DIR := "res://game/world/railway/"
const StationPlace = preload("res://game/world/Station.gd")
const CELL := 1.6
const FOOT := 0.5 # The ground climbs this much to meet the mountain,
const FOOT_WIDTH := 6.0 # over so many metres.
# Things the size of a hand are not drawn from the train.
const SEEN := {"Flower_3_Group": 65.0, "Flower_4_Single": 65.0, "Pebble_Round_1": 40.0, "Bush_Common": 110.0, "Rock_Medium_1": 110.0, "Rock_Medium_2": 110.0, "Rock_Medium_3": 110.0}
const TREE_NEAR := 95.0 # Metres from the camera at which a tree becomes a light one.
const TREE_FAINT := 128.0 # And a very light one.
const PEAK_FAR := 146.0 # The mountain's; its far version is one small mesh.
const GONE := Transform3D(Basis(Vector3(0.0001, 0, 0), Vector3(0, 0.0001, 0), Vector3(0, 0, 0.0001)), Vector3(0, -50, 0))
# The mountain's own pictures, toned to the island: tint, share of meadow green.
const PEAK_LOOKS := {
	"PeakRock": [Vector3(0.96, 0.88, 0.86), 0.0], "PeakRock_Dark": [Vector3(0.92, 0.86, 0.90), 0.0], "PeakScree": [Vector3(0.98, 0.92, 0.84), 0.12],
	"PeakSnow": [Vector3(1.0, 0.97, 0.94), 0.0], "PeakGrass": [Vector3(1.0, 1.0, 1.0), 1.0], "PeakAlpine_Grass": [Vector3(1.0, 1.0, 1.0), 0.72],
}

var at := Vector2.ZERO
var station: Node3D
var _plan: Dictionary = {}
var _half := Vector2.ONE
var _corner := 1.0
var _width := 1.0
var _peak := Vector2.ZERO
var _rim := PackedFloat32Array()
var _trees: Array[Array] = [] # Node, the batch of light ones, its number there.
var _batches := [] # Each batch of light trees with how many stand in it.
var _next_tree := 0
# The station is the first one's, turned to face west.
var _station_at := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(195.85, 0.0, -386.4))

func _init() -> void:
	name = "FarIsland"
	_plan = JSON.parse_string(FileAccess.get_file_as_string(DIR + "far.json"))
	at = Vector2(_plan.at[0], _plan.at[1])
	_half = Vector2(_plan.half[0], _plan.half[1])
	_corner = _plan.corner
	_width = _plan.width
	_peak = at + Vector2(_plan.peak[0], _plan.peak[1])
	_rim = PackedFloat32Array(_plan.rim)

func shore_distance(p: Vector2) -> float:
	var q := (p - at).abs() - _half + Vector2.ONE * _corner
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - _corner

# From the middle of the mountain to its foot, in this direction.
func _rim_at(way: Vector2) -> float:
	var f := fposmod(way.angle(), TAU) / TAU * _rim.size()
	var i := int(f) % _rim.size()
	return lerpf(_rim[i], _rim[(i + 1) % _rim.size()], f - floorf(f))

func bare_ground_at(p: Vector2) -> float:
	var beach := pow(maxf(0.0, 1.0 + shore_distance(p) / _width), 1.5)
	var from := p - _peak
	return maxf(-2.2, -0.5 * beach) + FOOT * smoothstep(FOOT_WIDTH, 0.0, from.length() - _rim_at(from))

func _in_station(p: Vector2) -> Vector2:
	var q := _station_at.affine_inverse() * Vector3(p.x, 0.0, p.y)
	return Vector2(q.x, q.z)

func ground_at(p: Vector2) -> float:
	var q := _in_station(p)
	var bare := bare_ground_at(p)
	return StationPlace.height_at(q, bare) if StationPlace.covers(q) else bare

func keep_inside(p: Vector2) -> Vector2:
	# The station yard stands in the shallows west of the waterline (its deck and
	# the train's door lie beyond the ankle-deep limit): she walks it freely.
	if Rect2(27.0, -44.4, 27.0, 19.4).has_point(_in_station(p)):
		return p
	var core := _half - Vector2.ONE * _corner
	var nearest := (p - at).clamp(-core, core) + at
	p = nearest + (p - nearest).limit_length(_corner + 0.7)
	# The mountain is there to be looked at: its slopes begin where she stops.
	var from := p - _peak
	var foot := _rim_at(from) + 0.5
	return _peak + from.normalized() * foot if from.length() < foot and from.length() > 0.01 else p

func build(world: Node3D, ground: ShaderMaterial, water: ShaderMaterial) -> void:
	var picture: Image = world.WorldArtwork.tex(DIR + "ground.png").get_image()
	picture.generate_mipmaps()
	var mask := ImageTexture.create_from_image(picture)
	var paint: ShaderMaterial = ground.duplicate()
	_settle(paint, mask)
	paint.set_shader_parameter("beach_half", _half)
	paint.set_shader_parameter("beach_corner", _corner)
	water.set_shader_parameter("far_at", at)
	water.set_shader_parameter("far_half", _half)
	water.set_shader_parameter("far_corner", _corner)
	var land: ArrayMesh = world.land_mesh(at, _half + Vector2.ONE * 45.0, CELL)
	var surface := MeshInstance3D.new()
	surface.name = "FarGround"
	surface.mesh = world.WorldArtwork.with_lods(land)
	surface.material_override = paint
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	var body := StaticBody3D.new()
	body.name = "FarGroundCollision"
	var shape := CollisionShape3D.new()
	shape.shape = land.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)
	station = StationPlace.new()
	station.transform = _station_at
	add_child(station)
	station.build(world, paint, world.station)
	station.name = "FarStation"
	_build_mountain(world)
	_build_plants(world)
	var blades: ShaderMaterial = world.grass_material()
	_settle(blades, mask)
	var grass := Node3D.new()
	grass.name = "FarGrass"
	grass.set_script(load("res://game/world/Grass.gd"))
	grass.position = Vector3(at.x, 0.0, at.y)
	add_child(grass)
	grass.call("build", blades, picture, _world_size(), _half, Vector2(99999.0, 99999.0), 0.0, Callable(), Callable(self, "ground_at"))

func _world_size() -> Vector2:
	return Vector2(_plan.world[0], _plan.world[1])

# The shared paint, set to this island's ground; it has no arena, house or diamond.
func _settle(paint: ShaderMaterial, mask: Texture2D) -> void:
	paint.set_shader_parameter("ground_mask", mask)
	paint.set_shader_parameter("world_size", _world_size())
	paint.set_shader_parameter("island_at", at)
	paint.set_shader_parameter("house", Vector3(9999, 9999, 0))
	paint.set_shader_parameter("arena", Vector3(9999, 9999, 1))
	paint.set_shader_parameter("home", Vector2(9999, 9999))

func _build_mountain(world: Node3D) -> void:
	var model: Node3D = world._load_model("railway/mountain.glb")
	if model == null:
		return
	var peaks := model.find_child("Peaks", true, false) as MeshInstance3D
	for i in peaks.mesh.get_surface_count():
		var original := peaks.mesh.surface_get_material(i) as BaseMaterial3D
		var picture := original.albedo_texture.get_image()
		picture.generate_mipmaps()
		var look: Array = PEAK_LOOKS[original.resource_name]
		var slope := ShaderMaterial.new()
		slope.shader = load("res://game/world/mountain.gdshader")
		slope.set_shader_parameter("picture", ImageTexture.create_from_image(picture))
		slope.set_shader_parameter("noise_tex", world.WorldArtwork.tex(world.TEX_DIR + "noise.png"))
		slope.set_shader_parameter("to_sun", world._to_sun())
		slope.set_shader_parameter("tint", look[0])
		slope.set_shader_parameter("meadow", look[1])
		slope.render_priority = 1 # After whatever stands before it.
		peaks.mesh.surface_set_material(i, slope)
	var mountain := MeshInstance3D.new()
	mountain.name = "TwinPeaks"
	mountain.mesh = world.WorldArtwork.with_lods(peaks.mesh)
	mountain.position = Vector3(_peak.x, 0.0, _peak.y)
	mountain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mountain.visibility_range_end = PEAK_FAR
	mountain.visibility_range_end_margin = 1.0
	add_child(mountain)
	var far := MeshInstance3D.new()
	far.name = "TwinPeaksFar"
	far.mesh = (model.find_child("PeaksFar", true, false) as MeshInstance3D).mesh
	var plain := ShaderMaterial.new()
	plain.shader = load("res://game/world/mountain.gdshader")
	plain.set_shader_parameter("noise_tex", world.WorldArtwork.tex(world.TEX_DIR + "noise.png"))
	plain.set_shader_parameter("to_sun", world._to_sun())
	plain.set_shader_parameter("painted", true)
	plain.render_priority = 1
	far.material_override = plain
	far.position = mountain.position
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.visibility_range_begin = PEAK_FAR - 3.0 # Never a moment without either.
	far.visibility_range_begin_margin = 1.0
	add_child(far)
	# On the ground's layer: the camera stays out of the slope as well.
	var body := StaticBody3D.new()
	body.name = "PeaksCollision"
	body.position = mountain.position
	var shape := CollisionShape3D.new()
	shape.shape = (model.find_child("PeaksSolid", true, false) as MeshInstance3D).mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)
	model.free()

func _build_plants(world: Node3D) -> void:
	if world._nature == null:
		return
	for pine: String in ["Pine_1", "Pine_2"]:
		var model: Node3D = world._load_model("models/%s.glb" % pine)
		if model == null:
			continue
		var tree := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		tree.owner = null
		tree.get_parent().remove_child(tree)
		tree.name = pine
		world._nature.add_child(tree)
		model.free()
	var root := Node3D.new()
	root.name = "FarNature"
	add_child(root)
	for model: String in _plan.props:
		var blocks := {}
		var trees: Array[Node] = []
		for prop: Array in _plan.props[model]:
			var p := at + Vector2(prop[0], prop[1])
			var block := Vector2i((p / 36.0).floor())
			if not blocks.has(block):
				blocks[block] = [] as Array[Transform3D]
			var sink: float = prop[4] if prop.size() > 4 else 0.04
			blocks[block].append(Transform3D(Basis(Vector3.UP, prop[2]).scaled(Vector3.ONE * float(prop[3])), Vector3(p.x, ground_at(p) - sink, p.y)))
		for block: Vector2i in blocks:
			var first := root.get_child_count()
			world._plant(root, model, blocks[block])
			for i in range(first, root.get_child_count()):
				if SEEN.has(model):
					(root.get_child(i) as GeometryInstance3D).visibility_range_end = SEEN[model]
				else:
					trees.append(root.get_child(i))
		if not trees.is_empty():
			_build_light_trees(world, model, trees)
	var body := StaticBody3D.new()
	body.name = "FarSolids"
	body.collision_layer = 8
	body.collision_mask = 0
	for solid: Array in _plan.solids:
		var p := at + Vector2(solid[0], solid[1])
		var post := CylinderShape3D.new()
		post.radius = solid[2]
		post.height = solid[3]
		var shape := CollisionShape3D.new()
		shape.shape = post
		shape.position = Vector3(p.x, ground_at(p) + post.height * 0.5 - 0.2, p.y)
		body.add_child(shape)
	add_child(body)

# From the sea the woods are ten small batches, from the other island ten tiny ones.
func _build_light_trees(world: Node3D, model: String, trees: Array[Node]) -> void:
	var leaves := [world._materials.get("TreeLeaves"), world._materials.get("Leaves_Pine")]
	var whole: ArrayMesh = (trees[0] as MeshInstance3D).mesh
	var batches: Array[MultiMesh] = []
	for look: Array in [["Light", 5, 0.0], ["Faint", 11, 0.42]]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = world.WorldArtwork.thinned(whole, leaves, look[1], look[2])
		many.instance_count = trees.size()
		for i in trees.size():
			many.set_instance_transform(i, (trees[i] as Node3D).transform if batches.size() == 1 else GONE)
		var batch := MultiMeshInstance3D.new()
		batch.name = String(look[0]) + model
		batch.multimesh = many
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.visible = batches.size() == 1
		add_child(batch)
		batches.append(many)
		_batches.append([batch, 0 if batches.size() == 1 else trees.size()])
	for i in trees.size():
		(trees[i] as Node3D).visible = false
		_trees.append([trees[i], batches, i, 2, _batches.size() - 2])

# Each tree changes by itself, a few looked at per frame.
func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _trees.is_empty():
		return
	for k in 16:
		_next_tree = (_next_tree + 1) % _trees.size()
		var own: Array = _trees[_next_tree]
		var tree := own[0] as Node3D
		var was: int = own[3]
		var away := camera.global_position.distance_to(tree.position)
		var now := 0 if away < TREE_NEAR + (4.0 if was == 0 else 0.0) else (1 if away < TREE_FAINT + (4.0 if was <= 1 else 0.0) else 2)
		if now == was:
			continue
		own[3] = now
		tree.visible = now == 0
		for look in 2:
			if look + 1 != was and look + 1 != now:
				continue
			var here: bool = look + 1 == now
			(own[1][look] as MultiMesh).set_instance_transform(own[2], tree.transform if here else GONE)
			var batch: Array = _batches[int(own[4]) + look]
			batch[1] += 1 if here else -1
			(batch[0] as Node3D).visible = batch[1] > 0
