extends Node3D
## The little harbour on the south-west beach: Fish Shop, quay, pier and
## the ferry, built from the Cartoon 3D Harbour pack that is in this
## project (models/fishing_boat.glb, models/rowboat.glb; credit in
## models/LICENSE-cartoon-3d-harbour.txt) and the Medieval kit pieces
## already packed (shophouse props, kitmodels). The island's west shore
## falls away quickest at its south-west corner, so the pier runs
## diagonally from the quay there out to deep water: from the shop
## terrace it is a short, clear walk south-west past the flat field
## (the field stays untouched), and the pier itself is one gentle ramp
## with a single sloped collision slab, so Zhao walks it dry-shod with
## no jump anywhere. Twice a day by the game clock the fishing boat
## sails in along the pier line, ties up alongside the pier end in
## deep water, waits, and leaves again.

const WEATHER_SCRIPT := preload("res://game/world/Weather.gd")
const A2 := Vector2(-132.0, 38.0) # Quay anchor, land end of the pier.
const B2 := Vector2(-152.0, 47.5) # Sea end of the pier.
const DECK_W := 3.2
const BOAT_Y := -0.15
const FAR_OFF := 170.0 # How far out to sea (along the pier line) she starts.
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
var _off := FAR_OFF # Distance from the berth along the pier line, seaward.
var _dir := Vector2(-1.0, 0.0) # Seaward unit along Vector2(x, z).
var _perp := Vector2(0.0, 1.0) # Unit toward the boat side of the pier.
var _yaw := 0.0 # Boat yaw: bow (+Z local) toward the quay while arriving.
var _berth2 := Vector2.ZERO
var _a0 := Vector2.ZERO # Deck start, a little landward of the quay anchor.
var _deck_len := 1.0
var _bobbers: Array = [] # [{node, y, phase, amp, roll}] riding the swell.


func build(world: Node3D) -> void:
	_world = world
	name = "ShopShip"
	_dir = (B2 - A2).normalized()
	_perp = Vector2(_dir.y, -_dir.x)
	_a0 = A2 - _dir * 4.0
	_deck_len = _a0.distance_to(B2)
	_berth2 = B2 + _perp * 3.4 + _dir * 0.8
	_yaw = atan2(-_dir.x, -_dir.y)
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


func _ground(at: Vector2) -> float:
	return float(_world.call("ground_at", at))


func _deck_y(s: float) -> float:
	return lerpf(0.10, 0.55, clampf(s / _deck_len, 0.0, 1.0))


func _axis_pos(s: float, side: float) -> Vector3:
	var p := _a0 + _dir * s + _perp * side
	return Vector3(p.x, 0.0, p.y)


func _build_pier() -> void:
	var yaw_x := atan2(-_dir.y, _dir.x) # Local +X along the pier, seaward.
	var slope := atan2(0.45, _deck_len)
	var wood_mat := _mat(Color(0.36, 0.26, 0.18))
	# Wooden deck tiles following the one gentle ramp.
	var tiles := int(ceil(_deck_len / 1.9))
	for i in tiles:
		var s := (float(i) + 0.5) / float(tiles) * _deck_len
		var p := _axis_pos(s, 0.0)
		var tile := _piece("kitmodels/shop_floor_wooddark.glb", Vector3(p.x, _deck_y(s) - 0.05, p.z))
		if tile != null:
			tile.scale = Vector3(1.0, 1.0, 1.6)
			tile.rotation = Vector3(0.0, yaw_x, slope)
	# Round support posts marching into the water, feet buried below
	# the seabed where she stands.
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.09
	post_mesh.bottom_radius = 0.11
	post_mesh.radial_segments = 10
	var post_count := int(ceil(_deck_len / 4.4)) + 1
	for i in post_count:
		var s := lerpf(0.4, _deck_len - 0.4, float(i) / float(post_count - 1))
		for side in [-1.35, 1.35]:
			var p := _axis_pos(s, side)
			var post := MeshInstance3D.new()
			post.name = "PierPost"
			post.mesh = post_mesh
			post.material_override = wood_mat
			var top := _deck_y(s) - 0.12
			var bottom := _ground(Vector2(p.x, p.z)) - 1.0
			post.scale = Vector3(1.0, top - bottom, 1.0)
			post.position = Vector3(p.x, (top + bottom) * 0.5, p.z)
			add_child(post)
	# Edge beams under the deck lip.
	for side in [-1.5, 1.5]:
		var mid := _axis_pos(_deck_len * 0.5, side)
		_box(self, Vector3(_deck_len + 0.6, 0.18, 0.16), Vector3(mid.x, _deck_y(_deck_len * 0.5) - 0.16, mid.z), wood_mat, "PierBeam", Vector3(0.0, yaw_x, slope))
	# One sloped slab does the walking surface's collision.
	var body := StaticBody3D.new()
	body.name = "PierCollision"
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(_deck_len + 0.8, 0.2, DECK_W)
	shape.shape = slab
	var cmid := _axis_pos(_deck_len * 0.5, 0.0)
	shape.position = Vector3(cmid.x, _deck_y(_deck_len * 0.5) - 0.14, cmid.z)
	shape.rotation = Vector3(0.0, yaw_x, slope)
	body.add_child(shape)
	add_child(body)
	# Lantern posts at the sea end, lit like the shop's lamps.
	for side in [-1.45, 1.45]:
		var p := _axis_pos(_deck_len - 0.3, side)
		_lamp(Vector3(p.x, _deck_y(_deck_len - 0.3), p.z))
	# Bollards along the boat-side edge and a rope coil by the start.
	var bol_mat := _mat(Color(0.16, 0.17, 0.19), 0.6, 0.35)
	for s in [4.0, 9.0, 14.0, 19.0, 24.0]:
		if s <= _deck_len - 1.0:
			_bollard(_axis_pos(s, 1.5), _deck_y(s), bol_mat)
	_rope_coil(_axis_pos(2.5, 1.0), _deck_y(2.5) + 0.05, 1.0)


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
	# The fish shop: a small kit-built hut (6 x 4 m) whose door faces
	# the quay. Built from the same Medieval pieces as Toko Lavender;
	# the door leaf stays closed, so the hut is dressed scenery.
	var holder := Node3D.new()
	holder.name = "FishShop"
	var c := Vector2(-129.0, 33.0)
	holder.position = Vector3(c.x, _ground(c) + 0.02, c.y)
	holder.rotation.y = atan2(_perp.x, _perp.y)
	add_child(holder)
	for ix in 3:
		for iz in 2:
			_hut_piece(holder, "kitmodels/shop_floor_wooddark.glb", Vector3(-2.0 + ix * 2.0, 0.03, -1.0 + iz * 2.0))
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
	_hut_piece(holder, "kitmodels/shop_door_2_flat.glb", Vector3(0.04, 0.02, 1.96), PI)
	# The 6x4 roof mesh lives at z -0.14..4.85 (origin on its far
	# eave, like the 8x14 piece): shift it -2.35 so it centres on the
	# hut, and sit the brick gable fronts at the matching edges.
	_hut_piece(holder, "kitmodels/shop_roof_roundtiles_6x4.glb", Vector3(0, WALL_H + 0.22, -2.35))
	_hut_piece(holder, "kitmodels/shop_roof_front_brick6.glb", Vector3(0, WALL_H - 0.05, -0.29))
	_hut_piece(holder, "kitmodels/shop_roof_front_brick6.glb", Vector3(0, WALL_H - 0.05, -4.41), PI)
	# A little counter shelf under the front window side and crates by
	# the door are dressed in _build_harbour; collision here is plain:
	# four wall runs, door leaf shut.
	var body := StaticBody3D.new()
	body.name = "FishShopCollision"
	holder.add_child(body)
	for spec in [[Vector3(6.4, WALL_H, 0.4), Vector3(0, WALL_H * 0.5, -2), "North"], [Vector3(6.4, WALL_H, 0.4), Vector3(0, WALL_H * 0.5, 2), "South"], [Vector3(0.4, WALL_H, 4.4), Vector3(-3, WALL_H * 0.5, 0), "West"], [Vector3(0.4, WALL_H, 4.4), Vector3(3, WALL_H * 0.5, 0), "East"]]:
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
	var holder := Node3D.new()
	holder.name = "Container"
	holder.position = Vector3(at.x, _ground(at) + 0.02, at.y)
	holder.rotation.y = atan2(-_dir.y, _dir.x)
	add_child(holder)
	var red := _mat(Color(0.60, 0.27, 0.21), 0.75, 0.15)
	var dark := _mat(Color(0.42, 0.19, 0.15), 0.8, 0.1)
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
	_container(Vector2(-123.5, 37.0))
	var yaw_x := atan2(-_dir.y, _dir.x)
	# Bench facing the water by the quay, barrels and fish crates by
	# the fish shop door, lobster traps stacked at the quay edge.
	var bench_at := Vector2(-133.2, 40.2)
	_piece("shophouse/bench.glb", Vector3(bench_at.x, _ground(bench_at) + 0.02, bench_at.y), atan2(_perp.x, _perp.y) + PI * 0.5)
	for spec in [[Vector2(-126.3, 36.0), 0.0], [Vector2(-125.5, 36.8), 0.7]]:
		var p: Vector2 = spec[0]
		_piece("shophouse/barrel.glb", Vector3(p.x, _ground(p) + 0.02, p.y), float(spec[1]))
	var crate_spots := [[Vector2(-127.6, 36.3), "shophouse/crate_wooden.glb", 0.4], [Vector2(-127.0, 35.6), "shophouse/farmcrate_apple.glb", 1.1], [Vector2(-128.3, 35.4), "shophouse/farmcrate_carrot.glb", 0.2]]
	for spec in crate_spots:
		var p2: Vector2 = spec[0]
		_piece(String(spec[1]), Vector3(p2.x, _ground(p2) + 0.02, p2.y), float(spec[2]))
	var trap_at := Vector2(-131.3, 35.0)
	_lobster_trap(trap_at, _ground(trap_at) + 0.02, yaw_x)
	_lobster_trap(trap_at + Vector2(0.15, 0.10), _ground(trap_at) + 0.48, yaw_x + 0.45)
	var coil_at := Vector2(-134.6, 39.2)
	_rope_coil(Vector3(coil_at.x, _ground(coil_at) + 0.02, coil_at.y), _ground(coil_at) + 0.02, 1.25)
	var bol_mat := _mat(Color(0.16, 0.17, 0.19), 0.6, 0.35)
	for spec in [Vector2(-135.5, 37.6), Vector2(-133.8, 41.8)]:
		_bollard(Vector3(spec.x, _ground(spec), spec.y), _ground(spec), bol_mat)
	# Harbour lamps lighting the quay.
	for spec in [Vector2(-135.0, 36.8), Vector2(-131.0, 41.5)]:
		_lamp(Vector3(spec.x, _ground(spec) + 0.02, spec.y))
	# The rowboat rides at her own mooring off the quay's sea side.
	var row_at := A2 + _dir * 8.0 + _perp * 4.6
	var row := _piece("models/rowboat.glb", Vector3(row_at.x, BOAT_Y, row_at.y), atan2(_dir.x, _dir.y))
	if row != null:
		_bobbers.append({"node": row, "y": BOAT_Y, "phase": 0.7, "amp": 0.045, "roll": 0.025})
	# Channel buoys bobbing in the deep water off the pier end.
	_buoy(Vector2(_berth2.x, _berth2.y) + _perp * 5.0 + _dir * 3.0, 0.0)
	_buoy(A2 + _dir * 20.0 - _perp * 6.0, 2.1)


func _build_boat() -> void:
	var boat: Node3D = _world.call("_load_model", "models/fishing_boat.glb") as Node3D
	if boat == null:
		boat = Node3D.new()
	_boat = boat
	_boat.name = "ShopBoat"
	_boat.rotation.y = _yaw
	_boat.visible = false
	_place_boat()
	add_child(_boat)


func _place_boat() -> void:
	if _boat != null:
		var p := _berth2 + _dir * _off
		_boat.position = Vector3(p.x, BOAT_Y, p.y)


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
	_boat.rotation = Vector3(0.016 * sin(_clock * 1.05) + _speed * 0.012, _yaw, 0.02 * sin(_clock * 0.85 + 0.6))


# ------------------------------------------------------------ review hooks ----

func boat_state() -> String:
	return _state


func boat_node() -> Node3D:
	return _boat


func berth() -> Vector3:
	return Vector3(_berth2.x, BOAT_Y, _berth2.y)


func debug_docked() -> void:
	if _boat == null:
		return
	_off = 0.0
	_speed = 0.0
	_boat.visible = true
	_set_state("dwell")
	_place_boat()


## Test hook: her offset from the berth along the pier line (0 = tied up).
func boat_offset() -> float:
	return _off
