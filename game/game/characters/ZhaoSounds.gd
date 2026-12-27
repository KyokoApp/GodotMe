extends Node
## Zhao's combat voice and ice sounds. Swing sounds are cued from the position of
## the authored clip, so hit-stop, dash cancels and combo buffering stay in sync.
## One small pool of players is reused; every file is read once behind the
## opening curtain.

signal played(sound: String, clip: String, at: float)

const FOLDER := "res://game/audio/zhao/"
const SFX_PLAYERS := 10
const SFX_DB := -9.0
const VOICE_DB := -4.0
const LOADS_PER_FRAME := 3

## Loudness trim per file in dB: 0.28 RMS for effects, 0.20 for the voice.
const TRIM := {
	"AttackBranch_A_v1": 0.0,
	"AttackBranch_A_v2": -0.8,
	"AttackBranch_A_v3": -0.4,
	"AttackCharge_2_v1": -0.9,
	"AttackCharge_2_v2": -0.6,
	"AttackCharge_2_v3": 0.4,
	"AttackCharge_v1": 0.8,
	"AttackCharge_v2": -1.2,
	"AttackCharge_v3": 0.6,
	"AttackCounter_1_v3": -0.6,
	"AttackCounter_1_v4": 3.9,
	"AttackCounter_1_v6": 5.7,
	"AttackCounter_2_v1": -1.2,
	"AttackCounter_2_v2": -1.2,
	"AttackCounter_2_v3": -0.7,
	"AttackLight_A_v1": 0.6,
	"AttackLight_A_v2": 0.5,
	"AttackLight_A_v3": 1.3,
	"AttackLight_A_v4": 0.8,
	"AttackLight_B_v1": -0.3,
	"AttackLight_B_v2": -0.7,
	"AttackLight_B_v3": 1.1,
	"AttackLight_B_v4": -0.2,
	"AttackLight_C_v1": 2.0,
	"AttackLight_C_v2": -2.6,
	"AttackLight_C_v3": -0.1,
	"AttackLight_C_v4": 0.6,
	"AttackRush_End_v1": 0.4,
	"AttackRush_End_v2": -1.0,
	"AttackRush_v1": 0.4,
	"AttackRush_v2": -0.2,
	"AttackRush_v3": -2.0,
	"Death_v1": 1.7,
	"Death_v2": -2.1,
	"Death_v3": -0.6,
	"Death_v4": -1.9,
	"Death_v5": -0.1,
	"Death_v6": -0.1,
	"Guard_v1": -0.7,
	"Guard_v4": 0.6,
	"Idle_End_v1": -1.0,
	"Idle_End_v2": -0.5,
	"Idle_End_v3": -2.2,
	"Idle_End_v4": -1.8,
	"Idle_v1": -5.9,
	"Idle_v2": -4.8,
	"Idle_v3": -4.6,
	"Idle_v4": -4.5,
	"Impact_Attack_AssaultAid_1": -1.8,
	"Impact_Attack_AssaultAid_2": -0.7,
	"Impact_Attack_AssaultAid_3": -0.6,
	"Impact_Attack_AssaultAid_4": 2.2,
	"Impact_Attack_AssaultAid_5": -2.9,
	"Impact_Attack_Counter_1": 0.1,
	"Impact_Attack_Counter_2": 0.1,
	"Impact_Attack_Counter_3": -1.3,
	"Impact_Attack_Counter_4": -1.2,
	"Impact_Attack_Counter_6": -3.4,
	"Impact_Attack_Normal_01": 0.7,
	"Impact_Attack_Normal_02": -2.1,
	"Impact_Attack_Run_End": -1.3,
	"Impact_Attack_Rush_1": -0.6,
	"Impact_Attack_Rush_2": 0.8,
	"Impact_Attack_Rush_3": 2.9,
	"Impact_Attack_Rush_4": 1.1,
	"Impact_SwitchIn_Attack_2": -2.3,
	"Impact_SwitchIn_Attack_3": -1.2,
	"Impact_SwitchIn_Attack_5": -0.3,
	"Impact_SwitchIn_Attack_Ex_1": -3.1,
	"Impact_SwitchIn_Attack_Ex_2": -1.1,
	"Impact_SwitchIn_Attack_Ex_3": 0.1,
	"Impact_SwitchIn_Attack_Ex_4": -2.2,
	"Impact_SwitchIn_Attack_Ex_5": 0.0,
	"Parry_2_v1": 3.9,
	"Parry_2_v3": -0.9,
	"QTE_v1": -0.1,
	"QTE_v2": -1.2,
	"QTE_v3": -1.7,
	"QTE_v4": -2.7,
	"QTE_v5": 0.1,
	"Skill_Attack_AssaultAid_1": 2.7,
	"Skill_Attack_AssaultAid_2": 2.7,
	"Skill_Attack_AssaultAid_3": -1.5,
	"Skill_Attack_AssaultAid_4": -0.3,
	"Skill_Attack_Counter_1": 3.4,
	"Skill_Attack_Counter_2": 2.0,
	"Skill_Attack_Counter_3": 4.4,
	"Skill_Attack_Counter_4": 0.9,
	"Skill_Attack_Rush_1": 1.3,
	"Skill_Attack_Rush_2": 4.9,
	"Skill_Attack_Rush_3": 0.2,
	"Skill_SwitchIn_Attack_5": -1.0,
	"Skill_SwitchIn_Attack_Ex_1": 0.7,
	"Skill_SwitchIn_Attack_Ex_2": 3.6,
	"Skill_SwitchIn_Attack_Ex_3": 1.1,
	"Skill_SwitchIn_Attack_Ex_4": -1.7,
	"Skill_SwitchIn_Attack_Ex_5": -0.5,
	"Skill_SwitchIn_Attack_Ex_Start_v2": -2.9,
	"SwitchInAttack_1_v1": 0.5,
	"SwitchInAttack_1_v2": -1.6,
	"SwitchInAttack_1_v4": -1.9,
	"SwitchInAttack_2_v1": 1.5,
	"SwitchInAttack_2_v2": -0.7,
	"SwitchInAttack_2_v3": 2.2,
	"parry_aid_heavy_sword_hit_1": -4.8,
	"suara-ulti-zao-akhir-serangan": -4.2,
	"suara-ulti-zao-sayatan-sebelum-dentuman": 1.0,
	"yanagi_ayunan_rush": 4.5,
}

## Clip -> [second in the clip, files (one is picked), extra dB, start inside the file].
## A swing sound starts early by the time its own loudest moment needs, so that
## moment falls on the blade's strike.
const CUES := {
	"Attack_Rush": [
		[0.04, ["Skill_Attack_Rush_1"], 0.0],
		[0.18, ["Skill_Attack_Rush_2"], 0.0],
		[0.27, ["Skill_Attack_Rush_3"], -5.0],
	],
	"Attack_ExSpecial_01": [
		[0.10, ["Skill_SwitchIn_Attack_Ex_1"], -4.0],
		[0.30, ["Skill_SwitchIn_Attack_Ex_2"], -4.0],
		[0.48, ["Skill_SwitchIn_Attack_Ex_3"], -4.0],
	],
	"Attack_Counter_01": [
		[0.05, ["Skill_Attack_Counter_1"], 0.0],
		[0.27, ["Skill_Attack_Counter_2"], 0.0],
		[0.58, ["Skill_Attack_Counter_4"], 0.0],
	],
	"Attack_Special_01": [
		[0.11, ["Skill_Attack_AssaultAid_1", "Skill_Attack_AssaultAid_2"], 0.0],
		[0.18, ["Skill_Attack_AssaultAid_3"], 0.0],
	],
	"Attack_Normal_04": [[0.60, ["Skill_Attack_Rush_1"], -5.0]],
	"Attack_Normal_05": [[1.30, ["Skill_Attack_Rush_3"], -5.0]],
	# The leap: the sound peaks at 2.72 s, where the clip falls out of the sky.
	"SwitchIn_Attack_Ex_Start": [[1.35, ["Skill_SwitchIn_Attack_Ex_Start_v2"], -3.0, 1.64]],
	"SwitchIn_Attack_Ex": [
		[0.0, ["suara-ulti-zao-sayatan-sebelum-dentuman"], 1.0],
		[0.04, ["Skill_SwitchIn_Attack_Ex_1"], -5.0],
		[0.16, ["Skill_SwitchIn_Attack_Ex_2"], -5.0],
		[0.28, ["Skill_SwitchIn_Attack_Ex_3"], -5.0],
		[1.11, ["Skill_SwitchIn_Attack_Ex_4"], -5.0],
		[1.47, ["Skill_SwitchIn_Attack_Ex_5"], -3.0],
	],
	"Attack_Branch_01_End": [[0.40, ["Skill_Attack_Rush_2"], -4.0]],
	"Attack_Branch_02": [[0.92, ["Skill_Attack_Rush_1"], -3.0]],
}
## The long sounds of ULT end with it, also when a dash cuts it.
const LONG := ["Skill_SwitchIn_Attack_Ex_Start_v2", "suara-ulti-zao-sayatan-sebelum-dentuman"]
const ULT_CLIPS := ["SwitchIn_Attack_Ex_Start", "SwitchIn_Attack_Ex", "SwitchIn_Attack_Ex_End"]
## Under every slash of her sword except in ULT, which has its own.
const SWING := ["yanagi_ayunan_rush"]
const SWING_PEAK := 0.15 # Its loudest moment.
const SWING_DB := -4.0

const LIGHT := 1
const HEAVY := 2
const ULTIMATE := 3
const DEATH := 4
## Clip -> [seconds, files, rank]. Every attack speaks, every time; the long closing
## one shouts with its first slash and again with its last.
const VOICES := {
	"Attack_Normal_01": [[0.10], ["AttackLight_A_v1", "AttackLight_A_v2", "AttackLight_A_v3", "AttackLight_A_v4"], LIGHT],
	"Attack_Normal_02": [[0.20], ["AttackLight_B_v1", "AttackLight_B_v2", "AttackLight_B_v3", "AttackLight_B_v4"], LIGHT],
	"Attack_Normal_03": [[0.02], ["AttackLight_C_v1", "AttackLight_C_v2", "AttackLight_C_v3", "AttackLight_C_v4"], LIGHT],
	"Attack_Normal_04": [[0.12], ["AttackBranch_A_v1", "AttackBranch_A_v2", "AttackBranch_A_v3"], HEAVY],
	"Attack_Normal_05": [[0.18, 1.08], ["AttackCharge_2_v1", "AttackCharge_2_v2", "AttackCharge_2_v3"], HEAVY],
	"Attack_Rush": [[0.02], ["AttackRush_v1", "AttackRush_v2", "AttackRush_v3", "AttackRush_End_v1", "AttackRush_End_v2"], HEAVY],
	"Attack_Counter_01": [[0.02], ["AttackCounter_1_v3", "AttackCounter_1_v4", "AttackCounter_1_v6"], HEAVY],
	"Attack_ExSpecial_01": [[0.06], ["AttackCharge_2_v1", "AttackCharge_2_v2", "AttackCharge_2_v3"], HEAVY],
	"Attack_Special_01": [[0.10], ["AttackCounter_2_v1", "AttackCounter_2_v2", "AttackCounter_2_v3"], HEAVY],
	"SwitchIn_Attack_Ex_Start": [[1.35], ["QTE_v1", "QTE_v2", "QTE_v3", "QTE_v4", "QTE_v5", "SwitchInAttack_1_v1", "SwitchInAttack_1_v2", "SwitchInAttack_1_v4", "SwitchInAttack_2_v1", "SwitchInAttack_2_v2", "SwitchInAttack_2_v3"], ULTIMATE],
	"Attack_Branch_01_Start": [[0.02], ["AttackCharge_v1", "AttackCharge_v2", "AttackCharge_v3"], HEAVY],
	"Attack_Branch_02": [[0.62], ["AttackCharge_2_v1", "AttackCharge_2_v2", "AttackCharge_2_v3"], HEAVY],
	"Death": [[0.02], ["Death_v1", "Death_v2", "Death_v3", "Death_v4", "Death_v5", "Death_v6"], DEATH],
}

const HIT_COMBO := ["Impact_Attack_Normal_01", "Impact_Attack_Normal_02"]
const HIT_FINISHER := ["Impact_Attack_Counter_3"]
const HIT_RUSH := ["Impact_Attack_Rush_1", "Impact_Attack_Rush_2", "Impact_Attack_Rush_3"]
const HIT_RUSH_LAST := ["Impact_Attack_Rush_4"]
const HIT_SKILL := ["Impact_Attack_AssaultAid_1", "Impact_Attack_AssaultAid_2", "Impact_Attack_AssaultAid_3", "Impact_Attack_AssaultAid_4"]
const BOLT_THROW := ["Skill_Attack_AssaultAid_4"]
const BOLT_LAND := ["Impact_Attack_AssaultAid_5"]
const HIT_ULTIMATE := ["Impact_SwitchIn_Attack_Ex_2", "Impact_SwitchIn_Attack_Ex_3", "Impact_SwitchIn_Attack_Ex_4", "Impact_SwitchIn_Attack_Ex_5"]
const LAND_ULTIMATE := ["Impact_SwitchIn_Attack_Ex_1"]
const BOOM := ["suara-ulti-zao-akhir-serangan"]
const FREEZE := ["Impact_SwitchIn_Attack_3"]
const SHATTER := ["Impact_SwitchIn_Attack_3"]
const DASH := ["Skill_Attack_Counter_3"]
const PARRY := ["parry_aid_heavy_sword_hit_1"] # Steel on heavy steel.
const PARRY_RING := ["Impact_SwitchIn_Attack_5"]
const PARRY_VOICE := ["Parry_2_v1", "Parry_2_v3"]
const DODGE := ["Skill_SwitchIn_Attack_5"] # Icy air, as long as the slow motion.
const DODGE_VOICE := ["Guard_v1", "Guard_v4"]
const HIT_COUNTER := ["Impact_Attack_Counter_1", "Impact_Attack_Counter_2"]
const LAND_COUNTER := ["Impact_Attack_Counter_6"]
const HURT := ["Impact_Attack_Counter_4"]
const RUN_STOP := ["Impact_Attack_Run_End"]
const IDLE := ["Idle_v1", "Idle_v2", "Idle_v3", "Idle_v4"]
const IDLE_CUT := ["Idle_End_v1", "Idle_End_v2", "Idle_End_v3", "Idle_End_v4"]
const IDLE_FIRST := 25.0
const IDLE_GAP := 60.0

var _streams := {}
var _waiting: Array = []
var _sfx: Array[AudioStreamPlayer] = []
var _next := 0
var _voice: AudioStreamPlayer
var _rank := 0
var _last := {}
var strikes := {} # Clip -> times of its slashes; the player fills it in.
var _swung := 0
var _beds: Array[AudioStreamPlayer] = []
var _clip := ""
var _at := 0.0
var _cue := 0
var _line := 0
var _calm := 0.0
var _calm_goal := IDLE_FIRST
var _idle_talk := false

func _ready() -> void:
	name = "ZhaoSounds"
	_waiting = TRIM.keys()
	for i in SFX_PLAYERS:
		_sfx.append(_player())
	_voice = _player()

func _player() -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	add_child(node)
	return node

func _process(_delta: float) -> void:
	for i in mini(LOADS_PER_FRAME, _waiting.size()):
		_stream(_waiting.pop_back())
	if _waiting.is_empty():
		set_process(false)

# The packs hold the raw .ogg, without an import step.
func _stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var bytes := FileAccess.get_file_as_bytes(FOLDER + sound + ".ogg")
		_streams[sound] = AudioStreamOggVorbis.load_from_buffer(bytes) if not bytes.is_empty() else null
		if _streams[sound] == null:
			push_error("Missing Zhao sound: " + sound)
	return _streams[sound]

## Once per physics tick with the clip that owns the body and its position.
func follow(clip: String, at: float) -> void:
	if clip != _clip or at + 0.001 < _at:
		if not clip in ULT_CLIPS:
			hush()
		_swung = 0
		_clip = clip
		_cue = 0
		_line = 0
		if clip == "Run_End":
			play(RUN_STOP, -11.0)
	_at = at
	var cues: Array = CUES.get(clip, [])
	while _cue < cues.size() and at >= float(cues[_cue][0]):
		var cue: Array = cues[_cue]
		_cue += 1
		play(cue[1], cue[2], cue[3] if cue.size() > 3 else 0.0)
	var slashes: Array = strikes.get(clip, [])
	while _swung < slashes.size() and at >= float(slashes[_swung]) - SWING_PEAK:
		# One that comes too early to be led up to starts inside the file.
		var late := at - (float(slashes[_swung]) - SWING_PEAK)
		_swung += 1
		play(SWING, SWING_DB, late if late > 0.02 else 0.0)
	var times: Array = VOICES[clip][0] if VOICES.has(clip) else []
	while _line < times.size() and at >= float(times[_line]):
		_line += 1
		_rank = -1 # The attack she makes now always speaks; the old line gives way.
		say(VOICES[clip][1], VOICES[clip][2])

## Stops the long sounds of ULT.
func hush() -> void:
	for node in _beds:
		if node.playing and LONG.any(func(sound: String) -> bool: return node.stream == _streams.get(sound)):
			node.stop()
	_beds.clear()

## Standing alone for a while: a rare idle line, cut short when she sets off.
func rest(calm: bool, delta: float) -> void:
	if not calm:
		_calm = 0.0
		if _idle_talk:
			_idle_talk = false
			if _voice.playing and _rank == 0:
				_voice.stop()
				say(IDLE_CUT, 0)
		return
	_calm += delta
	if _calm >= _calm_goal:
		_calm = 0.0
		_calm_goal = IDLE_GAP * randf_range(1.0, 1.6)
		_idle_talk = say(IDLE, 0)

func play(sounds: Array, extra_db := 0.0, from := 0.0) -> void:
	var sound := _pick(sounds)
	var stream := _stream(sound)
	if stream == null:
		return
	# A free player if there is one, otherwise the one that started first.
	var node := _sfx[_next]
	for i in SFX_PLAYERS:
		var other := _sfx[(_next + i) % SFX_PLAYERS]
		if not other.playing:
			node = other
			_next = (_next + i) % SFX_PLAYERS
			break
	_next = (_next + 1) % SFX_PLAYERS
	node.stream = stream
	node.volume_db = SFX_DB + float(TRIM[sound]) + extra_db
	node.pitch_scale = randf_range(0.96, 1.04) if from == 0.0 else 1.0
	node.play(from)
	if sound in LONG:
		_beds.append(node)
	played.emit(sound, _clip, _at)

## A higher rank cuts a lower line; an equal one waits for silence.
func say(lines: Array, rank: int) -> bool:
	if _voice.playing and rank <= _rank:
		return false
	var line := _pick(lines)
	var stream := _stream(line)
	if stream == null:
		return false
	_rank = rank
	_voice.stream = stream
	_voice.volume_db = VOICE_DB + float(TRIM[line])
	_voice.play()
	played.emit(line, _clip, _at)
	return true

func active_players() -> int:
	var count := 1 if _voice.playing else 0
	for node in _sfx:
		count += 1 if node.playing else 0
	return count

# Any variant except the one heard last from the same set.
func _pick(sounds: Array) -> String:
	var index := randi() % sounds.size()
	if sounds.size() > 1 and _last.get(sounds[0], -1) == index:
		index = (index + 1) % sounds.size()
	_last[sounds[0]] = index
	return sounds[index]
