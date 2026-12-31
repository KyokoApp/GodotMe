class_name Diorama
extends Node3D
## The island from the owner's map plan: forest, meadow, sand, a winding path, the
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
const CANAL_BED := -1.3 # Ground height inside a cut: open water, not a puddle.
const CELL := 1.5 # Terrain grid.
const SPAWN_OFFSET := Vector3(0.0, 0.05, 2.4) # Just south of the diamond.
# Layer 4 is solid for the player only: trees never pull the camera in.
const SOLID_LAYER := 8
const ARENA_GUARD := Vector3(0.0, 0.0, -8.6) # Dullahan's post, out of sight range of the artifact.
const PROP_CELL := 36.0 # Plants are batched per block, so blocks behind her cost nothing.
const SHORE_REACH := 24.0 # Metres of sea floor meshed past the waterline. The
# beach's slope wants a metre or so of grid, and the drop bottoms out on the
# seabed's clamp about eight metres out: past that the floor is dead flat, so the
# mesh runs a good way beyond it and the sea plane hides where it stops.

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
var shop_house: Node3D # Kafe Lavender; loaded by path (packs have no class cache).
var shop_ship: Node3D # The ferry boat and pier by the shop beach.
var far: FarIsland
var railway: Node3D
var _water: ShaderMaterial
var weather: Node # The clock, the light and the weather.
var _plan: Dictionary = {}
var _beach_half := Vector2.ONE
var _beach_corner := 1.0
var _beach_width := 1.0
var _lake := Vector4.ZERO # Centre x, centre z, radius x, radius z; zero when filled in.
var _nature: Node
var _materials: Dictionary = {}
var _detailed: Dictionary = {} # Finished meshes by model name.
var _mask: ImageTexture
var _diamond: Node3D
var _clock := 0.0
var inside_house := false
var house_interior: Node3D
var _island_at := Vector2.ZERO
var _cuts: Array = [] # The canal that splits the island and the forest inlet.
var _bridges: Array = [] # The owner's two bridge meshes, laid over those cuts.
var _house_pos := Vector2(20.0, 15.0)
var _house_scale := 1.35
var _door_pivot: Node3D
var _door_angle := 0.0

func _ready() -> void:
	_plan = JSON.parse_string(FileAccess.get_file_as_string(WORLD_DIR + "island.json"))
	_beach_half = Vector2(_plan.beach.half[0], _plan.beach.half[1])
	_island_at = Vector2(float(_plan.at[0]), float(_plan.at[1])) if _plan.has("at") else Vector2.ZERO
	_beach_corner = _plan.beach.corner
	_beach_width = _plan.beach.width
	# The lake was filled in to meadow: without the key it stays empty, and the
	# ground closes over it.
	if _plan.has("lake"):
		_lake = Vector4(_plan.lake[0], _plan.lake[1], _plan.lake[2], _plan.lake[3])
	_cuts = _plan.cuts if _plan.has("cuts") else []
	_bridges = _plan.bridges if _plan.has("bridges") else []
	_house_pos = Vector2(float(_plan.house[0]), float(_plan.house[1]))
	_house_scale = float(_plan.house[2])
	home = place("home") + SPAWN_OFFSET
	far = FarIsland.new()
	add_child(far)
	_build_environment()
	var sand := _build_terrain()
	_build_bridges()
	_build_house()
	shop_house = load(WORLD_DIR + "ShopHouse.gd").new() as Node3D
	add_child(shop_house)
	shop_house.call("build", self)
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
	shop_ship = load(WORLD_DIR + "ShopShip.gd").new() as Node3D
	add_child(shop_ship)
	shop_ship.call("build", self)
	_build_home_point()
	_build_player()
	_build_fights()

func _process(delta: float) -> void:
	_clock += delta
	if not inside_house and _diamond != null:
		_diamond.position.y = 1.75 + 0.12 * sin(_clock * 1.6)
		_diamond.rotation.y += delta * 0.8

func _physics_process(delta: float) -> void:
	# She is indoors exactly when she stands inside the GLB walls; the front
	# door swings open as she nears it and eases shut behind her.
	if is_instance_valid(player):
		inside_house = is_in_house(player.global_position)
	# Grass blades never root under the house (the grass shader keeps them
	# out blade by blade), so there is nothing to hide indoors, nothing to
	# toggle outside, and the meadow around the walls stays as it was.
	if _door_pivot != null and is_instance_valid(_door_pivot):
		var near := false
		if is_instance_valid(player):
			var door_center := _doorway_center()
			var to_player := Vector2(player.global_position.x, player.global_position.z) - Vector2(door_center.x, door_center.z)
			near = to_player.length() < 3.4
		_door_angle = move_toward(_door_angle, 1.85 if near else 0.0, delta * 3.0)
		_door_pivot.rotation.y = _door_angle - PI * 0.5

## Centre of a zone of the plan: home, house, lake, forest, sand or arena.
func place(zone: String) -> Vector3:
	return Vector3(_plan[zone][0], 0.0, _plan[zone][1])

func enemy_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for at in _plan.enemies:
		points.append(Vector3(at[0], 0.0, at[1]))
	return points

# --------------------------------------------------------------- outlines ----
# The two islands by their waterlines: 0 first, 1 far (Pulau Jauh). The
# nearest shore decides, so the sea between them is fair.
func island_index_at(point: Vector2) -> int:
	var best := 0
	var bd := _main_shore(point)
	var fd := far.shore_distance(point)
	if fd < bd:
		bd = fd
		best = 1
	return best

func _main_shore(point: Vector2) -> float:
	var q := (point - _island_at).abs() - _beach_half + Vector2.ONE * _beach_corner
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - _beach_corner

# Metres outside the waterline of the nearer island; negative on land.
func shore_distance(point: Vector2) -> float:
	match island_index_at(point):
		1:
			return far.shore_distance(point)
	return _main_shore(point)

# Metres outside the lake; negative in it. Past a filled-in lake it is always dry.
func lake_distance(point: Vector2) -> float:
	var radii := Vector2(_lake.z, _lake.w)
	if radii.x <= 0.0 or radii.y <= 0.0:
		return 10000.0
	var l := (point - Vector2(_lake.x, _lake.y)) / radii
	var k := l.length()
	return (k - 1.0) * k / (l / radii).length() if k > 0.001 else -minf(radii.x, radii.y)

## Metres inside a cut of water: positive in it, negative on land. The island is
## split in two by the canal at x -105, and the forest is split again by the
## inlet at x 108; both are in the plan (island.json: cuts) so the paper map, the
## ground and the grass all agree on where the water is.
func channel_distance(point: Vector2) -> float:
	var best := -1000.0
	for c in _cuts:
		var dx := float(c.half_w) - absf(point.x - float(c.x))
		var dz := minf(point.y - float(c.z0), float(c.z1) - point.y)
		best = maxf(best, minf(dx, dz))
	return best

## The abutment of a bridge: how high the ground is built up under its ends, so
## she walks up a ramp onto the deck instead of into a wall. Nothing is scaled or
## substituted here: the meshes are the two from the owner's package.
func _crossing_height(point: Vector2) -> float:
	var top := -1000.0
	for b in _bridges:
		var hw := 1.7 if String(b.carry) == "road" else 1.3
		var corridor := 1.0 - smoothstep(hw, hw + 0.7, absf(point.y - float(b.at[1])))
		if corridor <= 0.0:
			continue
		var ax := absf(point.x - float(b.at[0]))
		var half := float(b.span) * 0.5
		# the pad sits under each abutment and steps down into the bank outside it,
		# while the middle of the span stays open water under the arch
		var band := smoothstep(half - 1.6, half + 0.2, ax) * smoothstep(half + 8.0, half + 0.4, ax)
		if band <= 0.001:
			continue # the span between the abutments stays open water under the arch
		top = maxf(top, float(b.abut) * band * corridor)
	return top

func ground_at(point: Vector2) -> float:
	if _in_house_footprint(point):
		return 0.01
	match island_index_at(point):
		1:
			return far.ground_at(point)
	var bare := bare_ground_at(point)
	return (StationPlace.height_at(point, bare, StationPlace.SHIFT)
		if StationPlace.covers(point, StationPlace.SHIFT) else bare)

## The same without the station's rise of sand and its platform.
func bare_ground_at(point: Vector2) -> float:
	match island_index_at(point):
		1:
			return far.bare_ground_at(point)
	var sea := _main_shore(point)
	var lake := lake_distance(point)
	# Still falling where they meet the water, which keeps the waterline crisp.
	var beach := pow(maxf(0.0, 1.0 + sea / _beach_width), 1.5)
	var bank := pow(maxf(0.0, 1.0 - lake / 1.7), 1.5)
	var base := maxf(-2.2, SEA_LEVEL * (beach + bank))
	# The harbour yard at the new jetty (ShopShip: centreline x -230,
	# deck from z -73 inland to z -63) is flat at deck height (0.10, the
	# apron top), so the deck tiles lie on real ground she walks on: no
	# buried deck, no hidden step at its edge.
	# The harbour (ShopShip, turned -90 degrees and slid to the east beach) is a
	# yard of deck tiles, so the ground under it is flat at the apron's top.
	var yw := smoothstep(177.0, 178.5, point.x) * (1.0 - smoothstep(187.5, 189.0, point.x))
	yw *= smoothstep(-5.0, -3.5, point.y) * (1.0 - smoothstep(12.5, 14.0, point.y))
	if yw > 0.0:
		base = lerpf(base, 0.10, yw)
	# The two cuts are dug into the ground itself: sand banks, then open water.
	var chan := channel_distance(point)
	base = lerpf(base, CANAL_BED, smoothstep(-0.6, 2.0, chan))
	# and the bridge abutments are built back up over them.
	base = maxf(base, _crossing_height(point))
	return base

## The nearest place she may stand: ankle-deep at most, in the sea and the lake.
func keep_inside(point: Vector2) -> Vector2:
	if _in_house_footprint(point):
		var half := 2.45 * _house_scale
		var rel := point - _house_pos
		# The doorway corridor stays open (west wall now, facing the shop):
		# clamping the front wall band would seal her inside, door or no door.
		if rel.x < -1.6 * _house_scale and absf(rel.y) < 0.62 * _house_scale:
			rel.y = clampf(rel.y, -half, half)
			return _house_pos + rel
		return _house_pos + rel.clamp(Vector2(-half, -half), Vector2(half, half))
	match island_index_at(point):
		1:
			return far.keep_inside(point)
	# The fishing pier (ShopShip: centreline x -230, deck z -85..-73)
	# juts past the shore clamp; its corridor stays walkable to the
	# pier end instead of stopping her ankle-deep at the waterline.
	if point.x > 187.4 and point.x < 200.6 and point.y > 1.8 and point.y < 6.2:
		return point # the pier's own corridor, east beach now
	if channel_distance(point) > 0.3:
		for c in _cuts:
			var dx := point.x - float(c.x)
			if absf(dx) > float(c.half_w) or point.y < float(c.z0) or point.y > float(c.z1):
				continue
			var across := false
			for b in _bridges:
				if String(b.cut) == String(c.name):
					var hw := 1.9 if String(b.carry) == "road" else 1.5
					across = absf(dx) < float(b.span) * 0.5 + 1.2 and absf(point.y - float(b.at[1])) < hw
			if not across:
				point = Vector2(float(c.x) + (1.0 if dx >= 0.0 else -1.0) * float(c.half_w), point.y)
				break
	var core := _beach_half - Vector2.ONE * _beach_corner
	var rel := point - _island_at
	var nearest := rel.clamp(-core, core)
	point = _island_at + nearest + (rel - nearest).limit_length(_beach_corner + 0.7)
	if _lake.z <= 0.0 or _lake.w <= 0.0:
		return point # No lake to keep her out of.
	var middle := Vector2(_lake.x, _lake.y)
	var radii := Vector2(_lake.z, _lake.w) - Vector2.ONE * 0.6
	var l := (point - middle) / radii
	if l.length() < 1.0:
		point = middle + (l.normalized() if l.length() > 0.01 else Vector2.DOWN) * radii
	return point

# ------------------------------------------------------------ environment ----
func _build_environment() -> void:
	weather = load(WORLD_DIR + "Weather.gd").new()
	add_child(weather)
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
	weather.call("setup", env, sun, sky_material)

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
	# The grid the island has always been meshed on, now reaching to the new
	# shoreline: the beach's slope wants a metre or so of it, and the corner's
	# curve wants no less. Past a dozen metres out the bottom is clamped flat and
	# lies under the sea plane, so the mesh stops there.
	var island := land_mesh(_island_at, _beach_half + Vector2.ONE * SHORE_REACH, CELL)
	var ground := MeshInstance3D.new()
	ground.name = "IslandGround"
	ground.mesh = island
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ground_mat := ShaderMaterial.new()
	ground_mat.shader = load(WORLD_DIR + "island_ground.gdshader")
	weather.call("track", ground_mat)
	_share_ground(ground_mat)
	var arena_rel := Vector2(_plan.arena[0], _plan.arena[1]) - _island_at
	ground_mat.set_shader_parameter("arena", Vector3(arena_rel.x, arena_rel.y, _plan.arena[2]))
	ground_mat.set_shader_parameter("beach_half", _beach_half)
	ground_mat.set_shader_parameter("beach_corner", _beach_corner)
	ground_mat.set_shader_parameter("home", Vector2(_plan.home[0], _plan.home[1]) - _island_at)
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
	weather.call("track", water_mat)
	_share_ground(water_mat)
	water_mat.set_shader_parameter("horizon", HORIZON)
	water_mat.set_shader_parameter("to_sun", _to_sun())
	water_mat.set_shader_parameter("beach_half", _beach_half)
	water_mat.set_shader_parameter("beach_corner", _beach_corner)
	# No pond any more: a tiny one far off the map keeps the shader whole.
	water_mat.set_shader_parameter("lake", _lake if _lake.z > 0.0 else Vector4(-4000.0, 0.0, 8.0, 8.0))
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
	var house_rel := Vector2(_plan.house[0], _plan.house[1]) - _island_at
	material.set_shader_parameter("house", Vector3(house_rel.x, house_rel.y, 3.1 * _plan.house[2]))
	material.set_shader_parameter("noise_tex", WorldArtwork.tex(TEX_DIR + "noise.png"))
	material.set_shader_parameter("world_size", Vector2(_plan.world[0], _plan.world[1]))
	material.set_shader_parameter("island_at", _island_at)

# ----------------------------------------------------------------- models ----
# The packs hold raw GLBs without import files.
## The two bridges from the owner's package, placed as they are: the stone one
## spans the canal that splits the island, the wooden one is the footbridge over
## the forest inlet. Same mesh, same size, same material - only where they stand
## and how they turn comes from the plan.
func _build_bridges() -> void:
	var root := Node3D.new()
	root.name = "Bridges"
	add_child(root)
	for b in _bridges:
		var model := _load_model(String(b.model))
		if model == null:
			continue
		var at := Vector2(float(b.at[0]), float(b.at[1]))
		model.position = Vector3(at.x, float(b.seat), at.y)
		model.rotation.y = deg_to_rad(float(b.turn))
		model.name = "Bridge_" + String(b.cut)
		root.add_child(model)
		# the deck she walks on: the mesh's own surface, so the arch's rise and the
		# railings are exactly what the model is, with nothing added to it
		var carrier: MeshInstance3D = null
		for mesh_name in ["SM_Bridge_Stone", "SM_Bridge_Wood"]:
			var found := model.find_child(mesh_name, true, false) as MeshInstance3D
			if found != null and found.mesh != null:
				carrier = found
		if carrier == null:
			for child in model.find_children("*", "MeshInstance3D", true):
				if (child as MeshInstance3D).mesh != null:
					carrier = child as MeshInstance3D
					break
		if carrier == null:
			continue
		var body := StaticBody3D.new()
		body.name = "BridgeSolid"
		body.collision_layer = SOLID_LAYER
		var shape := CollisionShape3D.new()
		shape.shape = carrier.mesh.create_trimesh_shape()
		body.add_child(shape)
		# the deck's own walking surface, as a slab the thickness of its planking:
		# the trimesh gives the arch and the railings, this makes sure the floor
		# she steps onto is there even where a mesh surface has no triangles
		var floor_slab := CollisionShape3D.new()
		var slab := BoxShape3D.new()
		slab.size = Vector3(float(b.span), 0.12, 2.6 if String(b.carry) == "road" else 2.0)
		floor_slab.position = Vector3(0.0, float(b.deck_end) - 0.06, 0.0)
		floor_slab.shape = slab
		body.add_child(floor_slab)
		carrier.add_child(body)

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
				weather.call("track", leaves)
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

# The GLB door leaf is baked into the WoodTrim/Glass surfaces and the plaster
# wall behind it already has the doorway hole. Cut the leaf triangles out of
# the front wall (|x| < 0.62, below the lintel) so a real hinged door can
# stand in the opening. The Glass surfaces become see-through here, before
# _dress keeps them as-is.
func _cut_house_doorway(mesh: Mesh) -> Mesh:
	var source := mesh as ArrayMesh
	if source == null:
		return mesh
	var result := ArrayMesh.new()
	var cut_any := false
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		var indexed := not indices.is_empty()
		var normals := PackedVector3Array()
		if arrays[Mesh.ARRAY_NORMAL] != null:
			normals = arrays[Mesh.ARRAY_NORMAL]
		var tangents := PackedFloat32Array()
		if arrays[Mesh.ARRAY_TANGENT] != null:
			tangents = arrays[Mesh.ARRAY_TANGENT]
		var colors := PackedColorArray()
		if arrays[Mesh.ARRAY_COLOR] != null:
			colors = arrays[Mesh.ARRAY_COLOR]
		var uvs := PackedVector2Array()
		if arrays[Mesh.ARRAY_TEX_UV] != null:
			uvs = arrays[Mesh.ARRAY_TEX_UV]
		var uv2s := PackedVector2Array()
		if arrays[Mesh.ARRAY_TEX_UV2] != null:
			uv2s = arrays[Mesh.ARRAY_TEX_UV2]
		var tri_count := (indices.size() / 3) if indexed else (verts.size() / 3)
		var nv := PackedVector3Array()
		var nn := PackedVector3Array()
		var nt := PackedFloat32Array()
		var nc := PackedColorArray()
		var nu := PackedVector2Array()
		var nu2 := PackedVector2Array()
		var ni := PackedInt32Array()
		for t in tri_count:
			var i0: int = indices[t * 3] if indexed else t * 3
			var i1: int = indices[t * 3 + 1] if indexed else t * 3 + 1
			var i2: int = indices[t * 3 + 2] if indexed else t * 3 + 2
			var in_doorway := false
			for vi in [i0, i1, i2]:
				var v := verts[vi]
				if v.z > 2.55 and absf(v.x) < 0.62 and v.y < 2.18:
					in_doorway = true
					break
			if in_doorway:
				cut_any = true
				continue
			for vi in [i0, i1, i2]:
				ni.append(nv.size())
				nv.append(verts[vi])
				if not normals.is_empty():
					nn.append(normals[vi])
				if not tangents.is_empty():
					for k in 4:
						nt.append(tangents[vi * 4 + k])
				if not colors.is_empty():
					nc.append(colors[vi])
				if not uvs.is_empty():
					nu.append(uvs[vi])
				if not uv2s.is_empty():
					nu2.append(uv2s[vi])
		var out_arrays: Array = []
		out_arrays.resize(Mesh.ARRAY_MAX)
		out_arrays[Mesh.ARRAY_VERTEX] = nv
		out_arrays[Mesh.ARRAY_INDEX] = ni
		if not nn.is_empty():
			out_arrays[Mesh.ARRAY_NORMAL] = nn
		if not nt.is_empty():
			out_arrays[Mesh.ARRAY_TANGENT] = nt
		if not nc.is_empty():
			out_arrays[Mesh.ARRAY_COLOR] = nc
		if not nu.is_empty():
			out_arrays[Mesh.ARRAY_TEX_UV] = nu
		if not nu2.is_empty():
			out_arrays[Mesh.ARRAY_TEX_UV2] = nu2
		var mat := source.surface_get_material(surface)
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).resource_name == "Glass":
			var see := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
			see.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var tint := see.albedo_color
			tint.a = 0.25
			see.albedo_color = tint
			mat = see
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arrays)
		result.surface_set_material(result.get_surface_count() - 1, mat)
		result.surface_set_name(result.get_surface_count() - 1, source.surface_get_name(surface))
	return result if cut_any else mesh

# The other half of the cut: the leaf triangles themselves (WoodTrim frame
# and Glass pane) become the hinged door, vertices moved so the left jamb
# is the origin. Same opening test as _cut_house_doorway.
func _extract_house_door_leaf(mesh: Mesh) -> ArrayMesh:
	var source := mesh as ArrayMesh
	if source == null:
		return null
	var hinge := Vector3(-0.62, 0.0, 2.96)
	var result := ArrayMesh.new()
	var found := false
	for surface in source.get_surface_count():
		var mat := source.surface_get_material(surface) as BaseMaterial3D
		if mat == null or not (mat.resource_name in ["WoodTrim", "Glass"]):
			continue
		var arrays := source.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		var indexed := not indices.is_empty()
		var normals := PackedVector3Array()
		if arrays[Mesh.ARRAY_NORMAL] != null:
			normals = arrays[Mesh.ARRAY_NORMAL]
		var tangents := PackedFloat32Array()
		if arrays[Mesh.ARRAY_TANGENT] != null:
			tangents = arrays[Mesh.ARRAY_TANGENT]
		var colors := PackedColorArray()
		if arrays[Mesh.ARRAY_COLOR] != null:
			colors = arrays[Mesh.ARRAY_COLOR]
		var uvs := PackedVector2Array()
		if arrays[Mesh.ARRAY_TEX_UV] != null:
			uvs = arrays[Mesh.ARRAY_TEX_UV]
		var uv2s := PackedVector2Array()
		if arrays[Mesh.ARRAY_TEX_UV2] != null:
			uv2s = arrays[Mesh.ARRAY_TEX_UV2]
		var tri_count := (indices.size() / 3) if indexed else (verts.size() / 3)
		var nv := PackedVector3Array()
		var nn := PackedVector3Array()
		var nt := PackedFloat32Array()
		var nc := PackedColorArray()
		var nu := PackedVector2Array()
		var nu2 := PackedVector2Array()
		var ni := PackedInt32Array()
		for t in tri_count:
			var i0: int = indices[t * 3] if indexed else t * 3
			var i1: int = indices[t * 3 + 1] if indexed else t * 3 + 1
			var i2: int = indices[t * 3 + 2] if indexed else t * 3 + 2
			var cen := (verts[i0] + verts[i1] + verts[i2]) / 3.0
			if not (cen.z > 2.55 and absf(cen.x) < 0.62 and cen.y < 2.18):
				continue
			found = true
			for vi in [i0, i1, i2]:
				ni.append(nv.size())
				nv.append(verts[vi] - hinge)
				if not normals.is_empty():
					nn.append(normals[vi])
				if not tangents.is_empty():
					for k in 4:
						nt.append(tangents[vi * 4 + k])
				if not colors.is_empty():
					nc.append(colors[vi])
				if not uvs.is_empty():
					nu.append(uvs[vi])
				if not uv2s.is_empty():
					nu2.append(uv2s[vi])
		if ni.is_empty():
			continue
		var out_arrays: Array = []
		out_arrays.resize(Mesh.ARRAY_MAX)
		out_arrays[Mesh.ARRAY_VERTEX] = nv
		out_arrays[Mesh.ARRAY_INDEX] = ni
		if not nn.is_empty():
			out_arrays[Mesh.ARRAY_NORMAL] = nn
		if not nt.is_empty():
			out_arrays[Mesh.ARRAY_TANGENT] = nt
		if not nc.is_empty():
			out_arrays[Mesh.ARRAY_COLOR] = nc
		if not nu.is_empty():
			out_arrays[Mesh.ARRAY_TEX_UV] = nu
		if not nu2.is_empty():
			out_arrays[Mesh.ARRAY_TEX_UV2] = nu2
		if mat.resource_name == "Glass":
			var see := mat.duplicate() as BaseMaterial3D
			see.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var tint := see.albedo_color
			tint.a = 0.25
			see.albedo_color = tint
			mat = see
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arrays)
		result.surface_set_material(result.get_surface_count() - 1, mat)
		result.surface_set_name(result.get_surface_count() - 1, source.surface_get_name(surface))
	return result if found else null

func _add_wall_box(parent: Node3D, box_name: String, size: Vector3, pos: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.name = box_name
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = pos
	parent.add_child(shape)

# Collision follows the GLB walls, with a real gap at the front door (the
# swinging leaf carries its own collision) and a tile floor slab inside.
# On the ground's layer, so the camera also stays outside the walls.
func _house_walls(house: Node3D, s: float) -> void:
	var body := StaticBody3D.new()
	body.name = "HouseCollision"
	body.position = house.position
	body.rotation.y = house.rotation.y
	add_child(body)
	var half := 3.02 * s
	var thick := 0.38
	var height := 4.5
	var door_half := 0.62 * s
	_add_wall_box(body, "WallNorth", Vector3(2.0 * half + thick, height, thick), Vector3(0.0, height * 0.5, -half))
	_add_wall_box(body, "WallEast", Vector3(thick, height, 2.0 * half + thick), Vector3(half, height * 0.5, 0.0))
	_add_wall_box(body, "WallWest", Vector3(thick, height, 2.0 * half + thick), Vector3(-half, height * 0.5, 0.0))
	var seg_len := half + thick * 0.5 - door_half
	_add_wall_box(body, "WallSouthL", Vector3(seg_len, height, thick), Vector3(-(door_half + seg_len * 0.5), height * 0.5, half))
	_add_wall_box(body, "WallSouthR", Vector3(seg_len, height, thick), Vector3(door_half + seg_len * 0.5, height * 0.5, half))
	var lintel_base := 2.18 * s
	_add_wall_box(body, "WallLintel", Vector3(2.0 * door_half, height - lintel_base, thick), Vector3(0.0, (height + lintel_base) * 0.5, half))
	_add_wall_box(body, "HouseFloor", Vector3(2.0 * half, 0.1, 2.0 * half), Vector3(0.0, 0.03, 0.0))
	# Porch deck slab under the wooden tiles (top at deck height).
	_add_wall_box(body, "PorchDeck", Vector3(2.11, 0.34, 4.05), Vector3(-5.10, 0.15, 1.01))
	# Gentle threshold ramp from the doorstep up to the tile floor.
	var ramp := CollisionShape3D.new()
	ramp.name = "DoorRamp"
	var ramp_box := BoxShape3D.new()
	ramp_box.size = Vector3(1.7, 0.06, 1.2)
	ramp.shape = ramp_box
	ramp.position = Vector3(0.0, 0.01, 3.42 * s)
	ramp.rotation_degrees = Vector3(3.9, 0.0, 0.0)
	body.add_child(ramp)

func _build_house() -> void:
	var house := _load_model("models/house.glb")
	if house == null:
		return
	house.name = "House"
	house.position = place("house")
	var scale_up: float = _plan.house[2]
	house.scale = Vector3.ONE * scale_up
	# The door faces west, toward the lane that runs down to the respawn ground.
	house.rotation.y = -PI * 0.5
	# The house's own wood, kept only if the cut-out leaf ever fails to appear.
	var wood_mat: BaseMaterial3D = null
	var leaf_mesh: ArrayMesh = null
	for part0: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		if part0.mesh == null:
			continue
		if leaf_mesh == null:
			leaf_mesh = _extract_house_door_leaf(part0.mesh)
		for si in part0.mesh.get_surface_count():
			var mm := part0.mesh.surface_get_material(si) as BaseMaterial3D
			if mm == null:
				continue
			if mm.resource_name == "WoodTrim" and wood_mat == null:
				wood_mat = mm
	for part: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		part.mesh = _cut_house_doorway(part.mesh)
		_dress(part.mesh)
		part.mesh = WorldArtwork.with_lods(part.mesh)
	add_child(house)
	_house_walls(house, scale_up)
	# The shell has no floor: the MegaKit wooddark plank tiles (the same
	# asset as the shop's interior floor) laid inside, pulled back from
	# the doorway so nothing sticks out past the walls, plus a short
	# wooden threshold tile centred on the door (local x = -0.62).
	for ix in range(3):
		for iz in range(3):
			var tile: Node3D = _load_model("kitmodels/shop_floor_wooddark.glb")
			if tile != null:
				tile.name = "HouseWoodTile"
				tile.position = Vector3(-2.0 + ix * 2.0, 0.03, -2.04 + iz * 2.0)
				house.add_child(tile)
	# The shell's own side porch (local x < -3) renders pale: deck it with
	# the same wooddark tiles so it reads as a wooden porch, posts kept.
	for pz in range(2):
		var porch_deck_tile: Node3D = _load_model("kitmodels/shop_floor_wooddark.glb")
		if porch_deck_tile != null:
			porch_deck_tile.name = "HousePorchDeck"
			porch_deck_tile.position = Vector3(-3.78, 0.18, -0.25 + pz * 2.0)
			house.add_child(porch_deck_tile)
	var door_step: Node3D = _load_model("kitmodels/shop_floor_wooddark.glb")
	if door_step != null:
		door_step.name = "HouseDoorStep"
		door_step.scale = Vector3(0.62, 1.0, 0.42)
		door_step.position = Vector3(-0.62, 0.055, 3.02)
		house.add_child(door_step)
	# The real front door: the GLB's own leaf (cut out above, frame and pane
	# included) hinged at the left jamb, swung by _physics_process as she
	# nears. Unscaled pivot so its collision box rotates cleanly with it.
	_door_pivot = Node3D.new()
	_door_pivot.name = "FrontDoorPivot"
	_door_pivot.position = Vector3(_house_pos.x - 2.96 * scale_up, 0.08, _house_pos.y - 0.62 * scale_up)
	add_child(_door_pivot)
	var leaf := MeshInstance3D.new()
	leaf.name = "FrontDoorLeaf"
	if leaf_mesh != null:
		# The GLB's own leaf (frame, pane and knob), hinge at its left edge.
		leaf.mesh = leaf_mesh
		leaf.scale = Vector3.ONE * scale_up
	else:
		push_error("House door leaf missing from the GLB; falling back to a plain leaf")
		var leaf_box := BoxMesh.new()
		leaf_box.size = Vector3(1.24, 2.12, 0.07) * scale_up
		leaf.mesh = leaf_box
		leaf.position = Vector3(0.62, 1.06, 0.0) * scale_up
		if wood_mat != null:
			leaf.material_override = wood_mat
	_door_pivot.add_child(leaf)
	var door_body := StaticBody3D.new()
	door_body.name = "FrontDoorCollision"
	door_body.collision_layer = 1
	door_body.collision_mask = 0
	var door_shape := CollisionShape3D.new()
	var door_box := BoxShape3D.new()
	door_box.size = Vector3(1.24, 2.12, 0.14) * scale_up
	door_shape.shape = door_box
	door_shape.position = Vector3(0.62, 1.06, 0.0) * scale_up
	door_body.add_child(door_shape)
	_door_pivot.add_child(door_body)
	# Glass in the window openings (the shell's panes never arrived, so
	# every window stood open), flower boxes under the front pair,
	# lanterns by the door and a woodpile by the side porch.
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.62, 0.78, 0.86, 0.38)
	glass_mat.roughness = 0.12
	glass_mat.metallic = 0.05
	var glass_specs: Array = [
		[Vector3(0.0, 1.75, -2.98), Vector3(1.02, 1.38, 0.04)],
		[Vector3(-1.55, 1.62, 2.98), Vector3(0.98, 1.38, 0.04)],
		[Vector3(1.55, 1.62, 2.98), Vector3(0.98, 1.38, 0.04)],
		[Vector3(-2.98, 1.62, 0.2), Vector3(0.04, 1.38, 1.02)],
		[Vector3(2.98, 1.62, 0.2), Vector3(0.04, 1.38, 1.02)],
	]
	for spec in glass_specs:
		var pane := MeshInstance3D.new()
		pane.name = "WindowGlass"
		var pbm := BoxMesh.new()
		pbm.size = spec[1]
		pane.mesh = pbm
		pane.material_override = glass_mat
		pane.position = spec[0]
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		house.add_child(pane)
	var box_wood := StandardMaterial3D.new()
	box_wood.albedo_color = Color(0.38, 0.28, 0.20)
	box_wood.roughness = 0.9
	var leaf_mat2 := StandardMaterial3D.new()
	leaf_mat2.albedo_color = Color(0.36, 0.50, 0.36)
	leaf_mat2.roughness = 0.95
	var bloom_mat := StandardMaterial3D.new()
	bloom_mat.albedo_color = Color(0.92, 0.55, 0.62)
	bloom_mat.roughness = 0.7
	for fx in [-1.55, 1.55]:
		var fbox := MeshInstance3D.new()
		fbox.name = "FlowerBox"
		var fbm := BoxMesh.new()
		fbm.size = Vector3(1.05, 0.22, 0.26)
		fbox.mesh = fbm
		fbox.material_override = box_wood
		fbox.position = Vector3(fx, 0.92, 3.14)
		house.add_child(fbox)
		for k in 3:
			var bush := MeshInstance3D.new()
			bush.name = "FlowerBush"
			var sm := SphereMesh.new()
			sm.radius = 0.13
			sm.height = 0.26
			sm.radial_segments = 10
			sm.rings = 6
			bush.mesh = sm
			bush.material_override = leaf_mat2
			bush.scale = Vector3(1.2, 0.75, 0.9)
			bush.position = Vector3(fx - 0.32 + k * 0.32, 1.06, 3.14)
			house.add_child(bush)
			var bloom := MeshInstance3D.new()
			bloom.name = "FlowerBloom"
			var bm2 := SphereMesh.new()
			bm2.radius = 0.045
			bm2.height = 0.09
			bm2.radial_segments = 8
			bm2.rings = 4
			bloom.mesh = bm2
			bloom.material_override = bloom_mat
			bloom.position = Vector3(fx - 0.3 + k * 0.32, 1.16, 3.22)
			house.add_child(bloom)
	var lamp_glass := StandardMaterial3D.new()
	lamp_glass.albedo_color = Color(0.98, 0.90, 0.72)
	lamp_glass.emission_enabled = true
	lamp_glass.emission = Color(1.0, 0.86, 0.62)
	lamp_glass.emission_energy_multiplier = 1.5
	for lx in [-1.02, 1.02]:
		var lamp := MeshInstance3D.new()
		lamp.name = "PorchLantern"
		var lbm := BoxMesh.new()
		lbm.size = Vector3(0.17, 0.25, 0.17)
		lamp.mesh = lbm
		lamp.material_override = lamp_glass
		lamp.position = Vector3(lx, 2.05, 3.40)
		house.add_child(lamp)
		var cap := MeshInstance3D.new()
		cap.name = "PorchLanternCap"
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.24, 0.05, 0.24)
		cap.mesh = cbm
		cap.material_override = box_wood
		cap.position = Vector3(lx, 2.20, 3.40)
		house.add_child(cap)
		var omni := OmniLight3D.new()
		omni.name = "PorchLampLight"
		omni.position = Vector3(lx, 2.05, 3.58)
		omni.light_color = Color(1.0, 0.85, 0.64)
		omni.light_energy = 0.9
		omni.omni_range = 4.0
		omni.shadow_enabled = false
		omni.add_to_group("warm_lamps")
		omni.set_meta("base_energy", 0.9)
		house.add_child(omni)
	# A neat woodpile by the side porch (local x < -3).
	var log_mat := StandardMaterial3D.new()
	log_mat.albedo_color = Color(0.46, 0.34, 0.24)
	log_mat.roughness = 0.95
	for row in 3:
		var count := 3 if row < 2 else 2
		for k in count:
			var log := MeshInstance3D.new()
			log.name = "WoodpileLog"
			var cm := CylinderMesh.new()
			cm.top_radius = 0.09
			cm.bottom_radius = 0.09
			cm.height = 0.85
			cm.radial_segments = 8
			log.mesh = cm
			log.material_override = log_mat
			log.rotation.z = PI * 0.5
			log.rotation.y = 0.12
			log.position = Vector3(-3.48, 0.10 + row * 0.16, 2.35 + (k - (count - 1) * 0.5) * 0.19)
			house.add_child(log)
	# The bed and furniture stand inside the GLB walls from the start.
	ensure_house_interior()

## Walkable spot directly in front of the house's +Z wooden front door.
func house_door_pos() -> Vector3:
	var x_door := _house_pos.x - 3.0 * _house_scale - 1.35
	var y := ground_at(Vector2(x_door, _house_pos.y))
	return Vector3(x_door, y, _house_pos.y)

## Lazily builds the calm house interior during the loading screen.
func _doorway_center() -> Vector3:
	return Vector3(_house_pos.x - 3.0 * _house_scale, 0.0, _house_pos.y)

func _in_house_footprint(point: Vector2, margin := 0.0) -> bool:
	var d := point - _house_pos
	var half := 3.02 * _house_scale + margin
	return absf(d.x) < half and absf(d.y) < half

## Inside the GLB walls (the tile floor within): she walks in through the
## real front door, so indoors is purely a place, not a swapped scene.
func is_in_house(pos: Vector3) -> bool:
	var d := pos - Vector3(_house_pos.x, 0.0, _house_pos.y)
	var half := 2.98 * _house_scale
	return absf(d.x) < half and absf(d.z) < half

## Inside Kafe Lavender's walls (for the rain gate; the cafe stands square
## to the lanes, so its interior is an axis-aligned rect in world space).
func is_in_shop(pos: Vector3) -> bool:
	return absf(pos.x - 23.14) < 7.0 and absf(pos.z - 24.30) < 5.0

func ensure_house_interior() -> void:
	if house_interior == null or not is_instance_valid(house_interior):
		house_interior = HouseInterior.new()
		house_interior.name = "HouseInterior"
		house_interior.position = Vector3(_house_pos.x, 0.0, _house_pos.y)
		add_child(house_interior)
	if not bool(house_interior.get("built")):
		house_interior.call("ensure_built")
	house_interior.visible = true
	_set_collision_subtree(house_interior, 1)

func set_inside_house(value: bool) -> void:
	# Kept for callers: indoors is derived from her position every physics
	# tick now (she walks through the real door), so this only records it.
	inside_house = value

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
			if StationPlace.in_the_way(at, StationPlace.SHIFT):
				continue
			if _in_house_footprint(at, 0.6):
				continue
			if at.x > -109.5 and at.x < -89.3 and at.y > 10.4 and at.y < 21.6:
				continue
			# Nothing roots in the flat field behind the shop or its lane.
			if (at.x > -168.0 and at.x < -109.3 and at.y > 4.5 and at.y < 34.5) or (at.x > -130.0 and at.x < -107.0 and at.y > 27.0 and at.y < 50.0):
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
		var solid_at := Vector2(solid[0], solid[1])
		if StationPlace.in_the_way(solid_at, StationPlace.SHIFT):
			continue
		if _in_house_footprint(solid_at, 0.6):
			continue
		if solid_at.x > -109.5 and solid_at.x < -89.3 and solid_at.y > 10.4 and solid_at.y < 21.6:
			continue
		if (solid_at.x > -168.0 and solid_at.x < -109.3 and solid_at.y > 4.5 and solid_at.y < 34.5) or (solid_at.x > -130.0 and solid_at.x < -107.0 and solid_at.y > 27.0 and solid_at.y < 50.0):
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
			if model.begins_with("CommonTree") or model.begins_with("Pine"):
				plant.add_to_group("farm_tree")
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
	parent.add_child(batch, true) # Readable unique name: later blocks keep the model name instead of "@MultiMeshInstance3D@n".

func grass_material() -> ShaderMaterial:
	var blades := ShaderMaterial.new()
	blades.shader = load(WORLD_DIR + "toon_grass.gdshader")
	weather.call("track_blades", blades)
	_share_ground(blades)
	return blades

func _build_grass() -> void:
	var blades := grass_material()
	var blades_arena := Vector2(_plan.arena[0], _plan.arena[1]) - _island_at
	blades.set_shader_parameter("arena", Vector3(blades_arena.x, blades_arena.y, _plan.arena[2]))
	blades.set_shader_parameter("home", Vector2(_plan.home[0], _plan.home[1]) - _island_at)
	var grass := Node3D.new()
	grass.name = "Grass"
	grass.position = Vector3(_island_at.x, 0.0, _island_at.y)
	grass.set_script(load(WORLD_DIR + "Grass.gd"))
	add_child(grass)
	grass.call("build", blades, WorldArtwork.tex(GROUND_MASK).get_image(), Vector2(_plan.world[0], _plan.world[1]), _beach_half, _house_pos, 3.02 * _house_scale + 0.19, Callable(), Callable(self, "ground_at"), Vector2(23.14, 24.30), Vector2(10.6, 6.4), Vector2(183.0, 4.5), Vector2(9.0, 10.0))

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
		guard.global_position = points[i]
		guard.call("configure", player)
	# The arena's own guard, whether or not the artifact's fight runs.
	var knight := CharacterBody3D.new()
	knight.name = "Dullahan"
	knight.set_script(load("res://game/enemies/Dullahan.gd"))
	add_child(knight)
	knight.global_position = place("arena") + ARENA_GUARD
	knight.call("configure", player)
