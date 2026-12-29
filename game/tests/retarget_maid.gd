extends SceneTree
## Maid retarget v7: full-orientation world-space transfer.
## Zhao faces +Z, Maid faces -Z and their bind poses differ (Zhao arms hang,
## Maid is a T-pose), so rest-relative transfer (v5) mirrored limbs and the
## direction-only copy (v6, shortest arc per bone) matched joint positions
## but left every bone's roll/twist arbitrary, visibly twisting Maid.
## Instead, for each mapped bone pair:
##   maid_global_basis = R_y(180deg) * zhao_global_basis * K_bone
## K_bone is a fixed per-bone correction: the shortest arc taking the Maid
## bone's limb direction (bone-local, toward its primary child) onto Zhao's,
## followed by a twist about Zhao's limb axis that aligns the facing
## secondary axis. Maid's posed orientation then equals Zhao's mapped
## orientation exactly (direction AND roll) at all times, regardless of
## bind pose. Prop1 keeps a bind-relative grip (world-delta K) so the sword
## rest matches MaidVisual. Root/Pelvis positions are world deltas scaled
## by the hip-height ratio. Maid secondary bones (skirt/hair/ears) map onto
## Zhao's Ctr_* skirt/hair/ear chains semantically; the rest follow parent.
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
var _zs: Skeleton3D
var _ms: Skeleton3D
var _fmap := {} # maid bone idx -> zhao bone idx (core + secondary)
var _core_m := {} # maid bone idx -> zhao bone idx (core only)
var _core_z := {} # zhao bone idx -> maid bone idx (core only)
var _arc := {} # maid bone idx -> Basis (shortest arc only, for logging)
var _kbasis := {} # maid bone idx -> Basis (full-orientation correction K)
var _prop_mi := -1
var _prop_zi := -1
const FACE_M := Vector3(0, 0, -1) # Maid skeleton space facing (toes -Z)
const FACE_Z := Vector3(0, 0, 1) # Zhao skeleton space facing (verified v6)
var _zrot := {}
var _zpos := {}
var _zsrc: Animation
var _zcache := {}
var _R := Basis(Vector3.UP, PI)
var _scale := 1.0
var _root_mi := -1
var _hips_mi := -1
var _zroot := -1
var _zpelvis := -1
var _allrows: Array = []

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
	_zs = zrigs[0] as Skeleton3D
	var mdoc := GLTFDocument.new()
	var mstate := GLTFState.new()
	if mdoc.append_from_buffer(FileAccess.get_file_as_bytes(args[0]), "", mstate) != OK:
		_fail("could not load Maid GLB")
		return
	var mmodel := mdoc.generate_scene(mstate)
	root.add_child(mmodel)
	await process_frame
	_ms = null
	for rig_v in mmodel.find_children("*", "Skeleton3D", true, false):
		var rig := rig_v as Skeleton3D
		if _ms == null or rig.get_bone_count() > _ms.get_bone_count():
			_ms = rig
	if _ms == null:
		_fail("no Maid skeleton")
		return
	_say("MAID bones=%d" % _ms.get_bone_count())
	_say("ZHAO bones=%d" % _zs.get_bone_count())
	_root_mi = _ms.find_bone("Root")
	_hips_mi = _ms.find_bone("J_Bip_C_Hips")
	_zroot = _zs.find_bone("Bip001")
	_zpelvis = _zs.find_bone("Bip001 Pelvis")
	if _root_mi < 0 or _hips_mi < 0 or _zroot < 0 or _zpelvis < 0:
		_fail("missing root/pelvis bones")
		return
	var zhip_y := _zs.get_bone_global_rest(_zpelvis).origin.y
	var mhip_y := _ms.get_bone_global_rest(_hips_mi).origin.y
	_scale = mhip_y / maxf(zhip_y, 0.0001)
	_say("SCALE hips zhao=%.4f maid=%.4f ratio=%.4f" % [zhip_y, mhip_y, _scale])
	_say("ROOTREST_MAID %s basis=%s" % [_ms.get_bone_global_rest(_root_mi).origin, _ms.get_bone_global_rest(_root_mi).basis])
	_match_fingers()
	# Prop bone under Maid's right hand (Zhao rests its sword there).
	var zprop := _zs.find_bone("Bip001 Prop1")
	var mhand := _ms.find_bone("J_Bip_R_Hand")
	var midx := _ms.find_bone("J_Bip_R_Index1")
	var grip_off := _ms.get_bone_rest(midx).origin * 0.45 if midx >= 0 else Vector3(0.03, 0.0, 0.0)
	var prop_idx := _ms.add_bone("Bip001 Prop1")
	_ms.set_bone_parent(prop_idx, mhand)
	_ms.set_bone_rest(prop_idx, Transform3D(_zs.get_bone_rest(zprop).basis, grip_off))
	_prop_mi = prop_idx
	_prop_zi = zprop
	_say("PROP idx=%d grip=%s" % [prop_idx, grip_off])
	# Core map (maid -> zhao).
	for zname in _map.keys():
		var zi := _zs.find_bone(String(zname))
		var mi := _ms.find_bone(String(_map[zname]))
		if zi < 0 or mi < 0:
			_say("MISSING core %s -> %s (z=%d m=%d)" % [zname, _map[zname], zi, mi])
			continue
		_fmap[mi] = zi
		_core_m[mi] = zi
		_core_z[zi] = mi
	# Secondary map (skirt/hair/ears onto Zhao Ctr_* chains).
	var sec_count := 0
	for mi2 in _ms.get_bone_count():
		var mn := String(_ms.get_bone_name(mi2))
		if "_Sec_" not in mn and "CatEar" not in mn:
			continue
		var zname2 := _sec_counterpart(mn)
		if zname2.is_empty():
			continue
		var zi2 := _zs.find_bone(zname2)
		if zi2 < 0:
			_say("SECMISS %s -> %s" % [mn, zname2])
			continue
		_fmap[mi2] = zi2
		sec_count += 1
		if "Hair" in mn or "CatEar" in mn:
			_say("SECMAP %s -> %s" % [mn, zname2])
	_say("SECMAP count=%d total_tracked=%d" % [sec_count, _fmap.size()])
	# Per-bone correction K: shortest arc (limb directions) + twist about
	# Zhao's limb axis aligning the facing secondary axis (full orientation).
	for mi3 in _fmap.keys():
		var zi3: int = _fmap[mi3]
		var is_core := _core_m.has(mi3)
		var u_m := _limb_dir(_ms, int(mi3), _core_m if is_core else _fmap, true)
		var u_z := _limb_dir(_zs, zi3, _core_z if is_core else _invert(_fmap), false)
		var q := Quaternion.IDENTITY
		if u_m.length_squared() > 0.000001 and u_z.length_squared() > 0.000001:
			q = Quaternion(u_m, u_z)
		_arc[int(mi3)] = Basis(q)
		var k := Basis(q)
		if int(mi3) == _prop_mi:
			# Sword grip is authored bind-relative in MaidVisual: world-delta K.
			k = _zs.get_bone_global_rest(zi3).basis.inverse() * _R.transposed() * _ms.get_bone_global_rest(int(mi3)).basis
		elif u_m.length_squared() > 0.000001 and u_z.length_squared() > 0.000001:
			var s_m := _secondary_local(_ms.get_bone_global_rest(int(mi3)).basis, FACE_M, u_m)
			var s_z := _secondary_local(_zs.get_bone_global_rest(zi3).basis, FACE_Z, u_z)
			if s_m.length_squared() > 0.000001 and s_z.length_squared() > 0.000001:
				var a_s: Vector3 = (k * s_m).normalized()
				var phi := atan2(u_z.normalized().dot(a_s.cross(s_z)), a_s.dot(s_z))
				k = Basis(u_z.normalized(), phi) * k
		_kbasis[int(mi3)] = k.orthonormalized()
	_say("ARC L_UpperArm=%s R_UpperArm=%s" % [_arc.get(_ms.find_bone("J_Bip_L_UpperArm"), Basis.IDENTITY).get_rotation_quaternion(), _arc.get(_ms.find_bone("J_Bip_R_UpperArm"), Basis.IDENTITY).get_rotation_quaternion()])
	# Depth-ordered rows over every Maid bone for FK.
	for bi in _ms.get_bone_count():
		_allrows.append([bi, _ms.get_bone_parent(bi), _depth(_ms, bi)])
	_allrows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) < int(b[2]))
	var files: Array[String] = []
	for f in DirAccess.get_files_at(ZHAO_CLIPS):
		if f.ends_with(".res"):
			files.append(f)
	files.sort()
	for file in files:
		_convert_clip(file, args[1])
	_verify(args[1])
	_say("MAID_RETARGET_OK")
	if _log_file != null:
		_log_file.close()
	print("MAID_RETARGET_OK")
	quit(0)

func _invert(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d.keys():
		out[int(d[k])] = int(k)
	return out

func _secondary_local(rest_gb: Basis, facing_world: Vector3, limb_local: Vector3) -> Vector3:
	# Bone-local facing direction (world facing at rest, pulled into bone
	# space), orthonormalized against the limb direction. Falls back to
	# world-up when the limb points along facing (toes, fingers).
	var u := limb_local.normalized()
	var s: Vector3 = rest_gb.inverse() * facing_world
	s = s - u * s.dot(u)
	if s.length_squared() < 0.0025:
		s = rest_gb.inverse() * Vector3.UP
		s = s - u * s.dot(u)
	if s.length_squared() < 0.0025:
		return Vector3.ZERO
	return s.normalized()

func _limb_dir(skel: Skeleton3D, idx: int, mapped: Dictionary, is_maid: bool) -> Vector3:
	# Direction from this bone to its primary child, in bone-local space.
	# Prefer a mapped child (skipping the weapon bone, whose offset dwarfs
	# the fingers); fall back to the largest-offset child, then to the
	# bone's own incoming direction.
	var best := -1
	var best_len := -1.0
	var best_any := -1
	var best_any_len := -1.0
	for i in skel.get_bone_count():
		if skel.get_bone_parent(i) != idx:
			continue
		var nm := String(skel.get_bone_name(i))
		if "Prop1" in nm:
			continue
		var off: Vector3 = skel.get_bone_rest(i).origin
		var l := off.length()
		if l > best_any_len:
			best_any_len = l
			best_any = i
		if mapped.has(i) and l > best_len:
			best_len = l
			best = i
	if best >= 0:
		return skel.get_bone_rest(best).origin.normalized()
	if best_any >= 0:
		return skel.get_bone_rest(best_any).origin.normalized()
	var own: Vector3 = skel.get_bone_rest(idx).origin
	if own.length_squared() > 0.0000001:
		return own.normalized()
	return Vector3(0.0, 0.0, 1.0)

func _zchain(prefix: String) -> Array:
	var out: Array = []
	if prefix.is_empty():
		return out
	for i in _zs.get_bone_count():
		var n := String(_zs.get_bone_name(i))
		if n.begins_with(prefix):
			var suf := n.substr(prefix.length())
			if suf.is_valid_int():
				out.append([int(suf), i])
	out.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	var res: Array = []
	for e in out:
		res.append(int(e[1]))
	return res

func _chain_bone_name(chain: Array, idx: int) -> String:
	if chain.is_empty():
		return ""
	return String(_zs.get_bone_name(int(chain[clampi(idx, 0, chain.size() - 1)])))

func _sec_counterpart(mn: String) -> String:
	if "CatEar" in mn:
		var side := "L" if "_L_" in mn else "R"
		if "CatEar2" in mn:
			return "Ctr_" + side + "_Ear_02"
		return "Ctr_" + side + "_Ear_01"
	if "_Sec_" not in mn:
		return ""
	var body := mn.split("_Sec_")[1]
	var side := ""
	if body.begins_with("L_"):
		side = "L"
		body = body.substr(2)
	elif body.begins_with("R_"):
		side = "R"
		body = body.substr(2)
	if body.begins_with("CoatSkirt") or body.begins_with("Bust") or "Sleeve" in body:
		return ""
	if body.begins_with("Hair"):
		# All Maid hair chains sway as one mass: copying six different Zhao
		# hair chains (each with its own phase) splayed the strand meshes.
		var parts := body.split("_")
		var seg := int(parts[0].substr(4))
		return _chain_bone_name(_zchain("Ctr_B_HairA_"), seg - 1)
	if body.begins_with("Skirt"):
		var rest := body.substr(5)
		var zone := ""
		var is_side := false
		if rest.begins_with("Side"):
			is_side = true
			rest = rest.substr(4)
		elif rest.begins_with("Back"):
			zone = "Ctr_B_Skirt_"
			rest = rest.substr(4)
		elif rest.begins_with("Front"):
			zone = "Ctr_F_Skirt_"
			rest = rest.substr(5)
		else:
			return ""
		var seg := 0
		var is_end := false
		var k := 1
		if rest.begins_with("_end"):
			is_end = true
			var toks := rest.split("_")
			if toks.size() > 2:
				k = int(toks[2])
		elif rest.begins_with("_"):
			var toks2 := rest.split("_")
			if toks2.size() > 1:
				k = int(toks2[1])
		else:
			seg = int(rest.substr(0, 1))
			var toks3 := rest.split("_")
			if toks3.size() > 1:
				k = int(toks3[1])
			if "end" in rest:
				is_end = true
		if is_side:
			var letters := ["A", "B", "C"]
			zone = "Ctr_" + side + "_Skirt" + String(letters[mini(k - 1, 2)]) + "_"
		var chain := _zchain(zone)
		if chain.is_empty():
			return ""
		var idx := chain.size() - 1 if is_end else mini(seg, chain.size() - 1)
		return _chain_bone_name(chain, idx)
	return ""

func _match_fingers() -> void:
	# Bip001 finger numbering is anatomical (0=thumb .. 4=little; the thumb
	# base sits far closer to the hand origin than the other fingers, which
	# the logged distances confirm). Pair by anatomy on both hands.
	var names := ["Thumb", "Index", "Middle", "Ring", "Little"]
	for side in ["L", "R"]:
		var zhand := _zs.find_bone("Bip001 %s Hand" % side)
		var mhand := _ms.find_bone("J_Bip_%s_Hand" % side)
		var zg := _zs.get_bone_global_rest(zhand)
		for fi in 5:
			var zb := "Bip001 %s Finger%d" % [side, fi]
			var zi := _zs.find_bone(zb)
			if zi >= 0:
				var zp: Vector3 = zg.basis.inverse() * (_zs.get_bone_global_rest(zi).origin - zg.origin)
				_say("FINGERPOS %s dist=%.4f local=%s" % [zb, zp.length(), zp])
			var mb := "J_Bip_%s_%s1" % [side, names[fi]]
			if zi >= 0 and _ms.find_bone(mb) >= 0:
				_map[zb] = mb
				var zb1 := zb + "1"
				var mb2 := "J_Bip_%s_%s2" % [side, names[fi]]
				if _zs.find_bone(zb1) >= 0 and _ms.find_bone(mb2) >= 0:
					_map[zb1] = mb2
				var zb2 := zb + "2"
				var mb3 := "J_Bip_%s_%s3" % [side, names[fi]]
				if _zs.find_bone(zb2) >= 0 and _ms.find_bone(mb3) >= 0:
					_map[zb2] = mb3

func _zglobal(zi: int, t: float) -> Transform3D:
	if _zcache.has(zi):
		return _zcache[zi]
	var rest := _zs.get_bone_rest(zi)
	var bn := String(_zs.get_bone_name(zi))
	var lrot: Quaternion = rest.basis.get_rotation_quaternion()
	if _zrot.has(bn):
		lrot = _zsrc.rotation_track_interpolate(int(_zrot[bn]), t)
	var lpos: Vector3 = rest.origin
	if _zpos.has(bn):
		lpos = _zsrc.position_track_interpolate(int(_zpos[bn]), t)
	var parent := _zs.get_bone_parent(zi)
	var local := Transform3D(Basis(lrot), lpos)
	var g: Transform3D = local if parent < 0 else _zglobal(parent, t) * local
	_zcache[zi] = g
	return g

func _convert_clip(file: String, out_dir: String) -> void:
	var clip_name := file.trim_suffix(".res")
	_zsrc = ResourceLoader.load(ZHAO_CLIPS + file, "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
	if _zsrc == null:
		_fail("could not load " + file)
		return
	_zrot = {}
	_zpos = {}
	for t in _zsrc.get_track_count():
		var pth := String(_zsrc.track_get_path(t))
		if not pth.begins_with(".:"):
			continue
		var bname := pth.substr(2)
		if _zsrc.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			_zrot[bname] = t
		elif _zsrc.track_get_type(t) == Animation.TYPE_POSITION_3D:
			_zpos[bname] = t
	var length := _zsrc.length
	var steps := maxi(1, int(round(length * 60.0)))
	var tracked: Array = _fmap.keys()
	tracked.sort()
	var rot_keys := {}
	var pos_keys := {}
	for mi_v in tracked:
		rot_keys[int(mi_v)] = []
		pos_keys[int(mi_v)] = []
	var zroot_rest := _zs.get_bone_global_rest(_zroot)
	var zpelv_rest := _zs.get_bone_global_rest(_zpelvis)
	var mroot_rest := _ms.get_bone_global_rest(_root_mi)
	var mhip_rest := _ms.get_bone_global_rest(_hips_mi)
	for s in range(steps + 1):
		var t := minf(float(s) / 60.0, length)
		_zcache.clear()
		var mglobals := {}
		for arow in _allrows:
			var mi: int = int(arow[0])
			var mp: int = int(arow[1])
			var parent_gm: Transform3D = mglobals.get(mp, Transform3D.IDENTITY) if mp >= 0 else Transform3D.IDENTITY
			var gm: Transform3D
			if _fmap.has(mi):
				var gz := _zglobal(int(_fmap[mi]), t)
				var arc_b: Basis = _arc.get(mi, Basis.IDENTITY)
				var kb: Basis = _kbasis.get(mi, arc_b)
				if mi == _root_mi:
					var gb := (_R * gz.basis * kb).orthonormalized()
					var go := mroot_rest.origin + _R * ((gz.origin - zroot_rest.origin) * _scale)
					gm = Transform3D(gb, go)
				elif mi == _hips_mi:
					var gb2 := (_R * gz.basis * kb).orthonormalized()
					var go2 := mhip_rest.origin + _R * ((gz.origin - zpelv_rest.origin) * _scale)
					gm = Transform3D(gb2, go2)
				else:
					var gb3 := (_R * gz.basis * kb).orthonormalized()
					var go3 := parent_gm.origin + parent_gm.basis * _ms.get_bone_rest(mi).origin
					gm = Transform3D(gb3, go3)
			else:
				gm = parent_gm * _ms.get_bone_rest(mi)
			mglobals[mi] = gm
			if _fmap.has(mi):
				var local: Transform3D = parent_gm.inverse() * gm
				var q := local.basis.get_rotation_quaternion().normalized()
				var rk: Array = rot_keys[mi]
				if not rk.is_empty():
					var last_q: Array = rk[rk.size() - 1]
					if float(last_q[1]) * q.x + float(last_q[2]) * q.y + float(last_q[3]) * q.z + float(last_q[4]) * q.w < 0.0:
						q = -q
				rk.append([t, q.x, q.y, q.z, q.w])
				pos_keys[mi].append([t, local.origin.x, local.origin.y, local.origin.z])
	var out := Animation.new()
	out.resource_name = clip_name
	out.length = length
	out.loop_mode = _zsrc.loop_mode
	for k in _zsrc.get_meta_list():
		out.set_meta(k, _zsrc.get_meta(k))
	var out_keys := 0
	for mi_v2 in tracked:
		var mi2: int = int(mi_v2)
		var rk2 := _thin(rot_keys[mi2], ROT_TOL)
		var tr := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(tr, NodePath(".:" + String(_ms.get_bone_name(mi2))))
		out.track_set_interpolation_type(tr, Animation.INTERPOLATION_LINEAR)
		for key in rk2:
			out.track_insert_key(tr, float(key[0]), Quaternion(float(key[1]), float(key[2]), float(key[3]), float(key[4])).normalized())
		out_keys += rk2.size()
		var pk_all: Array = pos_keys[mi2]
		var rest_o := _ms.get_bone_rest(mi2).origin
		var moves := false
		for key2 in pk_all:
			var kp := Vector3(float(key2[1]), float(key2[2]), float(key2[3]))
			if kp.distance_squared_to(rest_o) > 0.000004:
				moves = true
				break
		if moves:
			var pk := _thin(pk_all, POS_TOL)
			var tp := out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(tp, NodePath(".:" + String(_ms.get_bone_name(mi2))))
			out.track_set_interpolation_type(tp, Animation.INTERPOLATION_LINEAR)
			for key3 in pk:
				out.track_insert_key(tp, float(key3[0]), Vector3(float(key3[1]), float(key3[2]), float(key3[3])))
			out_keys += pk.size()
	var save_error := ResourceSaver.save(out, out_dir.path_join(clip_name + ".res"), ResourceSaver.FLAG_COMPRESS)
	if save_error != OK:
		_fail("saving " + clip_name)
		return
	_say("CONVERTED %s tracks=%d keys=%d" % [clip_name, out.get_track_count(), out_keys])

func _verify(out_dir: String) -> void:
	# End-to-end check: apply saved clips to the Maid skeleton through an
	# AnimationPlayer and compare posed bone directions (from joint origins)
	# against Zhao's directions mapped by the 180-degree facing rotation.
	var pairs := [
		["J_Bip_L_UpperArm", "J_Bip_L_LowerArm", "Bip001 L UpperArm", "Bip001 L Forearm"],
		["J_Bip_R_UpperArm", "J_Bip_R_LowerArm", "Bip001 R UpperArm", "Bip001 R Forearm"],
		["J_Bip_L_LowerArm", "J_Bip_L_Hand", "Bip001 L Forearm", "Bip001 L Hand"],
		["J_Bip_R_LowerArm", "J_Bip_R_Hand", "Bip001 R Forearm", "Bip001 R Hand"],
		["J_Bip_L_UpperLeg", "J_Bip_L_LowerLeg", "Bip001 L Thigh", "Bip001 L Calf"],
		["J_Bip_R_UpperLeg", "J_Bip_R_LowerLeg", "Bip001 R Thigh", "Bip001 R Calf"],
		["J_Bip_L_LowerLeg", "J_Bip_L_Foot", "Bip001 L Calf", "Bip001 L Foot"],
		["J_Bip_R_LowerLeg", "J_Bip_R_Foot", "Bip001 R Calf", "Bip001 R Foot"],
		["J_Bip_L_Foot", "J_Bip_L_ToeBase", "Bip001 L Foot", "Bip001 L Toe0"],
		["J_Bip_R_Foot", "J_Bip_R_ToeBase", "Bip001 R Foot", "Bip001 R Toe0"],
		["J_Bip_C_Neck", "J_Bip_C_Head", "Bip001 Neck", "Bip001 Head"],
	]
	for clip_name in ["MainCity_Idle_Loop", "Run_Loop", "Walk_Loop", "Attack_Normal_01"]:
		var saved := ResourceLoader.load(out_dir.path_join(clip_name + ".res"), "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
		var src := ResourceLoader.load(ZHAO_CLIPS + clip_name + ".res", "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
		if saved == null or src == null:
			_say("V6CHK %s MISSING saved=%s src=%s" % [clip_name, saved != null, src != null])
			continue
		_zsrc = src
		_zrot = {}
		_zpos = {}
		for t in src.get_track_count():
			var pth := String(src.track_get_path(t))
			if not pth.begins_with(".:"):
				continue
			var bname := pth.substr(2)
			if src.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				_zrot[bname] = t
			elif src.track_get_type(t) == Animation.TYPE_POSITION_3D:
				_zpos[bname] = t
		var ap := AnimationPlayer.new()
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_ms.add_child(ap)
		ap.root_node = NodePath("..")
		var lib := AnimationLibrary.new()
		lib.add_animation(clip_name, saved)
		ap.add_animation_library("", lib)
		for tt in [0.0, saved.length * 0.5]:
			_zcache.clear()
			ap.play(clip_name)
			ap.seek(tt, true)
			ap.advance(0.0)
			var max_ang := 0.0
			for pr in pairs:
				var mb := _ms.find_bone(String(pr[0]))
				var mc := _ms.find_bone(String(pr[1]))
				var zb := _zs.find_bone(String(pr[2]))
				var zc := _zs.find_bone(String(pr[3]))
				var md: Vector3 = (_ms.get_bone_global_pose(mc).origin - _ms.get_bone_global_pose(mb).origin).normalized()
				var zd: Vector3 = (_zglobal(zc, tt).origin - _zglobal(zb, tt).origin).normalized()
				var expect: Vector3 = (_R * zd).normalized()
				var ang := rad_to_deg(acos(clampf(md.dot(expect), -1.0, 1.0)))
				max_ang = maxf(max_ang, ang)
				_say("V6CHK %s t=%.2f %s maid=%s expect=%s ang=%.2f" % [clip_name, tt, String(pr[0]), md, expect, ang])
			var root_pos: Vector3 = _ms.get_bone_global_pose(_root_mi).origin
			var gz_root := _zglobal(_zroot, tt)
			var expect_root: Vector3 = _ms.get_bone_global_rest(_root_mi).origin + _R * ((gz_root.origin - _zs.get_bone_global_rest(_zroot).origin) * _scale)
			_say("V6CHK %s t=%.2f ROOT maid=%s expect=%s err=%.4f MAXANG=%.2f" % [clip_name, tt, root_pos, expect_root, root_pos.distance_to(expect_root), max_ang])
			# v7 twist check: posed global basis vs R * zhao_gb * K per bone.
			for tb in [["J_Bip_L_UpperArm", "Bip001 L UpperArm"], ["J_Bip_R_UpperArm", "Bip001 R UpperArm"], ["J_Bip_L_LowerArm", "Bip001 L Forearm"], ["J_Bip_C_Head", "Bip001 Head"], ["J_Bip_L_UpperLeg", "Bip001 L Thigh"], ["J_Bip_R_Foot", "Bip001 R Foot"]]:
				var mb2 := _ms.find_bone(String(tb[0]))
				var zb2 := _zs.find_bone(String(tb[1]))
				if mb2 < 0 or zb2 < 0 or not _kbasis.has(mb2):
					continue
				var expect_gb: Basis = (_R * _zglobal(zb2, tt).basis * _kbasis[mb2]).orthonormalized()
				var qa: Quaternion = _ms.get_bone_global_pose(mb2).basis.get_rotation_quaternion()
				var qe: Quaternion = expect_gb.get_rotation_quaternion()
				var tang := rad_to_deg(2.0 * acos(minf(1.0, absf(qa.dot(qe)))))
				_say("V7TWIST %s t=%.2f %s ang=%.2f" % [clip_name, tt, String(tb[0]), tang])
		ap.stop()
		_ms.remove_child(ap)
		ap.free()
		for i in _ms.get_bone_count():
			var rest := _ms.get_bone_rest(i)
			_ms.set_bone_pose_rotation(i, rest.basis.get_rotation_quaternion())
			_ms.set_bone_pose_position(i, rest.origin)

func _fail(message: String) -> void:
	printerr("MAID_RETARGET_ERROR ", message)
	if _log_file != null:
		_log_file.store_line("ERROR " + message)
		_log_file.flush()
		_log_file.close()
	quit(1)

func _depth(skel: Skeleton3D, idx: int) -> int:
	var d := 0
	var p := idx
	while skel.get_bone_parent(p) >= 0:
		p = skel.get_bone_parent(p)
		d += 1
		if d > 400:
			break
	return d

func _thin(keys: Array, tol: float) -> Array:
	if keys.size() <= 2:
		return keys
	var keep := {0: true, keys.size() - 1: true}
	var spans: Array = [[0, keys.size() - 1]]
	while not spans.is_empty():
		var span: Array = spans.pop_back()
		var a := int(span[0])
		var b := int(span[1])
		var worst := tol
		var at := -1
		for i in range(a + 1, b):
			var fr := (float(keys[i][0]) - float(keys[a][0])) / maxf(float(keys[b][0]) - float(keys[a][0]), 0.000001)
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
