extends SceneTree
## Zhao held-weapon review: close-up shots of the sword in the hand across
## idle and attack poses, plus numeric grip/tip dump so the owner can confirm
## the weapon stays glued to the hand and the blade faces forward.
##
## godot --path game --rendering-method gl_compatibility --audio-driver Dummy \
##   --fixed-fps 60 --resolution 1280x720 \
##   --script res://tests/zhao_weapon_review.gd -- OUTDIR

var _player: CharacterBody3D
var _world: Node3D
var _cam: Camera3D
var _out := ""
var _failed := false
var _visual: Node3D

const POSE_CLIPS := {"idle": "Idle_Loop", "attack": "Attack_Normal_01"}
const POSE_PHASE := {"idle": 0.0, "attack": 0.40}


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	print(("CHECK ok " if ok else "CHECK FAILED ") + label)
	_failed = _failed or not ok


func _step(count := 1) -> void:
	for i in count:
		await physics_frame


func _shot(label: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.is_empty():
		printerr("WEAPON_REVIEW: empty image ", label)
		_failed = true
		return
	# Downscale so the committed JPG stays well under the 1 MB contents-API
	# limit (a full 1280x720 capture can exceed it and fail to upload).
	image = image.scaled(Vector2i(800, 450))
	var err := image.save_jpg(_out.path_join(label + ".jpg"), 0.85)
	if err != OK:
		printerr("WEAPON_REVIEW: save failed ", label, " ", err)
		_failed = true
		return
	print("WEAPON_REVIEW_SHOT ", label)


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


func _set_pose(visual: Node, clip: String, phase: float) -> void:
	visual.play_original(clip, true)
	_freeze(visual)
	var anim := _animator_of(visual)
	if anim == null:
		return
	var len := anim.current_animation_length
	if len <= 0.0:
		return
	anim.seek(phase * len, true)


func _vec(v: Vector3) -> String:
	return "(%.3f, %.3f, %.3f)" % [v.x, v.y, v.z]


# Distance from the Prop1 bone origin (the hand) to the mesh vertex that is
# skinned to Prop1 with the highest weight. ~0 means the rendered mesh is glued
# to the hand; a large value means the blade has floated off the grip.
func _grip_vertex_distance() -> float:
	var blade: MeshInstance3D = _visual.get("weapon") as MeshInstance3D
	if blade == null or blade.mesh == null or blade.skin == null:
		print("WEAPON_REVIEW grip_vertex_distance: weapon/skin missing")
		return -1.0
	var skel: Skeleton3D = _visual.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		skel = _visual.get("skeleton") as Skeleton3D
	if skel == null:
		print("WEAPON_REVIEW grip_vertex_distance: skeleton missing")
		return -1.0
	var grip: Vector3 = _visual.call("sword_grip_position")
	# Debug: list distinct dominant skin bones and their skeleton names.
	var seen := {}
	var best_dist := -1.0
	var best_world := Vector3.ZERO
	for surface in blade.mesh.get_surface_count():
		var arrays := blade.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var stride := bones.size() / maxi(vertices.size(), 1)
		for v in vertices.size():
			var best := 0
			for k in stride:
				if weights[v * stride + k] > weights[v * stride + best]:
					best = k
			var bind := bones[v * stride + best]
			if not seen.has(bind):
				var bname := blade.skin.get_bind_name(bind)
				var sbone := blade.skin.get_bind_bone(bind)
				var sname := skel.get_bone_name(sbone) if sbone >= 0 else ""
				seen[bind] = true
				print("WEAPON_REVIEW bone bind=%d bind_name=%s skel_idx=%d skel_name=%s" % [bind, bname, sbone, sname])
			var bone := blade.skin.get_bind_bone(bind)
			if bone < 0:
				bone = skel.find_bone(blade.skin.get_bind_name(bind))
			if bone < 0:
				continue
			var offset := blade.skin.get_bind_pose(bind) * vertices[v]
			var world := skel.global_transform * (skel.get_bone_global_pose(bone) * offset)
			var d := world.distance_to(grip)
			if best_dist < 0.0 or d < best_dist:
				best_dist = d
				best_world = world
		if best_dist >= 0.0:
			break
	if best_dist < 0.0:
		print("WEAPON_REVIEW grip_vertex_distance: no skinned vertex found")
		return -1.0
	print("WEAPON_REVIEW closest_mesh_vertex_world=%s dist_to_hand=%.4f" % [_vec(best_world), best_dist])
	return best_dist


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	DirAccess.make_dir_recursive_absolute(_out)
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(90)
	_player = scene.find_child("Player", true, false)
	if _player == null:
		printerr("WEAPON_REVIEW: Player missing")
		quit(1)
		return
	_world = _player.get_parent()
	_cam = _player.find_child("Camera3D", true, false) as Camera3D
	if _cam == null:
		printerr("WEAPON_REVIEW: camera missing")
		quit(1)
		return

	_freeze(_player)
	var visual: Node3D = _player.get("_zhao") as Node3D
	_visual = visual
	_freeze(visual)
	_player.global_position = Vector3(0.0, _world.ground_at(Vector2(0.0, 0.0)) + 0.05, 0.0)
	_player._yaw = 0.0
	_player._visual.rotation.y = 0.0
	_player.velocity = Vector3.ZERO

	# Plain background so the weapon/hand reads clearly.
	var bg := Environment.new()
	bg.background_mode = Environment.BG_COLOR
	bg.background_color = Color(0.0, 0.5, 0.2)
	bg.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	bg.ambient_light_color = Color(1.0, 1.0, 1.0)
	bg.ambient_light_energy = 0.6
	var orig_env := _cam.environment
	_cam.environment = bg

	_check(visual != null and _animator_of(visual) != null, "Zhao visual and animator ready")

	for pose: String in POSE_CLIPS:
		_set_pose(visual, POSE_CLIPS[pose], POSE_PHASE[pose])
		await _step(8)
		var grip: Vector3 = visual.call("sword_grip_position")
		var tip: Vector3 = visual.call("sword_tip_position")
		var fwd: Vector3 = visual.global_transform.basis.z
		var to_tip: Vector3 = tip - grip
		print("WEAPON_REVIEW %s grip=%s tip=%s to_tip=%s dot_forward=%.3f len=%.3f" % [
			pose, _vec(grip), _vec(tip), _vec(to_tip), to_tip.dot(fwd), to_tip.length()])
		_grip_vertex_distance()
		# Side view: camera to the character's right, looking at the grip, so the
		# blade's forward/backward direction is clear.
		_cam.global_position = grip + Vector3(1.1, 0.35, 0.25)
		_cam.look_at(grip, Vector3.UP)
		await _step(4)
		_shot("weapon_%s_side" % pose)
		# Front-right view for a second angle.
		_cam.global_position = grip + Vector3(0.7, 0.3, 0.9)
		_cam.look_at(grip, Vector3.UP)
		await _step(4)
		_shot("weapon_%s_front" % pose)

	_cam.environment = orig_env
	print("WEAPON_REVIEW_OK" if not _failed else "WEAPON_REVIEW_FAILED")
	quit(0 if not _failed else 1)
