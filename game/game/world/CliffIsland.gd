extends Node3D
## The cliff island (Pulau Tebing): the big island in the north-west. A high
## plateau rises steeply from the sea, the twin snow peaks stand at its north,
## a lake lies east and a dirt ring road circles the middle with three golden
## viewpoints. Its south-west cliff holds the cave mouth (goa); the railway
## runs in there, under the ridge this island raises over the tunnel, and out
## again west of its south station. Its plan is cliff.json, made by
## tools/build_cliff_island.py; ground, water, plants and light are the first
## island's. Heights along the open track are cut into the ground here, so the
## line always sits on the land it crosses.

const DIR := "res://game/world/railway/"
const StationPlace = preload("res://game/world/Station.gd")
const RailLine = preload("res://game/world/RailLine.gd")
const CELL := 1.8
const PLATEAU := 11.0 # Height of the flat top, metres over the sea.
const RISE := 11.0 # Inland metres over which the cliff climbs to it.
const RIDGE := 8.0 # Extra height of ground over the tunnel's line.
## Half the bore carved out of the heightfield along the tunnel (the rock
## tube is 2.7 m half wide): any terrain vertex inside this band is pressed
## under the track, so no vertex of the surface crosses the tube; the grassy
## cap built over the bore in _build_tunnel bridges the slot it leaves.
const BORE_HALF := 2.85
const FOOT := 0.5 # The ground climbs this much to meet the mountain,
const FOOT_WIDTH := 6.0 # over so many metres.
const STATION_Y := 9.0 # The flattened pad the south station stands on.
# The station is the first one's, turned to face south over its own cliff.
const STATION_AT := Transform3D(Basis(Vector3.UP, PI), Vector3(-16.4, STATION_Y, -783.45))
const TUNNEL_PROFILE: Array[Vector2] = [
	Vector2(-2.7, -0.3), Vector2(-2.7, 1.2), Vector2(-2.7, 2.4),
	Vector2(-2.34, 3.75), Vector2(-1.35, 4.74), Vector2(0.0, 5.1),
	Vector2(1.35, 4.74), Vector2(2.34, 3.75), Vector2(2.7, 2.4),
	Vector2(2.7, 1.2), Vector2(2.7, -0.3),
]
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
var _peak_scale := 1.15
var _rim := PackedFloat32Array()
var _lake := Vector4.ZERO # Centre x, centre z, radius x, radius z (world).
var _line: RefCounted
var _samples := [] # {p: Vector2, y: float, tunnel: bool, taper: float}
var _grid := {} # 10 m cells of the samples above, for the nearest one.

func _init() -> void:
	name = "CliffIsland"
	_plan = JSON.parse_string(FileAccess.get_file_as_string(DIR + "cliff.json"))
	at = Vector2(_plan.at[0], _plan.at[1])
	_half = Vector2(_plan.half[0], _plan.half[1])
	_corner = _plan.corner
	_width = _plan.width
	_peak = at + Vector2(_plan.peak[0], _plan.peak[1])
	_peak_scale = float(_plan.peak_scale)
	_rim = PackedFloat32Array(_plan.rim)
	_lake = Vector4(_plan.lake[0], _plan.lake[1], _plan.lake[2], _plan.lake[3])
	_line = RailLine.new()
	var s := 0.0
	while s < _line.length:
		var p: Vector2 = _line.at(s)
		if shore_distance(p) < 40.0:
			# The ridge stands at full height over both mouths, so the hill
			# meets the portal faces; it fades out over the cuttings outside.
			var taper := smoothstep(_line.tunnel_a - 20.0, _line.tunnel_a, s) * smoothstep(_line.tunnel_b + 20.0, _line.tunnel_b, s)
			var sample := {"p": p, "y": _line.height_at(s), "tunnel": _line.in_tunnel(s), "taper": taper}
			_grid.get_or_add(Vector2i((p / 10.0).floor()), []).append(_samples.size())
			_samples.append(sample)
		s += 4.0

func shore_distance(p: Vector2) -> float:
	var q := (p - at).abs() - _half + Vector2.ONE * _corner
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - _corner

# From the middle of the mountain to its foot, in this direction.
func _rim_at(way: Vector2) -> float:
	var f := fposmod(way.angle(), TAU) / TAU * _rim.size()
	var i := int(f) % _rim.size()
	return lerpf(_rim[i], _rim[(i + 1) % _rim.size()], f - floorf(f))

# Metres outside the lake; negative in it.
func lake_distance(point: Vector2) -> float:
	var radii := Vector2(_lake.z, _lake.w)
	var l := (point - Vector2(_lake.x, _lake.y)) / radii
	var k := l.length()
	return (k - 1.0) * k / (l / radii).length() if k > 0.001 else -minf(radii.x, radii.y)

## [distance, track height, in tunnel, cover taper] of the nearest sampled
## point of the line; distance is large where the line is far away.
func _track_near(p: Vector2) -> Array:
	var cell := Vector2i((p / 10.0).floor())
	var best := -1
	var bd := INF
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			for idx_v in (_grid.get(cell + Vector2i(dx, dy), []) as Array):
				var idx := int(idx_v)
				var d: float = (_samples[idx]["p"] as Vector2).distance_to(p)
				if d < bd:
					bd = d
					best = idx
	if best < 0:
		return [INF, 0.0, false, 0.0]
	var s: Dictionary = _samples[best]
	return [bd, float(s["y"]), bool(s["tunnel"]), float(s["taper"])]

func bare_ground_at(p: Vector2, press_bore := true) -> float:
	var rel := p - at
	var sd := shore_distance(p)
	var beach := pow(maxf(0.0, 1.0 + sd / _width), 1.5)
	var sea_h := maxf(-2.2, -0.5 * beach)
	var t := smoothstep(0.0, -RISE, sd)
	var h := lerpf(sea_h, PLATEAU, t)
	# Gentle rolling on the top, smoothed flat under the mountain's foot.
	var from_peak := p - _peak
	var foot_d := from_peak.length() - _rim_at(from_peak)
	var roll := 0.7 * sin(rel.x * 0.045 + 1.7) * sin(rel.y * 0.038) + 0.45 * sin(rel.x * 0.11 + 0.6) * sin(rel.y * 0.09 + 2.0)
	h += roll * t * smoothstep(-14.0, 10.0, foot_d)
	# The ridge over the tunnel, and a cutting where the open line crosses.
	var near := _track_near(p)
	var nd := float(near[0])
	if bool(near[2]):
		var taper := float(near[3])
		h += RIDGE * exp(-pow(nd / 13.0, 2.0)) * taper
		h = maxf(h, lerpf(h, float(near[1]) + 6.8, (1.0 - smoothstep(4.0, 9.0, nd)) * taper))
		# Inside the bore the surface is pressed below the track, full
		# strength right up to the mouths: the rock tube and its gravel bed
		# are the only ground the train and a walker meet in the tube, and
		# nothing of the hill crosses the line. The slot this leaves in the
		# hill is bridged by the cap built in _build_tunnel, which follows
		# this same ground without the press (press_bore = false) a hand's
		# breadth above it, so the cap is a skin over the hill's own shape
		# and every slope over the tunnel stays climbable. The press blend
		# runs wide so the pressed land never pokes through that skin.
		if press_bore:
			var bore_w := 1.0 - smoothstep(BORE_HALF, BORE_HALF + 4.15, nd)
			h = lerpf(h, float(near[1]) - 1.2, bore_w)
	elif nd < 5.2:
		h = lerpf(h, minf(h, float(near[1]) + 0.18), 1.0 - smoothstep(2.2, 5.2, nd))
	h += FOOT * smoothstep(FOOT_WIDTH, 0.0, foot_d)
	# The lake, dug into the plateau.
	var ld := lake_distance(p)
	if ld < 3.0:
		h = lerpf(-1.5, h, smoothstep(-0.5, 2.2, ld))
	# The station's pad, flattened into the slope.
	var pad := Rect2(-78.0, -766.0, 44.0, 34.0)
	var qc := Vector2(maxf(pad.position.x - p.x, p.x - pad.end.x), maxf(pad.position.y - p.y, p.y - pad.end.y)).max(Vector2.ZERO)
	h = lerpf(h, STATION_Y + 0.02, 1.0 - smoothstep(0.0, 7.0, qc.length()))
	return h

func _in_station(p: Vector2) -> Vector2:
	var q := STATION_AT.affine_inverse() * Vector3(p.x, 0.0, p.y)
	return Vector2(q.x, q.z)

func ground_at(p: Vector2) -> float:
	var q := _in_station(p)
	if StationPlace.covers(q):
		return STATION_Y + StationPlace.height_at(q, bare_ground_at(p) - STATION_Y)
	# Over the bore the walkable surface is the cap skin, not the pressed
	# slot under it: grass, plants and feet read the hill as it stands.
	var near := _track_near(p)
	if bool(near[2]) and float(near[0]) < 10.0:
		return _cap_height(p, float(near[0]), float(near[1]))
	return bare_ground_at(p)

## Height of the cap skin over the bore at `p`: the unpressed hill, lifted
## to a crown over the tube where the hill itself dips (at the mouths the
## cutting would otherwise leave the skin at head height across the bore).
func _cap_height(p: Vector2, nd: float, ty: float) -> float:
	var on_land := bare_ground_at(p, false) + 0.08
	return maxf(on_land, lerpf(ty + 6.4, on_land, smoothstep(1.5, 10.0, absf(nd))))

func keep_inside(p: Vector2) -> Vector2:
	var core := _half - Vector2.ONE * _corner
	var nearest := (p - at).clamp(-core, core) + at
	p = nearest + (p - nearest).limit_length(_corner + 0.7)
	# The mountain and the lake are there to be looked at: their rims stop her.
	var from := p - _peak
	var foot := _rim_at(from) + 0.5
	if from.length() < foot and from.length() > 0.01:
		p = _peak + from.normalized() * foot
	var middle := Vector2(_lake.x, _lake.y)
	var radii := Vector2(_lake.z, _lake.w) - Vector2.ONE * 0.6
	var l := (p - middle) / radii
	if l.length() < 1.0:
		p = middle + (l.normalized() if l.length() > 0.01 else Vector2.DOWN) * radii
	return p

func build(world: Node3D, ground: ShaderMaterial, water: ShaderMaterial) -> void:
	var picture: Image = world.WorldArtwork.tex(DIR + "cliff_ground.png").get_image()
	picture.generate_mipmaps()
	var mask := ImageTexture.create_from_image(picture)
	var paint: ShaderMaterial = ground.duplicate()
	_settle(paint, mask)
	paint.set_shader_parameter("beach_half", _half)
	paint.set_shader_parameter("beach_corner", _corner)
	water.set_shader_parameter("cliff_at", at)
	water.set_shader_parameter("cliff_half", _half)
	water.set_shader_parameter("cliff_corner", _corner)
	water.set_shader_parameter("cliff_lake", _lake)
	var land: ArrayMesh = world.land_mesh(at, _half + Vector2.ONE * 45.0, CELL)
	var surface := MeshInstance3D.new()
	surface.name = "CliffGround"
	surface.mesh = world.WorldArtwork.with_lods(land)
	surface.material_override = paint
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	var body := StaticBody3D.new()
	body.name = "CliffGroundCollision"
	var shape := CollisionShape3D.new()
	shape.shape = _land_collision(land)
	body.add_child(shape)
	add_child(body)
	station = StationPlace.new()
	station.transform = STATION_AT
	add_child(station)
	station.build(world, paint, world.station)
	station.name = "CliffStation"
	_build_mountain(world)
	_build_plants(world)
	_build_viewpoints(world)
	_build_tunnel(world, paint)
	var blades: ShaderMaterial = world.grass_material()
	_settle(blades, mask)
	var grass := Node3D.new()
	grass.name = "CliffGrass"
	grass.set_script(load("res://game/world/Grass.gd"))
	grass.position = Vector3(at.x, 0.0, at.y)
	add_child(grass)
	grass.call("build", blades, picture, _world_size(), _half, Vector2(99999.0, 99999.0), 0.0, Callable(self, "ground_at"), Callable(self, "ground_at"))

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
		slope.render_priority = 1
		peaks.mesh.surface_set_material(i, slope)
	var base_y := bare_ground_at(_peak) - 0.6
	var mountain := MeshInstance3D.new()
	mountain.name = "CliffPeaks"
	mountain.mesh = world.WorldArtwork.with_lods(peaks.mesh)
	mountain.position = Vector3(_peak.x, base_y, _peak.y)
	mountain.scale = Vector3.ONE * _peak_scale
	mountain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mountain)
	var far := MeshInstance3D.new()
	far.name = "CliffPeaksFar"
	far.mesh = (model.find_child("PeaksFar", true, false) as MeshInstance3D).mesh
	var plain := ShaderMaterial.new()
	plain.shader = load("res://game/world/mountain.gdshader")
	plain.set_shader_parameter("noise_tex", world.WorldArtwork.tex(world.TEX_DIR + "noise.png"))
	plain.set_shader_parameter("to_sun", world._to_sun())
	plain.set_shader_parameter("painted", true)
	plain.render_priority = 1
	far.material_override = plain
	far.position = mountain.position
	far.scale = mountain.scale
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)
	var body := StaticBody3D.new()
	body.name = "CliffPeaksCollision"
	body.position = mountain.position
	body.scale = mountain.scale
	var shape := CollisionShape3D.new()
	shape.shape = (model.find_child("PeaksSolid", true, false) as MeshInstance3D).mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)
	model.free()

func _build_plants(world: Node3D) -> void:
	var root := Node3D.new()
	root.name = "CliffNature"
	add_child(root)
	for model: String in _plan.props:
		var blocks := {}
		for prop: Array in _plan.props[model]:
			var p := at + Vector2(prop[0], prop[1])
			var near := _track_near(p)
			if float(near[0]) < 4.5 and not bool(near[2]):
				continue # Nothing stands in the open line's cutting.
			var block := Vector2i((p / 36.0).floor())
			if not blocks.has(block):
				blocks[block] = [] as Array[Transform3D]
			var sink: float = prop[4] if prop.size() > 4 else 0.04
			blocks[block].append(Transform3D(Basis(Vector3.UP, prop[2]).scaled(Vector3.ONE * float(prop[3])), Vector3(p.x, ground_at(p) - sink, p.y)))
		for block: Vector2i in blocks:
			world._plant(root, model, blocks[block])
	var body := StaticBody3D.new()
	body.name = "CliffSolids"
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

# The three golden viewpoints of the plan: a stone disc, a post, a gold ball
# to find from the road.
func _build_viewpoints(world: Node3D) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.48, 0.45, 0.41)
	stone.roughness = 0.95
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.27, 0.19)
	wood.roughness = 0.9
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.72, 0.20)
	gold.roughness = 0.35
	gold.metallic = 0.65
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 3.3
	disc_mesh.bottom_radius = 3.6
	disc_mesh.height = 0.35
	disc_mesh.radial_segments = 20
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.09
	post_mesh.bottom_radius = 0.11
	post_mesh.height = 1.9
	var ball_mesh := SphereMesh.new()
	ball_mesh.radius = 0.55
	ball_mesh.height = 1.1
	ball_mesh.radial_segments = 16
	ball_mesh.rings = 8
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(1.15, 0.5, 0.08)
	var i := 0
	for vp_v in _plan.viewpoints:
		i += 1
		var vp := Vector2(vp_v[0], vp_v[1])
		var root := Node3D.new()
		root.name = "Viewpoint%d" % i
		root.position = Vector3(vp.x, ground_at(vp), vp.y)
		add_child(root)
		var disc := MeshInstance3D.new()
		disc.mesh = disc_mesh
		disc.position.y = 0.14
		disc.material_override = stone
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(disc)
		var post := MeshInstance3D.new()
		post.mesh = post_mesh
		post.position = Vector3(0.0, 1.25, 0.0)
		post.material_override = wood
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(post)
		var ball := MeshInstance3D.new()
		ball.mesh = ball_mesh
		ball.position = Vector3(0.0, 2.45, 0.0)
		ball.material_override = gold
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ball)
		var board := MeshInstance3D.new()
		board.mesh = board_mesh
		board.position = Vector3(0.0, 1.55, 0.16)
		board.material_override = wood
		board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(board)
		var body := StaticBody3D.new()
		body.name = "ViewpointSolid"
		body.collision_layer = 8
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var pole := CylinderShape3D.new()
		pole.radius = 0.45
		pole.height = 2.4
		shape.shape = pole
		shape.position = Vector3(0.0, 1.2, 0.0)
		body.add_child(shape)
		root.add_child(body)

# The tunnel: a rock bore from mouth to mouth under the ridge, a gravel bed
# under the track and warm lamps along it; the hill itself hides the rest.
## The island's walkable ground, with the tunnel bore band cut out of its
## collision: inside the tube the gravel bed carries her, over the bore the
## cap does, and the steep slot walls of the pressed bore must not wall her
## off the hill. Everywhere else the land holds her as before.
func _land_collision(land: ArrayMesh) -> ConcavePolygonShape3D:
	var arrays := land.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		return land.create_trimesh_shape()
	var faces := PackedVector3Array()
	for i in range(0, indices.size(), 3):
		var a: Vector3 = points[indices[i]]
		var b: Vector3 = points[indices[i + 1]]
		var c: Vector3 = points[indices[i + 2]]
		var mid := (a + b + c) / 3.0
		var near := _track_near(Vector2(mid.x, mid.z))
		if bool(near[2]) and float(near[0]) < 9.2:
			continue
		faces.append_array([a, b, c])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	return shape

func _build_tunnel(world: Node3D, paint: Material) -> void:
	var root := Node3D.new()
	root.name = "Tunnel"
	add_child(root)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var prof := TUNNEL_PROFILE
	# The rock tube runs mouth to mouth only: outside the portal faces its
	# inside would show as a strange dome. The gravel bed reaches a little
	# into each cutting, where she can step straight in.
	var s_from: float = _line.tunnel_a
	var s_to: float = _line.tunnel_b
	var bed_from: float = _line.tunnel_a - 6.0
	var bed_to: float = _line.tunnel_b + 6.0
	var rings := int(ceil((s_to - s_from) / 3.0)) + 1
	var step := (s_to - s_from) / float(rings - 1)
	for r in rings:
		var s := s_from + float(r) * step
		var frame: Transform3D = _line.frame(s, _line.height_at(s))
		for pp in prof:
			verts.append(frame * Vector3(pp.x, pp.y, 0.0))
			normals.append((frame.basis * Vector3(-pp.x, 2.2 - pp.y, 0.0)).normalized())
	for r in rings - 1:
		for j in prof.size() - 1:
			var a := r * prof.size() + j
			var b := a + prof.size()
			indices.append_array([a, b, a + 1, b, b + 1, a + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var bore := ArrayMesh.new()
	bore.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.17, 0.155, 0.14)
	rock.roughness = 1.0
	rock.cull_mode = BaseMaterial3D.CULL_FRONT # Shown from inside the bore.
	var tube := MeshInstance3D.new()
	tube.name = "TunnelBore"
	tube.mesh = bore
	tube.material_override = rock
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tube)
	# Gravel bed under the sleepers, mouth to mouth.
	var bv := PackedVector3Array()
	var bn := PackedVector3Array()
	var bi := PackedInt32Array()
	var bed_rings := int(ceil((bed_to - bed_from) / 3.0)) + 1
	var bed_step := (bed_to - bed_from) / float(bed_rings - 1)
	for r in bed_rings:
		var s := bed_from + float(r) * bed_step
		var frame: Transform3D = _line.frame(s, _line.height_at(s))
		for side: float in [-2.6, 2.6]:
			bv.append(frame * Vector3(side, -0.34, 0.0))
			bn.append(frame.basis * Vector3.UP)
	for r in bed_rings - 1:
		var a := r * 2
		bi.append_array([a, a + 2, a + 1, a + 2, a + 3, a + 1])
	var bed_arrays := []
	bed_arrays.resize(Mesh.ARRAY_MAX)
	bed_arrays[Mesh.ARRAY_VERTEX] = bv
	bed_arrays[Mesh.ARRAY_NORMAL] = bn
	bed_arrays[Mesh.ARRAY_INDEX] = bi
	var bed := ArrayMesh.new()
	bed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bed_arrays)
	var gravel := StandardMaterial3D.new()
	gravel.albedo_color = Color(0.24, 0.22, 0.20)
	gravel.roughness = 1.0
	var bed_mi := MeshInstance3D.new()
	bed_mi.name = "TunnelBed"
	bed_mi.mesh = bed
	bed_mi.material_override = gravel
	bed_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bed_mi)
	# She can walk the tunnel herself: the bed and the bore walls carry
	# collision, so the gravel under the sleepers is a floor all the way
	# through and the rock sides keep her in the tube.
	var solid := StaticBody3D.new()
	solid.name = "TunnelSolid"
	var bed_shape := CollisionShape3D.new()
	bed_shape.name = "TunnelBedCollision"
	bed_shape.shape = bed.create_trimesh_shape()
	solid.add_child(bed_shape)
	var bore_shape := CollisionShape3D.new()
	bore_shape.name = "TunnelBoreCollision"
	var bore_col: ConcavePolygonShape3D = bore.create_trimesh_shape()
	bore_col.backface_collision = true
	bore_shape.shape = bore_col
	solid.add_child(bore_shape)
	root.add_child(solid)
	# A grassy cap over the bore: the heightfield is pressed under the tube,
	# leaving a slot in the hill; this bridges it in the island's own paint,
	# following the unpressed hill a hand's breadth above the pressed land
	# and ending at the portal faces. Following the hill's own shape (not a
	# flat crown between high shoulders) every slope over the tunnel stays
	# climbable, as it was on the open hill. It carries collision too, so
	# the hill over the tunnel can be walked on.
	var cv := PackedVector3Array()
	var cn := PackedVector3Array()
	var ci := PackedInt32Array()
	var cap_prof: Array[float] = [-10.0, -8.0, -6.0, -4.0, -2.0, 0.0, 2.0, 4.0, 6.0, 8.0, 10.0]
	for r in rings:
		var s := s_from + float(r) * step
		var frame: Transform3D = _line.frame(s, _line.height_at(s))
		for nd: float in cap_prof:
			var p3: Vector3 = frame * Vector3(nd, 0.0, 0.0)
			var y := _cap_height(Vector2(p3.x, p3.z), nd, _line.height_at(s))
			cv.append(Vector3(p3.x, y, p3.z))
			cn.append(Vector3.UP)
	for r in rings - 1:
		for j in cap_prof.size() - 1:
			var a := r * cap_prof.size() + j
			var b := a + cap_prof.size()
			ci.append_array([a, b, a + 1, b, b + 1, a + 1])
	var cap_arrays := []
	cap_arrays.resize(Mesh.ARRAY_MAX)
	cap_arrays[Mesh.ARRAY_VERTEX] = cv
	cap_arrays[Mesh.ARRAY_NORMAL] = cn
	cap_arrays[Mesh.ARRAY_INDEX] = ci
	var cap := ArrayMesh.new()
	cap.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cap_arrays)
	var cap_mi := MeshInstance3D.new()
	cap_mi.name = "TunnelCap"
	cap_mi.mesh = cap
	cap_mi.material_override = paint
	cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cap_mi)
	var cap_shape := CollisionShape3D.new()
	cap_shape.name = "TunnelCapCollision"
	var cap_col: ConcavePolygonShape3D = cap.create_trimesh_shape()
	cap_col.backface_collision = true
	cap_shape.shape = cap_col
	solid.add_child(cap_shape)
	_build_portal(root, _line.tunnel_a, "PortalGoa")
	_build_portal(root, _line.tunnel_b, "PortalStation")
	var s: float = _line.tunnel_a + 24.0
	while s < _line.tunnel_b - 10.0:
		var frame: Transform3D = _line.frame(s, _line.height_at(s))
		var lamp := OmniLight3D.new()
		lamp.name = "TunnelLamp"
		lamp.position = frame * Vector3(0.0, 3.9, 0.0)
		lamp.light_color = Color(1.0, 0.82, 0.55)
		lamp.light_energy = 1.15
		lamp.omni_range = 17.0
		lamp.shadow_enabled = false
		root.add_child(lamp)
		s += 45.0

# A masonry face across the cutting, with the bore's arch left open.
func _build_portal(parent: Node3D, s: float, portal_name: String) -> void:
	var frame: Transform3D = _line.frame(s, _line.height_at(s))
	var root := Node3D.new()
	root.name = portal_name
	root.transform = frame
	parent.add_child(root)
	var spots: Array[Transform3D] = []
	var colors: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210 + int(s)
	var y := -0.7
	while y < 8.2:
		var x := -6.0
		while x < 6.0:
			var cx := x + rng.randf_range(-0.07, 0.07)
			var cy := y + rng.randf_range(-0.05, 0.05)
			var skip := false
			if absf(cx) < 2.95:
				var top := 2.7 + sqrt(maxf(2.95 * 2.95 - cx * cx, 0.0))
				skip = cy < top
			if not skip:
				var shade := rng.randf_range(-0.05, 0.05)
				spots.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.035, 0.035)).scaled(Vector3(1.28, 1.08, 1.8)), Vector3(cx, cy, 0.0)))
				colors.append(Color(0.42 + shade, 0.40 + shade, 0.37 + shade))
			x += 1.32
		y += 1.12
	var block := BoxMesh.new()
	block.size = Vector3.ONE
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color.WHITE
	stone.vertex_color_use_as_albedo = true
	stone.roughness = 0.95
	block.material = stone
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = block
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
		many.set_instance_color(i, colors[i])
	var face := MultiMeshInstance3D.new()
	face.name = "PortalFace"
	face.multimesh = many
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(face)
	var body := StaticBody3D.new()
	body.name = "PortalSolid"
	body.add_child(_portal_box(Vector3(3.6, 7.0, 1.8), Vector3(-4.3, 2.8, 0.0)))
	body.add_child(_portal_box(Vector3(3.6, 7.0, 1.8), Vector3(4.3, 2.8, 0.0)))
	body.add_child(_portal_box(Vector3(12.4, 2.8, 1.8), Vector3(0.0, 7.0, 0.0)))
	root.add_child(body)

func _portal_box(size: Vector3, pos: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = pos
	return shape
