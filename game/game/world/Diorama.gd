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
const WORLD_RADIUS := GROUND_SIZE.y * 0.5 - 0.8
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
	_build_path()
	_build_player()
	var artifact := Node3D.new()
	artifact.name = "HologramArtifact"
	artifact.set_script(load("res://game/world/HologramArtifact.gd"))
	add_child(artifact)
	artifact.call("configure", player)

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
	env.ambient_light_color = Color(0.48, 0.58, 0.76)
	env.ambient_light_energy = 0.34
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
	var visual_size := Vector2(800.0, 800.0)
	var stone := WorldArtwork.tex(TEX_DIR + "stone_anime.png")
	var stone_mat := WorldArtwork.ground_material(stone, 160, 160, Color(0.78, 0.81, 0.85))
	stone_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var meadow := MeshInstance3D.new()
	meadow.name = "LowerMeadow"
	var plane := PlaneMesh.new()
	plane.size = visual_size
	meadow.mesh = plane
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

func _build_player() -> void:
	player = PlayerController.new()
	player.name = "Player"
	player.world_radius = WORLD_RADIUS
	player.position = Vector3(4.0, 0.05, 8.0)
	add_child(player)
