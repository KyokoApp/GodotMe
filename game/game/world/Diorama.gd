class_name Diorama
extends Node3D
## The island from the owner's map plan: forest, lake, sand, a winding path, the
## house with its teleport point, an enemy area and a fight arena, with the sea
## around it. Positions come from island.json, made by tools/build_island.py.

const WORLD_DIR := "res://game/world/"
const TEX_DIR := WORLD_DIR + "textures/"
const WorldArtwork = preload("res://game/world/WorldArt.gd")
const StationPlace = preload("res://game/world/Station.gd")
const FarIsland = preload("res://game/world/FarIsland.gd")
const Railway = preload("res://game/world/Railway.gd")
const HouseInterior = preload("res://game/world/HouseInterior.gd")
const GROUND_MASK := WORLD_DIR + "station/ground.png" # The plan's zones, with the path to the station.
const PlayerController = preload("res://game/characters/Player.gd")
const SEA_LEVEL := -0.5
const CELL := 1.5 # Terrain grid.
const SPAWN_OFFSET := Vector3(0.0, 0.05, 2.4) # Just south of the diamond.
# Layer 4 is solid for the player only: trees never pull the camera in.
const SOLID_LAYER := 8
const ARENA_GUARD := Vector3(0.0, 0.0, -8.6) # Dullahan's post, out of sight range of the artifact.
const PROP_CELL := 36.0 # Plants are batched per block, so blocks behind her cost nothing.
# Each of these stands alone, so the renderer draws the near ones first: most
# leaves behind them are then never shaded, and those off screen never sent.
const ALONE := ["CommonTree_1", "CommonTree_2", "CommonTree_5", "Bush_Common", "Pine_1", "Pine_2"]
# How plants are lit and moved, by material name in nature.glb.
const FOLIAGE := {
	"TreeLeaves": {"sway": 0.012, "up_light": 0.25, "near_fade": 3.6, "canopy": 1.0, "canopy_span": Vector2(2.2, 7.2), "canopy_low": Vector3(0.026, 0.090, 0.066), "canopy_high": Vector3(0.235, 0.330, 0.085)},
	"BushLeaves": {"sway": 0.05, "up_light": 0.3, "near_fade": 2.0, "canopy": 1.0, "canopy_span": Vector2(-0.2, 1.35), "canopy_low": Vector3(0.022, 0.085, 0.062), "canopy_high": Vector3(0.150, 0.290, 0.090)},
	"Leaves_Pine": {"sway": 0.010, "up_light": 0.25, "near_fade": 3.0, "canopy": 1.0, "canopy_span": Vector2(0.8, 7.0), "canopy_low": Vector3(0.018, 0.066, 0.058), "canopy_high": Vector3(0.150, 0.235, 0.088)},
	"PlantLeaves": {"sway": 0.10, "up_light": 0.7, "tint": Vector3(0.42, 0.62, 0.55)},
	"Flowers": {"sway": 0.10, "up_light": 0.7},
}
# Bark, rock and the house: tint and unevenness of their pictures.
const PAINTED := {
	"Bark": {"tint": Vector3(0.80, 0.72, 0.70), "saturation": 0.80, "uneven": 0.65, "foot": 0.55, "foot_height": 1.3},
	"Bark_NormalTree": {"tint": Vector3(0.80, 0.72, 0.70), "saturation": 0.80, "uneven": 0.65, "foot": 0.55, "foot_height": 1.3},
	"Rocks": {"tint": Vector3(1.0, 0.98, 1.0), "saturation": 0.80, "uneven": 0.55, "foot": 0.75, "foot_height": 0.45, "top_light": 0.45},
	"Pebbles": {"saturation": 0.75, "uneven": 0.4, "foot": 0.35, "foot_height": 0.1},
	"WoodTrim": {"tint": Vector3(0.74, 0.66, 0.64), "uneven": 0.55, "foot": 0.7},
	"Plaster": {"tint": Vector3(0.98, 0.94, 0.90), "uneven": 0.40, "foot": 0.7},
	"Brick": {"tint": Vector3(0.82, 0.82, 0.88), "uneven": 0.50, "foot": 0.8, "foot_height": 1.0},
	"RockTrim": {"tint": Vector3(0.82, 0.82, 0.88), "uneven": 0.50, "foot": 0.8, "foot_height": 1.0},
	"Station": {"tint": Vector3(1.0, 0.97, 0.94), "uneven": 0.30, "foot": 0.55, "foot_height": 0.55, "top_light": 0.08},
	"RoundTiles": {"tint": Vector3(0.86, 0.78, 0.80), "uneven": 0.60, "foot": 0.0, "top_light": 0.15},
}
# Haze where sky, sea and far land meet.
const HORIZON := Color(0.815, 0.785, 0.755)
# A late afternoon sun, low in the west: it lights her side whichever way the
# camera looks along the island, and the platform's face at a flat angle.
const SUN_ANGLE := Vector3(-31, -102, 0)
# Clumps of flowers along the path, clear of trees, enemies and fights.
const PATH_FLOWERS: Array[Vector2] = [
	Vector2(-49.97, 30.15), Vector2(-43.82, 30.09), Vector2(-37.63, 28.16), Vector2(-28.09, 29.48), Vector2(-30.44, 19.91),
	Vector2(-22.49, 14.43), Vector2(-27.55, 5.48), Vector2(-18.18, 1.73), Vector2(-16.75, -7.89), Vector2(-8.14, -2.58),
	Vector2(0.24, -7.87), Vector2(3.15, 1.2), Vector2(12.92, 1.12), Vector2(12.54, 11.16), Vector2(21.87, 10.29),
	Vector2(28.68, 15.69), Vector2(29.92, 6.05), Vector2(38.92, 3.37), Vector2(35.01, -5.54), Vector2(44.13, -8.96),
]

var player: CharacterBody3D
var home := Vector3.ZERO # Where she starts, returns and revives.
var station: Node3D
var far: FarIsland
var railway: Node3D
var _water: ShaderMaterial
var _plan: Dictionary = {}
var _beach_half := Vector2.ONE
var _beach_corner := 1.0
var _beach_width := 1.0
var _lake := Vector4.ZERO # Centre x, centre z, radius x, radius z.
var _nature: Node
var _materials: Dictionary = {}
var _detailed: Dictionary = {} # Finished meshes by model name.
var _mask: ImageTexture
var _contact: StandardMaterial3D
var _diamond: Node3D
var _clock := 0.0
var inside_house := false
var house_interior: Node3D
var _house_pos := Vector2(-57.6, 25.4)
var _house_scale := 1.35
var _outdoor_hidden_state: Array[Dictionary] = []
var _outdoor_col_state: Array[Dictionary] = []

func _ready() -> void:
	_plan = JSON.parse_string(FileAccess.get_file_as_string(WORLD_DIR + "island.json"))
	_beach_half = Vector2(_plan.beach.half[0], _plan.beach.half[1])
	_beach_corner = _plan.beach.corner
	_beach_width = _plan.beach.width
	_lake = Vector4(_plan.lake[0], _plan.lake[1], _plan.lake[2], _plan.lake[3])
	_house_pos = Vector2(float(_plan.house[0]), float(_plan.house[1]))
	_house_scale = float(_plan.house[2])
	home = place("home") + SPAWN_OFFSET
	far = FarIsland.new()
	add_child(far)
	_build_environment()
	var sand := _build_terrain()
	_build_house()
	_build_nature()
	station = StationPlace.new()
	add_child(station)
	station.build(self, sand)
	far.build(self, sand, _water)
	if _nature != null:
		_nature.free()
	_build_grass()
	railway = Railway.new()
	add_child(railway)
	railway.build(self)
	_build_home_point()
	_build_player()
	_build_fights()

func _process(delta: float) -> void:
	_clock += delta
	if not inside_house and _diamond != null:
		_diamond.position.y = 1.75 + 0.12 * sin(_clock * 1.6)
		_diamond.rotation.y += delta * 0.8
	elif inside_house and house_interior != null and is_instance_valid(player):
		var cam := get_viewport().get_camera_3d()
		if cam != null and house_interior.has_method("update_camera_cutaway"):
			house_interior.call("update_camera_cutaway", cam.global_position)

## Centre of a zone of the plan: home, house, lake, forest, sand or arena.
func place(zone: String) -> Vector3:
	return Vector3(_plan[zone][0], 0.0, _plan[zone][1])

func enemy_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for at in _plan.enemies:
		points.append(Vector3(at[0], 0.0, at[1]))
	return points

# --------------------------------------------------------------- outlines ----
# Metres outside the waterline of the nearer island; negative on land.
func shore_distance(point: Vector2) -> float:
	if FarIsland.holds(point):
		return far.shore_distance(point)
	var q := point.abs() - _beach_half + Vector2.ONE * _beach_corner
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - _beach_corner

# Metres outside the lake; negative in it.
func lake_distance(point: Vector2) -> float:
	var radii := Vector2(_lake.z, _lake.w)
	var l := (point - Vector2(_lake.x, _lake.y)) / radii
	var k := l.length()
	return (k - 1.0) * k / (l / radii).length() if k > 0.001 else -minf(radii.x, radii.y)

func ground_at(point: Vector2) -> float:
	if inside_house:
		return 0.0
	if FarIsland.holds(point):
		return far.ground_at(point)
	var bare := bare_ground_at(point)
	return StationPlace.height_at(point, bare) if StationPlace.covers(point) else bare

## The same without the station's rise of sand and its platform.
func bare_ground_at(point: Vector2) -> float:
	if inside_house:
		return 0.0
	if FarIsland.holds(point):
		return far.bare_ground_at(point)
	var sea := shore_distance(point)
	var lake := lake_distance(point)
	# Still falling where they meet the water, which keeps the waterline crisp.
	var beach := pow(maxf(0.0, 1.0 + sea / _beach_width), 1.5)
	var bank := pow(maxf(0.0, 1.0 - lake / 1.7), 1.5)
	return maxf(-2.2, SEA_LEVEL * (beach + bank))

## The nearest place she may stand: ankle-deep at most, in the sea and the lake.
func keep_inside(point: Vector2) -> Vector2:
	if inside_house:
		var lim := Vector2(HouseInterior.ROOM_HALF_X - 0.55, HouseInterior.ROOM_HALF_Z - 0.55)
		return point.clamp(-lim, lim)
	if FarIsland.holds(point):
		return far.keep_inside(point)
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
	sky_material.set_shader_parameter("horizon", HORIZON)
	sky_material.set_shader_parameter("to_sun", _to_sun())
	var sky := Sky.new()
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.74, 0.71, 0.88) # Lilac shade, never blue-black.
	env.ambient_light_energy = 0.66
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.0
	env.adjustment_saturation = 0.98 # The land itself is painted calmer; fighters and effects keep their colours.
	env.adjustment_color_correction = _warm_grade()
	# Subtle low-end compatible screen-space bloom for bright VFX.
	env.glow_enabled = true
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.6
	env.fog_enabled = true
	env.fog_light_color = HORIZON
	env.fog_light_energy = 1.0
	env.fog_density = 0.0052
	env.fog_sky_affect = 0.0
	var world_env := WorldEnvironment.new()
	world_env.name = "DayEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sunlight"
	sun.rotation_degrees = SUN_ANGLE
	sun.light_color = Color(1.0, 0.84, 0.64)
	sun.light_energy = 1.32
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	# Only the fighters and the house cast shadows; the plants' are painted.
	sun.directional_shadow_max_distance = 35.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.4
	add_child(sun)

# Warm lights, faintly violet shade that never falls to black. One lookup in the
# pass that already sets the contrast.
func _warm_grade() -> GradientTexture1D:
	var tones := Gradient.new()
	tones.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 0.85, 1.0])
	tones.colors = PackedColorArray([Color(0.030, 0.026, 0.045), Color(0.262, 0.246, 0.262), Color(0.560, 0.540, 0.522), Color(0.850, 0.825, 0.782), Color(0.985, 0.962, 0.915)])
	var grade := GradientTexture1D.new()
	grade.gradient = tones
	grade.width = 256
	return grade

func _to_sun() -> Vector3:
	return Basis.from_euler(SUN_ANGLE * PI / 180.0).z

func _build_terrain() -> ShaderMaterial:
	# Reaches past the shoreline until the bottom is hidden under the water.
	var island := land_mesh(Vector2.ZERO, _beach_half + Vector2.ONE * 5.0, CELL)
	var ground := MeshInstance3D.new()
	ground.name = "IslandGround"
	ground.mesh = island
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ground_mat := ShaderMaterial.new()
	ground_mat.shader = load(WORLD_DIR + "island_ground.gdshader")
	_share_ground(ground_mat)
	ground_mat.set_shader_parameter("arena", Vector3(_plan.arena[0], _plan.arena[1], _plan.arena[2]))
	ground_mat.set_shader_parameter("beach_half", _beach_half)
	ground_mat.set_shader_parameter("beach_corner", _beach_corner)
	ground_mat.set_shader_parameter("home", Vector2(_plan.home[0], _plan.home[1]))
	# Drawn after the grass, so what the blades hide costs nothing.
	ground_mat.render_priority = 2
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
	_share_ground(water_mat)
	water_mat.set_shader_parameter("horizon", HORIZON)
	water_mat.set_shader_parameter("to_sun", _to_sun())
	water_mat.set_shader_parameter("beach_half", _beach_half)
	water_mat.set_shader_parameter("beach_corner", _beach_corner)
	water_mat.set_shader_parameter("lake", _lake)
	water_mat.render_priority = 3
	sea.material_override = water_mat
	add_child(sea)
	_water = water_mat
	return ground_mat

## Ground over this rectangle, sampled every `cell` metres; in world metres.
func land_mesh(middle: Vector2, reach: Vector2, cell: float) -> ArrayMesh:
	var cells := Vector2i((reach * 2.0 / cell).ceil())
	var corner := middle - Vector2(cells) * cell * 0.5
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for z in cells.y + 1:
		for x in cells.x + 1:
			var at := corner + Vector2(x, z) * cell
			vertices.append(Vector3(at.x, bare_ground_at(at), at.y))
			var slope := Vector2(bare_ground_at(at + Vector2(0.5, 0)) - bare_ground_at(at - Vector2(0.5, 0)), bare_ground_at(at + Vector2(0, 0.5)) - bare_ground_at(at - Vector2(0, 0.5)))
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
	return island

func _share_ground(material: ShaderMaterial) -> void:
	if _mask == null:
		var picture := WorldArtwork.tex(GROUND_MASK).get_image()
		picture.generate_mipmaps()
		_mask = ImageTexture.create_from_image(picture)
	material.set_shader_parameter("ground_mask", _mask)
	material.set_shader_parameter("house", Vector3(_plan.house[0], _plan.house[1], 3.1 * _plan.house[2]))
	material.set_shader_parameter("noise_tex", WorldArtwork.tex(TEX_DIR + "noise.png"))
	material.set_shader_parameter("world_size", Vector2(_plan.world[0], _plan.world[1]))

# ----------------------------------------------------------------- models ----
# The packs hold raw GLBs without import files.
func _load_model(file: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_buffer(FileAccess.get_file_as_bytes(WORLD_DIR + file), "", state)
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
			elif PAINTED.has(key):
				var surface_paint := ShaderMaterial.new()
				surface_paint.shader = load(WORLD_DIR + "painted.gdshader")
				surface_paint.set_shader_parameter("picture", texture)
				surface_paint.set_shader_parameter("noise_tex", WorldArtwork.tex(TEX_DIR + "noise.png"))
				for setting in PAINTED[key]:
					surface_paint.set_shader_parameter(setting, PAINTED[key][setting])
				_materials[key] = surface_paint
			else:
				original.albedo_texture = texture
				original.roughness = 1.0
				original.metallic = 0.0
				original.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				_materials[key] = original
		mesh.surface_set_material(surface, _materials[key])

func _build_house() -> void:
	var house := _load_model("models/house.glb")
	if house == null:
		return
	house.name = "House"
	house.position = place("house")
	var scale_up: float = _plan.house[2]
	house.scale = Vector3.ONE * scale_up
	for part: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		_dress(part.mesh)
		part.mesh = WorldArtwork.with_lods(part.mesh)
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
	# Calm stone doorstep right outside the +Z front door so the entrance is clear and inviting.
	var step := MeshInstance3D.new()
	step.name = "HouseDoorstep"
	var step_box := BoxMesh.new()
	step_box.size = Vector3(1.85, 0.14, 1.25)
	step.mesh = step_box
	var step_mat := StandardMaterial3D.new()
	step_mat.albedo_color = Color(0.56, 0.52, 0.47)
	step_mat.roughness = 0.94
	step.material_override = step_mat
	var door_out := house_door_pos()
	step.position = Vector3(door_out.x, ground_at(Vector2(door_out.x, door_out.z)) + 0.05, door_out.z - 0.55)
	add_child(step)

## Walkable spot directly in front of the house's +Z wooden front door.
func house_door_pos() -> Vector3:
	var z_door := _house_pos.y + 3.0 * _house_scale + 1.35
	var y := ground_at(Vector2(_house_pos.x, z_door))
	return Vector3(_house_pos.x, y, z_door)

## Lazily builds the calm house interior during the loading screen.
func ensure_house_interior() -> void:
	if house_interior == null or not is_instance_valid(house_interior):
		house_interior = HouseInterior.new()
		house_interior.name = "HouseInterior"
		house_interior.visible = false
		add_child(house_interior)
	if not bool(house_interior.get("built")):
		house_interior.call("ensure_built")
	_set_collision_subtree(house_interior, 0)


func set_inside_house(value: bool) -> void:
	if value == inside_house:
		return
	inside_house = value
	if value:
		ensure_house_interior()
		_outdoor_hidden_state.clear()
		_outdoor_col_state.clear()
		for child in get_children():
			if child == player or child == house_interior:
				continue
			if child is Node3D:
				var n3 := child as Node3D
				_outdoor_hidden_state.append({"node": n3, "vis": n3.visible})
				if child.name == "Grass":
					child.set("suppressed", true)
				n3.visible = false
				_collect_and_disable_collision(n3, _outdoor_col_state)
		house_interior.visible = true
		_set_collision_subtree(house_interior, 1)
	else:
		if house_interior != null and is_instance_valid(house_interior):
			house_interior.visible = false
			_set_collision_subtree(house_interior, 0)
		for entry in _outdoor_hidden_state:
			var n3: Node3D = entry.node
			if is_instance_valid(n3):
				if n3.name == "Grass":
					n3.set("suppressed", false)
				n3.visible = bool(entry.vis)
		_outdoor_hidden_state.clear()
		for entry in _outdoor_col_state:
			var obj: Object = entry.node
			if is_instance_valid(obj):
				obj.set("collision_layer", int(entry.layer))
		_outdoor_col_state.clear()


func _collect_and_disable_collision(node: Node, out_list: Array[Dictionary]) -> void:
	if node is CollisionObject3D:
		var co := node as CollisionObject3D
		out_list.append({"node": co, "layer": co.collision_layer})
		co.collision_layer = 0
	for child in node.get_children():
		_collect_and_disable_collision(child, out_list)


func _set_collision_subtree(node: Node, layer: int) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = layer
	for child in node.get_children():
		_set_collision_subtree(child, layer)

func _build_nature() -> void:
	_nature = _load_model("models/nature.glb")
	if _nature == null:
		return
	var root := Node3D.new()
	root.name = "Nature"
	add_child(root)
	var random := RandomNumberGenerator.new()
	random.seed = 62
	for middle in PATH_FLOWERS:
		for i in 2:
			_plan.props["Flower_3_Group"].append([middle.x + random.randf_range(-0.7, 0.7), middle.y + random.randf_range(-0.7, 0.7), random.randf() * TAU, random.randf_range(0.34, 0.50)])
	for model: String in _plan.props:
		var blocks := {}
		for prop in _plan.props[model]:
			var at := Vector2(prop[0], prop[1])
			if StationPlace.in_the_way(at):
				continue
			var block := Vector2i((at / PROP_CELL).floor())
			if not blocks.has(block):
				blocks[block] = [] as Array[Transform3D]
			blocks[block].append(Transform3D(Basis(Vector3.UP, prop[2]).scaled(Vector3.ONE * float(prop[3])), Vector3(at.x, ground_at(at) - 0.04, at.y)))
		for block in blocks:
			_plant(root, model, blocks[block])
	var body := StaticBody3D.new()
	body.name = "Solids"
	body.collision_layer = SOLID_LAYER
	body.collision_mask = 0
	for solid in _plan.solids:
		if StationPlace.in_the_way(Vector2(solid[0], solid[1])):
			continue
		var collision := CollisionShape3D.new()
		var post := CylinderShape3D.new()
		post.radius = solid[2]
		post.height = solid[3]
		collision.shape = post
		collision.position = Vector3(solid[0], ground_at(Vector2(solid[0], solid[1])) + post.height * 0.5 - 0.2, solid[1])
		body.add_child(collision)
	add_child(body)

func _plant(parent: Node3D, model: String, places: Array[Transform3D]) -> void:
	var source := _nature.find_child(model, true, false) as MeshInstance3D
	if source == null:
		push_error("Model alam tidak ada: " + model)
		return
	if not _detailed.has(model):
		_dress(source.mesh)
		var leaves := []
		for key: String in FOLIAGE:
			leaves.append(_materials.get(key))
		_detailed[model] = WorldArtwork.with_lods(source.mesh, leaves)
	if model in ALONE:
		for at in places:
			var plant := MeshInstance3D.new()
			plant.mesh = _detailed[model]
			plant.transform = at
			plant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(plant)
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _detailed[model]
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var batch := MultiMeshInstance3D.new()
	batch.name = model
	batch.multimesh = many
	batch.visibility_range_end = 150.0 # Low things; the island itself is hardly longer.
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(batch)

func grass_material() -> ShaderMaterial:
	var blades := ShaderMaterial.new()
	blades.shader = load(WORLD_DIR + "toon_grass.gdshader")
	_share_ground(blades)
	return blades

func _build_grass() -> void:
	var blades := grass_material()
	blades.set_shader_parameter("arena", Vector3(_plan.arena[0], _plan.arena[1], _plan.arena[2]))
	blades.set_shader_parameter("home", Vector2(_plan.home[0], _plan.home[1]))
	var grass := Node3D.new()
	grass.name = "Grass"
	grass.set_script(load(WORLD_DIR + "Grass.gd"))
	add_child(grass)
	grass.call("build", blades, WorldArtwork.tex(GROUND_MASK).get_image(), Vector2(_plan.world[0], _plan.world[1]), _beach_half)

# ---------------------------------------------------- teleport and fights ----
func _build_home_point() -> void:
	var root := Node3D.new()
	root.name = "HomePoint"
	root.position = place("home")
	add_child(root)
	_diamond = Node3D.new()
	_diamond.name = "Diamond"
	root.add_child(_diamond)
	var gem := SphereMesh.new()
	gem.radius = 0.62
	gem.height = 2.0
	gem.radial_segments = 4
	gem.rings = 1
	var facets := ShaderMaterial.new()
	facets.shader = load(WORLD_DIR + "gem.gdshader")
	var stone := MeshInstance3D.new()
	stone.name = "Gem"
	stone.mesh = gem
	stone.material_override = facets
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_diamond.add_child(stone)
	# A soft halo; the lit ring below is painted by the ground's shader.
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	light.disable_fog = true
	light.albedo_texture = _round_fade()
	light.albedo_color = Color(0.20, 0.62, 1.0, 0.55)
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	var card := QuadMesh.new()
	card.size = Vector2(4.2, 4.2)
	halo.mesh = card
	halo.material_override = light
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_diamond.add_child(halo)

# A soft round spot, white in the middle and clear at its rim.
func _round_fade() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
	var spot := GradientTexture2D.new()
	spot.gradient = fade
	spot.width = 64
	spot.height = 64
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	return spot

## The shade right under a fighter, which the soft sun shadow leaves out.
func ground_contact(fighter: Node3D) -> void:
	if _contact == null:
		_contact = StandardMaterial3D.new()
		_contact.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_contact.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_contact.albedo_texture = _round_fade()
		_contact.albedo_color = Color(0.03, 0.05, 0.12, 0.62)
		_contact.render_priority = -1
	var spot := MeshInstance3D.new()
	spot.name = "ContactShade"
	var card := PlaneMesh.new()
	card.size = Vector2.ONE * float({"ComplexCorrupted": 4.6, "Dullahan": 2.3, "WaterMonster1": 2.0, "WaterMonster2": 2.0}.get(String(fighter.name), 1.5))
	spot.mesh = card
	spot.material_override = _contact
	spot.position.y = 0.03
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fighter.add_child(spot)

func _build_player() -> void:
	player = PlayerController.new()
	player.name = "Player"
	player.position = home
	add_child(player)
	ground_contact(player)
	player.home = home
	player.collision_mask |= SOLID_LAYER
	var air: Node = load("res://game/audio/Ambience.gd").new()
	air.set("player", player)
	air.set("world", self)
	add_child(air)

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
		guard.name = "ComplexCorrupted" if i == 0 else "WaterMonster%d" % i
		guard.set_script(load("res://game/enemies/ComplexCorrupted.gd" if i == 0 else "res://game/enemies/WaterMonster.gd"))
		if i > 0:
			guard.set("resident", true)
		add_child(guard)
		ground_contact(guard)
		guard.global_position = points[i]
		guard.call("configure", player)
	# The arena's own guard, whether or not the artifact's fight runs.
	var knight := CharacterBody3D.new()
	knight.name = "Dullahan"
	knight.set_script(load("res://game/enemies/Dullahan.gd"))
	add_child(knight)
	ground_contact(knight)
	knight.global_position = place("arena") + ARENA_GUARD
	knight.call("configure", player)
