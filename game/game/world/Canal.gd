extends Node3D
## The west waterway: a straight cut from the far sea to the far sea that
## the fishing boat works on the game clock, stopping at the notice board
## set inland from the cut. The water cut itself lives in
## Diorama.bare_ground_at; this node owns the boat and the board. (The
## earlier east canal and its bridge were removed at the owner's word.)

const LINE_A := Vector2(-166.9, -76.9) # Far end, north-west sea.
const LINE_B := Vector2(-30.1, 76.9) # Far end, south sea.
const STOP_T := 0.565 # Where she stops for the board, along the line.
const BOARD_OFF := 21.0 # Metres inland (east) from the stop point.
const CRUISE := 2.4
const ACCEL := 0.5
const SERVICE_FROM := 10.0
const SERVICE_TO := 17.5
const LEAVE_BOARD_AT := 15.0
const DWELL_LIMIT := 150.0 # Real seconds at the board, whichever comes first.

var _weather: Node
var _boat: Node3D
var _board: Node3D
var _state := "away" # away, sail_in, dwell, sail_out, gone.
var _state_time := 0.0
var _speed := 0.0
var _t := 1.0 # Position along LINE_A -> LINE_B (1 = south far sea).
var _clock := 0.0
var _yaw := 0.0
var _len := 1.0


func _ready() -> void:
	_weather = get_parent().get("weather")
	var ab := LINE_B - LINE_A
	_len = ab.length()
	var dir := ab / _len # South-east along the line.
	var perp := Vector3(dir.y, 0.0, -dir.x) # East, inland side.
	_yaw = atan2(-dir.x, -dir.y) # Bow (+Z local) toward LINE_A.
	_build_boat()
	_build_board(perp)
	_rake_grass()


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
	_boat.visible = false
	_place_boat()
	add_child(_boat)


func _place_boat() -> void:
	var p := LINE_A.lerp(LINE_B, _t)
	_boat.position = Vector3(p.x, -0.15, p.y)


# --------------------------------------------------------------- the board ----

func _build_board(perp: Vector3) -> void:
	_board = _instance_model("res://game/world/models/public-notice-board.glb")
	if _board == null:
		return
	_fix_vertex_colors(_board)
	var stop := LINE_A.lerp(LINE_B, STOP_T)
	var at := Vector2(stop.x, stop.y) + Vector2(perp.x, perp.z) * BOARD_OFF
	var ground := float(get_parent().call("ground_at", at))
	_board.position = Vector3(at.x, ground + 1.02, at.y)
	_board.rotation.y = atan2(perp.x, perp.z)
	add_child(_board)


## The board's colours live in its vertex colours; the generated materials
## leave them unapplied and she renders plain white. Turn them on.
func _fix_vertex_colors(root: Node) -> void:
	var stack: Array = [root]
	while not stack.is_empty():
		var n := stack.pop_back() as Node
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				for s in mi.mesh.get_surface_count():
					var arrays := mi.mesh.surface_get_arrays(s)
					var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays.size() > Mesh.ARRAY_COLOR else PackedColorArray()
					if colors.is_empty():
						continue
					var mat := mi.get_active_material(s) as BaseMaterial3D
					if mat == null:
						continue
					var dup := mat.duplicate() as BaseMaterial3D
					dup.vertex_color_use_as_albedo = true
					dup.albedo_color = Color.WHITE
					mi.set_surface_override_material(s, dup)
		for c in n.get_children():
			stack.append(c)


func _rake_grass() -> void:
	# The meadow grass is planted from a painted mask that predates the cut;
	# lift the patches that would root in the waterway.
	var grass := get_parent().get_node_or_null("Grass")
	if grass == null:
		return
	var patches: Array = grass.get("_patches")
	var ab := LINE_B - LINE_A
	for i in range(patches.size() - 1, -1, -1):
		var p := patches[i] as Node3D
		var at := Vector2(p.position.x, p.position.z)
		var t: float = clampf((at - LINE_A).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if (at - (LINE_A + ab * t)).length() < 5.2:
			patches.remove_at(i)
			p.queue_free()


# -------------------------------------------------------------- behaviour ----

func _physics_process(delta: float) -> void:
	if _boat == null:
		return
	_clock += delta
	_state_time += delta
	if _weather == null:
		_weather = get_parent().get("weather")
	var hour := 0.0
	if _weather != null and _weather.has_method("hour"):
		hour = float(_weather.call("hour"))
	var target := 0.0
	match _state:
		"away":
			if hour >= SERVICE_FROM and hour < SERVICE_TO and _state_time > 1.0:
				_t = 1.0
				_boat.visible = true
				_set_state("sail_in")
		"sail_in":
			var dist := absf(_t - STOP_T) * _len
			target = minf(CRUISE, 0.25 + dist * 0.16)
			if _t > STOP_T:
				_t = maxf(STOP_T, _t - _advance(target, delta) / _len)
			if absf(_t - STOP_T) * _len < 0.5 and _speed < 0.45:
				_t = STOP_T
				_set_state("dwell")
		"dwell":
			if hour >= LEAVE_BOARD_AT or _state_time > DWELL_LIMIT:
				_set_state("sail_out")
		"sail_out":
			target = CRUISE
			_t = maxf(0.0, _t - _advance(target, delta) / _len)
			if _t <= 0.001:
				_t = 0.0
				_boat.visible = false
				_set_state("gone")
		"gone":
			if hour < SERVICE_FROM:
				_t = 1.0
				_set_state("away")
	_place_boat()
	# Bobbing: harbour swell, a touch livelier while under way.
	var sway := 0.05 + _speed * 0.02
	_boat.position.y = -0.15 + sway * sin(_clock * 1.35 + 1.0)
	_boat.rotation = Vector3(0.016 * sin(_clock * 1.05) + _speed * 0.012, _yaw, 0.02 * sin(_clock * 0.85 + 0.6))


func _advance(target: float, delta: float) -> float:
	_speed = move_toward(_speed, target, ACCEL * delta)
	return _speed * delta


func _set_state(state: String) -> void:
	_state = state
	_state_time = 0.0
	if state == "dwell":
		_speed = 0.0


# ------------------------------------------------------------ review hooks ----

func boat_state() -> String:
	return _state


func boat_node() -> Node3D:
	return _boat


func board_node() -> Node3D:
	return _board


func debug_place_boat(t: float, state: String) -> void:
	if _boat == null:
		return
	_t = clampf(t, 0.0, 1.0)
	_state = state
	_state_time = 0.0
	_speed = 1.2
	_boat.visible = state != "away" and state != "gone"
	_place_boat()
