extends Node
## The air of the island: a quiet wind everywhere, stronger at the shore, and now
## and then a sound of the harbour while she walks near the water.
const FOLDER := "res://game/audio/ambience/"
const WIND_DB := -13.0
const SHORE_DB := 3.0 # Added at the water.
const PORT_DB := 4.0 # These recordings are very soft.
const PORT := ["amb_port_v3", "amb_port_v4"]
const SHORE_REACH := 14.0 # Metres inland.
const GAP := [9.0, 20.0]

var player: Node3D
var world: Node # Knows how far the sea is.
var wind: AudioStreamPlayer
var port: AudioStreamPlayer
var _streams := {}
var _wait := 6.0
var _turn := 0
var _near := 0.0

func _ready() -> void:
	name = "Ambience"
	for file: String in ["amb_wind_v1"] + PORT:
		var bytes := FileAccess.get_file_as_bytes(FOLDER + file + ".ogg")
		if bytes.is_empty():
			push_error("Missing ambience: " + file)
			continue
		_streams[file] = AudioStreamOggVorbis.load_from_buffer(bytes)
	wind = AudioStreamPlayer.new()
	port = AudioStreamPlayer.new()
	add_child(wind)
	add_child(port)
	wind.volume_db = -60.0
	if _streams.has("amb_wind_v1"):
		wind.stream = _streams["amb_wind_v1"]
		(wind.stream as AudioStreamOggVorbis).loop = true
		wind.play()

func _process(delta: float) -> void:
	delta /= Engine.time_scale
	if not is_instance_valid(player):
		return
	var sea: float = world.call("shore_distance", Vector2(player.global_position.x, player.global_position.z)) if world != null else -INF
	var near := clampf(1.0 + sea / SHORE_REACH, 0.0, 1.0) # 1 at the water's edge.
	_near = move_toward(_near, near, delta * 0.4)
	wind.volume_db = move_toward(wind.volume_db, WIND_DB + SHORE_DB * _near, delta * 24.0)
	if not port.playing:
		_wait -= delta * (1.0 if near > 0.15 else 0.0)
		if _wait <= 0.0:
			_wait = randf_range(GAP[0], GAP[1])
			port.stream = _streams.get(PORT[_turn])
			_turn = (_turn + 1) % PORT.size()
			port.play()
	port.volume_db = PORT_DB + linear_to_db(maxf(_near, 0.02))
