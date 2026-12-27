extends Node3D
## The canal cut through the east meadow: a handmade wooden opening bridge,
## the fishing boat that works the canal on the game clock, and the public
## notice board on the far bank. The water cut itself lives in
## Diorama.bare_ground_at; this node owns everything that moves or stands.

const CANAL_X := 7.0
const BRIDGE_Z := -3.6
const BOARD_AT := Vector2(0.4, -9.0)
const BOAT_HOME_Z := 13.0
const BOAT_STOP_Z := -9.0
const CRUISE := 1.7
const BRIDGE_SPEED := 0.8
const ACCEL := 0.55
const LEAF_OPEN := 1.26 # ~72 degrees.
const LEAF_TRAVEL := 2.6 # Seconds for a leaf to swing fully.
const SERVICE_FROM := 10.0
const SERVICE_TO := 17.5
const LEAVE_BOARD_AT := 15.0
const DWELL_LIMIT := 150.0 # Real seconds at the board, whichever comes first.
const HEADING_NORTH := PI # The model's bow faces +Z; PI turns her north.

var _weather: Node
var _boat: Node3D
var _leaf_west: Node3D
var _leaf_east: Node3D
var _state := "moored" # moored, north, dwell, turn, south.
var _state_time := 0.0
var _speed := 0.0
var _yaw := HEADING_NORTH
var _clock := 0.0
var _angle := 0.0
var _want_open := false


func _ready() -> void:
	_weather = get_parent().get("weather")
	_build_bridge()
	_build_boat()
	_build_board()
	_rake_grass()


# ------------------------------------------------------------- the bridge ----

func _mat(color: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _box(parent: Node, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.position = at
	mesh.material_override = mat
	parent.add_child(mesh)
	return mesh


func _build_bridge() -> void:
	var wood := _mat(Color(0.48, 0.34, 0.21))
	var wood_alt := _mat(Color(0.43, 0.30, 0.19))
	var dark := _mat(Color(0.34, 0.24, 0.15))
	var stone := _mat(Color(0.56, 0.56, 0.59), 0.95)
	var iron := _mat(Color(0.28, 0.28, 0.30), 0.55)
	# Stone abutments the leaves hinge on, one per bank.
	for side in [-1.0, 1.0]:
		_box(self, Vector3(1.8, 0.9, 7.6), Vector3(CANAL_X + side * 4.4, -0.33, BRIDGE_Z), stone)
		_box(self, Vector3(1.3, 0.35, 7.2), Vector3(CANAL_X + side * 3.9, 0.1, BRIDGE_Z), stone)
	# The two leaves. Each pivot sits at its bank edge; the west leaf reaches
	# toward +X, the east leaf toward -X, and they meet mid-canal.
	_leaf_west = _make_leaf(1.0, wood, wood_alt, dark, iron)
	_leaf_east = _make_leaf(-1.0, wood, wood_alt, dark, iron)
	_leaf_west.position = Vector3(CANAL_X - 3.8, 0.05, BRIDGE_Z)
	_leaf_east.position = Vector3(CANAL_X + 3.8, 0.05, BRIDGE_Z)
	add_child(_leaf_west)
	add_child(_leaf_east)
	# Corner posts with lanterns, so the crossing reads at dusk.
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.72, 0.35)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.62, 0.25)
	glow.emission_energy_multiplier = 2.2
	for px in [CANAL_X - 4.6, CANAL_X + 4.6]:
		for pz in [BRIDGE_Z - 3.7, BRIDGE_Z + 3.7]:
			var post := Node3D.new()
			post.position = Vector3(px, 0.0, pz)
			add_child(post)
			_box(post, Vector3(0.3, 1.5, 0.3), Vector3(0, 0.75, 0), dark)
			_box(post, Vector3(0.46, 0.14, 0.46), Vector3(0, 1.57, 0), dark)
			_box(post, Vector3(0.22, 0.26, 0.22), Vector3(0, 1.28, 0), glow)


func _make_leaf(dir: float, wood: Material, wood_alt: Material, dark: Material, iron: Material) -> Node3D:
	var leaf := Node3D.new()
	for i in 7:
		var z := -2.85 + i * 0.95
		_box(leaf, Vector3(3.8, 0.16, 0.9), Vector3(dir * 1.9, 0.08, z), wood if i % 2 == 0 else wood_alt)
	for side in [-1.0, 1.0]:
		_box(leaf, Vector3(3.8, 0.22, 0.26), Vector3(dir * 1.9, -0.05, side * 2.6), dark)
		_box(leaf, Vector3(3.8, 0.3, 0.24), Vector3(dir * 1.9, 0.3, side * 3.28), wood)
		var hinge := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.16
		cyl.bottom_radius = 0.16
		cyl.height = 0.5
		hinge.mesh = cyl
		hinge.rotation.x = PI * 0.5
		hinge.position = Vector3(0, 0, side * 2.6)
		hinge.material_override = iron
		leaf.add_child(hinge)
	_box(leaf, Vector3(0.3, 0.26, 6.6), Vector3(dir * 3.68, 0.1, 0), dark)
	var solid := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.8, 0.16, 6.8)
	solid.shape = shape
	solid.position = Vector3(dir * 1.9, 0.02, 0)
	leaf.add_child(solid)
	return leaf


# --------------------------------------------------------------- the boat ----

## Instantiates a GLB under a guaranteed Node3D holder (a model's root is
## not always a Node3D itself). Parsed from raw bytes: inside the shipped
## packs the loader cannot resolve a bare .glb path (no import remap rides
## along), but the bytes read fine — the same reason textures load raw.
func _instance_model(path: String) -> Node3D:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var data := f.get_buffer(f.get_length())
	f = null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(data, "", state) != OK:
		return null
	var scene := doc.generate_scene(state)
	if scene == null:
		return null
	var holder := Node3D.new()
	holder.add_child(scene)
	return holder


func _build_boat() -> void:
	_boat = _instance_model("res://game/world/models/fishing_boat.glb")
	if _boat == null:
		_boat = Node3D.new()
	_boat.position = Vector3(CANAL_X, -0.15, BOAT_HOME_Z)
	add_child(_boat)


func _build_board() -> void:
	var board := _instance_model("res://game/world/models/public-notice-board.glb")
	if board == null:
		return
	var ground := float(get_parent().call("ground_at", BOARD_AT))
	board.position = Vector3(BOARD_AT.x, ground + 1.02, BOARD_AT.y)
	board.rotation.y = -PI * 0.5 # Notices face the landward path.
	add_child(board)


func _rake_grass() -> void:
	# The meadow grass is planted from a painted mask that predates the canal;
	# lift the patches that would root in the cut.
	var grass := get_parent().get_node_or_null("Grass")
	if grass == null:
		return
	var patches: Array = grass.get("_patches")
	for i in range(patches.size() - 1, -1, -1):
		var p := patches[i] as Node3D
		if absf(p.position.x - CANAL_X) < 4.6 and p.position.z > -13.0 and p.position.z < 19.0:
			patches.remove_at(i)
			p.queue_free()


# -------------------------------------------------------------- behaviour ----

func _physics_process(delta: float) -> void:
	if _boat == null or _leaf_west == null or _leaf_east == null:
		return
	_clock += delta
	_state_time += delta
	if _weather == null:
		_weather = get_parent().get("weather")
	var hour := 0.0
	if _weather != null and _weather.has_method("hour"):
		hour = float(_weather.call("hour"))
	var z := _boat.position.z
	var target := 0.0
	match _state:
		"moored":
			if hour >= SERVICE_FROM and hour < SERVICE_TO and _state_time > 2.0:
				_set_state("north")
		"north":
			target = _profile(z, BOAT_STOP_Z, -1.0)
			if z > BOAT_STOP_Z + 0.5:
				_boat.position.z = z - _advance(target, delta)
				z = _boat.position.z
			if absf(z - BOAT_STOP_Z) < 0.6 and _speed < 0.4:
				_boat.position.z = BOAT_STOP_Z
				_set_state("dwell")
		"dwell":
			if hour >= LEAVE_BOARD_AT or _state_time > DWELL_LIMIT:
				_set_state("turn")
		"turn":
			if absf(wrapf(_yaw - (HEADING_NORTH + PI), -PI, PI)) < 0.06:
				_set_state("south")
		"south":
			target = _profile(z, BOAT_HOME_Z, 1.0)
			if z < BOAT_HOME_Z - 0.5:
				_boat.position.z = z + _advance(target, delta)
				z = _boat.position.z
			if absf(z - BOAT_HOME_Z) < 0.6 and _speed < 0.4:
				_boat.position.z = BOAT_HOME_Z
				_set_state("moored")
	_want_open = (_state == "north" and z < BRIDGE_Z + 9.5 and z > BRIDGE_Z - 5.5) or \
		(_state == "south" and z > BRIDGE_Z - 9.5 and z < BRIDGE_Z + 5.5)
	var goal := LEAF_OPEN if _want_open else 0.0
	_angle = move_toward(_angle, goal, delta * LEAF_OPEN / LEAF_TRAVEL)
	_leaf_west.rotation.z = _angle
	_leaf_east.rotation.z = -_angle
	# Ease the heading toward the leg's direction (this is also the turning
	# manoeuvre at the board: she swings round while holding station).
	var heading := HEADING_NORTH + (PI if _state == "south" or _state == "turn" else 0.0)
	if _state == "dwell":
		heading = _yaw
	var turn := clampf(wrapf(heading - _yaw, -PI, PI), -delta * 0.55, delta * 0.55)
	_yaw += turn
	# Bobbing: harbour swell, a touch livelier while under way.
	var sway := 0.05 + _speed * 0.02
	_boat.position = Vector3(CANAL_X + 0.06 * sin(_clock * 0.7), -0.15 + sway * sin(_clock * 1.35 + 1.0), _boat.position.z)
	_boat.rotation = Vector3(0.016 * sin(_clock * 1.05) + _speed * 0.012, _yaw, 0.02 * sin(_clock * 0.85 + 0.6))


func _advance(target: float, delta: float) -> float:
	_speed = move_toward(_speed, target, ACCEL * delta)
	return _speed * delta


## Gentle arrival profile: full pace on the long water, slowing for the
## bridge and easing right down onto the mooring or the board stop.
func _profile(z: float, dest: float, dir: float) -> float:
	var dist := absf(z - dest)
	var target := minf(CRUISE, 0.22 + dist * 0.2)
	var to_bridge := (BRIDGE_Z - z) * dir
	if to_bridge > -1.5 and to_bridge < 8.0:
		target = minf(target, BRIDGE_SPEED)
	return target


func _set_state(state: String) -> void:
	_state = state
	_state_time = 0.0
	if state == "dwell" or state == "moored":
		_speed = 0.0


# ------------------------------------------------------------ review hooks ----

func boat_state() -> String:
	return _state


func boat_node() -> Node3D:
	return _boat


func bridge_angle() -> float:
	return _angle


func debug_place_boat(z: float, state: String) -> void:
	if _boat == null:
		return
	_boat.position = Vector3(CANAL_X, -0.15, z)
	_state = state
	_state_time = 0.0
	_speed = 0.8
	_yaw = HEADING_NORTH + (PI if state == "south" else 0.0)
