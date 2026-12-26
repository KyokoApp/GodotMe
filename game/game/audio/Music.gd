extends Node
## Background music by place and season, and the sound of the rain itself.
## Indoors, in the house and on its bed: the lullaby, and the rain on the roof.
## Outdoors: the guzheng on the main island, the orchestra on the far island and
## around the fight areas, and the sunny track at the station and on the train.
## In the rain season the rain track plays everywhere outdoors. Weather decides when
## it really rains: the rain sound plays only while it falls, and it is the same rain
## the eyes see.
const Weather = preload("res://game/world/Weather.gd")
const FOLDER := "res://game/audio/music/"
const FILES := {
	"guzheng": "guzheng",
	"orchestra": "orchestra",
	"lullaby": "lullaby",
	"sunny": "season_sunny",
	"rain": "season_rain",
	"rain_sound": "rain_sound",
}
const MUSIC_DB := -9.0
const RAIN_DB := -6.0
const FADE := 5.0 # Seconds for a track to come in or go out.
const RAIN_FADE := 9.0 # The rain comes and goes slowly.
const INDOOR_RAIN := 0.35 # Rain heard through the roof.
const STATION_REACH := 26.0
const DUCK := 0.22 # Music level while a train announcement speaks; the rain sound stays put.
const FIGHT_REACH := 10.0

var player: Node3D
var world: Node # Knows the island's plan, the far island and the station.
var weather: Node # The clock and the rain.
var _players := {}
var _duck := 1.0
var _duck_target := 1.0
var _gain := {}
var _target := {}

func _ready() -> void:
	name = "Music"
	for key: String in FILES:
		var bytes := FileAccess.get_file_as_bytes(FOLDER + FILES[key] + ".mp3")
		if bytes.is_empty():
			push_error("Missing music: " + FILES[key])
			continue
		var stream := AudioStreamMP3.new()
		stream.data = bytes
		stream.loop = true
		var track := AudioStreamPlayer.new()
		track.name = "Music_" + key
		track.stream = stream
		track.bus = "Music" if AudioServer.get_bus_index("Music") != -1 else "Master"
		track.volume_db = -80.0
		add_child(track)
		_players[key] = track
		_gain[key] = 0.0
		_target[key] = 0.0

# Train.gd calls this around a station announcement: the music dips under the
# voice and comes back when it ends. The rain sound is not music and keeps playing.
func set_duck(on: bool) -> void:
	_duck_target = DUCK if on else 1.0

func _process(delta: float) -> void:
	if not is_instance_valid(player) or _players.is_empty() or weather == null:
		return
	var targets := {}
	for key: String in _players:
		targets[key] = 0.0
	var season: Dictionary = Weather.season_gains(weather.call("season_day"))
	var falling: float = float(weather.get("rain_intensity"))
	if _indoors():
		targets.lullaby = 1.0
		targets.rain_sound = falling * INDOOR_RAIN
	else:
		var place := _sunny_place()
		targets[place] = float(targets.get(place, 0.0)) + float(season.sunny)
		targets.rain = season.rain
		targets.rain_sound = falling
	_duck = move_toward(_duck, _duck_target, delta * 2.5)
	for key: String in _players:
		_target[key] = targets.get(key, 0.0)
		var step := delta / (RAIN_FADE if key == "rain_sound" else FADE)
		_gain[key] = move_toward(_gain[key], _target[key], step)
		_apply(key)

func _apply(key: String) -> void:
	var track: AudioStreamPlayer = _players[key]
	var gain: float = _gain[key]
	var base := RAIN_DB if key == "rain_sound" else MUSIC_DB
	var audible := gain * (_duck if key != "rain_sound" else 1.0)
	track.volume_db = linear_to_db(maxf(audible, 0.0001)) + base if audible > 0.0005 else -80.0
	if gain > 0.0005 and not track.playing:
		track.play()
	elif gain <= 0.0005 and _target[key] <= 0.0 and track.playing:
		track.stop()

func _indoors() -> bool:
	return bool(player.get("inside_house")) or bool(player.get("resting_on_bed"))

# Under clear skies, the track of the place she is in.
func _sunny_place() -> String:
	var at := Vector2(player.global_position.x, player.global_position.z)
	if player.get("ride") != null:
		return "sunny"
	var station: Variant = world.get("station")
	if station is Node3D and (station as Node3D).global_position.distance_to(player.global_position) < STATION_REACH:
		return "sunny"
	if world.FarIsland.holds(at):
		return "orchestra"
	var plan: Dictionary = world.get("_plan")
	var arena: Array = plan.arena
	if Vector2(arena[0], arena[1]).distance_to(at) < float(arena[2]) + FIGHT_REACH:
		return "orchestra"
	for point: Array in plan.enemies:
		if Vector2(point[0], point[1]).distance_to(at) < FIGHT_REACH:
			return "orchestra"
	return "guzheng"
