extends Node3D
## The little ferry and her pier on the west beach by Toko Lavender,
## built from the harbour kit already in the packs (the fishing boat and
## the shophouse crates/barrels). Twice a day, morning and late afternoon
## by the game clock, she sails in from the far sea, ties up along the
## pier end, waits, and leaves again. The deck is one gentle ramp from
## the sand, so Zhao walks out to the end dry-shod; there is no jump to
## make. The lane along the flat field behind the shop leads here.

const WEATHER_SCRIPT := preload("res://game/world/Weather.gd")
const PIER_Z := 28.0
const DECK_X0 := -114.0 # Shore end of the ramp, on the sand.
const DECK_X1 := -163.0 # Sea end, out where the beach falls to the sea.
const DECK_Y0 := 0.10
const DECK_Y1 := 0.55
const DECK_W := 3.2
const BERTH_X := -168.0
const BERTH_Z := 31.6
const SEA_X := -320.0
const CRUISE := 3.4
const ACCEL := 0.6
const BOAT_Y := -0.15
# [sails in from this hour, leaves again at this hour], game clock.
const WINDOWS: Array = [[7.67, 9.5], [15.67, 17.5]]

var _world: Node3D = null
var _boat: Node3D = null
var _weather: Node = null
var _state := "away" # away, sail_in, dwell, sail_out
var _state_time := 0.0
var _speed := 0.0
var _clock := 0.0
var _x := SEA_X
var _yaw := -PI * 0.5 # Bow (+Z local) east, toward the pier, while arriving.


func build(world: Node3D) -> void:
	_world = world
	name = "ShopShip"
	_build_pier()
	_build_boat()


func _piece(path: String, pos: Vector3, rot_y: float = 0.0) -> Node3D:
	var node: Node3D = _world.call("_load_model", path) as Node3D
	if node == null:
		push_error("ShopShip piece missing: " + path)
		return null
	node.position = pos
	node.rotation.y = rot_y
	add_child(node)
	return node


func _deck_y(x: float) -> float:
	var t := clampf((x - DECK_X0) / (DECK_X1 - DECK_X0), 0.0, 1.0)
	return lerpf(DECK_Y0, DECK_Y1, t)


func _build_pier() -> void:
	var slope := -atan2(DECK_Y1 - DECK_Y0, DECK_X0 - DECK_X1)
	# Wooden deck tiles following the one gentle ramp.
	var tiles := int(ceil((DECK_X0 - DECK_X1) / 1.9))
	for i in tiles:
		var t := (float(i) + 0.5) / float(tiles)
		var x := lerpf(DECK_X0, DECK_X1, t)
		var tile := _piece("kitmodels/shop_floor_wooddark.glb", Vector3(x, _deck_y(x) - 0.05, PIER_Z))
		if tile != null:
			tile.scale = Vector3(1.0, 1.0, 1.6)
			tile.rotation.z = slope
	# Round support posts marching into the water.
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.34, 0.25, 0.18)
	post_mat.roughness = 0.9
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.09
	post_mesh.bottom_radius = 0.11
	post_mesh.radial_segments = 10
	var post_count := int(ceil((DECK_X0 - DECK_X1) / 4.5)) + 1
	for i in post_count:
		var x := lerpf(DECK_X0 + 0.4, DECK_X1 - 0.4, float(i) / float(post_count - 1))
		for side in [-1.35, 1.35]:
			var post := MeshInstance3D.new()
			post.name = "PierPost"
			post.mesh = post_mesh
			post.material_override = post_mat
			var top := _deck_y(x) - 0.12
			post.scale = Vector3(1.0, top + 1.9, 1.0)
			post.position = Vector3(x, (top - 1.9) * 0.5, PIER_Z + side)
			add_child(post)
	# Edge beams under the deck lip.
	for side in [-1.5, 1.5]:
		var beam := MeshInstance3D.new()
		beam.name = "PierBeam"
		var bm := BoxMesh.new()
		bm.size = Vector3(DECK_X0 - DECK_X1 + 0.6, 0.18, 0.16)
		beam.mesh = bm
		beam.material_override = post_mat
		beam.position = Vector3((DECK_X0 + DECK_X1) * 0.5, _deck_y((DECK_X0 + DECK_X1) * 0.5) - 0.16, PIER_Z + side)
		beam.rotation.z = slope
		add_child(beam)
	# One sloped slab does the walking surface's collision.
	var body := StaticBody3D.new()
	body.name = "PierCollision"
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(DECK_X0 - DECK_X1 + 0.8, 0.2, DECK_W)
	shape.shape = slab
	shape.position = Vector3((DECK_X0 + DECK_X1) * 0.5, _deck_y((DECK_X0 + DECK_X1) * 0.5) - 0.14, PIER_Z)
	shape.rotation.z = slope
	body.add_child(shape)
	add_child(body)
	# Crates and a barrel waiting by the shore end, off the lane.
	for spec in [["shophouse/crate_wooden.glb", Vector3(-114.6, 0.0, PIER_Z - 2.4), 0.4],
			["shophouse/barrel.glb", Vector3(-115.0, 0.0, PIER_Z + 2.3), 0.0],
			["shophouse/crate_wooden.glb", Vector3(-115.6, 0.0, PIER_Z + 2.2), 1.1]]:
		var at := Vector2(spec[1].x, spec[1].z)
		var y := float(_world.call("ground_at", at))
		_piece(spec[0], Vector3(spec[1].x, y + 0.02, spec[1].z), spec[2])
	# Lantern posts at the sea end, lit like the shop's lamps.
	for side in [-1.45, 1.45]:
		var base := Vector3(DECK_X1 + 0.3, _deck_y(DECK_X1), PIER_Z + side)
		var post := MeshInstance3D.new()
		post.name = "PierLanternPost"
		var pm := CylinderMesh.new()
		pm.top_radius = 0.05
		pm.bottom_radius = 0.07
		pm.height = 1.7
		pm.radial_segments = 8
		post.mesh = pm
		post.material_override = post_mat
		post.position = base + Vector3(0, 0.85, 0)
		add_child(post)
		var omni := OmniLight3D.new()
		omni.name = "PierLamp"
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
		_boat.position = Vector3(_x, BOAT_Y, BERTH_Z)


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
	if _boat == null:
		return
	_clock += delta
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
				_x = SEA_X
				_boat.visible = true
				_set_state("sail_in")
		"sail_in":
			var dist := BERTH_X - _x
			var target := minf(CRUISE, 0.3 + dist * 0.05)
			_speed = move_toward(_speed, target, ACCEL * delta)
			_x += _speed * delta
			if dist < 0.6 and _speed < 0.55:
				_x = BERTH_X
				_set_state("dwell")
			elif win.is_empty():
				_set_state("sail_out")
		"dwell":
			_speed = 0.0
			if win.is_empty() or hour >= float(win[1]):
				_set_state("sail_out")
		"sail_out":
			_speed = move_toward(_speed, CRUISE, ACCEL * delta)
			_x -= _speed * delta
			if _x <= SEA_X + 0.01:
				_x = SEA_X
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
	return Vector3(BERTH_X, BOAT_Y, BERTH_Z)


func debug_docked() -> void:
	if _boat == null:
		return
	_x = BERTH_X
	_speed = 0.0
	_boat.visible = true
	_set_state("dwell")
	_place_boat()
