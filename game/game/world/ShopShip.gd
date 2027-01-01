extends Node3D
## The little harbour on the west coast: Fish Shop, yard, pier and
## the ferry, laid out on the island's grid on its own apron of flat
## ground. Everything is axis-aligned - the yard apron, the pier
## running due north over the beach into deep water, the buildings in
## one neat row along the yard's back edge, bollards and lamps in even
## rows - built from the assets already in this project: the Harbour
## pack's fishing boat and rowboat (models/), the Medieval kit fish
## shop and shophouse props (bench, barrels, crates). The pier is one
## gentle ramp with a single sloped collision slab, so Zhao walks it
## dry-shod with no jump anywhere. Twice a day by the game clock the
## fishing boat sails in from the north, ties up alongside the pier
## end in deep water, waits, and leaves again. Kafe Lavender is no
## longer next door - it stands by the house at (-50, 38) - so the
## harbour keeps the west shore to itself, and the meadow east of it
## (x -123..-108, z 4.5..27.5) stays open grass.

const WEATHER_SCRIPT := preload("res://game/world/Weather.gd")
# The harbour is one rigid body and it moved: the west beach is the join field
# now, so the yard, the pier, the huts and the ferry are the same build turned
# -90 degrees about the old pier's land end and slid out to the east beach, where
# the deck runs due east over the waterline. Nothing here is a new asset: the
# turn and the slide come from the plan (island.json: pier.harbour).
const HARBOUR_TURN := -90.0
const HARBOUR_PIVOT := Vector2(-230.0, -73.0) # the old pier's land end
const HARBOUR_AT := Vector2(188.0, 4.0)       # where that end stands now
const PIER_X := -230.0 # Centreline of yard and pier (harbour space: due north to the sea).
const APRON_TOP := 0.10 # Walking height of the yard deck.
const PIER_Z0 := -73.0 # Apron seaward edge: the ramp starts here.
const PIER_Z1 := -85.0 # Sea end of the pier, past the waterline.
const DECK_W := 3.4
const BOAT_Y := -1.05 # Keel height: the hull sits 0,55 m into the -0,5 waterline (was -0,15 - afloat above the sea and beached in the shallows at the berth).
const ROW_Y := -0.68 # Rowboat keel: a shallow 0,18 m draft under the same waterline.
const BERTH2 := Vector2(-233.7, -88.0) # West side of the pier end, deep water.
const BOAT_YAW := 0.0 # Bow (+Z world) south, toward the pier while arriving.
const FAR_OFF := 170.0 # How far out to sea (due north) she starts.
const CRUISE := 3.4
const ACCEL := 0.6
const WALL_H := 3.12
# [sails in from this hour, leaves again at this hour], game clock.
const WINDOWS: Array = [[7.67, 9.5], [15.67, 17.5]]

var _world: Node3D = null
var _boat: Node3D = null
var _weather: Node = null
var _state := "away" # away, sail_in, dwell, sail_out
var _state_time := 0.0
var _speed := 0.0
var _clock := 0.0
var _off := FAR_OFF # Distance from the berth along -Z (seaward, north).
var _bobbers: Array = [] # [{node, y, phase, amp, roll}] riding the swell.


## Harbour space to world: turn, then slide the pivot to its new place.
func _hb(at: Vector2) -> Vector2:
	return Vector2(-at.y, at.x) + (HARBOUR_AT - Vector2(-HARBOUR_PIVOT.y, HARBOUR_PIVOT.x))


func build(world: Node3D) -> void:
	# Everything below is laid out in harbour space, so one rigid transform moves
	# the whole harbour: the pier that ran due north now runs due east.
	rotation.y = deg_to_rad(HARBOUR_TURN)
	var slide := HARBOUR_AT - Vector2(-HARBOUR_PIVOT.y, HARBOUR_PIVOT.x)
	position = Vector3(slide.x, 0.0, slide.y) # x 115, z 234
	_world = world
	name = "ShopShip"
	_build_yard()
	_build_fence()
	_build_pier()
	_build_harbour()
	_build_boat()


func _mat(color: Color, rough: float = 0.9, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


func _piece(path: String, pos: Vector3, rot_y: float = 0.0, parent: Node = null) -> Node3D:
	var node: Node3D = _world.call("_load_model", path) as Node3D
	if node == null:
		push_error("ShopShip piece missing: " + path)
		return null
	node.position = pos
	node.rotation.y = rot_y
	(parent if parent != null else self).add_child(node)
	return node


func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material, box_name: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## The ground under a harbour-space point, asked in world space.
func _ground(at: Vector2) -> float:
	return float(_world.call("ground_at", _hb(at)))


func _deck_y(z: float) -> float:
	return lerpf(APRON_TOP, 0.55, clampf((z - PIER_Z0) / (PIER_Z1 - PIER_Z0), 0.0, 1.0))


func _build_yard() -> void:
	# The yard apron: one level wooden deck (kit floor tiles on a
	# dark slab) that the fish shop, container and props all sit on,
	# so every base is level and nothing leans on the beach slope.
	var wood_mat := _mat(Color(0.36, 0.26, 0.18))
	_box(self, Vector3(16.2, 0.55, 10.2), Vector3(PIER_X, APRON_TOP - 0.285, -68.0), wood_mat, "YardSlab")
	for ix in 8:
		for iz in 5:
			_piece("kitmodels/shop_floor_wooddark.glb", Vector3(-237.0 + float(ix) * 2.0, APRON_TOP - 0.01, -71.0 + float(iz) * -2.0))
	# No yard collision slab: the terrain itself is flat at APRON_TOP
	# under the whole yard (Diorama's yard blend), so she walks the
	# real ground with no hidden step at the deck edge.


func _build_fence() -> void:
	# Wooden rails along the yard apron's back (north), west and east
	# edges, set just inside the slab edge and square with the deck.
	# The south edge stays open (the pier lane mouth), and the north
	# run keeps a gate gap on the yard-entrance corridor between the
	# container and the fish shop, so the field lane still reaches
	# the deck on foot. The container itself closes the west run
	# where it stands against that edge.
	var wood_mat := _mat(Color(0.32, 0.23, 0.16))
	var north_z := -63.15
	var west_x := -237.9
	var east_x := -222.1
	var south_z := -73.05
	_fence_run(Vector2(-237.9, north_z), Vector2(-231.7, north_z), wood_mat)
	_fence_run(Vector2(-229.7, north_z), Vector2(-222.1, north_z), wood_mat)
	_fence_run(Vector2(west_x, north_z), Vector2(west_x, -64.9), wood_mat)
	_fence_run(Vector2(west_x, -67.5), Vector2(west_x, south_z), wood_mat)
	_fence_run(Vector2(east_x, north_z), Vector2(east_x, south_z), wood_mat)


func _fence_run(a: Vector2, b: Vector2, mat: Material) -> void:
	var along_x := is_equal_approx(a.y, b.y)
	var length := a.distance_to(b)
	var heading := 0.0 if along_x else PI * 0.5
	var posts := maxi(2, int(length / 1.9) + 1)
	for i in posts:
		var at := a.lerp(b, float(i) / float(posts - 1))
		_box(self, Vector3(0.1, 1.05, 0.1), Vector3(at.x, APRON_TOP + 0.525, at.y), mat, "FencePost")
	for rail_y in [0.55, 0.92]:
		var rail := _box(self, Vector3(length, 0.1, 0.05), Vector3.ZERO, mat, "FenceRail")
		rail.position = Vector3((a.x + b.x) * 0.5, APRON_TOP + rail_y, (a.y + b.y) * 0.5)
		rail.rotation.y = heading
	var body := StaticBody3D.new()
	body.name = "FenceCollision"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(length, 1.05, 0.12) if along_x else Vector3(0.12, 1.05, length)
	shape.shape = box
	shape.position = Vector3((a.x + b.x) * 0.5, APRON_TOP + 0.525, (a.y + b.y) * 0.5)
	body.add_child(shape)
	add_child(body)


func _build_pier() -> void:
	var slope := atan2(0.55 - APRON_TOP, absf(PIER_Z1 - PIER_Z0))
	var wood_mat := _mat(Color(0.36, 0.26, 0.18))
	# Wooden deck tiles following the one gentle ramp, due south.
	var tiles := 5
	for i in tiles:
		var z := PIER_Z0 + (float(i) + 0.5) / float(tiles) * (PIER_Z1 - PIER_Z0)
		var tile := _piece("kitmodels/shop_floor_wooddark.glb", Vector3(PIER_X, _deck_y(z) - 0.05, z))
		if tile != null:
			tile.scale = Vector3(1.7, 1.0, 1.35)
			tile.rotation = Vector3(slope, 0.0, 0.0)
	# Round support posts in straight pairs marching into the water,
	# feet buried below the seabed where they stand.
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.09
	post_mesh.bottom_radius = 0.11
	post_mesh.radial_segments = 10
	for z in [-75.5, -78.5, -81.3, -83.6]:
		for side in [-1.35, 1.35]:
			var x: float = PIER_X + float(side)
			var post := MeshInstance3D.new()
			post.name = "PierPost"
			post.mesh = post_mesh
			post.material_override = wood_mat
			var top := _deck_y(z) - 0.12
			var bottom := _ground(Vector2(x, z)) - 1.0
			post.scale = Vector3(1.0, top - bottom, 1.0)
			post.position = Vector3(x, (top + bottom) * 0.5, z)
			add_child(post)
	# Edge beams under the deck lip, straight and parallel.
	for side in [-1.55, 1.55]:
		var zmid := (PIER_Z0 + PIER_Z1) * 0.5
		_box(self, Vector3(0.16, 0.18, absf(PIER_Z1 - PIER_Z0) + 0.8), Vector3(PIER_X + side, _deck_y(zmid) - 0.16, zmid), wood_mat, "PierBeam", Vector3(slope, 0.0, 0.0))
	# One sloped slab does the walking surface's collision.
	var body := StaticBody3D.new()
	body.name = "PierCollision"
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(DECK_W, 0.2, absf(PIER_Z1 - PIER_Z0) + 0.8)
	shape.shape = slab
	var zmid := (PIER_Z0 + PIER_Z1) * 0.5
	shape.position = Vector3(PIER_X, _deck_y(zmid) - 0.14, zmid)
	shape.rotation = Vector3(slope, 0.0, 0.0)
	body.add_child(shape)
	add_child(body)


func _bollard(pos: Vector3, base_y: float, mat: Material) -> void:
	var holder := Node3D.new()
	holder.name = "Bollard"
	holder.position = Vector3(pos.x, base_y, pos.z)
	add_child(holder)
	var post := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.09
	cm.bottom_radius = 0.11
	cm.height = 0.55
	cm.radial_segments = 10
	post.mesh = cm
	post.material_override = mat
	post.position = Vector3(0, 0.28, 0)
	holder.add_child(post)
	var cap := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.13
	sm.height = 0.18
	sm.radial_segments = 10
	sm.rings = 6
	cap.mesh = sm
	cap.material_override = mat
	cap.position = Vector3(0, 0.56, 0)
	holder.add_child(cap)


func _rope_coil(pos: Vector3, base_y: float, scale_f: float) -> void:
	var holder := Node3D.new()
	holder.name = "RopeCoil"
	holder.position = Vector3(pos.x, base_y, pos.z)
	add_child(holder)
	var mat := _mat(Color(0.62, 0.50, 0.33))
	for i in 3:
		var tm := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.16 * scale_f
		torus.outer_radius = 0.30 * scale_f
		torus.rings = 12
		torus.ring_segments = 20
		tm.mesh = torus
		tm.material_override = mat
		tm.position = Vector3(0, 0.05 + float(i) * 0.075 * scale_f, 0)
		holder.add_child(tm)


func _lamp(base: Vector3) -> void:
	var post := MeshInstance3D.new()
	post.name = "HarbourLampPost"
	var pm := CylinderMesh.new()
	pm.top_radius = 0.05
	pm.bottom_radius = 0.07
	pm.height = 1.7
	pm.radial_segments = 8
	post.mesh = pm
	post.material_override = _mat(Color(0.34, 0.25, 0.18))
	post.position = base + Vector3(0, 0.85, 0)
	add_child(post)
	var omni := OmniLight3D.new()
	omni.name = "HarbourLamp"
	omni.position = base + Vector3(0, 1.72, 0)
	omni.light_color = Color(1.0, 0.83, 0.62)
	omni.light_energy = 0.85
	omni.omni_range = 7.0
	omni.shadow_enabled = false
	omni.add_to_group("warm_lamps")
	omni.set_meta("base_energy", 0.85)
	add_child(omni)
	var glow := Sprite3D.new()
	glow.name = "LampGlow"
	glow.texture = WEATHER_SCRIPT.glow_texture()
	glow.pixel_size = 7.0 * 0.3 / 128.0
	glow.shaded = false
	glow.transparent = true
	glow.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	glow.render_priority = 2
	glow.modulate = Color(1.0, 0.78, 0.5, 0.0)
	glow.position = omni.position
	glow.add_to_group("warm_lamps")
	glow.set_meta("base_color", Color(1.0, 0.78, 0.5, 0.34))
	add_child(glow)


func _hut_piece(holder: Node3D, path: String, pos: Vector3, rot_y: float = 0.0) -> void:
	_piece(path, pos, rot_y, holder)


func _hut_wall(holder: Node3D, kind: String, pos: Vector3, rot_y: float = 0.0) -> void:
	_hut_piece(holder, "kitmodels/shop_wall_plaster_%s.glb" % kind, pos, rot_y)
	if kind == "window_wide_flat":
		_hut_piece(holder, "kitmodels/shop_window_wide_flat1.glb", pos + Vector3(0, 0, -0.17).rotated(Vector3.UP, rot_y), rot_y)


func _fish_shop() -> void:
	# The fish shop: a small kit-built hut (6 x 4 m) in the yard's
	# back row, door due south facing the pier. Built from the same
	# Medieval pieces as the fish stall; the door leaf stays closed,
	# so the hut is dressed scenery.
	var holder := Node3D.new()
	holder.name = "FishShop"
	holder.position = Vector3(-226.0, APRON_TOP, -66.5)
	holder.rotation.y = 0.0
	add_child(holder)
	for ix in 3:
		for iz in 2:
			_hut_piece(holder, "kitmodels/shop_floor_wooddark.glb", Vector3(-2.0 + ix * 2.0, -0.01, -1.0 + iz * 2.0))
	_hut_wall(holder, "straight", Vector3(-2, 0, 2))
	_hut_wall(holder, "door_flat", Vector3(0, 0, 2))
	_hut_wall(holder, "straight", Vector3(2, 0, 2))
	_hut_wall(holder, "straight", Vector3(-2, 0, -2), PI)
	_hut_wall(holder, "window_wide_flat", Vector3(0, 0, -2), PI)
	_hut_wall(holder, "straight", Vector3(2, 0, -2), PI)
	_hut_wall(holder, "straight", Vector3(-3, 0, -1), PI * 0.5)
	_hut_wall(holder, "straight", Vector3(-3, 0, 1), PI * 0.5)
	_hut_wall(holder, "window_wide_flat", Vector3(3, 0, -1), -PI * 0.5)
	_hut_wall(holder, "straight", Vector3(3, 0, 1), -PI * 0.5)
	for sx in [-3.0, 3.0]:
		for sz in [-2.0, 2.0]:
			_hut_piece(holder, "kitmodels/shop_corner_exterior_wood.glb", Vector3(sx, 0.06, sz))
	_hut_piece(holder, "kitmodels/shop_doorframe_flat_wooddark.glb", Vector3(0, 0, 2), PI)
	# The door leaf stands open flat against the inside of the south
	# wall, so the doorway itself stays clear to walk through.
	_hut_piece(holder, "kitmodels/shop_door_2_flat.glb", Vector3(-0.52, 0.02, 1.74), PI)
	# The 6x4 roof mesh lives at z -0.14..4.85 (origin on its far
	# eave, like the 8x14 piece): shift it -2.35 so it centres on the
	# hut, and sit the brick gable fronts at the matching edges.
	_hut_piece(holder, "kitmodels/shop_roof_roundtiles_6x4.glb", Vector3(0, WALL_H + 0.22, -2.35))
	_hut_piece(holder, "kitmodels/shop_roof_front_brick6.glb", Vector3(0, WALL_H - 0.05, 2.06))
	_hut_piece(holder, "kitmodels/shop_roof_front_brick6.glb", Vector3(0, WALL_H - 0.05, -2.06), PI)
	var body := StaticBody3D.new()
	body.name = "FishShopCollision"
	holder.add_child(body)
	# The south wall collision leaves the doorway itself open (two
	# segments plus a lintel), matching the open leaf inside.
	for spec in [[Vector3(6.4, WALL_H, 0.4), Vector3(0, WALL_H * 0.5, -2), "North"], [Vector3(2.65, WALL_H, 0.4), Vector3(-1.875, WALL_H * 0.5, 2), "SouthWest"], [Vector3(2.65, WALL_H, 0.4), Vector3(1.875, WALL_H * 0.5, 2), "SouthEast"], [Vector3(1.1, WALL_H - 2.15, 0.4), Vector3(0, 2.15 + (WALL_H - 2.15) * 0.5, 2), "SouthLintel"], [Vector3(0.4, WALL_H, 4.4), Vector3(-3, WALL_H * 0.5, 0), "West"], [Vector3(0.4, WALL_H, 4.4), Vector3(3, WALL_H * 0.5, 0), "East"]]:
		var shape := CollisionShape3D.new()
		shape.name = String(spec[2])
		var b := BoxShape3D.new()
		b.size = spec[0]
		shape.shape = b
		shape.position = spec[1]
		body.add_child(shape)
	# Warm lamp over the door front.
	var lamp_pos := Vector3(0, 2.3, 2.35)
	var omni := OmniLight3D.new()
	omni.name = "FishShopLamp"
	omni.position = lamp_pos
	omni.light_color = Color(1.0, 0.83, 0.62)
	omni.light_energy = 0.6
	omni.omni_range = 5.5
	omni.shadow_enabled = false
	omni.add_to_group("warm_lamps")
	omni.set_meta("base_energy", 0.6)
	holder.add_child(omni)
	var glow := Sprite3D.new()
	glow.name = "LampGlow"
	glow.texture = WEATHER_SCRIPT.glow_texture()
	glow.pixel_size = 5.5 * 0.3 / 128.0
	glow.shaded = false
	glow.transparent = true
	glow.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	glow.render_priority = 2
	glow.modulate = Color(1.0, 0.78, 0.5, 0.0)
	glow.position = lamp_pos
	glow.add_to_group("warm_lamps")
	glow.set_meta("base_color", Color(1.0, 0.78, 0.5, 0.34))
	holder.add_child(glow)


func _container(at: Vector2) -> void:
	# The harbour container at the yard's west end, length along
	# the yard in the same back row as the fish shop, sitting level
	# on the apron deck; the gap between it and the fish shop is
	# the yard entrance from the field lane.
	var holder := Node3D.new()
	holder.name = "Container"
	holder.position = Vector3(at.x, APRON_TOP, at.y)
	holder.rotation.y = 0.0
	add_child(holder)
	var red := _mat(Color(0.52, 0.26, 0.20), 0.75, 0.15)
	var dark := _mat(Color(0.36, 0.18, 0.14), 0.8, 0.1)
	_box(holder, Vector3(6.0, 2.6, 2.44), Vector3(0, 1.3, 0), red, "ContainerBody")
	for i in 9:
		var x := -2.6 + float(i) * 0.65
		_box(holder, Vector3(0.09, 2.6, 0.05), Vector3(x, 1.3, 1.24), dark, "ContainerRib")
		_box(holder, Vector3(0.09, 2.6, 0.05), Vector3(x, 1.3, -1.24), dark, "ContainerRib")
	for sx in [-2.95, 2.95]:
		for sz in [-1.17, 1.17]:
			_box(holder, Vector3(0.14, 2.6, 0.14), Vector3(sx, 1.3, sz), dark, "ContainerPost")
	_box(holder, Vector3(6.05, 0.12, 2.5), Vector3(0, 2.64, 0), dark, "ContainerTop")
	var body := StaticBody3D.new()
	body.name = "ContainerCollision"
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(6.0, 2.6, 2.44)
	shape.shape = b
	shape.position = Vector3(0, 1.3, 0)
	body.add_child(shape)
	holder.add_child(body)


func _lobster_trap(at: Vector2, base_y: float, rot_y: float) -> Node3D:
	var holder := Node3D.new()
	holder.name = "LobsterTrap"
	holder.position = Vector3(at.x, base_y, at.y)
	holder.rotation.y = rot_y
	add_child(holder)
	var slat := _mat(Color(0.45, 0.34, 0.22))
	var frame := _mat(Color(0.30, 0.21, 0.13))
	var w := 0.95
	var d := 0.62
	var h := 0.44
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(holder, Vector3(0.06, h, 0.06), Vector3(sx * (w * 0.5 - 0.03), h * 0.5, sz * (d * 0.5 - 0.03)), frame, "TrapPost")
	for lvl in [0.05, h * 0.52, h - 0.05]:
		_box(holder, Vector3(w, 0.05, 0.05), Vector3(0, lvl, d * 0.5 - 0.025), frame, "TrapRail")
		_box(holder, Vector3(w, 0.05, 0.05), Vector3(0, lvl, -d * 0.5 + 0.025), frame, "TrapRail")
		_box(holder, Vector3(0.05, 0.05, d), Vector3(w * 0.5 - 0.025, lvl, 0), frame, "TrapRail")
		_box(holder, Vector3(0.05, 0.05, d), Vector3(-w * 0.5 + 0.025, lvl, 0), frame, "TrapRail")
	for i in 4:
		var y := 0.10 + float(i) * 0.11
		_box(holder, Vector3(w - 0.08, 0.035, 0.035), Vector3(0, y, d * 0.31), slat, "TrapSlat")
		_box(holder, Vector3(w - 0.08, 0.035, 0.035), Vector3(0, y, -d * 0.31), slat, "TrapSlat")
	return holder


func _buoy(at: Vector2, phase: float) -> void:
	var holder := Node3D.new()
	holder.name = "Buoy"
	holder.position = Vector3(at.x, -0.42, at.y)
	add_child(holder)
	var red := _mat(Color(0.72, 0.24, 0.18), 0.7)
	var white := _mat(Color(0.92, 0.89, 0.82), 0.7)
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.34
	sm.height = 0.62
	sm.radial_segments = 12
	sm.rings = 8
	body.mesh = sm
	body.material_override = red
	body.position = Vector3(0, 0.18, 0)
	holder.add_child(body)
	var band := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.33
	cm.bottom_radius = 0.35
	cm.height = 0.16
	cm.radial_segments = 12
	band.mesh = cm
	band.material_override = white
	band.position = Vector3(0, 0.20, 0)
	holder.add_child(band)
	var top := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.09
	cone.height = 0.3
	cone.radial_segments = 8
	top.mesh = cone
	top.material_override = red
	top.position = Vector3(0, 0.58, 0)
	holder.add_child(top)
	_bobbers.append({"node": holder, "y": -0.42, "phase": phase, "amp": 0.06, "roll": 0.10})


func _build_harbour() -> void:
	_fish_shop()
	_container(Vector2(-234.6, -66.2))
	# Bench east of the pier lane, facing the water, clear of the
	# walkway from the fish shop door to the pier.
	_piece("shophouse/bench.glb", Vector3(-226.7, APRON_TOP, -71.6), 0.0)
	# Barrels in an even row along the container's south face.
	for bx in [-237.4, -236.2, -235.0]:
		_piece("shophouse/barrel_apples.glb" if bx == -236.2 else "shophouse/barrel.glb", Vector3(float(bx), APRON_TOP, -67.8), 0.0)
	# Fish crates stacked neatly by the fish shop door.
	_piece("shophouse/crate_wooden.glb", Vector3(-224.7, APRON_TOP, -69.4), 0.0)
	_piece("shophouse/farmcrate_apple.glb", Vector3(-224.7, APRON_TOP + 0.90, -69.4), 0.0)
	_piece("shophouse/farmcrate_carrot.glb", Vector3(-223.6, APRON_TOP, -69.4), 0.0)
	# Lobster traps stacked square at the yard's south-west corner.
	var trap_at := Vector2(-236.6, -71.3)
	_lobster_trap(trap_at, APRON_TOP, 0.0)
	_lobster_trap(trap_at, APRON_TOP + 0.46, 0.0)
	# Rope coils flat on the deck where hands need them.
	_rope_coil(Vector3(-223.9, APRON_TOP, -70.7), APRON_TOP, 1.25)
	_rope_coil(Vector3(PIER_X + 1.2, _deck_y(-79.9), -79.9), _deck_y(-79.9), 1.0)
	# Bollards in even rows: four along the apron edge (a pair
	# flanking the pier lane mouth), pairs every three metres along
	# both pier edges.
	var bol_mat := _mat(Color(0.16, 0.17, 0.19), 0.6, 0.35)
	for bx in [-236.5, PIER_X - 1.9, PIER_X + 1.9, -223.5]:
		_bollard(Vector3(float(bx), APRON_TOP, -72.6), APRON_TOP, bol_mat)
	for bz in [-75.5, -78.5, -81.3]:
		for side in [-1.5, 1.5]:
			_bollard(Vector3(PIER_X + float(side), _deck_y(bz), bz), _deck_y(bz), bol_mat)
	# Harbour lamps at the apron corners and the pier-end corners.
	for spec in [Vector3(-237.4, APRON_TOP, -72.4), Vector3(-222.6, APRON_TOP, -72.4)]:
		_lamp(spec)
	for side in [-1.45, 1.45]:
		_lamp(Vector3(PIER_X + float(side), _deck_y(-81.4), -81.4))
	# The Harbour rowboat rides at her mooring off the pier end, length along
	# the pier, floating in the dredged basin south of the deck edge (she used
	# to sit sunk into the dry beach sand west of the pier).
	var row := _piece("models/rowboat.glb", Vector3(-237.6, ROW_Y, -88.5), 0.0)
	if row != null:
		_bobbers.append({"node": row, "y": ROW_Y, "phase": 0.7, "amp": 0.045, "roll": 0.025})
	# Channel buoys in an even row off the pier end, one marking the
	# ferry's approach lane.
	for spec in [[Vector2(-236.2, -85.5), 0.0], [Vector2(-230.0, -85.5), 1.3], [Vector2(-226.0, -85.5), 2.6], [Vector2(-226.3, -90.0), 0.7]]:
		_buoy(spec[0], float(spec[1]))


func _build_boat() -> void:
	var boat: Node3D = _world.call("_load_model", "models/fishing_boat.glb") as Node3D
	if boat == null:
		boat = Node3D.new()
	_boat = boat
	_boat.name = "ShopBoat"
	_boat.rotation.y = BOAT_YAW
	_boat.visible = false
	_place_boat()
	add_child(_boat)


func _place_boat() -> void:
	if _boat != null:
		_boat.position = Vector3(BERTH2.x, BOAT_Y, BERTH2.y - _off)


func _window_at(hour: float) -> Array:
	for w in WINDOWS:
		if hour >= float(w[0]) and hour < float(w[1]):
			return w
	return []

func _set_state(state: String) -> void:
	_state = state
	_state_time = 0.0
	if state == "dwell":
		_speed = 0.0


func _physics_process(delta: float) -> void:
	_clock += delta
	# Buoys and the moored rowboat ride the same swell as the ferry.
	for entry in _bobbers:
		var node: Node3D = entry["node"] as Node3D
		if node != null and is_instance_valid(node):
			var ph := float(entry["phase"])
			node.position.y = float(entry["y"]) + float(entry["amp"]) * sin(_clock * 1.35 + ph)
			node.rotation.z = float(entry["roll"]) * sin(_clock * 1.05 + ph)
	if _boat == null:
		return
	_state_time += delta
	if _weather == null and get_parent() != null:
		_weather = get_parent().get("weather") as Node
	var hour := 12.0
	if _weather != null and _weather.has_method("hour"):
		hour = float(_weather.call("hour"))
	var win := _window_at(hour)
	match _state:
		"away":
			if not win.is_empty() and hour >= float(win[0]):
				_off = FAR_OFF
				_boat.visible = true
				_set_state("sail_in")
		"sail_in":
			var target := minf(CRUISE, 0.3 + _off * 0.05)
			_speed = move_toward(_speed, target, ACCEL * delta)
			_off -= _speed * delta
			if _off < 0.6 and _speed < 0.55:
				_off = 0.0
				_set_state("dwell")
			elif win.is_empty():
				_set_state("sail_out")
		"dwell":
			_speed = 0.0
			if win.is_empty() or hour >= float(win[1]):
				_set_state("sail_out")
		"sail_out":
			_speed = move_toward(_speed, CRUISE, ACCEL * delta)
			_off += _speed * delta
			if _off >= FAR_OFF:
				_off = FAR_OFF
				_boat.visible = false
				_set_state("away")
	_place_boat()
	# Harbour swell, a touch livelier while under way.
	var sway := 0.05 + _speed * 0.02
	_boat.position.y = BOAT_Y + sway * sin(_clock * 1.35 + 1.0)
	_boat.rotation = Vector3(0.016 * sin(_clock * 1.05) + _speed * 0.012, BOAT_YAW, 0.02 * sin(_clock * 0.85 + 0.6))


# ------------------------------------------------------------ review hooks ----

func boat_state() -> String:
	return _state


func boat_node() -> Node3D:
	return _boat


func berth() -> Vector3:
	var b := _hb(BERTH2) # harbour space to world: she ties up off the east beach
	return Vector3(b.x, BOAT_Y, b.y)


func debug_docked() -> void:
	if _boat == null:
		return
	_off = 0.0
	_speed = 0.0
	_boat.visible = true
	_set_state("dwell")
	_place_boat()


## Test hook: her offset from the berth due south (0 = tied up).
func boat_offset() -> float:
	return _off
