extends CharacterBody3D
## Prototype third-person controller. Touch: left stick to move, drag the right
## half to orbit, tap the lower-right button to jump. Desktop: WASD/arrows,
## Space, and drag with the left mouse button to orbit.

const MODEL := "res://game/characters/traveller.glb"
const SPEED := 4.8
const ACCEL := 18.0
const DECEL := 24.0 # 4.8 m/s -> 0 in 0.20 seconds
const ANIMATION_BLEND := 0.12
# Measured foot contact speed from the supplied non-root-motion GLB, m/s at 1x.
const JOG_STRIDE_SPEED := 5.9
const WALK_STRIDE_SPEED := 0.98
const LEAN_MAX := deg_to_rad(5.0)
const GRAVITY := 20.0
const JUMP_SPEED := 6.5
const STICK_RADIUS := 65.0
# The pet stays in its flying animation; this is the firing cooldown.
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
var _pitch := -0.20
var _pivot: Node3D
var _visual: Node3D
var _animation: AnimationPlayer
var _active_animation := ""
var _was_on_floor := false
var _landing_time := 0.0
var _shot_timer := 0.0
var _melee_timer := 0.0
var _melee_speed := 1.0
var _melee_charging := false
var _attack_touch := -1
var _attack_mouse := false
var _attack_key := false
var _spell_fired := false
# Existing fire and the original Binbun fire projectile preset.
const SKILL_NAMES := ["Api Klasik", "Api Binbun", "MagicCold", "MagicThunder", "MagicWater"]
const EFFEKSEER_SKILLS := ["MagicCold", "MagicThunder", "MagicWater"]
var selected_skill := 0
var skill_menu_open := false
var _shot_skill := 0
var _shot_direction := Vector3.FORWARD
var wardrobe_open := false
var _source_model: Node3D
var _source_skeleton: Skeleton3D
var _skin_model: Node3D
var _skin_skeleton: Skeleton3D
var _skin_bones: Array[Vector2i] = []
var selected_skin := "mannequin"
var _charge_audio: AudioStreamPlayer
var _release_audio: AudioStreamPlayer
var _impact_shake: Tween
var _pet: Node3D

func _ready() -> void:
	var hitbox := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.65
	hitbox.shape = capsule
	hitbox.position.y = 0.825
	add_child(hitbox)

	_visual = Node3D.new()
	_visual.name = "CharacterVisual"
	_visual.rotation.y = PI
	add_child(_visual)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var result := doc.append_from_buffer(FileAccess.get_file_as_bytes(MODEL), "", state)
	if result == OK:
		var model := doc.generate_scene(state) as Node3D
		if model != null:
			model.name = "TravellerModel"
			_source_model = model
			_visual.add_child(model)
			var players := model.find_children("*", "AnimationPlayer", true, false)
			if not players.is_empty():
				_animation = players[0] as AnimationPlayer
				_play_animation("Idle_Loop")
			var rigs := model.find_children("*", "Skeleton3D", true, false)
			if not rigs.is_empty():
				_source_skeleton = rigs[0] as Skeleton3D
	else:
		push_error("Model karakter gagal dimuat: %d" % result)

	_pivot = Node3D.new()
	_pivot.name = "CameraRig"
	_pivot.position.y = 1.35
	add_child(_pivot)
	var spring := SpringArm3D.new()
	spring.name = "SpringArm"
	spring.spring_length = 5.0
	spring.margin = 0.15
	_pivot.add_child(spring)
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 60.0
	camera.near = 0.1
	camera.far = 180.0
	camera.current = true
	spring.add_child(camera)
	_update_camera()
	_pet = Node3D.new()
	_pet.name = "CubePet"
	_pet.set_script(load("res://game/characters/CubePet.gd"))
	add_child(_pet)
	_pet.call("configure", self)
	_charge_audio = _make_sfx("MagicChargeAudio", "res://game/audio/sfx/magic_charge.wav", -6.0)
	_release_audio = _make_sfx("MagicReleaseAudio", "res://game/audio/sfx/magic_release.wav", -5.0)
	process_priority = 100
	var config := ConfigFile.new()
	if config.load("user://retraveller/appearance.cfg") == OK:
		set_skin(str(config.get_value("appearance", "skin", "mannequin")), false)

# The base bodies share bone names with UAL, but have different rest poses.
# Transfer local rotation deltas instead of substituting animation tracks directly.
func _process(_delta: float) -> void:
	if _source_skeleton == null:
		return
	if _skin_skeleton == null:
		return
	for pair in _skin_bones:
		var source_rest := _source_skeleton.get_bone_rest(pair.x)
		var target_rest := _skin_skeleton.get_bone_rest(pair.y)
		var delta_rotation := source_rest.basis.get_rotation_quaternion().inverse() * _source_skeleton.get_bone_pose_rotation(pair.x)
		_skin_skeleton.set_bone_pose_rotation(pair.y, target_rest.basis.get_rotation_quaternion() * delta_rotation)
		if _source_skeleton.get_bone_name(pair.x) == "root" or _source_skeleton.get_bone_name(pair.x) == "pelvis":
			var delta_position := _source_skeleton.get_bone_pose_position(pair.x) - source_rest.origin
			_skin_skeleton.set_bone_pose_position(pair.y, target_rest.origin + delta_position)

func set_skin(skin: String, save: bool = true) -> bool:
	if skin not in ["mannequin", "male", "female"] or _source_model == null or _source_skeleton == null:
		return false
	var new_model: Node3D
	var new_rig: Skeleton3D
	if skin != "mannequin":
		var path := "res://game/characters/skins/%s.glb" % skin
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if not FileAccess.file_exists(path) or doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state) != OK:
			return false
		new_model = doc.generate_scene(state) as Node3D
		if new_model == null:
			return false
		var rigs := new_model.find_children("*", "Skeleton3D", true, false)
		if rigs.is_empty():
			new_model.free()
			return false
		new_rig = rigs[0] as Skeleton3D
	# Detach the cube before its old visible skeleton is freed.
	if is_instance_valid(_pet):
		_pet.call("reset_hand_follow")
	if _skin_model != null:
		_visual.remove_child(_skin_model)
		_skin_model.queue_free()
	if new_model != null:
		new_model.name = "SelectedSkin"
		_visual.add_child(new_model)
	_skin_model = new_model
	_skin_skeleton = new_rig
	_skin_bones.clear()
	if new_rig != null:
		for i in range(_source_skeleton.get_bone_count()):
			var target_index := new_rig.find_bone(_source_skeleton.get_bone_name(i))
			if target_index >= 0:
				_skin_bones.append(Vector2i(i, target_index))
	_source_model.visible = skin == "mannequin"
	selected_skin = skin
	if is_instance_valid(_pet):
		_pet.call("bind_right_hand", visible_hand_skeleton())
	if save:
		DirAccess.make_dir_recursive_absolute("user://retraveller")
		var config := ConfigFile.new()
		config.set_value("appearance", "skin", skin)
		if config.save("user://retraveller/appearance.cfg") != OK:
			push_warning("Pilihan skin tidak dapat disimpan")
	return true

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

func set_wardrobe_open(value: bool) -> void:
	wardrobe_open = value
	skill_menu_open = false
	stick_touch = -1
	look_touch = -1
	_mouse_looking = false
	move_input = Vector2.ZERO
	_jump_requested = false
	if value:
		velocity.x = 0.0
		velocity.z = 0.0
		_shot_timer = 0.0
		_melee_timer = 0.0
		_melee_charging = false
		_attack_touch = -1
		_attack_mouse = false
		_attack_key = false
		if is_instance_valid(_pet):
			_pet.call("cancel_charge")
			_pet.call("reset_hand_follow")
		if _charge_audio != null:
			_charge_audio.stop()

func set_move_input(value: Vector2) -> void:
	move_input = value.limit_length(1.0)

func request_jump() -> void:
	if not wardrobe_open:
		_jump_requested = true

# A single tap plays only this one original clip. No combo, weapon or damage.
func request_melee() -> void:
	if wardrobe_open or skill_menu_open or _melee_timer > 0.0 or _shot_timer > 0.0 or not is_on_floor() or _animation == null:
		return
	if not _animation.has_animation("Sword_Regular_A"):
		return
	_melee_timer = _animation.get_animation("Sword_Regular_A").length
	_melee_speed = 0.35
	_landing_time = 0.0
	_play_animation("Sword_Regular_A", false)
	_animation.speed_scale = _melee_speed
	if is_instance_valid(_pet):
		_pet.call("begin_hand_follow")

# Input presses hold the first frame until release. request_melee remains a
# one-shot API for scripted captures and existing non-hold callers.
func begin_melee_hold() -> bool:
	if _melee_timer > 0.0:
		return false
	request_melee()
	if _melee_timer <= 0.0:
		return false
	_melee_charging = true
	_melee_speed = 0.0
	_animation.seek(0.0, true)
	_animation.speed_scale = 0.0
	if is_instance_valid(_pet):
		_pet.call("start_charge")
	return true

func release_melee_hold() -> void:
	if not _melee_charging:
		return
	_melee_charging = false
	_melee_speed = 0.35
	_animation.speed_scale = _melee_speed
	if is_instance_valid(_pet):
		_pet.call("release_charge")

func request_shot() -> void:
	if wardrobe_open or skill_menu_open or _melee_timer > 0.0 or _shot_timer > 0.0 or not is_on_floor() or not is_instance_valid(_pet):
		return
	_shot_direction = Basis(Vector3.UP, _yaw) * Vector3.FORWARD
	if not _pet.call("begin_attack", _shot_direction):
		return
	_shot_timer = FIREBALL_DURATION
	_shot_skill = selected_skill
	_spell_fired = false
	if _charge_audio != null and _charge_audio.stream != null:
		_charge_audio.play()

# Skin rigs share names but not rest poses; attach to the currently visible rig.
func visible_hand_skeleton() -> Skeleton3D:
	return _skin_skeleton if is_instance_valid(_skin_skeleton) else _source_skeleton

func right_hand_world_position() -> Vector3:
	return _pet.call("hand_target_world_position") if is_instance_valid(_pet) else global_position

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
	var requested_input := Vector2.ZERO if wardrobe_open else (keyboard.normalized() if keyboard.length() > 0.0 else move_input)
	var input := requested_input
	if _shot_timer > 0.0:
		_shot_timer = maxf(0.0, _shot_timer - delta)
	if _melee_timer > 0.0 and not _melee_charging:
		var clip_time := _animation.current_animation_position if _animation != null else 0.0
		_melee_speed = lerpf(0.35, 1.0, smoothstep(0.09, 0.17, clip_time))
		_melee_timer = maxf(0.0, _melee_timer - delta * _melee_speed)
		if _melee_timer <= 0.0 and is_instance_valid(_pet):
			_pet.call("finish_hand_follow")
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
	# The playable area is circular even though the visual horizon continues.
	var horizontal := Vector2(position.x, position.z).limit_length(world_radius)
	position.x = horizontal.x
	position.z = horizontal.y
	# While moving, face the actual travel direction rather than the aim ray.
	# This keeps a forward walk/run cycle aligned with the feet.
	var facing_direction := direction
	var turn_delta := 0.0
	if facing_direction.length_squared() > 0.01:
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
	var grounded := is_on_floor()
	if grounded and not _was_on_floor and velocity.y <= 0.0:
		_landing_time = 0.22
	_was_on_floor = grounded
	# Shooting belongs to the pet; player locomotion stays independent.
	if not grounded:
		if _melee_timer > 0.0 and is_instance_valid(_pet):
			_pet.call("finish_hand_follow")
		_melee_timer = 0.0
		_melee_charging = false
		_attack_touch = -1
		_attack_mouse = false
		_attack_key = false
		if is_instance_valid(_pet):
			_pet.call("cancel_charge")
		_landing_time = 0.0
		_play_animation("Jump_Start" if velocity.y > 0.0 else "Jump_Loop", velocity.y <= 0.0)
	elif _melee_timer > 0.0:
		_play_animation("Sword_Regular_A", false)
	elif _landing_time > 0.0:
		_landing_time -= delta
		_play_animation("Jump_Land", false)
	elif horizontal_velocity.length() > 0.1:
		if requested_input.length() > 0.1:
			_play_animation("Walk_Loop" if requested_input.length() < 0.55 else "Jog_Fwd_Loop")
		elif _active_animation not in ["Walk_Loop", "Jog_Fwd_Loop"]:
			_play_animation("Jog_Fwd_Loop")
	else:
		_play_animation("Idle_Loop")
	if _animation != null:
		if _active_animation == "Jog_Fwd_Loop":
			_animation.speed_scale = clampf(horizontal_velocity.length() / JOG_STRIDE_SPEED, 0.25, 1.1)
		elif _active_animation == "Walk_Loop":
			_animation.speed_scale = clampf(horizontal_velocity.length() / WALK_STRIDE_SPEED, 0.25, 2.7)
		elif _active_animation == "Sword_Regular_A":
			_animation.speed_scale = _melee_speed
		else:
			_animation.speed_scale = 1.0

func _play_animation(anim_name: String, looping: bool = true) -> void:
	if _animation == null or anim_name == _active_animation:
		return
	if _animation.has_animation(anim_name):
		var animation := _animation.get_animation(anim_name)
		animation.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
		_animation.play(anim_name, ANIMATION_BLEND)
		_active_animation = anim_name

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
				if begin_melee_hold():
					_attack_touch = touch.index
				get_viewport().set_input_as_handled()
			elif touch.position.distance_to(magic_button_center(viewport_size)) <= 43.0 * hud_scale(viewport_size):
				request_shot()
				get_viewport().set_input_as_handled()
			elif touch.position.distance_to(jump_button_center(viewport_size)) <= 48.0 * hud_scale(viewport_size):
				request_jump()
				get_viewport().set_input_as_handled()
			elif touch.position.x >= viewport_size.x * 0.46 and touch.position.y > 85 and look_touch == -1:
				look_touch = touch.index
		else:
			if touch.index == _attack_touch:
				_attack_touch = -1
				release_melee_hold()
				get_viewport().set_input_as_handled()
			elif touch.index == stick_touch:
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
			if key.keycode == KEY_SPACE:
				request_jump()
			elif key.keycode == KEY_F:
				_attack_key = begin_melee_hold()
			elif key.keycode == KEY_G:
				request_shot()
			elif key.keycode == KEY_1:
				select_skill(0)
			elif key.keycode == KEY_2:
				select_skill(1)
		elif not key.pressed and key.keycode == KEY_F and _attack_key:
			_attack_key = false
			release_melee_hold()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if not button.pressed and _attack_mouse:
				_attack_mouse = false
				release_melee_hold()
				get_viewport().set_input_as_handled()
				return
			if button.pressed and _handle_skill_pointer(button.position, viewport_size):
				_mouse_looking = false
				get_viewport().set_input_as_handled()
				return
			if button.pressed and button.position.distance_to(attack_button_center(viewport_size)) <= 60.0 * hud_scale(viewport_size):
				_attack_mouse = begin_melee_hold()
				get_viewport().set_input_as_handled()
				return
			if button.pressed and button.position.distance_to(magic_button_center(viewport_size)) <= 43.0 * hud_scale(viewport_size):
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
	var origin: Vector3 = muzzle + _shot_direction * 0.16
	_spawn_release_sparks(origin)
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
func _spawn_release_sparks(origin: Vector3) -> void:
	var burst := Node3D.new()
	burst.name = "MagicReleaseSparks"
	get_parent().add_child(burst)
	burst.global_position = origin
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.66, 0.20)
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.012
	spark_mesh.height = 0.024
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

func _orbit(delta: Vector2) -> void:
	_yaw -= delta.x * 0.004
	_pitch = clampf(_pitch - delta.y * 0.003, -0.9, 0.25)
	_update_camera()

func _update_camera() -> void:
	if _pivot != null:
		_pivot.rotation = Vector3(_pitch, _yaw, 0.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _melee_charging:
		_attack_touch = -1
		_attack_mouse = false
		_attack_key = false
		release_melee_hold()
