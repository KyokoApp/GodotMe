extends Node3D
## Farming tools: her sword blows land on the trees and rocks around the
## island. A chop shakes the tree and pays 3 wood, a blow shakes the rock
## and pays 2 stone; the sixth blow fells the tree (it tips over and sinks
## away) or breaks the rock (chunks fly, then it crumbles away). Counts are
## kept in user://farm.cfg and announced for the HUD counters.

signal counts_changed(wood: int, stone: int, kind: String)

const SAVE_PATH := "user://farm.cfg"
const TREE_RANGE := 2.6
const ROCK_RANGE := 2.3
const BLOWS := 6 # Strikes before a tree falls or a rock breaks.

var player: CharacterBody3D
var wood := 0
var stone := 0

var _trees: Array = [] # {node, base_rot, hits, busy, tween}
var _rocks: Array = [] # {mm, index, mesh, base, hits, busy, dead, tween}
var _solids: StaticBody3D
var _last_strikes := 0
var _scanned := false


func _ready() -> void:
	name = "Farming"
	_load_counts()
	_solids = get_parent().get_node_or_null("Solids") as StaticBody3D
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
	for node in get_tree().get_nodes_in_group("farm_tree"):
		if node is MeshInstance3D and is_instance_valid(node):
			_trees.append({"node": node, "base_rot": node.rotation, "hits": 0, "busy": false})
	if _trees.is_empty():
		return # The nature may not be built yet; the next frame retries.
	_rocks.clear()
	var nature := get_parent().get_node_or_null("Nature")
	if nature != null:
		for child in nature.get_children():
			if child is MultiMeshInstance3D and child.name.begins_with("Rock_"):
				var batch := child as MultiMeshInstance3D
				var many := batch.multimesh
				if many == null:
					continue
				for i in many.instance_count:
					_rocks.append({
						"mm": many, "index": i, "mesh": many.mesh,
						"base": many.get_instance_transform(i),
						"hits": 0, "busy": false, "dead": false})
	_scanned = true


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
		if bool(entry["busy"]) or not is_instance_valid(entry["node"]):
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
		if bool(entry["busy"]) or bool(entry["dead"]):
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
	print("FARMDBG hit from ", from, " tree=", best_tree_d if not best_tree.is_empty() else -1.0, " treehits=", int(best_tree.get("hits", -1)) if not best_tree.is_empty() else -1, " rock=", best_rock_d if not best_rock.is_empty() else -1.0, " rockhits=", int(best_rock.get("hits", -1)) if not best_rock.is_empty() else -1)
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
	if bool(entry["busy"]):
		return
	entry["hits"] = int(entry["hits"]) + 1
	wood += 3
	_save_counts()
	counts_changed.emit(wood, stone, "wood")
	if int(entry["hits"]) >= BLOWS:
		entry["busy"] = true
		_fall_tree(entry)
	else:
		_shake_tree(entry)


func _hit_rock(entry: Dictionary) -> void:
	if bool(entry["busy"]):
		return
	entry["hits"] = int(entry["hits"]) + 1
	stone += 2
	_save_counts()
	counts_changed.emit(wood, stone, "stone")
	if int(entry["hits"]) >= BLOWS:
		entry["busy"] = true
		entry["dead"] = true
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
	var base: Vector3 = entry["base_rot"]
	var amp := 0.055 * (1.0 - t)
	node.rotation = Vector3(base.x + sin(t * 38.0) * amp, base.y, base.z + cos(t * 31.0) * amp)


func _fall_tree(entry: Dictionary) -> void:
	var node := entry["node"] as MeshInstance3D
	if node == null or not is_instance_valid(node):
		return
	print("FARMDBG falling tree at ", node.global_position)
	node.remove_from_group("farm_tree")
	_disable_solid_at(node.global_position)
	var parent := node.get_parent()
	if parent == null:
		node.queue_free()
		return
	var pivot := Node3D.new()
	pivot.name = "FallingTree"
	parent.add_child(pivot)
	pivot.global_transform = Transform3D(Basis.IDENTITY, node.global_position)
	var start_local_y := pivot.position.y
	node.reparent(pivot)
	var away := node.global_position - player.global_position
	away.y = 0.0
	if away.length() < 0.05:
		away = -player.global_transform.basis.z
		away.y = 0.0
	var axis := Vector3.UP.cross(away.normalized()).normalized()
	var tw := create_tween()
	tw.tween_method(Callable(self, "_fall_at").bind(pivot, axis), 0.0, 1.42, 1.15) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.25)
	tw.tween_method(Callable(self, "_vanish_at").bind(pivot, start_local_y), 0.0, 1.0, 1.6) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(Callable(pivot, "queue_free"))


func _fall_at(t: float, pivot: Node3D, axis: Vector3) -> void:
	if is_instance_valid(pivot):
		pivot.basis = Basis(axis, t)


func _vanish_at(t: float, pivot: Node3D, start_y: float) -> void:
	if not is_instance_valid(pivot):
		return
	pivot.scale = Vector3.ONE * maxf(0.03, 1.0 - 0.97 * t)
	pivot.position.y = start_y - 0.9 * t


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
	_disable_solid_at(base.origin)
	_debris(entry)
	var tw := create_tween()
	tw.tween_method(Callable(self, "_break_rock_at").bind(entry), 0.0, 1.0, 0.9) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _break_rock_at(t: float, entry: Dictionary) -> void:
	var base: Transform3D = entry["base"]
	var many := entry["mm"] as MultiMesh
	var shrink: float = maxf(0.03, 1.0 - 0.96 * t)
	var basis := (Basis(Vector3.UP, t * 0.6) * base.basis).scaled(Vector3.ONE * shrink)
	many.set_instance_transform(int(entry["index"]),
			Transform3D(basis, base.origin + Vector3(0.0, -0.35 * t, 0.0)))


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


func _disable_solid_at(pos: Vector3) -> void:
	if _solids == null or not is_instance_valid(_solids):
		return
	var best: CollisionShape3D = null
	var best_d := 1.4
	for child in _solids.get_children():
		if child is CollisionShape3D:
			var shape := child as CollisionShape3D
			var d := _xz_dist(pos, shape.global_position)
			if d < best_d:
				best_d = d
				best = shape
	if best != null:
		best.disabled = true


func _xz_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _load_counts() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		wood = int(cfg.get_value("farm", "wood", 0))
		stone = int(cfg.get_value("farm", "stone", 0))


func _save_counts() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("farm", "wood", wood)
	cfg.set_value("farm", "stone", stone)
	cfg.save(SAVE_PATH)
