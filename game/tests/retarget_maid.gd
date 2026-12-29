extends SceneTree
## Offline Maid retarget: Zhao's clips onto the Maid (J_Bip) skeleton.
## Samples each Zhao clip at 60 Hz in Godot space, maps every bone's global
## pose through (maid_rest * zhao_rest^-1 * zhao_pose), converts back to maid
## locals, thins the keys and saves one .res per clip. A "Bip001 Prop1" bone
## is added under her right hand so the sword tracks ride along.
## Run: --script res://tests/retarget_maid.gd -- <maid_glb_res_path> <out_dir>

const ZHAO_MODEL := "res://game/characters/zhao/Zhao.fbx"
const ZHAO_CLIPS := "res://game/characters/zhao/animations/"
const ROT_TOL := 0.0013 # ~0.15 degrees on quaternion components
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

var _log: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _say(line: String) -> void:
	_log.append(line)
	print(line)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		_fail("expected maid glb path and output dir")
		return
	# --- Zhao rig ---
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
	# --- Maid rig ---
	var mdoc := GLTFDocument.new()
	var mstate := GLTFState.new()
	if mdoc.append_from_buffer(FileAccess.get_file_as_bytes(args[0]), "", mstate) != OK:
		_fail("could not load Maid GLB")
		return
	var mmodel := mdoc.generate_scene(mstate)
	root.add_child(mmodel)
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
	_say("ZHAO_HEIGHT %.4f" % _scene_height(zmodel))
	_say("MAID_HEIGHT %.4f" % _scene_height(mmodel))
	# Finger matching by rest direction from the hand.
	_match_fingers(zs, ms)
	# Prop1 bone under the Maid right hand (rest mirrors Zhao's, scaled to her hand).
	var zprop := zs.find_bone("Bip001 Prop1")
	var zprop_rest := zs.get_bone_rest(zprop)
	var mhand := ms.find_bone("J_Bip_R_Hand")
	var zhand := zs.find_bone("Bip001 R Hand")
	var mscale := _hand_scale(zs, ms, zhand, mhand)
	var prop_idx := ms.add_bone("Bip001 Prop1")
	ms.set_bone_parent(prop_idx, mhand)
	var prop_local := Transform3D(zprop_rest.basis, zprop_rest.origin * mscale)
	ms.set_bone_rest(prop_idx, prop_local)
	_say("PROP idx=%d parent=%d scale=%.4f origin=%s basis=%s" % [prop_idx, mhand, mscale, prop_local.origin, prop_local.basis])
	# Mapped bone list ordered by maid depth (parents first).
	var rows: Array = []
	for zname in _map.keys():
		var mname: String = _map[zname]
		var zi := zs.find_bone(zname)
		var mi := ms.find_bone(mname)
		if zi < 0 or mi < 0:
			_say("MISSING %s -> %s (z=%d m=%d)" % [zname, mname, zi, mi])
			continue
		var depth := 0
		var p := mi
		while ms.get_bone_parent(p) >= 0:
			p = ms.get_bone_parent(p)
			depth += 1
		var mp := ms.get_bone_parent(mi)
		rows.append([zi, mi, mp, depth])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[3]) < int(b[3]))
	# Rest direction sanity for the main chain.
	for row in rows:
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
	# --- Convert every Zhao clip ---
	var player := AnimationPlayer.new()
	player.root_node = NodePath("..")
	zs.add_child(player)
	var lib := AnimationLibrary.new()
	player.add_animation_library("", lib)
	DirAccess.make_dir_recursive_absolute(args[1])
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
		lib.clear()
		lib.add_animation(clip_name, src)
		player.play(clip_name)
		var length := src.length
		var steps := maxi(1, int(round(length * 60.0)))
		var rot_keys: Dictionary = {}
		var pos_keys: Dictionary = {}
		for row in rows:
			rot_keys[int(row[1])] = []
			pos_keys[int(row[1])] = []
		var total_keys := 0
		for s in range(steps + 1):
			var t := minf(float(s) / 60.0, length)
			player.seek(t, true)
			var globals: Dictionary = {}
			for row in rows:
				var zi: int = row[0]
				var mi: int = row[1]
				var mp: int = row[2]
				var gz := Transform3D(zs.get_bone_global_pose(zi).basis.orthonormalized(), zs.get_bone_global_pose(zi).origin)
				var gm_rest := ms.get_bone_global_rest(mi)
				var gz_rest := zs.get_bone_global_rest(zi)
				var gm := gm_rest * (gz_rest.inverse() * gz)
				var parent_gm: Transform3D = globals.get(mp, Transform3D.IDENTITY) if mp >= 0 else Transform3D.IDENTITY
				var local: Transform3D = parent_gm.inverse() * gm
				globals[mi] = Transform3D(local.basis.orthonormalized(), local.origin)
				var q := local.basis.orthonormalized().get_rotation_quaternion().normalized()
				var rk: Array = rot_keys[mi]
				if not rk.is_empty():
					var last_q: Array = rk[rk.size() - 1]
					if float(last_q[1]) * q.x + float(last_q[2]) * q.y + float(last_q[3]) * q.z + float(last_q[4]) * q.w < 0.0:
						q = -q
				rk.append([t, q.x, q.y, q.z, q.w])
				total_keys += 1
				pos_keys[mi].append([t, local.origin.x, local.origin.y, local.origin.z])
		var out := Animation.new()
		out.resource_name = clip_name
		out.length = length
		out.loop_mode = src.loop_mode
		for k in src.get_meta_list():
			out.set_meta(k, src.get_meta(k))
		var out_keys := 0
		for row in rows:
			var mi: int = row[1]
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
		_say("CONVERTED %s tracks=%d keys=%d sampled=%d" % [clip_name, out.get_track_count(), out_keys, total_keys])
	var f := FileAccess.open(args[1].path_join("retarget_log.txt"), FileAccess.WRITE)
	for line in _log:
		f.store_line(line)
	f.close()
	print("MAID_RETARGET_OK")
	quit(0)

func _fail(message: String) -> void:
	printerr("MAID_RETARGET_ERROR ", message)
	quit(1)

func _scene_height(model: Node3D) -> float:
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
	return top - bottom

func _hand_scale(zs: Skeleton3D, ms: Skeleton3D, zhand: int, mhand: int) -> float:
	var zroot := zs.find_bone("Bip001 R Finger0")
	var mroot := ms.find_bone("J_Bip_R_Index1")
	if zroot < 0 or mroot < 0:
		return 1.0
	var zd := zs.get_bone_global_rest(zhand).origin.distance_to(zs.get_bone_global_rest(zroot).origin)
	var md := ms.get_bone_global_rest(mhand).origin.distance_to(ms.get_bone_global_rest(mroot).origin)
	return md / maxf(zd, 0.0001)

func _rest_child(skel: Skeleton3D, idx: int) -> int:
	var best := -1
	var best_len := INF
	for i in skel.get_bone_count():
		if skel.get_bone_parent(i) == idx:
			var d := skel.get_bone_global_rest(i).origin.distance_squared_to(skel.get_bone_global_rest(idx).origin)
			if d < best_len and d > 0.0000001:
				best_len = d
				best = i
	return best

func _match_fingers(zs: Skeleton3D, ms: Skeleton3D) -> void:
	for side in ["L", "R"]:
		var zhand := zs.find_bone("Bip001 %s Hand" % side)
		var mhand := ms.find_bone("J_Bip_%s_Hand" % side)
		var zo := zs.get_bone_global_rest(zhand).origin
		var mo := ms.get_bone_global_rest(mhand).origin
		var mcands := ["Thumb", "Index", "Middle", "Ring", "Little"]
		var used := {}
		for fi in 5:
			var zbase := "Bip001 %s Finger%d" % [side, fi]
			var zi := zs.find_bone(zbase)
			if zi < 0:
				continue
			var zd := (zs.get_bone_global_rest(zi).origin - zo).normalized()
			var best := ""
			var best_cos := -2.0
			for cand in mcands:
				if used.has(side + cand):
					continue
				var mi := ms.find_bone("J_Bip_%s_%s1" % [side, cand])
				if mi < 0:
					continue
				var md := (ms.get_bone_global_rest(mi).origin - mo).normalized()
				var c := zd.dot(md)
				if c > best_cos:
					best_cos = c
					best = cand
			if best.is_empty():
				continue
			used[side + best] = true
			_say("FINGER %s Finger%d -> %s cos=%.3f" % [side, fi, best, best_cos])
			_map[zbase] = "J_Bip_%s_%s1" % [side, best]
			var z1 := zs.find_bone(zbase + "1")
			var z2 := zs.find_bone(zbase + "2")
			if z1 >= 0:
				_map["Bip001 %s Finger%d1" % [side, fi]] = "J_Bip_%s_%s2" % [side, best]
			if z2 >= 0:
				_map["Bip001 %s Finger%d2" % [side, fi]] = "J_Bip_%s_%s3" % [side, best]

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
