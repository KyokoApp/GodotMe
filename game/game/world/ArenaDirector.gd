extends Node3D
## Two finite waves followed by one boss; no progression or persistence.
const ENEMY_SCRIPT := "res://game/enemies/ArenaEnemy.gd"
var player: CharacterBody3D
var wave := 0
var remaining := 0
var boss: Node3D
var state := "waiting"
var delay := 2.0

func configure(cube_player: CharacterBody3D) -> void:
	player = cube_player
	if get_tree().root.has_meta("arena_test_mode"):
		state = "test_paused"

func start_run() -> void:
	for enemy in get_tree().get_nodes_in_group("arena_enemies"):
		enemy.remove_from_group("arena_enemies")
		enemy.queue_free()
	boss = null
	wave = 0
	remaining = 0
	state = "waiting"
	delay = 2.0
	player.call("reset_arena_player")

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or state in ["victory", "defeat", "test_paused"]:
		return
	if player.get("hp") <= 0.0:
		state = "defeat"
		return
	if state == "waiting":
		delay -= delta
		if delay <= 0.0:
			_spawn_next_wave()

func _spawn_next_wave() -> void:
	wave += 1
	state = "fighting"
	var count := 3 if wave == 1 else (4 if wave == 2 else 1)
	remaining = count
	for i in range(count):
		var enemy := CharacterBody3D.new()
		enemy.name = "ArenaBoss" if wave == 3 else "ArenaEnemy%d_%d" % [wave, i]
		enemy.set_script(load(ENEMY_SCRIPT))
		get_parent().add_child(enemy)
		var angle := TAU * float(i) / float(count) + float(wave) * 0.53
		enemy.global_position = Vector3(cos(angle) * 7.5, 0.0, sin(angle) * 7.5)
		enemy.call("configure", player, wave == 3)
		enemy.connect("defeated", _on_enemy_defeated)
		if wave == 3:
			boss = enemy

func _on_enemy_defeated(_enemy: Node3D) -> void:
	if _enemy == boss:
		boss = null
	if state != "fighting":
		return
	remaining = maxi(0, remaining - 1)
	if remaining == 0:
		if wave >= 3:
			state = "victory"
		else:
			state = "waiting"
			delay = 2.0
