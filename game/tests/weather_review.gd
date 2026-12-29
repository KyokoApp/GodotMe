extends SceneTree
## Weather and light: both seasons at the house path and on the beach, the four
## times of day, the rain sound only while it falls, and the sea in view throughout.
var _player: CharacterBody3D
var _world: Node3D
var _weather: Node
var _music: Node
var _out := ""
var _failed := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("CHECK ok " if ok else "CHECK FAILED ") + label)
	_failed = _failed or not ok

func _step(count := 1) -> void:
	for i in count:
		await physics_frame

func _teleport(at: Vector2) -> void:
	_player.global_position = Vector3(at.x, _world.ground_at(at) + 0.05, at.y)
	_player.velocity = Vector3.ZERO
	_player._pivot.global_position = _player._camera_anchor()

func _shot(label: String) -> float:
	# Returns the mean brightness of the band where the sea sits, for the checks.
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var w := image.get_width()
	var h := image.get_height()
	var total := 0.0
	var count := 0
	for iy in range(8):
		for ix in range(16):
			var c := image.get_pixel(int(w * (0.15 + 0.70 * ix / 15.0)), int(h * (0.36 + 0.10 * iy / 7.0)))
			total += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			count += 1
	var sea := total / count
	if not _out.is_empty():
		image.save_jpg(_out.path_join(label + ".jpg"), 0.92)
	print("SEA_LUMA %s %.3f" % [label, sea])
	return sea

func _target(key: String) -> float:
	return float((_music.get("_target") as Dictionary).get(key, 0.0))

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(90)
	_player = scene.find_child("Player", true, false)
	_world = _player.get_parent()
	_weather = get_first_node_in_group("weather")
	_music = scene.find_child("Music", true, false)
	_check(_weather != null and _music != null, "clock and music are in the scene")
	var home: Vector3 = _world.place("home")
	var beach: Vector3 = _world.place("sand")

	# Two seasons: 14 Jan rain, 109 Apr sunny. Showers on, noon.
	var seasons := [["rain", 14.0], ["sunny", 109.0]]
	for season: Array in seasons:
		var key: String = season[0]
		_weather.call("set_season_day", float(season[1]))
		_weather.call("set_hour", 12.0)
		_weather.call("force_shower", 1)
		_teleport(Vector2(home.x, home.z))
		await _step(60)
		var luma_home := await _shot("%s_house_path" % key)
		_teleport(Vector2(beach.x, beach.z))
		await _step(60)
		var luma_beach := await _shot("%s_beach" % key)
		_check(luma_beach > 0.06 and luma_beach < 0.92, "%s: sea visible on the beach (%.3f)" % [key, luma_beach])
		_check(luma_home > 0.04, "%s: the house path is lit (%.3f)" % [key, luma_home])
		var wet: float = _weather.get("wet")
		var rain_sound := _target("rain_sound")
		var rain_music := _target("rain")
		var falling: bool = _weather.get("_rain").is_playing()
		match key:
			"rain":
				_check(rain_sound > 0.5 and wet > 0.5, "rain: rain sound and puddles while it falls (%.2f, %.2f)" % [rain_sound, wet])
				_check(rain_music > 0.5, "rain: rain music in the rain season")
				_check(falling, "rain: NIMBLUX rain is falling outdoors")
				# Indoors: the rain stops and is not heard through the roof of the house.
				_player.set("inside_house", true)
				await _step(120)
				_check(not _weather.get("_rain").is_playing(), "rain: NIMBLUX rain stops indoors")
				_teleport(Vector2(home.x, home.z))
				await _step(30)
				await _shot("rain_indoors")
				_player.set("inside_house", false)
				await _step(30)
			"sunny":
				_weather.call("force_shower", -1)
				await _step(30)
				_check(_target("rain_sound") < 0.01 and float(_weather.get("wet")) < 0.01, "sunny: no rain sound and no puddles while dry")
				_check(_target("rain") < 0.01, "sunny: no rain music")
				_check(not _weather.get("_rain").is_playing(), "sunny: no rain falls")

	# Times of day in the sunny season, on the beach.
	_weather.call("set_season_day", 109.0)
	_weather.call("force_shower", -1)
	_teleport(Vector2(beach.x, beach.z))
	var lumas := {}
	for hour: float in [0.0, 6.0, 12.0, 18.0]:
		_weather.call("set_hour", hour)
		await _step(30)
		var clock_now := float(_weather.call("hour"))
		_check(absf(clock_now - hour) < 0.6 or absf(clock_now - hour - 24.0) < 0.6, "set_hour reaches %02d:00 (now %.2f)" % [int(hour), clock_now])
		lumas[hour] = await _shot("time_%02d" % int(hour))
	_check(float(lumas[0.0]) > 0.06, "midnight: the sea still shows (%.3f)" % float(lumas[0.0]))
	_check(float(lumas[12.0]) > float(lumas[0.0]), "noon is brighter than midnight")

	print("WEATHER_REVIEW_FAILED" if _failed else "WEATHER_REVIEW_OK")
	quit(1 if _failed else 0)
