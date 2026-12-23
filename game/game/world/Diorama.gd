class_name Diorama
extends Node3D
## The island from the owner's map plan: forest, lake, sand, a winding path, the
## house with its teleport point, an enemy area and a fight arena, with the sea
## around it. Positions come from island.json, made by tools/build_island.py.

const WORLD_DIR := "res://game/world/"
const TEX_DIR := WORLD_DIR + "textures/"
const WorldArtwork = preload("res://game/world/WorldArt.gd")
const PlayerController = preload("res://game/characters/Player.gd")
const SEA_LEVEL := -0.5
const CELL := 1.5 # Terrain grid.
const SPAWN_OFFSET := Vector3(0.0, 0.05, 2.4) # Just south of the diamond.
# Layer 4 is solid for the player only: trees never pull the camera in.
const SOLID_LAYER := 8
const PROP_CELL := 36.0 # Plants are batched per block, so blocks behind her cost nothing.
const GRASS_CELL := 12.0
const GRASS_RANGE := 25.0
const GRASS_PER_CELL := 170
# How plants are lit and moved, by material name in nature.glb.
const FOLIAGE := {
	"TreeLeaves": {"sway": 0.012, "up_light": 0.45, "near_fade": 3.6, "tint": Vector3(1.0, 1.0, 0.9)},
	"BushLeaves": {"tint": Vector3(0.13, 0.30, 0.05), "sway": 0.05, "up_light": 0.5, "near_fade": 2.0},
	"PlantLeaves": {"sway": 0.10, "up_light": 0.7},
	"Flowers": {"sway": 0.10, "up_light": 0.7},
	"Grass": {"sway": 0.30, "up_light": 1.0, "on_ground": 1.0, "far_fade": GRASS_RANGE, "cut": 0.0},
}

var player: CharacterBody3D
var home := Vector3.ZERO # Where she starts, returns and revives.
var _plan: Dictionary = {}
var _beach_half := Vector2.ONE
var _beach_corner := 1.0
var _beach_width := 1.0
var _lake := Vector4.ZERO # Centre x, centre z, radius x, radius z.
var _nature: Node
var _materials: Dictionary = {}
var _diamond: Node3D
var _clock := 0.0

func _ready() -> void:
	_plan = JSON.parse_string(FileAccess.get_file_as_string(WORLD_DIR + "island.json"))
	_beach_half = Vector2(_plan.beach.half[0], _plan.beach.half[1])
	_beach_corner = _plan.beach.corner
	_beach_width = _plan.beach.width
	_lake = Vector4(_plan.lake[0], _plan.lake[1], _plan.lake[2], _plan.lake[3])
	home = place("home") + SPAWN_OFFSET
	_build_environment()
	_build_terrain()
	_build_house()
	_build_nature()
	_build_home_point()
	_build_player()
	_build_fights()

func _process(delta: float) -> void:
	_clock += delta
	_diamond.position.y = 1.75 + 0.12 * sin(_clock * 1.6)
	_diamond.rotation.y += delta * 0.8

## Centre of a zone of the plan: home, house, lake, forest, sand or arena.
func place(zone: String) -> Vector3:
	return Vector3(_plan[zone][0], 0.0, _plan[zone][1])

func enemy_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for at in _plan.enemies:
		points.append(Vector3(at[0], 0.0, at[1]))
	return points

# --------------------------------------------------------------- outlines ----
# Metres outside the beach's waterline; negative on the island.
func shore_distance(point: Vector2) -> float:
	var q := point.abs() - _beach_half + Vector2.ONE * _beach_corner
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - _beach_corner

# Metres outside the lake; negative in it.
func lake_distance(point: Vector2) -> float:
	var radii := Vector2(_lake.z, _lake.w)
	var l := (point - Vector2(_lake.x, _lake.y)) / radii
	var k := l.length()
	return (k - 1.0) * k / (l / radii).length() if k > 0.001 else -minf(radii.x, radii.y)

func ground_at(point: Vector2) -> float:
	var sea := shore_distance(point)
	var lake := lake_distance(point)
	# Still falling where they meet the water, which keeps the waterline crisp.
	var beach := pow(maxf(0.0, 1.0 + sea / _beach_width), 1.5)
	var bank := pow(maxf(0.0, 1.0 - lake / 1.7), 1.5)
	return maxf(-2.2, SEA_LEVEL * (beach + bank))

## The nearest place she may stand: ankle-deep at most, in the sea and the lake.
func keep_inside(point: Vector2) -> Vector2:
	var core := _beach_half - Vector2.ONE * _beach_corner
	var nearest := point.clamp(-core, core)
	point = nearest + (point - nearest).limit_length(_beach_corner + 0.7)
	var middle := Vector2(_lake.x, _lake.y)
	var radii := Vector2(_lake.z, _lake.w) - Vector2.ONE * 0.6
	var l := (point - middle) / radii
	if l.length() < 1.0:
		point = middle + (l.normalized() if l.length() > 0.01 else Vector2.DOWN) * radii
	return point

# ------------------------------------------------------------ environment ----
func _build_environment() -> void:
	var env := Environment.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(WORLD_DIR + "day_sky.gdshader")
	sky_material.set_shader_parameter("noise_tex", WorldArtwork.tex(TEX_DIR + "noise.png"))
	var sky := Sky.new()
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.74, 0.90)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	# Subtle low-end compatible screen-space bloom for bright VFX.
	env.glow_enabled = true
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.83, 0.92)
	env.fog_light_energy = 1.0
	env.fog_density = 0.0028
	env.fog_sky_affect = 0.0
	var world_env := WorldEnvironment.new()
	world_env.name = "DayEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sunlight"
	sun.rotation_degrees = Vector3(-49, 34, 0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	# Only the fighters and the house cast shadows; the plants' are painted.
	sun.directional_shadow_max_distance = 35.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 0.5
	add_child(sun)

func _build_terrain() -> void:
	# Reaches past the shoreline until the bottom is hidden under the water.
	var cells := Vector2i(((_beach_half + Vector2.ONE * 5.0) * 2.0 / CELL).ceil())
	var corner := -Vector2(cells) * CELL * 0.5
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for z in cells.y + 1:
		for x in cells.x + 1:
			var at := corner + Vector2(x, z) * CELL
			vertices.append(Vector3(at.x, ground_at(at), at.y))
			var slope := Vector2(ground_at(at + Vector2(0.5, 0)) - ground_at(at - Vector2(0.5, 0)), ground_at(at + Vector2(0, 0.5)) - ground_at(at - Vector2(0, 0.5)))
			normals.append(Vector3(-slope.x, 1.0, -slope.y).normalized())
			if x < cells.x and z < cells.y:
				var i := z * (cells.x + 1) + x
				var below := i + cells.x + 1
				indices.append_array([i, i + 1, below + 1, i, below + 1, below])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var island := ArrayMesh.new()
	island.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var ground := MeshInstance3D.new()
	ground.name = "IslandGround"
	ground.mesh = island
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ground_mat := ShaderMaterial.new()
	ground_mat.shader = load(WORLD_DIR + "island_ground.gdshader")
	_share_ground(ground_mat)
	ground_mat.set_shader_parameter("arena", Vector3(_plan.arena[0], _plan.arena[1], _plan.arena[2]))
	ground.material_override = ground_mat
	add_child(ground)
	var body := StaticBody3D.new()
	body.name = "GroundCollision"
	var collision := CollisionShape3D.new()
	collision.shape = island.create_trimesh_shape()
	body.add_child(collision)
	add_child(body)

	# One plane is the sea and, through the hollow in the ground, the lake.
	var sea := MeshInstance3D.new()
	sea.name = "Ocean"
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(2400, 2400)
	sea.mesh = water_mesh
	sea.position.y = SEA_LEVEL
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water_mat := ShaderMaterial.new()
	water_mat.shader = load(WORLD_DIR + "island_water.gdshader")
	water_mat.set_shader_parameter("beach_half", _beach_half)
	water_mat.set_shader_parameter("beach_corner", _beach_corner)
	water_mat.set_shader_parameter("lake", _lake)
	sea.material_override = water_mat
	add_child(sea)

func _share_ground(material: ShaderMaterial) -> void:
	material.set_shader_parameter("ground_mask", WorldArtwork.tex(TEX_DIR + "ground.png"))
	material.set_shader_parameter("noise_tex", WorldArtwork.tex(TEX_DIR + "noise.png"))
	material.set_shader_parameter("world_size", Vector2(_plan.world[0], _plan.world[1]))

# ----------------------------------------------------------------- models ----
# The packs hold raw GLBs without import files.
func _load_model(file: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_buffer(FileAccess.get_file_as_bytes(WORLD_DIR + "models/" + file), "", state)
	if error != OK:
		push_error("Model 3D gagal dimuat: %s (%d)" % [file, error])
		return null
	return document.generate_scene(state) as Node3D

# One finished material per name, shared by every model that uses it.
func _dress(mesh: Mesh) -> void:
	for surface in mesh.get_surface_count():
		var original := mesh.surface_get_material(surface) as BaseMaterial3D
		if original == null:
			continue
		var key := original.resource_name
		if not _materials.has(key):
			var texture: Texture2D = original.albedo_texture
			if texture != null:
				var image := texture.get_image()
				if not image.has_mipmaps():
					image.generate_mipmaps()
					texture = ImageTexture.create_from_image(image)
			if FOLIAGE.has(key):
				var leaves := ShaderMaterial.new()
				leaves.shader = load(WORLD_DIR + "foliage.gdshader")
				leaves.set_shader_parameter("leaf_tex", texture)
				_share_ground(leaves)
				for setting in FOLIAGE[key]:
					leaves.set_shader_parameter(setting, FOLIAGE[key][setting])
				_materials[key] = leaves
			else:
				original.albedo_texture = texture
				original.roughness = 1.0
				original.metallic = 0.0
				original.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				_materials[key] = original
		mesh.surface_set_material(surface, _materials[key])

func _build_house() -> void:
	var house := _load_model("house.glb")
	if house == null:
		return
	house.name = "House"
	house.position = place("house")
	var scale_up: float = _plan.house[2]
	house.scale = Vector3.ONE * scale_up
	for part: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		_dress(part.mesh)
	add_child(house)
	# On the ground's layer, so the camera also stays outside the walls.
	var body := StaticBody3D.new()
	body.name = "HouseCollision"
	body.position = house.position
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.3, 4.4, 6.3) * scale_up
	collision.shape = box
	collision.position.y = box.size.y * 0.5
	body.add_child(collision)
	add_child(body)

func _build_nature() -> void:
	_nature = _load_model("nature.glb")
	if _nature == null:
		return
	var root := Node3D.new()
	root.name = "Nature"
	add_child(root)
	for model: String in _plan.props:
		var blocks := {}
		for prop in _plan.props[model]:
			var at := Vector2(prop[0], prop[1])
			var block := Vector2i((at / PROP_CELL).floor())
			if not blocks.has(block):
				blocks[block] = [] as Array[Transform3D]
			blocks[block].append(Transform3D(Basis(Vector3.UP, prop[2]).scaled(Vector3.ONE * float(prop[3])), Vector3(at.x, ground_at(at) - 0.04, at.y)))
		for block in blocks:
			_plant(root, model, blocks[block])
	_build_grass(root)
	_nature.free()
	var body := StaticBody3D.new()
	body.name = "Solids"
	body.collision_layer = SOLID_LAYER
	body.collision_mask = 0
	for solid in _plan.solids:
		var collision := CollisionShape3D.new()
		var post := CylinderShape3D.new()
		post.radius = solid[2]
		post.height = solid[3]
		collision.shape = post
		collision.position = Vector3(solid[0], ground_at(Vector2(solid[0], solid[1])) + post.height * 0.5 - 0.2, solid[1])
		body.add_child(collision)
	add_child(body)

func _plant(parent: Node3D, model: String, places: Array[Transform3D]) -> MultiMeshInstance3D:
	var source := _nature.find_child(model, true, false) as MeshInstance3D
	if source == null:
		push_error("Model alam tidak ada: " + model)
		return null
	_dress(source.mesh)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = source.mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var batch := MultiMeshInstance3D.new()
	batch.name = model
	batch.multimesh = many
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(batch)
	return batch

func _build_grass(parent: Node3D) -> void:
	var mask := WorldArtwork.tex(TEX_DIR + "ground.png").get_image()
	var world := Vector2(_plan.world[0], _plan.world[1])
	var arena := place("arena")
	var random := RandomNumberGenerator.new()
	random.seed = 437826
	var blocks := Vector2i((_beach_half / GRASS_CELL).ceil())
	for block_z in range(-blocks.y, blocks.y):
		for block_x in range(-blocks.x, blocks.x):
			var places: Array[Transform3D] = []
			for i in GRASS_PER_CELL:
				var at := (Vector2(block_x, block_z) + Vector2(random.randf(), random.randf())) * GRASS_CELL
				var turn := random.randf_range(0.0, TAU)
				var size := random.randf_range(0.55, 1.0)
				var pixel := Vector2i((at / world + Vector2.ONE * 0.5) * Vector2(mask.get_size()))
				if not Rect2i(Vector2i.ZERO, mask.get_size()).has_point(pixel):
					continue
				var zones := mask.get_pixelv(pixel)
				if zones.r > 0.35 or zones.g > 0.2 or zones.a < 0.6 or Vector2(at.x - arena.x, at.y - arena.z).length() < float(_plan.arena[2]) + 0.3:
					continue
				places.append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(size, size * random.randf_range(0.35, 0.55), size)), Vector3(at.x, ground_at(at) - 0.02, at.y)))
			if places.is_empty():
				continue
			var batch := _plant(parent, "Grass_Common_Short", places)
			batch.visibility_range_end = GRASS_RANGE + GRASS_CELL * 0.75

# ---------------------------------------------------- teleport and fights ----
func _build_home_point() -> void:
	var root := Node3D.new()
	root.name = "HomePoint"
	root.position = place("home")
	add_child(root)
	_diamond = Node3D.new()
	_diamond.name = "Diamond"
	root.add_child(_diamond)
	# A blue diamond with a white edge, as on the plan.
	for shell in [[1.0, Color(0.10, 0.46, 0.92), BaseMaterial3D.CULL_BACK], [1.12, Color(0.95, 0.98, 1.0), BaseMaterial3D.CULL_FRONT]]:
		var gem := SphereMesh.new()
		gem.radius = 0.62 * shell[0]
		gem.height = 2.0 * shell[0]
		gem.radial_segments = 4
		gem.rings = 1
		var part := MeshInstance3D.new()
		part.mesh = gem
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = shell[1]
		paint.cull_mode = shell[2]
		part.material_override = paint
		_diamond.add_child(part)
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.25
	torus.outer_radius = 1.4
	torus.rings = 40
	torus.ring_segments = 4
	ring.mesh = torus
	ring.scale.y = 0.3
	ring.position.y = 0.03
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.45, 0.80, 1.0)
	ring.material_override = glow
	root.add_child(ring)

func _build_player() -> void:
	player = PlayerController.new()
	player.name = "Player"
	player.position = home
	add_child(player)
	player.home = home
	player.collision_mask |= SOLID_LAYER

func _build_fights() -> void:
	var artifact := Node3D.new()
	artifact.name = "HologramArtifact"
	artifact.set_script(load("res://game/world/HologramArtifact.gd"))
	artifact.position = place("arena")
	add_child(artifact)
	artifact.call("configure", player)
	# Three residents spread over the enemy area; each guards its own point.
	var points := enemy_points()
	for i in points.size():
		var guard := CharacterBody3D.new()
		guard.name = "ComplexCorrupted" if i == 0 else "AreaSkeleton%d" % i
		guard.set_script(load("res://game/enemies/ComplexCorrupted.gd" if i == 0 else "res://game/enemies/SkeletonEnemy.gd"))
		if i > 0:
			guard.set("resident", true)
		add_child(guard)
		guard.global_position = points[i]
		guard.call("configure", player)
