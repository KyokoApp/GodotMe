extends Node3D
## Farming tools: her sword blows land on the trees and rocks of both
## islands. A chop shakes the tree and pays 3 wood; a blow shakes the rock
## and pays stone by the rock's size. The sixth blow fells the tree (it
## tips over and sinks away) or breaks the rock (chunks fly, then it
## crumbles away); after a quiet spell the spot grows back. Counts are
## kept in user://farm.cfg and announced for the HUD counters.

signal counts_changed(wood: int, stone: int, kind: String)

const SAVE_PATH := "user://farm.cfg"
const FONT_PATH := "res://game/hud/hud_label.ttf"
const TREE_RANGE := 2.6
const ROCK_RANGE := 2.3
const BLOWS := 6 # Strikes before a tree falls or a rock breaks.

var player: CharacterBody3D
var wood := 0
var stone := 0
var coins := 0
var tree_respawn := 90.0 # Seconds a felled tree stays gone.
var rock_respawn := 60.0 # Seconds a broken rock stays gone.

var _trees: Array = [] # {node, base, far, batches, mm_index, hits, busy, gone, tween, solid}
var _rocks: Array = [] # {mm, index, mesh, base, yield, hits, busy, gone, tween, solid}
var _solid_bodies: Array[StaticBody3D] = []
var _last_strikes := 0
var _scanned := false
var _font: Font


func _ready() -> void:
	name = "Farming"
	_load_counts()
	var solids := get_parent().get_node_or_null("Solids") as StaticBody3D
	if solids != null:
		_solid_bodies.append(solids)
	var far_solids := get_parent().get_node_or_null("FarIsland/FarSolids") as StaticBody3D
	if far_solids != null:
		_solid_bodies.append(far_solids)

	call_deferred("_scan")


func _physics_process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if not _scanned:
		_scan()
		if not _scanned:
			return
	var strikes := int(player.get("_sword_strikes"))
	if strikes > _last_strikes:
		for i in range(strikes - _last_strikes):
			_land_hit()
		_last_strikes = strikes
	elif strikes < _last_strikes:
		_last_strikes = strikes


func _scan() -> void:
	if _scanned:
		return
	_trees.clear()
	var far := get_parent().get_node_or_null("FarIsland")
	var far_trees: Array = []
	var far_nodes: Array = []
	if far != null:
		far_trees = far.get("_trees")
		for own_v in far_trees:
			far_nodes.append((own_v as Array)[0])
	for node in get_tree().get_nodes_in_group("farm_tree"):
		# The far island's own trees join the group too (Diorama._plant),
		# so they are skipped here and registered once below, as far trees.
		if node is MeshInstance3D and is_instance_valid(node) and not far_nodes.has(node):
			_trees.append({"node": node, "base": node.transform, "far": false,
					"batches": [], "mm_index": -1, "hits": 0, "busy": false, "gone": false})
	if _trees.is_empty() and far_trees.is_empty():
		return # The nature may not be built yet; the next frame retries.
	_rocks.clear()
	_scan_rocks(get_parent().get_node_or_null("Nature"))
	if far != null:
		for own_v in far_trees:
			var own: Array = own_v
			var node := own[0] as MeshInstance3D
			if node == null or not is_instance_valid(node):
				continue
			_trees.append({"node": node, "base": node.transform, "far": true,
					"batches": own[1], "mm_index": int(own[2]), "hits": 0, "busy": false, "gone": false})
		_scan_rocks(far.get_node_or_null("FarNature"))
	_scanned = true


func _scan_rocks(root: Node) -> void:
	if root == null:
		return
	for child in root.get_children():
		if child is MultiMeshInstance3D and child.name.contains("Rock_"): # Later blocks carry a "@" prefix from Godot's unique naming.
			var batch := child as MultiMeshInstance3D
			var many := batch.multimesh
			if many == null:
				continue
			for i in many.instance_count:
				var base := many.get_instance_transform(i)
				var s := base.basis.get_scale()
				var size := (s.x + s.y + s.z) / 3.0
				_rocks.append({
					"mm": many, "index": i, "mesh": many.mesh, "base": base,
					"yield": clampi(int(round(size * 3.0)), 1, 4),
					"hits": 0, "busy": false, "gone": false})


func _land_hit() -> void:
	if player == null or not is_instance_valid(player):
		return
	var from := player.global_position
	# A target already under her blows keeps them: chained slashes step and
	# turn her around, and the nearest tree must not steal the chop she is
	# midway through. Only an untouched target is chosen by distance alone.
	var best_tree: Dictionary = {}
	var best_tree_d := TREE_RANGE
	for entry_v in _trees:
		var entry: Dictionary = entry_v
		if bool(entry["busy"]) or bool(entry["gone"]) or not is_instance_valid(entry["node"]):
			continue
		var node := entry["node"] as Node3D
		var d := _xz_dist(from, node.global_position)
		if d > TREE_RANGE:
			continue
		if _better(best_tree, entry, d, best_tree_d):
			best_tree_d = d
			best_tree = entry
	var best_rock: Dictionary = {}
	var best_rock_d := ROCK_RANGE
	for entry_v in _rocks:
		var entry: Dictionary = entry_v
		if bool(entry["busy"]) or bool(entry["gone"]):
			continue
		var base: Transform3D = entry["base"]
		var d := _xz_dist(from, base.origin)
		if d > ROCK_RANGE:
			continue
		if _better(best_rock, entry, d, best_rock_d):
			best_rock_d = d
			best_rock = entry
	if best_tree.is_empty() and best_rock.is_empty():
		return
	var tree_engaged := not best_tree.is_empty() and int(best_tree["hits"]) > 0
	var rock_engaged := not best_rock.is_empty() and int(best_rock["hits"]) > 0
	if not best_rock.is_empty() and (best_tree.is_empty() or (rock_engaged and not tree_engaged)
			or (rock_engaged == tree_engaged and best_rock_d < best_tree_d)):
		_hit_rock(best_rock)
	else:
		_hit_tree(best_tree)


func _better(best: Dictionary, entry: Dictionary, d: float, best_d: float) -> bool:
	if best.is_empty():
		return true
	var engaged := int(entry["hits"]) > 0
	var best_engaged := int(best["hits"]) > 0
	if engaged != best_engaged:
		return engaged
	return d < best_d


func _hit_tree(entry: Dictionary) -> void:
	if bool(entry["busy"]) or bool(entry["gone"]):
		return
	entry["hits"] = int(entry["hits"]) + 1
	wood += 3
	_save_counts()
	counts_changed.emit(wood, stone, "wood")
	var node := entry["node"] as Node3D
	_float_text(node.global_position + Vector3(0.0, 2.1, 0.0), "+3 Kayu", Color(0.62, 0.95, 0.45))
	if int(entry["hits"]) >= BLOWS:
		entry["busy"] = true
		entry["gone"] = true
		_fall_tree(entry)
	else:
		_shake_tree(entry)


func _hit_rock(entry: Dictionary) -> void:
	if bool(entry["busy"]) or bool(entry["gone"]):
		return
	entry["hits"] = int(entry["hits"]) + 1
	var amount := int(entry["yield"])
	stone += amount
	_save_counts()
	counts_changed.emit(wood, stone, "stone")
	var base: Transform3D = entry["base"]
	_float_text(base.origin + Vector3(0.0, 1.1, 0.0), "+%d Batu" % amount, Color(0.78, 0.86, 1.0))
	if int(entry["hits"]) >= BLOWS:
		entry["busy"] = true
		entry["gone"] = true
		_break_rock(entry)
	else:
		_shake_rock(entry)


func _shake_tree(entry: Dictionary) -> void:
	var node := entry["node"] as Node3D
	if node == null or not is_instance_valid(node):
		return
	var old: Tween = entry.get("tween")
	if old != null and old.is_valid():
		old.kill()
	var tw := create_tween()
	entry["tween"] = tw
	tw.tween_method(Callable(self, "_shake_tree_at").bind(entry), 0.0, 1.0, 0.5)


func _shake_tree_at(t: float, entry: Dictionary) -> void:
	if bool(entry["busy"]) or not entry.has("node") or not is_instance_valid(entry["node"]):
		return
	var node := entry["node"] as Node3D
	var base: Transform3D = entry["base"]
	var amp := 0.055 * (1.0 - t)
	var wobble := Basis(Vector3.RIGHT, sin(t * 38.0) * amp) * Basis(Vector3(0, 0, 1), cos(t * 31.0) * amp)
	node.transform = Transform3D(wobble * base.basis, base.origin)
	_mirror_far(entry)


func _fall_tree(entry: Dictionary) -> void:
	var node := entry["node"] as MeshInstance3D
	if node == null or not is_instance_valid(node):
		return
	node.remove_from_group("farm_tree")
	var old: Tween = entry.get("tween")
	if old != null and old.is_valid():
		old.kill()
	entry["solid"] = _disable_solid_at(node.global_position)
	var away := node.global_position - player.global_position
	away.y = 0.0
	if away.length() < 0.05:
		away = -player.global_transform.basis.z
		away.y = 0.0
	entry["axis"] = Vector3.UP.cross(away.normalized()).normalized()
	var tw := create_tween()
	entry["tween"] = tw
	tw.tween_method(Callable(self, "_fall_at").bind(entry), 0.0, 1.42, 1.15) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.25)
	tw.tween_method(Callable(self, "_vanish_tree_at").bind(entry), 0.0, 1.0, 1.6) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(Callable(self, "_tree_gone").bind(entry))
	get_tree().create_timer(tree_respawn).timeout.connect(_respawn_tree.bind(entry))


func _fall_at(t: float, entry: Dictionary) -> void:
	if not is_instance_valid(entry.get("node")):
		return
	var node := entry["node"] as Node3D
	var base: Transform3D = entry["base"]
	var axis: Vector3 = entry["axis"]
	node.transform = Transform3D(Basis(axis, t) * base.basis, base.origin)
	_mirror_far(entry)


func _vanish_tree_at(t: float, entry: Dictionary) -> void:
	if not is_instance_valid(entry.get("node")):
		return
	var node := entry["node"] as Node3D
	var base: Transform3D = entry["base"]
	var shrink: float = maxf(0.03, 1.0 - 0.97 * t)
	node.transform = Transform3D(Basis(entry["axis"], 1.42) * base.basis.scaled(Vector3.ONE * shrink),
			base.origin + Vector3(0.0, -0.9 * t, 0.0))
	_mirror_far(entry)


func _tree_gone(entry: Dictionary) -> void:
	if is_instance_valid(entry.get("node")):
		(entry["node"] as Node3D).visible = false


func _respawn_tree(entry: Dictionary) -> void:
	if not is_instance_valid(entry.get("node")) or not bool(entry.get("gone", false)):
		return
	var node := entry["node"] as Node3D
	entry["gone"] = false
	entry["busy"] = false
	entry["hits"] = 0
	node.visible = true
	node.add_to_group("farm_tree")
	var solid: CollisionShape3D = entry.get("solid")
	if solid != null and is_instance_valid(solid):
		solid.disabled = false
	entry["solid"] = null
	var tw := create_tween()
	tw.tween_method(Callable(self, "_grow_tree_at").bind(entry), 0.0, 1.0, 0.8) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _grow_tree_at(t: float, entry: Dictionary) -> void:
	if not is_instance_valid(entry.get("node")):
		return
	var node := entry["node"] as Node3D
	var base: Transform3D = entry["base"]
	var shrink: float = 0.03 + 0.97 * t
	node.transform = Transform3D(base.basis.scaled(Vector3.ONE * shrink),
			base.origin + Vector3(0.0, -0.9 * (1.0 - t), 0.0))
	_mirror_far(entry)


func _mirror_far(entry: Dictionary) -> void:
	if not bool(entry.get("far", false)):
		return
	var node := entry["node"] as Node3D
	if node == null or not is_instance_valid(node):
		return
	for batch_v in entry["batches"]:
		(batch_v as MultiMesh).set_instance_transform(int(entry["mm_index"]), node.transform)


func _shake_rock(entry: Dictionary) -> void:
	var old: Tween = entry.get("tween")
	if old != null and old.is_valid():
		old.kill()
	var tw := create_tween()
	entry["tween"] = tw
	tw.tween_method(Callable(self, "_shake_rock_at").bind(entry), 0.0, 1.0, 0.45)


func _shake_rock_at(t: float, entry: Dictionary) -> void:
	if bool(entry["busy"]):
		return
	var base: Transform3D = entry["base"]
	var many := entry["mm"] as MultiMesh
	var amp := 0.05 * (1.0 - t)
	var wobble := Basis(Vector3.RIGHT, sin(t * 36.0) * amp) * Basis(Vector3(0, 0, 1), cos(t * 29.0) * amp)
	many.set_instance_transform(int(entry["index"]), Transform3D(wobble * base.basis, base.origin))


func _break_rock(entry: Dictionary) -> void:
	var base: Transform3D = entry["base"]
	entry["solid"] = _disable_solid_at(base.origin)
	_debris(entry)
	var tw := create_tween()
	tw.tween_method(Callable(self, "_break_rock_at").bind(entry), 0.0, 1.0, 0.9) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	get_tree().create_timer(rock_respawn).timeout.connect(_respawn_rock.bind(entry))


func _break_rock_at(t: float, entry: Dictionary) -> void:
	var base: Transform3D = entry["base"]
	var many := entry["mm"] as MultiMesh
	var shrink: float = maxf(0.03, 1.0 - 0.96 * t)
	var basis := (Basis(Vector3.UP, t * 0.6) * base.basis).scaled(Vector3.ONE * shrink)
	many.set_instance_transform(int(entry["index"]),
			Transform3D(basis, base.origin + Vector3(0.0, -0.35 * t, 0.0)))


func _respawn_rock(entry: Dictionary) -> void:
	if not bool(entry.get("gone", false)):
		return
	entry["gone"] = false
	entry["busy"] = false
	entry["hits"] = 0
	var solid: CollisionShape3D = entry.get("solid")
	if solid != null and is_instance_valid(solid):
		solid.disabled = false
	entry["solid"] = null
	var tw := create_tween()
	tw.tween_method(Callable(self, "_grow_rock_at").bind(entry), 0.0, 1.0, 0.8) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _grow_rock_at(t: float, entry: Dictionary) -> void:
	var base: Transform3D = entry["base"]
	var many := entry["mm"] as MultiMesh
	var shrink: float = 0.04 + 0.96 * t
	many.set_instance_transform(int(entry["index"]),
			Transform3D(base.basis.scaled(Vector3.ONE * shrink),
					base.origin + Vector3(0.0, -0.35 * (1.0 - t), 0.0)))


func _debris(entry: Dictionary) -> void:
	var mesh := entry.get("mesh") as Mesh
	if mesh == null:
		return
	var base: Transform3D = entry["base"]
	var host: Node = get_parent()
	var start := base.origin + Vector3(0.0, 0.35, 0.0)
	var chunk_scale := base.basis.get_scale() * 0.3
	for i in 4:
		var chunk := MeshInstance3D.new()
		chunk.mesh = mesh
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(chunk)
		chunk.global_position = start
		chunk.scale = chunk_scale
		var dir := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
		if dir.length() < 0.2:
			dir = Vector3.RIGHT
		dir = dir.normalized()
		var vel := dir * randf_range(1.2, 2.2) + Vector3(0.0, randf_range(2.2, 3.2), 0.0)
		var axis := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
		if axis.length() < 0.2:
			axis = Vector3.UP
		axis = axis.normalized()
		var tw := create_tween()
		tw.tween_method(Callable(self, "_debris_at").bind(chunk, start, vel, axis, chunk_scale),
				0.0, 1.0, 0.85)
		tw.tween_callback(Callable(chunk, "queue_free"))


func _debris_at(t: float, chunk: MeshInstance3D, start: Vector3, vel: Vector3, axis: Vector3,
		chunk_scale: Vector3) -> void:
	if not is_instance_valid(chunk):
		return
	var dur := 0.85
	chunk.global_position = start + vel * (t * dur) + Vector3(0.0, -4.9, 0.0) * (t * dur) * (t * dur)
	chunk.basis = Basis(axis, t * 6.0).scaled(chunk_scale * maxf(0.05, 1.0 - 0.9 * t))


func _float_text(at_pos: Vector3, text: String, color: Color) -> void:
	if _font == null:
		var face := FontFile.new()
		face.data = FileAccess.get_file_as_bytes(FONT_PATH)
		_font = face
	var label := Label3D.new()
	label.name = "FloatText"
	label.text = text
	label.font = _font
	label.font_size = 160
	label.pixel_size = 0.004
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = color
	label.outline_size = 28
	label.outline_modulate = Color(0.12, 0.08, 0.05, 0.9)
	get_parent().add_child(label)
	label.global_position = at_pos
	var start_y := label.position.y
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "position:y", start_y + 1.1, 0.9) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, 0.5).set_delay(0.45)
	tw.set_parallel(false)
	tw.tween_callback(Callable(label, "queue_free"))


func _disable_solid_at(pos: Vector3) -> CollisionShape3D:
	var best: CollisionShape3D = null
	var best_d := 1.4
	for body in _solid_bodies:
		if body == null or not is_instance_valid(body):
			continue
		for child in body.get_children():
			if child is CollisionShape3D:
				var shape := child as CollisionShape3D
				var d := _xz_dist(pos, shape.global_position)
				if d < best_d:
					best_d = d
					best = shape
	if best != null:
		best.disabled = true
	return best


func _xz_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _load_counts() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		wood = int(cfg.get_value("farm", "wood", 0))
		stone = int(cfg.get_value("farm", "stone", 0))
		coins = int(cfg.get_value("farm", "coins", 0))


func _save_counts() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("farm", "wood", wood)
	cfg.set_value("farm", "stone", stone)
	cfg.set_value("farm", "coins", coins)
	cfg.save(SAVE_PATH)


## The shop spends gathered resources; false when she cannot cover the price.
func spend(wood_cost: int, stone_cost: int) -> bool:
	if wood < wood_cost or stone < stone_cost:
		return false
	wood -= wood_cost
	stone -= stone_cost
	_save_counts()
	counts_changed.emit(wood, stone, "")
	return true


## Coins from selling gathered stock at Lavender's; a purse separate
## from the wood/stone she spends, so selling can never mint resources.
func add_coins(n: int) -> void:
	coins += n
	_save_counts()
	counts_changed.emit(wood, stone, "coins")
