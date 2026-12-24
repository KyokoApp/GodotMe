extends CharacterBody3D
## What the large monsters share: the model and its shaders, guarding one spot,
## chasing on sight, staggering, falling, sinking away and returning a few seconds
## later with full HP. ComplexCorrupted.gd, Dullahan.gd and WaterMonster.gd add
## their own attacks, effects and sounds.
signal defeated(enemy: Node3D)
const WORLD_ART := preload("res://game/world/WorldArt.gd")
const TOON := preload("res://game/characters/zhao_toon.gdshader")
const OUTLINE := preload("res://game/characters/zhao_outline.gdshader")
const VFX := preload("res://game/enemies/MonsterVfx.gd")
const SOUNDS := preload("res://game/enemies/MonsterSounds.gd")
const LOOPS := ["Idle", "Walk", "Run"]
const STAGGER_TIME := 0.62
const OPEN_TIME := 1.7 # Reeling from a parry: a little longer than her counter waits.
const RESPAWN_DELAY := 3.0
# Layer 4 is solid for the player only, so the camera and the bolts ignore it.
const SOLID_LAYER := 8

# Set by each monster in _init().
var model := ""
var body_radius := 0.95
var body_height := 2.2
var sight := 10.5 # Starts the chase.
var lose_sight := 17.0
var leash := 16.0 # From its post.
var walk_speed := 1.5 # The feet of the walk clip are planted at this speed.
var down_time := 4.6 # From the last blow until it sinks.
var sink_depth := 2.6
var born_time := 2.6
var born_speed := 1.2
var solid_at := 0.3 # Of its return: from then on it can be hurt.
var gate_size := 1.9
var growl_gap := 9.0

var player: CharacterBody3D
var max_hp := 120.0
var hp := max_hp
var dead := false
# Read by the HUD and by the sword: these bodies are wide and tall.
var bar_height := 3.05
var hit_radius := 0.95
var home := Vector3.ZERO
var state := "idle" # idle, chase, return, attack, hit, dead, sunk, born
var clock := 0.0 # Time in the current state.
var cooldown := 0.0
var animator: AnimationPlayer
var visual: Node3D
var skeleton: Skeleton3D
var vfx: Node3D
var sounds: Node3D
var clip := ""
var _staggers := 0
var _armour := 0.0
var _calm := 0.0
var _flash := 0.0
var _growl := 4.0
var _shove := Vector3.ZERO
var _daze := STAGGER_TIME
var _recoil := Vector3.ZERO # Speed at which a parry throws it back.
var _material: ShaderMaterial

func configure(target: CharacterBody3D) -> void:
	player = target
	home = global_position
	collision_mask = 1
	player.collision_mask |= SOLID_LAYER
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = body_radius
	shape.height = body_height
	collider.shape = shape
	collider.position.y = body_height * 0.5
	add_child(collider)
	_load_model()
	vfx = _make_vfx()
	add_child(vfx)
	sounds = SOUNDS.new()
	add_child(sounds)
	_equip()
	_face_player(1.0)
	_become_solid(true)
	_enter("idle")

func _make_vfx() -> Node3D:
	return VFX.new()

# Prepares the effects and sounds of this monster.
func _equip() -> void:
	pass

# Its own behaviour while it is after her and while it strikes.
func _chase(_offset: Vector3, _distance: float, _delta: float) -> void:
	pass

func _attack(_offset: Vector3, _distance: float, _delta: float) -> void:
	pass

# Feeds the ribbon behind the weapon; called while one is drawn.
func _swing(_delta: float) -> void:
	pass

# The clip and the sounds of a blow that staggers it, of its death and return.
func _reel(_from_front: bool) -> void:
	_play("Hit", 0.06)

func _fall(_from_front: bool) -> void:
	_play("Death", 0.1)

func _rise() -> void:
	pass

func _say_growl() -> void:
	pass

## World seconds until a blow that is on its way reaches her, INF when none would.
func blow_in() -> float:
	return INF

## Where the star that announces a blow lights up.
func glint_at() -> Vector3:
	return global_position + Vector3.UP * bar_height * 0.62 + _to_player().normalized() * body_radius * 0.7

## Is that blow a shot? Then she stands her ground instead of stepping in.
func blow_flies() -> bool:
	return false

## Her blade stopped the blow: it reels back and stays open for a while.
func parried(push: Vector3) -> void:
	if dead or state in ["sunk", "born"]:
		return
	_armour = 0.0
	_staggers = 0
	_calm = 0.0
	_enter("hit")
	_reel(true)
	animator.speed_scale = 0.6
	_daze = OPEN_TIME
	_recoil = push
	_flash = 0.12
	cooldown = maxf(cooldown, OPEN_TIME + 0.4)

func _load_model() -> void:
	var document := GLTFDocument.new()
	var gltf := GLTFState.new()
	var error := document.append_from_buffer(FileAccess.get_file_as_bytes(model), "", gltf)
	if error != OK:
		push_error("%s failed to load: %d" % [model, error])
		return
	visual = document.generate_scene(gltf) as Node3D
	visual.name = name + "Model"
	add_child(visual)
	animator = visual.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	skeleton = visual.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	# Bones a clip does not move go back to the standing pose, also when a hit
	# cuts another clip short.
	animator.deterministic = true
	for looped: String in LOOPS:
		if animator.has_animation(looped):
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
	_daze = STAGGER_TIME
	_recoil = Vector3.ZERO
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
	_armour = maxf(0.0, _armour - delta)
	_calm += delta
	if _calm > 2.0:
		_staggers = 0
	_update_reaction(delta)
	_update_extras(delta)
	var offset := _to_player()
	var distance := offset.length()
	# Far away nobody sees it move, so its skeleton costs nothing.
	animator.active = distance < 45.0
	match state:
		"idle":
			_play("Idle", 0.25)
			if _player_alive() and distance < sight:
				_enter("chase")
		"chase":
			_chase(offset, distance, delta)
		"return":
			var back := home - global_position
			back.y = 0.0
			if _player_alive() and distance < sight and back.length() < leash * 0.5:
				_enter("chase")
			elif back.length() < 0.25:
				_enter("idle")
			else:
				_go_home(back, delta)
		"attack":
			_attack(offset, distance, delta)
		"hit":
			if _recoil != Vector3.ZERO:
				_move(_recoil * delta, delta)
				_recoil = _recoil.move_toward(Vector3.ZERO, delta * 14.0)
			if clock >= _daze:
				_enter("chase")
		"dead":
			if clock > down_time:
				_enter("sunk")
				vfx.call("gate", global_position, gate_size, false)
		"sunk":
			visual.position.y = -sink_depth * smoothstep(0.0, 0.9, clock)
			visual.visible = clock < 0.9
			if clock > 0.9 + RESPAWN_DELAY and _player_alive():
				_respawn()
		"born":
			# Visible again, so it can be hurt again; rising takes a while.
			if collision_layer == 0 and clock >= solid_at:
				_become_solid(true)
			if clock >= born_time:
				_enter("idle")
	if state == "attack" or vfx.trails.any(func(trail: Node) -> bool: return trail.is_drawing()):
		_swing(delta)
	elif not vfx.trails.is_empty():
		vfx.call("rest")
	sounds.call("follow", clip, clock)
	if state in ["idle", "chase", "return"] and distance < 22.0:
		_growl -= delta
		if _growl <= 0.0:
			_growl = growl_gap * randf_range(0.8, 1.7)
			_say_growl()

func _go_home(back: Vector3, delta: float) -> void:
	_walk(back.normalized(), walk_speed, delta)

func _update_extras(_delta: float) -> void:
	pass

func _bone_point(bone: String, local := Vector3.ZERO) -> Vector3:
	return skeleton.global_transform * (skeleton.get_bone_global_pose(skeleton.find_bone(bone)) * local)

# Steps forward or back over the ground without leaving it.
func _move(motion: Vector3, delta: float) -> void:
	velocity = motion / delta
	move_and_slide()
	velocity = Vector3.ZERO
	_keep_on_ground()

func _keep_on_ground() -> void:
	if get_parent().has_method("ground_at"): # The beach slopes.
		global_position.y = get_parent().call("ground_at", Vector2(global_position.x, global_position.z))

func _walk(direction: Vector3, speed: float, delta: float, gait := "Walk", gait_speed := 0.0) -> void:
	_face(direction, delta * 5.0)
	_play(gait, 0.2, speed / (gait_speed if gait_speed > 0.0 else walk_speed))
	velocity = direction * speed
	move_and_slide()
	_keep_on_ground()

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

func receive_fireball_hit(amount: float, _source: Object, point: Vector3, direction: Vector3) -> void:
	if dead:
		return
	hp = maxf(0.0, hp - amount)
	get_tree().call_group("combat_hud", "show_damage", self, amount)
	_flash = 0.12
	_shove = Vector3(direction.x, 0.0, direction.z).normalized() * 0.16
	_calm = 0.0
	var from_front := _shove.dot(global_basis.z) <= 0.0
	vfx.call("hurt", point, _shove.normalized())
	if hp <= 0.0:
		dead = true
		_become_solid(false)
		_enter("dead")
		_fall(from_front)
		defeated.emit(self)
	elif _armour <= 0.0 and state != "born":
		# A long combo stops staggering it for a moment, so it can fight back.
		_staggers += 1
		if _staggers >= 5:
			_staggers = 0
			_armour = 3.0
		_enter("hit")
		_reel(from_front)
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
	_face_player(1.0)
	_enter("born")
	_play("Born", 0.0, born_speed)
	vfx.call("rest")
	vfx.call("gate", global_position, gate_size, true)
	_rise()
