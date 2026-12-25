extends SceneTree
## Music logic: the season shares add up to one, rain and sunny each win in their own
## weeks, the change blends both ways, and every music file is really there.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var music = load("res://game/world/Weather.gd")
	var ok := true
	var cases := {358.0: "rain", 20.0: "rain", 100.0: "sunny", 200.0: "sunny", 300.0: "sunny"}
	for day: float in cases:
		var g: Dictionary = music.season_gains(day)
		var total := 0.0
		var top := ""
		var best := -1.0
		for k: String in g:
			total += float(g[k])
			if float(g[k]) > best:
				best = float(g[k])
				top = k
		if top != cases[day] or absf(total - 1.0) > 0.001:
			ok = false
			print("MUSIC_BAD day %s %s" % [day, g])
	var at_change: Dictionary = music.season_gains(59.0)
	if at_change.rain < 0.3 or at_change.sunny < 0.3:
		ok = false
		print("MUSIC_BAD blend at change %s" % [at_change])
	var lingering: Dictionary = music.season_gains(64.0)
	if lingering.rain <= 0.0 or lingering.sunny <= lingering.rain:
		ok = false
		print("MUSIC_BAD lingering %s" % [lingering])
	var december: Dictionary = music.season_gains(334.0)
	if december.rain < 0.3 or december.sunny < 0.3:
		ok = false
		print("MUSIC_BAD blend at December %s" % [december])
	for file: String in ["guzheng", "orchestra", "lullaby", "season_sunny", "season_rain", "rain_sound"]:
		var bytes := FileAccess.get_file_as_bytes("res://game/audio/music/%s.mp3" % file)
		if bytes.size() < 100000:
			ok = false
			print("MUSIC_BAD file %s" % file)
	print("MUSIC_CHECK_OK" if ok else "MUSIC_CHECK_FAILED")
	quit(0 if ok else 1)
