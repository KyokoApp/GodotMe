extends CharacterBody3D
## Prototype third-person controller. Touch: left stick to move, drag the right
## half to orbit, tap the lower-right button to dash. Desktop: WASD/arrows,
## Space or Shift to dash, and drag with the left mouse button to orbit.

const MODEL := "res://game/characters/traveller.glb"
const SPEED := 4.8
const SPRINT_SPEED := 6.0 # After a while at full stick with no enemy near.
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

var home := Vector3.ZERO # Beside the teleport diamond; set by the world.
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
var _combat_hold := 0.0
var _turn_target := 0.0
const CAMERA_HEIGHT := 1.35
const CAMERA_FOLLOW_RATE := 16.0
const CAMERA_FIGHT_SIDE_RATE := 5.0
const CAMERA_FIGHT_DEPTH_RATE := 10.0
var _follow_ease := 0.0
const CAMERA_CUT_DISTANCE := 6.0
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
# HUD button name -> time of the last press, for its short press flash.
var hud_pressed := {}
var _shot_skill := 0
var _shot_direction := Vector3.FORWARD
var wardrobe_open := false
var _source_model: Node3D
var _source_skeleton: Skeleton3D
var _charge_audio: AudioStreamPlayer
var _whoosh_audio: AudioStreamPlayer
var _impact_shake: Tween
var _moving_throw := false
var _charging := false
var _charge_time := 0.0
var _throw_power := 0.0
var auto_aim_enabled := false
var _aim_target: Node3D
var max_health := 1248.0
var health := 1248.0
var _damage_invulnerability := 0.0
var _attack_touch := -1
var _mouse_charging := false
var _held_spear: Node3D
const SPEAR_VISUAL := preload("res://game/characters/SpearVisual.gd")
const ZHAO_VISUAL := preload("res://game/characters/ZhaoVisual.gd")
const SWORD_TRAIL := preload("res://game/characters/SwordTrail.gd")
const SWORD_VFX := preload("res://game/characters/SwordVfx.gd")
const ZHAO_SOUNDS := preload("res://game/characters/ZhaoSounds.gd")
const GROUND_MARKS := preload("res://game/characters/GroundMarks.gd")
var _zhao: Node3D
var _sword_time := 0.0
var _sword_duration := 0.0
var _sword_strikes := 0
var _strike_from := Vector3.ZERO # Where she stood at the previous strike.
const SWORD_WINDUP := 0.25
const SWORD_FALL := 0.16
const SWORD_HITSTOP := 0.05 # Only when an enemy is actually struck.
const FINISHER_HITSTOP := 0.08
const SWORD_RECOVERY := 0.35
const SWORD_DAMAGE := 8.0
const COMBO_STEPS := 5
const COMBO_WINDOW := 1.2 # Seconds after a strike clip in which the chain continues.
const ASSIST_RANGE := 6.0 # Attacks turn to an enemy in front, up to this far away.
const ASSIST_TURN := 9.0 # Radians per second while following it during a swing.
const ASSIST_GAP := 0.75 # Lunges stop this far from its body.
const ASSIST_DRIFT := 0.25 # Sidesteps between two strikes stay this close to that.
const ASSIST_SIDE := 0.3 # Part of a sidestep kept near an enemy, or she would circle behind it.
const ASSIST_DASH := 11.0 # Fastest approach, in m/s, so the next strike arrives in reach.
const ASSIST_NEAR := 3.0 # This close she also turns to an enemy beside or behind her.
const EVADE_DURATION := 0.32
# Seconds inside each authored clip, measured from the blade tip's speed
# (game/tests/zhao_clip_probe.gd). strikes: blade contact. chain: the next
# buffered step may start. free: the swing has settled, a held stick may walk away.
const SKILL_DAMAGE := 10.0 # Same as the bolt in Fireball.gd.
const SKILL_EXTRA_DAMAGE := 2.0 # Each further slash of the same cast.
const STRIKE_REACH := 1.75 # From her centre to the enemy's surface.
const BLADE_MARGIN := 0.3 # Armour and limbs around the body's core.
const SLAM_RADIUS := 2.2 # Crystals and shock wave that close ULT.
const ATTACK_TIMING := {
	"Attack_Normal_01": {"strikes": [0.27], "chain": 0.50, "free": 1.00},
	"Attack_Normal_02": {"strikes": [0.37], "chain": 0.60, "free": 0.90},
	"Attack_Normal_03": {"strikes": [0.10, 0.28, 0.57], "chain": 0.70, "free": 0.80},
	"Attack_Normal_04": {"strikes": [0.42, 0.74], "chain": 0.90, "free": 1.10},
	"Attack_Normal_05": {"strikes": [0.27, 0.53, 0.80, 1.33], "chain": 1.50, "free": 1.60},
	"Attack_Rush": {"strikes": [0.17, 0.30], "chain": 0.55, "free": 0.90},
	"Attack_Special_01": {"strikes": [], "free": 1.20},
	"Attack_ExSpecial_01": {"strikes": [], "free": 2.30},
}
# Blade strikes inside the two skill clips, for their effects; damage is separate.
const SKILL_BEATS := {
	"Attack_Special_01": [0.25, 0.43],
	"Attack_ExSpecial_01": [0.10, 0.23, 0.61, 0.98, 1.48],
}
var _sword_elapsed := 0.0
var _sword_hitstop := 0.0
var _combo_index := 0
var _combo_expiry := 0.0
var _death_timer := 0.0
var heavy_hit := false # True only while the closing attack, SKILL or ULT deals its damage.
var _skill_victims: Array[Object] = [] # Enemies this SKILL or ULT already hit.
var _beat_hits := {} # Enemy -> last strike of this attack that hurt it.
var _beat_touches := {} # Enemy -> last strike whose drawn blade touched it.
var _evade_timer := 0.0
var _evade_direction := Vector3.ZERO
var _evade_cooldown := 0.0
# One entry per buffered press: the stick's world direction at that moment.
var _combo_queue: Array[Vector3] = []
var _sword_clip := ""
var _sword_target: Node3D # Enemy the current swing is locked on to.
var _sword_trail: MeshInstance3D
var _sword_vfx: Node3D
var _ground_marks: Node3D
var _struck := false
var _skill_beat := 0
var _sounds: Node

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
			# Nothing reads its pose any more; the clip names still drive the logic.
			_animation.active = false
		else:
			_zhao.queue_free()
			_zhao = null

	_pivot = Node3D.new()
	_pivot.name = "CameraRig"
	add_child(_pivot)
	# The rig follows a fixed point above the body on its own. It never reads a
	# bone or the sword, and a lunge reaches it only through the smooth follow.
	_pivot.top_level = true
	_pivot.global_position = _camera_anchor()
	_spring = SpringArm3D.new()
	_spring.name = "SpringArm"
	_spring.spring_length = _camera_distance
	# No built-in collision: the arm used to hit the player's own capsule, which
	# physics still held at the previous tick's place during fast root motion,
	# and snapped from 5 m to the skin in one tick. See _update_combat_camera().
	_spring.collision_mask = 0
	_spring.add_excluded_object(get_rid())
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
	_charge_audio = _make_sfx("MagicChargeAudio", "res://game/audio/sfx/magic_charge.wav", -14.0)
	_sounds = ZHAO_SOUNDS.new()
	add_child(_sounds)
	_whoosh_audio = _make_sfx("SpearWhooshAudio", "res://game/audio/sfx/spear_whoosh.wav", -14.0)
	process_priority = 100
	_sword_vfx = SWORD_VFX.new()
	_sword_vfx.shattered.connect(func() -> void: _sounds.play(_sounds.SHATTER, -3.0))
	get_parent().add_child.call_deferred(_sword_vfx)
	_ground_marks = GROUND_MARKS.new()
	get_parent().add_child.call_deferred(_ground_marks)
# Old appearance saves are intentionally ignored: the mannequin is now the
# only character. Other save data remains untouched.

func _process(_delta: float) -> void:
	if _source_skeleton == null:
		return
	# Keep locomotion on the legs while sampling the actual throw on upper body.
	if _moving_throw and _shot_timer > 0.0 and _animation != null and _animation.active:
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
		# Zhao carries her sword even outside the attack animation.
		_zhao.set_sword_visible(not _zhao.playing_clip().begins_with(_zhao.CITY))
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
	stick_touch = -1
	look_touch = -1
	_mouse_looking = false
	move_input = Vector2.ZERO
	if value:
		velocity.x = 0.0
		velocity.z = 0.0
		_shot_timer = 0.0
		_cancel_sword()
		_evade_timer = 0.0
		if is_instance_valid(_zhao):
			_zhao.release_action()
		_charging = false
		_attack_touch = -1
		_mouse_charging = false
		if _charge_audio != null:
			_charge_audio.stop()

func set_move_input(value: Vector2) -> void:
	move_input = value.limit_length(1.0)

# Current keyboard/analog input, before any action lock.
func _requested_input() -> Vector2:
	if wardrobe_open:
		return Vector2.ZERO
	var keyboard := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	return keyboard.normalized() if keyboard.length() > 0.0 else move_input

# World-space stick direction, or ZERO inside the dead zone.
func _stick_direction() -> Vector3:
	var input := _requested_input()
	if input.length() <= 0.1:
		return Vector3.ZERO
	return (Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)).normalized()

func request_evade() -> void:
	if wardrobe_open or _death_timer > 0.0 or _evade_cooldown > 0.0 or not is_on_floor() or not is_instance_valid(_zhao):
		return
	var stick := _stick_direction()
	var moving := stick != Vector3.ZERO
	if moving:
		_evade_direction = stick
		_visual.rotation.y = atan2(_evade_direction.x, _evade_direction.z)
	else:
		_evade_direction = -_visual.global_basis.z.normalized()
	_evade_direction.y = 0.0
	_cancel_sword()
	_shot_timer = 0.0
	_charging = false
	_attack_touch = -1
	_mouse_charging = false
	if _charge_audio != null:
		_charge_audio.stop()
	_evade_timer = EVADE_DURATION
	_evade_cooldown = 0.65
	_damage_invulnerability = maxf(_damage_invulnerability, 0.22)
	_zhao.play_original("Evade_Front" if moving else "Evade_Back")
	_sounds.play(_sounds.DASH, -7.0)

# A short tap remains usable by scripted callers; real input holds until release.
func request_shot() -> void:
	if begin_spear_charge():
		release_spear_charge()

func begin_spear_charge() -> bool:
	if wardrobe_open or _shot_timer > 0.0 or _sword_time > 0.0 or _evade_timer > 0.0 or _death_timer > 0.0 or (is_instance_valid(_zhao) and _zhao._native_action) or not is_on_floor() or _animation == null or not _animation.has_animation(FIREBALL_ANIMATION):
		return false
	# The visual body's +Z is its actual forward, regardless of camera yaw.
	var facing := _visual.global_basis.z
	facing.y = 0.0
	if facing.length_squared() < 0.001:
		facing = Vector3.FORWARD
	_shot_direction = facing.normalized()
	_aim_target = null
	_sword_target = null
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
			if closest - _girth(_aim_target) <= ASSIST_RANGE:
				_sword_target = _aim_target
	else:
		var target := _assist_target(_stick_direction())
		if target != null:
			_sword_target = target
			_shot_direction = _flat_offset(target).normalized()
			_visual.rotation.y = atan2(_shot_direction.x, _shot_direction.z)
	_moving_throw = move_input.length() > 0.1 or Vector2(velocity.x, velocity.z).length() > 0.3 or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT)
	_shot_timer = FIREBALL_DURATION
	_shot_skill = selected_skill
	_skill_beat = 0
	if is_instance_valid(_zhao):
		_zhao.play_original("Attack_Special_01" if selected_skill == 0 else "Attack_ExSpecial_01")
	_spell_fired = false
	_skill_victims.clear()
	_beat_hits.clear()
	_beat_touches.clear()
	_strike_from = global_position
	_charging = true
	_charge_time = 0.0
	_throw_power = 0.0
	if _charge_audio != null and _charge_audio.stream != null:
		_charge_audio.play()
	return true

# Melee is separate from the existing hold-to-throw skill input.
# Every press is one combo step: it starts at once when the current swing is
# past its chain point, otherwise it waits in the queue with its own direction.
func request_sword_attack() -> bool:
	if wardrobe_open or _death_timer > 0.0 or _animation == null or not is_instance_valid(_zhao):
		return false
	var direction := _stick_direction()
	if _sword_time > 0.0:
		if _combo_queue.is_empty() and _sword_elapsed >= float(ATTACK_TIMING[_sword_clip].chain):
			_start_sword_step(direction)
			return true
		# Buffer up to the end of the chain; during the finisher, one new opener.
		var remaining := COMBO_STEPS - _combo_index if _combo_index < COMBO_STEPS else 1
		if _combo_queue.size() >= remaining:
			return false
		_combo_queue.append(direction)
		return true
	if not is_on_floor():
		return false
	# A skill keeps its own swing; once that settles the sword is available again.
	var skill_clip: String = _zhao.action_clip()
	if "Special" in skill_clip:
		if not _spell_fired or _zhao.action_position() < float(ATTACK_TIMING[skill_clip].free):
			return false
		_finish_attack()
	elif _shot_timer > 0.0:
		return false
	_start_sword_step(direction)
	return true

func _flat_offset(enemy: Node3D) -> Vector3:
	var offset := enemy.global_position - global_position
	offset.y = 0.0
	return offset

func _girth(enemy: Node3D) -> float:
	var girth: Variant = enemy.get("hit_radius") # Only wide enemies set it.
	return 0.25 if girth == null else float(girth)

func _is_target(enemy: Variant) -> bool:
	return is_instance_valid(enemy) and enemy is Node3D and not enemy.is_queued_for_deletion() and enemy.is_in_group("targetable_enemies")

# Nearest enemy in front of her, or around the stick when it is held: pushing
# the stick away from an enemy still attacks that way. With the stick free and
# nobody in front, a close enemy behind her counts, and so does the enemy of the
# previous swing: a chain that starts past its enemy runs away from it for good.
func _assist_target(stick: Vector3, previous: Node3D = null) -> Node3D:
	var look := stick if stick != Vector3.ZERO else _visual.global_basis.z
	look.y = 0.0
	look = look.normalized()
	var best: Node3D = null
	var closest := INF
	var behind: Node3D = null
	var behind_at := ASSIST_NEAR
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if not _is_target(enemy):
			continue
		var offset := _flat_offset(enemy)
		var distance := offset.length() - _girth(enemy)
		if offset.length() < 0.01 or distance > ASSIST_RANGE:
			continue
		var ahead := look.dot(offset.normalized())
		if ahead >= (0.5 if stick != Vector3.ZERO and distance > ASSIST_NEAR else 0.0) or (enemy == previous and stick == Vector3.ZERO):
			if distance < closest:
				closest = distance
				best = enemy
		elif stick == Vector3.ZERO and distance < behind_at:
			behind_at = distance
			behind = enemy
	return best if best != null else behind

# Keeps the swing on its enemy: she turns with it, and the authored lunge stops
# in front of the body instead of carrying her past it. Until the last strike
# she also stays in reach; after that the authored retreat is free.
func _follow_target(root_delta: Vector3, delta: float) -> Vector3:
	if not _is_target(_sword_target):
		_sword_target = null
		return root_delta
	var offset := _flat_offset(_sword_target)
	var distance := offset.length()
	if distance < 0.01:
		return root_delta
	var ahead := offset / distance
	_visual.rotation.y = rotate_toward(_visual.rotation.y, atan2(ahead.x, ahead.z), ASSIST_TURN * delta)
	if _shot_timer > 0.0 and not _spell_fired:
		_shot_direction = ahead # The bolt leaves from where the slashes took her.
	var stop := _girth(_sword_target) + ASSIST_GAP
	var beats := _beats()
	var striking: bool = not beats.is_empty() and beats.done < beats.times.size()
	var closing := root_delta.dot(ahead)
	if distance < stop + 1.5:
		root_delta = ahead * closing + (root_delta - ahead * closing) * ASSIST_SIDE
	var step := minf(closing, maxf(0.0, distance - stop))
	if striking and distance > stop + ASSIST_DRIFT:
		var left := maxf(float(beats.times[beats.done]) - float(beats.at), delta)
		step = maxf(step, minf((distance - stop) / left, ASSIST_DASH) * delta)
	root_delta += ahead * (step - closing)
	if striking:
		var gap := offset - root_delta
		var limit := maxf(distance, stop + ASSIST_DRIFT)
		if gap.length() > limit:
			root_delta = offset - gap.normalized() * limit
	return root_delta

func _start_sword_step(direction: Vector3) -> void:
	var rushing := _evade_timer > 0.0
	_evade_timer = 0.0
	_sword_target = _assist_target(direction, _sword_target if _combo_expiry > 0.0 and _is_target(_sword_target) else null)
	if _sword_target != null:
		direction = _flat_offset(_sword_target).normalized()
	if direction != Vector3.ZERO:
		# Root motion follows the body, so turning first also steers the step.
		_visual.rotation.y = atan2(direction.x, direction.z)
	if rushing:
		_combo_index = 0
	else:
		_combo_index = _combo_index % COMBO_STEPS + 1 if _combo_expiry > 0.0 else 1
	_strike_from = global_position
	_beat_hits.clear()
	_beat_touches.clear()
	_sword_clip = "Attack_Rush" if rushing else "Attack_Normal_%02d" % _combo_index
	_sword_duration = _zhao.play_original(_sword_clip, true, 0.08)
	_combo_expiry = COMBO_WINDOW
	_sword_elapsed = 0.0
	_sword_hitstop = 0.0
	_sword_time = _sword_duration
	_sword_strikes = 0
	_play_animation("Sword_Heavy_Combo", false)

# The attack no longer owns the body: locomotion can take over in this tick.
func _finish_attack() -> void:
	_sword_time = 0.0
	_sword_hitstop = 0.0
	if _spell_fired:
		_shot_timer = 0.0
	_zhao.release_action()

func _cancel_sword() -> void:
	_sword_time = 0.0
	_sword_hitstop = 0.0
	_combo_queue.clear()
	_combo_expiry = 0.0
	_sword_target = null

# The strikes of the running attack: their times, how many are done, the clip time.
func _beats() -> Dictionary:
	if _sword_time > 0.0:
		return {"times": ATTACK_TIMING[_sword_clip].strikes, "done": _sword_strikes, "at": _sword_elapsed}
	var clip: String = _zhao.action_clip()
	if SKILL_BEATS.has(clip):
		return {"times": SKILL_BEATS[clip], "done": _skill_beat, "at": _zhao.action_position()}
	return {}

# In reach of the strike itself: measured from the body's surface, along the way
# she travelled since the strike before, because a lunge can carry her past.
func _in_reach(enemy: Node3D) -> bool:
	var ahead := enemy.global_position - _strike_from
	ahead.y = 0.0
	var path := global_position - _strike_from
	path.y = 0.0
	var walked := clampf(ahead.dot(path) / path.length_squared(), 0.0, 1.0) if path.length_squared() > 0.0001 else 0.0
	if (ahead - path * walked).length() > STRIKE_REACH + _girth(enemy):
		return false
	var facing := _visual.global_basis.z
	return facing.dot(ahead) >= 0.0 or facing.dot(_flat_offset(enemy)) >= 0.0

# The drawn blade itself, with its glow, against the enemy's body.
func _blade_touches(enemy: Node3D) -> bool:
	var grip: Vector3 = _zhao.sword_grip_position()
	var tip: Vector3 = _zhao.sword_tip_position()
	tip += (tip - grip) * 0.1
	var girth := _girth(enemy)
	var height: Variant = enemy.get("bar_height") # Only tall enemies set it.
	var top := (1.6 if height == null else float(height)) - girth
	var near := Geometry3D.get_closest_points_between_segments(grip, tip, enemy.global_position + Vector3.UP * girth, enemy.global_position + Vector3.UP * maxf(top, girth + 0.01))
	return near[0].distance_to(near[1]) <= girth + BLADE_MARGIN

# Every tick on which the slash is drawn. A touch before the strike waits for it,
# so sound and hit-stop stay in time; a touch after it lands at once.
func _track_blade() -> void:
	var beats := _beats()
	if beats.is_empty() or _sword_trail.strength <= 0.0:
		return
	var beat := 0
	while beat < beats.times.size() - 1 and beats.at >= (float(beats.times[beat]) + float(beats.times[beat + 1])) * 0.5:
		beat += 1
	var late := false
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if _is_target(enemy) and _beat_hits.get(enemy, -1) < beat and _blade_touches(enemy):
			_beat_touches[enemy] = beat
			late = late or beats.done > beat
	if late:
		if _sword_time > 0.0:
			_land_sword(beat, false)
		else:
			_land_skill(beat, false)

# Damages everyone this strike reached, once each, and returns the contact points.
func _hit_enemies(beat: int, damage: float, heavy: bool, struck: bool, slam := Vector3.INF) -> Array[Vector3]:
	var contacts: Array[Vector3] = []
	var facing := _visual.global_basis.z
	facing.y = 0.0
	facing = facing.normalized()
	var blade_height: float = _zhao.sword_tip_position().y
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if not _is_target(enemy) or not enemy.has_method("receive_fireball_hit") or _beat_hits.get(enemy, -1) >= beat:
			continue
		var touched: bool = _beat_touches.get(enemy, -1) == beat
		var slammed: bool = slam.is_finite() and Vector2(enemy.global_position.x - slam.x, enemy.global_position.z - slam.z).length() <= SLAM_RADIUS + _girth(enemy)
		if not touched and not slammed and not (struck and _in_reach(enemy)):
			continue
		_beat_hits[enemy] = beat
		var offset := _flat_offset(enemy)
		var point: Vector3 = enemy.global_position - offset.normalized() * minf(offset.length(), _girth(enemy))
		point.y = clampf(blade_height, enemy.global_position.y + 0.35, enemy.global_position.y + 1.3)
		contacts.append(point)
		heavy_hit = heavy
		enemy.call("receive_fireball_hit", damage if damage > 0.0 else skill_damage(enemy, slam.is_finite()), self, point, facing)
		heavy_hit = false
	if struck:
		_strike_from = global_position
	return contacts

# SKILL and ULT: the first touch of a cast carries its full damage, whether from
# the blade or the bolt; each further slash adds a little, the closing slam of
# ULT its full weight again. Also decides the size of the number.
func skill_damage(enemy: Object, slam := false) -> float:
	var full := slam or not enemy in _skill_victims
	if not enemy in _skill_victims:
		_skill_victims.append(enemy)
	heavy_hit = full
	return SKILL_DAMAGE if full else SKILL_EXTRA_DAMAGE

func _nearest_contact(contacts: Array[Vector3]) -> Vector3:
	var nearest := contacts[0]
	for point in contacts:
		if point.distance_squared_to(global_position) < nearest.distance_squared_to(global_position):
			nearest = point
	return nearest

# One slash of SKILL or ULT, on the enemies in reach or in the open air.
func _land_skill(beat: int, struck: bool) -> void:
	var ultimate := _shot_skill == 1
	var tip: Vector3 = _zhao.sword_tip_position()
	var slam := ultimate and struck and beat == SKILL_BEATS["Attack_ExSpecial_01"].size() - 1
	var contacts := _hit_enemies(beat, 0.0, false, struck, tip if slam else Vector3.INF)
	if slam:
		_sword_impact(tip, 1.0, true, true, true)
		_sounds.play(_sounds.LAND_ULTIMATE, 2.0)
		shake_camera(0.10)
	elif not contacts.is_empty():
		_sword_impact(_nearest_contact(contacts), 0.8 if beat == 0 else 0.65, true, false)
		_sounds.play(_sounds.HIT_ULTIMATE if ultimate else _sounds.HIT_SKILL, -3.0 if ultimate else 0.0)
		shake_camera(0.05)
	elif struck:
		_sword_impact(tip, 0.65, false, false)

func _update_sword_trail(delta: float) -> void:
	if _sword_trail == null:
		_sword_trail = SWORD_TRAIL.new()
		_sword_trail.name = "SwordIceTrail"
		get_parent().add_child(_sword_trail)
	var tip: Vector3 = _zhao.sword_tip_position()
	var grip: Vector3 = _zhao.sword_grip_position()
	# The hit frame itself must mark the ground, before hit-stop freezes the blade.
	if _sword_hitstop <= 0.0 or _struck:
		_mark_ground(tip, grip, delta)
	_struck = false
	if _sword_hitstop > 0.0:
		return # The arc hangs in the air with the frozen blade.
	_sword_trail.power = _swing_power()
	# The opener is plain steel; ice joins from the second slash, as in her kit.
	_sword_trail.steel = 1.0 if _sword_time > 0.0 and _sword_clip == "Attack_Normal_01" else 0.0
	_sword_trail.sample(tip, grip, global_position, _zhao.action_clip().begins_with("Attack_"), delta)
	if _sword_vfx != null and _sword_vfx.is_inside_tree():
		_sword_vfx.follow_blade(tip, grip, _sword_trail.swing_velocity, _sword_trail.strength)
	_track_blade()

func _mark_ground(tip: Vector3, grip: Vector3, delta: float) -> void:
	if _ground_marks == null or not _ground_marks.is_inside_tree():
		return
	# Recovery clips sweep the blade over the grass too.
	var clip: String = _zhao.playing_clip()
	var last_hit: bool = _combo_index == COMBO_STEPS and clip == "Attack_Normal_05" and _sword_strikes == ATTACK_TIMING[clip].strikes.size()
	var heavy: bool = clip == "Attack_ExSpecial_01" and _zhao.action_position() > 1.4
	_ground_marks.follow(tip, grip, self, _visual.global_basis.z, clip.begins_with("Attack_"), _struck, _swing_power(), last_hit or heavy, delta)

# 0 for the first combo step up to 1 for the finisher; skills hit at full power.
func _swing_power() -> float:
	if _sword_time <= 0.0:
		return 1.0 if _shot_timer > 0.0 else 0.0
	return 0.35 if _sword_clip == "Attack_Rush" else float(_combo_index - 1) / float(COMBO_STEPS - 1)

func _sword_impact(point: Vector3, power: float, contact: bool, finisher: bool, grand := false) -> void:
	if _sword_vfx != null:
		var cut: Vector3 = _sword_trail.swing_velocity if _sword_trail != null else _visual.global_basis.z
		_sword_vfx.impact(point, cut, power, contact, global_position.y, finisher, grand)

func _strike() -> void:
	_sword_strikes += 1
	_struck = true
	_land_sword(_sword_strikes - 1, true)

# `struck` is the strike itself; otherwise the blade reached someone just after it.
func _land_sword(beat: int, struck: bool) -> void:
	var strikes: Array = ATTACK_TIMING[_sword_clip].strikes
	var last := beat == strikes.size() - 1
	var finisher := struck and last and _combo_index == COMBO_STEPS
	# Every strike of the closing attack counts as heavy.
	var contacts := _hit_enemies(beat, SWORD_DAMAGE / strikes.size(), _combo_index == COMBO_STEPS, struck)
	var power := _swing_power()
	if contacts.is_empty():
		if struck:
			_sword_impact(_zhao.sword_tip_position(), power, false, finisher)
	else:
		# One burst per swing, on the nearest enemy: a crowd must not stack layers.
		_sword_impact(_nearest_contact(contacts), power, true, finisher)
		if _sword_clip == "Attack_Rush":
			_sounds.play(_sounds.HIT_RUSH_LAST if last else _sounds.HIT_RUSH)
		else:
			_sounds.play(_sounds.HIT_COMBO)
		_sword_hitstop = FINISHER_HITSTOP if finisher else SWORD_HITSTOP
	if finisher:
		_sounds.play(_sounds.HIT_FINISHER)
	if finisher or not contacts.is_empty():
		shake_camera(0.085 if finisher else lerpf(0.035, 0.055, power))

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
	if is_instance_valid(_sword_vfx):
		_sword_vfx.queue_free()
	if is_instance_valid(_ground_marks):
		_ground_marks.queue_free()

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
	_sounds.play(_sounds.HURT, -9.0)
	if health > 0.0:
		shake_camera(0.045)
		# Flinch only while standing. Cutting a swing, dash or run with this pose
		# broke the combo and let the body slide without walking.
		if is_instance_valid(_zhao) and _sword_time <= 0.0 and _shot_timer <= 0.0 and _evade_timer <= 0.0 and _stick_direction() == Vector3.ZERO:
			_zhao.play_original("Hit_Shake")
	else:
		_cancel_sword()
		_evade_timer = 0.0
		if is_instance_valid(_sword_trail):
			_sword_trail.clear()
		_death_timer = _zhao.play_original("Death") if is_instance_valid(_zhao) else 0.1
		velocity = Vector3.ZERO
		_charging = false
		_shot_timer = 0.0
		_attack_touch = -1
		_mouse_charging = false
		var artifact := get_parent().get_node_or_null("HologramArtifact")
		if artifact != null:
			artifact.call("cancel_encounter")

## Tapping the small map: straight back to the diamond near the house.
func return_home() -> bool:
	if wardrobe_open or _death_timer > 0.0:
		return false
	_cancel_sword()
	_evade_timer = 0.0
	_charging = false
	_shot_timer = 0.0
	_attack_touch = -1
	_mouse_charging = false
	if is_instance_valid(_sword_trail):
		_sword_trail.clear()
	if is_instance_valid(_zhao):
		_zhao.release_action()
	var artifact := get_parent().get_node_or_null("HologramArtifact")
	if artifact != null and artifact.get("state") != "idle":
		artifact.call("cancel_encounter")
	global_position = home
	velocity = Vector3.ZERO
	_follow_camera(0.0)
	return true

func _tap_map(at: Vector2) -> bool:
	var map := get_tree().get_first_node_in_group("minimap") as Control
	if map == null or not map.is_visible_in_tree() or not map.get_global_rect().has_point(at):
		return false
	if return_home():
		map.call("tapped")
	return true

func skill_count() -> int:
	return SKILL_NAMES.size()

func skill_name(index: int) -> String:
	return SKILL_NAMES[index] if index >= 0 and index < SKILL_NAMES.size() else ""

func select_skill(index: int) -> void:
	if index >= 0 and index < SKILL_NAMES.size():
		selected_skill = index

# Pixels of a 1920x1080 screen, so /1.5 in the 1280x720 base. SKILL, ULT and EVADE
# sit on an arc of 230 px around ATK, 52 degrees apart: every neighbour is about
# 50 px (3 mm on a phone) away. Artwork and touch targets share these helpers.
const ATK_RADIUS := 105.0
const SMALL_RADIUS := 75.0
const TOUCH_MARGIN := 6.0
const ATK_CENTER := Vector2(1743.0, 911.0)
const ARC_RADIUS := 230.0

func hud_scale(viewport_size: Vector2) -> float:
	return clampf(minf(viewport_size.x / 1280.0, viewport_size.y / 720.0), 0.45, 1.0)

func _from_corner(viewport_size: Vector2, mockup: Vector2) -> Vector2:
	return viewport_size - (Vector2(1920.0, 1080.0) - mockup) / 1.5 * hud_scale(viewport_size)

# Degrees counter-clockwise from the right of ATK.
func _on_arc(viewport_size: Vector2, degrees: float) -> Vector2:
	return _from_corner(viewport_size, ATK_CENTER + Vector2.from_angle(-deg_to_rad(degrees)) * ARC_RADIUS)

func sword_button_center(viewport_size: Vector2) -> Vector2:
	return _from_corner(viewport_size, ATK_CENTER)

func skill_button_center(viewport_size: Vector2) -> Vector2:
	return _on_arc(viewport_size, 190.0)

func evade_button_center(viewport_size: Vector2) -> Vector2:
	return _on_arc(viewport_size, 86.0)

func ult_button_center(viewport_size: Vector2) -> Vector2:
	return _on_arc(viewport_size, 138.0)

func stick_rest(viewport_size: Vector2) -> Vector2:
	var scale := hud_scale(viewport_size) / 1.5
	return Vector2(230.5 * scale, viewport_size.y - (1080.0 - 850.5) * scale)

# Name of the action button under a finger, or "".
func hud_button_at(point: Vector2, viewport_size: Vector2) -> String:
	var scale := hud_scale(viewport_size) / 1.5
	if point.distance_to(sword_button_center(viewport_size)) <= (ATK_RADIUS + TOUCH_MARGIN) * scale:
		return "atk"
	if point.distance_to(skill_button_center(viewport_size)) <= (SMALL_RADIUS + TOUCH_MARGIN) * scale:
		return "skill"
	if point.distance_to(evade_button_center(viewport_size)) <= (SMALL_RADIUS + TOUCH_MARGIN) * scale:
		return "evade"
	if point.distance_to(ult_button_center(viewport_size)) <= (SMALL_RADIUS + TOUCH_MARGIN) * scale:
		return "ult"
	return ""

# Returns true while the press holds a skill that must be released later.
func _press_hud_button(button: String) -> bool:
	hud_pressed[button] = Time.get_ticks_msec()
	match button:
		"atk":
			request_sword_attack()
		"evade":
			request_evade()
		"skill", "ult":
			if _charging:
				return false
			select_skill(0 if button == "skill" else 1)
			return begin_spear_charge()
	return false

func _physics_process(delta: float) -> void:
	if _sword_time <= 0.0:
		_combo_expiry = maxf(0.0, _combo_expiry - delta)
	_evade_cooldown = maxf(0.0, _evade_cooldown - delta)
	if _death_timer > 0.0:
		if is_instance_valid(_zhao):
			_zhao.advance_original(delta)
			_sounds.follow(_zhao.playing_clip(), _zhao.action_position())
		_death_timer = maxf(0.0, _death_timer - delta)
		if _death_timer <= 0.0:
			health = max_health
			global_position = home
			if is_instance_valid(_zhao):
				_zhao.release_action()
		_follow_camera(delta)
		return
	_damage_invulnerability = maxf(0.0, _damage_invulnerability - delta)
	_update_combat_camera(delta)
	var requested_input := _requested_input()
	var root_delta := Vector3.ZERO
	var playing_attack := false
	if is_instance_valid(_zhao):
		var hitstop_active := _sword_hitstop > 0.0
		_sword_hitstop = maxf(0.0, _sword_hitstop - delta)
		root_delta = _zhao.advance_original(delta, hitstop_active)
		if _sword_time > 0.0:
			if not hitstop_active:
				_sword_elapsed = minf(_sword_duration, _sword_elapsed + delta)
			_sword_time = maxf(0.0, _sword_duration - _sword_elapsed)
			var timing: Dictionary = ATTACK_TIMING[_sword_clip]
			if _sword_strikes < timing.strikes.size() and _sword_elapsed >= timing.strikes[_sword_strikes]:
				_strike()
			if not _combo_queue.is_empty() and (_sword_elapsed >= float(timing.chain) or _sword_time <= 0.0):
				_start_sword_step(_combo_queue.pop_front())
		var clip: String = _zhao.action_clip()
		if _sword_time > 0.0 or SKILL_BEATS.has(clip):
			root_delta = _follow_target(root_delta, delta)
		playing_attack = clip.begins_with("Attack_")
		if SKILL_BEATS.has(clip) and _skill_beat < SKILL_BEATS[clip].size() and _zhao.action_position() >= float(SKILL_BEATS[clip][_skill_beat]):
			_skill_beat += 1
			_struck = true
			_land_skill(_skill_beat - 1, true)
		_sounds.follow(_zhao.playing_clip(), _zhao.action_position())
		_sounds.rest(_zhao.resting() and requested_input == Vector2.ZERO and _combat_hold <= 0.0, delta)
		if requested_input.length() > 0.1:
			if clip == "Hit_Shake":
				_zhao.release_action()
			elif playing_attack and _combo_queue.is_empty() and _zhao.action_position() >= float(ATTACK_TIMING[clip].free) and (_sword_time > 0.0 or _spell_fired):
				_finish_attack()
				playing_attack = false
				root_delta = Vector3.ZERO
		if not playing_attack and _spell_fired:
			_shot_timer = 0.0
	# Only the strike clip itself locks the stick; sampled root motion moves Zhao.
	var input := Vector2.ZERO if playing_attack else requested_input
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
	var top_speed := SPRINT_SPEED if is_instance_valid(_zhao) and _zhao.sprinting() else SPEED
	var target_velocity := direction * top_speed
	if is_instance_valid(_zhao) and _zhao.holds_feet():
		target_velocity = Vector3.ZERO
	if playing_attack:
		# Root displacement is sampled from the original clip; walking velocity
		# does not contribute while a strike clip is playing.
		horizontal_velocity = root_delta / delta if delta > 0.0 else Vector3.ZERO
	elif _evade_timer > 0.0:
		_evade_timer = maxf(0.0, _evade_timer - delta)
		# Ease out of the dash into the speed the stick asks for, so it ends in
		# a run (stick held) or a standstill (released), never in a glide.
		var ease_out := smoothstep(0.0, EVADE_DURATION * 0.35, _evade_timer)
		horizontal_velocity = target_velocity.lerp(_evade_direction * (SPEED * 1.5), ease_out)
		if _evade_timer <= 0.0 and is_instance_valid(_zhao):
			_zhao.release_action()
	else:
		var rate := ACCEL if target_velocity.length() > horizontal_velocity.length() else DECEL
		horizontal_velocity = horizontal_velocity.move_toward(target_velocity, rate * delta)
		# The last steps of a stop carry her as far as the clip walks.
		if input.length() <= 0.1 and root_delta.length() > horizontal_velocity.length() * delta and delta > 0.0:
			horizontal_velocity = root_delta / delta
	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if is_instance_valid(_zhao):
		var turn := angle_difference(_visual.rotation.y, atan2(direction.x, direction.z)) if direction.length_squared() > 0.01 else 0.0
		_zhao.update_pose(Vector2(velocity.x, velocity.z).length(), input.length(), delta, turn, _combat_hold <= 0.0)
		_update_sword_trail(delta)
	# Reattach the held spear after this tick's authored skeleton animation has
	# advanced, avoiding a frame of lag at the hand during cast/recovery blends.
	_update_held_spear()
	# There is no swimming: the sea and the lake stop her ankle-deep.
	if get_parent().has_method("keep_inside"):
		var allowed: Vector2 = get_parent().call("keep_inside", Vector2(position.x, position.z))
		position.x = allowed.x
		position.z = allowed.y
	_follow_camera(delta)
	# While moving, face the actual travel direction rather than the aim ray.
	# This keeps a forward walk/run cycle aligned with the feet.
	var facing_direction := Vector3.ZERO if playing_attack or _evade_timer > 0.0 else (_shot_direction if _shot_timer > 0.0 else direction)
	var turn_delta := 0.0
	if facing_direction.length_squared() > 0.01:
		var target_yaw := atan2(facing_direction.x, facing_direction.z)
		turn_delta = angle_difference(_visual.rotation.y, target_yaw)
		_turn_target = target_yaw
		if not is_instance_valid(_zhao) or not _zhao.turning():
			_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, minf(1.0, delta * 12.0))
	if is_instance_valid(_zhao) and _zhao.turning():
		turn_delta = 0.0
		_visual.rotation.y = _zhao.turn_toward(_visual.rotation.y, _turn_target)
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
			if _animation.active:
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
			var pressed := hud_button_at(touch.position, viewport_size)
			if not pressed.is_empty():
				if _press_hud_button(pressed):
					_attack_touch = touch.index
				get_viewport().set_input_as_handled()
				return
			if _tap_map(touch.position):
				get_viewport().set_input_as_handled()
				return
			if touch.position.x < viewport_size.x * 0.46 and touch.position.y > viewport_size.y * 0.40 and stick_touch == -1:
				stick_touch = touch.index
				stick_center = touch.position
				stick_knob = touch.position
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
			var pressed := hud_button_at(button.position, viewport_size) if button.pressed else ""
			if not pressed.is_empty():
				_mouse_looking = false
				_mouse_charging = _press_hud_button(pressed)
				get_viewport().set_input_as_handled()
				return
			if button.pressed and _tap_map(button.position):
				get_viewport().set_input_as_handled()
				return
			_mouse_looking = button.pressed and button.position.x > viewport_size.x * 0.46
	elif event is InputEventMouseMotion and _mouse_looking:
		_orbit((event as InputEventMouseMotion).relative)

# The spear leaves the animated hand and travels in physics ticks.
# Targets can opt into damage through Fireball.gd's documented callback.
func _spawn_spell() -> void:
	_sounds.play(_sounds.BOLT_THROW, 0.0 if _shot_skill == 0 else -8.0)
	if _throw_power > 0.35:
		_sounds.say(_sounds.CHARGED, _sounds.HEAVY)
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
	# SKILL and ULT are both ice: the same plume in flight, the same frost burst.
	load("res://game/characters/FireEffects.gd").add_flames(orb, _shot_direction)
# The visible fireball is the plume attached above; no concentric halo or ring.

func on_fireball_ground_hit(point: Vector3) -> void:
	if global_position.distance_to(point) <= 15.0:
		shake_camera(0.045)

## Ice burst where a thrown skill lands; the projectile reports the real contact.
func on_skill_impact(point: Vector3, normal: Vector3) -> void:
	_sounds.play(_sounds.BOLT_LAND, clampf(-global_position.distance_to(point) * 0.6, -14.0, 0.0))
	if _sword_vfx != null:
		var ground := point.y if normal.y > 0.55 else global_position.y
		_sword_vfx.impact(point, _shot_direction, 0.8, true, ground, normal.y > 0.55)

# A short, decaying lens shift. It never touches the rig, so the fight distance
# and the smooth follow stay exactly as they are.
func shake_camera(strength: float) -> void:
	if wardrobe_open or _pivot == null:
		return
	var camera := _pivot.get_node_or_null("SpringArm/Camera3D") as Camera3D
	if camera == null:
		return
	if _impact_shake != null and _impact_shake.is_valid():
		_impact_shake.kill()
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	_impact_shake = create_tween()
	var last := Vector2.ZERO
	for kick in [Vector2(0.6, 1.0), Vector2(-0.8, -0.6), Vector2(0.5, 0.35), Vector2(-0.2, -0.15), Vector2.ZERO]:
		_impact_shake.tween_method(_shift_lens.bind(camera), last, kick * strength, 0.032)
		last = kick * strength

func _shift_lens(shift: Vector2, camera: Camera3D) -> void:
	camera.h_offset = shift.x
	camera.v_offset = shift.y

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
	material.albedo_color = Color(0.62, 0.95, 1.0)
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.010, 0.060, 0.010)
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

func _camera_anchor() -> Vector3:
	return global_position + Vector3.UP * CAMERA_HEIGHT

# Ease after the body; only a respawn or teleport cuts straight there. Combo 4
# zigzags several metres within a few ticks, so attacks follow gently sideways
# and faster along the view axis: the frame stays calm and she never rushes the lens.
func _follow_camera(delta: float) -> void:
	if _pivot == null:
		return
	var anchor := _camera_anchor()
	var lag := _pivot.global_position - anchor
	if lag.length() > CAMERA_CUT_DISTANCE:
		_pivot.global_position = anchor
		return
	var fighting := _sword_time > 0.0 or _shot_timer > 0.0 or _evade_timer > 0.0
	_follow_ease = lerpf(_follow_ease, 1.0 if fighting else 0.0, 1.0 - exp(-delta * (20.0 if fighting else 4.0)))
	var axis := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var depth := lag.dot(axis)
	var side := lag - axis * depth
	side *= exp(-delta * lerpf(CAMERA_FOLLOW_RATE, CAMERA_FIGHT_SIDE_RATE, _follow_ease))
	depth *= exp(-delta * lerpf(CAMERA_FOLLOW_RATE, CAMERA_FIGHT_DEPTH_RATE, _follow_ease))
	_pivot.global_position = anchor + side + axis * depth

func _update_combat_camera(delta: float) -> void:
	if _spring == null:
		return
	var combat := _sword_time > 0.0 or _shot_timer > 0.0 or _evade_timer > 0.0
	if not combat:
		for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
			if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy is Node3D and global_position.distance_to((enemy as Node3D).global_position) < 8.0:
				combat = true
				break
	# Hold the fight distance between combo steps instead of drifting in and out.
	_combat_hold = COMBO_WINDOW + 0.3 if combat else maxf(0.0, _combat_hold - delta)
	var target_distance := 5.0 if _combat_hold > 0.0 else 3.25
	var rate := 3.2
	# Only the ground may shorten the arm, and that is eased as well.
	var eye_axis := _spring.global_basis.z.normalized()
	var query := PhysicsRayQueryParameters3D.create(_pivot.global_position, _pivot.global_position + eye_axis * (target_distance + 0.15), 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var clear := maxf(1.8, _pivot.global_position.distance_to(hit.position) - 0.15)
		if clear < target_distance:
			target_distance = clear
			if clear < _spring.spring_length:
				rate = 7.0
	_spring.spring_length = lerpf(_spring.spring_length, target_distance, 1.0 - exp(-delta * rate))

func _orbit(delta: Vector2) -> void:
	_yaw -= delta.x * 0.004
	_pitch = clampf(_pitch - delta.y * 0.003, -0.9, 0.25)
	_update_camera()

func _update_camera() -> void:
	if _pivot != null:
		_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
