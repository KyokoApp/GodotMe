extends "res://game/enemies/Monster.gd"
## A floating monster of water. The model has no clips: _pose() moves its few bones
## every frame, so hovering, gliding, winding up, being hit and bursting are all
## springs and sines. `clip` still names what it is doing, for the sounds and the
## tests. It shoots bubbles from its cannon, throws a wave when she comes too close,
## and once it has taken enough it rages: a long stream, then a big ball that bursts.
## Model and sounds: tools/build_water_monster.py and tools/build_water_sounds.py.

const HOLD := 4.0 # Metres it likes to keep.
const DRIFT_SPEED := 0.75
const SHOT_AT := 0.65
const SHOT_GAP := 0.45
const SHOT_RANGE := 10.0
const BUBBLE_SPEED := 10.5
const BUBBLE_RADIUS := 0.95
const BUBBLE_DAMAGE := 90.0
const WAVE_AT := 0.80
const WAVE_NEAR := 2.3 # She is this close: too close.
const WAVE_REACH := 3.3
const WAVE_DAMAGE := 70.0
const WAVE_PUSH := 13.0
const RAGE_TIME := 1.1
const STREAM_AT := 0.95
const STREAM_TIME := 2.4
const STREAM_RANGE := 9.5
const STREAM_WIDTH := 0.62
const STREAM_TURN := 0.5 # Radians a second: slower than she runs.
const STREAM_FRONT := 32.0 # Metres a second.
const STREAM_DAMAGE := 80.0
const BIG_AT := 1.0
const BIG_TIME := 0.95
const BIG_RADIUS := 2.5
const BIG_DAMAGE := 170.0
const BIG_SIZE := 0.52
const BURST_AT := 0.45 # After the last blow.
const RISE_AT := 1.43 # The splash in the sound of its appearance.
const MUZZLE := Vector3(0.0, 0.0, 0.84)

const APPEAR := ["necalevia-select"]
const DIE := ["necalevia-die"]
const SHOOT := ["air_tembak_v1", "air_tembak_v2", "air_tembak_v3"]
const POP := ["air_pecah_v1", "air_pecah_v2"]
const HURT := ["air_kena_v1", "air_kena_v2", "air_kena_v3"]
const BLAST := ["air_ledakan"]
const STREAM := ["air_semburan"]
const CUES := {
	"Shot": [[SHOT_AT, ["air_ancang"], -6.0]],
	"Wave": [[WAVE_AT, ["air_ancang"], -3.0], [WAVE_AT, ["air_gelombang"], 0.0]],
	"Rage": [[1.0, ["air_marah"], 1.0]],
	"Stream": [[STREAM_AT, ["air_ancang"], -3.0], [STREAM_AT + 1.01, STREAM, 0.0]],
	"Big": [[BIG_AT, ["air_marah"], -4.0], [BIG_AT, ["air_bola_besar"], 0.0]],
	"Death": [[BURST_AT, DIE, 4.0]],
	"Born": [[RISE_AT, APPEAR, 0.0]],
}

class Bubble:
	var from: Vector3
	var to: Vector3
	var age := -1.0
	var time := 0.6

# A resident guards one place of the map; the arena's always come for her.
var resident := false
var raging := false
var fury := 0.0 # 1 starts the rage.
var shot_cooldown := 1.2
var wave_cooldown := 0.0
var _body: MeshInstance3D
var _bubbles: Array[Bubble] = []
var _volley := 1 # Bubbles in this shot: one, two, three, one...
var _fired := 0
var _struck := false
var _aim := Vector3.BACK
var _big := Bubble.new()
var _burst_done := false
# Pose.
var _beat := randf() * 10.0
var _spin := 0.0
var _glow := 0.0
var _shake := 0.0 # Fades after a hit.
var _kick := 0.0 # Recoil of the cannon.
var _lean := Vector2.ZERO
var _last := Vector3.ZERO
var _speed := Vector3.ZERO # Its own axes, metres a second.
var _bones := {}
var _rests := {}

func _init() -> void:
	model = "res://game/enemies/WaterMonster.glb"
	max_hp = 100.0
	hp = max_hp
	bar_height = 2.5
	hit_radius = 0.6
	body_radius = 0.5
	body_height = 2.1
	sight = 9.5
	lose_sight = 16.0
	leash = 14.0
	walk_speed = 2.3
	down_time = 2.2
	sink_depth = 0.0
	born_time = 1.9
	solid_at = 1.1
	gate_size = 1.5

func configure(target: CharacterBody3D) -> void:
	if not resident:
		sight = 60.0
		lose_sight = 80.0
		leash = 60.0
	super(target)
	_last = global_position
	if not resident: # The arena's rise before her eyes.
		_enter("born")
		_play("Born")
		vfx.call("gate", global_position, gate_size, true)

func _make_vfx() -> Node3D:
	return preload("res://game/enemies/WaterVfx.gd").new()

func _equip() -> void:
	for i in 3:
		_bubbles.append(Bubble.new())
	vfx.call("setup", 0)
	sounds.call("setup", "necalevia", CUES, [SHOOT, POP, HURT, BLAST])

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
	animator = AnimationPlayer.new() # Empty: the base class only sets its pace.
	visual.add_child(animator)
	skeleton = visual.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for i in skeleton.get_bone_count():
		_bones[skeleton.get_bone_name(i)] = i
		_rests[skeleton.get_bone_name(i)] = skeleton.get_bone_rest(i).origin
	_body = visual.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_body.mesh = WORLD_ART.with_far_versions(_body.mesh, [0.04, 0.09])
	_body.extra_cull_margin = 1.0
	_body.visibility_range_end = 90.0
	var original := _body.mesh.surface_get_material(0) as BaseMaterial3D
	_material = ShaderMaterial.new()
	_material.shader = preload("res://game/enemies/water_body.gdshader")
	_material.set_shader_parameter("albedo_tex", _with_mipmaps(original.albedo_texture))
	_material.set_shader_parameter("water_map", _with_mipmaps(original.emission_texture))
	_material.set_shader_parameter("to_sun", Basis.from_euler(Vector3(-50.0, -35.0, 0.0) * PI / 180.0).z)
	var sun := get_parent().get_node_or_null("Sunlight") as Node3D
	if sun != null:
		_material.set_shader_parameter("to_sun", sun.global_basis.z)
	_body.set_surface_override_material(0, _material)

func _with_mipmaps(texture: Texture2D) -> Texture2D:
	var image := texture.get_image()
	if image.has_mipmaps():
		return texture
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _play(next: String, _blend := 0.18, _speed_scale := 1.0) -> void:
	clip = next

func _enter(next: String) -> void:
	var was := state
	super(next)
	if next != "attack":
		_stop_attack()
	if next == "chase" and was in ["idle", "return"] and sounds != null:
		sounds.call("say", APPEAR, 1, 1.0)

# Whatever was cut short leaves nothing behind; what already flies keeps flying.
func _stop_attack() -> void:
	if raging:
		raging = false
		fury = 0.0
		_armour = 0.0
		shot_cooldown = maxf(shot_cooldown, 1.6)
	if vfx == null or vfx.balls.is_empty():
		return
	if vfx._jet.visible:
		vfx.call("jet_off")
		sounds.call("hush", STREAM[0])
	if _big.age < 0.0:
		vfx.call("ball_off", 3)

# ------------------------------------------------------------------ deciding ----
func _chase(offset: Vector3, distance: float, delta: float) -> void:
	if not _player_alive() or distance > lose_sight or global_position.distance_to(home) > leash:
		_enter("return")
		return
	fury += delta / 34.0 # Also when nobody hits it, now and then.
	var facing := global_basis.z.dot(offset.normalized())
	if cooldown <= 0.0 and facing > 0.9:
		if fury >= 1.0 and distance < STREAM_RANGE - 1.0:
			_rage()
			return
		if distance < WAVE_NEAR and wave_cooldown <= 0.0:
			_start("Wave")
			return
		if distance < SHOT_RANGE and shot_cooldown <= 0.0:
			_start("Shot")
			return
	_face(offset, delta * 5.0)
	var ahead := offset.normalized()
	var wish := Vector3.ZERO
	if distance > HOLD:
		wish = ahead * lerpf(DRIFT_SPEED, walk_speed, clampf((distance - HOLD) / 1.5, 0.0, 1.0))
	else: # Circles her slowly, now to one side, now to the other.
		wish = ahead.cross(Vector3.UP) * DRIFT_SPEED * signf(sin(_beat * 0.45))
	_play("Walk" if distance > HOLD else "Idle")
	velocity = velocity.move_toward(wish, delta * 6.0)
	move_and_slide()
	_keep_on_ground()

func _start(attack: String) -> void:
	_enter("attack")
	_play(attack)
	_fired = 0
	_struck = false
	if attack == "Stream":
		_aim = (_player_flat() - _flat(_muzzle())).normalized()

func _rage() -> void:
	raging = true
	_armour = 30.0 # Only a parry ends it early.
	_start("Rage")

func _attack(offset: Vector3, distance: float, delta: float) -> void:
	match clip:
		"Shot":
			_face(offset, delta * 5.0)
			var at := SHOT_AT + _fired * SHOT_GAP
			if _fired < _volley and clock >= at:
				_shoot()
			if _fired >= _volley and clock >= at - SHOT_GAP + 0.55:
				_volley = _volley % 3 + 1
				shot_cooldown = 1.5
				cooldown = 0.5
				_enter("chase")
		"Wave":
			_face(offset, delta * 3.0)
			if not _struck and clock >= WAVE_AT:
				_struck = true
				_strike_wave(offset, distance)
			if state == "attack" and clock >= WAVE_AT + 0.75:
				wave_cooldown = 4.0
				cooldown = 0.7
				_enter("chase")
		"Rage":
			_face(offset, delta * 5.0)
			if clock >= RAGE_TIME:
				_start("Stream")
		"Stream":
			_stream(delta)
		"Big":
			_face(offset, delta * 4.0)
			if not _struck:
				var full := smoothstep(0.1, BIG_AT, clock)
				vfx.call("ball", 3, _big_hold(), BIG_SIZE * full)
				if clock >= BIG_AT:
					_struck = true
					_throw_big()
			if clock >= BIG_AT + 0.7:
				cooldown = 1.6 # Spent for a while.
				_enter("chase")

func _flat(at: Vector3) -> Vector3:
	return Vector3(at.x, 0.0, at.z)

func _player_flat() -> Vector3:
	return _flat(player.global_position)

func _muzzle() -> Vector3:
	return _bone_point("Gun", MUZZLE)

func _big_hold() -> Vector3:
	return _bone_point("Head", Vector3(0.0, 0.80, 0.25))

# ------------------------------------------------------------------ bubbles ----
func _shoot() -> void:
	var shot := _bubbles[_fired]
	_fired += 1
	_kick = 1.0
	shot.from = _muzzle()
	var distance := _to_player().length()
	shot.time = clampf(distance / BUBBLE_SPEED, 0.56, 0.95)
	# Where she is heading: walking straight is not enough, a dash is.
	shot.to = player.global_position + _flat(player.velocity) * shot.time * 0.6 + Vector3.UP * 0.75
	shot.age = 0.0
	sounds.call("play", SHOOT, -1.0)
	vfx.call("splash", shot.from, 0.45, shot.from.y, 0.0, shot.to - shot.from)

func _fly_bubbles(delta: float) -> void:
	for i in _bubbles.size():
		var shot := _bubbles[i]
		if shot.age < 0.0:
			continue
		shot.age += delta
		var t := minf(shot.age / shot.time, 1.0)
		var at := shot.from.lerp(shot.to, t) + Vector3.UP * sin(t * PI) * 0.22
		vfx.call("ball", i, at, 0.20 * smoothstep(0.0, 0.15, t) + 0.03, shot.to - shot.from)
		if t < 1.0:
			continue
		shot.age = -1.0
		vfx.call("ball_off", i)
		var hit: bool = _flat(shot.to).distance_to(_player_flat()) < BUBBLE_RADIUS or player.call("is_bracing", self)
		vfx.call("splash", shot.to, 1.05, player.global_position.y, 1.0)
		sounds.call("play", POP, -2.0)
		if hit:
			player.call("receive_enemy_damage", BUBBLE_DAMAGE, self)

# --------------------------------------------------------------------- wave ----
func _strike_wave(offset: Vector3, distance: float) -> void:
	vfx.call("wave", global_position, WAVE_REACH)
	var braced: bool = player.call("is_bracing", self)
	if not braced and distance > WAVE_REACH:
		return
	var before := float(player.get("health"))
	player.call("receive_enemy_damage", WAVE_DAMAGE, self)
	if float(player.get("health")) < before:
		player.call("push_away", offset.normalized() * WAVE_PUSH)

# ------------------------------------------------------------------- stream ----
func _stream(delta: float) -> void:
	var want := (_player_flat() - _flat(_muzzle())).normalized()
	var turn := _aim.signed_angle_to(want, Vector3.UP)
	# Winding up it follows her, then it only turns after her slowly.
	var rate := 4.0 if clock < STREAM_AT - 0.35 else STREAM_TURN
	_aim = _aim.rotated(Vector3.UP, clampf(turn, -rate * delta, rate * delta))
	_face(_aim, delta * 10.0)
	if clock < STREAM_AT:
		return
	if clock > STREAM_AT + STREAM_TIME + 0.25:
		vfx.call("jet_off")
		sounds.call("hush", STREAM[0])
		_start("Big")
		return
	_kick = 0.55 + 0.15 * sin(_beat * 40.0)
	var from := _muzzle()
	var reach := minf(STREAM_RANGE, (clock - STREAM_AT) * STREAM_FRONT)
	var power := 1.0 - smoothstep(STREAM_AT + STREAM_TIME - 0.1, STREAM_AT + STREAM_TIME + 0.2, clock)
	var to := from + _aim * reach
	to.y = lerpf(from.y, player.global_position.y + 0.25, reach / STREAM_RANGE)
	vfx.call("jet", from, to, 0.26, power)
	if power < 0.5:
		return
	var braced: bool = not _struck and player.call("is_bracing", self) and reach >= minf(_reach_to_her().x, STREAM_RANGE)
	var line := _reach_to_her()
	if braced or line.x > 0.0 and line.x < reach + 0.3 and line.y < STREAM_WIDTH:
		_struck = true
		player.call("receive_enemy_damage", STREAM_DAMAGE, self)

# How far along the stream she stands, and how far beside it.
func _reach_to_her() -> Vector2:
	var there := _player_flat() - _flat(_muzzle())
	var along := there.dot(_aim)
	return Vector2(along, (there - _aim * along).length())

# ----------------------------------------------------------------- big ball ----
func _throw_big() -> void:
	_big.from = _big_hold()
	_big.to = player.global_position + _flat(player.velocity) * 0.35
	_big.age = 0.0

func _fly_big(delta: float) -> void:
	if _big.age < 0.0:
		return
	_big.age += delta
	var t := minf(_big.age / BIG_TIME, 1.0)
	var at := _big.from.lerp(_big.to + Vector3.UP * 0.3, t) + Vector3.UP * sin(t * PI) * 1.7
	vfx.call("ball", 3, at, BIG_SIZE * (1.0 + 0.15 * t))
	vfx.call("circle", _big.to, BIG_RADIUS, t)
	if t < 1.0:
		return
	_big.age = -1.0
	vfx.call("ball_off", 3)
	vfx.call("circle_off")
	vfx.call("splash", _big.to + Vector3.UP * 0.7, 2.7, _big.to.y, BIG_RADIUS)
	vfx.call("splash", _big.to + Vector3.UP * 0.3, 1.5, _big.to.y)
	vfx.call("bubbles", _big.to + Vector3.UP * 0.5, 16)
	sounds.call("play", BLAST, 3.0)
	if player.call("is_bracing", self) or _flat(_big.to).distance_to(_player_flat()) < BIG_RADIUS:
		player.call("receive_enemy_damage", BIG_DAMAGE, self)

func _update_extras(delta: float) -> void:
	shot_cooldown = maxf(0.0, shot_cooldown - delta)
	wave_cooldown = maxf(0.0, wave_cooldown - delta)
	_fly_bubbles(delta)
	_fly_big(delta)
	if state == "dead" and not _burst_done and clock >= BURST_AT:
		_burst_done = true
		_body.visible = false
		vfx.call("burst", global_position + Vector3.UP * 1.2, global_position.y)
	elif state == "born" and not _struck and clock >= RISE_AT - 0.1:
		_struck = true
		vfx.call("splash", global_position + Vector3.UP * 0.7, 1.5, global_position.y, 1.5)
	var moved := global_position - _last
	_last = global_position
	if moved.length() < 1.0:
		_speed = _speed.lerp(global_basis.inverse() * moved / maxf(delta, 0.001), 1.0 - exp(-delta * 10.0))

# ------------------------------------------------------------------ threats ----
func blow_in() -> float:
	var left := INF
	for shot in _bubbles:
		if shot.age >= 0.0 and _lands_on_her(shot.to, shot.time - shot.age, BUBBLE_RADIUS):
			left = minf(left, shot.time - shot.age)
	if _big.age >= 0.0 and _lands_on_her(_big.to, BIG_TIME - _big.age, BIG_RADIUS):
		left = minf(left, BIG_TIME - _big.age)
	if state != "attack" or _struck:
		return left
	if clip == "Wave" and _to_player().length() < WAVE_REACH:
		left = minf(left, maxf(0.0, WAVE_AT - clock))
	elif clip == "Stream":
		var line := _reach_to_her()
		var arrives := STREAM_AT + line.x / STREAM_FRONT - clock
		if arrives > 0.0 and line.x > 0.0 and line.x < STREAM_RANGE and line.y < STREAM_WIDTH:
			left = minf(left, arrives)
	return left

# Where she is, and where she is heading.
func _lands_on_her(at: Vector3, left: float, radius: float) -> bool:
	for ahead: float in [0.0, left]:
		if _flat(player.global_position + player.velocity * ahead).distance_to(_flat(at)) < radius:
			return true
	return false

func blow_flies() -> bool:
	return _big.age >= 0.0 or clip == "Stream" and state == "attack" or _bubbles.any(func(shot: Bubble) -> bool: return shot.age >= 0.0)

func glint_at() -> Vector3:
	return _bone_point("Head") + _to_player().normalized() * 0.45

## Her blade stopped the water: the rest of the volley falls apart as well.
func parried(push: Vector3) -> void:
	for i in _bubbles.size():
		if _bubbles[i].age >= 0.0:
			_bubbles[i].age = -1.0
			vfx.call("splash", vfx.balls[i].global_position, 0.6, global_position.y)
			vfx.call("ball_off", i)
	super(push)
	_shake = 1.0

# ------------------------------------------------------------ hit and death ----
func receive_fireball_hit(amount: float, source: Object, point: Vector3, direction: Vector3) -> void:
	if dead:
		return
	super(amount, source, point, direction)
	fury += amount / (max_hp * 0.55) if not raging else 0.0
	_shake = 1.0
	sounds.call("play", HURT, -2.0)
	if state == "hit":
		_recoil = _flat(direction).normalized() * 2.4

func _fall(_from_front: bool) -> void:
	_play("Death")
	_burst_done = false
	for i in _bubbles.size():
		_bubbles[i].age = -1.0
		vfx.call("ball_off", i)
	_big.age = -1.0
	vfx.call("ball_off", 3)
	vfx.call("circle_off")
	if not resident:
		get_tree().create_timer(2.0).timeout.connect(queue_free)

func _rise() -> void:
	_body.visible = true
	_struck = false
	fury = 0.0
	shot_cooldown = 1.0
	wave_cooldown = 0.0
	_last = global_position

# --------------------------------------------------------------------- pose ----
func _process(delta: float) -> void:
	if skeleton == null or not is_instance_valid(player) or not _body.visible or _to_player().length() > 45.0:
		return
	_pose(delta)

func _pose(delta: float) -> void:
	_glow = move_toward(_glow, 1.0 if raging else 0.0, delta * (1.6 if raging else 0.8))
	_beat += delta * (1.0 + _glow * 0.9)
	_spin += delta * (1.6 + 13.0 * _glow)
	_shake *= exp(-delta * 4.0)
	_kick *= exp(-delta * 7.0)
	_lean = _lean.lerp(Vector2(clampf(_speed.z * 0.13, -0.4, 0.4), clampf(-_speed.x * 0.16, -0.4, 0.4)), 1.0 - exp(-delta * 5.0))
	var hover := 0.17 + 0.075 * sin(_beat * 1.9)
	# How tall it is, how far its arms are raised, thrown forward, and leaned back.
	var tall := 1.0 + 0.035 * sin(_beat * 1.9 + 0.9) + _shake * 0.15 * sin(_beat * 27.0)
	var lift := 0.10 * sin(_beat * 1.9 - 0.8)
	var reach := 0.0
	var back := 0.0
	var size := 1.0
	var ripple := _shake
	if state == "attack":
		match clip:
			"Shot":
				tall -= 0.07 * smoothstep(0.0, SHOT_AT, clock) * (1.0 - smoothstep(SHOT_AT, SHOT_AT + 0.1, clock))
				lift += 0.35 * smoothstep(0.0, 0.4, clock)
				back = 0.10 * _kick
			"Wave":
				var gather := smoothstep(0.0, WAVE_AT - 0.12, clock)
				var throw := smoothstep(WAVE_AT - 0.10, WAVE_AT + 0.04, clock)
				var ease := 1.0 - smoothstep(WAVE_AT + 0.2, WAVE_AT + 0.7, clock)
				tall += (-0.20 * gather * (1.0 - throw) + 0.20 * throw) * ease
				lift += (1.35 * gather * (1.0 - throw) - 0.25 * throw) * ease
				reach = 0.9 * throw * ease
				back = (0.22 * gather * (1.0 - throw) - 0.20 * throw) * ease
				ripple = maxf(ripple, gather * (1.0 - throw) * 0.5)
			"Rage":
				var up := smoothstep(0.0, 0.7, clock)
				lift += 1.1 * up
				size = 1.0 + 0.10 * up
				tall += 0.03 * sin(_beat * 30.0) * up
				ripple = maxf(ripple, 0.6 * up)
			"Stream":
				var hold := smoothstep(0.0, 0.4, clock)
				size = 1.10
				tall -= 0.10 * hold * (1.0 - smoothstep(STREAM_AT, STREAM_AT + 0.12, clock))
				lift += 0.45 * hold
				reach = -0.5 * hold
				back = 0.12 * _kick
				ripple = maxf(ripple, 0.30)
			"Big":
				var held := 1.0 - smoothstep(BIG_AT - 0.05, BIG_AT + 0.12, clock)
				var up := smoothstep(0.0, 0.5, clock)
				size = 1.10 - 0.10 * smoothstep(BIG_AT, BIG_AT + 0.6, clock)
				lift += 1.45 * up * held
				reach = 1.0 * (1.0 - held) * (1.0 - smoothstep(BIG_AT + 0.2, BIG_AT + 0.6, clock))
				back = 0.14 * up * held - 0.22 * reach
	elif state == "hit":
		var reel := (1.0 - smoothstep(0.0, _daze, clock)) * smoothstep(0.0, 0.06, clock)
		back = 0.30 * reel
		lift += 0.5 * reel
		if _daze > STAGGER_TIME: # Parried: sags, swaying, wide open.
			tall -= 0.13 * reel
			_lean.y += sin(clock * 7.0) * 0.03 * reel
	elif state == "dead":
		var swell := smoothstep(0.0, BURST_AT, clock)
		size = 1.0 + 0.30 * swell
		tall += 0.05 * sin(clock * 60.0) * swell
		ripple = 0.4 + 0.9 * swell
		lift += 0.6 * swell
	elif state == "born":
		var out := clampf((clock - 0.55) / (RISE_AT - 0.45), 0.0, 1.0)
		size = 0.02 + 0.98 * smoothstep(0.0, 0.8, out)
		tall += 0.45 * sin(out * PI) + 0.12 * sin(clock * 15.0) * (1.0 - smoothstep(RISE_AT, born_time, clock)) * float(clock > RISE_AT)
		hover -= 1.05 * (1.0 - smoothstep(0.0, 1.0, out))
		ripple = 1.0 - smoothstep(RISE_AT, born_time, clock)

	var wide := 1.0 / sqrt(maxf(tall, 0.3))
	_set_bone("Body", Vector3(0.0, hover, 0.0), Quaternion.from_euler(Vector3(_lean.x - back, 0.0, _lean.y)), Vector3(wide, tall, wide) * size)
	_turn("BodyTop", Vector3(_lean.x * 0.35 - back * 0.4, 0.05 * sin(_beat * 1.1), _lean.y * 0.3))
	# The lower end trails behind, like the end of a drop.
	_turn("BodyLow", Vector3(-_lean.x * 0.9 + back * 0.6 + 0.05 * sin(_beat * 1.9 - 1.0), 0.0, -_lean.y * 0.9 + 0.06 * sin(_beat * 1.3)))
	_turn("Head", Vector3(-_lean.x * 0.7 + back * 0.4, 0.10 * sin(_beat * 0.8), 0.06 * sin(_beat * 1.5) + _shake * 0.3 * sin(_beat * 23.0)))
	_turn("Halo", Vector3(0.05 * sin(_beat * 1.7), 0.0, 0.09 * sin(_beat * 1.2)))
	var swing := 0.16 * sin(_beat * 1.9) * (1.0 + minf(_speed.length(), 2.0))
	_turn("ArmL", Vector3(_speed.z * 0.14 - reach + swing, 0.0, lift))
	_turn("ArmR", Vector3(_speed.z * 0.14 - reach - swing, 0.0, -lift))
	for side: String in ["HandL", "HandR"]:
		var beat := _beat * 2.3 + (1.7 if side == "HandR" else 0.0)
		var puff := 1.0 + 0.05 * sin(beat) + 0.16 * _glow
		_set_bone(side, Vector3(0.0, 0.035 * sin(beat * 0.9), 0.02 * cos(beat)), Quaternion.IDENTITY, Vector3(puff, 2.0 - puff + 0.32 * _glow, puff))
	var gun := 1.0 + 0.10 * _glow
	_set_bone("Gun", Vector3(0.0, 0.02 * sin(_beat * 2.1), -0.16 * _kick), Quaternion.from_euler(Vector3(-_lean.x + back, 0.0, 0.0)), Vector3(gun + 0.22 * _kick, gun + 0.22 * _kick, gun - 0.14 * _kick))
	_set_bone("Shield", Vector3(0.0, 0.025 * sin(_beat * 1.7 + 1.0), 0.0), Quaternion.from_euler(Vector3(0.0, 0.25 * sin(_beat * 0.9), 0.0)), Vector3.ONE)
	_set_bone("Drop", Vector3(-_lean.y * 0.15, 0.05 * sin(_beat * 1.9 - 1.3), -_speed.z * 0.05), Quaternion.IDENTITY, Vector3.ONE * (1.0 + 0.08 * sin(_beat * 2.7)))
	for bead: String in ["BeadL", "BeadR"]:
		var rest: Vector3 = _rests[bead]
		var turned := rest.rotated(Vector3.UP, _beat * (0.7 + 1.4 * _glow)) + Vector3.UP * 0.05 * sin(_beat * 2.0 + rest.x * 9.0)
		_set_bone(bead, turned - rest, Quaternion.IDENTITY, Vector3.ONE)
	_material.set_shader_parameter("core_at", skeleton.get_bone_global_pose(_bones["Body"]) * Vector3(0.0, 0.05, 0.0))
	_material.set_shader_parameter("spin", _spin)
	_material.set_shader_parameter("beat", _beat)
	_material.set_shader_parameter("rage", _glow)
	_material.set_shader_parameter("ripple", ripple)

func _turn(bone: String, angles: Vector3) -> void:
	skeleton.set_bone_pose_rotation(_bones[bone], Quaternion.from_euler(angles))

func _set_bone(bone: String, shift: Vector3, turned: Quaternion, scaled: Vector3) -> void:
	var index: int = _bones[bone]
	skeleton.set_bone_pose_position(index, _rests[bone] + shift)
	skeleton.set_bone_pose_rotation(index, turned)
	skeleton.set_bone_pose_scale(index, scaled)
