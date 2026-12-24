extends "res://game/enemies/Monster.gd"
## Headless-knight guard of the arena: a runner with a blade in the right arm and
## a tall shield on the left. It opens with leaps and dashes from afar, strings
## cuts together up close, counters whoever hits its raised shield and takes one
## furious revenge at half HP. Model, clips and MOTION: tools/build_dullahan.py.
const STOP_AT := 2.3
const CONTACT := 1.6 # Never dashes closer than this.
const STRIKE_GAP := 2.1 # Where a dash wants to stand when it lands.
const RUN_FROM := 4.5
const RUN_SPEED := 4.4
const RUN_CLIP_SPEED := 6.6
const REST := 1.0
const REST_ANGRY := 0.45
const DAMAGE := {"sword": 140.0, "shield": 150.0, "slam": 180.0}
const REACH := {"sword": 3.3, "shield": 2.9, "slam": 3.4}
const TIP := Vector3(1.48, -0.09, 0.0) # On Weapon_03, the blade.

## Clip -> second it hands over, and its blows: [second, kind].
const BLOWS := {
	"Attack_01_01": [0.95, [[0.67, "sword"]]],
	"Attack_01_02": [0.90, [[0.27, "sword"]]],
	"Attack_01_03": [2.45, [[0.50, "sword"], [0.97, "slam"]]],
	"Attack_02": [3.10, [[1.07, "shield"], [1.30, "sword"], [1.60, "slam"]]],
	"Attack_03": [2.45, [[1.45, "slam"]]],
	"Attack_04_01": [1.27, [[0.67, "sword"], [1.03, "sword"]]],
	"Attack_04_02": [1.27, [[0.40, "sword"], [0.90, "sword"]]],
	"Attack_04_03": [2.20, [[0.90, "slam"]]],
	"Attack_05": [2.80, [[0.97, "sword"], [1.23, "sword"], [1.80, "slam"]]],
	"Attack_06_01": [1.22, [[0.83, "sword"]]],
	"Attack_06_02": [2.05, [[0.47, "sword"], [1.27, "shield"]]],
	"Skill_Charge": [1.65, []],
	"Skill_Attack": [2.30, [[0.36, "slam"]]],
	"Skill_Counter": [1.90, [[0.45, "slam"]]],
	"Skill_Revenge": [2.30, [[0.53, "shield"], [0.93, "slam"]]],
}
## Its attacks: from which to which distance, and the clips they string together.
const MOVES := [
	[0.0, 4.4, ["Attack_01_01", "Attack_01_02", "Attack_01_03"]],
	[0.0, 5.0, ["Attack_02"]],
	[0.0, 4.6, ["Attack_04_01", "Attack_04_02", "Attack_04_03"]],
	[2.8, 6.0, ["Skill_Charge", "Skill_Attack"]],
	[4.2, 8.6, ["Attack_03"]],
	[4.0, 8.8, ["Attack_05"]],
	[5.0, 9.6, ["Attack_06_01", "Attack_06_02"]],
]

const HURT := ["sfx_Hurt_L_v1", "sfx_Hurt_L_v2", "sfx_Hurt_L_v3", "sfx_Hurt_L_v4"]
const HURT_SHORT := ["sfx_Hurt_L_End_v1", "sfx_Hurt_L_End_v2", "sfx_Hurt_L_End_v3", "sfx_Hurt_L_End_v4"]
const DIE := ["suara_Die_v1", "suara_Die_v2"]
const GROWL := ["suara_Attack_01_03_Explode_Start_v1", "suara_Attack_01_03_Explode_Start_v2"]
const FALLING := [[1.45, ["sfx_Death_Back_B"], 0.0]]
const CUES := {
	"Attack_01_01": [[0.67, ["sfx_Attack_01_01"], 0.0]],
	"Attack_01_02": [[0.27, ["sfx_Attack_01_02"], 0.0]],
	"Attack_01_03": [[0.50, ["sfx_Attack_01_03"], 0.0], [0.97, GROWL, 0.0]],
	"Attack_02": [[1.07, ["sfx_Attack_02_1"], 0.0], [1.60, ["sfx_Attack_02_2"], 0.0]],
	"Attack_03": [[1.45, ["sfx_Attack_03"], 1.0]],
	"Attack_04_01": [[0.67, ["sfx_Attack_04_01_1"], 0.0], [1.03, ["sfx_Attack_04_01_2"], 0.0]],
	"Attack_04_02": [[0.40, ["sfx_Attack_04_02_1"], 0.0], [0.65, ["sfx_Attack_04_02_2"], -2.0], [0.90, ["sfx_Attack_04_02_3"], 0.0]],
	"Attack_04_03": [[0.90, ["sfx_Attack_04_03"], 1.0]],
	"Attack_05": [[0.97, ["sfx_Attack_05_1"], 0.0], [1.23, ["sfx_Attack_05_2"], 0.0], [1.80, ["sfx_Attack_05_3"], 1.0]],
	"Attack_06_01": [[0.83, ["sfx_Attack_06_01"], 0.0]],
	"Attack_06_02": [[0.47, ["sfx_Attack_06_02_1"], 0.0], [1.27, ["sfx_Attack_06_02_2"], 0.0]],
	"Skill_Attack": [[0.36, ["sfx_Skill_01"], 1.0]],
	"Skill_Counter": [[0.15, ["sfx_Skill_01_Counter_1"], 0.0], [0.45, ["sfx_Skill_01_Counter_2"], 1.0]],
	"Skill_Revenge": [[0.53, ["sfx_Skill_01_Revenge_1"], 0.0], [0.93, ["sfx_Skill_01_Revenge_2"], 1.0]],
	"Death_Front": FALLING,
	"Death_Back": FALLING,
	"Born": [[0.9, ["sfx_Skill_01_Revenge_2"], -5.0]],
}

## Metres the body travels in each clip, 15 values a second.
const MOTION := {
	"Attack_01_01": [0.00, -0.13, -0.41, -0.61, -0.63, -0.59, -0.51, -0.21, 0.31, 0.87, 1.30, 1.46, 1.43, 1.41, 1.40, 1.38],
	"Attack_01_02": [0.00, 0.01, 0.09, 0.30, 0.66, 1.23, 1.69, 2.02, 2.21, 2.28, 2.29, 2.24, 2.21, 2.21, 2.21],
	"Attack_01_03": [0.00, 0.03, 0.15, 0.33, 0.52, 0.73, 1.01, 1.36, 1.91, 2.53, 2.80, 3.00, 3.17, 3.38, 3.74, 4.12, 4.12, 4.11, 4.10, 4.09, 4.09, 4.09, 4.09, 4.10, 4.11, 4.12, 4.13, 4.14, 4.13, 4.11, 4.08, 4.01, 3.89, 3.79, 3.69, 3.61, 3.58, 3.59, 3.62, 3.63, 3.64, 3.64, 3.64],
	"Attack_02": [0.00, -0.01, -0.02, -0.00, 0.03, 0.11, 0.23, 0.36, 0.47, 0.52, 0.57, 0.61, 0.66, 0.70, 0.75, 0.81, 0.97, 1.42, 2.04, 2.23, 2.47, 2.97, 3.45, 3.67, 3.94, 4.53, 4.58, 4.59, 4.61, 4.61, 4.61, 4.59, 4.57, 4.56, 4.54, 4.53, 4.52, 4.53, 4.58, 4.58, 4.49, 4.39, 4.39, 4.43, 4.44, 4.42, 4.47, 4.55, 4.64, 4.70, 4.73, 4.74, 4.75],
	"Attack_03": [0.00, 0.03, 0.03, 0.03, 0.02, -0.00, -0.08, -0.23, -0.45, -0.50, -0.52, -0.52, -0.53, -0.54, -0.54, -0.55, -0.57, -0.57, -0.56, 0.39, 2.73, 5.04, 6.27, 6.47, 6.34, 6.33, 6.36, 6.39, 6.44, 6.48, 6.44, 6.32, 6.22, 6.25, 6.37, 6.44, 6.50, 6.55, 6.57, 6.57, 6.54],
	"Attack_04_01": [0.00, -0.04, 0.07, 0.24, 0.38, 0.53, 0.71, 0.91, 1.11, 1.33, 1.59, 1.62, 1.56, 1.64, 1.77, 1.68, 1.64, 1.64, 1.66, 1.68],
	"Attack_04_02": [0.00, 0.06, 0.11, 0.19, 0.31, 0.50, 0.80, 1.19, 1.20, 1.41, 1.82, 2.36, 2.89, 3.35, 3.27, 3.22, 3.26, 3.30, 3.34, 3.36],
	"Attack_04_03": [0.00, -0.02, -0.03, 0.01, 0.10, 0.18, 0.24, 0.31, 0.38, 0.47, 0.59, 0.78, 1.19, 1.69, 2.60, 2.93, 3.01, 3.02, 3.00, 2.98, 2.97, 2.96, 2.94, 2.87, 2.45, 1.97, 1.63, 1.34, 1.10, 0.98, 1.06, 1.09, 1.12, 1.15, 1.17, 1.19, 1.20],
	"Attack_05": [0.00, -0.56, -0.95, -1.11, -1.17, -1.20, -1.22, -1.23, -1.24, -1.22, -1.20, -1.13, -1.03, -0.91, -0.51, 0.11, 0.47, 1.04, 2.05, 2.68, 3.01, 3.30, 3.45, 3.54, 3.65, 3.85, 4.26, 5.58, 8.21, 7.99, 7.95, 7.96, 7.98, 8.00, 7.98, 7.93, 7.95, 8.15, 8.40, 8.50, 8.51, 8.47, 8.45, 8.48, 8.55, 8.58, 8.55],
	"Attack_06_01": [0.00, -0.13, -0.32, -0.52, -0.66, -0.71, -0.72, -0.66, -0.21, 0.80, 2.56, 3.97, 5.05, 5.31, 5.72, 5.84, 5.89, 5.92, 5.94, 5.91],
	"Attack_06_02": [0.00, -0.05, 1.28, 3.00, 4.41, 5.56, 6.61, 7.22, 7.59, 7.67, 7.67, 7.65, 7.63, 7.61, 7.61, 7.61, 7.64, 7.74, 8.07, 8.69, 9.13, 9.18, 9.19, 9.21, 9.19, 9.05, 8.90, 8.85, 8.81, 8.78, 8.77, 8.76, 8.78, 8.80],
	"Skill_Charge": [0.00, -0.02, -0.03, -0.06, -0.11, -0.19, -0.27, -0.34, -0.37, -0.40, -0.41, -0.42, -0.43, -0.44, -0.44, -0.44, -0.45, -0.45, -0.46, -0.46, -0.47, -0.47, -0.48, -0.48, -0.48, -0.49],
	"Skill_Attack": [0.00, 0.10, 0.21, 0.30, 0.57, 2.16, 3.71, 4.10, 4.22, 4.27, 4.30, 4.31, 4.30, 4.29, 4.27, 4.25, 4.24, 4.23, 4.19, 4.13, 4.05, 3.87, 3.60, 3.31, 3.09, 2.89, 2.72, 2.58, 2.47, 2.38, 2.32, 2.28, 2.22, 2.19, 2.18, 2.18, 2.18, 2.18],
	"Skill_Counter": [0.00, 0.10, 0.21, 0.33, 0.57, 1.49, 3.10, 3.74, 4.16, 4.24, 4.24, 4.23, 4.22, 4.21, 4.18, 4.15, 4.16, 4.27, 4.42, 4.55, 4.67, 4.78, 4.88, 4.97, 5.04, 5.10, 5.16, 5.22, 5.27, 5.33, 5.37],
	"Skill_Revenge": [0.00, 0.06, 0.15, 0.34, 0.65, 1.10, 1.82, 2.38, 2.61, 2.78, 2.90, 3.06, 3.31, 3.70, 3.91, 3.63, 3.73, 3.77, 3.78, 3.76, 3.75, 3.74, 3.72, 3.71, 3.69, 3.71, 3.79, 3.89, 3.99, 4.09, 4.19, 4.29, 4.39, 4.49, 4.59, 4.66, 4.67, 4.65],
}

var angry := false
var _queue: Array = [] # Clips still to come of this move.
var _blow := 0
var _walked := 0.0
var _stretch := 1.0
var _last_move := -1

func _init() -> void:
	model = "res://game/enemies/Dullahan.glb"
	max_hp = 200.0
	hp = max_hp
	bar_height = 2.95
	hit_radius = 0.7
	body_radius = 0.7
	body_height = 2.4
	sight = 9.5
	lose_sight = 18.0
	leash = 14.0
	walk_speed = 1.05
	down_time = 3.4
	sink_depth = 1.4
	born_time = 2.4
	born_speed = 1.0
	gate_size = 1.7
	growl_gap = 11.0

func _equip() -> void:
	# From the house, on the other side of the island, it is only a few pixels.
	for part: GeometryInstance3D in find_children("*", "MeshInstance3D", true, false):
		part.visibility_range_end = 90.0
	vfx.call("setup", 1)
	sounds.call("setup", "dullahan", CUES, [HURT, HURT_SHORT, DIE])

func _swing(delta: float) -> void:
	vfx.call("swing", 0, _bone_point("Weapon_03", TIP), _bone_point("Weapon_03"), global_position, state == "attack" and clip != "Skill_Charge", delta)

func _chase(offset: Vector3, distance: float, delta: float) -> void:
	if not _player_alive() or distance > lose_sight or global_position.distance_to(home) > leash:
		_enter("return")
		return
	if cooldown <= 0.0 and global_basis.z.dot(offset.normalized()) > 0.85:
		var move := _choose(distance)
		if move >= 0:
			_last_move = move
			_queue = (MOVES[move][2] as Array).duplicate()
			_strike_next(distance, 0.12)
			return
	if distance > RUN_FROM:
		_walk(offset.normalized(), RUN_SPEED, delta, "Run", RUN_CLIP_SPEED)
	elif distance > STOP_AT:
		_walk(offset.normalized(), walk_speed * 1.35, delta)
	else:
		velocity = Vector3.ZERO
		_face_player(delta * 5.0)
		_play("Idle", 0.25)

func _go_home(back: Vector3, delta: float) -> void:
	if back.length() > 1.5:
		_walk(back.normalized(), RUN_SPEED * 0.8, delta, "Run", RUN_CLIP_SPEED)
	else:
		super(back, delta)

# One of the attacks made for this distance, not the same twice in a row.
func _choose(distance: float) -> int:
	var fitting: Array[int] = []
	for i in MOVES.size():
		if distance >= MOVES[i][0] and distance <= MOVES[i][1] and i != _last_move:
			fitting.append(i)
	return -1 if fitting.is_empty() else fitting[randi() % fitting.size()]

func _strike_next(distance: float, blend: float) -> void:
	_strike_with(_queue.pop_front(), distance, blend)

func _strike_with(next: String, distance: float, blend: float) -> void:
	_enter("attack")
	_play(next, blend)
	_blow = 0
	_walked = 0.0
	# The authored dash, longer or shorter, so that its last blow lands on her.
	var blows: Array = BLOWS[next][1]
	var travel := 0.0 if blows.is_empty() else _travelled(next, blows[-1][0])
	_stretch = clampf((distance - STRIKE_GAP) / travel, 0.25, 1.15) if travel > 0.5 else 1.0

func _travelled(which: String, at: float) -> float:
	var path: Array = MOTION[which]
	var place := at * 15.0
	var i := mini(int(place), path.size() - 1)
	return lerpf(path[i], path[mini(i + 1, path.size() - 1)], place - floorf(place))

func _attack(offset: Vector3, distance: float, delta: float) -> void:
	var plan: Array = BLOWS[clip]
	var blows: Array = plan[1]
	# Aims again before every blow and locks a moment before it lands.
	if clip == "Skill_Charge" or _blow < blows.size() and clock < float(blows[_blow][0]) - 0.18:
		_face(offset, delta * 5.0)
	var walked := _travelled(clip, clock)
	var step := (walked - _walked) * _stretch
	_walked = walked
	var ahead := offset.dot(global_basis.z)
	if step > 0.0 and ahead > 0.0 and distance < ahead * 1.3:
		step = minf(step, maxf(0.0, ahead - CONTACT))
	if absf(step) > 0.0005:
		_move(global_basis.z * step, delta)
	while _blow < blows.size() and clock >= float(blows[_blow][0]):
		_land(blows[_blow][1])
		_blow += 1
	if clock < float(plan[0]):
		return
	if _queue.is_empty() or not _player_alive():
		cooldown = REST_ANGRY if angry else REST
		_enter("chase")
	else:
		_strike_next(distance, 0.08)

func _reaches(kind: String, offset: Vector3) -> bool:
	return offset.length() < float(REACH[kind]) and (kind == "slam" and offset.length() < 1.8 or global_basis.z.dot(offset.normalized()) > 0.25)

# Counts the dash it still makes before the blow falls.
func glint_at() -> Vector3: # On its blade.
	return _bone_point("Weapon_03", TIP * 0.8)

func blow_in() -> float:
	if state != "attack":
		return INF
	var blows: Array = BLOWS[clip][1]
	if _blow >= blows.size():
		return INF
	var offset := _to_player()
	var step := (_travelled(clip, blows[_blow][0]) - _walked) * _stretch
	var ahead := offset.dot(global_basis.z)
	if step > 0.0 and ahead > 0.0 and offset.length() < ahead * 1.3:
		step = minf(step, maxf(0.0, ahead - CONTACT))
	return maxf(0.0, float(blows[_blow][0]) - clock) if _reaches(blows[_blow][1], offset - global_basis.z * step) else INF

func _land(kind: String) -> void:
	var offset := _to_player()
	if player.call("is_bracing", self): # A parried blow shows her ice instead.
		player.call("receive_enemy_damage", DAMAGE[kind], self)
		return
	var hits := _reaches(kind, offset)
	var ground := global_position.y
	match kind:
		"sword":
			var tip := _bone_point("Weapon_03", TIP)
			var at := player.global_position - offset.normalized() * 0.3 + Vector3.UP * 0.9 if hits else tip
			vfx.call("blow", at, vfx.trails[0].swing_velocity, 0.35 if hits else 0.1, ground, tip.y - ground < 0.9)
		"shield":
			vfx.call("blow", global_position + global_basis.z * 1.3 + Vector3.UP * 0.8, global_basis.x, 0.6, ground, true)
		_:
			vfx.call("blow", global_position + global_basis.z * 1.5 + Vector3.UP * 0.3, global_basis.z, 1.0, ground, true)
	if hits:
		player.call("receive_enemy_damage", DAMAGE[kind], self)

func receive_fireball_hit(amount: float, source: Object, point: Vector3, direction: Vector3) -> void:
	if dead:
		return
	var guarding := state == "attack" and clip == "Skill_Charge"
	var turning := not angry and hp - amount <= max_hp * 0.5
	if guarding or turning or clip in ["Skill_Counter", "Skill_Revenge"] and state == "attack":
		_armour = maxf(_armour, 0.1) # No stagger: its answer is on the way.
	super(amount, source, point, direction)
	if dead:
		return
	sounds.call("play", HURT if state == "hit" else HURT_SHORT, -3.0)
	if turning:
		angry = true
		_armour = 3.0
		_queue.clear()
		_face_player(1.0)
		_strike_with("Skill_Revenge", _to_player().length(), 0.1)
		vfx.call("gate", global_position, 1.3, true)
		sounds.call("say", GROWL, 2, 2.0, 0.85)
	elif guarding:
		_queue.clear()
		_face_player(1.0)
		_strike_with("Skill_Counter", _to_player().length(), 0.06)

func _reel(from_front: bool) -> void:
	_queue.clear()
	_play(["Hit_Front", "Hit_Left", "Hit_Right"][randi() % 3] if from_front else "Hit_Back", 0.06)

func _fall(from_front: bool) -> void:
	_queue.clear()
	_play("Death_Front" if from_front else "Death_Back", 0.1)
	sounds.call("say", DIE, 3, 2.0)

func _rise() -> void:
	angry = false
	sounds.call("say", GROWL, 2, 0.0, 0.85)

func _say_growl() -> void:
	sounds.call("say", GROWL, 0, -5.0, 0.8)
