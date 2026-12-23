extends SceneTree
## Prints the sword tip height above the ground for every tick of every attack.
var _player

func _initialize() -> void:
	call_deferred("_run")

func _record(label: String, ticks: int) -> void:
	var last: Vector3 = _player._zhao.sword_tip_position()
	for i in ticks:
		await physics_frame
		var tip: Vector3 = _player._zhao.sword_tip_position()
		var grip: Vector3 = _player._zhao.sword_grip_position()
		var move: Vector3 = (tip - last) * 60.0
		last = tip
		print("TIP %s %d %s t=%.3f strikes=%d body=%.2f tip=%.3f grip=%.3f h=%.1f v=%.1f fwd=%.2f" % [label, i, _player._zhao.action_clip(), _player._zhao.action_position(), _player._sword_strikes, _player.global_position.y, tip.y, grip.y, Vector2(move.x, move.z).length(), move.y, (tip - _player.global_position).dot(_player._visual.global_basis.z)])

func _run() -> void:
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 90:
		await physics_frame
	_player = scene.find_child("Player", true, false)
	for step in 5:
		_player.request_sword_attack()
		await _record("combo%d" % (step + 1), 55 if step < 4 else 150)
	await _record("rest", 60)
	_player.request_evade()
	await _record("dash", 5)
	_player.request_sword_attack()
	await _record("rush", 80)
	for skill in 2:
		for i in 200:
			await physics_frame
		_player.select_skill(skill)
		_player.request_shot()
		await _record("skill%d" % skill, 190)
	print("BLADE_PROBE_OK")
	quit(0)
