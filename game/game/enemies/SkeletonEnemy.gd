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

func configure(target: CharacterBody3D) -> void:
	player = target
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
	_play("Zombie_Walk_Loop")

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
	if distance > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(delta_to_player.x, delta_to_player.z), minf(1.0, delta * 6.0))
	if attack_time > 0.0:
		attack_time -= delta
		if not attack_done and attack_time < 0.5:
			attack_done = true
			if distance < 1.7 and player.has_method("receive_enemy_damage"):
				player.call("receive_enemy_damage", 125.0)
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
	else:
		velocity = Vector3.ZERO
		_play("Zombie_Idle_Loop")

func receive_fireball_hit(amount: float, _source: Object, _point: Vector3, _direction: Vector3) -> void:
	if dead:
		return
	hp -= amount
	get_tree().call_group("combat_hud", "show_damage", self, amount)
	if hp <= 0:
		dead = true
		remove_from_group("targetable_enemies")
		collision_layer = 0
		_play("Death_Collapse", false)
		defeated.emit(self)
		get_tree().create_timer(2.0).timeout.connect(queue_free)
