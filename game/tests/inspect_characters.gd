extends SceneTree
## One-off inspection of the Maid/Miyabi GLBs and Zhao clip lengths, for the
## character-select stage. Writes a text report; run in CI with the GLBs
## copied to res://tmp_stage/. Args: <out_txt> <new_runs_dir>

var _lines: Array[String] = []
var _out_dir := "/tmp/stage_out"

func _initialize() -> void:
	call_deferred("_run")

func _say(line: String) -> void:
	_lines.append(line)
	print(line)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path := args[0] if args.size() > 0 else "/tmp/inspect.txt"
	_out_dir = out_path.get_base_dir()
	var runs_dir := args[1] if args.size() > 1 else ""
	_inspect_zhao()
	_inspect_glb("res://tmp_stage/goth-maid.glb", "MAID")
	_inspect_glb("res://tmp_stage/miyabi.glb", "MIYABI")
	if not runs_dir.is_empty():
		_compare_runs(runs_dir)
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	for line in _lines:
		f.store_line(line)
	f.close()
	print("INSPECT_OK lines=", _lines.size())
	quit(0)

func _inspect_zhao() -> void:
	var doc := FBXDocument.new()
	var state := FBXState.new()
	if doc.append_from_file("res://game/characters/zhao/Zhao.fbx", state) != OK:
		_say("ZHAO FBX load failed")
		return
	var model := doc.generate_scene(state)
	root.add_child(model)
	_dump_zhao_uv(model)
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.size() == 1:
		var sk := rigs[0] as Skeleton3D
		_say("ZHAO skeleton bones=%d" % sk.get_bone_count())
		var wfoot: Vector3 = sk.global_transform * sk.get_bone_global_rest(sk.find_bone("Bip001 L Foot")).origin
		var wtoe: Vector3 = sk.global_transform * sk.get_bone_global_rest(sk.find_bone("Bip001 L Toe0")).origin
		_say("ZHAO WORLDforward=%s skel_global_origin=%s" % [wtoe - wfoot, sk.global_transform.origin])
		for bone in ["Bip001", "Bip001 Pelvis", "Bip001 Head", "Bip001 R Hand", "Bip001 Prop1", "Bip001 L Foot"]:
			var i := sk.find_bone(bone)
			if i >= 0:
				_say("ZHAO bone %s parent=%s rest_origin=%s global_rest=%s" % [bone, sk.get_bone_name(sk.get_bone_parent(i)) if sk.get_bone_parent(i) >= 0 else "-", sk.get_bone_rest(i).origin, sk.get_bone_global_rest(i).origin])
	var files: Array[String] = []
	for fn in DirAccess.get_files_at("res://game/characters/zhao/animations/"):
		if fn.ends_with(".res"):
			files.append(fn)
	files.sort()
	for fn in files:
		var anim := ResourceLoader.load("res://game/characters/zhao/animations/" + fn, "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
		if anim != null:
			var keys := 0
			for t in anim.get_track_count():
				keys += anim.track_get_key_count(t)
			_say("ZHAO_CLIP %s len=%.4f tracks=%d keys=%d loop=%d" % [fn.trim_suffix(".res"), anim.length, anim.get_track_count(), keys, int(anim.loop_mode)])

func _dump_zhao_uv(model: Node) -> void:
	_dump_zhao_part(model, "XiaoZhao_Body_1", "body")
	_dump_zhao_part(model, "XiaoZhao_Body_2", "hair")
	_dump_zhao_part(model, "XiaoZhao_Face", "face")
	_dump_zhao_part(model, "XiaoZhao_Weapon", "sword")


func _dump_zhao_part(model: Node, part_name: String, tag: String) -> void:
	# Dump one original FBX part (verts/uvs/indices + texture) so the true
	# Zhao look can be rendered offline for comparison.
	var mi := model.find_child(part_name, true, false) as MeshInstance3D
	if mi == null or mi.mesh == null:
		_say("ZHAOUV %s part missing" % tag)
		return
	var f := FileAccess.open(_out_dir.path_join("zhao_uv_dump_%s.txt" % tag), FileAccess.WRITE)
	for s in mi.mesh.get_surface_count():
		var arrays: Array = mi.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		_say("ZHAOUV surface=%d verts=%d uvs=%d" % [s, verts.size(), uvs.size()])
		if uvs.size() > 0:
			var umin := 1e9
			var umax := -1e9
			var vmin := 1e9
			var vmax := -1e9
			for k in uvs.size():
				umin = minf(umin, uvs[k].x)
				umax = maxf(umax, uvs[k].x)
				vmin = minf(vmin, uvs[k].y)
				vmax = maxf(vmax, uvs[k].y)
			_say("ZHAOUV range U[%.4f,%.4f] V[%.4f,%.4f]" % [umin, umax, vmin, vmax])
		if f != null:
			var cnt: int = mini(verts.size(), uvs.size())
			for k in cnt:
				f.store_line("%.5f %.5f %.5f %.5f %.5f" % [verts[k].x, verts[k].y, verts[k].z, uvs[k].x, uvs[k].y])
			var idx_arr: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			f.store_line("INDEX %d" % idx_arr.size())
			var line := ""
			for k2 in idx_arr.size():
				line += str(idx_arr[k2]) + " "
				if k2 % 512 == 511:
					f.store_line(line)
					line = ""
			if not line.is_empty():
				f.store_line(line)
		var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
		if mat != null and mat.albedo_texture != null:
			var img := mat.albedo_texture.get_image()
			if img != null:
				var err := img.save_png(_out_dir.path_join("zhao_fbx_%s_tex.png" % tag))
				_say("ZHAOUV tex saved err=%d size=%s" % [err, img.get_size()])
	if f != null:
		f.close()

func _compare_runs(runs_dir: String) -> void:
	for clip in ["Run_Start", "Run_Loop", "Run_End"]:
		var old_a := ResourceLoader.load("res://game/characters/zhao/animations/%s.res" % clip, "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
		var new_a := ResourceLoader.load(runs_dir.path_join(clip + ".res"), "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
		if old_a == null or new_a == null:
			_say("RUNCMP %s missing old=%s new=%s" % [clip, old_a != null, new_a != null])
			continue
		_say("RUNCMP %s old_len=%.4f new_len=%.4f old_tracks=%d new_tracks=%d" % [clip, old_a.length, new_a.length, old_a.get_track_count(), new_a.get_track_count()])
		for bone in ["Bip001 Prop1", "Bip001 R Hand", "Bip001"]:
			for frac in [0.0, 0.5, 1.0]:
				var oq := _quat_at(old_a, bone, frac * old_a.length)
				var nq := _quat_at(new_a, bone, frac * new_a.length)
				_say("RUNCMP %s %s @%.1f old=%s new=%s" % [clip, bone, frac, oq, nq])
		for frac in [0.0, 0.5, 1.0]:
			_say("RUNCMP %s rootpos @%.1f old=%s new=%s" % [clip, frac, _pos_at(old_a, "Bip001", frac * old_a.length), _pos_at(new_a, "Bip001", frac * new_a.length)])

func _track_of(anim: Animation, bone: String, kind: int) -> int:
	for t in anim.get_track_count():
		if anim.track_get_type(t) == kind and String(anim.track_get_path(t)) == ".:" + bone:
			return t
	return -1

func _quat_at(anim: Animation, bone: String, t: float) -> String:
	var tr := _track_of(anim, bone, Animation.TYPE_ROTATION_3D)
	if tr < 0 or anim.track_get_key_count(tr) == 0:
		return "none"
	var q: Quaternion = anim.rotation_track_interpolate(tr, t)
	return "(%.3f,%.3f,%.3f,%.3f)" % [q.x, q.y, q.z, q.w]

func _pos_at(anim: Animation, bone: String, t: float) -> String:
	var tr := _track_of(anim, bone, Animation.TYPE_POSITION_3D)
	if tr < 0 or anim.track_get_key_count(tr) == 0:
		return "none"
	var p: Vector3 = anim.position_track_interpolate(tr, t)
	return "(%.3f,%.3f,%.3f)" % [p.x, p.y, p.z]

func _inspect_glb(path: String, tag: String) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var bytes := FileAccess.get_file_as_bytes(path)
	var code := doc.append_from_buffer(bytes, "", state)
	_say("%s bytes=%d append=%d" % [tag, bytes.size(), int(code)])
	if bytes.is_empty() or code != OK:
		_say("%s load failed" % tag)
		return
	var model := doc.generate_scene(state)
	root.add_child(model)
	_say("== %s tree" % tag)
	_dump(model, 0, tag)
	for rig_v in model.find_children("*", "Skeleton3D", true, false):
		var sk := rig_v as Skeleton3D
		_say("%s skeleton %s bones=%d" % [tag, sk.name, sk.get_bone_count()])
		var shown := 0
		for i in sk.get_bone_count():
			var bn := String(sk.get_bone_name(i))
			if bn.begins_with("J_Bip") or bn.begins_with("Bip001") or shown < 12:
				var parent := sk.get_bone_parent(i)
				_say("%s  bone %s parent=%s rest=%s" % [tag, bn, sk.get_bone_name(parent) if parent >= 0 else "-", sk.get_bone_rest(i).origin])
				shown += 1
				if shown > 70:
					_say("%s  ...(more)" % tag)
					break
	for rig_v in model.find_children("*", "Skeleton3D", true, false):
		var sk2 := rig_v as Skeleton3D
		for i in sk2.get_bone_count():
			var bn := String(sk2.get_bone_name(i)).to_lower()
			if "katana" in bn or "wpn" in bn or "weapon" in bn or "blade" in bn or "sheath" in bn or "scabbard" in bn:
				_say("%s  weaponbone %s parent=%s" % [tag, sk2.get_bone_name(i), sk2.get_bone_name(sk2.get_bone_parent(i)) if sk2.get_bone_parent(i) >= 0 else "-"])
		var foot2 := sk2.find_bone("Bip001 L Foot")
		var toe2 := sk2.find_bone("Bip001 L Toe0")
		if foot2 >= 0 and toe2 >= 0:
			_say("%s  forward=%s pelvis=%s head=%s" % [tag, sk2.get_bone_global_rest(toe2).origin - sk2.get_bone_global_rest(foot2).origin, sk2.get_bone_global_rest(sk2.find_bone("Bip001 Pelvis")).origin if sk2.find_bone("Bip001 Pelvis") >= 0 else "?", sk2.get_bone_global_rest(sk2.find_bone("Bip001 Head")).origin if sk2.find_bone("Bip001 Head") >= 0 else "?"])
			var wfoot: Vector3 = sk2.global_transform * sk2.get_bone_global_rest(foot2).origin
			var wtoe: Vector3 = sk2.global_transform * sk2.get_bone_global_rest(toe2).origin
			_say("%s  WORLDforward=%s skel_global_origin=%s" % [tag, wtoe - wfoot, sk2.global_transform.origin])
	for p_v in model.find_children("*", "AnimationPlayer", true, false):
		var player := p_v as AnimationPlayer
		_say("%s AnimationPlayer %s root=%s anims=%d" % [tag, player.name, player.root_node, player.get_animation_list().size()])
		var patterns := {}
		for anim_name in player.get_animation_list():
			var anim := player.get_animation(anim_name)
			_say("%s  clip %s len=%.3f tracks=%d loop=%d" % [tag, anim_name, anim.length, anim.get_track_count(), int(anim.loop_mode)])
			for t in mini(anim.get_track_count(), 3):
				_say("%s    track %s type=%d keys=%d" % [tag, anim.track_get_path(t), anim.track_get_type(t), anim.track_get_key_count(t)])
			for t in anim.get_track_count():
				var pth := String(anim.track_get_path(t))
				var key := pth
				if ":" in pth:
					key = pth.rsplit(":", true)[1]
				patterns[key] = true
		var pat_list := patterns.keys()
		pat_list.sort()
		_say("%s  track subnames (%d): %s" % [tag, pat_list.size(), ", ".join(pat_list.slice(0, 40))])
	# Mesh AABB height at bind, rough.
	var top := -999.0
	var bottom := 999.0
	for mi_v in model.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_v as MeshInstance3D
		var aabb := mi.get_aabb()
		for cx in [aabb.position.x, aabb.position.x + aabb.size.x]:
			for cy in [aabb.position.y, aabb.position.y + aabb.size.y]:
				for cz in [aabb.position.z, aabb.position.z + aabb.size.z]:
					var wp: Vector3 = mi.global_transform * Vector3(cx, cy, cz)
					top = maxf(top, wp.y)
					bottom = minf(bottom, wp.y)
	_say("%s height_aabb=%.4f" % [tag, top - bottom])

func _dump(node: Node, depth: int, tag: String) -> void:
	if depth > 4:
		return
	_say("%s %s%s (%s)" % [tag, "  ".repeat(depth), node.name, node.get_class()])
	for child in node.get_children():
		_dump(child, depth + 1, tag)
