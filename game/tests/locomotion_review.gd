extends SceneTree
## Plays every way of moving: start, run, sprint, stop, about-face, walk, standing
## turns, with and without an enemy near. Checks which clip plays when, that the
## stick answers at once and that no pose jumps. With an output directory it also
## photographs the sequences from the side.
const WANTED := [
	"MainCity_Idle_Loop", "MainCity_Stand_Idle01_Loop", "MainCity_Run_Start", "MainCity_Run_Loop", "MainCity_Sprint_Loop",
	"MainCity_Run_End_L", "MainCity_Run_End_R", "MainCity_Run_TurnBack", "MainCity_RunToWalk", "MainCity_Walk_Start",
	"MainCity_Walk_Loop", "MainCity_Walk_End_L", "MainCity_Walk_End_R", "MainCity_TurnAround_L", "MainCity_TurnAround_R",
	"Idle_Loop", "Run_Start", "Run_Loop", "Run_End", "TurnBack", "Walk_Start", "Walk_Loop", "Walk_End",
]
var _player: CharacterBody3D
var _zhao: Node3D
var _out := ""
var _failed := false
var _seen := {}
var _log: Array[String] = []
var _last := ""
var _poses: Array[Vector3] = []
var _jump := 0.0
var _jump_at := ""
var _label := ""
var _every := 0
var _shots := 0
var _tick := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	_failed = _failed or not ok

# One tick at a time: which clip, and how far hands, feet and head moved
# against the body since the last tick.
func _step(count: int) -> void:
	for i in count:
		await physics_frame
		_tick += 1
		var clip: String = _zhao.playing_clip()
		var rig: Skeleton3D = _zhao.skeleton
		var now: Array[Vector3] = []
		for bone in ["Bip001 L Foot", "Bip001 R Foot", "Bip001 L Hand", "Bip001 R Hand", "Bip001 Head", "Bip001 Prop1"]:
			now.append(rig.global_transform * rig.get_bone_global_pose(rig.find_bone(bone)).origin - _player.global_position)
		if not _poses.is_empty():
			for k in now.size():
				if k == 5 and not _zhao.weapon.visible:
					continue
				var moved := now[k].distance_to(_poses[k])
				if moved > _jump:
					_jump = moved
					_jump_at = "%s of %s" % [["left foot", "right foot", "left hand", "right hand", "head", "sword"][k], clip]
		_poses = now
		if clip != _last:
			_seen[clip] = true
			_log.append(clip)
			_last = clip
		if not _out.is_empty() and _every > 0 and i % _every == 0:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			var picture := root.get_texture().get_image()
			picture = picture.get_region(Rect2i(420, 150, 440, 480))
			picture.save_jpg(_out.path_join("%s_%02d.jpg" % [_label, _shots]), 0.85)
			_shots += 1

func _begin(label: String, every := 0) -> void:
	_log.clear()
	_last = ""
	_jump = 0.0
	_label = label
	_every = every
	_shots = 0

func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()

func _off(way: Vector2) -> float:
	return absf(angle_difference(_player._visual.rotation.y, atan2(way.x, way.y)))

func _place(facing: Vector2) -> void:
	_player.set_move_input(Vector2.ZERO)
	_player.global_position = Vector3(0, 0.05, 6)
	_player.velocity = Vector3.ZERO
	_player._yaw = 0.0
	_player._visual.rotation.y = atan2(facing.x, facing.y)
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()
	_zhao._enter("idle", _zhao._of_set("Idle_Loop"), 0.0)
	await _step(12)

func _story(label: String) -> void:
	print("  CLIPS %s: %s; largest step %.3f m (%s)" % [label, " > ".join(_log), _jump, _jump_at])
	_check(_jump < 0.30, "%s: no pose jumps" % label)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	preload("res://tests/stage.gd").open_ground(scene)
	var foe: Node3D = scene.find_child("ComplexCorrupted", true, false)
	foe.set_physics_process(false)
	foe.global_position = Vector3(0, 0, 200)
	_player = scene.find_child("Player", true, false)
	_zhao = _player._zhao
	_player._damage_invulnerability = 99999.0
	if not _out.is_empty():
		scene.find_child("HUD", true, false).visible = false
		RenderingServer.render_loop_enabled = false # Only photographed ticks are drawn.
	await _step(130)
	print("  ALONE clip %s state %s hold %.2f exploring %s" % [_zhao.playing_clip(), _zhao._locomotion_state, _player._combat_hold, _zhao.exploring])
	_check(_zhao.playing_clip() == "MainCity_Idle_Loop" and not _zhao.weapon.visible, "alone she stands unarmed")
	await _explore()
	await _fight(foe)
	var unused := WANTED.filter(func(clip): return not _seen.has(clip))
	_check(unused.is_empty(), "all %d movement clips played (missing: %s)" % [WANTED.size(), unused])
	print("LOCOMOTION_REVIEW_FAILED" if _failed else "LOCOMOTION_REVIEW_OK")
	quit(1 if _failed else 0)

func _explore() -> void:
	var right := Vector2.RIGHT
	# Start, run, sprint, stop: once ending on each foot.
	for extra in [0, 14, 20, 27]:
		await _place(right)
		_begin("lari_%d" % extra, 8 if extra == 0 else 0)
		_player.set_move_input(right)
		await _step(12)
		_check(_speed() > 2.5 and _log[-1] == "MainCity_Run_Start", "a run starts at once with its start clip")
		await _step(150)
		_check(_log[-1] == "MainCity_Sprint_Loop" and _speed() > 5.5, "a long run becomes a sprint (%.1f m/s)" % _speed())
		await _step(extra)
		_begin("berhenti_%d" % extra, 8 if extra in [0, 14] else 0)
		var from := _player.global_position
		_player.set_move_input(Vector2.ZERO)
		await _step(6)
		_check(_log[-1].begins_with("MainCity_Run_End"), "letting go plays the stop at once")
		await _step(130)
		_check(_player.global_position.distance_to(from) < 2.2, "she stops within %.2f m" % _player.global_position.distance_to(from))
		await _step(130)
		_check(_log[-1] == "MainCity_Idle_Loop" and _speed() < 0.05, "and stands calmly")
		_story("start, sprint, stop")
	# About-face.
	await _place(right)
	_player.set_move_input(right)
	await _step(60)
	_begin("balik", 5)
	_player.set_move_input(-right)
	await _step(32)
	_check("MainCity_Run_TurnBack" in _log, "reversing plays the about-face")
	_check(_off(-right) < 0.25 and _player.velocity.x < -1.5, "after %.2f s she runs the other way (%.0f degrees off)" % [32 / 60.0, rad_to_deg(_off(-right))])
	await _step(80)
	_check(_log[-1] == "MainCity_Run_Loop" or _log[-1] == "MainCity_Sprint_Loop", "and keeps running")
	_story("about-face")
	# Walk, start to end, on both feet.
	for extra in [0, 25, 40]:
		await _place(right)
		_begin("jalan_%d" % extra, 14 if extra == 0 else 0)
		_player.set_move_input(right * 0.25)
		await _step(150 + extra)
		_check(_log.slice(-2) == ["MainCity_Walk_Start", "MainCity_Walk_Loop"], "a light push walks")
		_player.set_move_input(Vector2.ZERO)
		await _step(8)
		_check(_log[-1].begins_with("MainCity_Walk_End"), "and ends with the walk's end")
		await _step(210)
		_story("walk")
	# Easing off a run.
	await _place(right)
	_player.set_move_input(right)
	await _step(60)
	_begin("lari_ke_jalan")
	_player.set_move_input(right * 0.3)
	await _step(130)
	_check(_log.slice(-2) == ["MainCity_RunToWalk", "MainCity_Walk_Loop"], "easing the stick slows into a walk")
	_story("run to walk")
	# Turning on the spot before a walk.
	for side: float in [1.0, -1.0]:
		await _place(Vector2(0, side))
		_begin("putar_%s" % ("L" if side > 0.0 else "R"), 6)
		_player.set_move_input(right * 0.3)
		await _step(40)
		_check(_log[0] == "MainCity_TurnAround_" + ("L" if side > 0.0 else "R") and _off(right) < 0.3, "a light push sideways turns her on the spot first")
		await _step(80)
		_check(_player.velocity.x > 0.8, "then she walks")
		_story("standing turn")
	_every = 0
	# A flicked stick must not be swallowed.
	await _place(right)
	_player.set_move_input(right * 0.3)
	await _step(3)
	_player.set_move_input(right)
	await _step(12)
	_check(_zhao.playing_clip() == "MainCity_Run_Start" and _speed() > 2.5, "a push through the walk zone still starts the run")
	_player.set_move_input(Vector2.ZERO)
	await _step(20)
	# Attack out of the stop.
	_player.request_sword_attack()
	await _step(2)
	_check(_zhao.playing_clip() == "Attack_Normal_01" and _zhao.weapon.visible, "an attack interrupts the stop, sword in hand")
	await _step(260)
	# Calm pose after a while.
	await _place(right)
	await _step(1300)

func _fight(foe: Node3D) -> void:
	var right := Vector2.RIGHT
	foe.global_position = Vector3(3.0, 0, 1.0)
	await _step(30)
	_check(_zhao.weapon.visible and _zhao.playing_clip() == "Idle_Loop", "near an enemy she holds the sword")
	await _place(right)
	_begin("tempur", 7)
	_player.set_move_input(right)
	await _step(12)
	_check(_log[-1] == "Run_Start" and _speed() > 2.5, "armed run starts at once")
	await _step(72)
	_check(_log[-1] == "Run_Loop", "armed run")
	_label = "tempur_balik"
	_shots = 0
	_player.set_move_input(-right)
	await _step(50)
	_check("TurnBack" in _log and _off(-right) < 0.25 and _player.velocity.x < -4.0, "armed about-face")
	await _step(40)
	_label = "tempur_berhenti"
	_shots = 0
	_player.set_move_input(Vector2.ZERO)
	await _step(16)
	_check(_log[-1] == "Run_End", "armed stop")
	await _step(60)
	_every = 0
	await _step(180)
	_story("armed run")
	await _place(right)
	_begin("tempur_jalan")
	_player.set_move_input(right * 0.3)
	await _step(100)
	_check(_log.slice(-2) == ["Walk_Start", "Walk_Loop"], "armed walk")
	_player.set_move_input(Vector2.ZERO)
	await _step(210)
	_check("Walk_End" in _log and _log[-1] == "Idle_Loop", "armed walk's end")
	_story("armed walk")
