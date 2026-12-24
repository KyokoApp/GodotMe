extends "res://game/enemies/Monster.gd"
## Six-legged machine that guards one spot of the enemy area: it slams with its
## arms up close and lashes a bolt with its tail when she backs off. Model built
## by tools/build_complex_corrupted.py.
const STOP_AT := 1.75
const RUN_SPEED := 2.3
const SLAM_TIME := 0.80
const SLAM_REACH := 2.7
const LASH_TIME := 1.70
const LASH_RANGE := 9.0
const LASH_COOLDOWN := 6.0
const BOLT_TIME := 0.55
const BOLT_RADIUS := 1.1
const DAMAGE := 150.0

const GROWLS := ["suara_Common_v1", "suara_Common_v2", "suara_Common_v3", "suara_Common_v4", "suara_Common_v5"]
const LEFT := ["sfx_Attack_05_L_v1", "sfx_Attack_05_L_v2", "sfx_Attack_01_A_v1", "sfx_Attack_01_A_v2", "sfx_Attack_02_A_v1", "sfx_Attack_02_A_v2"]
const RIGHT := ["sfx_Attack_05_R_v1", "sfx_Attack_05_R_v2", "sfx_Attack_01_B_v1", "sfx_Attack_01_B_v2", "sfx_Attack_01_B_v3", "sfx_Attack_01_B_v4", "sfx_Attack_02_B_v1", "sfx_Attack_02_B_v2"]
const LASH := ["sfx_Attack_04_H_v1", "sfx_Attack_04_H_v2", "sfx_Attack_04_R_v1", "sfx_Attack_04_R_v2"]
const LAND := ["sfx_Attack_06_v1", "sfx_Attack_06_v2", "sfx_Attack_08_v1", "sfx_Attack_08_v2"]
const TURN := ["sfx_Attack_Turn_01_v1", "sfx_Attack_Turn_01_v2", "sfx_Attack_Turn_02_v1", "sfx_Attack_Turn_02_v2"]
const COLLAPSE := ["sfx_ChangePhase_L"]
const CUES := {
	"Attack_L": [[SLAM_TIME, LEFT, 0.0]],
	"Attack_R": [[SLAM_TIME, RIGHT, 0.0]],
	"Range_Attack": [[0.75, TURN, -4.0], [LASH_TIME, LASH, 0.0]],
	"Death": [[0.9, COLLAPSE, 0.0]],
	"Born": [[0.15, ["suara_Born_01_Weak"], 4.0], [0.5, ["sfx_ChangePhase"], 0.0], [1.6, ["sfx_ChangePhase_Attack"], -2.0]],
}
# Weapon of each attack: [bone and point of its tip, bone at the other end].
const WEAPONS := {
	"Attack_L": ["Ctr_L_Weapon_03", Vector3(0.46, 0.0, 0.0), "Skn_L_Arm_03_1"],
	"Attack_R": ["Ctr_R_Weapon_02", Vector3(1.24, 0.02, 0.13), "Skn_R_Arm_03_1"],
	"Range_Attack": ["Ctr_TailClaw_01", Vector3(0.1, 0.0, 0.0), "Skn_Tail_08"],
}

var lash_cooldown := 2.5
var _weapon: Array = WEAPONS["Attack_L"]
var _struck := false
var _next_left := true
var _bolt: MeshInstance3D
var _halo: Sprite3D
var _bolt_age := -1.0
var _bolt_from := Vector3.ZERO
var _bolt_to := Vector3.ZERO

func _init() -> void:
	model = "res://game/enemies/ComplexCorrupted.glb"

func _equip() -> void:
	vfx.call("setup", 1)
	sounds.call("setup", "complex-corrupted", CUES, [GROWLS, ["suara_ChangePhase"], LAND])
	_build_bolt()

func _swing(delta: float) -> void:
	_weapon = WEAPONS.get(clip, _weapon) # A blow cut short keeps its own ribbon.
	var active := state == "attack" and clock > (LASH_TIME - 0.5 if clip == "Range_Attack" else SLAM_TIME - 0.35)
	vfx.call("swing", 0, _bone_point(_weapon[0], _weapon[1]), _bone_point(_weapon[2]), global_position, active, delta)

func _reel(from_front: bool) -> void:
	super(from_front)
	sounds.call("say", GROWLS, 1)

func _fall(from_front: bool) -> void:
	super(from_front)
	sounds.call("say", GROWLS, 3, 2.0, 0.8)

func _rise() -> void:
	sounds.call("say", ["suara_ChangePhase"], 3)
	lash_cooldown = 2.5

func _say_growl() -> void:
	sounds.call("say", GROWLS, 0, -3.0)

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

func _chase(offset: Vector3, distance: float, delta: float) -> void:
	if not _player_alive() or distance > lose_sight or global_position.distance_to(home) > leash:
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
		_walk(offset.normalized(), lerpf(walk_speed, RUN_SPEED, clampf((distance - 2.5) / 3.0, 0.0, 1.0)), delta)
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
			vfx.call("blow", _bolt_from, _bolt_to - _bolt_from, 0.1, global_position.y, false)
			return
		var weapon: Array = WEAPONS[clip]
		var tip := _bone_point(weapon[0], weapon[1])
		var braced: bool = player.call("is_bracing", self)
		if not braced: # A parried blow shows her ice instead.
			vfx.call("blow", Vector3(tip.x, global_position.y + 0.25, tip.z), global_basis.z, 0.75, global_position.y, true)
		if braced or distance < SLAM_REACH and global_basis.z.dot(offset.normalized()) > 0.2:
			player.call("receive_enemy_damage", DAMAGE, self)
	if clock >= (3.1 if ranged else 2.1):
		cooldown = 0.9
		_enter("chase")

func blow_in() -> float:
	if _bolt_age >= 0.0 and _bolt_age < BOLT_TIME:
		var left := BOLT_TIME - _bolt_age
		for ahead: float in [0.0, left]: # Where she is, and where she is heading.
			var miss := player.global_position + player.velocity * ahead - _bolt_to
			miss.y = 0.0
			if miss.length() < BOLT_RADIUS:
				return left
	if state == "attack" and not _struck and clip != "Range_Attack":
		var offset := _to_player()
		if offset.length() < SLAM_REACH and global_basis.z.dot(offset.normalized()) > 0.2:
			return maxf(0.0, SLAM_TIME - clock)
	return INF

func blow_flies() -> bool:
	return _bolt_age >= 0.0 and _bolt_age < BOLT_TIME

func _launch_bolt() -> void:
	_bolt_from = _bone_point("Skn_Tail_12")
	# Where she is heading, so walking straight is not enough but a dash is.
	_bolt_to = player.global_position + Vector3(player.velocity.x, 0.0, player.velocity.z) * BOLT_TIME * 0.6 + Vector3.UP * 0.5
	_bolt_age = 0.0

func _update_extras(delta: float) -> void:
	lash_cooldown = maxf(0.0, lash_cooldown - delta)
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
		if player.call("is_bracing", self): # Broken on her blade.
			_bolt.visible = false
			_halo.visible = false
			_bolt_age = -1.0
			player.call("receive_enemy_damage", DAMAGE, self)
			return
		vfx.call("blow", _bolt_to - Vector3.UP * 0.3, _bolt_to - _bolt_from, 0.35, _bolt_to.y - 0.5, true)
		sounds.call("play", LAND, -3.0)
		if miss.length() < BOLT_RADIUS:
			player.call("receive_enemy_damage", DAMAGE, self)
	# A short soft green flash marks where it landed.
	var fade := (_bolt_age - BOLT_TIME) / 0.22
	_bolt.visible = false
	_halo.scale = Vector3.ONE * lerpf(1.2, 2.6, minf(fade, 1.0))
	_halo.modulate.a = clampf(1.0 - fade, 0.0, 1.0)
	if fade >= 1.0:
		_halo.visible = false
		_bolt_age = -1.0
