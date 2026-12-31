extends Node3D
## Pulau Lobby: the round boot island from the owner's plan.
##
## A flat-topped mesa ringed by a cliff (Tebing), the teleport tower in the
## middle (her respawn point), the housing district (Perumahan) laid along ring
## roads and alleys, and the market (Pasar) at the bottom right with the low
## poly fruit of the fruit pack on its stalls. No second island, no rail, no
## way off: the tower is a landmark and a respawn only, and the way out comes
## later, once the lobby is approved.
##
## Everything standing here is a real mesh from the owner's own packs: the
## Medieval Village kit modules (world/kitmodels), the furniture and shop props
## (world/shophouse, world/models) and the fruit pack exports
## (world/fruitmodels). transforms/ are transforms computed off those meshes by
## tools/build_lobby_island.py, so nothing here invents a substitute shape.
## The look is the main island's look on purpose: the same sky, sun, sea,
## ground and grass shaders, the same paint tables, only new geometry.

const WORLD_DIR := "res://game/world/"
const TEX_DIR := WORLD_DIR + "textures/"
const PLAN_PATH := WORLD_DIR + "lobby/lobby.json"
const GROUND_MASK := WORLD_DIR + "lobby/ground.png"
const WorldArtwork = preload("res://game/world/WorldArt.gd")
const DioramaPaint = preload("res://game/world/Diorama.gd")
const PlayerController = preload("res://game/characters/Player.gd")
const LavenderModel := "shophouse/lavender.glb"

const SEA_LEVEL := -0.5
const CELL := 1.5 # Terrain grid, same as the main island.
const SPAWN_OFFSET := Vector3(0.0, 0.05, 2.4) # Just south of the tower.
const SOLID_LAYER := 8 # Solid for the player only: trees never pull the camera.
const PROP_CELL := 36.0 # Plants are batched per block.
const ALONE := ["CommonTree_1", "CommonTree_2", "CommonTree_5", "Bush_Common", "Pine_1", "Pine_2"]
# Her round through the market: seven stalls, the wagon, then back. Every point
# is clear of the stalls and the fruit crates laid on the square.
const LAV_LOOP: Array[Vector3] = [
	Vector3(40.0, 0.0, 44.0), Vector3(52.0, 0.0, 44.0), Vector3(52.0, 0.0, 49.0),
	Vector3(46.0, 0.0, 49.0), Vector3(40.0, 0.0, 49.0),
]
const LAV_SPEED := 1.05

var player: CharacterBody3D
var home := Vector3.ZERO # The tower's south side: boot, respawn and revival.
var weather: Node
var station: Node3D = null # No station here yet; the world APIs stay honest.
var inside_house := false
var lobby_world := true
var world_id := "lobby"

var _plan: Dictionary = {}
var _at := Vector2.ZERO
var _beach_half := Vector2.ONE
var _beach_corner := 1.0
var _beach_width := 1.0
var _levels := {}
var _lake := Vector4.ZERO
var _mask: ImageTexture
var _materials: Dictionary = {}
var _modules: Dictionary = {} # Module path -> finished, dressed, LOD'd mesh.
var _props_root: Node3D
var _diamond: Node3D
var _lavender: CharacterBody3D
var _lav_anim: AnimationPlayer = null
var _lav_i := 1
var _lav_wait := 0.0
var _lav_face := 0.0
var _clock := 0.0


func _ready() -> void:
	_plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))
	_at = Vector2(float(_plan.at[0]), float(_plan.at[1]))
	_beach_half = Vector2(_plan.beach.half[0], _plan.beach.half[1])
	_beach_corner = float(_plan.beach.corner)
	_beach_width = float(_plan.beach.width)
	_levels = _plan.levels
	_lake = Vector4(_plan.lake[0], _plan.lake[1], _plan.lake[2], _plan.lake[3])
	home = place("home")
	home.y = ground_at(Vector2(home.x, home.z)) + 0.05 # The plaza floor, not the sea.
	_build_environment()
	_build_terrain()
	_build_pieces()
	_build_nature()
	_build_tower_light()
	_build_home_point()
	_build_lavender()
	_build_player()


func _process(delta: float) -> void:
	_clock += delta
	if _diamond != null:
		_diamond.position.y = 1.75 + 0.12 * sin(_clock * 1.6)
		_diamond.rotation.y += delta * 0.8


func _physics_process(delta: float) -> void:
	if is_instance_valid(player):
		inside_house = is_in_house(player.global_position)
	_step_lavender(delta)


# --------------------------------------------------------------- the ground --

## Where she starts, respawns and revives: the tower's south side.
func place(zone: String) -> Vector3:
	if zone == "sand":
		return Vector3(_at.x + _beach_half.x - 6.0, 0.0, _at.y)
	return Vector3(float(_plan[zone][0]), 0.0, float(_plan[zone][1]))


## Metres outside the shoreline; negative on land. A circle is a rounded rect
## whose corner radius equals its half width, so the main island's shore maths
## works here untouched.
func shore_distance(point: Vector2) -> float:
	return _shore(point)


func island_index_at(_point: Vector2) -> int:
	return 0 # There is only this island.


func _shore(point: Vector2) -> float:
	var q := (point - _at).abs() - _beach_half + Vector2.ONE * _beach_corner
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - _beach_corner


func lake_distance(point: Vector2) -> float:
	var radii := Vector2(_lake.z, _lake.w)
	var l := (point - Vector2(_lake.x, _lake.y)) / radii
	var k := l.length()
	return (k - 1.0) * k / (l / radii).length() if k > 0.001 else -minf(radii.x, radii.y)


func ground_at(point: Vector2) -> float:
	return bare_ground_at(point)


## The mesa: a flat village floor, a meadow ramp up to the cliff lip, the cliff
## itself, then a thin beach into the sea.
func bare_ground_at(point: Vector2) -> float:
	var r := (point - _at).length()
	var plateau := float(_levels.plateau)
	var rim := float(_levels.rim)
	var ramp: Array = _levels.ramp
	var ring: Array = _levels.rim_ring
	var face: Array = _levels.face
	if r < float(ramp[0]):
		return plateau
	if r < float(ramp[1]):
		return lerpf(plateau, rim, smoothstep(float(ramp[0]), float(ramp[1]), r))
	if r < float(ring[1]):
		return lerpf(rim, rim, smoothstep(float(ring[0]), float(ring[1]), r))
	if r < float(face[1]):
		return lerpf(rim, 0.0, smoothstep(float(face[0]), float(face[1]), r))
	if r < 119.0:
		return lerpf(0.0, -0.9, smoothstep(float(face[1]), 119.0, r))
	return lerpf(-0.9, -2.2, smoothstep(119.0, 142.0, r))


## The cliff is the border of this world: she reaches its lip and goes no
## further, so there is no way to swim to anywhere else.
func keep_inside(point: Vector2) -> Vector2:
	var rel := point - _at
	var limit := float(_levels.walk)
	if rel.length() > limit:
		point = _at + rel.normalized() * limit
	return point


## A saved place from another island is not dropped into this one.
func accepts_spawn(point: Vector3) -> bool:
	return (Vector2(point.x, point.z) - _at).length() < float(_levels.walk) - 4.0


func is_in_house(_pos: Vector3) -> bool:
	return false # No doorway opens yet: the houses here are the district's face.


func is_in_shop(_pos: Vector3) -> bool:
	return false


# ------------------------------------------------------------ environment ----

func _build_environment() -> void:
	weather = load(WORLD_DIR + "Weather.gd").new()
	add_child(weather)
	var env := Environment.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(WORLD_DIR + "day_sky.gdshader")
	sky_material.set_shader_parameter("noise_tex", WorldArtwork.tex(TEX_DIR + "noise.png"))
	sky_material.set_shader_parameter("horizon", DioramaPaint.HORIZON)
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
	env.adjustment_saturation = 0.98
	env.glow_enabled = true
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.6
	env.fog_enabled = true
	env.fog_light_color = DioramaPaint.HORIZON
	env.fog_light_energy = 1.0
	env.fog_density = 0.0052
	env.fog_sky_affect = 0.0
	var world_env := WorldEnvironment.new()
	world_env.name = "DayEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sunlight"
	sun.rotation_degrees = DioramaPaint.SUN_ANGLE
	sun.light_color = Color(1.0, 0.84, 0.64)
	sun.light_energy = 1.32
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 35.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.4
	add_child(sun)
	weather.call("setup", env, sun, sky_material)


func _to_sun() -> Vector3:
	return Basis.from_euler(DioramaPaint.SUN_ANGLE * PI / 180.0).z


func _build_terrain() -> void:
	var reach := _beach_half.x + 30.0
	var island := land_mesh(_at, Vector2(reach, reach), CELL)
	var ground := MeshInstance3D.new()
	ground.name = "LobbyGround"
	ground.mesh = island
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ground_mat := ShaderMaterial.new()
	ground_mat.shader = load(WORLD_DIR + "island_ground.gdshader")
	weather.call("track", ground_mat)
	_share_ground(ground_mat)
	ground_mat.set_shader_parameter("arena", Vector3(900.0, 900.0, 1.0))
	ground_mat.set_shader_parameter("home", Vector2(_plan.home[0], _plan.home[1]) - _at)
	ground_mat.render_priority = 2
	ground.material_override = ground_mat
	add_child(ground)
	var body := StaticBody3D.new()
	body.name = "GroundCollision"
	var collision := CollisionShape3D.new()
	collision.shape = island.create_trimesh_shape()
	body.add_child(collision)
	add_child(body)

	var sea := MeshInstance3D.new()
	sea.name = "Ocean"
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(2400, 2400)
	sea.mesh = water_mesh
	sea.position.y = SEA_LEVEL
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water_mat := ShaderMaterial.new()
	water_mat.shader = load(WORLD_DIR + "island_water.gdshader")
	weather.call("track", water_mat)
	_share_ground(water_mat)
	water_mat.set_shader_parameter("horizon", DioramaPaint.HORIZON)
	water_mat.set_shader_parameter("to_sun", _to_sun())
	water_mat.set_shader_parameter("beach_half", _beach_half)
	water_mat.set_shader_parameter("beach_corner", _beach_corner)
	water_mat.set_shader_parameter("lake", _lake)
	water_mat.render_priority = 3
	sea.material_override = water_mat
	add_child(sea)
	_build_grass(ground_mat)


func _share_ground(material: ShaderMaterial) -> void:
	if _mask == null:
		var picture := WorldArtwork.tex(GROUND_MASK).get_image()
		picture.generate_mipmaps()
		_mask = ImageTexture.create_from_image(picture)
	material.set_shader_parameter("ground_mask", _mask)
	var house: Array = _plan.house
	material.set_shader_parameter("house", Vector3(house[0], house[1], float(house[2])))
	material.set_shader_parameter("noise_tex", WorldArtwork.tex(TEX_DIR + "noise.png"))
	material.set_shader_parameter("world_size", Vector2(_plan.world[0], _plan.world[1]))
	material.set_shader_parameter("island_at", _at)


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
			var slope := Vector2(
				bare_ground_at(at + Vector2(0.5, 0)) - bare_ground_at(at - Vector2(0.5, 0)),
				bare_ground_at(at + Vector2(0, 0.5)) - bare_ground_at(at - Vector2(0, 0.5)))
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
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_grass(ground_mat: ShaderMaterial) -> void:
	var blades := ShaderMaterial.new()
	blades.shader = load(WORLD_DIR + "toon_grass.gdshader")
	weather.call("track_blades", blades)
	_share_ground(blades)
	blades.set_shader_parameter("arena", Vector3(900.0, 900.0, 1.0))
	blades.set_shader_parameter("home", Vector2(_plan.home[0], _plan.home[1]) - _at)
	var grass := Node3D.new()
	grass.name = "Grass"
	grass.position = Vector3(_at.x, 0.0, _at.y)
	grass.set_script(load(WORLD_DIR + "Grass.gd"))
	add_child(grass)
	# Nothing clears the blades here: the streets and the market are painted out
	# of the mask instead, and no interior opens yet.
	grass.call("build", blades, WorldArtwork.tex(GROUND_MASK).get_image(),
		Vector2(_plan.world[0], _plan.world[1]), Vector2(_beach_half.x, _beach_half.y),
		Vector2(99999.0, 99999.0), 0.0, Callable(), Callable(self, "ground_at"))


# ------------------------------------------------------------------ pieces ----
# One MultiMesh per kit module: the whole village draws in as many calls as
# there are distinct pieces, and none of them casts a shadow into the sun map
# (the baked shade blobs in the mask do that work, like the main island's trees).

func _build_pieces() -> void:
	var groups := {}
	for piece: Dictionary in _plan.pieces:
		var module: String = piece.m
		if not groups.has(module):
			groups[module] = [] as Array[Transform3D]
		(groups[module] as Array).append(Transform3D(
			Basis(Vector3.UP, float(piece.r)).scaled(Vector3.ONE * float(piece.s)),
			Vector3(piece.p[0], piece.p[1], piece.p[2])))
	var root := Node3D.new()
	root.name = "Village"
	add_child(root)
	for module in groups:
		var mesh := _module_mesh(module)
		if mesh == null:
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		var places: Array = groups[module]
		many.instance_count = places.size()
		for i in places.size():
			many.set_instance_transform(i, places[i])
		var batch := MultiMeshInstance3D.new()
		batch.name = module.rsplit("/", false, 1)[-1].replace(".glb", "")
		batch.multimesh = many
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.visibility_range_end = 190.0
		root.add_child(batch, true)
	_build_plot_walls()


## The GLB as one merged mesh in its own frame, dressed like the main island.
func _module_mesh(path: String) -> ArrayMesh:
	if _modules.has(path):
		return _modules[path]
	var node: Node3D = _load_model(path)
	if node == null:
		push_error("Modul lobby tidak ada: " + path)
		_modules[path] = null
		return null
	# The kit stores its parts as child nodes with their own offsets, and a
	# transform only becomes global once the node stands in the tree: without
	# this every part of a module collapses onto the origin.
	add_child(node, true)
	var root_inverse := node.global_transform.affine_inverse()
	var merged := ArrayMesh.new()
	for part in node.find_children("*", "MeshInstance3D", true, false):
		var mi := part as MeshInstance3D
		if mi.mesh == null:
			continue
		var local := root_inverse * mi.global_transform
		for surface in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var baked_verts := PackedVector3Array()
			for v in verts:
				baked_verts.append(local * v)
			var out: Array = []
			out.resize(Mesh.ARRAY_MAX)
			out[Mesh.ARRAY_VERTEX] = baked_verts
			if arrays[Mesh.ARRAY_NORMAL] != null:
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var baked_normals := PackedVector3Array()
				for n in normals:
					baked_normals.append((local.basis * n).normalized())
				out[Mesh.ARRAY_NORMAL] = baked_normals
			if arrays[Mesh.ARRAY_TANGENT] != null:
				var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
				var baked_tans := PackedFloat32Array()
				for i in tangents.size() / 4:
					var t := (local.basis * Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])).normalized()
					baked_tans.append(t.x)
					baked_tans.append(t.y)
					baked_tans.append(t.z)
					baked_tans.append(tangents[i * 4 + 3])
				out[Mesh.ARRAY_TANGENT] = baked_tans
			for k in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
				out[k] = arrays[k]
			merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
			merged.surface_set_material(merged.get_surface_count() - 1, mi.mesh.surface_get_material(surface))
			merged.surface_set_name(merged.get_surface_count() - 1, mi.mesh.surface_get_name(surface))
	node.free()
	if merged.get_surface_count() == 0:
		_modules[path] = null
		return null
	_dress(merged)
	_modules[path] = WorldArtwork.with_lods(merged)
	return _modules[path]


func _load_model(file: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_buffer(FileAccess.get_file_as_bytes(WORLD_DIR + file), "", state)
	if error != OK:
		push_error("Model 3D gagal dimuat: %s (%d)" % [file, error])
		return null
	return document.generate_scene(state) as Node3D


# One finished material per name, shared by every model that uses it, so the
# lobby is painted with exactly the main island's palette.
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
			if DioramaPaint.FOLIAGE.has(key):
				var leaves := ShaderMaterial.new()
				leaves.shader = load(WORLD_DIR + "foliage.gdshader")
				weather.call("track", leaves)
				leaves.set_shader_parameter("leaf_tex", texture)
				_share_ground(leaves)
				for setting in DioramaPaint.FOLIAGE[key]:
					leaves.set_shader_parameter(setting, DioramaPaint.FOLIAGE[key][setting])
				_materials[key] = leaves
			elif DioramaPaint.PAINTED.has(key):
				var surface_paint := ShaderMaterial.new()
				surface_paint.shader = load(WORLD_DIR + "painted.gdshader")
				surface_paint.set_shader_parameter("picture", texture)
				surface_paint.set_shader_parameter("noise_tex", WorldArtwork.tex(TEX_DIR + "noise.png"))
				for setting in DioramaPaint.PAINTED[key]:
					surface_paint.set_shader_parameter(setting, DioramaPaint.PAINTED[key][setting])
				_materials[key] = surface_paint
			elif texture != null:
				var plain := StandardMaterial3D.new()
				plain.albedo_texture = texture
				plain.roughness = 1.0
				plain.metallic = 0.0
				plain.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				_materials[key] = plain
			else:
				original.roughness = 1.0
				original.metallic = 0.0
				original.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				_materials[key] = original
		mesh.surface_set_material(surface, _materials[key])


## The walls she cannot walk through: one box per house plot and the tower, and
## a cylinder for every trunk and boulder.
func _build_plot_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "VillageCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	for plot: Array in _plan.plots:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(float(plot[2]) * 2.0, float(plot[4]), float(plot[3]) * 2.0)
		shape.shape = box
		shape.position = Vector3(plot[0], float(_levels.plateau) + float(plot[4]) * 0.5, plot[1])
		shape.rotation.y = float(plot[5])
		body.add_child(shape)
	add_child(body)
	var solids := StaticBody3D.new()
	solids.name = "Solids"
	solids.collision_layer = SOLID_LAYER
	solids.collision_mask = 0
	for solid: Array in _plan.solids:
		var shape := CollisionShape3D.new()
		var post := CylinderShape3D.new()
		post.radius = float(solid[2])
		post.height = float(solid[3])
		shape.shape = post
		shape.position = Vector3(solid[0], ground_at(Vector2(solid[0], solid[1])) + post.height * 0.5 - 0.2, solid[1])
		solids.add_child(shape)
	add_child(solids)


# ------------------------------------------------------------------ nature ----

func _build_nature() -> void:
	_props_root = _load_model("models/nature.glb")
	if _props_root == null:
		push_error("Paket alam tidak dimuat; pulau lobby akan gundul")
		return
	# The nature pack bundles trees, bushes, flowers and rocks, but not the two
	# pines that ring the meadow: those are the island's own separate exports,
	# grafted in exactly as the far island does.
	for pine: String in ["Pine_1", "Pine_2"]:
		if _props_root.find_child(pine, true, false) != null:
			continue
		var model: Node3D = _load_model("models/%s.glb" % pine)
		if model == null:
			continue
		var tree := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		if tree == null:
			model.free()
			continue
		tree.owner = null
		tree.get_parent().remove_child(tree)
		tree.name = pine
		_props_root.add_child(tree)
		model.free()
	var root := Node3D.new()
	root.name = "Nature"
	add_child(root)
	var plateau := float(_levels.plateau)
	for model in _plan.props:
		var blocks := {}
		for prop: Array in _plan.props[model]:
			var at := Vector2(float(prop[0]), float(prop[1]))
			var block := Vector2i((at / PROP_CELL).floor())
			if not blocks.has(block):
				blocks[block] = [] as Array[Transform3D]
			(blocks[block] as Array).append(Transform3D(
				Basis(Vector3.UP, float(prop[2])).scaled(Vector3.ONE * float(prop[3])),
				Vector3(at.x, plateau - 0.04, at.y)))
		for block in blocks:
			_plant(root, model, blocks[block])
	_props_root.free()
	_props_root = null


func _plant(parent: Node3D, model: String, places: Array[Transform3D]) -> void:
	var source := _props_root.find_child(model, true, false) as MeshInstance3D
	if source == null:
		push_error("Model alam tidak ada: " + model)
		return
	var key := "nature:" + model
	if not _modules.has(key):
		_dress(source.mesh)
		var leaves := []
		for leaf_key: String in DioramaPaint.FOLIAGE:
			leaves.append(_materials.get(leaf_key))
		_modules[key] = WorldArtwork.with_lods(source.mesh, leaves)
	var mesh: ArrayMesh = _modules[key]
	if mesh == null:
		return
	if model in ALONE:
		for at in places:
			var plant := MeshInstance3D.new()
			plant.mesh = mesh
			plant.transform = at
			plant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(plant)
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var batch := MultiMeshInstance3D.new()
	batch.name = model
	batch.multimesh = many
	batch.visibility_range_end = 150.0
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(batch, true)


# ------------------------------------------------------- tower, lavender, her --

## The tower reads as a teleport tower without being one yet: the gem her boot
## and her revival both use, and the lit ring the ground shader paints.
func _build_home_point() -> void:
	var root := Node3D.new()
	root.name = "HomePoint"
	root.position = place("home")
	add_child(root)
	_diamond = Node3D.new()
	_diamond.name = "Diamond"
	_diamond.position = Vector3(0.0, 1.75, 0.0)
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


## Two warm lamps inside the tower's arch, so the respawn point is findable at
## night, and none of them casts a shadow.
func _build_tower_light() -> void:
	for spec in [[Vector3(0.0, 2.5, 2.0), 9.0, 0.75], [Vector3(0.0, 6.4, 0.0), 7.0, 0.5]]:
		var omni := OmniLight3D.new()
		omni.position = spec[0]
		omni.omni_range = spec[1]
		omni.light_energy = spec[2]
		omni.light_color = Color(1.0, 0.83, 0.62)
		omni.shadow_enabled = false
		omni.add_to_group("warm_lamps")
		omni.set_meta("base_energy", float(spec[2]))
		add_child(omni)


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


## Lavender keeps the market. She is the only NPC here: she walks the square,
## turns to Zhao when Zhao comes close, and sells nothing yet.
func _build_lavender() -> void:
	_lavender = CharacterBody3D.new()
	_lavender.name = "Lavender"
	_lavender.position = LAV_LOOP[0]
	_lavender.position.y = float(_levels.plateau)
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.0
	shape.shape = cap
	shape.position = Vector3(0, 0.52, 0)
	_lavender.add_child(shape)
	var model: Node3D = _load_model(LavenderModel)
	var holder := Node3D.new()
	holder.name = "LavenderModel"
	if model != null:
		holder.add_child(model)
		_lav_anim = holder.find_child("*AnimationPlayer*", true, false) as AnimationPlayer
		# Her skin is painted with the island's own palette, not the glTF defaults.
		_dress_subtree(model)
	else:
		push_error("Model Lavender tidak dimuat; pasar tanpa penjual")
	_lavender.add_child(holder)
	add_child(_lavender)
	_lav_face = atan2(LAV_LOOP[1].x - LAV_LOOP[0].x, LAV_LOOP[1].z - LAV_LOOP[0].z)
	_lavender.rotation.y = _lav_face
	_play_lav("Walk")


func _dress_subtree(node: Node) -> void:
	for part in node.find_children("*", "MeshInstance3D", true, false):
		if (part as MeshInstance3D).mesh != null:
			_dress((part as MeshInstance3D).mesh)


func _play_lav(clip: String) -> void:
	if _lav_anim != null and _lav_anim.has_animation(clip):
		if _lav_anim.current_animation != clip:
			_lav_anim.play(clip)


func _step_lavender(delta: float) -> void:
	if _lavender == null or not is_instance_valid(_lavender):
		return
	var target: Vector3 = LAV_LOOP[_lav_i]
	var to_target := target - _lavender.position
	to_target.y = 0.0
	var near_player := false
	if is_instance_valid(player):
		near_player = player.global_position.distance_to(_lavender.global_position) <= 2.6
		if near_player:
			var face_to := player.global_position - _lavender.global_position
			face_to.y = 0.0
			_lav_face = lerp_angle(_lav_face, atan2(face_to.x, face_to.z), 1.0 - exp(-8.0 * delta))
	if near_player:
		_play_lav("Idle")
		_lavender.velocity = Vector3.ZERO
		_lavender.rotation.y = _lav_face
		return
	if _lav_wait > 0.0:
		_lav_wait -= delta
		_play_lav("Idle")
		_lavender.velocity = Vector3.ZERO
		return
	if to_target.length() < 0.35:
		_lav_wait = randf_range(0.9, 2.6)
		_lav_i = (_lav_i + 1) % LAV_LOOP.size()
		return
	_play_lav("Walk")
	var dir := to_target.normalized()
	_lavender.velocity = Vector3(dir.x * LAV_SPEED, 0.0, dir.z * LAV_SPEED)
	_lavender.move_and_slide()
	_lavender.position.y = float(_levels.plateau)
	_lav_face = lerp_angle(_lav_face, atan2(dir.x, dir.z), 1.0 - exp(-8.0 * delta))
	_lavender.rotation.y = _lav_face


func _build_player() -> void:
	player = PlayerController.new()
	player.name = "Player"
	player.position = home
	add_child(player)
	player.home = home
	weather.set("player", player)
	weather.set("ground_at", Callable(self, "ground_at"))
	player.collision_mask |= SOLID_LAYER
	var air: Node = load("res://game/audio/Ambience.gd").new()
	air.set("player", player)
	air.set("world", self)
	add_child(air)
	var music: Node = load("res://game/audio/Music.gd").new()
	music.set("player", player)
	music.set("world", self)
	music.set("weather", weather)
	add_child(music)
