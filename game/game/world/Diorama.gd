class_name Diorama
extends Node3D
## Flat moonlit valley for the first third-person exploration prototype.

const WORLD_DIR := "res://game/world/"
const TEX_DIR := WORLD_DIR + "textures/"
const WorldArtwork = preload("res://game/world/WorldArt.gd")
const PlayerController = preload("res://game/characters/Player.gd")
const AREA_NAME := "Lembah Senja"
const AREA_SUBTITLE := "Jalan di bawah cahaya bulan"
const GROUND_SIZE := Vector2(44.0, 36.0) * 4.47213595 # 20x the original area
const WORLD_RADIUS := 9.2
const PATH_WIDTH := 2.0
# The approach runs from the south of the map to the cottage clearing.
const PATH := [Vector2(10, 17), Vector2(7, 12), Vector2(3, 8),
	Vector2(0, 4), Vector2(-2, 1), Vector2(-3, -1)]
const MODEL_FILES := {
	"pine": ["Pine_1.glb", "Pine_2.glb"],
	"oak": ["CommonTree_1.glb", "CommonTree_2.glb"],
	"rock": ["Rock_Medium_1.glb", "Rock_Medium_2.glb", "Rock_Medium_3.glb"],
	"grass": ["Grass_Common_Short.glb", "Grass_Common_Tall.glb"],
	"bush": ["Bush_Common.glb"],
}

var _templates: Dictionary = {}
var player: CharacterBody3D

func _ready() -> void:
	_build_environment()
	_build_terrain()
	_build_exploration()
	_build_player()
	if not get_tree().root.has_meta("arena_test_mode"):
		var exploration := Node3D.new()
		exploration.name = "Exploration"
		exploration.set_script(load("res://game/world/Exploration.gd"))
		add_child(exploration)
		exploration.call("configure", player)
		return
	# Legacy isolated arena fixture, used only by existing combat regression tests.
	_build_ruins()
	var arena := Node3D.new()
	arena.name = "ArenaDirector"
	arena.set_script(load("res://game/world/ArenaDirector.gd"))
	add_child(arena)
	arena.call("configure", player)

func _exit_tree() -> void:
	for template in _templates.values():
		if is_instance_valid(template):
			template.free()
	_templates.clear()

func _build_environment() -> void:
	var env := Environment.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(WORLD_DIR + "night_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.40, 0.46)
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.88
	env.tonemap_white = 6.0
	# Subtle low-end compatible screen-space bloom for bright VFX.
	env.glow_enabled = true
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.85
	env.glow_intensity = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.13, 0.18, 0.27)
	env.fog_light_energy = 0.85
	env.fog_density = 0.035
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.93
	var world_env := WorldEnvironment.new()
	world_env.name = "NightEnvironment"
	world_env.environment = env
	add_child(world_env)

	var moon := DirectionalLight3D.new()
	moon.name = "Moonlight"
	moon.rotation_degrees = Vector3(-49, 34, 0)
	moon.light_color = Color(0.76, 0.84, 1.0)
	moon.light_energy = 0.8
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 70.0
	moon.shadow_bias = 0.04
	moon.shadow_normal_bias = 1.2
	moon.shadow_blur = 1.4
	add_child(moon)

func _build_terrain() -> void:
	# The visible plane extends beyond the playable collision. Its edge is past
	# the camera's far clip even from the map boundary, fading into the fog.
	var visual_size := Vector2(44.0, 50.0)
	var stone := WorldArtwork.tex(TEX_DIR + "stone_anime.png")
	var stone_mat := WorldArtwork.ground_material(stone, 11, 12, Color(0.52, 0.57, 0.49))
	stone_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var meadow := MeshInstance3D.new()
	meadow.name = "LowerMeadow"
	var plane := PlaneMesh.new()
	plane.size = visual_size
	meadow.mesh = plane
	meadow.position.z = -9.0
	meadow.material_override = stone_mat
	add_child(meadow)

	# Physics floor for the third-person prototype.
	var floor_body := StaticBody3D.new()
	floor_body.name = "GroundCollision"
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(GROUND_SIZE.x, 0.2, GROUND_SIZE.y)
	shape_node.shape = shape
	shape_node.position.y = -0.1
	floor_body.add_child(shape_node)
	add_child(floor_body)

func _build_path() -> void:
	var root := Node3D.new()
	root.name = "WindingPath"
	add_child(root)
	var mat := ShaderMaterial.new()
	mat.shader = load(WORLD_DIR + "path.gdshader")
	mat.set_shader_parameter("dirt_tex", WorldArtwork.tex(TEX_DIR + "path_tile.png"))
	mat.set_shader_parameter("grass_tex", WorldArtwork.tex(TEX_DIR + "stone_anime.png"))
	mat.set_shader_parameter("half_width", PATH_WIDTH * 0.5)
	mat.set_shader_parameter("feather", 0.26)
	mat.set_shader_parameter("dirt_tint", Color(0.86, 0.89, 0.93))
	for i in range(PATH.size() - 1):
		var a: Vector2 = PATH[i]
		var b: Vector2 = PATH[i + 1]
		var quad := QuadMesh.new()
		quad.size = Vector2(PATH_WIDTH, a.distance_to(b) + PATH_WIDTH * 0.6)
		var mi := MeshInstance3D.new()
		mi.name = "PathLeg%d" % i
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mid := (a + b) * 0.5
		mi.position = Vector3(mid.x, 0.025, mid.y)
		mi.rotation = Vector3(-PI * 0.5, 0, 0)
		mi.rotate_y(atan2(-(b - a).x, -(b - a).y))
		root.add_child(mi)

func _build_landmarks() -> void:
	# Cottage is retained as the existing billboard until a 3D building is added.
	var cottage := MeshInstance3D.new()
	cottage.name = "Cottage"
	var quad := QuadMesh.new()
	quad.size = Vector2(5.0, 3.75)
	cottage.mesh = quad
	cottage.material_override = WorldArtwork.sprite_material(WorldArtwork.tex(TEX_DIR + "cottage.png"))
	cottage.position = Vector3(-3, 1.875, -3.0)
	add_child(cottage)
	var light := OmniLight3D.new()
	light.name = "CottageWarmLight"
	light.position = Vector3(-2.3, 2.0, -1.0)
	light.light_color = Color(1.0, 0.67, 0.35)
	light.light_energy = 1.4
	light.omni_range = 8.0
	light.shadow_enabled = false
	add_child(light)

func _build_vegetation() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 437826
	var root := Node3D.new()
	root.name = "Nature3D"
	add_child(root)
	# Group repeated small meshes into MultiMeshes to avoid one draw call per
	# clump on mobile. Keep the path and cottage entrance clear.
	for kind in ["bush"]:
		var variants: Array = MODEL_FILES[kind]
		for variant in range(variants.size()):
			var points: Array[Transform3D] = []
			var attempts := 95 if kind == "grass" else (25 if kind == "rock" else 20)
			for j in range(attempts):
				var x := rng.randf_range(-21, 21)
				var z := rng.randf_range(-17, 17)
				if _distance_to_path(Vector2(x, z)) < (1.5 if kind == "grass" else 2.4):
					continue
				if Vector2(x + 3, z + 3).length() < 4.4:
					continue
				var y := 0.0
				var factor := rng.randf_range(0.45, 0.9) if kind != "rock" else rng.randf_range(0.4, 1.05)
				var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * factor)
				points.append(Transform3D(basis, Vector3(x, y, z)))
			_add_multimesh(root, kind, variant, points)

func _distance_to_path(point: Vector2) -> float:
	var result := INF
	for i in range(PATH.size() - 1):
		result = minf(result, point.distance_to(Geometry2D.get_closest_point_to_segment(point, PATH[i], PATH[i + 1])))
	return result

func _template(kind: String, index: int) -> Node:
	var variants: Array = MODEL_FILES[kind]
	var model_name: String = variants[index % variants.size()]
	if not _templates.has(model_name):
		var path := WORLD_DIR + "models/" + model_name
		if not FileAccess.file_exists(path):
			push_error("Model 3D tidak ditemukan: %s" % path)
			return null
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var error := document.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state)
		if error != OK:
			push_error("Model 3D gagal dimuat: %s (%d)" % [path, error])
			return null
		var scene := document.generate_scene(state)
		if scene == null:
			push_error("Scene 3D gagal dibuat: %s" % path)
			return null
		_templates[model_name] = scene
	return _templates[model_name]

func _instance_model(kind: String, index: int) -> Node3D:
	var template := _template(kind, index)
	if template == null:
		return null
	return template.duplicate() as Node3D

func _add_multimesh(parent: Node3D, kind: String, variant: int, transforms: Array[Transform3D]) -> void:
	var template := _template(kind, variant)
	if template == null or transforms.is_empty():
		return
	var meshes := template.find_children("*", "MeshInstance3D", true, false)
	if template is MeshInstance3D:
		meshes.push_front(template)
	for child in meshes:
		var mesh_node := child as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null:
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh_node.mesh
		multimesh.instance_count = transforms.size()
		for i in range(transforms.size()):
			multimesh.set_instance_transform(i, transforms[i] * mesh_node.transform)
		var batch := MultiMeshInstance3D.new()
		batch.name = "%s3D_%d" % [kind.capitalize(), variant]
		batch.multimesh = multimesh
		if kind == "grass":
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(batch)

# Repeated stone slabs, moss and four unshadowed torches keep draw and light
# counts bounded for mobile. The play boundary remains clear of obstacles.
func _build_exploration() -> void:
	var root := Node3D.new()
	root.name = "ExplorationScenery"
	add_child(root)
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.29, 0.30, 0.28)
	rock.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var path := StandardMaterial3D.new()
	path.albedo_color = Color(0.48, 0.46, 0.40)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.35, 0.22, 0.14)
	var leaves := StandardMaterial3D.new()
	leaves.albedo_color = Color(0.20, 0.30, 0.22)
	leaves.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	# A central route with two short branching ruin paths.
	for spec in [[Vector3(0, 0.025, -9), Vector3(3.2, 0.05, 37)], [Vector3(-5, 0.03, -13), Vector3(10, 0.06, 2.1)], [Vector3(5, 0.03, -2), Vector3(10, 0.06, 2.1)]]:
		_box(root, "StonePath", spec[0], spec[1], path)
	for i in range(20):
		var z := 10.0 - i * 2.0
		for side in [-1.0, 1.0]:
			if i % 4 != 1:
				_box(root, "BrokenWall", Vector3(side * (10.0 + float(i % 3)), 0.65, z), Vector3(1.2, 1.3 + float(i % 3) * 0.3, 1.8), rock)
			if i % 3 == 0:
				var tree := Node3D.new()
				tree.position = Vector3(side * (6.5 + float(i % 4)), 0, z)
				root.add_child(tree)
				_box(tree, "Trunk", Vector3(0, 1, 0), Vector3(0.32, 2, 0.32), wood)
				var crown := MeshInstance3D.new()
				var cone := CylinderMesh.new()
				cone.top_radius = 0.0
				cone.bottom_radius = 1.15
				cone.height = 2.5
				cone.radial_segments = 6
				crown.mesh = cone
				crown.material_override = leaves
				crown.position.y = 2.4
				tree.add_child(crown)
	# A plank bridge over a shallow dark ravine, followed by a closed distant gate.
	_box(root, "Ravine", Vector3(0, 0.06, -19), Vector3(10, 0.08, 3), rock)
	for i in range(8):
		_box(root, "BridgePlank", Vector3(0, 0.16, -20.4 + i * 0.4), Vector3(3.1, 0.18, 0.34), wood)
	for x in [-2.0, 2.0]:
		_box(root, "GatePillar", Vector3(x, 1.5, -28), Vector3(0.8, 3.0, 0.8), rock)
	_box(root, "GateLintel", Vector3(0, 3.0, -28), Vector3(4.8, 0.7, 0.8), rock)
	_box(root, "SealedGate", Vector3(0, 1.3, -28), Vector3(3.2, 2.6, 0.3), wood)
	var bonfire := Node3D.new()
	bonfire.name = "Bonfire"
	bonfire.position = Vector3(0, 0, -6)
	root.add_child(bonfire)
	for i in range(3):
		var log := _box(bonfire, "Log", Vector3(0, 0.15, 0), Vector3(1.1, 0.22, 0.2), wood)
		log.rotation.y = i * PI / 3.0
	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	var mesh := SphereMesh.new()
	mesh.radius = 0.2
	mesh.height = 0.7
	mesh.radial_segments = 7
	mesh.rings = 4
	flame.mesh = mesh
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(1.0, 0.46, 0.12)
	fire.emission_enabled = true
	fire.emission = fire.albedo_color
	flame.material_override = fire
	flame.position.y = 0.55
	flame.visible = false
	bonfire.add_child(flame)
	for z in [6.0, -6.0, -17.0, -26.0]:
		var light := OmniLight3D.new()
		light.position = Vector3(3, 2, z)
		light.light_color = Color(1, 0.62, 0.30)
		light.light_energy = 1.2
		light.omni_range = 7
		root.add_child(light)
		_box(root, "Torch", Vector3(3, 1, z), Vector3(0.2, 2, 0.2), wood)

func _box(root: Node3D, label: String, pos: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	root.add_child(node)
	return node

func _build_ruins() -> void:
	var root := Node3D.new()
	root.name = "RuinedArena"
	add_child(root)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.24, 0.25, 0.26)
	stone.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	stone.roughness = 1.0
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color(0.23, 0.29, 0.20)
	moss.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var block := BoxMesh.new()
	block.size = Vector3.ONE
	block.material = stone
	var moss_block := BoxMesh.new()
	moss_block.size = Vector3.ONE
	moss_block.material = moss
	var walls := MultiMesh.new()
	walls.transform_format = MultiMesh.TRANSFORM_3D
	walls.mesh = block
	walls.instance_count = 40
	var growth := MultiMesh.new()
	growth.transform_format = MultiMesh.TRANSFORM_3D
	growth.mesh = moss_block
	growth.instance_count = 20
	for side in range(4):
		for i in range(10):
			var along := -9.45 + i * 2.1
			var height := 1.0 + 0.45 * float((i * 7 + side * 3) % 4)
			var pos := Vector3(along, height * 0.5, -10.5)
			var basis := Basis.IDENTITY.scaled(Vector3(2.0, height, 0.7))
			var turn := Basis(Vector3.UP, side * PI * 0.5)
			walls.set_instance_transform(side * 10 + i, Transform3D(turn * basis, turn * pos))
			if i % 2 == 0:
				growth.set_instance_transform(side * 5 + i / 2, Transform3D(turn * Basis.IDENTITY.scaled(Vector3(1.3, 0.12, 0.78)), turn * (pos + Vector3(0, height * 0.5, 0))))
	var wall_batch := MultiMeshInstance3D.new()
	wall_batch.name = "StoneWalls"
	wall_batch.multimesh = walls
	root.add_child(wall_batch)
	var moss_batch := MultiMeshInstance3D.new()
	moss_batch.name = "MossPatches"
	moss_batch.multimesh = growth
	moss_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(moss_batch)
	# Peripheral rubble and sparse grass accents, batched and outside combat space.
	var rubble := MultiMesh.new()
	rubble.transform_format = MultiMesh.TRANSFORM_3D
	rubble.mesh = block
	rubble.instance_count = 24
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.mesh = moss_block
	grass.instance_count = 32
	for i in range(32):
		var angle := TAU * i / 32.0
		var dist := 9.6 + 0.24 * float(i % 3)
		var at := Vector3(cos(angle) * dist, 0.14, sin(angle) * dist)
		grass.set_instance_transform(i, Transform3D(Basis(Vector3.UP, angle).scaled(Vector3(0.07, 0.28 + 0.05 * float(i % 3), 0.07)), at))
		if i < 24:
			var rubble_angle := TAU * i / 24.0
			var location := Vector3(cos(rubble_angle) * 9.8, 0.12, sin(rubble_angle) * 9.8)
			rubble.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rubble_angle * 2.0).scaled(Vector3(0.38, 0.24, 0.26)), location))
	for item in [["Rubble", rubble], ["GrassAccents", grass]]:
		var batch := MultiMeshInstance3D.new()
		batch.name = item[0]
		batch.multimesh = item[1]
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(batch)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(1.0, 0.57, 0.18)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.34, 0.06)
	flame_mat.emission_energy_multiplier = 1.3
	for pos in [Vector3(-8.5, 0, -8.5), Vector3(8.5, 0, -8.5), Vector3(-8.5, 0, 8.5), Vector3(8.5, 0, 8.5)]:
		var pillar := MeshInstance3D.new()
		pillar.mesh = block
		pillar.scale = Vector3(0.30, 1.3, 0.30)
		pillar.position = pos + Vector3.UP * 0.65
		root.add_child(pillar)
		var flame := MeshInstance3D.new()
		flame.name = "TorchFlame"
		var flame_mesh := SphereMesh.new()
		flame_mesh.radius = 0.16
		flame_mesh.height = 0.5
		flame_mesh.radial_segments = 6
		flame_mesh.rings = 4
		flame.mesh = flame_mesh
		flame.material_override = flame_mat
		flame.position = pos + Vector3.UP * 1.53
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(flame)
		var light := OmniLight3D.new()
		light.position = pos + Vector3.UP * 1.5
		light.light_color = Color(1.0, 0.55, 0.20)
		light.light_energy = 1.25
		light.omni_range = 5.5
		light.shadow_enabled = false
		root.add_child(light)

func _build_player() -> void:
	player = PlayerController.new()
	player.name = "Player"
	player.world_radius = WORLD_RADIUS
	player.position = Vector3(0.0, 0.05, 0.0) if get_tree().root.has_meta("arena_test_mode") else Vector3(0.0, 0.05, 8.0)
	add_child(player)
