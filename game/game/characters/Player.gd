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
const STICK_RADIUS := 52.0
# Actual UAL overhand throw, with projectile released during the forward swing.
const FIREBALL_ANIMATION := "OverhandThrow"
const FIREBALL_DURATION := 1.3333333
const FIREBALL_RELEASE_TIME := 0.38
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
var _camera: Camera3D = null
var _shop_tween: Tween = null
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
# ULT is paid with energy, which her hits on enemies build up: 0..1.
var energy := 0.0
const ENERGY_FULL := 100.0 # Damage dealt for a full bar: two and a half combos.
# HUD button name -> time of the last press, for its short press flash.
var hud_pressed := {}
var _shot_skill := 0
var _shot_direction := Vector3.FORWARD
var ride: Node3D # The train while she sits in it.
var train_walk: Node = null # The train she is walking around inside, or null.
var _walk_layer := 0
var wardrobe_open := false
var settings_open := false # True while the gear settings panel is open.
var backpack_open := false # True while the backpack box panel is open.
var shop_open := false # True while the shop panel is open.
var placing := false # Building placement: attacks pause while she walks the piece in.
var placement_cam := false # Close camera, her framed left, while placing.
var look_sensitivity := 1.0 # Set from the settings: how far a drag turns the camera.
var full_map_open := false
var _full_map: Control = null
var inside_house := false
var inside_shop := false
var resting_on_bed := false
var _bed_lerp := 0.0
var _bed_yaw := 0.78
var _bed_pitch := -0.44
var _bed_settled := false
var _sleep_advanced := false # Sleep skips the night: once the lie pose settles, the clock jumps to morning.
var _source_model: Node3D
var _source_skeleton: Skeleton3D
var _whoosh_audio: AudioStreamPlayer
var _impact_shake: Tween
var _moving_throw := false
var max_health := 1248.0
var health := 1248.0
var _damage_invulnerability := 0.0
const ZHAO_VISUAL := preload("res://game/characters/ZhaoVisual.gd")
const SaveGame := preload("res://game/SaveGame.gd")
const MAID_VISUAL := preload("res://game/characters/MaidVisual.gd")
const DRAGON_PET := preload("res://game/characters/DragonPet.gd")
const SWORD_TRAIL := preload("res://game/characters/SwordTrail.gd")
const SWORD_VFX := preload("res://game/characters/SwordVfx.gd")
const ZHAO_SOUNDS := preload("res://game/characters/ZhaoSounds.gd")
const GROUND_MARKS := preload("res://game/characters/GroundMarks.gd")
var character_id := "zhao"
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
const EVADE_HOLD_TIME := 0.16 # Dash held this long turns the rest of the dash into ExSpecial.
# ATK or EVADE pressed this long before a blow lands, in seconds: wide enough for a
# thumb and the delay of a touchscreen.
const PARRY_WINDOW := 0.30
const DODGE_WINDOW := 0.30
const PARRY_QUIET := 0.55 # ATK must have rested this long: hammering it never parries.
const PARRY_CLASH := 0.30 # Moment in ParryAid_Start at which the blades meet.
const PARRY_HITSTOP := 0.11
const PARRY_FREE := 0.35 # From here a held stick walks out of the recoil.
const PARRY_SLIDE := 0.4 # Share of the authored recoil of 3.4 m.
const PARRY_PUSH := 5.5 # Metres per second the enemy is thrown back with.
const COUNTER_WINDOW := 1.5
const COUNTER_CLIP := "Attack_Counter_01"
const EXSPECIAL_CLIP := "Attack_ExSpecial_01"
const COUNTER_HITS := [3.0, 3.0, 10.0] # A combo step deals 8 in all.
const COUNTER_RANGE := 12.0
const COUNTER_DASH := 24.0 # So the first slash already reaches a shooter far away.
# After a perfect dodge the world runs at this pace while she keeps her own.
const SLOW_PACE := 0.22
const SLOW_TIME := 1.5
const SLOW_OUT := 0.4 # The last part, in which the world gathers speed again.
const SLOW_REST := 3.0 # Until the next one.
# Seconds inside each authored clip, measured from the blade tip's speed
# (game/tests/zhao_clip_probe.gd). strikes: blade contact. chain: the next
# buffered step may start. free: the swing has settled, a held stick may walk away.
const SKILL_DAMAGE := 10.0 # Same as the bolt in Fireball.gd.
const SKILL_EXTRA_DAMAGE := 2.0 # Each further slash of the same cast.
const ULT_START := "SwitchIn_Attack_Ex_Start"
const ULT_CLIP := "SwitchIn_Attack_Ex"
const ULT_FROM := 1.35 # Skips the long crouch before the leap.
const ULT_AIRBORNE := 1.55
const ULT_GLIDE := 14.0 # Metres per second at most.
const ULT_SLASH := 4.0
const ULT_SLAM := 30.0
const ULT_BLOW_RADIUS := 4.2 # Around the last blow.
const ROW_DAMAGE := 15.0 # The ice that runs on from there; only for those the blow missed.
const ROW_SPEED := 26.0
const ROW_LENGTH := 13.0
# The last frames before that blow: black and white, the world almost at rest.
const IMPACT_FROM := 1.46
const IMPACT_TIME := 0.65 # Real seconds.
const IMPACT_PACE := 0.05
const IMPACT_OWN := 0.07 # Her own pace, so the blade arrives as it ends.
# ATK held: sword into the ground, a short perch on it, then a low roll of slashes.
const HOLD_TIME := 0.32
const CHARGE := ["Attack_Branch_01_Start", "Attack_Branch_01_End", "Attack_Branch_02"]
const CHARGE_LEAVE := [0.30, 0.95, 1.65] # When the next part takes over.
const CHARGE_ENTER := [0.0, 0.20, 0.04]
const CHARGE_HITS := [[2.0], [6.0], [2.0, 2.0, 2.0, 2.0, 2.0, 12.0]]
const PLANT_RADIUS := 2.8
const CHARGE_REACH := 0.7 # More than a plain slash: arcs of ice fly off the blade.
const STRIKE_REACH := 1.75 # From her centre to the enemy's surface.
const BLADE_MARGIN := 0.3 # Armour and limbs around the body's core.
const SLAM_RADIUS := 2.6 # Around the blow that closes the charge attack.
const ATTACK_TIMING := {
	"Attack_Normal_01": {"strikes": [0.27], "chain": 0.50, "free": 1.00},
	"Attack_Normal_02": {"strikes": [0.37], "chain": 0.60, "free": 0.90},
	"Attack_Normal_03": {"strikes": [0.10, 0.28, 0.57], "chain": 0.70, "free": 0.80},
	"Attack_Normal_04": {"strikes": [0.42, 0.74], "chain": 0.90, "free": 1.10},
	"Attack_Normal_05": {"strikes": [0.27, 0.53, 0.80, 1.33], "chain": 1.50, "free": 1.60},
	"Attack_Rush": {"strikes": [0.17, 0.30], "chain": 0.55, "free": 0.90},
	"Attack_ExSpecial_01": {"strikes": [0.25, 0.55], "chain": 0.65, "free": 1.00},
	"Attack_Counter_01": {"strikes": [0.12, 0.33, 0.68], "chain": 0.95, "free": 1.00},
	"Attack_Special_01": {"strikes": [], "free": 1.20},
	"SwitchIn_Attack_Ex_Start": {"strikes": [], "free": 99.0},
	"SwitchIn_Attack_Ex": {"strikes": [], "free": 1.95},
	"Attack_Branch_01_Start": {"strikes": [0.13], "chain": 99.0, "free": 99.0},
	"Attack_Branch_01_End": {"strikes": [0.45], "chain": 99.0, "free": 99.0},
	"Attack_Branch_02": {"strikes": [0.18, 0.30, 0.42, 0.56, 0.70, 1.05], "chain": 1.30, "free": 1.45},
}
# Blade strikes inside the two skill clips, for their effects; damage is separate.
const SKILL_BEATS := {
	"Attack_Special_01": [0.25, 0.43],
	"SwitchIn_Attack_Ex": [0.10, 0.20, 0.35, 1.25, 1.53],
}
const THREAT_FLASH := preload("res://game/enemies/ThreatFlash.gd")
var _threat_flash: Node3D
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
var _push := Vector3.ZERO # Speed at which a wave carries her off.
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
var _attack_quiet := 10.0 # Since the last press of ATK.
var _parry_enemy: Node3D # Whose blow she is about to stop.
var _parry_left := 0.0
var _counter_target: Node3D
var _counter_left := 0.0
var _counter_full := COUNTER_WINDOW
var _slow_left := 0.0
var _slow_rest := 0.0
var impact_age := INF # Real seconds since the black and white frame began.
var _row := {} # The ice running on from the last blow of ULT.
var _hold := -1 # Finger, mouse or key on ATK.
var _hold_time := 0.0
var _evade_hold_by := -1 # Finger, mouse or key holding the dash button.
var _evade_hold_time := 0.0
var _evade_moving := false # The dash that is running started under the stick.
var _heat := 0.0
var parries := 0 # These three are for the tests.
var counters := 0
var slowmos := 0
var charges := 0
var impacts := 0
const MOUSE_HOLD := 100
const KEY_HOLD := 101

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
	_zhao = _make_visual("zhao")
	call_deferred("_brighten_character", _zhao)

	# Her dragon companion flies at her shoulder; at night she carries the
	# candle light that appears as the day darkens (see DragonPet._build_glow).
	var _pet: Node3D = DRAGON_PET.new() as Node3D
	_pet.name = "DragonPet"
	add_child(_pet)
	_pet.call("configure", self)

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
	camera.far = 460.0 # The other island is a shape in the haze.
	camera.current = true
	_spring.add_child(camera)
	_camera = camera
	# Soft fill that rides the camera so Zhao and Maid stay readable at
	# dusk and night without lifting the whole world's lighting.
	var fill := SpotLight3D.new()
	fill.name = "CharacterFill"
	fill.light_color = Color(1.0, 0.98, 0.94)
	fill.light_energy = 1.15
	fill.spot_range = 30.0
	fill.spot_angle = 55.0
	fill.spot_attenuation = 0.8
	fill.shadow_enabled = false
	fill.position = Vector3(0.0, 0.25, 0.0)
	camera.add_child(fill)
	_update_camera()
	_sounds = ZHAO_SOUNDS.new()
	for clip: String in ATTACK_TIMING:
		_sounds.strikes[clip] = ATTACK_TIMING[clip].strikes
	_sounds.strikes["Attack_Special_01"] = SKILL_BEATS["Attack_Special_01"]
	add_child(_sounds)
	_whoosh_audio = _make_sfx("BoltWhooshAudio", "res://game/audio/sfx/spear_whoosh.wav", -19.0)
	process_priority = 100
	_sword_vfx = SWORD_VFX.new()
	_sword_vfx.shattered.connect(func() -> void: _sounds.play(_sounds.SHATTER, -3.0))
	get_parent().add_child.call_deferred(_sword_vfx)
	_ground_marks = GROUND_MARKS.new()
	get_parent().add_child.call_deferred(_ground_marks)
	_threat_flash = THREAT_FLASH.new()
	_threat_flash.player = self
	add_child(_threat_flash)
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
		# Sword is sheathed while exploring, indoors, resting, or sitting in the train.
		var hide_blade: bool = inside_house or resting_on_bed or ride != null or (_combat_hold <= 0.0 and _sword_time <= 0.0 and bool(_zhao.get("_native_action")))
		_zhao.set_sword_visible(not hide_blade and not str(_zhao.playing_clip()).begins_with(str(_zhao.CITY)))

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

func get_visual() -> Node3D:
	return _visual

func get_zhao() -> Node3D:
	return _zhao

## Whether she could step into the train now.
func can_ride() -> bool:
	if inside_house or resting_on_bed or wardrobe_open or full_map_open or _death_timer > 0.0:
		return false
	var artifact := get_parent().get_node_or_null("HologramArtifact")
	return ride == null and (artifact == null or artifact.get("state") == "idle")

## Aboard the train she stands visibly inside the carriage; Train.gd mounts
## her visual inside the coach and switches to the interior camera.
func enter_train(train: Node3D) -> void:
	_stand_down()
	ride = train
	_pivot.visible = false
	_walk_layer = collision_layer
	collision_layer = 0
	if is_instance_valid(_visual):
		_visual.visible = true

func leave_train(at: Vector3, yaw: float) -> void:
	ride = null
	_let_go_controls()
	_visual.visible = true
	_pivot.visible = true
	collision_layer = _walk_layer
	global_position = at
	velocity = Vector3.ZERO
	_evade_timer = 0.0
	_evade_cooldown = 0.0
	_visual.position = Vector3.ZERO
	_visual.rotation = Vector3(0.0, yaw + PI, 0.0)
	_turn_target = _visual.rotation.y
	_yaw = yaw
	_pitch = -0.22
	_update_camera()
	_follow_camera(0.0)
	_pivot.global_position = _camera_anchor()
	(_pivot.get_node("SpringArm/Camera3D") as Camera3D).make_current()

func _let_go_controls() -> void:
	_hold = -1
	stick_touch = -1
	look_touch = -1
	_mouse_looking = false
	move_input = Vector2.ZERO

# Whatever she was doing ends here.
func _stand_down() -> void:
	_let_go_controls()
	_cancel_sword()
	_end_tricks()
	_evade_timer = 0.0
	_shot_timer = 0.0
	if is_instance_valid(_sword_trail):
		_sword_trail.clear()
	if is_instance_valid(_zhao):
		_zhao.release_action()
	velocity = Vector3.ZERO

func set_wardrobe_open(value: bool) -> void:
	wardrobe_open = value
	_hold = -1
	stick_touch = -1
	look_touch = -1
	_mouse_looking = false
	move_input = Vector2.ZERO
	if value:
		velocity.x = 0.0
		velocity.z = 0.0
		_shot_timer = 0.0
		_cancel_sword()
		_end_tricks()
		_evade_timer = 0.0
		if is_instance_valid(_zhao):
			_zhao.release_action()

## Gentle self-illumination for the playable character only: a low
## emission tinted by each material's own albedo keeps her readable in
## shade, dusk and night while the world keeps its own lighting.
func _lifted_emission_image(tex: Texture2D) -> Texture2D:
	# Emission copy of the albedo with shadows lifted toward a dim grey, so
	# near-black cloth/hair (Maid's dress and hair at night) keeps a readable
	# form instead of vanishing into the dark. One alpha blend over a
	# duplicate: blacks rise toward ~0.15, whites barely move.
	var img := tex.get_image()
	if img == null or img.is_empty():
		return null
	var out_img := img.duplicate() as Image
	if out_img == null:
		return null
	out_img.convert(Image.FORMAT_RGBA8)
	var veil := Image.create(out_img.get_width(), out_img.get_height(), false, Image.FORMAT_RGBA8)
	veil.fill(Color(0.30, 0.30, 0.34, 0.5))
	out_img.blend_rect(veil, Rect2i(0, 0, out_img.get_width(), out_img.get_height()), Vector2i.ZERO)
	return ImageTexture.create_from_image(out_img)

func _brighten_character(root: Node) -> void:
	# Character-only lift so Zhao/Maid stay readable at dusk/night without
	# brightening the world: standard materials get a soft self-emission
	# from their own albedo; Zhao's toon shader material gets a brighter
	# albedo tint instead (surface overrides hide the mesh materials).
	if root == null:
		return
	var is_maid := false
	var root_script := root.get_script() as Script
	if root_script != null and "MaidVisual" in root_script.resource_path:
		is_maid = true
	var seen: Dictionary = {}
	for mi_v in root.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_v as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var mats: Array = [mi.mesh.surface_get_material(si), mi.get_surface_override_material(si)]
			for raw_v in mats:
				var raw := raw_v as Material
				if raw == null or seen.has(raw.get_rid()):
					continue
				seen[raw.get_rid()] = true
				if raw.has_meta("character_brightened"):
					continue
				var mat := raw as StandardMaterial3D
				if mat != null:
					if mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
						mat.emission_enabled = true
						mat.emission_energy_multiplier = 0.18
						if mat.albedo_texture != null:
							var lifted := _lifted_emission_image(mat.albedo_texture)
							mat.emission_texture = lifted if lifted != null else mat.albedo_texture
							mat.emission = Color(1.0, 1.0, 1.0)
						else:
							mat.emission_texture = null
							mat.emission = mat.albedo_color.lightened(0.35)
					raw.set_meta("character_brightened", true)
					continue
				var sm := raw as ShaderMaterial
				if sm != null:
					var tint_v: Variant = sm.get_shader_parameter("albedo_tint")
					if tint_v is Color:
						var tint: Color = tint_v
						sm.set_shader_parameter("albedo_tint", Color(tint.r * 1.12, tint.g * 1.12, tint.b * 1.12, tint.a))
					if sm.shader != null and sm.shader.get_shader_uniform_list().has("emission_lift"):
						sm.set_shader_parameter("emission_lift", 0.5 if is_maid else 0.15)
					raw.set_meta("character_brightened", true)


## Smooth sideways camera shift while the food shop panel is open, so
## the character glides left in frame instead of jumping.
func set_shop_framing(on: bool) -> void:
	if _camera == null:
		return
	if _shop_tween != null and _shop_tween.is_valid():
		_shop_tween.kill()
	_shop_tween = create_tween()
	_shop_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_shop_tween.tween_property(_camera, "h_offset", 1.6 if on else 0.0, 0.45)


# Swap the playable character (Zhao or Maid) live. The wardrobe
# screen calls this while open; every visual exposes the same API, so the
# rest of the game never notices. The choice persists in the save.
func set_character(id: String) -> void:
	if not (id in ["zhao", "maid"]):
		return
	if id == character_id and is_instance_valid(_zhao):
		return
	if is_instance_valid(_zhao):
		var old := _zhao
		_zhao = null
		old.visible = false
		_visual.remove_child(old)
		old.free()
	var created := _make_visual(id)
	var used := id
	if created == null and id != "zhao":
		created = _make_visual("zhao")
		used = "zhao"
	_zhao = created
	character_id = used
	_brighten_character(_zhao)
	if is_instance_valid(_zhao):
		_zhao.set("exploring", _combat_hold <= 0.0)
		if resting_on_bed:
			_zhao.call("set_pose_mode", "lie")
	var values := SaveGame.load_values()
	values["character"] = used
	SaveGame.save_values(values)


func _make_visual(id: String) -> Node3D:
	if id == "maid":
		var maid: Node3D = MAID_VISUAL.new()
		maid.name = "ZhaoVisual"
		_visual.add_child(maid)
		if maid.call("setup"):
			return maid
		_visual.remove_child(maid)
		maid.free()
		return null
	if _source_skeleton != null and _animation != null:
		var zhao: Node3D = ZHAO_VISUAL.new()
		zhao.name = "ZhaoVisual"
		_visual.add_child(zhao)
		if zhao.call("setup", _source_skeleton, _animation):
			_source_model.visible = false
			# Nothing reads its pose any more; the clip names still drive the logic.
			_animation.active = false
			return zhao
		_visual.remove_child(zhao)
		zhao.free()
	return null


func set_move_input(value: Vector2) -> void:
	move_input = value.limit_length(1.0)

# Current keyboard/analog input, before any action lock.
func _requested_input() -> Vector2:
	if wardrobe_open or full_map_open or backpack_open or shop_open or resting_on_bed:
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
	if ride != null or wardrobe_open or full_map_open or inside_house or resting_on_bed or _death_timer > 0.0 or _evade_cooldown > 0.0 or not is_on_floor() or not is_instance_valid(_zhao):
		return
	if _in_ult():
		_damage_invulnerability = 0.0 # Only as long as she stays in it.
	var threat := _threat(DODGE_WINDOW) if _slow_left <= 0.0 else null
	var saved := threat != null and _damage_invulnerability <= float(threat.call("blow_in"))
	var stick := _stick_direction()
	var moving := stick != Vector3.ZERO
	_evade_moving = moving
	if moving:
		_evade_direction = stick
		_visual.rotation.y = atan2(_evade_direction.x, _evade_direction.z)
	else:
		_evade_direction = -_visual.global_basis.z.normalized()
	_evade_direction.y = 0.0
	_cancel_sword()
	_shot_timer = 0.0
	_evade_timer = EVADE_DURATION
	_evade_cooldown = 0.65
	_damage_invulnerability = maxf(_damage_invulnerability, 0.22)
	var perfect := saved and _slow_rest <= 0.0
	_zhao.play_original(("Evade_Front_01" if perfect else "Evade_Front") if moving else "Evade_Back")
	_sounds.play(_sounds.DASH, -7.0)
	if saved: # In time is in time, also while the slow motion still rests.
		_damage_invulnerability = maxf(_damage_invulnerability, float(threat.call("blow_in")) + 0.15)
	if perfect:
		_begin_slowmo(threat)

# The enemy whose blow lands on her next, within `limit` seconds.
func _threat(limit: float) -> Node3D:
	var next: Node3D = null
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if _is_target(enemy) and enemy.has_method("blow_in"):
			var left: float = enemy.call("blow_in")
			if left <= limit:
				limit = left
				next = enemy
	return next

func _begin_slowmo(enemy: Node3D) -> void:
	slowmos += 1
	_slow_left = SLOW_TIME
	Engine.time_scale = SLOW_PACE
	# The blow still crawls towards her; nothing may touch her in the meantime.
	_damage_invulnerability = SLOW_TIME + 0.2
	_open_counter(enemy, SLOW_TIME)
	_sounds.play(_sounds.DODGE)
	_sounds.say(_sounds.DODGE_VOICE, _sounds.HEAVY)
	if _sword_vfx != null:
		_sword_vfx.ring(global_position)

func _end_slowmo() -> void:
	if _slow_left > 0.0:
		_slow_left = 0.0
		_slow_rest = SLOW_REST
		Engine.time_scale = 1.0

# Her own time: the engine slows every clock in the world, she keeps the real one.
func _own_time(delta: float) -> float:
	if impact_age < INF:
		impact_age += 1.0 / Engine.physics_ticks_per_second
		if impact_age < IMPACT_TIME:
			Engine.time_scale = IMPACT_PACE
			return IMPACT_OWN / Engine.physics_ticks_per_second
		if impact_age > IMPACT_TIME + 1.0:
			impact_age = INF
		elif Engine.time_scale == IMPACT_PACE:
			Engine.time_scale = 1.0
	if _slow_left <= 0.0:
		return delta
	_slow_left -= 1.0 / Engine.physics_ticks_per_second
	if _slow_left <= 0.0:
		_slow_left = 0.001
		_end_slowmo()
	else:
		Engine.time_scale = lerpf(1.0, SLOW_PACE, smoothstep(0.0, SLOW_OUT, _slow_left))
	return 1.0 / Engine.physics_ticks_per_second

## 0..1 over the black and white moment, 1 when there is none.
func impact_share() -> float:
	return minf(impact_age / IMPACT_TIME, 1.0)

func _begin_impact() -> void:
	impacts += 1
	impact_age = 0.0
	Engine.time_scale = IMPACT_PACE

func _end_impact() -> void:
	if impact_age < INF:
		impact_age = INF
		if Engine.time_scale == IMPACT_PACE:
			Engine.time_scale = 1.0

func _open_counter(enemy: Node3D, time: float) -> void:
	_counter_target = enemy
	_counter_left = time
	_counter_full = time

func _end_tricks() -> void:
	_parry_left = 0.0
	_parry_enemy = null
	_counter_left = 0.0
	_counter_target = null
	_end_slowmo()

## Share of the time that is left to answer with a counter; 0 when there is none.
func counter_share() -> float:
	return clampf(_counter_left / _counter_full, 0.0, 1.0)

## Seconds the slow motion still lasts.
func slow_left() -> float:
	return _slow_left

# ATK just before a blow: she steps in and meets it. Refused after hammering, when
# nobody strikes, or with her back to the enemy.
func _try_parry(quiet: float) -> bool:
	if quiet < PARRY_QUIET or _slow_left > 0.0 or _evade_timer > 0.0 or _shot_timer > 0.0 or not is_on_floor():
		return false
	var enemy := _threat(PARRY_WINDOW)
	if enemy == null:
		return false
	var ahead := _flat_offset(enemy).normalized()
	if _visual.global_basis.z.dot(ahead) <= 0.0:
		return false
	var left: float = enemy.call("blow_in")
	_cancel_sword()
	_parry_enemy = enemy
	_parry_left = left + 0.2
	_visual.rotation.y = atan2(ahead.x, ahead.z)
	_zhao.play_original("ParryAid_Start", true, 0.05)
	_zhao.skip_to(maxf(0.0, PARRY_CLASH - left))
	return true

## Asked by an enemy at the moment of its blow.
func is_bracing(enemy: Node3D) -> bool:
	return _parry_left > 0.0 and enemy == _parry_enemy

func _parry(enemy: Node3D) -> void:
	parries += 1
	_parry_left = 0.0
	_parry_enemy = null
	_damage_invulnerability = maxf(_damage_invulnerability, 0.6)
	var ahead := _flat_offset(enemy).normalized()
	var point: Vector3 = _zhao.sword_grip_position().lerp(_zhao.sword_tip_position(), 0.6)
	point.y = maxf(point.y, global_position.y + 0.55)
	if _sword_vfx != null:
		_sword_vfx.clash(point, ahead.cross(Vector3.UP), global_position.y)
	_zhao.play_original("ParryAid_H", true, 0.05)
	_sword_hitstop = PARRY_HITSTOP
	_sounds.play(_sounds.PARRY, 1.0)
	_sounds.play(_sounds.PARRY_RING, -9.0)
	_sounds.say(_sounds.PARRY_VOICE, _sounds.HEAVY)
	shake_camera(0.075)
	_open_counter(enemy, COUNTER_WINDOW)
	if enemy.has_method("parried"):
		enemy.call("parried", ahead * PARRY_PUSH if _flat_offset(enemy).length() < 4.0 else Vector3.ZERO)

# The step into the blow stops at the enemy's body; a shot is met on the spot.
# The recoil is shorter than authored, or every parry would cost the duel's distance.
func _parry_step(clip: String, root_delta: Vector3) -> Vector3:
	if clip == "ParryAid_H":
		return root_delta * PARRY_SLIDE
	if not _is_target(_parry_enemy) or _parry_enemy.call("blow_flies"):
		return Vector3.ZERO
	var offset := _flat_offset(_parry_enemy)
	var ahead := offset.normalized()
	return ahead * clampf(root_delta.dot(ahead), 0.0, maxf(0.0, offset.length() - _girth(_parry_enemy) - 0.8))

func _start_counter(direction: Vector3) -> bool:
	if _shot_timer > 0.0 or not is_on_floor():
		return false
	var target := _counter_target if _is_target(_counter_target) else _assist_target(direction)
	_counter_left = 0.0
	_counter_target = null
	if target == null or _flat_offset(target).length() > COUNTER_RANGE:
		return false
	counters += 1
	_cancel_sword()
	_evade_timer = 0.0
	_sword_target = target
	var ahead := _flat_offset(target)
	_visual.rotation.y = atan2(ahead.x, ahead.z)
	_combo_index = 0 # The combo opens again after it.
	_swing(COUNTER_CLIP, 0.05)
	_damage_invulnerability = maxf(_damage_invulnerability, 0.85)
	return true

# SKILL (0) or ULT (1): one press is one cast.
func cast_skill(index: int) -> bool:
	select_skill(index)
	return request_shot()

func _in_ult() -> bool:
	return is_instance_valid(_zhao) and _zhao.action_clip() in [ULT_START, ULT_CLIP]

## The energy for ULT: 1 when it can be cast.
func ult_ready() -> float:
	return energy

func _gain_energy(damage: float) -> void:
	energy = minf(1.0, energy + damage / ENERGY_FULL)

func request_shot() -> bool:
	if selected_skill == 1 and energy < 1.0:
		return false
	if wardrobe_open or full_map_open or inside_house or resting_on_bed or placing or _shot_timer > 0.0 or _sword_time > 0.0 or _evade_timer > 0.0 or _death_timer > 0.0 or (is_instance_valid(_zhao) and _zhao._native_action and _zhao.action_clip() != "ParryAid_H") or not is_on_floor() or _animation == null or not _animation.has_animation(FIREBALL_ANIMATION):
		return false
	# The visual body's +Z is its actual forward, regardless of camera yaw.
	var facing := _visual.global_basis.z
	facing.y = 0.0
	if facing.length_squared() < 0.001:
		facing = Vector3.FORWARD
	_shot_direction = facing.normalized()
	_sword_target = _assist_target(_stick_direction())
	if _sword_target != null:
		_shot_direction = _flat_offset(_sword_target).normalized()
		_visual.rotation.y = atan2(_shot_direction.x, _shot_direction.z)
	_moving_throw = move_input.length() > 0.1 or Vector2(velocity.x, velocity.z).length() > 0.3 or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT)
	_shot_timer = FIREBALL_DURATION
	_shot_skill = selected_skill
	_skill_beat = 0
	if is_instance_valid(_zhao):
		if selected_skill == 0:
			_zhao.play_original("Attack_Special_01")
		else:
			_zhao.play_original(ULT_START, true, 0.10)
			_zhao.skip_to(ULT_FROM)
			energy = 0.0
			_row = {}
			_damage_invulnerability = maxf(_damage_invulnerability, 3.4) # She is in the air.
	_end_impact()
	_spell_fired = selected_skill == 1 # Only SKILL throws a bolt.
	_skill_victims.clear()
	_beat_hits.clear()
	_beat_touches.clear()
	_strike_from = global_position
	return true

# Melee is separate from the skill input.
# Every press is one combo step: it starts at once when the current swing is
# past its chain point, otherwise it waits in the queue with its own direction.
func request_sword_attack() -> bool:
	if wardrobe_open or full_map_open or inside_house or resting_on_bed or placing or _death_timer > 0.0 or _animation == null or not is_instance_valid(_zhao):
		return false
	var direction := _stick_direction()
	var quiet := _attack_quiet
	_attack_quiet = 0.0
	if _parry_left > 0.0:
		return false # Braced already; the blow arrives in a moment.
	if not _in_ult() and (_counter_left > 0.0 and _start_counter(direction) or _try_parry(quiet)):
		return true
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
	if skill_clip == ULT_START or SKILL_BEATS.has(skill_clip):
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
	if inside_house or ride != null or resting_on_bed:
		return false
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
	if _zhao.action_clip() == ULT_START: # Nobody walks while still crouching.
		striking = _zhao.action_position() > ULT_AIRBORNE
	var step := minf(closing, maxf(0.0, distance - stop))
	if striking and distance > stop + ASSIST_DRIFT:
		var left := maxf(float(beats.times[beats.done]) - float(beats.at), delta)
		step = maxf(step, minf((distance - stop) / left, COUNTER_DASH if _sword_clip == COUNTER_CLIP and _sword_time > 0.0 else ASSIST_DASH) * delta)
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
	_swing("Attack_Rush" if rushing else "Attack_Normal_%02d" % _combo_index, 0.08)

func _swing(clip: String, blend: float) -> void:
	_strike_from = global_position
	_beat_hits.clear()
	_beat_touches.clear()
	_sword_clip = clip
	_sword_duration = _zhao.play_original(_sword_clip, true, blend)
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

# Dash held: the rest of the dash becomes the ExSpecial slash, aimed like a step.
func _try_exspecial() -> bool:
	if _evade_timer <= 0.0 or ride != null or wardrobe_open or full_map_open or inside_house or resting_on_bed or _death_timer > 0.0 or not is_on_floor() or not is_instance_valid(_zhao) or _in_ult():
		return false
	_cancel_sword()
	_evade_timer = 0.0
	# Aimed like the step she is taking: where the move stick points now,
	# else along the dash she started, else straight ahead she faces.
	# (It read -basis.z before, so a held dash struck backwards.)
	var direction := _stick_direction()
	if direction == Vector3.ZERO and _evade_moving:
		direction = _evade_direction
	if direction == Vector3.ZERO:
		direction = _visual.global_basis.z.normalized()
	direction.y = 0.0
	_sword_target = _assist_target(direction, _sword_target if _is_target(_sword_target) else null)
	if _sword_target != null:
		direction = _flat_offset(_sword_target).normalized()
	if direction != Vector3.ZERO:
		_visual.rotation.y = atan2(direction.x, direction.z)
	_combo_index = 0
	_swing(EXSPECIAL_CLIP, 0.05)
	return true

# ATK is still held after the slash it began with.
func _try_charge() -> bool:
	if wardrobe_open or not is_on_floor() or not is_instance_valid(_zhao) or _shot_timer > 0.0 or _evade_timer > 0.0 or _parry_left > 0.0 or _counter_left > 0.0:
		return false
	if _sword_time > 0.0:
		var strikes: Array = ATTACK_TIMING[_sword_clip].strikes
		if _sword_elapsed < float(strikes[-1]) + 0.04 or _sword_hitstop > 0.0 or _sword_clip == CHARGE[2] and _sword_elapsed < float(ATTACK_TIMING[_sword_clip].chain):
			return false
	elif _zhao._native_action:
		return false
	charges += 1
	var direction := _stick_direction()
	var previous := _sword_target if _is_target(_sword_target) else null
	_combo_queue.clear()
	_sword_target = _assist_target(direction, previous)
	if _sword_target != null:
		direction = _flat_offset(_sword_target)
	if direction != Vector3.ZERO:
		_visual.rotation.y = atan2(direction.x, direction.z)
	_combo_index = 0
	_swing(CHARGE[0], 0.08)
	return true

# The parts of the charge attack follow each other without waiting for the finger.
func _run_charge() -> void:
	var part := CHARGE.find(_sword_clip)
	if _sword_time <= 0.0 or part < 0 or _sword_elapsed < float(CHARGE_LEAVE[part]):
		return
	if part == 2:
		_sword_time = 0.0
		_zhao.settle()
		return
	_swing(CHARGE[part + 1], 0.07)
	_zhao.skip_to(CHARGE_ENTER[part + 1])
	_sword_elapsed = CHARGE_ENTER[part + 1]

func _cancel_sword() -> void:
	_end_impact()
	_sword_time = 0.0
	_sword_hitstop = 0.0
	_combo_queue.clear()
	_combo_expiry = 0.0
	_sword_target = null

# The strikes of the running attack: their times, how many are done, the clip time.
func _beats() -> Dictionary:
	if _zhao.action_clip() == ULT_START: # Arrives beside the enemy as she comes down.
		return {"times": [3.0], "done": 0, "at": _zhao.action_position()}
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
	var reach := STRIKE_REACH + (CHARGE_REACH if _sword_time > 0.0 and _sword_clip in CHARGE else 0.0)
	if (ahead - path * walked).length() > reach + _girth(enemy):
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
	if beats.is_empty() or _sword_trail.strength <= 0.0 or _zhao.action_clip() == ULT_START:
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
func _hit_enemies(beat: int, damage: float, heavy: bool, struck: bool, slam := Vector3.INF, radius := SLAM_RADIUS) -> Array[Vector3]:
	var contacts: Array[Vector3] = []
	var facing := _visual.global_basis.z
	facing.y = 0.0
	facing = facing.normalized()
	var blade_height: float = _zhao.sword_tip_position().y
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if not _is_target(enemy) or not enemy.has_method("receive_fireball_hit") or _beat_hits.get(enemy, -1) >= beat:
			continue
		var touched: bool = _beat_touches.get(enemy, -1) == beat
		var slammed: bool = slam.is_finite() and Vector2(enemy.global_position.x - slam.x, enemy.global_position.z - slam.z).length() <= radius + _girth(enemy)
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
		if damage > 0.0:
			_gain_energy(damage)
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
	if _shot_skill == 1:
		return ULT_SLAM if slam else ULT_SLASH
	_gain_energy(SKILL_DAMAGE if full else SKILL_EXTRA_DAMAGE)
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
	var slam := ultimate and struck and beat == SKILL_BEATS[ULT_CLIP].size() - 1
	var contacts := _hit_enemies(beat, 0.0, false, struck, tip if slam else Vector3.INF, ULT_BLOW_RADIUS)
	if slam:
		_sword_impact(tip, 1.0, true, true, true)
		_sounds.hush()
		_sounds.play(_sounds.BOOM, 4.0)
		_sounds.play(_sounds.LAND_ULTIMATE, -5.0)
		shake_camera(0.16)
		_release_row(tip)
	elif not contacts.is_empty():
		_sword_impact(_nearest_contact(contacts), 0.8 if beat == 0 else 0.65, true, false)
		_sounds.play(_sounds.HIT_ULTIMATE if ultimate else _sounds.HIT_SKILL, -3.0 if ultimate else 0.0)
		shake_camera(0.05)
	elif struck:
		_sword_impact(tip, 0.65, false, false)

# From the last blow of ULT three rows of crystals break out of the ground and run
# on ahead. They hurt whoever they reach, once.
func _release_row(from: Vector3) -> void:
	var ahead := _visual.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	from.y = global_position.y
	var struck: Array = _beat_hits.keys().filter(func(enemy: Variant) -> bool: return _beat_hits[enemy] == SKILL_BEATS[ULT_CLIP].size() - 1)
	_row = {"from": from, "ahead": ahead, "age": 0.0, "hit": struck}
	if _sword_vfx != null:
		_sword_vfx.row(from, ahead, ROW_LENGTH, ROW_SPEED, get_parent())

func _run_row(delta: float) -> void:
	if _row.is_empty():
		return
	_row.age += delta
	var front: float = _row.age * ROW_SPEED
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if enemy in _row.hit or not _is_target(enemy) or not enemy.has_method("receive_fireball_hit"):
			continue
		var offset: Vector3 = enemy.global_position - _row.from
		offset.y = 0.0
		var along := offset.dot(_row.ahead)
		if along < 0.0 or along > front or along > ROW_LENGTH or (offset - _row.ahead * along).length() > 0.9 + along * 0.26 + _girth(enemy):
			continue
		_row.hit.append(enemy)
		heavy_hit = true
		enemy.call("receive_fireball_hit", ROW_DAMAGE, self, enemy.global_position + Vector3.UP * 0.8, _row.ahead)
		heavy_hit = false
	if front > ROW_LENGTH:
		_row = {}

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
	_sword_trail.sample(tip, grip, global_position, _is_attack(_zhao.action_clip()) or _zhao.action_clip() == "ParryAid_Start", delta)
	if _sword_vfx != null and _sword_vfx.is_inside_tree():
		_sword_vfx.follow_blade(tip, grip, _sword_trail.swing_velocity, _sword_trail.strength)
	_track_blade()

func _mark_ground(tip: Vector3, grip: Vector3, delta: float) -> void:
	if _ground_marks == null or not _ground_marks.is_inside_tree():
		return
	# Recovery clips sweep the blade over the grass too.
	var clip: String = _zhao.playing_clip()
	var last_hit: bool = (_combo_index == COMBO_STEPS and clip == "Attack_Normal_05" or clip == COUNTER_CLIP) and _sword_strikes == ATTACK_TIMING[clip].strikes.size()
	var heavy: bool = clip == ULT_CLIP and _zhao.action_position() > 1.4
	_ground_marks.follow(tip, grip, self, _visual.global_basis.z, _is_attack(clip), _struck, _swing_power(), last_hit or heavy, delta)

# 0 for the first combo step up to 1 for the finisher; skills hit at full power.
func _swing_power() -> float:
	if _sword_time <= 0.0:
		return 1.0 if _shot_timer > 0.0 or _zhao.action_clip() == ULT_CLIP else 0.0
	if _sword_clip == COUNTER_CLIP:
		return 0.6 # A strong riposte, not a small ULT.
	if _sword_clip in CHARGE:
		return 0.8
	if _sword_clip == EXSPECIAL_CLIP:
		return 0.85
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
	var counter := _sword_clip == COUNTER_CLIP
	var closing := counter and last
	var part := CHARGE.find(_sword_clip)
	var planted := part == 1 and struck
	var finisher := struck and last and (_combo_index == COMBO_STEPS or part == 2)
	# Every strike of the closing attack counts as heavy, and the last of the counter
	# and of the charge attack; that one and the planted sword shake the ground.
	var damage: float = COUNTER_HITS[beat] if counter else CHARGE_HITS[part][beat] if part >= 0 else SWORD_DAMAGE / strikes.size()
	var shaken := planted or part == 2 and last and struck
	var contacts := _hit_enemies(beat, damage, _combo_index == COMBO_STEPS or closing or part == 2 and last, struck, _zhao.sword_tip_position() if shaken else Vector3.INF, PLANT_RADIUS if planted else SLAM_RADIUS)
	var power := _swing_power()
	if contacts.is_empty():
		if struck:
			_sword_impact(_zhao.sword_tip_position(), power, false, finisher)
	else:
		# One burst per swing, on the nearest enemy: a crowd must not stack layers.
		var point := _nearest_contact(contacts)
		_sword_impact(point, power, true, finisher)
		if _sword_clip == "Attack_Rush" or part >= 0:
			_sounds.play(_sounds.HIT_RUSH_LAST if last else _sounds.HIT_RUSH)
		elif counter:
			_sounds.play(_sounds.HIT_COUNTER)
		else:
			_sounds.play(_sounds.HIT_COMBO)
		_sword_hitstop = FINISHER_HITSTOP if finisher or closing else 0.02 if part == 2 else SWORD_HITSTOP
	if finisher:
		_sounds.play(_sounds.HIT_FINISHER)
	elif closing and struck:
		_sounds.play(_sounds.LAND_COUNTER, -3.0)
	if planted:
		_sounds.play(_sounds.FREEZE)
		if _sword_vfx != null:
			var hilt: Vector3 = _zhao.sword_tip_position()
			_sword_vfx.freeze(Vector3(hilt.x, global_position.y, hilt.z), 3.2)
	elif part == 2 and struck and _sword_vfx != null:
		var way := _visual.global_basis.z
		way.y = 0.0
		way = way.normalized()
		# Low and nearly flat, tilted to and fro; the last one stands upright.
		_sword_vfx.arc(global_position + way * 0.8 + Vector3.UP * (1.2 if last else 0.55), way, PI * 0.5 if last else (0.35 if beat % 2 == 0 else -0.35), 2.1 if last else 1.5)
	if finisher or planted or not contacts.is_empty():
		shake_camera(0.085 if finisher else 0.06 if planted else lerpf(0.035, 0.055, power))

func _exit_tree() -> void:
	_end_tricks()
	if is_instance_valid(_sword_trail):
		_sword_trail.queue_free()
	if is_instance_valid(_sword_vfx):
		_sword_vfx.queue_free()
	if is_instance_valid(_ground_marks):
		_ground_marks.queue_free()

func receive_enemy_damage(amount: float, source: Node3D = null) -> void:
	if _death_timer > 0.0 or ride != null:
		return
	if source != null and is_bracing(source):
		_parry(source)
		return
	if _damage_invulnerability > 0.0:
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
		_end_tricks()
		_evade_timer = 0.0
		if is_instance_valid(_sword_trail):
			_sword_trail.clear()
		_death_timer = _zhao.play_original("Death") if is_instance_valid(_zhao) else 0.1
		velocity = Vector3.ZERO
		_shot_timer = 0.0
		var artifact := get_parent().get_node_or_null("HologramArtifact")
		if artifact != null:
			artifact.call("cancel_encounter")

## Back to the diamond near the house directly (used by tests and fallback).
func return_home() -> bool:
	if wardrobe_open or _death_timer > 0.0:
		return false
	teleport_to_world_pos(Vector2(home.x, home.z), "home")
	return true

func _tap_map(at: Vector2) -> bool:
	var map := get_tree().get_first_node_in_group("minimap") as Control
	if map == null or not map.call("contains", at):
		return false
	if not full_map_open and not wardrobe_open and _death_timer <= 0.0:
		open_full_map()
		map.call("tapped")
		return true
	return false

# --------------------------------------------------------- Full Map & Teleport --
func get_full_map() -> Control:
	if _full_map != null and is_instance_valid(_full_map):
		return _full_map
	var layer := CanvasLayer.new()
	layer.name = "FullMapLayer"
	layer.layer = 95
	add_child(layer)
	var script_res := load("res://game/world/FullMap.gd")
	_full_map = script_res.new()
	_full_map.set("player", self)
	layer.add_child(_full_map)
	_full_map.connect("closed", func() -> void: full_map_open = false)
	_full_map.connect("teleport_requested", _on_map_teleport)
	return _full_map

func open_full_map() -> void:
	if wardrobe_open or _death_timer > 0.0:
		return
	_let_go_controls()
	velocity = Vector3.ZERO
	_stand_down()
	full_map_open = true
	var fm := get_full_map()
	fm.call("open_map")

func close_full_map() -> void:
	full_map_open = false
	if _full_map != null and is_instance_valid(_full_map) and bool(_full_map.get("is_open")):
		_full_map.call("close_map")

func toggle_full_map() -> void:
	if full_map_open:
		close_full_map()
	else:
		open_full_map()

func _transition_host(method_name: String) -> Node:
	var p := get_parent()
	if p != null and p.has_method(method_name):
		return p
	if p != null and p.get_parent() != null and p.get_parent().has_method(method_name):
		return p.get_parent()
	var tree := get_tree()
	if tree != null and tree.current_scene != null and tree.current_scene.has_method(method_name):
		return tree.current_scene
	return null

func _on_map_teleport(dest_id: String, world_pos: Vector2, label: String, icon_key: String) -> void:
	full_map_open = false
	var host := _transition_host("request_teleport")
	if host != null:
		host.call("request_teleport", dest_id, world_pos, label, icon_key)
	else:
		teleport_to_world_pos(world_pos, dest_id)

## Warps Zhao safely to a world position, cleanly exiting train or house if needed.
func teleport_to_world_pos(world_pos: Vector2, dest_id: String = "") -> void:
	if ride != null:
		ride.call("let_go", Vector3(world_pos.x, 0.0, world_pos.y))
	if train_walk != null:
		train_walk.set("walker", null)
		train_walk = null
	if resting_on_bed:
		resting_on_bed = false
		collision_layer = _walk_layer
	full_map_open = false
	Engine.time_scale = 1.0
	_stand_down()
	var parent := get_parent()
	var artifact := parent.get_node_or_null("HologramArtifact") if parent != null else null
	if artifact != null and artifact.get("state") != "idle":
		artifact.call("cancel_encounter")
	var allowed := world_pos
	if parent != null and parent.has_method("keep_inside"):
		allowed = parent.call("keep_inside", world_pos)
	var y := 0.05
	if parent != null and parent.has_method("ground_at"):
		y = float(parent.call("ground_at", allowed)) + 0.06
	global_position = Vector3(allowed.x, y, allowed.y)
	velocity = Vector3.ZERO
	_yaw = 0.0
	_pitch = -0.22
	_visual.position = Vector3.ZERO
	_visual.rotation = Vector3(0.0, PI, 0.0)
	_visual.visible = true
	_pivot.visible = true
	_turn_target = _visual.rotation.y
	_update_camera()
	if is_instance_valid(_zhao):
		_zhao.set("exploring", true)
		_zhao.call("set_pose_mode", "none")
		_zhao.call("release_action")
	_follow_camera(0.0)
	_pivot.global_position = _camera_anchor()
	(_pivot.get_node("SpringArm/Camera3D") as Camera3D).make_current()

# ---------------------------------------------------------- House Interior & Bed --
# The front door is walked through in world space, so there is no
# enter offer (and no exit offer below) any more.
# Sleep rules: Zhao can only lie down to rest when it is dark or night
# (daylight below SLEEP_DARK_MAX, i.e. dusk through night to dawn), and can
# only wake up in the morning (MORNING_START..MORNING_END). Lying down at
# night fast-forwards the clock to MORNING_HOUR so she always wakes in the
# morning, never in the middle of the night.
const SLEEP_DARK_MAX := 0.5
const MORNING_START := 6.0
const MORNING_END := 12.0
const MORNING_HOUR := 7.0

func _weather() -> Node:
	var world := get_parent()
	if world == null:
		return null
	return world.get_node_or_null("Weather")

## True while it is dark or night: dusk, night and deep dawn.
func _can_sleep() -> bool:
	var w := _weather()
	if w == null or not w.has_method("hour"):
		return false
	return float(w.get("daylight")) < SLEEP_DARK_MAX

## True during the morning window (06:00-12:00), when waking is allowed.
func _is_morning() -> bool:
	var w := _weather()
	if w == null or not w.has_method("hour"):
		return false
	var h: float = float(w.call("hour"))
	return h >= MORNING_START and h < MORNING_END

func world_offers() -> Array:
	if inside_house or full_map_open or wardrobe_open or resting_on_bed:
		return []
	var world := get_parent()
	if world != null and world.get("shop_house") != null:
		return world.get("shop_house").call("lavender_offers", global_position)
	return []
func house_offers() -> Array:
	if not inside_house or full_map_open or wardrobe_open:
		return []
	if resting_on_bed:
		# Wake only in the morning; while it is still night the button stays
		# hidden so she sleeps through until the clock reaches morning.
		if _is_morning():
			return [["Bangun", wake_up_from_bed]]
		return []
	var world := get_parent()
	var interior: Node3D = world.get("house_interior") if world != null else null
	var opts: Array = []
	if interior != null:
		var bed_d: float = interior.call("bed_distance", global_position)
		var bed_reach := float(interior.get("BED_REACH"))
		if bed_d <= bed_reach and _can_sleep():
			opts.append(["Berbaring", lie_down_on_bed])
	return opts

func lie_down_on_bed() -> void:
	if not inside_house or resting_on_bed:
		return
	# Sleep is allowed only in the dark or at night.
	if not _can_sleep():
		return
	_sleep_advanced = false
	var world := get_parent()
	var interior: Node3D = world.get("house_interior") if world != null else null
	if interior == null:
		return
	resting_on_bed = true
	_bed_settled = false
	_bed_lerp = 0.0
	_bed_yaw = 0.78
	_bed_pitch = -0.46
	_let_go_controls()
	_stand_down()
	health = max_health
	# Disable capsule collision while lying flat on the bed mattress.
	collision_layer = 0
	var bed_center: Vector3 = interior.get("BED_CENTER") + interior.global_position
	var mattress_y: float = float(interior.get("BED_MATTRESS_Y")) + interior.global_position.y
	_visual.rotation = Vector3.ZERO
	_visual.position = Vector3.ZERO
	if is_instance_valid(_zhao):
		_zhao.set("exploring", true)
		_zhao.call("set_pose_mode", "lie")
		var back_y := clampf(float(_zhao.call("lie_back_offset")), -0.20, 0.25)
		var head_z := clampf(float(_zhao.call("lie_head_z_offset")), -1.20, 0.20)
		global_position = Vector3(bed_center.x, mattress_y - back_y + 0.02, bed_center.z - 0.52 - head_z)
		_zhao.set_sword_visible(false)
	else:
		global_position = Vector3(bed_center.x, mattress_y + 0.02, bed_center.z - 0.40)

func wake_up_from_bed() -> void:
	if not inside_house or not resting_on_bed:
		return
	# Waking is allowed only in the morning; she sleeps through the night.
	if not _is_morning():
		return
	resting_on_bed = false
	_bed_lerp = 0.0
	_bed_settled = false
	collision_layer = _walk_layer
	if is_instance_valid(_zhao):
		_zhao.call("set_pose_mode", "none")
		_zhao.call("release_action")
		_zhao.set_sword_visible(false)
	var world := get_parent()
	var interior: Node3D = world.get("house_interior") if world != null else null
	var wake_pos := Vector3(1.6, 0.02, 0.45)
	if interior != null:
		wake_pos = interior.global_position + interior.get("BED_WAKE_POS") + Vector3(0.0, 0.02, 0.0)
	global_position = wake_pos
	velocity = Vector3.ZERO
	_yaw = -0.65
	_pitch = -0.24
	_visual.rotation = Vector3(0.0, PI * 0.45, 0.0)
	_turn_target = _visual.rotation.y
	_update_camera()
	_pivot.global_position = _camera_anchor()

func skill_count() -> int:
	return SKILL_NAMES.size()

func skill_name(index: int) -> String:
	return SKILL_NAMES[index] if index >= 0 and index < SKILL_NAMES.size() else ""

func select_skill(index: int) -> void:
	if index >= 0 and index < SKILL_NAMES.size():
		selected_skill = index

# Pixels of a 1920x1080 screen, so /1.5 in the 1280x720 base. SKILL, ULT and EVADE
# sit on an arc of 190 px around ATK, 52 degrees apart: every neighbour is about
# 46 px (3 mm on a phone) away; the touch targets reach 10 px past the rings. Artwork and touch targets share these helpers.
const ATK_RADIUS := 84.0
const SMALL_RADIUS := 60.0
const TOUCH_MARGIN := 10.0
const ATK_CENTER := Vector2(1660.0, 916.0)
const ARC_RADIUS := 190.0
# Below this height, on the right, the touch belongs to the top bar.
const LOOK_TOP := 118.0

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
	return Vector2(196.0 * scale, viewport_size.y - 196.0 * scale)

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

func _is_attack(clip: String) -> bool:
	return clip.begins_with("Attack_") or clip.begins_with("SwitchIn_")

func _hold_attack(by: int) -> void:
	_hold = by
	_hold_time = 0.0

func _let_go_attack(by: int) -> void:
	if by == _hold:
		_hold = -1

func _hold_evade(by: int) -> void:
	_evade_hold_by = by
	_evade_hold_time = 0.0

func _let_go_evade(by: int) -> void:
	if by == _evade_hold_by:
		_evade_hold_by = -1

func _press_hud_button(button: String, by := MOUSE_HOLD) -> void:
	hud_pressed[button] = Time.get_ticks_msec()
	match button:
		"atk":
			request_sword_attack()
			_hold_attack(by)
		"evade":
			request_evade()
			_hold_evade(by)
		"skill":
			cast_skill(0)
		"ult":
			cast_skill(1)

func _physics_process(world_delta: float) -> void:
	var delta := _own_time(world_delta)
	_attack_quiet += delta
	var host_world := get_parent()
	if host_world != null and host_world.has_method("is_in_house"):
		inside_house = bool(host_world.call("is_in_house", global_position))
		inside_shop = bool(host_world.call("is_in_shop", global_position))
	if full_map_open:
		velocity = Vector3.ZERO
		return
	if ride != null:
		return
	if resting_on_bed:
		velocity = Vector3.ZERO
		if is_instance_valid(_zhao):
			_zhao.call("advance_original", delta)
			if not _bed_settled and float(_zhao.get("_pose_blend")) >= 0.99:
				_bed_settled = true
				# She lay down in the dark: let her sleep through the night and
				# wake in the morning, so the clock jumps to a morning hour once
				# the lie pose has settled (once only).
				if not _sleep_advanced:
					_sleep_advanced = true
					var w := _weather()
					if w != null and w.has_method("set_hour"):
						w.call("set_hour", MORNING_HOUR)
				var world := get_parent()
				var interior: Node3D = world.get("house_interior") if world != null else null
				if interior != null:
					var bed_center: Vector3 = interior.get("BED_CENTER") + interior.global_position
					var mattress_y: float = float(interior.get("BED_MATTRESS_Y")) + interior.global_position.y
					var back_y := clampf(float(_zhao.call("lie_back_offset")), -0.20, 0.25)
					var head_z := clampf(float(_zhao.call("lie_head_z_offset")), -1.20, 0.20)
					global_position = Vector3(bed_center.x, mattress_y - back_y + 0.02, bed_center.z - 0.52 - head_z)
		_update_bed_camera(delta)
		return
	_bed_lerp = maxf(0.0, _bed_lerp - delta * 3.0)
	_run_row(delta)
	if _hold >= 0 and _death_timer <= 0.0:
		_hold_time += delta
		if _hold_time >= HOLD_TIME and _try_charge():
			_hold = -1 # One press, one charge.
	if _evade_hold_by >= 0 and _death_timer <= 0.0:
		_evade_hold_time += delta
		if _evade_hold_time >= EVADE_HOLD_TIME and _try_exspecial():
			_evade_hold_by = -1 # One press, one ExSpecial.
	var hot: bool = _sword_time > 0.0 and (_sword_clip == CHARGE[0] or _sword_clip == CHARGE[1])
	var heat := move_toward(_heat, 1.0 if hot else 0.0, delta * (7.0 if hot else 3.0))
	if heat != _heat and is_instance_valid(_zhao):
		_heat = heat
		_zhao.heat_blade(heat)
	_counter_left = maxf(0.0, _counter_left - delta)
	_slow_rest = maxf(0.0, _slow_rest - delta) if _slow_left <= 0.0 else _slow_rest
	if _parry_left > 0.0:
		_parry_left -= delta
		if _parry_left <= 0.0: # The blow never came: back to normal at once.
			_parry_enemy = null
			if _zhao.action_clip() == "ParryAid_Start":
				_zhao.release_action()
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
			_run_charge()
		var clip: String = _zhao.action_clip()
		if clip == ULT_CLIP and _skill_beat == SKILL_BEATS[ULT_CLIP].size() - 1 and impact_age == INF and _zhao.action_position() >= IMPACT_FROM:
			_begin_impact()
		if clip == ULT_CLIP: # The clip crosses 3 m in five frames; she glides instead.
			root_delta = root_delta.limit_length(ULT_GLIDE * delta)
		if _sword_time > 0.0 or SKILL_BEATS.has(clip) or clip == ULT_START:
			root_delta = _follow_target(root_delta, delta)
		var parrying := clip.begins_with("ParryAid")
		if parrying:
			root_delta = _parry_step(clip, root_delta)
		playing_attack = parrying or _is_attack(clip)
		if SKILL_BEATS.has(clip) and _skill_beat < SKILL_BEATS[clip].size() and _zhao.action_position() >= float(SKILL_BEATS[clip][_skill_beat]):
			_skill_beat += 1
			_struck = true
			_land_skill(_skill_beat - 1, true)
		_sounds.follow(_zhao.playing_clip(), _zhao.action_position())
		_sounds.rest(_zhao.resting() and requested_input == Vector2.ZERO and _combat_hold <= 0.0, delta)
		if requested_input.length() > 0.1:
			if clip == "Hit_Shake":
				_zhao.release_action()
			elif parrying:
				if clip == "ParryAid_H" and _zhao.action_position() >= PARRY_FREE:
					_zhao.release_action()
					playing_attack = false
					root_delta = Vector3.ZERO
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
	# move_and_slide() counts in world time.
	var haste := delta / maxf(get_physics_process_delta_time(), 0.0001)
	velocity *= haste
	velocity += _push * haste
	move_and_slide()
	velocity -= _push * haste
	velocity /= haste
	_push = _push.move_toward(Vector3.ZERO, delta * 34.0)
	if is_instance_valid(_zhao):
		var turn := angle_difference(_visual.rotation.y, atan2(direction.x, direction.z)) if direction.length_squared() > 0.01 else 0.0
		_zhao.update_pose(Vector2(velocity.x, velocity.z).length(), input.length(), delta, turn, _combat_hold <= 0.0)
		_update_sword_trail(delta)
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

# The first thing the train offers, by key.
func _train_offer() -> bool:
	var railway := get_parent().get_node_or_null("Railway")
	var train: Node3D = railway.get("train") if railway != null else null
	var offers: Array = train.call("offers") if train != null else []
	if offers.is_empty():
		return false
	(offers[0][1] as Callable).call()
	return true

# A tap on a visible offer button (the train's Jalan/Duduk/Keluar inside
# the coach) belongs to that offer, not to looking around.
func _tap_offer(point: Vector2) -> bool:
	var hud := get_tree().get_first_node_in_group("combat_hud")
	return hud != null and hud.has_method("offer_at") and bool(hud.call("offer_at", point))

# In the train there is only looking around, the small map and getting off.
func _ride_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _tap_map(touch.position):
				get_viewport().set_input_as_handled()
			elif _tap_offer(touch.position):
				get_viewport().set_input_as_handled()
				return
			elif look_touch == -1:
				look_touch = touch.index
		elif touch.index == look_touch:
			look_touch = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == look_touch:
			ride.call("look", drag.relative)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed and _tap_map(button.position):
				get_viewport().set_input_as_handled()
				return
			_mouse_looking = button.pressed
	elif event is InputEventMouseMotion and _mouse_looking:
		ride.call("look", (event as InputEventMouseMotion).relative)
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_E:
			_train_offer()

func _interact_world() -> bool:
	if resting_on_bed:
		wake_up_from_bed()
		return true
	if inside_house:
		var opts := house_offers()
		if not opts.is_empty():
			(opts[0][1] as Callable).call()
			return true
		return false
	var w_opts := world_offers()
	if not w_opts.is_empty():
		(w_opts[0][1] as Callable).call()
		return true
	return false

func _input(event: InputEvent) -> void:
	if wardrobe_open or full_map_open or settings_open or backpack_open or shop_open:
		if (settings_open or backpack_open) and stick_touch != -1:
			stick_touch = -1
			set_move_input(Vector2.ZERO)
		return
	# Touchscreens may also synthesize a mouse event for the same tap. Handling
	# both toggled the picker open and immediately closed it on some devices.
	# Keep the emulated event available to GUI controls; only skip it here.
	if event.device == InputEvent.DEVICE_ID_EMULATION and (event is InputEventMouseButton or event is InputEventMouseMotion or event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_M:
		toggle_full_map()
		get_viewport().set_input_as_handled()
		return
	if resting_on_bed:
		if event is InputEventKey and event.pressed and not event.echo:
			var rk := event as InputEventKey
			if rk.keycode == KEY_E or rk.keycode == KEY_SPACE or rk.keycode == KEY_ESCAPE:
				wake_up_from_bed()
				get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag:
			var rd := event as InputEventScreenDrag
			_bed_yaw = clampf(_bed_yaw - rd.relative.x * 0.003, -0.4, 1.6)
			_bed_pitch = clampf(_bed_pitch - rd.relative.y * 0.0025, -0.75, -0.18)
		elif event is InputEventMouseMotion and _mouse_looking:
			var rm := event as InputEventMouseMotion
			_bed_yaw = clampf(_bed_yaw - rm.relative.x * 0.003, -0.4, 1.6)
			_bed_pitch = clampf(_bed_pitch - rm.relative.y * 0.0025, -0.75, -0.18)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_mouse_looking = (event as InputEventMouseButton).pressed
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if ride != null:
		_ride_input(event)
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			var pressed := "" if inside_house else hud_button_at(touch.position, viewport_size)
			if not pressed.is_empty():
				_press_hud_button(pressed, touch.index)
				get_viewport().set_input_as_handled()
				return
			if _tap_map(touch.position):
				get_viewport().set_input_as_handled()
				return
			if not inside_house and _tap_offer(touch.position):
				get_viewport().set_input_as_handled()
				return
			if touch.position.x < viewport_size.x * 0.46 and touch.position.y > viewport_size.y * 0.40 and stick_touch == -1:
				stick_touch = touch.index
				stick_center = touch.position
				stick_knob = touch.position
			elif touch.position.x >= viewport_size.x * 0.46 and touch.position.y > LOOK_TOP and look_touch == -1:
				look_touch = touch.index
		else:
			_let_go_attack(touch.index)
			_let_go_evade(touch.index)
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
		if key.keycode == KEY_Q and not key.pressed:
			_let_go_attack(KEY_HOLD)
		if (key.keycode == KEY_SPACE or key.keycode == KEY_SHIFT) and not key.pressed:
			_let_go_evade(KEY_HOLD)
		if key.pressed and not key.echo:
			if key.keycode == KEY_F and not inside_house:
				request_shot()
				get_viewport().set_input_as_handled()
			elif (key.keycode == KEY_SPACE or key.keycode == KEY_SHIFT) and not inside_house:
				request_evade()
				_hold_evade(KEY_HOLD)
			elif key.keycode == KEY_1 and not inside_house:
				select_skill(0)
			elif key.keycode == KEY_2 and not inside_house:
				select_skill(1)
			elif key.keycode == KEY_Q and not inside_house:
				request_sword_attack()
				_hold_attack(KEY_HOLD)
			elif key.keycode == KEY_E:
				if not _interact_world() and not _train_offer() and not inside_house:
					var artifact := get_parent().get_node_or_null("HologramArtifact")
					if artifact != null:
						artifact.call("start_fight")
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if not button.pressed:
				_let_go_attack(MOUSE_HOLD)
				_let_go_evade(MOUSE_HOLD)
			var pressed := "" if inside_house else (hud_button_at(button.position, viewport_size) if button.pressed else "")
			if not pressed.is_empty():
				_mouse_looking = false
				_press_hud_button(pressed)
				get_viewport().set_input_as_handled()
				return
			if button.pressed and _tap_map(button.position):
				get_viewport().set_input_as_handled()
				return
			_mouse_looking = button.pressed and button.position.x > viewport_size.x * 0.46
	elif event is InputEventMouseMotion and _mouse_looking:
		_orbit((event as InputEventMouseMotion).relative)

# The ice bolt leaves the animated hand and travels in physics ticks.
# Targets can opt into damage through Fireball.gd's documented callback.
func _spawn_spell() -> void:
	_sounds.play(_sounds.BOLT_THROW)
	if _whoosh_audio != null and _whoosh_audio.stream != null:
		_whoosh_audio.pitch_scale = 0.85
		_whoosh_audio.play()
	var origin := _fireball_hand_position()
	_spawn_release_sparks(origin)
	var orb := Node3D.new()
	orb.set_script(load("res://game/characters/Fireball.gd"))
	orb.name = "MagicProjectile"
	get_parent().add_child(orb)
	orb.global_position = origin
	orb.call("launch", _shot_direction, self)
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
## A wave of water shoves her back; the stick keeps working meanwhile.
func push_away(speed: Vector3) -> void:
	if _death_timer <= 0.0:
		_push = Vector3(speed.x, 0.0, speed.z)

func shake_camera(strength: float) -> void:
	if wardrobe_open or full_map_open or inside_house or resting_on_bed or _pivot == null:
		return
	var camera := _pivot.get_node_or_null("SpringArm/Camera3D") as Camera3D
	if camera == null:
		return
	if _impact_shake != null and _impact_shake.is_valid():
		_impact_shake.kill()
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	_impact_shake = create_tween().set_ignore_time_scale(true)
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
	if placement_cam:
		# She sits on the left third and the piece gets the middle of the frame.
		anchor += Basis(Vector3.UP, _yaw) * Vector3.RIGHT * 0.85
	var lag := _pivot.global_position - anchor
	if lag.length() > CAMERA_CUT_DISTANCE:
		_pivot.global_position = anchor
		return
	var fighting := _sword_time > 0.0 or _shot_timer > 0.0 or _in_ult() or _evade_timer > 0.0 or _counter_left > 0.0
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
	if inside_house:
		_combat_hold = 0.0
		var target_in := 2.45
		var eye_axis := _spring.global_basis.z.normalized()
		var query := PhysicsRayQueryParameters3D.create(_pivot.global_position, _pivot.global_position + eye_axis * (target_in + 0.15), 1, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var clear := maxf(1.35, _pivot.global_position.distance_to(hit.position) - 0.18)
			if clear < target_in:
				target_in = clear
		_spring.spring_length = lerpf(_spring.spring_length, target_in, 1.0 - exp(-delta * 8.0))
		return
	if placement_cam:
		var place_distance := 2.7
		var place_axis := _spring.global_basis.z.normalized()
		var place_query := PhysicsRayQueryParameters3D.create(_pivot.global_position, _pivot.global_position + place_axis * (place_distance + 0.15), 1, [get_rid()])
		var place_hit := get_world_3d().direct_space_state.intersect_ray(place_query)
		if not place_hit.is_empty():
			place_distance = maxf(1.4, _pivot.global_position.distance_to(place_hit.position) - 0.18)
		_spring.spring_length = lerpf(_spring.spring_length, place_distance, 1.0 - exp(-delta * 6.0))
		return
	var combat := _sword_time > 0.0 or _shot_timer > 0.0 or _in_ult() or _evade_timer > 0.0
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

func _update_bed_camera(delta: float) -> void:
	if _pivot == null or _spring == null:
		return
	var world := get_parent()
	var interior: Node3D = world.get("house_interior") if world != null else null
	var target_anchor := Vector3(-2.35, 0.92, -1.62)
	if interior != null:
		var bc: Vector3 = interior.get("BED_CENTER")
		target_anchor = interior.global_position + Vector3(bc.x + 0.15, 0.94, bc.z + 0.05)
	_bed_lerp = minf(1.0, _bed_lerp + delta * 2.2)
	var w := smoothstep(0.0, 1.0, _bed_lerp)
	_pivot.global_position = _pivot.global_position.lerp(target_anchor, 1.0 - exp(-delta * 8.0))
	_pivot.rotation = _pivot.rotation.lerp(Vector3(_bed_pitch, _bed_yaw, 0.0), 1.0 - exp(-delta * 8.0))
	_spring.spring_length = lerpf(_spring.spring_length, lerpf(2.35, 2.15, w), 1.0 - exp(-delta * 6.0))

func _orbit(delta: Vector2) -> void:
	_yaw -= delta.x * 0.004 * look_sensitivity
	_pitch = clampf(_pitch - delta.y * 0.003 * look_sensitivity, -0.9, 0.25)
	_update_camera()

func _update_camera() -> void:
	if _pivot != null:
		_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
