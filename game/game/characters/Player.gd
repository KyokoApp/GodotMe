extends CharacterBody3D
## Prototype third-person controller. Touch: left stick to move, drag the right
## half to orbit, tap the lower-right button to jump. Desktop: WASD/arrows,
## Space, and drag with the left mouse button to orbit.

const SPEED := 4.8
const ACCEL := 18.0
const DECEL := 24.0 # 4.8 m/s -> 0 in 0.20 seconds
const LEAN_MAX := deg_to_rad(5.0)
const GRAVITY := 20.0
const JUMP_SPEED := 6.5
const STICK_RADIUS := 65.0
# Shooting cooldown for the cube character.
const FIREBALL_DURATION := 0.90
const FIREBALL_RELEASE_TIME := 0.40
# Converge the pet's shoulder-offset shot onto the player's camera-facing line.
const PLAYER_AIM_DISTANCE := 8.0

var world_radius := 17.2
var move_input := Vector2.ZERO
var stick_center := Vector2.ZERO
var stick_knob := Vector2.ZERO
var stick_touch := -1
var look_touch := -1
var _jump_requested := false
var _mouse_looking := false
var _yaw := 0.0
var _pitch := -0.92
var _pivot: Node3D
var _visual: Node3D
var _lpc: Sprite3D
var hp := 100.0
var max_hp := 100.0
var stamina := 100.0
var max_stamina := 100.0
var _invulnerable := 0.0
var _aim_direction := Vector3.FORWARD
var _shot_timer := 0.0
var _spell_fired := false
# Existing fire and the original Binbun fire projectile preset.
const SKILL_NAMES := ["Api Klasik", "Api Binbun", "MagicCold", "MagicThunder", "MagicWater"]
const EFFEKSEER_SKILLS := ["MagicCold", "MagicThunder", "MagicWater"]
const SKILL_TINTS := [Color(1.0, 0.62, 0.18), Color(1.0, 0.72, 0.25), Color(0.65, 0.9, 1.0), Color(1.0, 0.9, 0.25), Color(0.28, 0.7, 1.0)]
var selected_skill := 0
var skill_menu_open := false
var _shot_skill := 0
var _shot_direction := Vector3.FORWARD
var wardrobe_open := false
var _charge_audio: AudioStreamPlayer
var _release_audio: AudioStreamPlayer
var _impact_shake: Tween
var _pet: Node3D

func _ready() -> void:
	var hitbox := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.25
	hitbox.shape = capsule
	hitbox.position.y = 0.625
	add_child(hitbox)

	_visual = Node3D.new()
	_visual.name = "CharacterVisual"
	_visual.rotation.y = PI
	add_child(_visual)
	_lpc = Sprite3D.new()
	_lpc.set_script(load("res://game/characters/LPCVisual.gd"))
	add_child(_lpc)

	_pivot = Node3D.new()
	_pivot.name = "CameraRig"
	_pivot.position.y = 0.9
	add_child(_pivot)
	var spring := SpringArm3D.new()
	spring.name = "SpringArm"
	spring.spring_length = 11.0
	spring.margin = 0.15
	_pivot.add_child(spring)
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 13.5
	camera.near = 0.1
	camera.far = 180.0
	camera.current = true
	spring.add_child(camera)
	_update_camera()
	_pet = Node3D.new()
	_pet.name = "CubePet"
	_pet.set_script(load("res://game/characters/CubePet.gd"))
	add_child(_pet)
	_pet.position = Vector3(0.9, 0.15, 0.35)
	_pet.call("configure", self)
	_charge_audio = _make_sfx("MagicChargeAudio", "res://game/audio/sfx/magic_charge.wav", -6.0)
	_release_audio = _make_sfx("MagicReleaseAudio", "res://game/audio/sfx/magic_release.wav", -5.0)
	process_priority = 100
# Files are small self-generated PCM WAVs loaded directly from the raw PCK.
func _make_sfx(node_name: String, path: String, volume_db: float) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	audio.name = node_name
	audio.volume_db = volume_db
	add_child(audio)
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("SFX tidak ditemukan: " + path)
		return audio
	var bytes := file.get_buffer(file.get_length())
	# Generated WAV is 44-byte RIFF PCM mono 16-bit at 22050 Hz.
	if bytes.size() < 44 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF" or bytes.slice(36, 40).get_string_from_ascii() != "data":
		push_warning("Format SFX tidak dikenali: " + path)
		return audio
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.stereo = false
	stream.data = bytes.slice(44)
	audio.stream = stream
	return audio

func set_move_input(value: Vector2) -> void:
	move_input = value.limit_length(1.0)

func request_jump() -> void:
	if not wardrobe_open:
		_jump_requested = true

func request_shot() -> void:
	if wardrobe_open or skill_menu_open or hp <= 0.0 or stamina < 15.0 or _shot_timer > 0.0 or not is_on_floor() or not is_instance_valid(_pet):
		return
	_shot_direction = _aim_direction
	var nearest: Node3D
	var closest := 9.0
	for enemy in get_tree().get_nodes_in_group("arena_enemies"):
		var offset: Vector3 = enemy.global_position - global_position
		offset.y = 0.0
		if offset.length() < closest:
			closest = offset.length()
			nearest = enemy
	if is_instance_valid(nearest):
		var offset := nearest.global_position - global_position
		offset.y = 0.0
		if offset.length_squared() > 0.001:
			_shot_direction = offset.normalized()
	if not _pet.call("begin_attack", _shot_direction):
		return
	stamina = maxf(0.0, stamina - 15.0)
	_shot_timer = FIREBALL_DURATION
	_shot_skill = selected_skill
	_spell_fired = false
	if _shot_skill == 0:
		_pet.call("show_fire_anticipation")
	if _charge_audio != null and _charge_audio.stream != null:
		_charge_audio.play()

func receive_arena_damage(amount: float) -> void:
	if hp <= 0.0 or _invulnerable > 0.0:
		return
	hp = maxf(0.0, hp - amount)
	if is_instance_valid(_lpc):
		_lpc.call("play_hurt")
	_invulnerable = 0.8
	if hp <= 0.0:
		set_move_input(Vector2.ZERO)
		_shot_timer = 0.0
		_spell_fired = true

func reset_arena_player() -> void:
	hp = max_hp
	stamina = max_stamina
	_invulnerable = 0.0
	_shot_timer = 0.0
	_spell_fired = true
	velocity = Vector3.ZERO
	position = Vector3(0.0, 0.05, 0.0)
	move_input = Vector2.ZERO
	skill_menu_open = false
	stick_touch = -1
	look_touch = -1
	if is_instance_valid(_pet):
		_pet.set("attack_left", 0.0)

func skill_count() -> int:
	return SKILL_NAMES.size()

func skill_name(index: int) -> String:
	return SKILL_NAMES[index] if index >= 0 and index < SKILL_NAMES.size() else ""

func select_skill(index: int) -> void:
	if index >= 0 and index < SKILL_NAMES.size():
		selected_skill = index
		skill_menu_open = false

# Positions follow the mobile action cluster shown in the WuWa and Genshin
# gameplay references. These shared helpers keep artwork and touch targets aligned.
func hud_scale(viewport_size: Vector2) -> float:
	return clampf(minf(viewport_size.x / 1280.0, viewport_size.y / 720.0), 0.45, 1.0)

func attack_button_center(viewport_size: Vector2) -> Vector2:
	var scale := hud_scale(viewport_size)
	return viewport_size - Vector2(215.0, 145.0) * scale

func magic_button_center(viewport_size: Vector2) -> Vector2:
	var scale := hud_scale(viewport_size)
	return viewport_size - Vector2(330.0, 90.0) * scale

func jump_button_center(viewport_size: Vector2) -> Vector2:
	var scale := hud_scale(viewport_size)
	return viewport_size - Vector2(115.0, 245.0) * scale

func skill_button_rect(viewport_size: Vector2) -> Rect2:
	var scale := hud_scale(viewport_size)
	var center := viewport_size - Vector2(330.0, 190.0) * scale
	return Rect2(center - Vector2.ONE * 38.0 * scale, Vector2.ONE * 76.0 * scale)

func skill_menu_rect(viewport_size: Vector2) -> Rect2:
	var scale := hud_scale(viewport_size)
	var width := minf(320.0 * scale, viewport_size.x - 24.0)
	var height := 44.0 * scale + SKILL_NAMES.size() * skill_row_height(viewport_size) + 10.0 * scale
	var anchor := skill_button_rect(viewport_size)
	var left := clampf(anchor.get_center().x - width * 0.5, 12.0, viewport_size.x - width - 12.0)
	return Rect2(Vector2(left, maxf(12.0, anchor.position.y - 12.0 * scale - height)), Vector2(width, height))

func skill_row_height(viewport_size: Vector2) -> float:
	return 54.0 * hud_scale(viewport_size)

func skill_option_rect(viewport_size: Vector2, index: int) -> Rect2:
	var panel := skill_menu_rect(viewport_size)
	var scale := hud_scale(viewport_size)
	var row_height := skill_row_height(viewport_size)
	return Rect2(panel.position + Vector2(10, 44) * scale + Vector2(0, index * row_height), Vector2(panel.size.x - 20 * scale, row_height - 4 * scale))

func _handle_skill_pointer(point: Vector2, viewport_size: Vector2) -> bool:
	if skill_button_rect(viewport_size).has_point(point):
		skill_menu_open = not skill_menu_open
		return true
	if skill_menu_open:
		for i in range(SKILL_NAMES.size()):
			if skill_option_rect(viewport_size, i).has_point(point):
				select_skill(i)
				return true
		# Tap outside closes the picker without firing or moving the camera.
		if not skill_menu_rect(viewport_size).has_point(point):
			skill_menu_open = false
		return true
	return false

func _physics_process(delta: float) -> void:
	var keyboard := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	_invulnerable = maxf(0.0, _invulnerable - delta)
	stamina = minf(max_stamina, stamina + delta * 11.0)
	var requested_input := Vector2.ZERO if wardrobe_open or hp <= 0.0 else (keyboard.normalized() if keyboard.length() > 0.0 else move_input)
	var input := requested_input
	if _shot_timer > 0.0:
		_shot_timer = maxf(0.0, _shot_timer - delta)
	var direction := Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)
	var old_speed := Vector2(velocity.x, velocity.z).length()
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	var target_velocity := direction * SPEED
	var rate := ACCEL if target_velocity.length() > horizontal_velocity.length() else DECEL
	horizontal_velocity = horizontal_velocity.move_toward(target_velocity, rate * delta)
	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif _jump_requested:
		velocity.y = JUMP_SPEED
	_jump_requested = false
	move_and_slide()
	# Semi-open zone boundary (not an arena circle).
	position.x = clampf(position.x, -18.0, 18.0)
	position.z = clampf(position.z, -30.0, 12.0)
	_lpc.call("update_visual", direction, direction.length_squared() > 0.01, _shot_timer, delta)
	# While moving, face the actual travel direction rather than the aim ray.
	# This keeps a forward walk/run cycle aligned with the feet.
	var facing_direction := direction
	var turn_delta := 0.0
	if facing_direction.length_squared() > 0.01:
		_aim_direction = facing_direction.normalized()
		var target_yaw := atan2(facing_direction.x, facing_direction.z)
		turn_delta = angle_difference(_visual.rotation.y, target_yaw)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, minf(1.0, delta * 12.0))
	if _shot_timer > 0.0 and not _spell_fired and _shot_timer <= FIREBALL_DURATION - FIREBALL_RELEASE_TIME:
		_spell_fired = true
		_spawn_spell()
	var accelerating := direction.length_squared() > 0.01 and horizontal_velocity.length() > old_speed + 0.001
	var lean_forward := LEAN_MAX * clampf(direction.length(), 0.0, 1.0) if accelerating else 0.0
	var lean_side := clampf(-turn_delta * 0.14, -LEAN_MAX, LEAN_MAX) if horizontal_velocity.length() > 0.3 and direction.length_squared() > 0.01 else 0.0
	var lean_weight := 1.0 - exp(-delta * 8.0)
	_visual.rotation.x = lerpf(_visual.rotation.x, lean_forward, lean_weight)
	_visual.rotation.z = lerpf(_visual.rotation.z, lean_side, lean_weight)
func _input(event: InputEvent) -> void:
	if wardrobe_open:
		return
	# Touchscreens may also synthesize a mouse event for the same tap. Handling
	# both toggled the picker open and immediately closed it on some devices.
	# Keep the emulated event available to GUI controls; only skip it here.
	if event.device == InputEvent.DEVICE_ID_EMULATION and (event is InputEventMouseButton or event is InputEventMouseMotion or event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _handle_skill_pointer(touch.position, viewport_size):
				get_viewport().set_input_as_handled()
				return
			if touch.position.x < viewport_size.x * 0.46 and touch.position.y > viewport_size.y * 0.40 and stick_touch == -1:
				stick_touch = touch.index
				stick_center = touch.position
				stick_knob = touch.position
			elif touch.position.distance_to(attack_button_center(viewport_size)) <= 60.0 * hud_scale(viewport_size):
				request_shot()
				get_viewport().set_input_as_handled()
			elif touch.position.distance_to(jump_button_center(viewport_size)) <= 48.0 * hud_scale(viewport_size):
				request_jump()
				get_viewport().set_input_as_handled()
			elif touch.position.x >= viewport_size.x * 0.46 and touch.position.y > 85 and look_touch == -1:
				look_touch = touch.index
		else:
			if touch.index == stick_touch:
				stick_touch = -1
				set_move_input(Vector2.ZERO)
			elif touch.index == look_touch:
				look_touch = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == stick_touch:
			var offset := (drag.position - stick_center).limit_length(STICK_RADIUS)
			stick_knob = stick_center + offset
			set_move_input(offset / STICK_RADIUS)
		elif drag.index == look_touch:
			_orbit(drag.relative)
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_E:
				var exploration := get_parent().get_node_or_null("Exploration")
				if exploration != null:
					exploration.call("interact")
			elif key.keycode == KEY_R:
				var arena := get_parent().get_node_or_null("ArenaDirector")
				if arena != null and arena.get("state") in ["victory", "defeat"]:
					arena.call("start_run")
			elif key.keycode == KEY_SPACE:
				request_jump()
			elif key.keycode == KEY_F:
				request_shot()
			elif key.keycode == KEY_G:
				request_shot()
			elif key.keycode == KEY_1:
				select_skill(0)
			elif key.keycode == KEY_2:
				select_skill(1)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed and _handle_skill_pointer(button.position, viewport_size):
				_mouse_looking = false
				get_viewport().set_input_as_handled()
				return
			if button.pressed and button.position.distance_to(attack_button_center(viewport_size)) <= 60.0 * hud_scale(viewport_size):
				request_shot()
				get_viewport().set_input_as_handled()
				return
			if button.pressed and button.position.distance_to(jump_button_center(viewport_size)) <= 48.0 * hud_scale(viewport_size):
				request_jump()
				get_viewport().set_input_as_handled()
				return
			_mouse_looking = button.pressed and not skill_menu_open and button.position.x > viewport_size.x * 0.46
	elif event is InputEventMouseMotion and _mouse_looking:
		_orbit((event as InputEventMouseMotion).relative)

# The fireball starts at the floating cube and travels in physics ticks.
# Targets can opt into damage through Fireball.gd's documented callback.
func _spawn_spell() -> void:
	if _release_audio != null and _release_audio.stream != null:
		_release_audio.play()
	var muzzle: Vector3 = _pet.call("muzzle_position")
	# Aim belongs to the player/camera, not the pet's orientation. Converge
	# horizontally toward a point ahead of the character while preserving the
	# existing ballistic arc and the exact muzzle as the visual origin.
	var aim_point := global_position + _shot_direction * PLAYER_AIM_DISTANCE
	var aligned := Vector3(aim_point.x - muzzle.x, 0.0, aim_point.z - muzzle.z)
	if aligned.length_squared() > 0.001:
		_shot_direction = aligned.normalized()
	var origin: Vector3 = muzzle + _shot_direction * 0.36
	_spawn_release_sparks(origin, SKILL_TINTS[_shot_skill])
	var orb := Node3D.new()
	orb.set_script(load("res://game/characters/Fireball.gd"))
	orb.name = "MagicProjectile"
	get_parent().add_child(orb)
	orb.global_position = origin
	orb.call("launch", _shot_direction, self)
	if _shot_skill == 1:
		var effect := Node3D.new()
		effect.name = "BinbunProjectile"
		effect.set_script(load("res://game/characters/BinbunProjectile.gd"))
		orb.add_child(effect)
		effect.call("configure", orb)
	elif _shot_skill >= 2 and _shot_skill < SKILL_NAMES.size():
		var effect := Node3D.new()
		effect.name = "EffekseerSkill"
		effect.set_script(load("res://game/characters/EffekseerSkill.gd"))
		get_parent().add_child(effect)
		orb.set("fire_impact", false)
		effect.call("configure", EFFEKSEER_SKILLS[_shot_skill - 2], orb)
	else:
		var fire_effects = load("res://game/characters/FireEffects.gd")
		if fire_effects != null:
			fire_effects.add_flames(orb, _shot_direction)
# The visible fireball is the plume attached above; no concentric halo or ring.

# A short, restrained camera impulse only at a nearby actual ground hit.
func on_fireball_ground_hit(point: Vector3) -> void:
	if wardrobe_open or global_position.distance_to(point) > 15.0 or _pivot == null:
		return
	var camera := _pivot.get_node_or_null("SpringArm/Camera3D") as Camera3D
	if camera == null:
		return
	if _impact_shake != null and _impact_shake.is_valid():
		_impact_shake.kill()
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	_impact_shake = create_tween()
	_impact_shake.tween_property(camera, "v_offset", 0.045, 0.025)
	_impact_shake.tween_property(camera, "v_offset", -0.025, 0.045)
	_impact_shake.tween_property(camera, "v_offset", 0.0, 0.07)

# Existing release sparks, not an impact effect.
func _spawn_release_sparks(origin: Vector3, tint: Color) -> void:
	var burst := Node3D.new()
	burst.name = "MagicReleaseSparks"
	get_parent().add_child(burst)
	burst.global_position = origin
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.018, 0.045, 0.018)
	var right := _shot_direction.cross(Vector3.UP).normalized()
	for i in range(6):
		var spark := MeshInstance3D.new()
		spark.mesh = spark_mesh
		spark.material_override = material
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		burst.add_child(spark)
		var angle := TAU * float(i) / 6.0
		var outward := right * cos(angle) + Vector3.UP * sin(angle)
		var tween := spark.create_tween().set_parallel(true)
		tween.tween_property(spark, "position", outward * 0.22 + _shot_direction * 0.10, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(spark, "scale", Vector3.ZERO, 0.28).set_delay(0.09)
	var cleanup := burst.create_tween()
	cleanup.tween_interval(0.40)
	cleanup.tween_callback(burst.queue_free)

func _orbit(_delta: Vector2) -> void:
	# Fixed angled camera keeps controls and arena orientation predictable.
	pass

func _update_camera() -> void:
	if _pivot != null:
		_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
