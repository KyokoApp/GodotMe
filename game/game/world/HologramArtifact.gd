extends Node3D
## One reusable, player-initiated encounter: floating artifact -> scanner -> two water monsters.
const ENEMY_SCRIPT := "res://game/enemies/WaterMonster.gd"
var player: CharacterBody3D
var state := "idle"
var elapsed := 0.0
var spawned := false
var remaining := 0
var crystal: MeshInstance3D
var scanner: MeshInstance3D
var crystal_material: ShaderMaterial
var scanner_material: ShaderMaterial
var enemies: Array[Node3D] = []
# Combat clock for the HUD objectives; negative until the enemies appear.
var combat_time := -1.0
var cleared := false

func configure(target: CharacterBody3D) -> void:
	player = target
	crystal = MeshInstance3D.new()
	crystal.name = "FloatingHologram"
	var diamond := SphereMesh.new()
	diamond.radius = 0.54
	diamond.height = 1.55
	diamond.radial_segments = 4
	diamond.rings = 2
	crystal.mesh = diamond
	crystal_material = ShaderMaterial.new()
	crystal_material.shader = load("res://game/world/hologram.gdshader")
	crystal.material_override = crystal_material
	crystal.position.y = 1.65
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crystal)
	scanner = MeshInstance3D.new()
	scanner.name = "GroundScanner"
	var plane := PlaneMesh.new()
	plane.size = Vector2(16, 16)
	scanner.mesh = plane
	scanner_material = ShaderMaterial.new()
	scanner_material.shader = load("res://game/world/scanner.gdshader")
	scanner.material_override = scanner_material
	scanner.position.y = 0.035
	scanner.visible = false
	scanner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(scanner)

func can_start() -> bool:
	return state == "idle" and is_instance_valid(player) and Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() <= 3.4

func start_fight() -> bool:
	if not can_start():
		return false
	state = "descending"
	elapsed = 0.0
	spawned = false
	remaining = 0
	combat_time = -1.0
	cleared = false
	return true

## Live goals for the HUD: pending, done or failed.
func objectives() -> Array[Dictionary]:
	var goals: Array[Dictionary] = [{"text": "Complete Combat Simulation", "state": "done" if cleared else "pending"}]
	for minutes: int in [4, 2]:
		var late := combat_time > minutes * 60.0
		goals.append({"text": "Finish combat within %dm" % minutes, "state": "failed" if late else ("done" if cleared else "pending")})
	return goals

func _process(delta: float) -> void:
	elapsed += delta
	if remaining > 0:
		combat_time += delta
	if state == "idle":
		crystal.position.y = 1.65 + 0.16 * sin(elapsed * 1.35)
		crystal.rotation.y += delta * 0.65
		crystal.rotation.z = 0.08 * sin(elapsed * 0.9)
		crystal_material.set_shader_parameter("visibility", 1.0)
	elif state == "descending":
		var t := smoothstep(0.0, 1.0, clampf(elapsed / 1.2, 0.0, 1.0))
		crystal.position.y = lerpf(1.65, 0.10, t)
		crystal.rotation.y += delta * lerpf(0.65, 1.5, t)
		crystal_material.set_shader_parameter("visibility", 1.0 - t)
		if elapsed >= 1.2:
			state = "scanning"
			elapsed = 0.0
			crystal.visible = false
			scanner.visible = true
	elif state == "scanning":
		var progress := clampf(elapsed / 2.8, 0.0, 1.0)
		scanner_material.set_shader_parameter("progress", progress)
		if progress >= 0.38 and not spawned:
			spawned = true
			_spawn_enemies()
		if progress >= 1.0:
			scanner.visible = false
			state = "active"
			elapsed = 0.0
	elif state == "cooldown" and elapsed >= 1.2:
		_reset_artifact()

func _spawn_enemies() -> void:
	remaining = 2
	combat_time = 0.0
	for spawn_pos in [Vector3(-3.5, 0, -2.5), Vector3(3.5, 0, -2.5)]:
		var enemy := CharacterBody3D.new()
		enemy.name = "WaterMonster"
		enemy.set_script(load(ENEMY_SCRIPT))
		get_parent().add_child(enemy)
		if get_parent().has_method("ground_contact"):
			get_parent().call("ground_contact", enemy)
		enemy.global_position = global_position + spawn_pos
		enemy.call("configure", player)
		enemy.connect("defeated", _enemy_defeated)
		enemies.append(enemy)

func _enemy_defeated(_enemy: Node3D) -> void:
	remaining = maxi(0, remaining - 1)
	if remaining == 0:
		cleared = true
		state = "cooldown"
		elapsed = 0.0

func cancel_encounter() -> void:
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.remove_from_group("targetable_enemies")
			enemy.queue_free()
	enemies.clear()
	combat_time = -1.0
	cleared = false
	remaining = 0
	_reset_artifact()

func _reset_artifact() -> void:
	state = "idle"
	elapsed = 0.0
	spawned = false
	crystal.visible = true
	scanner.visible = false
	crystal_material.set_shader_parameter("visibility", 1.0)
	scanner_material.set_shader_parameter("progress", 0.0)
