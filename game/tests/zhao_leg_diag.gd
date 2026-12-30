extends SceneTree
## Diagnostic: dump Zhao's leg/foot positions across the walk and run cycles
## so a left/right desync ("left leg pulled") can be found and fixed.
##
## godot --path game --rendering-method gl_compatibility --audio-driver Dummy \
##   --fixed-fps 60 --resolution 1280x720 \
##   --script res://tests/zhao_leg_diag.gd -- OUTDIR

var _player: CharacterBody3D
var _world: Node3D
var _visual: Node3D
var _out := ""
var _failed := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("CHECK ok " if ok else "CHECK FAILED ") + label)
	_failed = _failed or not ok

func _step(count := 1) -> void:
	for i in count:
		await physics_frame

func _animator_of(visual: Node) -> AnimationPlayer:
	for prop in visual.get_property_list():
		var pname: String = prop.get("name", "")
		if pname == "native_animator":
			return visual.get("native_animator") as AnimationPlayer
		if pname == "animator":
			return visual.get("animator") as AnimationPlayer
	return null

func _freeze(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)

func _set_pose(clip: String, phase: float) -> void:
	_visual.call("play_original", clip, false)
	_freeze(_visual)
	var anim := _animator_of(_visual)
	if anim == null:
		return
	await _step(4)
	var len := anim.current_animation_length
	if len <= 0.0:
		return
	anim.seek(phase * len, true)
	await _step(3)

func _vec(v: Vector3) -> String:
	return "(%.3f, %.3f, %.3f)" % [v.x, v.y, v.z]

func _bone(skeleton: Skeleton3D, name: String) -> int:
	return skeleton.find_bone(name)

func _foot_line(skeleton: Skeleton3D, label: String, lname: String, rname: String) -> void:
	var li := _bone(skeleton, lname)
	var ri := _bone(skeleton, rname)
	if li < 0 or ri < 0:
		print("DIAG %s: foot bone missing" % label)
		return
	var lp := skeleton.get_bone_global_pose(li).origin
	var rp := skeleton.get_bone_global_pose(ri).origin
	print("DIAG %s L=%s R=%s  dz=%.3f  dy=%.3f  dx=%.3f" % [label, _vec(lp), _vec(rp), rp.z - lp.z, rp.y - lp.y, rp.x - lp.x])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	DirAccess.make_dir_recursive_absolute(_out)
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(90)
	_player = scene.find_child("Player", true, false)
	if _player == null:
		printerr("LEG_DIAG: Player missing")
		quit(1)
		return
	_world = _player.get_parent()
	_visual = _player.get("_zhao") as Node3D
	_check(_visual != null, "Zhao visual ready")
	_freeze(_player)
	_freeze(_visual)
	_player.global_position = Vector3(0.0, _world.ground_at(Vector2(0.0, 0.0)) + 0.05, 0.0)
	_player._yaw = 0.0
	_player._visual.rotation.y = 0.0
	_player.velocity = Vector3.ZERO

	var skeleton := _visual.get("skeleton") as Skeleton3D
	_check(skeleton != null, "skeleton ready")

	print("DIAG === rest pose legs ===")
	for name in ["Bip001 L Thigh", "Bip001 R Thigh", "Bip001 L Calf", "Bip001 R Calf", "Bip001 L Foot", "Bip001 R Foot", "Bip001 L Toe0", "Bip001 R Toe0"]:
		var idx := _bone(skeleton, name)
		if idx >= 0:
			print("DIAG rest %s: %s" % [name, _vec(skeleton.get_bone_global_rest(idx).origin)])

	for clip: String in ["Walk_Loop", "Run_Loop"]:
		print("DIAG === %s across phases ===" % clip)
		for phase in [0.0, 0.2, 0.4, 0.6, 0.8]:
			await _set_pose(clip, phase)
			await _step(6)
			print("DIAG %s phase=%.2f" % [clip, phase])
			_foot_line(skeleton, "thigh", "Bip001 L Thigh", "Bip001 R Thigh")
			_foot_line(skeleton, "calf", "Bip001 L Calf", "Bip001 R Calf")
			_foot_line(skeleton, "foot", "Bip001 L Foot", "Bip001 R Foot")

	print("LEG_DIAG_OK" if not _failed else "LEG_DIAG_FAILED")
	quit(0 if not _failed else 1)
