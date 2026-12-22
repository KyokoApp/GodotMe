extends Node3D
## Small connected exploration area. Defeated enemies return after resting.
const ENEMY := "res://game/enemies/ArenaEnemy.gd"
const SPAWNS := [Vector3(-5, 0, 0), Vector3(5, 0, -7), Vector3(-6, 0, -15), Vector3(3, 0, -21)]
const FIRE := Vector3(0, 0, -6)
var player: CharacterBody3D
var lit := false
var respawn := Vector3(0, 0.05, 8)
var death_delay := 0.0
var message := "JALUR ABU"
var message_time := 4.0

func configure(hero: CharacterBody3D) -> void:
	player = hero
	if not get_tree().root.has_meta("arena_test_mode"):
		spawn_enemies()

func spawn_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("arena_enemies"):
		enemy.remove_from_group("arena_enemies")
		enemy.queue_free()
	for pos in SPAWNS:
		var enemy := CharacterBody3D.new()
		enemy.name = "WanderingEnemy"
		enemy.set_script(load(ENEMY))
		get_parent().add_child(enemy)
		enemy.global_position = pos
		enemy.call("configure", player, false)
		enemy.set("home", pos)

func can_interact() -> bool:
	return is_instance_valid(player) and player.hp > 0.0 and Vector2(player.global_position.x - FIRE.x, player.global_position.z - FIRE.z).length() < 2.8

func interact() -> void:
	if not can_interact():
		return
	lit = true
	respawn = FIRE + Vector3(1.5, 0.05, 0.0)
	player.hp = player.max_hp
	player.stamina = player.max_stamina
	spawn_enemies()
	message = "API UNGGUN DINYALAKAN · HP PULIH"
	message_time = 3.0
	var flame := get_parent().get_node_or_null("ExplorationScenery/Bonfire/Flame") as Node3D
	if flame != null:
		flame.visible = true

func _physics_process(delta: float) -> void:
	message_time = maxf(0.0, message_time - delta)
	if player.hp <= 0.0:
		death_delay += delta
		if death_delay >= 1.0:
			player.call("reset_arena_player")
			player.global_position = respawn
			spawn_enemies()
			message = "KEMBALI KE API UNGGUN" if lit else "KEMBALI KE AWAL JALUR"
			message_time = 3.0
			death_delay = 0.0
