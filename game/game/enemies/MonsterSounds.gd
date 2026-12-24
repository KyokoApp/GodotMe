extends Node3D
## Voice and blows of one large monster, heard from where it stands. Like
## ZhaoSounds, cues come from the position of the clip, and a sound starts early
## by the time its own loudest moment needs, so that moment falls on the blow.
## A few reused players; the files are read a little at a time after the start.

signal played(sound: String, clip: String, at: float)

const FOLDER := "res://game/audio/monsters/"
const PLAYERS := 4
# Zhao plays at -9 and -4 dB: her own strikes and voice stay in front.
const SFX_DB := -13.0
const VOICE_DB := -15.0
const FULL_UNTIL := 7.0 # Metres from the camera, then it falls off.
const SILENT_AT := 32.0

## Seconds to the loudest moment of each file, printed by tools/build_monster_sounds.py
## and tools/build_water_sounds.py.
const PEAKS := {
	"complex-corrupted/sfx_ChangePhase": 0.10,
	"complex-corrupted/sfx_ChangePhase_Attack": 1.00,
	"complex-corrupted/sfx_ChangePhase_L": 0.37,
	"complex-corrupted/suara_ChangePhase": 1.00,
	"complex-corrupted/suara_Born_01_Weak": 0.06,
	"complex-corrupted/sfx_Attack_01_A_v1": 0.35,
	"complex-corrupted/sfx_Attack_01_A_v2": 0.18,
	"complex-corrupted/sfx_Attack_01_B_v1": 0.22,
	"complex-corrupted/sfx_Attack_01_B_v2": 0.17,
	"complex-corrupted/sfx_Attack_01_B_v3": 0.57,
	"complex-corrupted/sfx_Attack_01_B_v4": 0.04,
	"complex-corrupted/sfx_Attack_02_A_v1": 0.33,
	"complex-corrupted/sfx_Attack_02_A_v2": 0.24,
	"complex-corrupted/sfx_Attack_02_B_v1": 0.11,
	"complex-corrupted/sfx_Attack_02_B_v2": 0.38,
	"complex-corrupted/sfx_Attack_04_H_v1": 0.41,
	"complex-corrupted/sfx_Attack_04_H_v2": 0.41,
	"complex-corrupted/sfx_Attack_04_R_v1": 0.29,
	"complex-corrupted/sfx_Attack_04_R_v2": 0.45,
	"complex-corrupted/sfx_Attack_05_L_v1": 0.09,
	"complex-corrupted/sfx_Attack_05_L_v2": 0.16,
	"complex-corrupted/sfx_Attack_05_R_v1": 1.04,
	"complex-corrupted/sfx_Attack_05_R_v2": 0.87,
	"complex-corrupted/sfx_Attack_06_v1": 0.30,
	"complex-corrupted/sfx_Attack_06_v2": 0.34,
	"complex-corrupted/sfx_Attack_08_v1": 0.62,
	"complex-corrupted/sfx_Attack_08_v2": 0.08,
	"complex-corrupted/sfx_Attack_Turn_01_v1": 1.03,
	"complex-corrupted/sfx_Attack_Turn_01_v2": 0.11,
	"complex-corrupted/sfx_Attack_Turn_02_v1": 0.14,
	"complex-corrupted/sfx_Attack_Turn_02_v2": 0.05,
	"complex-corrupted/suara_Common_v1": 0.61,
	"complex-corrupted/suara_Common_v2": 0.86,
	"complex-corrupted/suara_Common_v3": 0.62,
	"complex-corrupted/suara_Common_v4": 0.87,
	"complex-corrupted/suara_Common_v5": 0.52,
	"dullahan/sfx_Hurt_L_End_v1": 0.03,
	"dullahan/sfx_Hurt_L_End_v2": 0.05,
	"dullahan/sfx_Hurt_L_End_v3": 0.13,
	"dullahan/sfx_Hurt_L_End_v4": 0.05,
	"dullahan/sfx_Hurt_L_v1": 0.20,
	"dullahan/sfx_Hurt_L_v2": 0.20,
	"dullahan/sfx_Hurt_L_v3": 0.25,
	"dullahan/sfx_Hurt_L_v4": 0.48,
	"dullahan/sfx_Death_Back_B": 1.26,
	"dullahan/suara_Die_v1": 0.12,
	"dullahan/suara_Die_v2": 0.13,
	"dullahan/sfx_Attack_01_01": 0.28,
	"dullahan/sfx_Attack_01_02": 0.30,
	"dullahan/sfx_Attack_01_03": 0.29,
	"dullahan/sfx_Attack_02_1": 0.22,
	"dullahan/sfx_Attack_02_2": 0.29,
	"dullahan/sfx_Attack_03": 0.27,
	"dullahan/sfx_Attack_04_01_1": 0.10,
	"dullahan/sfx_Attack_04_01_2": 0.28,
	"dullahan/sfx_Attack_04_02_1": 0.11,
	"dullahan/sfx_Attack_04_02_2": 0.19,
	"dullahan/sfx_Attack_04_02_3": 0.18,
	"dullahan/sfx_Attack_04_03": 0.35,
	"dullahan/sfx_Attack_05_1": 0.13,
	"dullahan/sfx_Attack_05_2": 0.17,
	"dullahan/sfx_Attack_05_3": 0.19,
	"dullahan/sfx_Attack_06_01": 0.11,
	"dullahan/sfx_Attack_06_02_1": 0.52,
	"dullahan/sfx_Attack_06_02_2": 0.15,
	"dullahan/suara_Attack_01_03_Explode_Start_v1": 0.11,
	"dullahan/suara_Attack_01_03_Explode_Start_v2": 0.05,
	"dullahan/sfx_Skill_01": 0.32,
	"dullahan/sfx_Skill_01_Counter_1": 0.13,
	"dullahan/sfx_Skill_01_Counter_2": 0.36,
	"dullahan/sfx_Skill_01_Revenge_1": 0.16,
	"dullahan/sfx_Skill_01_Revenge_2": 0.21,
	"necalevia/air_ancang": 0.63,
	"necalevia/air_bola_besar": 0.01,
	"necalevia/air_gelombang": 0.03,
	"necalevia/air_kena_v1": 0.01,
	"necalevia/air_kena_v2": 0.01,
	"necalevia/air_kena_v3": 0.01,
	"necalevia/air_ledakan": 0.01,
	"necalevia/air_marah": 0.88,
	"necalevia/air_pecah_v1": 0.01,
	"necalevia/air_pecah_v2": 0.01,
	"necalevia/air_semburan": 1.01,
	"necalevia/air_tembak_v1": 0.01,
	"necalevia/air_tembak_v2": 0.01,
	"necalevia/air_tembak_v3": 0.01,
	"necalevia/necalevia-die": 0.11,
	"necalevia/necalevia-select": 1.43,
}

var _folder := ""
var _cues := {}
var _streams := {}
var _waiting: Array = []
var _sfx: Array[AudioStreamPlayer3D] = []
var _next := 0
var _voice: AudioStreamPlayer3D
var _rank := 0
var _last := {}
var _clip := ""
var _plan: Array = [] # Of this clip: [start second, sound, dB].
var _at := 0.0

## cues: clip -> [[second of the blow, files (one is picked), extra dB], ...]
func setup(folder: String, cues: Dictionary, others: Array) -> void:
	name = "MonsterSounds"
	_folder = folder + "/"
	_cues = cues
	for clip in cues:
		for cue in cues[clip]:
			for sound in cue[1]:
				_queue(sound)
	for sounds in others:
		for sound in sounds:
			_queue(sound)
	position.y = 1.4
	for i in PLAYERS:
		_sfx.append(_player())
	_voice = _player()

func _queue(sound: String) -> void:
	if not _waiting.has(sound):
		_waiting.append(sound)

func _player() -> AudioStreamPlayer3D:
	var node := AudioStreamPlayer3D.new()
	node.unit_size = FULL_UNTIL
	node.max_distance = SILENT_AT
	node.max_db = 0.0
	node.panning_strength = 0.6
	node.attenuation_filter_cutoff_hz = 20500.0 # No filter to compute.
	add_child(node)
	return node

func _process(_delta: float) -> void:
	if not _waiting.is_empty():
		_stream(_waiting.pop_back())
	if _waiting.is_empty():
		set_process(false)

# The packs hold the raw .ogg, without an import step.
func _stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var bytes := FileAccess.get_file_as_bytes(FOLDER + _folder + sound + ".ogg")
		_streams[sound] = AudioStreamOggVorbis.load_from_buffer(bytes) if not bytes.is_empty() else null
		if _streams[sound] == null:
			push_error("Missing monster sound: " + _folder + sound)
	return _streams[sound]

## Once per tick with the clip that owns the body and its position.
func follow(clip: String, at: float) -> void:
	if clip != _clip or at + 0.001 < _at:
		_clip = clip
		_plan.clear()
		for cue in _cues.get(clip, []):
			var sound := _pick(cue[1])
			_plan.append([float(cue[0]) - float(PEAKS[_folder + sound]), sound, cue[2]])
		_plan.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_at = at
	while not _plan.is_empty() and at >= _plan[0][0]:
		var cue: Array = _plan.pop_front()
		_start(cue[1], cue[2], maxf(0.0, at - float(cue[0])))

func play(sounds: Array, extra_db := 0.0) -> void:
	_start(_pick(sounds), extra_db, 0.0)

func _start(sound: String, extra_db: float, from: float) -> void:
	var stream := _stream(sound)
	if stream == null:
		return
	# A free player if there is one, otherwise the one that started first.
	var node := _sfx[_next]
	for i in PLAYERS:
		var other := _sfx[(_next + i) % PLAYERS]
		if not other.playing:
			node = other
			_next = (_next + i) % PLAYERS
			break
	_next = (_next + 1) % PLAYERS
	node.stream = stream
	node.volume_db = SFX_DB + extra_db
	node.pitch_scale = randf_range(0.95, 1.05)
	node.play(from)
	played.emit(sound, _clip, _at)

## A higher rank cuts a lower growl; an equal one waits for silence.
func say(lines: Array, rank: int, extra_db := 0.0, pitch := 1.0) -> bool:
	if _voice.playing and rank <= _rank:
		return false
	var line := _pick(lines)
	var stream := _stream(line)
	if stream == null:
		return false
	_rank = rank
	_voice.stream = stream
	_voice.volume_db = VOICE_DB + extra_db
	_voice.pitch_scale = pitch * randf_range(0.94, 1.06)
	_voice.play()
	played.emit(line, _clip, _at)
	return true

## Cuts a long sound short.
func hush(sound: String) -> void:
	for node in _sfx:
		if node.playing and node.stream == _streams.get(sound):
			node.stop()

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
