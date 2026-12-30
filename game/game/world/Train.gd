extends Node3D
## The train on the loop (Railway.gd): it waits at a platform with open doors.
## Zhao walks in herself through the open door (no boarding button): the
## doorway is a real gap in the coach wall collision, with a ramp at the
## sill. While she is walking inside, "Jalan"/"Duduk"/"Keluar" are offered;
## "Duduk" mounts her on the bench, "Jalan" drives, "Keluar" steps back out
## to the platform. No drive button from outside.

const RailLine = preload("res://game/world/RailLine.gd")
const SOUND_DIR := "res://game/world/railway/sound/"
const RAIL := 0.435 # Top of the rails above the ground (added to lowered track_y_at(s)).
const WHEELS_APART := {"Loco": 2.8, "Tender": 1.7, "Coach": 2.6} # Half the distance of the points held to the line.
const AHEAD := {"Loco": 13.45, "Tender": 6.85, "Coach": 0.0, "Coach2": -8.45} # Middle of each from the first wagon's.
const NOSE := 18.3 # The front of the engine from there,
const TAIL := 47.0 # and the length of the water behind it that is stirred up.
const DOOR_SHUT := 0.47 # Middle of a leaf from the middle of the doorway, shut
const DOOR_WIDE := 1.33 # and slid open.
const LEAF_X := 1.075
# Metres a second, and seconds to reach that and to stop from it. The way home
# around the island is longer and a little faster.
const OUT := {"speed": 12.5, "start": 10.0, "stop": 9.0}
const HOME := {"speed": 15.0, "start": 12.0, "stop": 10.0}
const FETCH := 120.0 # Metres before the platform where an empty train appears.
const UNSEEN := 105.0 # Metres from her at which it may leave one place for another.
const SHUTTING := 3.3 # Doors, then the whistle or bell,
const CALL := 1.9 # then the wheels.
const OPENING := 2.5
const WALK_HX := 1.10 # Half width of the coach interior she can walk in.
const WALK_HZ := 3.30 # Half length of the coach interior.
const DOOR_HALF := 0.80 # Half width of the open doorway gap in the wall.
const WALK_LAYER := 9 # Terrain + solid bits, like the station's own shapes.
const ANNOUNCE_COUNT := 6 # Voice versions of the station announcement (pemberhentian-v1..v6).
const ANNOUNCE_LEAD := 13.0 # Seconds before the stop at which it starts, so it ends as she arrives.
const ANNOUNCE_DB := 2.0

# Carriage interior geometry (measured from train.glb CoachInside)
const COACH_FLOOR_Y := 0.60
const COACH_BENCH_Y := 1.04
const STANDING_SPOT := Vector3(0.06, COACH_FLOOR_Y, 1.24)
const SEATED_SPOT := Vector3(-0.36, COACH_FLOOR_Y, 1.22)
const EYE_STANDING := Vector3(0.42, 1.94, 2.48)
const EYE_SEATED := Vector3(0.44, 1.72, 2.18)
const LOOK_STANDING := Vector3(-0.08, 1.24, 1.18)
const LOOK_SEATED := Vector3(-0.38, 1.20, 1.15)

enum {OPEN, SHUT, CALLING, RUNNING, ARRIVED}

var state := OPEN
var s := 0.0 # Metres along the line of the first wagon's middle.
var speed := 0.0
var rider: Node3D
var walker: Node3D # Zhao walking inside the stopped coach, not yet mounted.
var seated := false # True only when Zhao chooses "Duduk" inside the train.
var stop_index := 0 # Platform it stands at, or heads for while running: 0 first, 1 far.
var eye: Camera3D
var door := 1.0 # 1 is open.
var ride_time := 0.0 # Seconds of the last run, for tests.
var _world: Node3D
var _line: RefCounted
var _railway: Node3D
var _clock := 0.0
var _run := {}
var _cars := {}
var _wheels: Array[Array] = [] # Node, radius, its place on the car.
var _leaves: Array[Array] = [] # Node, side, direction it slides.
var _walk_body: StaticBody3D # Floor, walls and ramp she walks in on.
var _door_walls: Array[CollisionShape3D] = [] # Platform-side wall segments at the door.
var _far_wall: CollisionShape3D
var _ramp_shape: CollisionShape3D
var _look := Vector2.ZERO
var _eye_base := EYE_STANDING
var _curtain: ColorRect
var _busy := false # The screen is dark for a moment.
var _wake: MeshInstance3D
var _ribbon := ImmediateMesh.new()
var _smoke: CPUParticles3D
var _sounds := {}
var _announce_player: AudioStreamPlayer
var _announce_streams: Array = []
var _announce_last := -1
# Mobile frame-cost guards: skip redundant transforms, wake rebuilds and audio
# parameter writes when the train is parked or has barely moved.
var _placed_s := -1.0
var _placed_door := -1.0
var _placed_state := -1
var _stirred_s := -10000.0
var _stirred_strength := -1.0
var _sound_frame := 0
var _pitch_cache := {} # Quantised track pitch; avoids rebuilding Basis every frame.

func build(world: Node3D, line: RefCounted, model: Node3D, railway: Node3D = null) -> void:
	name = "Train"
	_world = world
	_line = line
	_railway = railway
	var looks := {}
	for look: Array in [["TrainPaint", "train"], ["TrainInside", "train_inside"], ["TrainGlass", "train_glass"]]:
		var paint := ShaderMaterial.new()
		paint.shader = load("res://game/world/%s.gdshader" % look[1])
		if look[1] == "train":
			paint.set_shader_parameter("noise_tex", world.WorldArtwork.tex(world.TEX_DIR + "noise.png"))
		looks[look[0]] = paint
	for car: String in AHEAD:
		var kind := car.trim_suffix("2")
		var node := Node3D.new()
		node.name = car
		add_child(node)
		_cars[car] = node
		for part: MeshInstance3D in model.find_children(kind + "*", "MeshInstance3D", true, false):
			_put(node, part, looks, part.transform)
		if kind != "Coach":
			continue
		for side: float in [-1.0, 1.0]:
			for way: float in [-1.0, 1.0]:
				var leaf := Node3D.new()
				leaf.name = "Leaf%d%d" % [int(side > 0.0), int(way > 0.0)]
				node.add_child(leaf)
				for part: String in ["Leaf", "LeafGlass"]:
					_put(leaf, model.find_child(part, true, false) as MeshInstance3D, looks, Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3.ZERO))
				_leaves.append([leaf, side, way])
	eye = Camera3D.new()
	eye.name = "WindowSeat"
	eye.near = 0.05
	eye.far = 460.0
	eye.fov = 62.0
	eye.position = EYE_STANDING
	(_cars.Coach as Node3D).add_child(eye)
	_build_walkway()
	_build_wake(world)
	_build_smoke(world)
	_build_curtain()
	for file: String in ["rails", "wind", "brakes", "whistle", "bell", "door_open", "door_close"]:
		var bytes := FileAccess.get_file_as_bytes(SOUND_DIR + file + ".ogg")
		if bytes.is_empty():
			push_error("Missing train sound: " + file)
			continue
		var player := AudioStreamPlayer.new()
		player.name = "Sound_" + file
		player.stream = AudioStreamOggVorbis.load_from_buffer(bytes)
		(player.stream as AudioStreamOggVorbis).loop = file in ["rails", "wind"]
		add_child(player)
		_sounds[file] = player
	# The station announcement versions. The ting-tong chime is already inside each
	# file. Ogg Vorbis, because Godot cannot decode Opus.
	for i in ANNOUNCE_COUNT:
		var bytes := FileAccess.get_file_as_bytes(SOUND_DIR + "pemberhentian-v%d.ogg" % (i + 1))
		if bytes.is_empty():
			push_error("Missing train announcement: v%d" % (i + 1))
			continue
		var stream := AudioStreamOggVorbis.load_from_buffer(bytes)
		if stream == null:
			push_error("Announcement v%d is not Ogg Vorbis" % (i + 1))
			continue
		_announce_streams.append(stream)
	_announce_player = AudioStreamPlayer.new()
	_announce_player.name = "Sound_pemberhentian"
	_announce_player.volume_db = ANNOUNCE_DB
	add_child(_announce_player)
	_announce_player.finished.connect(_announce_done)
	_place()

## Real collision for walking in: floor slab, wall segments with a gap at the
## open door, end walls and a ramp at the sill from the platform. One body on
## the coach, solid only while the train stands open at a platform; the rest
## of the time it lets the train pass through the world as before.
func _build_walkway() -> void:
	var coach := _cars.Coach as Node3D
	_walk_body = StaticBody3D.new()
	_walk_body.name = "WalkCollision"
	_walk_body.collision_layer = 0
	_walk_body.collision_mask = 0
	coach.add_child(_walk_body)
	_box(Vector3(2.6, 0.12, 6.9), Vector3(0.0, 0.54, 0.0), "Floor")
	_far_wall = _box(Vector3(0.15, 2.0, 6.9), Vector3(0.0, 1.6, 0.0), "WallFar")
	_box(Vector3(2.5, 2.0, 0.15), Vector3(0.0, 1.6, 3.42), "WallEndA")
	_box(Vector3(2.5, 2.0, 0.15), Vector3(0.0, 1.6, -3.42), "WallEndB")
	for sign: float in [-1.0, 1.0]:
		_door_walls.append(_box(Vector3(0.15, 2.0, 2.62), Vector3(0.0, 1.6, sign * 2.11), "WallDoor"))
	_ramp_shape = _box(Vector3(2.2, 0.10, 1.9), Vector3(0.0, 0.50, 0.0), "Ramp")

func _box(size: Vector3, at: Vector3, box_name: String) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.name = box_name
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	_walk_body.add_child(shape)
	return shape

func _put(parent: Node3D, part: MeshInstance3D, looks: Dictionary, at: Transform3D) -> void:
	var copy := MeshInstance3D.new()
	copy.name = part.name
	var body := String(part.name) in ["Loco", "Tender", "Coach"]
	copy.mesh = _world.WorldArtwork.with_far_versions(part.mesh, [0.05, 0.12, 0.25]) if body else part.mesh
	copy.transform = at
	for i in copy.mesh.get_surface_count():
		var paint := copy.mesh.surface_get_material(i)
		if paint != null and looks.has(paint.resource_name):
			copy.mesh.surface_set_material(i, looks[paint.resource_name])
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if body else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if "Inside" in String(part.name) or "Leaf" in String(part.name) or "Glass" in String(part.name) or "Wheels" in String(part.name):
		copy.visibility_range_end = 60.0
	parent.add_child(copy)
	if "Wheels" in String(part.name):
		_wheels.append([copy, maxf(0.1, part.mesh.get_aabb().size.y * 0.5), at.origin])

# ------------------------------------------------------------------- the ride --
## What she can do here now: [label, what to call], for the HUD.
## Outside the train: nothing — she walks in herself through the open door.
## Walking inside (stopped & open): "Jalan", "Duduk" and "Keluar".
## Mounted on the bench: "Jalan", "Berdiri" and "Keluar".
func offers() -> Array:
	if _busy or not is_instance_valid(_world.player):
		return []
	if rider != null:
		if state != OPEN:
			return []
		var sit_label := "Berdiri" if seated else "Duduk"
		return [["Jalan", drive_train], [sit_label, toggle_sit], ["Keluar", get_off]]
	if walker != null and state == OPEN:
		return [["Jalan", _walk_drive], ["Duduk", _walk_sit], ["Keluar", _walk_get_off]]
	return []

## Where she stands on the platform in front of the open door. The first
## choice is right by the door; if anything stands there (a house corner, a
## bench), she is put down a step along or aside instead of inside it, so
## getting off never leaves her wedged between the train and the furniture.
func platform_spot() -> Vector3:
	var base_s: float = stop_at(stop_index)
	var spot := _spot_at(base_s, 2.15)
	if _spot_free(spot):
		return spot
	for along: float in [-1.5, 1.5, -3.0, 3.0]:
		for lat: float in [2.15, 1.95, 2.35]:
			var cand := _spot_at(base_s + along, lat)
			if _spot_free(cand):
				return cand
	return spot

func _spot_at(s: float, lat: float) -> Vector3:
	var track_y: float = float(_railway.track_y_at(s)) if _railway != null else 0.0
	var spot: Vector3 = _line.frame(s, track_y) * Vector3(_side() * lat, 0.66, 0.0)
	spot.y = maxf(spot.y, float(_world.ground_at(Vector2(spot.x, spot.z))) + 0.05)
	return spot

## Whether her capsule fits at `p` without overlapping anything she walks on.
func _spot_free(p: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var player: Node3D = _world.get("player") as Node3D if _world != null else null
	if player == null:
		return true
	var params := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.66
	params.shape = capsule
	params.transform = Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.88, 0.0))
	params.collision_mask = (player as CollisionObject3D).collision_mask
	params.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()

func stop_at(i: int) -> float:
	return float(_line.stops[i])

## Her position in the coach's own frame: x across, z along, y up from the
## coach origin. The doorway is at x = side * LEAF_X, centred on z = 0.
func walker_local(world_pos: Vector3) -> Vector3:
	var coach := _cars.Coach as Node3D
	return coach.global_transform.affine_inverse() * world_pos

## She has walked through the open door into the coach (or back out of it):
## keep the walking-aboard state and her flag in step. The wall collision
## keeps her to the doorway, so this only fires on a real walk in/out.
func _track_walker() -> void:
	if rider != null or not is_instance_valid(_world.player):
		return
	var player: Node3D = _world.player
	var aboard_now := false
	if state == OPEN and door > 0.8:
		var lp := walker_local(player.global_position)
		aboard_now = absf(lp.x) <= WALK_HX + 0.12 and absf(lp.z) <= WALK_HZ + 0.1 and lp.y > -0.4 and lp.y < 2.4
	if aboard_now and walker == null:
		walker = player
		player.set("train_walk", self)
	elif not aboard_now and walker != null:
		_end_walk()

func _end_walk() -> void:
	if walker != null and is_instance_valid(walker) and walker.get("train_walk") == self:
		walker.set("train_walk", null)
	walker = null

## From walking inside: sit on the bench (mounts her, interior camera).
func _walk_sit() -> void:
	if walker == null or rider != null or state != OPEN or _busy:
		return
	var player := walker
	_end_walk()
	rider = player
	player.call("enter_train", self)
	sit_down()

## From walking inside: sit, then shut the doors and run.
func _walk_drive() -> void:
	if walker == null or rider != null or state != OPEN:
		return
	_walk_sit()
	if rider != null:
		drive_train()

## From walking inside: step back out to the platform behind the curtain.
func _walk_get_off() -> void:
	if walker == null or state != OPEN or _busy:
		return
	var player := walker
	_behind_curtain(func() -> void:
		if is_instance_valid(player):
			if player.get("train_walk") == self:
				player.set("train_walk", null)
			walker = null
			player.global_position = platform_spot()
			player.set("velocity", Vector3.ZERO)
			player.call("set_move_input", Vector2.ZERO)
	)

func _mount_rider_visual(as_seated: bool) -> void:
	if not is_instance_valid(rider):
		return
	var coach := _cars.Coach as Node3D
	var vis: Node3D = rider.get("_visual")
	if vis == null:
		return
	if vis.get_parent() != coach:
		vis.reparent(coach, false)
	vis.visible = true
	vis.rotation = Vector3.ZERO
	var zhao: Node3D = rider.get("_zhao")
	var vis_wrapper: Node3D = rider.get("_visual")
	var zhao_node := vis_wrapper.get_node_or_null("ZhaoVisual") if vis_wrapper != null else null
	if zhao != null:
		zhao.set("exploring", true)
		zhao.call("set_pose_mode", "sit" if as_seated else "none")
	if as_seated:
		var sit_hip := 0.44
		if zhao != null and zhao.has_method("sitting_hip_above_origin"):
			sit_hip = float(zhao.call("sitting_hip_above_origin"))
		# Place Zhao's hips cleanly onto the wooden bench cushion (Y = COACH_BENCH_Y = 1.04)
		vis.position = Vector3(SEATED_SPOT.x, COACH_BENCH_Y - sit_hip, SEATED_SPOT.z)
		vis.rotation.y = PI * 0.5 - 0.18
	else:
		vis.position = STANDING_SPOT
		vis.rotation.y = PI - 0.42
	if zhao_node != null:
		zhao_node.visible = true

## Called ONLY from inside the train: toggles between "Duduk" (seated on bench) and "Berdiri".
func toggle_sit() -> void:
	if rider == null or state != OPEN:
		return
	if seated:
		stand_up()
	else:
		sit_down()

func sit_down() -> void:
	if rider == null or state != OPEN:
		return
	seated = true
	if eye != null and is_instance_valid(eye):
		eye.make_current()
	_look = Vector2.ZERO
	_mount_rider_visual(true)
	_update_interior_camera(1.0)
	_aim()

func stand_up() -> void:
	if rider == null or state != OPEN:
		return
	seated = false
	_look = Vector2.ZERO
	_dismount_to_walk()

## Off the bench and back on her feet inside the coach: her own camera and
## legs again, so she can walk out of the door herself.
func _dismount_to_walk() -> void:
	var player := rider
	rider = null
	if not is_instance_valid(player):
		return
	var vis: Node3D = player.get("_visual")
	if vis != null:
		var zhao: Node3D = player.get("_zhao")
		if zhao != null:
			zhao.call("set_pose_mode", "none")
		if vis.get_parent() != player:
			vis.reparent(player, false)
		vis.position = Vector3.ZERO
		vis.rotation = Vector3(0.0, PI, 0.0)
		vis.visible = true
	var coach := _cars.Coach as Node3D
	var at: Vector3 = coach.global_transform * STANDING_SPOT
	var out: Vector3 = coach.global_transform.basis.x * _side()
	player.call("leave_train", at, atan2(-out.x, -out.z))
	walker = player
	player.set("train_walk", self)

## Called ONLY from inside the train ("Jalan"): seats Zhao comfortably if needed, closes doors, and runs the train.
func drive_train() -> void:
	if rider == null or state != OPEN:
		return
	if not seated:
		sit_down()
	_shut_doors()

## Legacy alias kept clean for any caller; only operates when rider is already inside.
func ride_on() -> void:
	drive_train()

func get_off() -> void:
	if rider == null or state != OPEN or _busy:
		return
	_behind_curtain(func() -> void:
		if rider != null:
			let_go(platform_spot()))

## She leaves the wagon, at this place; also when the full map teleports her.
func let_go(at: Vector3) -> void:
	var player := rider
	rider = null
	seated = false
	_end_walk()
	_busy = false
	if _announce_player != null and _announce_player.playing:
		_announce_player.stop()
		_duck_music(false)
	if _curtain != null:
		_curtain.visible = false
		_curtain.color.a = 0.0
	if is_instance_valid(player):
		var vis: Node3D = player.get("_visual")
		if vis != null:
			var zhao: Node3D = player.get("_zhao")
			if zhao != null:
				zhao.call("set_pose_mode", "none")
			if vis.get_parent() != player:
				vis.reparent(player, false)
			vis.position = Vector3.ZERO
			vis.rotation = Vector3(0.0, PI, 0.0)
			vis.visible = true
		var track_y_here: float = float(_railway.track_y_at(s)) if _railway != null else 0.0
		var out: Vector3 = _line.frame(s, track_y_here).basis.x * _side()
		player.call("leave_train", at, atan2(-out.x, -out.z))

func look(moved: Vector2) -> void:
	_look.x = wrapf(_look.x - moved.x * 0.004, -PI, PI)
	_look.y = clampf(_look.y - moved.y * 0.003, -0.52, 0.42)
	_aim()

func _update_interior_camera(blend: float) -> void:
	var target_eye := EYE_SEATED if seated else EYE_STANDING
	_eye_base = _eye_base.lerp(target_eye, blend)
	eye.position = _eye_base

func _aim() -> void:
	var target := LOOK_SEATED if seated else LOOK_STANDING
	var base_dir := (target - _eye_base).normalized()
	var yaw0 := atan2(-base_dir.x, -base_dir.z)
	var pitch0 := asin(clampf(base_dir.y, -0.95, 0.95))
	eye.rotation = Vector3(clampf(pitch0 + _look.y, -0.55, 0.45), yaw0 + _look.x, 0.0)

# The platform side at each stop: south at the first, east (inland) at the
# far island's west beach.
func _side() -> float:
	return [-1.0, 1.0][stop_index]

func _shut_doors() -> void:
	state = SHUT
	_clock = 0.0
	_play("door_close", 7.0, 2.35) # Its thud comes as the leaves meet.

func _start_run(from: float, to: float, plan: Dictionary, already := false) -> void:
	var start: float = 0.0 if already else plan.start
	var middle: float = to - from - plan.speed * (start + plan.stop) * 0.5
	_run = {"from": from, "to": to, "speed": plan.speed, "start": start, "stop": plan.stop, "cruise": middle / plan.speed}
	ride_time = start + plan.stop + middle / plan.speed
	state = RUNNING
	_clock = 0.0

# Speed swells and fades along a smooth curve, so the place is known exactly at
# every moment and the wagon's door stops at the platform's gate.
func _follow_plan() -> void:
	var v: float = _run.speed
	var left := ride_time - _clock
	if left <= 0.0:
		s = _run.to
		speed = 0.0
	elif left < _run.stop:
		var r: float = left / _run.stop
		s = _run.to - v * _run.stop * (r * r * r - 0.5 * r * r * r * r)
		speed = v * smoothstep(0.0, 1.0, r)
	elif _clock < _run.start:
		var u: float = _clock / _run.start
		s = _run.from + v * _run.start * (u * u * u - 0.5 * u * u * u * u)
		speed = v * smoothstep(0.0, 1.0, u)
	else:
		s = _run.from + v * (_run.start * 0.5 + _clock - _run.start)
		speed = v

func _process(delta: float) -> void:
	if _line == null:
		return
	_clock += delta
	match state:
		SHUT:
			door = 1.0 - smoothstep(0.35, 2.75, _clock)
			if _clock >= SHUTTING:
				state = CALLING
				_clock = 0.0
				if stop_index != 0:
					_play("bell", 1.0)
				else:
					_play("whistle", -7.0)
		CALLING:
			if _clock >= CALL:
				var next: int = (stop_index + 1) % _line.stops.size()
				var to_s: float = _line.length if next == 0 else float(_line.stops[next])
				_start_run(float(_line.stops[stop_index]), to_s, HOME if next == 0 else OUT)
				stop_index = next
		RUNNING:
			var braking: bool = ride_time - _clock < float(_run.stop) - 0.8
			_follow_plan()
			if braking and not _run.has("braked"):
				_run["braked"] = true
				_play("brakes", -9.0)
			# As the station nears, the announcement speaks — only with a rider aboard.
			if rider != null and speed > 1.0 and not _run.has("announced") and ride_time - _clock <= ANNOUNCE_LEAD:
				_run["announced"] = true
				_announce()
			if speed <= 0.0:
				s = float(_line.stops[stop_index])
				state = ARRIVED
				_clock = 0.0
				_play("door_open", 3.0, 0.35)
		ARRIVED:
			door = smoothstep(0.55, 2.1, _clock)
			if _clock >= OPENING:
				state = OPEN
	if rider != null:
		_update_interior_camera(minf(1.0, delta * 4.0))
		_aim()
	_fetch()
	_place()
	_carry()
	_track_walker()
	_sound(delta)

# When the far island is closed the train runs one short loop from the first
# platform and back. If an empty train is parked out of sight away from the
# platform, park it back at the platform instead of running a fetch leg.
func _fetch() -> void:
	if RailLine.FAR_ACCESS_OPEN:
		var player: Node3D = _world.player
		if rider != null or walker != null or _busy or not is_instance_valid(player):
			return
		var island: int = int(_world.island_index_at(Vector2(player.global_position.x, player.global_position.z)))
		var goal_stop: int = [0, 1][island]
		var away: Vector2 = _line.at(s) - Vector2(player.global_position.x, player.global_position.z)
		if goal_stop == stop_index or away.length() < UNSEEN:
			return
		var goal: float = float(_line.stops[goal_stop])
		if goal_stop < stop_index:
			goal += _line.length
		var plan := HOME if goal_stop == 0 else OUT
		stop_index = goal_stop
		door = 0.0
		_start_run(goal - FETCH, goal, plan, true)
		return
	if rider != null or walker != null or _busy or state != OPEN or stop_index != 0:
		return
	var watcher: Node3D = _world.player
	if not is_instance_valid(watcher):
		return
	var dist: float = _line.at(s).distance_to(Vector2(watcher.global_position.x, watcher.global_position.z))
	if dist > UNSEEN:
		s = 0.0
		_placed_s = -1.0

func _track_pitch(middle: float) -> float:
	var key := roundi(middle * 2.0)
	if _pitch_cache.has(key):
		return float(_pitch_cache[key])
	var pitch := 0.0
	if _railway != null:
		var t_xf: Transform3D = _railway.track_transform_at(float(key) * 0.5, 0.0)
		pitch = asin(clampf(t_xf.basis.z.y, -0.35, 0.35))
	if _pitch_cache.size() > 2048:
		_pitch_cache.clear()
	_pitch_cache[key] = pitch
	return pitch

func _place() -> void:
	var smoke_on := speed > 0.5 or state == CALLING
	if _smoke.emitting != smoke_on:
		_smoke.emitting = smoke_on
	# Parked and unchanged: nothing below needs recomputing on mobile.
	if state == OPEN and absf(s - _placed_s) < 0.001 and absf(door - _placed_door) < 0.001 and _placed_state == state:
		return
	_placed_s = s
	_placed_door = door
	_placed_state = state
	var beat: float = s * TAU / 6.8
	var lively := clampf(speed / 9.0, 0.0, 1.0)
	for car: String in _cars:
		var middle: float = s + AHEAD[car]
		var apart: float = WHEELS_APART[car.trim_suffix("2")]
		var front: Vector2 = _line.at(middle + apart)
		var back: Vector2 = _line.at(middle - apart)
		var way := (front - back).normalized()
		var sway: float = sin(beat * 0.5 + AHEAD[car]) * 0.0055 * lively
		var bob: float = RAIL + absf(sin(beat * 0.5 + AHEAD[car])) * 0.006 * lively
		var track_y: float = float(_railway.track_y_at(middle)) if _railway != null else 0.0
		var pitch := _track_pitch(middle)
		var basis := Basis.looking_at(Vector3(way.x, 0.0, way.y)) * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.BACK, sway)
		var node: Node3D = _cars[car]
		node.transform = Transform3D(basis, Vector3((front.x + back.x) * 0.5, track_y + bob, (front.y + back.y) * 0.5))
	for wheel in _wheels:
		(wheel[0] as Node3D).rotation.x = -fmod(s / float(wheel[1]), TAU)
	for leaf in _leaves:
		var open := door if leaf[1] == _side() else 0.0
		(leaf[0] as Node3D).position = Vector3(float(leaf[1]) * LEAF_X, 0.0, float(leaf[2]) * lerpf(DOOR_SHUT, DOOR_WIDE, open))
	if _walk_body != null:
		_walk_body.collision_layer = WALK_LAYER if state == OPEN else 0
	var side := _side()
	if _far_wall != null:
		_far_wall.position.x = -side * 1.18
	for door_wall in _door_walls:
		door_wall.position.x = side * 1.18
	if _ramp_shape != null:
		# Top of the ramp runs from the coach floor (local 0.60) down to the
		# platform deck at its outer edge (local ~0.51): flush at both ends.
		_ramp_shape.position = Vector3(side * 2.2, 0.50, 0.0)
		_ramp_shape.rotation = Vector3(0.0, 0.0, -side * 0.043)
	_stir()

# She is inside the coach: keep her logical world position synced to the carriage.
func _carry() -> void:
	if rider == null:
		return
	if not is_instance_valid(rider):
		rider = null
		seated = false
		return
	rider.global_position = (_cars.Coach as Node3D).global_transform * STANDING_SPOT
	rider.set("velocity", Vector3.ZERO)

# -------------------------------------------------------------- what surrounds it --
func _build_wake(world: Node3D) -> void:
	var foam := ShaderMaterial.new()
	foam.shader = load("res://game/world/train_wake.gdshader")
	foam.set_shader_parameter("noise_tex", world.WorldArtwork.tex(world.TEX_DIR + "noise.png"))
	foam.render_priority = 1
	_wake = MeshInstance3D.new()
	_wake.name = "Wake"
	_wake.mesh = _ribbon
	_wake.material_override = foam
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wake.custom_aabb = AABB(Vector3(-60, -2, -60), Vector3(120, 4, 120))
	add_child(_wake)

# The ribbon of stirred water, laid along the line from the nose backwards.
func _stir() -> void:
	var strength := smoothstep(0.6, 6.5, speed)
	if _railway != null and float(_railway.track_y_at(s)) > 0.4:
		strength = 0.0 # Up on the viaduct the water is far below: no wake.
	_wake.visible = strength > 0.0
	if not _wake.visible:
		_stirred_strength = 0.0
		return
	# Rebuilding an ImmediateMesh and sampling shore_distance 27 times every
	# frame is costly on mobile. 12 segments refreshed every ~1.5 m look the
	# same at speed and cut the work by roughly eight times.
	if absf(s - _stirred_s) < 1.5 and absf(strength - _stirred_strength) < 0.02:
		return
	_stirred_s = s
	_stirred_strength = strength
	_ribbon.clear_surfaces()
	var middle: Vector2 = _line.at(s)
	_wake.position = Vector3(middle.x, _world.SEA_LEVEL + 0.035, middle.y)
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := 12
	for i in steps + 1:
		var behind := -1.5 + (TAIL + 1.5) * i / steps
		var along: float = s + NOSE - behind
		var p: Vector2 = _line.at(along)
		var way: Vector2 = _line.ahead(along)
		var across := Vector2(-way.y, way.x)
		var open: float = smoothstep(0.5, 5.0, float(_world.shore_distance(p)))
		for side: float in [-10.0, 10.0]:
			var q := p + across * side - middle
			_ribbon.surface_set_color(Color(strength * open, 0, 0))
			_ribbon.surface_set_normal(Vector3.UP)
			_ribbon.surface_set_uv(Vector2(side, behind))
			_ribbon.surface_add_vertex(Vector3(q.x, 0.0, q.y))
	_ribbon.surface_end()

func _build_smoke(world: Node3D) -> void:
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 1.5
	var steam := ShaderMaterial.new()
	steam.shader = load("res://game/world/smoke.gdshader")
	steam.set_shader_parameter("noise_tex", world.WorldArtwork.tex(world.TEX_DIR + "noise.png"))
	puff.material = steam
	_smoke = CPUParticles3D.new()
	_smoke.name = "Smoke"
	_smoke.mesh = puff
	_smoke.amount = 14
	_smoke.lifetime = 2.6
	_smoke.local_coords = false
	_smoke.emitting = false
	_smoke.direction = Vector3.UP
	_smoke.spread = 12.0
	_smoke.gravity = Vector3(0.25, 0.35, 0.1)
	_smoke.initial_velocity_min = 1.3
	_smoke.initial_velocity_max = 2.0
	_smoke.scale_amount_min = 0.7
	_smoke.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	_smoke.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	_smoke.color_ramp = fade
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smoke.position = Vector3(0.0, 3.75, _chimney())
	(_cars.Loco as Node3D).add_child(_smoke)

# The top of the engine's chimney, found on its mesh.
func _chimney() -> float:
	var body := (_cars.Loco as Node3D).get_node_or_null("Loco") as MeshInstance3D
	if body == null:
		return -2.6
	var top := -INF
	var at := 0.0
	var count := 0
	for i in body.mesh.get_surface_count():
		for p: Vector3 in body.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			if p.y > top + 0.05:
				top = p.y
				at = 0.0
				count = 0
			if p.y > top - 0.05:
				at += p.z
				count += 1
	return at / maxi(count, 1)

func _build_curtain() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	_curtain = ColorRect.new()
	_curtain.name = "Curtain"
	_curtain.color = Color(0.06, 0.09, 0.08, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.visible = false
	layer.add_child(_curtain)

func _behind_curtain(change: Callable) -> void:
	if _busy:
		return
	_busy = true
	_curtain.visible = true
	var fade := create_tween()
	fade.tween_property(_curtain, "color:a", 1.0, 0.07)
	fade.tween_callback(change)
	fade.tween_interval(0.03)
	fade.tween_property(_curtain, "color:a", 0.0, 0.11)
	fade.tween_callback(func() -> void:
		_curtain.visible = false
		_busy = false)

# ------------------------------------------------------------------------ sound --
# From outside it fades with distance; inside it is all around her.
func _nearness() -> float:
	var camera := get_viewport().get_camera_3d()
	if rider != null or camera == null:
		return 1.0
	var away: float = camera.global_position.distance_to((_cars.Coach as Node3D).global_position)
	return clampf(1.0 / (1.0 + pow(away / 16.0, 2.0)), 0.0, 1.0) * (1.0 - smoothstep(70.0, 110.0, away))

func _play(sound: String, loud: float, from := 0.0) -> void:
	var player: AudioStreamPlayer = _sounds.get(sound)
	if player == null:
		return
	player.set_meta("loud", loud)
	player.volume_db = loud + linear_to_db(maxf(_nearness(), 0.0001))
	player.play(from)

# The station announcement: one of the six voice versions at random, never the
# same one twice in a row. The music ducks while it speaks (Music.gd); the rain
# and the train's own sounds keep playing. Called only from RUNNING with a rider
# aboard, timed to end before the stop, so it is never heard out on the platform.
func _pick_announcement() -> int:
	if _announce_streams.is_empty():
		return -1
	if _announce_streams.size() == 1:
		_announce_last = 0
		return 0
	var pick := randi() % _announce_streams.size()
	while pick == _announce_last:
		pick = randi() % _announce_streams.size()
	_announce_last = pick
	return pick

func _announce() -> void:
	if _announce_player == null:
		return
	var pick := _pick_announcement()
	if pick < 0:
		return
	_duck_music(true)
	_announce_player.stream = _announce_streams[pick]
	_announce_player.play()

func _announce_done() -> void:
	_duck_music(false)

func _duck_music(on: bool) -> void:
	if _world == null:
		return
	var music := _world.get_node_or_null("Music")
	if music != null and music.has_method("set_duck"):
		music.call("set_duck", on)

func _sound(_delta: float) -> void:
	# 20 Hz parameter updates are imperceptible for rolling/wind ambience.
	_sound_frame += 1
	if _sound_frame % 3 != 0:
		return
	var near := _nearness()
	var share := clampf(speed / OUT.speed, 0.0, 1.0)
	var brakes: AudioStreamPlayer = _sounds.get("brakes")
	for sound: String in _sounds:
		var player: AudioStreamPlayer = _sounds[sound]
		if sound == "rails" or sound == "wind":
			var on := share > 0.015 and near > 0.001
			if on and not player.playing:
				player.play(randf() * 8.0)
			elif not on and player.playing:
				player.stop()
			if sound == "rails":
				# The rhythm quickens with the wheels; under the brakes it steps back.
				player.pitch_scale = lerpf(0.58, 1.04, share) * lerpf(1.0, 1.06, clampf(speed / OUT.speed - 1.0, 0.0, 1.0))
				var loud := 5.0 - (3.0 if brakes != null and brakes.playing else 0.0)
				player.volume_db = loud + linear_to_db(maxf(pow(share, 0.7) * near, 0.0001))
			else:
				player.volume_db = -3.0 + linear_to_db(maxf(share * share * near, 0.0001))
		elif player.playing:
			var fade := 1.0
			if sound == "brakes": # It ends with the wheels.
				fade = smoothstep(0.0, 0.10, share) if state == RUNNING else 0.0
			player.volume_db = float(player.get_meta("loud", 0.0)) + linear_to_db(maxf(fade * near, 0.0001))
			if sound == "brakes" and fade <= 0.0:
				player.stop()
