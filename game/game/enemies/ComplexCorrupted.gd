extends CharacterBody3D
## Six-legged machine that guards one spot of the arena: it chases on sight,
## slams with its arms up close, lashes a bolt with its tail when she backs off,
## and returns a few seconds after dying. Model built by
## tools/build_complex_corrupted.py. Same damage interface as SkeletonEnemy.
signal defeated(enemy: Node3D)
const WORLD_ART := preload("res://game/world/WorldArt.gd")
const MODEL := "res://game/enemies/ComplexCorrupted.glb"
const TOON := preload("res://game/characters/zhao_toon.gdshader")
const OUTLINE := preload("res://game/characters/zhao_outline.gdshader")
const LOOPS := ["Idle", "Walk"]
const SIGHT := 10.5 # Starts the chase.
const LOSE_SIGHT := 17.0
const LEASH := 16.0 # From its post.
const STOP_AT := 1.75
const WALK_CLIP_SPEED := 1.5 # The feet are planted at this speed.
const RUN_SPEED := 2.3
const SLAM_TIME := 0.80
const SLAM_REACH := 2.7
const LASH_TIME := 1.70
const LASH_RANGE := 9.0
const LASH_COOLDOWN := 6.0
const BOLT_TIME := 0.55
const BOLT_RADIUS := 1.1
const DAMAGE := 150.0
const RESPAWN_DELAY := 3.0
# Layer 4 is solid for the player only, so the camera and the bolts ignore it.
const SOLID_LAYER := 8

var player: CharacterBody3D
var max_hp := 120.0
var hp := max_hp
var dead := false
# Read by the HUD and by the sword: this body is larger than a skeleton.
var bar_height := 3.05
var hit_radius := 0.95
var home := Vector3.ZERO
var state := "idle" # idle, chase, return, attack, hit, dead, sunk, born
var clock := 0.0 # Time in the current state.
var cooldown := 0.0
var lash_cooldown := 2.5
var animator: AnimationPlayer
var visual: Node3D
var skeleton: Skeleton3D
var clip := ""
var _struck := false
var _next_left := true
var _staggers := 0
var _armour := 0.0
var _calm := 0.0
var _flash := 0.0
var _shove := Vector3.ZERO
var _material: ShaderMaterial
var _bolt: MeshInstance3D
var _halo: Sprite3D
var _bolt_age := -1.0
var _bolt_from := Vector3.ZERO
var _bolt_to := Vector3.ZERO

func configure(target: CharacterBody3D) -> void:
	player = target
	home = global_position
	collision_mask = 1
	player.collision_mask |= SOLID_LAYER
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.95
	shape.height = 2.2
	collider.shape = shape
	collider.position.y = 1.1
	add_child(collider)
	_load_model()
	_build_bolt()
	_face_player(1.0)
	_become_solid(true)
	_enter("idle")

func _load_model() -> void:
	var document := GLTFDocument.new()
	var gltf := GLTFState.new()
	var error := document.append_from_buffer(FileAccess.get_file_as_bytes(MODEL), "", gltf)
	if error != OK:
		push_error("Complex Corrupted model failed to load: %d" % error)
		return
	visual = document.generate_scene(gltf) as Node3D
	visual.name = "ComplexCorruptedModel"
	add_child(visual)
	animator = visual.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	skeleton = visual.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	# Bones a clip does not move go back to the standing pose, also when a hit
	# cuts another clip short.
	animator.deterministic = true
	for looped: String in LOOPS:
		animator.get_animation(looped).loop_mode = Animation.LOOP_LINEAR
	var body := visual.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	body.mesh = WORLD_ART.with_far_versions(body.mesh, [0.03, 0.07])
	body.extra_cull_margin = 1.5
	var original := body.mesh.surface_get_material(0) as BaseMaterial3D
	var texture := original.albedo_texture
	var image := texture.get_image()
	if not image.has_mipmaps():
		image.generate_mipmaps()
		texture = ImageTexture.create_from_image(image)
	# The character shaders already on the phone; one surface, one texture.
	_material = ShaderMaterial.new()
	_material.shader = TOON
	_material.set_shader_parameter("albedo_tex", texture)
	var line := ShaderMaterial.new()
	line.shader = OUTLINE
	_material.next_pass = line
	body.set_surface_override_material(0, _material)

func _build_bolt() -> void:
	_bolt = MeshInstance3D.new()
	_bolt.name = "TailBolt"
	var ball := SphereMesh.new()
	ball.radius = 0.09
	ball.height = 0.18
	ball.radial_segments = 10
	ball.rings = 5
	_bolt.mesh = ball
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.85, 1.0, 0.55)
	_bolt.material_override = material
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.top_level = true
	_bolt.visible = false
	add_child(_bolt)
	# Soft halo in the green of the machine's own tail.
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0.55, 1.0, 0.12, 0.9), Color(0.25, 0.8, 0.05, 0.28), Color(0.1, 0.5, 0.0, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var glow := GradientTexture2D.new()
	glow.gradient = fade
	glow.width = 64
	glow.height = 64
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	_halo = Sprite3D.new()
	_halo.texture = glow
	_halo.pixel_size = 0.016
	_halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.top_level = true
	_halo.visible = false
	add_child(_halo)

func _become_solid(on: bool) -> void:
	collision_layer = 2 | SOLID_LAYER if on else 0
	if on:
		add_to_group("targetable_enemies")
	else:
		remove_from_group("targetable_enemies")

func _play(next: String, blend := 0.18, speed := 1.0) -> void:
	if animator == null:
		return
	if clip != next or not next in LOOPS:
		animator.play(next, blend)
		animator.seek(0.0)
		clip = next
	animator.speed_scale = speed

func _enter(next: String) -> void:
	state = next
	clock = 0.0
	if next != "chase" and next != "return":
		velocity = Vector3.ZERO

func _to_player() -> Vector3:
	var offset := player.global_position - global_position
	offset.y = 0.0
	return offset

func _face_player(weight: float) -> void:
	_face(_to_player(), weight)

func _face(direction: Vector3, weight: float) -> void:
	if direction.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), minf(1.0, weight))

func _player_alive() -> bool:
	return float(player.get("health")) > 0.0

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or animator == null:
		return
	clock += delta
	cooldown = maxf(0.0, cooldown - delta)
	lash_cooldown = maxf(0.0, lash_cooldown - delta)
	_armour = maxf(0.0, _armour - delta)
	_calm += delta
	if _calm > 2.0:
		_staggers = 0
	_update_reaction(delta)
	_update_bolt(delta)
	var offset := _to_player()
	var distance := offset.length()
	# Far away nobody sees it move, so its skeleton costs nothing.
	animator.active = distance < 45.0
	match state:
		"idle":
			_play("Idle", 0.25)
			if _player_alive() and distance < SIGHT:
				_enter("chase")
		"chase":
			_chase(offset, distance, delta)
		"return":
			var back := home - global_position
			back.y = 0.0
			if _player_alive() and distance < SIGHT and back.length() < LEASH * 0.5:
				_enter("chase")
			elif back.length() < 0.25:
				_enter("idle")
			else:
				_walk(back.normalized(), WALK_CLIP_SPEED, delta)
		"attack":
			_attack(offset, distance, delta)
		"hit":
			if clock >= 0.62:
				_enter("chase")
		"dead":
			if clock > 4.6:
				_enter("sunk")
		"sunk":
			visual.position.y = -2.6 * smoothstep(0.0, 0.9, clock)
			visual.visible = clock < 0.9
			if clock > 0.9 + RESPAWN_DELAY and _player_alive():
				_respawn()
		"born":
			# Visible again, so it can be hurt again; rising takes 2.6 s.
			if collision_layer == 0 and clock >= 0.3:
				_become_solid(true)
			if clock >= 2.6:
				_enter("idle")

func _walk(direction: Vector3, speed: float, delta: float) -> void:
	_face(direction, delta * 5.0)
	_play("Walk", 0.2, speed / WALK_CLIP_SPEED)
	velocity = direction * speed
	move_and_slide()
	if get_parent().has_method("ground_at"): # The beach slopes.
		global_position.y = get_parent().call("ground_at", Vector2(global_position.x, global_position.z))

func _chase(offset: Vector3, distance: float, delta: float) -> void:
	if not _player_alive() or distance > LOSE_SIGHT or global_position.distance_to(home) > LEASH:
		_enter("return")
		return
	var facing := global_basis.z.dot(offset.normalized())
	if distance < STOP_AT + 0.35 and cooldown <= 0.0 and facing > 0.7:
		_start("Attack_L" if _next_left else "Attack_R")
		_next_left = not _next_left
	elif distance > 3.6 and distance < LASH_RANGE and lash_cooldown <= 0.0 and facing > 0.9:
		_start("Range_Attack")
		lash_cooldown = LASH_COOLDOWN
	elif distance > STOP_AT:
		# Hurries over open ground, slows down for the last steps.
		_walk(offset.normalized(), lerpf(WALK_CLIP_SPEED, RUN_SPEED, clampf((distance - 2.5) / 3.0, 0.0, 1.0)), delta)
	else:
		velocity = Vector3.ZERO
		_face_player(delta * 4.0)
		_play("Idle", 0.25)

func _start(attack: String) -> void:
	_enter("attack")
	_struck = false
	_play(attack, 0.12)

func _attack(offset: Vector3, distance: float, delta: float) -> void:
	var ranged := clip == "Range_Attack"
	var moment := LASH_TIME if ranged else SLAM_TIME
	if clock < moment - 0.2:
		_face(offset, delta * (4.0 if ranged else 3.0)) # Locks its aim just before the blow.
	if not _struck and clock >= moment:
		_struck = true
		if ranged:
			_launch_bolt()
		elif distance < SLAM_REACH and global_basis.z.dot(offset.normalized()) > 0.2:
			player.call("receive_enemy_damage", DAMAGE)
	if clock >= (3.1 if ranged else 2.1):
		cooldown = 0.9
		_enter("chase")

func _launch_bolt() -> void:
	var tail := skeleton.find_bone("Skn_Tail_12")
	_bolt_from = skeleton.global_transform * skeleton.get_bone_global_pose(tail).origin
	# Where she is heading, so walking straight is not enough but a dash is.
	_bolt_to = player.global_position + Vector3(player.velocity.x, 0.0, player.velocity.z) * BOLT_TIME * 0.6 + Vector3.UP * 0.5
	_bolt_age = 0.0

func _update_bolt(delta: float) -> void:
	if _bolt_age < 0.0:
		return
	var before := _bolt_age
	_bolt_age += delta
	var t := minf(_bolt_age / BOLT_TIME, 1.0)
	_bolt.visible = true
	_bolt.global_position = _bolt_from.lerp(_bolt_to, t)
	_halo.visible = true
	_halo.global_position = _bolt.global_position
	_halo.scale = Vector3.ONE
	_halo.modulate.a = 1.0
	if t < 1.0:
		var along := (_bolt_to - _bolt_from).normalized()
		var side := along.cross(Vector3.UP).normalized()
		_bolt.global_basis = Basis(side, along * 3.2, side.cross(along))
		return
	if before < BOLT_TIME:
		var miss := player.global_position + Vector3.UP * 0.5 - _bolt_to
		miss.y = 0.0
		if miss.length() < BOLT_RADIUS:
			player.call("receive_enemy_damage", DAMAGE)
	# A short soft green flash marks where it landed.
	var fade := (_bolt_age - BOLT_TIME) / 0.22
	_bolt.visible = false
	_halo.scale = Vector3.ONE * lerpf(1.2, 2.6, minf(fade, 1.0))
	_halo.modulate.a = clampf(1.0 - fade, 0.0, 1.0)
	if fade >= 1.0:
		_halo.visible = false
		_bolt_age = -1.0

func _update_reaction(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		var heat := 1.0 + 1.6 * _flash / 0.12
		_material.set_shader_parameter("albedo_tint", Color(heat, heat, heat))
	if state != "sunk" and _shove != Vector3.ZERO:
		_shove *= exp(-delta * 11.0)
		if _shove.length_squared() < 0.00001:
			_shove = Vector3.ZERO
		visual.position = global_basis.inverse() * _shove

func receive_fireball_hit(amount: float, _source: Object, _point: Vector3, direction: Vector3) -> void:
	if dead:
		return
	hp = maxf(0.0, hp - amount)
	get_tree().call_group("combat_hud", "show_damage", self, amount)
	_flash = 0.12
	_shove = Vector3(direction.x, 0.0, direction.z).normalized() * 0.16
	_calm = 0.0
	if hp <= 0.0:
		dead = true
		_become_solid(false)
		_enter("dead")
		_play("Death", 0.1)
		defeated.emit(self)
	elif _armour <= 0.0 and state != "born":
		# A long combo stops staggering it for a moment, so it can fight back.
		_staggers += 1
		if _staggers >= 5:
			_staggers = 0
			_armour = 3.0
		_enter("hit")
		_play("Hit", 0.06)
	elif state == "idle":
		_enter("chase")

func _respawn() -> void:
	global_position = home
	visual.position = Vector3.ZERO
	visual.visible = true
	_shove = Vector3.ZERO
	hp = max_hp
	dead = false
	_staggers = 0
	_armour = 0.0
	cooldown = 0.0
	lash_cooldown = 2.5
	_face_player(1.0)
	_enter("born")
	_play("Born", 0.0, 1.2)
