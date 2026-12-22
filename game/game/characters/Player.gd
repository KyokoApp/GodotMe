extends CharacterBody3D
## Prototype third-person controller. Touch: left stick to move, drag the right
## half to orbit, tap the lower-right button to dash. Desktop: WASD/arrows,
## Space or Shift to dash, and drag with the left mouse button to orbit.

const MODEL := "res://game/characters/traveller.glb"
const SPEED := 4.8
const ACCEL := 18.0
const DECEL := 24.0 # 4.8 m/s -> 0 in 0.20 seconds
const ANIMATION_BLEND := 0.12
# Approximate contact speeds sampled on the shorter Zhao rig at 1x, m/s.
# The gameplay velocity is unchanged; the shorter steps cycle faster.
const JOG_STRIDE_SPEED := 0.95
const WALK_STRIDE_SPEED := 0.54
const LEAN_MAX := deg_to_rad(8.0)
const GRAVITY := 20.0
const STICK_RADIUS := 65.0
# Actual UAL overhand throw, with projectile released during the forward swing.
const FIREBALL_ANIMATION := "OverhandThrow"
const FIREBALL_DURATION := 1.3333333
const FIREBALL_RELEASE_TIME := 0.38
const CHARGE_WINDUP_TIME := 0.22
const CHARGE_MAX_TIME := 1.5
# Converge the pet's shoulder-offset shot onto the player's camera-facing line.
const PLAYER_AIM_DISTANCE := 8.0

var world_radius := 17.2
var move_input := Vector2.ZERO
var stick_center := Vector2.ZERO
var stick_knob := Vector2.ZERO
var stick_touch := -1
var look_touch := -1
var _mouse_looking := false
var _yaw := 0.0
var _pitch := -0.20
var _pivot: Node3D
var _spring: SpringArm3D
var _camera_distance := 4.8
var _visual: Node3D
var _animation: AnimationPlayer
var _active_animation := ""
var _was_on_floor := false
var _landing_time := 0.0
var _shot_timer := 0.0
var _spell_fired := false
# Existing fire and the original Binbun fire projectile preset.
const SKILL_NAMES := ["Api Klasik", "MagicThunder"]
var selected_skill := 0
var skill_menu_open := false
var _shot_skill := 0
var _shot_direction := Vector3.FORWARD
var wardrobe_open := false
var _source_model: Node3D
var _source_skeleton: Skeleton3D
var _charge_audio: AudioStreamPlayer
var _release_audio: AudioStreamPlayer
var _whoosh_audio: AudioStreamPlayer
var _impact_shake: Tween
var _moving_throw := false
var _charging := false
var _charge_time := 0.0
var _throw_power := 0.0
var auto_aim_enabled := false
var _aim_target: Node3D
var max_health := 100.0
var health := 100.0
var _damage_invulnerability := 0.0
var _attack_touch := -1
var _mouse_charging := false
var _held_spear: Node3D
const SPEAR_VISUAL := preload("res://game/characters/SpearVisual.gd")
const ZHAO_VISUAL := preload("res://game/characters/ZhaoVisual.gd")
var _zhao: Node3D
var _sword_time := 0.0
var _sword_duration := 0.0
var _sword_strikes := 0
const SWORD_WINDUP := 0.25
const SWORD_FALL := 0.16
const SWORD_HITSTOP := 0.08
const SWORD_RECOVERY := 0.35
var _sword_elapsed := 0.0
var _sword_hitstop := 0.0
var _combo_index := 0
var _combo_expiry := 0.0
var _death_timer := 0.0
var _evade_timer := 0.0
var _evade_direction := Vector3.ZERO
var _evade_cooldown := 0.0
var _combo_queued := false
var _sword_trail: CPUParticles3D
var _weapon_fx_texture: Texture2D
var _skill_impact_done := false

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
	if _source_skeleton != null and _animation != null:
		_zhao = ZHAO_VISUAL.new()
		_zhao.name = "ZhaoVisual"
		_visual.add_child(_zhao)
		if _zhao.setup(_source_skeleton, _animation):
			_source_model.visible = false
		else:
			_zhao.queue_free()
			_zhao = null

	_pivot = Node3D.new()
	_pivot.name = "CameraRig"
	_pivot.position.y = 1.35
	add_child(_pivot)
	_spring = SpringArm3D.new()
	_spring.name = "SpringArm"
	_spring.spring_length = _camera_distance
	_spring.margin = 0.15
	_pivot.add_child(_spring)
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 60.0
	camera.near = 0.1
	camera.far = 180.0
	camera.current = true
	_spring.add_child(camera)
	_update_camera()
	_held_spear = SPEAR_VISUAL.create()
	_held_spear.name = "HeldSpear"
	_held_spear.visible = false
	add_child(_held_spear)
	_charge_audio = _make_sfx("MagicChargeAudio", "res://game/audio/sfx/magic_charge.wav", -6.0)
	_release_audio = _make_sfx("MagicReleaseAudio", "res://game/audio/sfx/magic_release.wav", -5.0)
	_whoosh_audio = _make_sfx("SpearWhooshAudio", "res://game/audio/sfx/spear_whoosh.wav", -14.0)
	process_priority = 100
# Old appearance saves are intentionally ignored: the mannequin is now the
# only character. Other save data remains untouched.

func _process(_delta: float) -> void:
	if _source_skeleton == null:
		return
	# Keep locomotion on the legs while sampling the actual throw on upper body.
	if _moving_throw and _shot_timer > 0.0 and _animation != null:
		var clip := _animation.get_animation(FIREBALL_ANIMATION)
		var elapsed := FIREBALL_DURATION - _shot_timer
		var weight := minf(clampf(elapsed / ANIMATION_BLEND, 0.0, 1.0), clampf(_shot_timer / ANIMATION_BLEND, 0.0, 1.0))
		for track in range(clip.get_track_count()):
			if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
				continue
			var path := clip.track_get_path(track)
			if path.get_subname_count() == 0:
				continue
			var bone_name := str(path.get_subname(path.get_subname_count() - 1))
			if not (bone_name.begins_with("spine_") or bone_name.begins_with("clavicle_") or bone_name.begins_with("upperarm_") or bone_name.begins_with("lowerarm_") or bone_name.begins_with("hand_")):
				continue
			var bone := _source_skeleton.find_bone(bone_name)
			if bone >= 0:
				var target := clip.rotation_track_interpolate(track, elapsed)
				_source_skeleton.set_bone_pose_rotation(bone, _source_skeleton.get_bone_pose_rotation(bone).slerp(target, weight))
	if is_instance_valid(_zhao):
		_zhao.update_pose(_delta, Vector2(velocity.x, velocity.z).length(), _sword_time > 0.0, is_on_floor(), _animation.current_animation_position if _animation != null else 0.0, _animation.get_animation(_active_animation).length if _animation != null and _animation.has_animation(_active_animation) else 1.0)
		# Zhao carries her sword even outside the attack animation.
		_zhao.set_sword_visible(true)
		_update_sword_trail()
	_update_held_spear()

func _update_held_spear() -> void:
	if not is_instance_valid(_held_spear):
		return
	_held_spear.visible = _shot_timer > 0.0 and not _spell_fired and not wardrobe_open
	if _held_spear.visible:
		_held_spear.global_position = _fireball_hand_position()
		# Aim toward target while the animated hand winds up and releases.
		_held_spear.global_basis = SPEAR_VISUAL.aim((_shot_direction + Vector3.UP * 0.055).normalized())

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
	if value:
		velocity.x = 0.0
		velocity.z = 0.0
		_shot_timer = 0.0
		_sword_time = 0.0
		_charging = false
		_attack_touch = -1
		_mouse_charging = false
		if _charge_audio != null:
			_charge_audio.stop()

func set_move_input(value: Vector2) -> void:
	move_input = value.limit_length(1.0)

func request_evade() -> void:
	if wardrobe_open or skill_menu_open or _death_timer > 0.0 or _evade_cooldown > 0.0 or not is_on_floor() or not is_instance_valid(_zhao):
		return
	var keyboard := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	var input := keyboard.normalized() if keyboard.length() > 0.0 else move_input
	var moving := input.length() > 0.1
	if moving:
		_evade_direction = (Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)).normalized()
		_visual.rotation.y = atan2(_evade_direction.x, _evade_direction.z)
	else:
		_evade_direction = -_visual.global_basis.z.normalized()
	_evade_direction.y = 0.0
	_sword_time = 0.0
	_sword_hitstop = 0.0
	_combo_queued = false
	_combo_expiry = 0.0
	_shot_timer = 0.0
	_charging = false
	_attack_touch = -1
	_mouse_charging = false
	if _charge_audio != null:
		_charge_audio.stop()
	_evade_timer = 0.32
	_evade_cooldown = 0.65
	_damage_invulnerability = maxf(_damage_invulnerability, 0.22)
	_zhao.play_original("Evade_Front" if moving else "Evade_Back")

# A short tap remains usable by scripted callers; real input holds until release.
func request_shot() -> void:
	if begin_spear_charge():
		release_spear_charge()

func begin_spear_charge() -> bool:
	if wardrobe_open or skill_menu_open or _shot_timer > 0.0 or _sword_time > 0.0 or _evade_timer > 0.0 or _death_timer > 0.0 or (is_instance_valid(_zhao) and _zhao._native_action) or not is_on_floor() or _animation == null or not _animation.has_animation(FIREBALL_ANIMATION):
		return false
	# The visual body's +Z is its actual forward, regardless of camera yaw.
	var facing := _visual.global_basis.z
	facing.y = 0.0
	if facing.length_squared() < 0.001:
		facing = Vector3.FORWARD
	_shot_direction = facing.normalized()
	_aim_target = null
	if auto_aim_enabled:
		var closest := 35.0
		for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
			if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
				continue
			var offset: Vector3 = enemy.global_position - global_position
			offset.y = 0.0
			var distance := offset.length()
			if distance > 0.01 and distance < closest:
				closest = distance
				_shot_direction = offset / distance
				_aim_target = enemy
		# Turn the body as well as the spear so auto aim never fires backwards.
		if closest < 35.0:
			_visual.rotation.y = atan2(_shot_direction.x, _shot_direction.z)
	_moving_throw = move_input.length() > 0.1 or Vector2(velocity.x, velocity.z).length() > 0.3 or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT)
	_shot_timer = FIREBALL_DURATION
	_shot_skill = selected_skill
	_skill_impact_done = false
	if is_instance_valid(_zhao):
		_zhao.play_original("Attack_Special_01" if selected_skill == 0 else "Attack_ExSpecial_01")
	_spell_fired = false
	_charging = true
	_charge_time = 0.0
	_throw_power = 0.0
	if _charge_audio != null and _charge_audio.stream != null:
		_charge_audio.play()
	return true

# Melee is separate from the existing hold-to-throw skill input.
func request_sword_attack() -> bool:
	if wardrobe_open or skill_menu_open or _shot_timer > 0.0 or _death_timer > 0.0 or not is_on_floor() or _animation == null:
		return false
	if _sword_time > 0.0:
		# Buffer one press during the latter part of the current move, but never
		# interrupt the source clip. It starts after attack and exit clips finish.
		if _sword_elapsed >= _sword_duration * 0.25 and _combo_index < 5:
			_combo_queued = true
			return true
		return false
	if is_instance_valid(_zhao) and _zhao._native_action and _evade_timer <= 0.0:
		var active_clip := str(_zhao.native_animator.current_animation)
		if active_clip.ends_with("_End") and _combo_index < 5:
			_combo_queued = true
			return true
		return false
	var rushing := _evade_timer > 0.0
	_evade_timer = 0.0
	_combo_index = ((_combo_index % 5) + 1 if _combo_expiry > 0.0 else 1) if not rushing else 0
	var clip := "Attack_Rush" if rushing else "Attack_Normal_%02d" % _combo_index
	_sword_duration = _zhao.play_original(clip) if is_instance_valid(_zhao) else SWORD_WINDUP + SWORD_FALL + SWORD_RECOVERY
	var recovery_time := 0.0
	if not rushing and is_instance_valid(_zhao):
		var recovery_clip := "Attack_Normal_%02d_End" % _combo_index
		if _zhao.native_animator.has_animation(recovery_clip):
			recovery_time = _zhao.native_animator.get_animation(recovery_clip).length
	_combo_expiry = _sword_duration + recovery_time + 1.0 if not rushing else 0.0
	_sword_elapsed = 0.0
	_sword_hitstop = 0.0
	_sword_time = _sword_duration
	_sword_strikes = 0
	_play_animation("Sword_Heavy_Combo", false)
	return true

func _sword_hit() -> void:
	var facing := _visual.global_basis.z
	facing.y = 0.0
	facing = facing.normalized()
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.has_method("receive_fireball_hit"):
			continue
		var offset: Vector3 = enemy.global_position - global_position
		offset.y = 0.0
		if offset.length() <= 2.0 and (offset.length_squared() < 0.01 or facing.dot(offset.normalized()) >= 0.0):
			enemy.call("receive_fireball_hit", 8.0, self, enemy.global_position, facing)

# Lightweight CPU particles keep the effect available on both Android and web.
func _ice_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.5, 0.9, 1.0, 0.65)
	material.emission_enabled = true
	material.emission = Color(0.25, 0.7, 1.0)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_texture = _get_weapon_fx_texture()
	return material

func _get_weapon_fx_texture() -> Texture2D:
	if _weapon_fx_texture == null:
		_weapon_fx_texture = ResourceLoader.load("res://game/characters/zhao/Textures/XiaoZhao_WeaponFX_A.png") as Texture2D
	return _weapon_fx_texture

func _update_sword_trail() -> void:
	if _sword_trail == null:
		_sword_trail = CPUParticles3D.new()
		_sword_trail.name = "SwordIceTrail"
		_sword_trail.amount = 42
		_sword_trail.lifetime = 0.22
		_sword_trail.local_coords = false
		_sword_trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_sword_trail.emission_sphere_radius = 0.05
		_sword_trail.initial_velocity_min = 0.03
		_sword_trail.initial_velocity_max = 0.12
		_sword_trail.gravity = Vector3.ZERO
		_sword_trail.scale_amount_min = 0.025
		_sword_trail.scale_amount_max = 0.06
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		var trail_material := _ice_material()
		trail_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sphere.material = trail_material
		_sword_trail.mesh = sphere
		get_parent().add_child(_sword_trail)
	_sword_trail.global_position = _zhao.sword_tip_position()
	var trail_clip := str(_zhao.native_animator.current_animation)
	_sword_trail.emitting = _zhao._native_action and trail_clip.begins_with("Attack_") and not trail_clip.ends_with("_End")

func _spawn_ice_impact(heavy: bool = false) -> void:
	var effect := CPUParticles3D.new()
	effect.name = "SwordIceShards" if heavy else "SwordIceSparks"
	effect.one_shot = true
	effect.explosiveness = 1.0
	effect.amount = 36 if heavy else 16
	effect.lifetime = 0.9 if heavy else 0.45
	effect.direction = Vector3.UP
	effect.spread = 75.0
	effect.initial_velocity_min = 1.0
	effect.initial_velocity_max = 3.0 if heavy else 2.0
	effect.gravity = Vector3(0.0, -6.0, 0.0)
	effect.scale_amount_min = 0.035
	effect.scale_amount_max = 0.11 if heavy else 0.06
	var shard := BoxMesh.new()
	shard.size = Vector3(0.5, 1.2, 0.25)
	shard.material = _ice_material()
	effect.mesh = shard
	get_parent().add_child(effect)
	var tip: Vector3 = _zhao.sword_tip_position() if is_instance_valid(_zhao) else global_position
	var query := PhysicsRayQueryParameters3D.create(tip + Vector3.UP * 1.5, tip - Vector3.UP * 3.0)
	query.exclude = [get_rid()]
	var ground := get_world_3d().direct_space_state.intersect_ray(query)
	effect.global_position = ground.position + Vector3.UP * 0.03 if not ground.is_empty() else global_position + Vector3.UP * 0.04
	effect.emitting = true
	get_tree().create_timer(effect.lifetime + 0.2).timeout.connect(effect.queue_free)

func release_spear_charge() -> void:
	if not _charging:
		return
	_throw_power = clampf(_charge_time / CHARGE_MAX_TIME, 0.0, 1.0)
	_charging = false
	if _charge_audio != null:
		_charge_audio.stop()

func _exit_tree() -> void:
	if is_instance_valid(_sword_trail):
		_sword_trail.queue_free()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _charging:
		# Cancel, don't fire, when a call/overlay interrupts a held touch.
		_charging = false
		_shot_timer = 0.0
		_attack_touch = -1
		_mouse_charging = false
		if _charge_audio != null:
			_charge_audio.stop()

func toggle_auto_aim() -> void:
	auto_aim_enabled = not auto_aim_enabled

func receive_enemy_damage(amount: float) -> void:
	if _damage_invulnerability > 0.0 or _death_timer > 0.0:
		return
	health = maxf(0.0, health - maxf(amount, 0.0))
	_damage_invulnerability = 0.8
	if health > 0.0:
		if is_instance_valid(_zhao):
			_zhao.play_original("Hit_Shake")
	else:
		_death_timer = _zhao.play_original("Death") if is_instance_valid(_zhao) else 0.1
		velocity = Vector3.ZERO
		_charging = false
		_shot_timer = 0.0
		_attack_touch = -1
		_mouse_charging = false
		var artifact := get_parent().get_node_or_null("HologramArtifact")
		if artifact != null:
			artifact.call("cancel_encounter")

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

func sword_button_center(viewport_size: Vector2) -> Vector2:
	return viewport_size - Vector2(105.0, 135.0) * hud_scale(viewport_size)

func evade_button_center(viewport_size: Vector2) -> Vector2:
	return viewport_size - Vector2(205.0, 260.0) * hud_scale(viewport_size)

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
	if not _combo_queued and not (is_instance_valid(_zhao) and _zhao._native_action):
		_combo_expiry = maxf(0.0, _combo_expiry - delta)
	_evade_cooldown = maxf(0.0, _evade_cooldown - delta)
	if _death_timer > 0.0:
		if is_instance_valid(_zhao):
			_zhao.advance_original(delta)
		_death_timer = maxf(0.0, _death_timer - delta)
		if _death_timer <= 0.0:
			health = max_health
			global_position = Vector3(4.0, 0.05, 8.0)
			if is_instance_valid(_zhao):
				_zhao.play_original("Idle_Loop", false)
		return
	_damage_invulnerability = maxf(0.0, _damage_invulnerability - delta)
	_update_combat_camera(delta)
	var keyboard := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	var requested_input := Vector2.ZERO if wardrobe_open else (keyboard.normalized() if keyboard.length() > 0.0 else move_input)
	var action_clip := str(_zhao.native_animator.current_animation) if is_instance_valid(_zhao) else ""
	var playing_attack: bool = is_instance_valid(_zhao) and _zhao._native_action and action_clip.begins_with("Attack_") and not action_clip.ends_with("_End")
	var playing_action: bool = is_instance_valid(_zhao) and _zhao._native_action and action_clip.begins_with("Attack_") and _evade_timer <= 0.0
	var input := requested_input
	var hitstop_active := _sword_hitstop > 0.0
	if playing_action:
		# All attack starts and exit clips are input-locked; only sampled animation
		# displacement moves Zhao, and evade remains the explicit cancel route.
		input = Vector2.ZERO
	if hitstop_active:
		_sword_hitstop = maxf(0.0, _sword_hitstop - delta)
	if _sword_time > 0.0:
		if not hitstop_active:
			_sword_elapsed = minf(_sword_duration, _sword_elapsed + delta)
			if _sword_elapsed >= _sword_duration * 0.45 and _sword_strikes == 0:
				_sword_strikes = 1
				_sword_hit()
				_spawn_ice_impact(_combo_index == 5)
				on_fireball_ground_hit(global_position)
				_sword_hitstop = SWORD_HITSTOP
		_sword_time = maxf(0.0, _sword_duration - _sword_elapsed)
	if playing_attack and str(_zhao.native_animator.current_animation) == "Attack_ExSpecial_01" and not _skill_impact_done:
		var skill_animation: Animation = _zhao.native_animator.get_animation("Attack_ExSpecial_01")
		if _zhao.native_animator.current_animation_position >= skill_animation.length * 0.55:
			_skill_impact_done = true
			_spawn_ice_impact(true)
			on_fireball_ground_hit(global_position)
			_sword_hitstop = SWORD_HITSTOP
	var root_delta := Vector3.ZERO
	if is_instance_valid(_zhao):
		root_delta = _zhao.advance_original(delta, hitstop_active or _sword_hitstop > 0.0)
	if _combo_queued and _sword_time <= 0.0 and not _zhao._native_action:
		_combo_queued = false
		request_sword_attack()
	if _shot_timer > 0.0 and requested_input.length() > 0.1:
		_moving_throw = true
	if _shot_timer > 0.0:
		if _charging:
			_charge_time = minf(CHARGE_MAX_TIME, _charge_time + delta)
			_shot_timer = maxf(FIREBALL_DURATION - CHARGE_WINDUP_TIME, _shot_timer - delta)
		else:
			_shot_timer = maxf(0.0, _shot_timer - delta)
	var direction := Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	var target_velocity := direction * SPEED
	if playing_action:
		# Root displacement is sampled from the original clip; walking velocity
		# does not contribute while any attack or recovery clip is playing.
		horizontal_velocity = root_delta / delta if delta > 0.0 else Vector3.ZERO
	elif _evade_timer > 0.0:
		_evade_timer = maxf(0.0, _evade_timer - delta)
		horizontal_velocity = _evade_direction * (SPEED * 1.5)
		if _evade_timer <= 0.0 and is_instance_valid(_zhao):
			_zhao.play_original("Idle_Loop", false)
	else:
		var rate := ACCEL if target_velocity.length() > horizontal_velocity.length() else DECEL
		horizontal_velocity = horizontal_velocity.move_toward(target_velocity, rate * delta)
	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	# Reattach the held spear after this tick's authored skeleton animation has
	# advanced, avoiding a frame of lag at the hand during cast/recovery blends.
	_update_held_spear()
	# Stay on the beach until swimming is implemented. The boundary follows the
	# same irregular coastline used by the island mesh and minimap.
	var horizontal := Vector2(position.x, position.z)
	var allowed_radius := world_radius
	if get_parent().has_method("playable_radius") and horizontal.length_squared() > 0.01:
		allowed_radius = get_parent().call("playable_radius", horizontal.angle())
	horizontal = horizontal.limit_length(allowed_radius)
	position.x = horizontal.x
	position.z = horizontal.y
	# While moving, face the actual travel direction rather than the aim ray.
	# This keeps a forward walk/run cycle aligned with the feet.
	var facing_direction := Vector3.ZERO if playing_attack or _evade_timer > 0.0 else (_shot_direction if _shot_timer > 0.0 else direction)
	var turn_delta := 0.0
	if facing_direction.length_squared() > 0.01:
		var target_yaw := atan2(facing_direction.x, facing_direction.z)
		turn_delta = angle_difference(_visual.rotation.y, target_yaw)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, minf(1.0, delta * 12.0))
	if _shot_timer > 0.0 and not _spell_fired and _shot_timer <= FIREBALL_DURATION - FIREBALL_RELEASE_TIME:
		_spell_fired = true
		_spawn_spell()
	var lean_forward := LEAN_MAX * clampf(horizontal_velocity.length() / SPEED, 0.0, 1.0) if grounded_or_walking() else 0.0
	if playing_attack:
		lean_forward = 0.0
	var lean_side := clampf(-turn_delta * 0.14, -LEAN_MAX, LEAN_MAX) if horizontal_velocity.length() > 0.3 and direction.length_squared() > 0.01 else 0.0
	var lean_weight := 1.0 - exp(-delta * 8.0)
	_visual.rotation.x = lerpf(_visual.rotation.x, lean_forward, lean_weight)
	_visual.rotation.z = lerpf(_visual.rotation.z, lean_side, lean_weight)
	var grounded := is_on_floor()
	if grounded and not _was_on_floor and velocity.y <= 0.0:
		_landing_time = 0.22
	_was_on_floor = grounded
	# At rest, play throw directly; while moving, layer its upper-body pose.
	if _sword_time > 0.0:
		_play_animation("Sword_Heavy_Combo", false)
	elif _shot_timer > ANIMATION_BLEND and not _moving_throw:
		_play_animation(FIREBALL_ANIMATION, false)
	elif _shot_timer > 0.0 and not _moving_throw:
		_play_animation("Idle_Loop")
	elif not grounded:
		_landing_time = 0.0
		_play_animation("Jump_Start" if velocity.y > 0.0 else "Jump_Loop", velocity.y <= 0.0)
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
			_animation.speed_scale = clampf(horizontal_velocity.length() / JOG_STRIDE_SPEED, 0.25, 5.0)
		elif _active_animation == "Walk_Loop":
			_animation.speed_scale = clampf(horizontal_velocity.length() / WALK_STRIDE_SPEED, 0.25, 3.5)
		else:
			_animation.speed_scale = 1.0
		if _sword_time > 0.0:
			# Sample the existing clip deterministically: slow lift, fast fall,
			# hold at contact for hit-stop, then finish the recovery.
			_animation.speed_scale = 0.0
			var fraction := 0.0
			if _sword_elapsed < SWORD_WINDUP:
				fraction = 0.25 * (_sword_elapsed / SWORD_WINDUP)
			elif _sword_elapsed < SWORD_WINDUP + SWORD_FALL:
				fraction = lerpf(0.25, 0.75, (_sword_elapsed - SWORD_WINDUP) / SWORD_FALL)
			else:
				fraction = lerpf(0.75, 1.0, (_sword_elapsed - SWORD_WINDUP - SWORD_FALL) / SWORD_RECOVERY)
			_animation.seek(_animation.get_animation("Sword_Heavy_Combo").length * clampf(fraction, 0.0, 1.0), true)
		elif _charging and not _moving_throw and _shot_timer <= FIREBALL_DURATION - CHARGE_WINDUP_TIME + 0.001:
			_animation.speed_scale = 0.0

func grounded_or_walking() -> bool:
	return is_on_floor() and _shot_timer <= 0.0

func _play_animation(anim_name: String, looping: bool = true) -> void:
	if _animation == null or anim_name == _active_animation:
		return
	if _animation.has_animation(anim_name):
		var animation := _animation.get_animation(anim_name)
		animation.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
		_animation.play(anim_name, 0.0 if anim_name == "Sword_Heavy_Combo" else ANIMATION_BLEND)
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
			elif touch.position.distance_to(attack_button_center(viewport_size)) <= 43.0 * hud_scale(viewport_size):
				if _attack_touch == -1 and begin_spear_charge():
					_attack_touch = touch.index
				get_viewport().set_input_as_handled()
			elif touch.position.distance_to(sword_button_center(viewport_size)) <= 60.0 * hud_scale(viewport_size):
				request_sword_attack()
				get_viewport().set_input_as_handled()
			elif touch.position.distance_to(evade_button_center(viewport_size)) <= 43.0 * hud_scale(viewport_size):
				request_evade()
				get_viewport().set_input_as_handled()
			elif touch.position.x >= viewport_size.x * 0.46 and touch.position.y > 85 and look_touch == -1:
				look_touch = touch.index
		else:
			if touch.index == _attack_touch:
				_attack_touch = -1
				release_spear_charge()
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
		if key.keycode == KEY_F and not key.echo:
			if key.pressed:
				begin_spear_charge()
			else:
				release_spear_charge()
			get_viewport().set_input_as_handled()
		elif key.pressed and not key.echo:
			if key.keycode == KEY_SPACE or key.keycode == KEY_SHIFT:
				request_evade()
			elif key.keycode == KEY_1:
				select_skill(0)
			elif key.keycode == KEY_2:
				select_skill(1)
			elif key.keycode == KEY_Q:
				request_sword_attack()
			elif key.keycode == KEY_G:
				toggle_auto_aim()
			elif key.keycode == KEY_E:
				var artifact := get_parent().get_node_or_null("HologramArtifact")
				if artifact != null:
					artifact.call("start_fight")
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if not button.pressed and _mouse_charging:
				_mouse_charging = false
				release_spear_charge()
				get_viewport().set_input_as_handled()
				return
			if button.pressed and _handle_skill_pointer(button.position, viewport_size):
				_mouse_looking = false
				get_viewport().set_input_as_handled()
				return
			if button.pressed and button.position.distance_to(attack_button_center(viewport_size)) <= 43.0 * hud_scale(viewport_size):
				_mouse_charging = begin_spear_charge()
				get_viewport().set_input_as_handled()
				return
			if button.pressed and button.position.distance_to(sword_button_center(viewport_size)) <= 60.0 * hud_scale(viewport_size):
				request_sword_attack()
				get_viewport().set_input_as_handled()
				return
			if button.pressed and button.position.distance_to(evade_button_center(viewport_size)) <= 43.0 * hud_scale(viewport_size):
				request_evade()
				get_viewport().set_input_as_handled()
				return
			_mouse_looking = button.pressed and not skill_menu_open and button.position.x > viewport_size.x * 0.46
	elif event is InputEventMouseMotion and _mouse_looking:
		_orbit((event as InputEventMouseMotion).relative)

# The spear leaves the animated hand and travels in physics ticks.
# Targets can opt into damage through Fireball.gd's documented callback.
func _spawn_spell() -> void:
	if _release_audio != null and _release_audio.stream != null:
		_release_audio.play()
	if _whoosh_audio != null and _whoosh_audio.stream != null:
		_whoosh_audio.volume_db = lerpf(-19.0, -6.0, _throw_power)
		_whoosh_audio.pitch_scale = lerpf(0.85, 1.1, _throw_power)
		_whoosh_audio.play()
	var origin := _fireball_hand_position()
	_held_spear.visible = false
	_spawn_release_sparks(origin)
	var orb := Node3D.new()
	orb.set_script(load("res://game/characters/Fireball.gd"))
	orb.name = "MagicProjectile"
	get_parent().add_child(orb)
	orb.global_position = origin
	var projectile_spear := _held_spear.duplicate() as Node3D
	projectile_spear.name = "FlightSpear"
	projectile_spear.visible = true
	orb.add_child(projectile_spear)
	projectile_spear.position = Vector3.ZERO
	orb.set("spear_mode", true)
	orb.set("spear_charge", _throw_power)
	var launch_direction := _shot_direction
	if auto_aim_enabled and is_instance_valid(_aim_target) and not _aim_target.is_queued_for_deletion() and _aim_target.is_in_group("targetable_enemies"):
		# Solve from the actual hand, not the player's centre, and lead the slow
		# moving target. Compensate the spear's gravity and upward launch boost.
		var offset: Vector3 = _aim_target.global_position + Vector3.UP * 0.9 - origin
		var speed := lerpf(10.0, 42.0, _throw_power)
		var travel := Vector2(offset.x, offset.z).length() / speed
		var target_velocity: Vector3 = _aim_target.velocity if _aim_target is CharacterBody3D else Vector3.ZERO
		offset += Vector3(target_velocity.x, 0.0, target_velocity.z) * travel
		var flat := Vector3(offset.x, 0.0, offset.z)
		if flat.length_squared() > 0.01:
			_shot_direction = flat.normalized()
			_visual.rotation.y = atan2(_shot_direction.x, _shot_direction.z)
			offset.y += 1.5 * travel * travel - 1.3 * travel
			launch_direction = offset.normalized()
	orb.call("launch", launch_direction, self)
	var wind := Node3D.new()
	wind.name = "SpearWind"
	wind.set_script(load("res://game/characters/SpearWind.gd"))
	orb.add_child(wind)
	wind.call("configure", _throw_power, orb.get("velocity"))
	if _shot_skill == 1:
		var effect := Node3D.new()
		effect.name = "EffekseerSkill"
		effect.set_script(load("res://game/characters/EffekseerSkill.gd"))
		get_parent().add_child(effect)
		orb.set("fire_impact", false)
		effect.call("configure", "MagicThunder", orb)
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

func _fireball_hand_position() -> Vector3:
	if is_instance_valid(_zhao):
		return _zhao.hand_position()
	var rig := _source_skeleton
	if rig != null:
		var hand := rig.find_bone("hand_r")
		if hand >= 0:
			# Bone origin is the wrist; offset along the palm and slightly outside
			# the finger surface so the shaft does not occupy the knuckles.
			return rig.global_transform * (rig.get_bone_global_pose(hand) * Vector3(0.025, 0.075, 0.0))
	return global_position + Vector3.UP * 1.3 + _shot_direction * 0.6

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

func _update_combat_camera(delta: float) -> void:
	if _spring == null:
		return
	var combat := _sword_time > 0.0 or _shot_timer > 0.0 or _evade_timer > 0.0
	if not combat:
		for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
			if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy is Node3D and global_position.distance_to((enemy as Node3D).global_position) < 8.0:
				combat = true
				break
	var target_distance := 5.0 if combat else 3.25
	_spring.spring_length = lerpf(_spring.spring_length, target_distance, 1.0 - exp(-delta * 3.2))

func _orbit(delta: Vector2) -> void:
	_yaw -= delta.x * 0.004
	_pitch = clampf(_pitch - delta.y * 0.003, -0.9, 0.25)
	_update_camera()

func _update_camera() -> void:
	if _pivot != null:
		_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
