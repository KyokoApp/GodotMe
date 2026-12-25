extends Node
## Background music by place and season, and the sound of the rain itself.
## Indoors, in the house and on its bed: the lullaby, and the rain on the roof.
## Outdoors in the sunny season: the guzheng on the main island, the orchestra on
## the far island and around the fight areas, and the sunny track at the station
## and on the train. In the rain, dry and snowy seasons the season's own track
## plays everywhere outdoors. Seasons follow the calendar of the device and blend
## for a few days either side of each change, so the last one lingers a little.
## The rain sound is its own layer, playing with the rain track and fading with it.
const FOLDER := "res://game/audio/music/"
const FILES := {
	"guzheng": "guzheng",
	"orchestra": "orchestra",
	"lullaby": "lullaby",
	"sunny": "season_sunny",
	"rain": "season_rain",
	"dry": "season_dry",
	"snow": "season_snow",
	"rain_sound": "rain_sound",
}
const SEASONS := ["rain", "sunny", "dry", "snow"]
# First day of each season (0 = 1 January): rain from 1 Dec, sunny from 1 Mar,
# dry from 1 Jun, snow from 1 Sep.
const STARTS := [334.0, 59.0, 151.0, 243.0]
const BLEND := 10.0 # Days either side of a change.
const MUSIC_DB := -9.0
const RAIN_DB := -6.0
const FADE := 5.0 # Seconds for a track to come in or go out.
const RAIN_FADE := 9.0 # The rain comes and goes slowly.
const INDOOR_RAIN := 0.35 # Rain heard through the roof.
const STATION_REACH := 26.0
const FIGHT_REACH := 10.0
const FarIsland = preload("res://game/world/FarIsland.gd")

var player: Node3D
var world: Node # Knows the island's plan, the far island and the station.
var _players := {}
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
		track.volume_db = -80.0
		add_child(track)
		_players[key] = track
		_gain[key] = 0.0
		_target[key] = 0.0

func _process(delta: float) -> void:
	if not is_instance_valid(player) or _players.is_empty():
		return
	var targets := {}
	for key: String in _players:
		targets[key] = 0.0
	var season := season_gains(day_now())
	var rain: float = season.rain
	if _indoors():
		targets.lullaby = 1.0
		targets.rain_sound = rain * INDOOR_RAIN
	else:
		var place := _sunny_place()
		targets[place] = float(targets.get(place, 0.0)) + season.sunny
		targets.rain = rain
		targets.dry = season.dry
		targets.snow = season.snow
		targets.rain_sound = rain
	for key: String in _players:
		_target[key] = targets.get(key, 0.0)
		var step := delta / (RAIN_FADE if key == "rain_sound" else FADE)
		_gain[key] = move_toward(_gain[key], _target[key], step)
		_apply(key)

func _apply(key: String) -> void:
	var track: AudioStreamPlayer = _players[key]
	var gain: float = _gain[key]
	var base := RAIN_DB if key == "rain_sound" else MUSIC_DB
	track.volume_db = linear_to_db(maxf(gain, 0.0001)) + base if gain > 0.0005 else -80.0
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

## Day of the year with the time of day as a fraction, on the device's clock.
static func day_now() -> float:
	var t := Time.get_datetime_dict_from_system()
	var before := [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]
	return float(before[int(t.month) - 1]) + float(int(t.day) - 1) + (float(t.hour) + float(t.minute) / 60.0) / 24.0

## Share of each season at a day of the year; the shares add up to one.
static func season_gains(day: float) -> Dictionary:
	var out := {"rain": 0.0, "sunny": 0.0, "dry": 0.0, "snow": 0.0}
	var d := fposmod(day, 365.0)
	var current := 0
	var latest := 1e9
	for i in 4:
		var ago := fposmod(d - STARTS[i], 365.0)
		if ago < latest:
			latest = ago
			current = i
	var change := 0
	var near := 1e9
	for i in 4:
		var dist := fposmod(d - STARTS[i] + 182.5, 365.0) - 182.5
		if absf(dist) < absf(near):
			near = dist
			change = i
	if absf(near) < BLEND:
		var after := smoothstep(-BLEND, BLEND, near)
		out[SEASONS[(change + 3) % 4]] = 1.0 - after
		out[SEASONS[change]] = after
	else:
		out[SEASONS[current]] = 1.0
	return out
