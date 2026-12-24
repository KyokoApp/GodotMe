extends SceneTree
## Measures the follow camera on every physics tick of attacks, skills and dashes,
## over many camera pitches and attack directions, with enemies crowding the body.
## godot --headless --path game --fixed-fps 60 --script res://tests/camera_probe.gd
const PITCHES := [-0.9, -0.5, -0.2, 0.05, 0.25]
const FACINGS := {"away": PI, "toward": 0.0, "left": -PI * 0.5, "right": PI * 0.5}
var _player
var _camera: Camera3D
var _bones: Array[int] = []
var _failures := 0
var _worst := {"near": INF, "body": INF, "zoom": 0.0, "slip": 0.0, "follow": 0.0}

func _initialize() -> void:
	call_deferred("_run")

func _press(keycode: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.physical_keycode = keycode
		key.pressed = down
		Input.parse_input_event(key)

func _reset(pitch: float, facing: float) -> void:
	_player._cancel_sword()
	_player._shot_timer = 0.0
	_player._evade_timer = 0.0
	_player._evade_cooldown = 0.0
	_player._zhao.release_action()
	_player.set_move_input(Vector2.ZERO)
	_player.velocity = Vector3.ZERO
	_player.position = Vector3(4.0, 0.05, 12.0) # Flat for 20 m north and south.
	_player._pitch = pitch
	_player._yaw = 0.0
	_player._update_camera()
	_player._visual.rotation.y = facing
	for i in 90:
		await physics_frame

func _measure(label: String, ticks: int, on_tick: Callable) -> void:
	var near := INF
	var body := INF
	var zoom := 0.0
	var slip := 0.0
	var follow := 0.0
	var arm := 0.0
	var last_arm: float = _camera.position.z
	var top := 0.0
	var last_offset: Vector3 = _camera.global_position - _player.global_position
	var last_distance := last_offset.length()
	var last_camera := _camera.global_position
	for i in ticks:
		on_tick.call(i)
		await physics_frame
		var eye := _camera.global_position
		var offset: Vector3 = eye - _player.global_position
		var distance: float = eye.distance_to(_player.global_position + Vector3.UP * 1.35)
		if i > 0:
			zoom = maxf(zoom, absf(distance - last_distance))
			slip = maxf(slip, offset.distance_to(last_offset))
			follow = maxf(follow, eye.distance_to(last_camera))
			arm = maxf(arm, absf(_camera.position.z - last_arm))
		last_arm = _camera.position.z
		last_distance = distance
		last_offset = offset
		last_camera = eye
		near = minf(near, distance)
		var rig: Skeleton3D = _player._zhao.skeleton
		for bone in _bones:
			var point: Vector3 = rig.global_transform * rig.get_bone_global_pose(bone).origin
			body = minf(body, eye.distance_to(point))
			top = maxf(top, point.y)
	print("CAM %-28s near=%.2f body=%.2f arm/tick=%.3f zoom/tick=%.3f slip/tick=%.3f move/tick=%.3f top=%.2f" % [label, near, body, arm, zoom, slip, follow, top])
	_worst.near = minf(_worst.near, near)
	_worst.body = minf(_worst.body, body)
	_worst.zoom = maxf(_worst.zoom, zoom)
	_worst.slip = maxf(_worst.slip, slip)
	_worst.follow = maxf(_worst.follow, follow)
	# The arm may shorten or stretch only by the smooth near/far transition.
	if near < 2.4 or arm > 0.12 or follow > 0.6 or body < 1.6:
		_failures += 1

func _run() -> void:
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	preload("res://tests/stage.gd").open_ground(scene)
	# These checks are about her alone; enemy_review.gd covers this enemy.
	scene.find_child("ComplexCorrupted", true, false).free()
	for i in 60:
		await physics_frame
	_player = scene.find_child("Player", true, false)
	_camera = _player.find_child("Camera3D", true, false)
	for name in ["Bip001 Head", "Bip001 Pelvis", "Bip001 Spine1", "Bip001 L Hand", "Bip001 R Hand", "Bip001 L Foot", "Bip001 R Foot"]:
		var bone: int = _player._zhao.skeleton.find_bone(name)
		if bone >= 0:
			_bones.append(bone)
	# Raw path of the body itself, to separate lunges from camera movement.
	await _reset(-0.2, PI)
	var last_place: Vector3 = _player.position
	var path := []
	for i in 420:
		if i % 6 == 0 and _player._combo_index < 5:
			_press(KEY_Q)
		await physics_frame
		path.append("%s@%.3f:%.3f,%.3f" % [_player._zhao.action_clip().trim_prefix("Attack_Normal_"), _player._zhao.action_position(), _player.position.x - last_place.x, _player.position.z - last_place.z])
		last_place = _player.position
	print("PATH ", " ".join(path))
	_player.max_health = 1.0e9
	_player.health = 1.0e9
	var combo := func(i: int) -> void:
		if i % 6 == 0 and (i < 30 or _player._combo_index < 5):
			_press(KEY_Q)
	for crowded in [false, true]:
		if crowded:
			for i in 5:
				var enemy := CharacterBody3D.new()
				enemy.set_script(load("res://game/enemies/SkeletonEnemy.gd"))
				_player.get_parent().add_child(enemy)
				enemy.global_position = _player.global_position + Vector3(cos(i * TAU / 5.0), 0.0, sin(i * TAU / 5.0)) * 1.6
				enemy.configure(_player)
				enemy.hp = 1.0e9
		for pitch in PITCHES:
			for facing in FACINGS:
				await _reset(pitch, FACINGS[facing])
				await _measure("combo %s %s %.2f" % ["crowd" if crowded else "alone", facing, pitch], 420, combo)
	for pitch in [-0.9, -0.2, 0.25]:
		for facing in FACINGS:
			await _reset(pitch, FACINGS[facing])
			await _measure("rush %s %.2f" % [facing, pitch], 100, func(i: int) -> void:
				if i == 0:
					_press(KEY_SPACE)
				elif i == 8:
					_press(KEY_Q))
			for skill in 2:
				await _reset(pitch, FACINGS[facing])
				_player.select_skill(skill)
				_player.energy = 1.0
				await _measure("skill%d %s %.2f" % [skill, facing, pitch], 200 if skill == 0 else 300, func(i: int) -> void:
					if i == 0:
						_player.request_shot())
	print("CAMERA_WORST near=%.2f body=%.2f zoom/tick=%.3f slip/tick=%.3f move/tick=%.3f bad_cases=%d" % [_worst.near, _worst.body, _worst.zoom, _worst.slip, _worst.follow, _failures])
	print("CAMERA_PROBE_OK" if _failures == 0 else "CAMERA_PROBE_FAILED")
	quit(0 if _failures == 0 else 1)
