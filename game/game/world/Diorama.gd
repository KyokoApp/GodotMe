class_name Diorama
extends Node3D
## A spacious, mostly flat moonlit island, ready for future building systems.

const WORLD_DIR := "res://game/world/"
const TEX_DIR := WORLD_DIR + "textures/"
const WorldArtwork = preload("res://game/world/WorldArt.gd")
const PlayerController = preload("res://game/characters/Player.gd")
const AREA_NAME := "Pulau Senja"
const AREA_SUBTITLE := "Pulau luas di bawah cahaya bulan"
# Maximum radius includes the most prominent headland. Playable interior is
# ~250-300 metres across; centre remains level for encounters and buildings.
const ISLAND_RADIUS := 135.0
const WORLD_RADIUS := 160.0
const SHORE_SEGMENTS := 192
const RADIAL_SEGMENTS := 32
const SEA_LEVEL := -1.30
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
	_build_player()
	var artifact := Node3D.new()
	artifact.name = "HologramArtifact"
	artifact.set_script(load("res://game/world/HologramArtifact.gd"))
	add_child(artifact)
	artifact.call("configure", player)
	# Stands apart from the encounter, in view of the spawn point but out of sight range.
	var guard := CharacterBody3D.new()
	guard.name = "ComplexCorrupted"
	guard.set_script(load("res://game/enemies/ComplexCorrupted.gd"))
	add_child(guard)
	guard.global_position = Vector3(13.0, 0.0, -5.0)
	guard.call("configure", player)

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
	env.ambient_light_color = Color(0.55, 0.65, 0.79)
	env.ambient_light_energy = 0.43
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.tonemap_white = 6.0
	# Subtle low-end compatible screen-space bloom for bright VFX.
	env.glow_enabled = true
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.85
	env.glow_intensity = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.19, 0.25, 0.34)
	env.fog_light_energy = 0.85
	env.fog_density = 0.0075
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
	moon.directional_shadow_max_distance = 35.0 # Only the fighters cast shadows; keep them crisp.
	moon.shadow_bias = 0.04
	moon.shadow_normal_bias = 1.2
	moon.shadow_blur = 0.5 # Firm shadow edge under the characters.
	add_child(moon)

# Single shared outline for geometry, movement boundary and minimap.
static func coast_radius(angle: float) -> float:
	return ISLAND_RADIUS * (1.0 + 0.085 * sin(angle * 3.0 + 0.6) + 0.045 * sin(angle * 5.0 - 1.2) + 0.025 * sin(angle * 8.0 + 1.4))

static func playable_radius(angle: float) -> float:
	return coast_radius(angle) - 3.0

static func island_height(fraction: float) -> float:
	# Flat building area, then a gentle beach descending into the sea.
	return -1.35 * smoothstep(0.88, 1.0, fraction)

static func coast_outline() -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in range(SHORE_SEGMENTS):
		var angle := TAU * float(i) / float(SHORE_SEGMENTS)
		var radius := coast_radius(angle)
		result.append(Vector2(cos(angle), sin(angle)) * radius)
	return result

static func _island_vertex(ring: int, segment: int) -> Vector3:
	var angle := TAU * float(segment) / float(SHORE_SEGMENTS)
	var fraction := float(ring) / float(RADIAL_SEGMENTS)
	var radius := coast_radius(angle) * fraction
	return Vector3(cos(angle) * radius, island_height(fraction), sin(angle) * radius)

static func _add_terrain_vertex(surface: SurfaceTool, ring: int, segment: int) -> void:
	surface.set_uv(Vector2(float(ring) / float(RADIAL_SEGMENTS), float(segment) / float(SHORE_SEGMENTS)))
	surface.add_vertex(_island_vertex(ring, segment))

func _build_terrain() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in range(RADIAL_SEGMENTS):
		for segment in range(SHORE_SEGMENTS):
			# Viewed from above, this winding gives an upward-facing surface.
			_add_terrain_vertex(surface, ring, segment)
			_add_terrain_vertex(surface, ring + 1, segment)
			_add_terrain_vertex(surface, ring + 1, segment + 1)
			if ring > 0:
				_add_terrain_vertex(surface, ring, segment)
				_add_terrain_vertex(surface, ring + 1, segment + 1)
				_add_terrain_vertex(surface, ring, segment + 1)
	surface.generate_normals()
	var island_mesh := surface.commit()
	var ground := MeshInstance3D.new()
	ground.name = "IslandGround"
	ground.mesh = island_mesh
	var ground_mat := ShaderMaterial.new()
	ground_mat.shader = load(WORLD_DIR + "island_ground.gdshader")
	ground.material_override = ground_mat
	add_child(ground)
	var body := StaticBody3D.new()
	body.name = "GroundCollision"
	var collision := CollisionShape3D.new()
	collision.shape = island_mesh.create_trimesh_shape()
	body.add_child(collision)
	add_child(body)

	var sea := MeshInstance3D.new()
	sea.name = "Ocean"
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(2400, 2400)
	water_mesh.subdivide_width = 1
	water_mesh.subdivide_depth = 1
	sea.mesh = water_mesh
	sea.position.y = SEA_LEVEL
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water_mat := ShaderMaterial.new()
	water_mat.shader = load(WORLD_DIR + "island_water.gdshader")
	sea.material_override = water_mat
	add_child(sea)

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
