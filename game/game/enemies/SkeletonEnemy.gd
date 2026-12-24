extends CharacterBody3D
## Small test opponent: the fitted PolyOne skeleton plays UAL2 zombie clips.
signal defeated(enemy: Node3D)
const MODEL := "res://game/enemies/SkeletonZombie.glb"
var player: CharacterBody3D
var max_hp := 20.0
var hp := max_hp
var dead := false
var cooldown := 0.0
var attack_time := 0.0
var attack_done := false
var animator: AnimationPlayer
var visual: Node3D
var current := ""
# A resident guards one place of the map; the arena's skeletons always chase.
var resident := false
var home := Vector3.ZERO
var _awake := true
const SIGHT := 9.0
const LOSE_SIGHT := 15.0
const LEASH := 14.0
const RESPAWN_DELAY := 9.0
const OPEN_TIME := 1.7 # Reeling from a parry.
var _daze := 0.0
var _recoil := Vector3.ZERO

func configure(target: CharacterBody3D) -> void:
	player = target
	home = global_position
	_awake = not resident
	collision_layer = 2
	collision_mask = 1
	add_to_group("targetable_enemies")
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.65
	collider.shape = shape
	collider.position.y = 0.825
	add_child(collider)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_buffer(FileAccess.get_file_as_bytes(MODEL), "", state)
	if error != OK:
		push_error("Skeleton model failed to load: %d" % error)
		return
	visual = document.generate_scene(state) as Node3D
	visual.name = "ZombieSkeletonModel"
	add_child(visual)
	var found := visual.find_children("*", "AnimationPlayer", true, false)
	if found.is_empty():
		push_error("Skeleton zombie animations missing")
		return
	animator = found[0] as AnimationPlayer
	_play("Zombie_Idle_Loop" if resident else "Zombie_Walk_Loop")

func _play(clip: String, loop := true) -> void:
	if animator == null or current == clip or not animator.has_animation(clip):
		return
	animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	animator.play(clip, 0.15)
	current = clip

func _physics_process(delta: float) -> void:
	if dead or not is_instance_valid(player):
		return
	cooldown = maxf(0.0, cooldown - delta)
	var delta_to_player := player.global_position - global_position
	delta_to_player.y = 0.0
	var distance := delta_to_player.length()
	if _daze > 0.0:
		_reel(delta)
		return
	if resident and attack_time <= 0.0:
		if animator != null:
			animator.active = distance < 45.0
		var away := home - global_position
		away.y = 0.0
		var alive := float(player.get("health")) > 0.0
		if _awake and (not alive or distance > LOSE_SIGHT or away.length() > LEASH):
			_awake = false
		elif not _awake and alive and distance < SIGHT and away.length() < LEASH * 0.5:
			_awake = true
		if not _awake:
			_go_home(away, delta)
			return
	if distance > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(delta_to_player.x, delta_to_player.z), minf(1.0, delta * 6.0))
	if attack_time > 0.0:
		attack_time -= delta
		if not attack_done and attack_time < 0.5:
			attack_done = true
			if player.has_method("receive_enemy_damage") and (distance < 1.7 or player.call("is_bracing", self)):
				player.call("receive_enemy_damage", 125.0, self)
		velocity = Vector3.ZERO
	elif distance < 1.45 and cooldown <= 0.0:
		attack_time = 1.0
		attack_done = false
		cooldown = 1.8
		_play("Zombie_Scratch", false)
	elif distance > 1.25:
		_play("Zombie_Walk_Loop")
		velocity = delta_to_player.normalized() * 1.1
		move_and_slide()
		_keep_on_ground()
	else:
		velocity = Vector3.ZERO
		_play("Zombie_Idle_Loop")

## World seconds until its scratch reaches her, INF when it would not.
func blow_in() -> float:
	if dead or attack_time <= 0.0 or attack_done or Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() >= 1.7:
		return INF
	return maxf(0.0, attack_time - 0.5)

func blow_flies() -> bool:
	return false

## Her blade stopped the scratch: thrown back, bent over backwards and open.
func parried(push: Vector3) -> void:
	if dead:
		return
	attack_time = 0.0
	cooldown = OPEN_TIME + 0.4
	_daze = OPEN_TIME
	_recoil = push
	_play("Zombie_Idle_Loop")

func _reel(delta: float) -> void:
	_daze = maxf(0.0, _daze - delta)
	velocity = _recoil
	move_and_slide()
	velocity = Vector3.ZERO
	_recoil = _recoil.move_toward(Vector3.ZERO, delta * 14.0)
	_keep_on_ground()
	if visual != null: # There is no hit clip for this one.
		var since := OPEN_TIME - _daze
		visual.rotation.x = -0.5 * smoothstep(0.0, 0.12, since) * smoothstep(0.0, 0.7, _daze)

func _go_home(away: Vector3, delta: float) -> void:
	if away.length() < 0.2:
		velocity = Vector3.ZERO
		_play("Zombie_Idle_Loop")
		return
	rotation.y = lerp_angle(rotation.y, atan2(away.x, away.z), minf(1.0, delta * 6.0))
	_play("Zombie_Walk_Loop")
	velocity = away.normalized() * 1.1
	move_and_slide()
	_keep_on_ground()

func _keep_on_ground() -> void:
	if get_parent().has_method("ground_at"):
		global_position.y = get_parent().call("ground_at", Vector2(global_position.x, global_position.z))

func _respawn() -> void:
	global_position = home
	hp = max_hp
	dead = false
	_daze = 0.0
	if visual != null:
		visual.rotation.x = 0.0
	attack_time = 0.0
	cooldown = 0.0
	_awake = false
	visible = true
	collision_layer = 2
	add_to_group("targetable_enemies")
	_play("Zombie_Idle_Loop")

func receive_fireball_hit(amount: float, _source: Object, _point: Vector3, _direction: Vector3) -> void:
	if dead:
		return
	hp -= amount
	_awake = true
	get_tree().call_group("combat_hud", "show_damage", self, amount)
	if hp <= 0:
		dead = true
		if visual != null:
			visual.rotation.x = 0.0
		remove_from_group("targetable_enemies")
		collision_layer = 0
		_play("Death_Collapse", false)
		defeated.emit(self)
		if resident:
			get_tree().create_timer(2.0).timeout.connect(hide)
			get_tree().create_timer(2.0 + RESPAWN_DELAY).timeout.connect(_respawn)
		else:
			get_tree().create_timer(2.0).timeout.connect(queue_free)
