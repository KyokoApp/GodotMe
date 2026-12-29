extends SceneTree
## Offline Maid retarget: Zhao's clips onto the Maid (J_Bip) skeleton.
## For every clip, samples the authored local tracks at 60 Hz, builds Zhao
## global bone poses by FK, maps each through (maid_rest * zhao_rest^-1 *
## zhao_pose), converts back to maid locals, thins keys and saves a .res.
## A "Bip001 Prop1" bone is added under her right hand so sword tracks ride.
## Run: --script res://tests/retarget_maid.gd -- <maid_glb_res_path> <out_dir>

const ZHAO_MODEL := "res://game/characters/zhao/Zhao.fbx"
const ZHAO_CLIPS := "res://game/characters/zhao/animations/"
const ROT_TOL := 0.0013
const POS_TOL := 0.0004

var _map := {
	"Bip001": "Root",
	"Bip001 Pelvis": "J_Bip_C_Hips",
	"Bip001 Spine": "J_Bip_C_Spine",
	"Bip001 Spine1": "J_Bip_C_Chest",
	"Bip001 Spine2": "J_Bip_C_UpperChest",
	"Bip001 Neck": "J_Bip_C_Neck",
	"Bip001 Head": "J_Bip_C_Head",
	"Bip001 L Clavicle": "J_Bip_L_Shoulder",
	"Bip001 R Clavicle": "J_Bip_R_Shoulder",
	"Bip001 L UpperArm": "J_Bip_L_UpperArm",
	"Bip001 R UpperArm": "J_Bip_R_UpperArm",
	"Bip001 L Forearm": "J_Bip_L_LowerArm",
	"Bip001 R Forearm": "J_Bip_R_LowerArm",
	"Bip001 L Hand": "J_Bip_L_Hand",
	"Bip001 R Hand": "J_Bip_R_Hand",
	"Bip001 L Thigh": "J_Bip_L_UpperLeg",
	"Bip001 R Thigh": "J_Bip_R_UpperLeg",
	"Bip001 L Calf": "J_Bip_L_LowerLeg",
	"Bip001 R Calf": "J_Bip_R_LowerLeg",
	"Bip001 L Foot": "J_Bip_L_Foot",
	"Bip001 R Foot": "J_Bip_R_Foot",
	"Bip001 L Toe0": "J_Bip_L_ToeBase",
	"Bip001 R Toe0": "J_Bip_R_ToeBase",
	"Bip001 Prop1": "Bip001 Prop1",
}

var _log_file: FileAccess

func _initialize() -> void:
	call_deferred("_run")

func _say(line: String) -> void:
	print(line)
	if _log_file != null:
		_log_file.store_line(line)
		_log_file.flush()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		_fail("expected maid glb path and output dir")
		return
	DirAccess.make_dir_recursive_absolute(args[1])
	_log_file = FileAccess.open(args[1].path_join("retarget_log.txt"), FileAccess.WRITE)
	var zdoc := FBXDocument.new()
	var zstate := FBXState.new()
	if zdoc.append_from_file(ZHAO_MODEL, zstate) != OK:
		_fail("could not load Zhao FBX")
		return
	var zmodel := zdoc.generate_scene(zstate)
	root.add_child(zmodel)
	var zrigs := zmodel.find_children("*", "Skeleton3D", true, false)
	if zrigs.size() != 1:
		_fail("expected one Zhao skeleton")
		return
	var zs := zrigs[0] as Skeleton3D
	var mdoc := GLTFDocument.new()
	var mstate := GLTFState.new()
	if mdoc.append_from_buffer(FileAccess.get_file_as_bytes(args[0]), "", mstate) != OK:
		_fail("could not load Maid GLB")
		return
	var mmodel := mdoc.generate_scene(mstate)
	root.add_child(mmodel)
	await process_frame
	var ms: Skeleton3D = null
	for rig_v in mmodel.find_children("*", "Skeleton3D", true, false):
		var rig := rig_v as Skeleton3D
		if ms == null or rig.get_bone_count() > ms.get_bone_count():
			ms = rig
	if ms == null:
		_fail("no Maid skeleton")
		return
	_say("MAID bones=%d" % ms.get_bone_count())
	_say("ZHAO bones=%d" % zs.get_bone_count())
	var maid_rigs := mmodel.find_children("*", "Skeleton3D", true, false)
	_say("MAID_SKELS count=%d" % maid_rigs.size())
	for rig_v in maid_rigs:
		var r := rig_v as Skeleton3D
		_say("MAID_SKEL name=%s bones=%d parent=%s path=%s" % [r.name, r.get_bone_count(), r.get_parent().name if r.get_parent() != null else "-", r.get_parent().get_path() if r.get_parent() != null else "-"])
	_say("SKELSCALE_ZHAO %s" % zs.global_transform.basis.get_scale())
	_say("SKELSCALE_MAID %s" % ms.global_transform.basis.get_scale())
	var zb := _bone_height_named(zs)
	_say("BONEHEIGHT_ZHAO %.4f top=%s bottom=%s" % zb)
	var mb := _bone_height_named(ms)
	_say("BONEHEIGHT_MAID %.4f top=%s bottom=%s" % mb)
	_say("ZHAO_BASIS %s" % zs.global_transform.basis)
	_say("MAID_BASIS %s" % ms.global_transform.basis)
	_say("WORLDFWD_ZHAO %s" % _world_fwd(zs, "Bip001 L Foot", "Bip001 L Toe0"))
	_say("WORLDFWD_MAID %s" % _world_fwd(ms, "J_Bip_L_Foot", "J_Bip_L_ToeBase"))
	_say("ZHAO_HEIGHT %.4f" % _scene_height(zmodel))
	_say("MAID_HEIGHT %.4f" % _scene_height(mmodel))
	_say("FORWARD_ZHAO %s" % _forward_of(zs))
	_say("FORWARD_MAID %s" % _forward_of(ms))
	_say("ROOTREST_ZHAO %s" % zs.get_bone_global_rest(zs.find_bone("Bip001")).origin)
	_say("ROOTREST_MAID %s" % ms.get_bone_global_rest(ms.find_bone("Root")).origin)
	_say("HIPSREST_ZHAO %s" % zs.get_bone_global_rest(zs.find_bone("Bip001 Pelvis")).origin)
	_say("HIPSREST_MAID %s" % ms.get_bone_global_rest(ms.find_bone("J_Bip_C_Hips")).origin)
	var probe_anim := ResourceLoader.load(ZHAO_CLIPS + "Idle_Loop.res", "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
	if probe_anim != null:
		for t in probe_anim.get_track_count():
			var pth := String(probe_anim.track_get_path(t))
			if pth in [".:Bip001", ".:Bip001 Pelvis", ".:Bip001 Spine", ".:Bip001 R UpperArm"] and probe_anim.track_get_key_count(t) > 0:
				_say("TRACKVAL %s type=%d first=%s" % [pth, probe_anim.track_get_type(t), probe_anim.track_get_key_value(t, 0)])
	_match_fingers(zs, ms)
	var zprop := zs.find_bone("Bip001 Prop1")
	var zprop_rest := zs.get_bone_rest(zprop)
	var mhand := ms.find_bone("J_Bip_R_Hand")
	var zhand := zs.find_bone("Bip001 R Hand")
	var midx := ms.find_bone("J_Bip_R_Index1")
	var grip_off := ms.get_bone_rest(midx).origin * 0.45 if midx >= 0 else Vector3(0.03, 0.0, 0.0)
	var prop_idx := ms.add_bone("Bip001 Prop1")
	ms.set_bone_parent(prop_idx, mhand)
	var prop_local := Transform3D(zprop_rest.basis, grip_off)
	ms.set_bone_rest(prop_idx, prop_local)
	_say("PROP idx=%d parent=%d grip=%s origin=%s basis=%s" % [prop_idx, mhand, grip_off, prop_local.origin, prop_local.basis])
	# Rows ordered by maid depth so parents are computed before children.
	var zrows: Array = [] # zhao FK chain: [bone_idx, parent_idx_in_chain_or_-1, depth]
	var zchain: Dictionary = {}
	for zname in _map.keys():
		var zi := zs.find_bone(zname)
		if zi >= 0:
			zchain[zi] = true
	for zi in zchain.keys():
		var parent := zs.get_bone_parent(int(zi))
		zrows.append([int(zi), parent, _depth(zs, int(zi))])
	zrows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) < int(b[2]))
	var mrows: Array = [] # [zhao_idx, maid_idx, maid_parent_idx, depth]
	for ri in zrows.size():
		var zi: int = zrows[ri][0]
		var mname: String = _map[String(zs.get_bone_name(zi))]
		var mi := ms.find_bone(mname)
		if mi < 0:
			_say("MISSING maid bone for %s -> %s" % [zs.get_bone_name(zi), mname])
			continue
		mrows.append([zi, mi, ms.get_bone_parent(mi), _depth(ms, mi)])
	mrows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[3]) < int(b[3]))
	var arcs: Dictionary = {}
	for row in mrows:
		var zi2: int = row[0]
		var mi2: int = row[1]
		var dm := _bone_dir(ms, mi2)
		var dz := _bone_dir(zs, zi2)
		arcs[mi2] = Quaternion(dm, dz) if dm != Vector3.ZERO and dz != Vector3.ZERO else Quaternion.IDENTITY
		row.append(arcs[mi2])
	var arm_bones := ["J_Bip_L_Shoulder", "J_Bip_R_Shoulder", "J_Bip_L_UpperArm", "J_Bip_R_UpperArm", "J_Bip_L_LowerArm", "J_Bip_R_LowerArm", "J_Bip_L_Hand", "J_Bip_R_Hand"]
	for row in mrows:
		if arm_bones.has(String(ms.get_bone_name(int(row[1])))):
			_say("ARC %s dm=%s dz=%s q=%s" % [String(ms.get_bone_name(int(row[1]))), _bone_dir(ms, int(row[1])), _bone_dir(zs, int(row[0])), row[4]])
	for check_clip in ["Idle_Loop", "MainCity_Idle_Loop"]:
		var check_src := ResourceLoader.load(ZHAO_CLIPS + check_clip + ".res", "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
		if check_src == null:
			continue
		for check_t in [0.0, check_src.length * 0.5]:
			var crot: Dictionary = {}
			var cpos: Dictionary = {}
			for t in check_src.get_track_count():
				var pth2 := String(check_src.track_get_path(t))
				if not pth2.begins_with(".:"):
					continue
				if check_src.track_get_type(t) == Animation.TYPE_ROTATION_3D and check_src.track_get_key_count(t) > 0:
					crot[pth2.substr(2)] = check_src.rotation_track_interpolate(t, check_t)
				elif check_src.track_get_type(t) == Animation.TYPE_POSITION_3D and check_src.track_get_key_count(t) > 0:
					cpos[pth2.substr(2)] = check_src.position_track_interpolate(t, check_t)
			var cglobals: Dictionary = {}
			for zr in zrows:
				var zi3: int = zr[0]
				var zp3: int = zr[1]
				var bn3 := String(zs.get_bone_name(zi3))
				var rest3 := zs.get_bone_rest(zi3)
				var lr3: Quaternion = crot.get(bn3, rest3.basis.get_rotation_quaternion())
				var lp3: Vector3 = cpos.get(bn3, rest3.origin)
				var pg3: Transform3D = cglobals.get(zp3, Transform3D.IDENTITY) if zchain.has(zp3) else Transform3D.IDENTITY
				cglobals[zi3] = pg3 * Transform3D(Basis(lr3), lp3)
			for row in mrows:
				var zi4: int = row[0]
				var mi4: int = row[1]
				if arm_bones.has(String(ms.get_bone_name(mi4))) and cglobals.has(zi4):
					var gz4: Transform3D = cglobals[zi4]
					var dm4 := _bone_dir(ms, mi4)
					var dz4 := _bone_dir(zs, zi4)
					var dir_zhao: Vector3 = gz4.basis * dz4
					_say("DIRCHK %s t=%.2f %s zhao=%s" % [check_clip, check_t, String(ms.get_bone_name(mi4)), dir_zhao])
	for row in mrows:
		var zi: int = row[0]
		var mi: int = row[1]
		var zchild := _rest_child(zs, zi)
		var mchild := _rest_child(ms, mi)
		if zchild >= 0 and mchild >= 0:
			var zd := (zs.get_bone_global_rest(zchild).origin - zs.get_bone_global_rest(zi).origin)
			var md := (ms.get_bone_global_rest(mchild).origin - ms.get_bone_global_rest(mi).origin)
			if zd.length_squared() > 0.000001 and md.length_squared() > 0.000001:
				var cosang := zd.normalized().dot(md.normalized())
				if cosang < 0.85:
					_say("DIRWARN %s cos=%.3f" % [zs.get_bone_name(zi), cosang])
	var core_of: Dictionary = {}
	for row in mrows:
		core_of[int(row[1])] = int(row[0])
	var hips_mi := ms.find_bone("J_Bip_C_Hips")
	var sec_anc: Dictionary = {}
	for bi in ms.get_bone_count():
		var bn0 := String(ms.get_bone_name(bi))
		if "_Sec_" not in bn0:
			continue
		var anc0 := hips_mi if "Skirt" in bn0 else -1
		if anc0 < 0:
			var pp0 := ms.get_bone_parent(bi)
			var gd0 := 0
			while pp0 >= 0 and gd0 < 60:
				if core_of.has(pp0):
					anc0 = pp0
					break
				pp0 = ms.get_bone_parent(pp0)
				gd0 += 1
		sec_anc[bi] = anc0
	var allrows: Array = []
	for bi2 in ms.get_bone_count():
		allrows.append([bi2, ms.get_bone_parent(bi2), _depth(ms, bi2)])
	allrows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) < int(b[2]))
	var track_bones: Array = []
	var track_set: Dictionary = {}
	for bi3 in ms.get_bone_count():
		if core_of.has(bi3) or sec_anc.has(bi3):
			track_bones.append(bi3)
			track_set[bi3] = true
	_say("SEC anc=%d track=%d bones=%d" % [sec_anc.size(), track_bones.size(), ms.get_bone_count()])
	var maincity_locals: Dictionary = {}
	var files: Array[String] = []
	for f in DirAccess.get_files_at(ZHAO_CLIPS):
		if f.ends_with(".res"):
			files.append(f)
	files.sort()
	for file in files:
		var clip_name := file.trim_suffix(".res")
		var src := ResourceLoader.load(ZHAO_CLIPS + file, "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
		if src == null:
			_fail("could not load " + file)
			return
		var rot_track: Dictionary = {}
		var pos_track: Dictionary = {}
		for t in src.get_track_count():
			var pth := String(src.track_get_path(t))
			if not pth.begins_with(".:"):
				continue
			var bname := pth.substr(2)
			if src.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				rot_track[bname] = t
			elif src.track_get_type(t) == Animation.TYPE_POSITION_3D:
				pos_track[bname] = t
		var length := src.length
		var steps := maxi(1, int(round(length * 60.0)))
		var rot_keys: Dictionary = {}
		var pos_keys: Dictionary = {}
		for bi4 in track_bones:
			rot_keys[int(bi4)] = []
			pos_keys[int(bi4)] = []
		for s in range(steps + 1):
			var t := minf(float(s) / 60.0, length)
			# Zhao globals by FK from authored locals.
			var zglobals: Dictionary = {}
			for zr in zrows:
				var zi: int = zr[0]
				var zp: int = zr[1]
				var bname := String(zs.get_bone_name(zi))
				var rest := zs.get_bone_rest(zi)
				var lrot := rest.basis.get_rotation_quaternion()
				if rot_track.has(bname):
					lrot = src.rotation_track_interpolate(int(rot_track[bname]), t)
				var lpos := rest.origin
				if pos_track.has(bname):
					lpos = src.position_track_interpolate(int(pos_track[bname]), t)
				var parent_g: Transform3D = zglobals.get(zp, Transform3D.IDENTITY) if zchain.has(zp) else Transform3D.IDENTITY
				zglobals[zi] = parent_g * Transform3D(Basis(lrot), lpos)
			var mglobals: Dictionary = {}
			for arow in allrows:
				var mi: int = int(arow[0])
				var mp: int = int(arow[1])
				var parent_gm: Transform3D = mglobals.get(mp, Transform3D.IDENTITY) if mp >= 0 else Transform3D.IDENTITY
				var gm: Transform3D
				var zi := -1
				if core_of.has(mi):
					zi = int(core_of[mi])
					var gz: Transform3D = zglobals[zi]
					gm = ms.get_bone_global_rest(mi) * (zs.get_bone_global_rest(zi).inverse() * gz)
					var gm_basis := (gz.basis * zs.get_bone_global_rest(zi).basis.inverse() * ms.get_bone_global_rest(mi).basis).orthonormalized()
					var bn1 := String(ms.get_bone_name(mi))
					if arm_bones.has(bn1) or "Thumb" in bn1 or "Index" in bn1 or "Middle" in bn1 or "Ring" in bn1 or "Little" in bn1:
						gm_basis = (gz.basis * Basis(arcs[mi] as Quaternion)).orthonormalized()
					var gm_origin := gm.origin
					if mp >= 0 and mglobals.has(mp):
						gm_origin = parent_gm.origin + parent_gm.basis * ms.get_bone_rest(mi).origin
					gm = Transform3D(gm_basis, gm_origin)
				elif sec_anc.has(mi) and int(sec_anc[mi]) >= 0 and mglobals.has(int(sec_anc[mi])):
					var anc1: int = int(sec_anc[mi])
					var agm1: Transform3D = mglobals[anc1]
					gm = agm1 * (ms.get_bone_global_rest(anc1).inverse() * ms.get_bone_global_rest(mi))
				else:
					gm = parent_gm * ms.get_bone_rest(mi)
				var local: Transform3D = parent_gm.inverse() * gm
				var lb := local.basis.orthonormalized()
				mglobals[mi] = gm
				if zi >= 0 and clip_name == "MainCity_Idle_Loop" and s == 0 and String(ms.get_bone_name(mi)) in ["J_Bip_L_UpperArm", "J_Bip_R_UpperArm", "J_Bip_L_LowerArm", "J_Bip_R_LowerArm", "J_Bip_L_Shoulder", "J_Bip_R_Shoulder"]:
					_say("GMCHK %s gm_dir=%s local_q=%s parent_found=%s gz_basis=%s gm_basis=%s" % [String(ms.get_bone_name(mi)), gm.basis * _bone_dir(ms, mi), lb.get_rotation_quaternion(), mglobals.has(mp), zglobals[zi].basis, gm.basis])
				if track_set.has(mi):
					var q := lb.get_rotation_quaternion().normalized()
					var rk: Array = rot_keys[mi]
					if not rk.is_empty():
						var last_q: Array = rk[rk.size() - 1]
						if float(last_q[1]) * q.x + float(last_q[2]) * q.y + float(last_q[3]) * q.z + float(last_q[4]) * q.w < 0.0:
							q = -q
					rk.append([t, q.x, q.y, q.z, q.w])
					pos_keys[mi].append([t, local.origin.x, local.origin.y, local.origin.z])
				if clip_name == "MainCity_Idle_Loop" and s == 0:
					maincity_locals[mi] = local
		var out := Animation.new()
		out.resource_name = clip_name
		out.length = length
		out.loop_mode = src.loop_mode
		for k in src.get_meta_list():
			out.set_meta(k, src.get_meta(k))
		var out_keys := 0
		for mi_v in track_bones:
			var mi: int = int(mi_v)
			var rk := _thin(rot_keys[mi], ROT_TOL)
			var tr := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(tr, NodePath(".:" + String(ms.get_bone_name(mi))))
			out.track_set_interpolation_type(tr, Animation.INTERPOLATION_LINEAR)
			for key in rk:
				out.track_insert_key(tr, float(key[0]), Quaternion(float(key[1]), float(key[2]), float(key[3]), float(key[4])).normalized())
			out_keys += rk.size()
			var pk_all: Array = pos_keys[mi]
			var rest_o := ms.get_bone_rest(mi).origin
			var moves := false
			for key in pk_all:
				var kp := Vector3(float(key[1]), float(key[2]), float(key[3]))
				if kp.distance_squared_to(rest_o) > 0.000004:
					moves = true
					break
			if moves:
				var pk := _thin(pk_all, POS_TOL)
				var tp := out.add_track(Animation.TYPE_POSITION_3D)
				out.track_set_path(tp, NodePath(".:" + String(ms.get_bone_name(mi))))
				out.track_set_interpolation_type(tp, Animation.INTERPOLATION_LINEAR)
				for key in pk:
					out.track_insert_key(tp, float(key[0]), Vector3(float(key[1]), float(key[2]), float(key[3])))
				out_keys += pk.size()
		var save_error := ResourceSaver.save(out, args[1].path_join(clip_name + ".res"), ResourceSaver.FLAG_COMPRESS)
		if save_error != OK:
			_fail("saving " + clip_name)
			return
		_say("CONVERTED %s tracks=%d keys=%d" % [clip_name, out.get_track_count(), out_keys])
	var verify := ResourceLoader.load(args[1].path_join("MainCity_Idle_Loop.res"), "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
	if verify != null:
		for bn6 in ["J_Bip_L_Shoulder", "J_Bip_R_Shoulder", "J_Bip_L_UpperArm", "J_Bip_R_UpperArm", "J_Bip_L_LowerArm", "J_Bip_R_LowerArm", "J_Bip_L_Hand", "J_Bip_R_Hand"]:
			var bi6 := ms.find_bone(bn6)
			if bi6 >= 0 and maincity_locals.has(bi6):
				var lt6: Transform3D = maincity_locals[bi6]
				_say("LOCAL0 %s q=%s o=%s" % [bn6, lt6.basis.get_rotation_quaternion(), lt6.origin])
		for t6 in verify.get_track_count():
			if verify.track_get_type(t6) == Animation.TYPE_ROTATION_3D and verify.track_get_key_count(t6) > 0:
				var bn6b := String(verify.track_get_path(t6)).substr(2)
				if bn6b in ["J_Bip_L_Shoulder", "J_Bip_R_Shoulder", "J_Bip_L_UpperArm", "J_Bip_R_UpperArm", "J_Bip_L_LowerArm", "J_Bip_R_LowerArm", "J_Bip_L_Hand", "J_Bip_R_Hand"]:
					_say("KEY0 %s q=%s" % [bn6b, verify.track_get_key_value(t6, 0)])
		var ap := AnimationPlayer.new()
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		ms.add_child(ap)
		ap.root_node = NodePath("..")
		var lib6 := AnimationLibrary.new()
		lib6.add_animation("MainCity_Idle_Loop", verify)
		ap.add_animation_library("", lib6)
		ap.play("MainCity_Idle_Loop")
		ap.seek(0.0, true)
		ap.advance(0.0)
		for side6 in ["L", "R"]:
			var ua6 := ms.find_bone("J_Bip_" + side6 + "_UpperArm")
			var la6 := ms.find_bone("J_Bip_" + side6 + "_LowerArm")
			var ha6 := ms.find_bone("J_Bip_" + side6 + "_Hand")
			if ua6 >= 0 and la6 >= 0 and ha6 >= 0:
				var pu6: Vector3 = ms.get_bone_global_pose(ua6).origin
				var pl6: Vector3 = ms.get_bone_global_pose(la6).origin
				var ph6: Vector3 = ms.get_bone_global_pose(ha6).origin
				_say("APPLYARM %s upper_dir=%s fore_dir=%s" % [side6, (pl6 - pu6).normalized(), (ph6 - pl6).normalized()])
		ap.stop()
		ms.remove_child(ap)
		ap.free()
		for i6 in ms.get_bone_count():
			var rest6 := ms.get_bone_rest(i6)
			ms.set_bone_pose_rotation(i6, rest6.basis.get_rotation_quaternion())
			ms.set_bone_pose_position(i6, rest6.origin)
		for mi8 in maincity_locals.keys():
			var lt8: Transform3D = maincity_locals[mi8]
			ms.set_bone_pose_rotation(int(mi8), lt8.basis.get_rotation_quaternion())
			ms.set_bone_pose_position(int(mi8), lt8.origin)
		for side8 in ["L", "R"]:
			var ua8 := ms.find_bone("J_Bip_" + side8 + "_UpperArm")
			var la8 := ms.find_bone("J_Bip_" + side8 + "_LowerArm")
			var ha8 := ms.find_bone("J_Bip_" + side8 + "_Hand")
			if ua8 >= 0 and la8 >= 0 and ha8 >= 0:
				var pu8: Vector3 = ms.get_bone_global_pose(ua8).origin
				var pl8: Vector3 = ms.get_bone_global_pose(la8).origin
				var ph8: Vector3 = ms.get_bone_global_pose(ha8).origin
				_say("SIMARMA %s upper_dir=%s fore_dir=%s" % [side8, (pl8 - pu8).normalized(), (ph8 - pl8).normalized()])
		for i8 in ms.get_bone_count():
			var rest8 := ms.get_bone_rest(i8)
			ms.set_bone_pose_rotation(i8, rest8.basis.get_rotation_quaternion())
			ms.set_bone_pose_position(i8, rest8.origin)
		for mi9 in maincity_locals.keys():
			var lt9: Transform3D = maincity_locals[mi9]
			var rel9: Transform3D = ms.get_bone_rest(int(mi9)).inverse() * lt9
			ms.set_bone_pose_rotation(int(mi9), rel9.basis.get_rotation_quaternion())
			ms.set_bone_pose_position(int(mi9), rel9.origin)
		for side9 in ["L", "R"]:
			var ua9 := ms.find_bone("J_Bip_" + side9 + "_UpperArm")
			var la9 := ms.find_bone("J_Bip_" + side9 + "_LowerArm")
			var ha9 := ms.find_bone("J_Bip_" + side9 + "_Hand")
			if ua9 >= 0 and la9 >= 0 and ha9 >= 0:
				var pu9: Vector3 = ms.get_bone_global_pose(ua9).origin
				var pl9: Vector3 = ms.get_bone_global_pose(la9).origin
				var ph9: Vector3 = ms.get_bone_global_pose(ha9).origin
				_say("SIMARMB %s upper_dir=%s fore_dir=%s" % [side9, (pl9 - pu9).normalized(), (ph9 - pl9).normalized()])
		for i9 in ms.get_bone_count():
			var rest9 := ms.get_bone_rest(i9)
			ms.set_bone_pose_rotation(i9, rest9.basis.get_rotation_quaternion())
			ms.set_bone_pose_position(i9, rest9.origin)
		for sidep in ["L", "R"]:
			var chip := ms.get_bone_parent(ms.find_bone("J_Bip_" + sidep + "_UpperArm"))
			var chainp: Array[String] = []
			var curp := chip
			var guardp := 0
			while curp >= 0 and guardp < 40:
				chainp.append(String(ms.get_bone_name(curp)) + ("*" if maincity_locals.has(curp) else "?"))
				curp = ms.get_bone_parent(curp)
				guardp += 1
			_say("ANCESTOR %s %s" % [sidep, " <- ".join(chainp)])
		var gpmap: Dictionary = {}
		for mip in maincity_locals.keys():
			var ltp: Transform3D = maincity_locals[mip]
			var parp := ms.get_bone_parent(int(mip))
			var gparp: Transform3D = Transform3D.IDENTITY
			if parp >= 0 and gpmap.has(parp):
				gparp = gpmap[parp]
			elif parp >= 0:
				var stackp: Array = []
				var curpp := parp
				var basep: Transform3D = Transform3D.IDENTITY
				var guardp2 := 0
				while curpp >= 0 and guardp2 < 40:
					if gpmap.has(curpp):
						basep = gpmap[curpp]
						break
					stackp.append(curpp)
					curpp = ms.get_bone_parent(curpp)
					guardp2 += 1
				var gpp: Transform3D = basep
				stackp.reverse()
				for sp in stackp:
					gpp = gpp * ms.get_bone_rest(int(sp))
				gparp = gpp
			gpmap[mip] = gparp * ltp
		for sidep2 in ["L", "R"]:
			var uap := ms.find_bone("J_Bip_" + sidep2 + "_UpperArm")
			var lap := ms.find_bone("J_Bip_" + sidep2 + "_LowerArm")
			var hap := ms.find_bone("J_Bip_" + sidep2 + "_Hand")
			if uap >= 0 and lap >= 0 and hap >= 0 and gpmap.has(uap) and gpmap.has(lap) and gpmap.has(hap):
				var pup: Vector3 = gpmap[uap].origin
				var plp: Vector3 = gpmap[lap].origin
				var php: Vector3 = gpmap[hap].origin
				_say("MANUALARM %s upper_dir=%s fore_dir=%s" % [sidep2, (plp - pup).normalized(), (php - plp).normalized()])
		for mip2 in maincity_locals.keys():
			var ltp2: Transform3D = maincity_locals[mip2]
			ms.set_bone_pose_rotation(int(mip2), ltp2.basis.get_rotation_quaternion())
			ms.set_bone_pose_position(int(mip2), ltp2.origin)
		var chkp := ms.find_bone("J_Bip_L_UpperArm")
		var chpar := ms.get_bone_parent(chkp)
		var gpchk: Transform3D = ms.get_bone_global_pose(chkp)
		var gppar: Transform3D = ms.get_bone_global_pose(chpar)
		var restchk: Transform3D = ms.get_bone_rest(chkp)
		var posechk: Transform3D = Transform3D(Basis(ms.get_bone_pose_rotation(chkp)), ms.get_bone_pose_position(chkp))
		_say("READBACK gp=%s par=%s rest=%s pose=%s candA=%s candB=%s candC=%s" % [gpchk, gppar, restchk, posechk, gppar * posechk, gppar * restchk * posechk, gppar * posechk * restchk])
		for i10 in ms.get_bone_count():
			var rest10 := ms.get_bone_rest(i10)
			ms.set_bone_pose_rotation(i10, rest10.basis.get_rotation_quaternion())
			ms.set_bone_pose_position(i10, rest10.origin)
		for mi10 in maincity_locals.keys():
			var lt10: Transform3D = maincity_locals[mi10]
			var rel10: Basis = ms.get_bone_rest(int(mi10)).basis.inverse() * lt10.basis
			ms.set_bone_pose_rotation(int(mi10), rel10.get_rotation_quaternion())
			ms.set_bone_pose_position(int(mi10), lt10.origin)
		for side10 in ["L", "R"]:
			var ua10 := ms.find_bone("J_Bip_" + side10 + "_UpperArm")
			var la10 := ms.find_bone("J_Bip_" + side10 + "_LowerArm")
			var ha10 := ms.find_bone("J_Bip_" + side10 + "_Hand")
			if ua10 >= 0 and la10 >= 0 and ha10 >= 0:
				var pu10: Vector3 = ms.get_bone_global_pose(ua10).origin
				var pl10: Vector3 = ms.get_bone_global_pose(la10).origin
				var ph10: Vector3 = ms.get_bone_global_pose(ha10).origin
				_say("SIMARMC %s upper_dir=%s fore_dir=%s" % [side10, (pl10 - pu10).normalized(), (ph10 - pl10).normalized()])
		for i11 in ms.get_bone_count():
			var rest11 := ms.get_bone_rest(i11)
			ms.set_bone_pose_rotation(i11, rest11.basis.get_rotation_quaternion())
			ms.set_bone_pose_position(i11, rest11.origin)
		var zap := AnimationPlayer.new()
		zap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		zs.add_child(zap)
		zap.root_node = NodePath("..")
		var zsrc2 := ResourceLoader.load(ZHAO_CLIPS + "MainCity_Idle_Loop.res", "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
		if zsrc2 != null:
			var zlib := AnimationLibrary.new()
			zlib.add_animation("MainCity_Idle_Loop", zsrc2)
			zap.add_animation_library("", zlib)
			zap.play("MainCity_Idle_Loop")
			zap.seek(0.0, true)
			zap.advance(0.0)
			var zup := zs.find_bone("Bip001 L UpperArm")
			var ztrackq: Quaternion = Quaternion.IDENTITY
			for tz in zsrc2.get_track_count():
				if String(zsrc2.track_get_path(tz)) == ".:Bip001 L UpperArm" and zsrc2.track_get_type(tz) == Animation.TYPE_ROTATION_3D and zsrc2.track_get_key_count(tz) > 0:
					ztrackq = zsrc2.rotation_track_interpolate(tz, 0.0)
			_say("ZHAOAPPLY trackq=%s poseq=%s restq=%s relq=%s" % [ztrackq, zs.get_bone_pose_rotation(zup), zs.get_bone_rest(zup).basis.get_rotation_quaternion(), zs.get_bone_rest(zup).basis.inverse() * Basis(ztrackq)])
			var zupar := zs.get_bone_parent(zup)
			_say("ZHAOGP gp=%s par=%s rest=%s pose=%s" % [zs.get_bone_global_pose(zup), zs.get_bone_global_pose(zupar), zs.get_bone_rest(zup), Transform3D(Basis(zs.get_bone_pose_rotation(zup)), zs.get_bone_pose_position(zup))])
		zap.stop()
		zs.remove_child(zap)
		zap.free()
		for t in verify.get_track_count():
			var pth3 := String(verify.track_get_path(t))
			if not pth3.begins_with(".:"):
				continue
			var bn4 := pth3.substr(2)
			var bi4 := ms.find_bone(bn4)
			if bi4 < 0:
				_say("VERIFY missing bone %s" % bn4)
				continue
			if verify.track_get_type(t) == Animation.TYPE_ROTATION_3D and verify.track_get_key_count(t) > 0:
				ms.set_bone_pose_rotation(bi4, verify.rotation_track_interpolate(t, 0.0))
			elif verify.track_get_type(t) == Animation.TYPE_POSITION_3D and verify.track_get_key_count(t) > 0:
				ms.set_bone_pose_position(bi4, verify.position_track_interpolate(t, 0.0))
		for side in ["L", "R"]:
			var ua5 := ms.find_bone("J_Bip_" + side + "_UpperArm")
			var la5 := ms.find_bone("J_Bip_" + side + "_LowerArm")
			var ha5 := ms.find_bone("J_Bip_" + side + "_Hand")
			if ua5 >= 0 and la5 >= 0 and ha5 >= 0:
				var pu5: Vector3 = ms.get_bone_global_pose(ua5).origin
				var pl5: Vector3 = ms.get_bone_global_pose(la5).origin
				var ph5: Vector3 = ms.get_bone_global_pose(ha5).origin
				_say("VERIFYARM %s upper_dir=%s fore_dir=%s" % [side, (pl5 - pu5).normalized(), (ph5 - pl5).normalized()])
		for i in ms.get_bone_count():
			var rest5 := ms.get_bone_rest(i)
			ms.set_bone_pose_rotation(i, rest5.basis.get_rotation_quaternion())
			ms.set_bone_pose_position(i, rest5.origin)
	_say("MAID_RETARGET_OK")
	if _log_file != null:
		_log_file.close()
	print("MAID_RETARGET_OK")
	quit(0)

func _fail(message: String) -> void:
	printerr("MAID_RETARGET_ERROR ", message)
	if _log_file != null:
		_log_file.store_line("ERROR " + message)
		_log_file.flush()
		_log_file.close()
	quit(1)

func _world_fwd(skel: Skeleton3D, foot: String, toe: String) -> String:
	var fi := skel.find_bone(foot)
	var ti := skel.find_bone(toe)
	if fi < 0 or ti < 0:
		return "none"
	var a: Vector3 = skel.global_transform * skel.get_bone_global_rest(fi).origin
	var b: Vector3 = skel.global_transform * skel.get_bone_global_rest(ti).origin
	return str(b - a)

func _bone_height_named(skel: Skeleton3D) -> Array:
	var top := -999.0
	var bottom := 999.0
	var top_name := ""
	var bottom_name := ""
	for i in skel.get_bone_count():
		var bn := String(skel.get_bone_name(i))
		if "Wpn" in bn:
			continue
		var wp: Vector3 = skel.global_transform * skel.get_bone_global_rest(i).origin
		if wp.y > top:
			top = wp.y
			top_name = bn
		if wp.y < bottom:
			bottom = wp.y
			bottom_name = bn
	return [top - bottom, top_name, bottom_name]

func _bone_height(skel: Skeleton3D) -> float:
	var top := -999.0
	var bottom := 999.0
	for i in skel.get_bone_count():
		var wp: Vector3 = skel.global_transform * skel.get_bone_global_rest(i).origin
		top = maxf(top, wp.y)
		bottom = minf(bottom, wp.y)
	return top - bottom

func _depth(skel: Skeleton3D, idx: int) -> int:
	var d := 0
	var p := idx
	while skel.get_bone_parent(p) >= 0:
		p = skel.get_bone_parent(p)
		d += 1
		if d > 400:
			break
	return d

func _scene_height(model: Node3D) -> float:
	var top := -999.0
	var bottom := 999.0
	for mi_v in model.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_v as MeshInstance3D
		if "Weapon" in String(mi.name):
			continue
		var aabb := mi.get_aabb()
		for cx in [aabb.position.x, aabb.position.x + aabb.size.x]:
			for cy in [aabb.position.y, aabb.position.y + aabb.size.y]:
				for cz in [aabb.position.z, aabb.position.z + aabb.size.z]:
					var wp: Vector3 = mi.global_transform * Vector3(cx, cy, cz)
					top = maxf(top, wp.y)
					bottom = minf(bottom, wp.y)
	return top - bottom

func _hand_scale(zs: Skeleton3D, ms: Skeleton3D, zhand: int, mhand: int) -> float:
	var zroot := zs.find_bone("Bip001 R Finger0")
	var mroot := ms.find_bone("J_Bip_R_Index1")
	if zroot < 0 or mroot < 0:
		return 1.0
	var zd := zs.get_bone_global_rest(zhand).origin.distance_to(zs.get_bone_global_rest(zroot).origin)
	var md := ms.get_bone_global_rest(mhand).origin.distance_to(ms.get_bone_global_rest(mroot).origin)
	return md / maxf(zd, 0.0001)

func _bone_dir(skel: Skeleton3D, idx: int) -> Vector3:
	var child := _rest_child(skel, idx)
	if child >= 0:
		var d: Vector3 = skel.get_bone_rest(child).origin
		if d.length_squared() > 0.0000001:
			return d.normalized()
	var own: Vector3 = skel.get_bone_rest(idx).origin
	if own.length_squared() > 0.0000001:
		return own.normalized()
	return Vector3.ZERO


func _rest_child(skel: Skeleton3D, idx: int) -> int:
	var best := -1
	var best_len := INF
	for i in skel.get_bone_count():
		if "_Sec_" in String(skel.get_bone_name(i)):
			continue
		if skel.get_bone_parent(i) == idx:
			var d := skel.get_bone_global_rest(i).origin.distance_squared_to(skel.get_bone_global_rest(idx).origin)
			if d < best_len and d > 0.0000001:
				best_len = d
				best = i
	return best

func _forward_of(skel: Skeleton3D) -> String:
	var foot := skel.find_bone("Bip001 L Foot")
	var toe := skel.find_bone("Bip001 L Toe0")
	if foot < 0:
		foot = skel.find_bone("J_Bip_L_Foot")
		toe = skel.find_bone("J_Bip_L_ToeBase")
	if foot < 0 or toe < 0:
		return "none"
	var d: Vector3 = skel.get_bone_global_rest(toe).origin - skel.get_bone_global_rest(foot).origin
	return str(d)

func _match_fingers(zs: Skeleton3D, ms: Skeleton3D) -> void:
	# Thumb root sits closest to the hand origin in both rigs; the other four
	# fingers spread along the hand frame's Z axis in the same anatomical
	# order, so match them by rank along Z (hand frames may be mirrored).
	for side in ["L", "R"]:
		var zhand := zs.find_bone("Bip001 %s Hand" % side)
		var mhand := ms.find_bone("J_Bip_%s_Hand" % side)
		var zg := zs.get_bone_global_rest(zhand)
		var mg := ms.get_bone_global_rest(mhand)
		var zpos: Dictionary = {}
		var mpos: Dictionary = {}
		for fi in 5:
			var zi := zs.find_bone("Bip001 %s Finger%d" % [side, fi])
			if zi >= 0:
				zpos[fi] = zg.basis.inverse() * (zs.get_bone_global_rest(zi).origin - zg.origin)
		for cand in ["Thumb", "Index", "Middle", "Ring", "Little"]:
			var mi := ms.find_bone("J_Bip_%s_%s1" % [side, cand])
			if mi >= 0:
				mpos[cand] = mg.basis.inverse() * (ms.get_bone_global_rest(mi).origin - mg.origin)
		var zthumb := -1
		var zbest := INF
		for fi in zpos.keys():
			var l: float = (zpos[fi] as Vector3).length()
			if l < zbest:
				zbest = l
				zthumb = int(fi)
		var mthumb := ""
		var mbest := INF
		for cand in mpos.keys():
			var l: float = (mpos[cand] as Vector3).length()
			if l < mbest:
				mbest = l
				mthumb = String(cand)
		var pairs := {}
		if zthumb >= 0 and not mthumb.is_empty():
			pairs[zthumb] = mthumb
		var zrest: Array = []
		for fi in zpos.keys():
			if int(fi) != zthumb:
				zrest.append(int(fi))
		zrest.sort_custom(func(a: int, b: int) -> bool: return (zpos[a] as Vector3).z < (zpos[b] as Vector3).z)
		var mrest: Array[String] = []
		for cand in mpos.keys():
			if String(cand) != mthumb:
				mrest.append(String(cand))
		mrest.sort_custom(func(a: String, b: String) -> bool: return (mpos[a] as Vector3).z < (mpos[b] as Vector3).z)
		for i in mini(zrest.size(), mrest.size()):
			pairs[int(zrest[i])] = mrest[i]
		for fi in pairs.keys():
			var best: String = pairs[fi]
			_say("FINGER %s Finger%d -> %s zpos=%s" % [side, int(fi), best, zpos[int(fi)]])
			_map["Bip001 %s Finger%d" % [side, int(fi)]] = "J_Bip_%s_%s1" % [side, best]
			if zs.find_bone("Bip001 %s Finger%d1" % [side, int(fi)]) >= 0:
				_map["Bip001 %s Finger%d1" % [side, int(fi)]] = "J_Bip_%s_%s2" % [side, best]
			if zs.find_bone("Bip001 %s Finger%d2" % [side, int(fi)]) >= 0:
				_map["Bip001 %s Finger%d2" % [side, int(fi)]] = "J_Bip_%s_%s3" % [side, best]

func _thin(keys: Array, tol: float) -> Array:
	if keys.size() <= 2:
		return keys
	var keep := {0: true, keys.size() - 1: true}
	var spans: Array = [[0, keys.size() - 1]]
	while not spans.is_empty():
		var span: Array = spans.pop_back()
		var a := int(span[0])
		var b := int(span[1])
		var ta := float(keys[a][0])
		var tb := float(keys[b][0])
		var worst := tol
		var at := -1
		for i in range(a + 1, b):
			var fr := (float(keys[i][0]) - ta) / maxf(tb - ta, 0.000001)
			var miss := 0.0
			for c in range(1, keys[i].size()):
				var p := float(keys[a][c])
				var q := float(keys[b][c])
				miss = maxf(miss, absf(p + (q - p) * fr - float(keys[i][c])))
			if miss > worst:
				worst = miss
				at = i
		if at >= 0:
			keep[at] = true
			spans.append([a, at])
			spans.append([at, b])
	var out: Array = []
	for i in keys.size():
		if keep.has(i):
			out.append(keys[i])
	return out
