extends SceneTree
## Diagnostic: dump Zhao's held-weapon orientation so the (reversed) facing
## can be fixed in code without touching the skin GLB.
##
## godot --path game --rendering-method gl_compatibility --audio-driver Dummy \
##   --fixed-fps 60 --resolution 1280x720 \
##   --script res://tests/zhao_weapon_diag.gd -- OUTDIR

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
	_visual.call("play_original", clip, true)
	_freeze(_visual)
	var anim := _animator_of(_visual)
	if anim == null:
		return
	var len := anim.current_animation_length
	if len <= 0.0:
		return
	anim.seek(phase * len, true)

func _vec(v: Vector3) -> String:
	return "(%.3f, %.3f, %.3f)" % [v.x, v.y, v.z]

func _basis_cols(b: Basis) -> String:
	return "x=%s y=%s z=%s" % [_vec(b.x), _vec(b.y), _vec(b.z)]

func _bone_info(skeleton: Skeleton3D, name: String) -> void:
	var idx := skeleton.find_bone(name)
	if idx < 0:
		print("DIAG bone %s: MISSING" % name)
		return
	var rest := skeleton.get_bone_global_rest(idx)
	print("DIAG bone %s: idx=%d rest_origin=%s rest_basis=[%s]" % [name, idx, _vec(rest.origin), _basis_cols(rest.basis)])

func _mesh_aabb(mesh: ArrayMesh) -> void:
	if mesh == null:
		print("DIAG mesh: null")
		return
	var min := Vector3(1e9, 1e9, 1e9)
	var max := Vector3(-1e9, -1e9, -1e9)
	var verts: PackedVector3Array = PackedVector3Array()
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if v.size() == 0:
			continue
		if verts.is_empty():
			verts = v
		else:
			verts.append_array(v)
	for v in verts:
		min = min.min(v)
		max = max.max(v)
	print("DIAG mesh_aabb_local: min=%s max=%s size=%s center=%s" % [_vec(min), _vec(max), _vec(max - min), _vec((min + max) * 0.5)])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	DirAccess.make_dir_recursive_absolute(_out)
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(90)
	_player = scene.find_child("Player", true, false)
	if _player == null:
		printerr("WEAPON_DIAG: Player missing")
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
	var weapon := _visual.get("weapon") as MeshInstance3D
	_check(weapon != null, "weapon mesh ready")
	var weapon02 := _visual.get("weapon02") as MeshInstance3D

	print("DIAG === weapon node transform (local) ===")
	if weapon != null:
		print("DIAG weapon.transform: pos=%s basis=[%s] scale=%s" % [_vec(weapon.transform.origin), _basis_cols(weapon.transform.basis), _vec(weapon.transform.basis.get_scale())])
		_mesh_aabb(weapon.mesh as ArrayMesh)
	if weapon02 != null:
		print("DIAG weapon02.transform: pos=%s basis=[%s]" % [_vec(weapon02.transform.origin), _basis_cols(weapon02.transform.basis)])

	print("DIAG === bones (rest, global) ===")
	for name in ["Bip001 Prop1", "Bip001 R Hand", "Bip001 R Forearm", "Bip001 R UpperArm", "Bip001 Pelvis"]:
		_bone_info(skeleton, name)

	print("DIAG === Zhao forward (visual global basis +Z) ===")
	print("DIAG visual_forward=%s" % _vec(_visual.global_transform.basis.z))
	print("DIAG visual_right=%s" % _vec(_visual.global_transform.basis.x))
	print("DIAG visual_up=%s" % _vec(_visual.global_transform.basis.y))

	for clip: String in ["Idle_Loop", "Attack_Normal_01"]:
		print("DIAG === pose %s ===" % clip)
		_set_pose(clip, 0.0 if clip == "Idle_Loop" else 0.4)
		await _step(8)
		var grip: Vector3 = _visual.call("sword_grip_position")
		var tip: Vector3 = _visual.call("sword_tip_position")
		var hand: Vector3 = _visual.call("hand_position")
		var fwd: Vector3 = _visual.global_transform.basis.z
		var to_tip: Vector3 = tip - grip
		print("DIAG grip=%s tip=%s hand=%s" % [_vec(grip), _vec(tip), _vec(hand)])
		print("DIAG grip_to_tip=%s len=%.3f" % [_vec(to_tip), to_tip.length()])
		print("DIAG dot(grip_to_tip, forward)=%.3f  dot(grip_to_tip, right)=%.3f  dot(grip_to_tip, up)=%.3f" % [to_tip.dot(fwd), to_tip.dot(_visual.global_transform.basis.x), to_tip.dot(_visual.global_transform.basis.y)])
		print("DIAG hand_to_tip=%s  dot(hand_to_tip,forward)=%.3f" % [_vec(tip - hand), (tip - hand).dot(fwd)])
		# Propane bone global pose during this pose
		var prop := skeleton.find_bone("Bip001 Prop1")
		if prop >= 0:
			var gp := skeleton.get_bone_global_pose(prop)
			print("DIAG Prop1_pose_origin=%s basis=[%s]" % [_vec(gp.origin), _basis_cols(gp.basis)])

	print("WEAPON_DIAG_OK" if not _failed else "WEAPON_DIAG_FAILED")
	quit(0 if not _failed else 1)
