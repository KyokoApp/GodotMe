extends Node
## One clock and one weather for the whole island.
## A game day lasts 24 real minutes: one real second is one game minute, so dawn is
## at 06:00, noon at 12:00, dusk at 18:00 and midnight at 00:00, with 12 minutes of
## day and 12 of night. Sunny and rainy spells alternate through the day on the in-game clock (see
## spell_falling), on every device date alike: a dry morning, a shower of a
## minute or two, dry spells between. Rain comes in showers from
## the NIMBLUX Lite rain (MIT, gennai), which stays out of the house. Afterwards the
## ground keeps its puddles and lets them go slowly. The sun, the sky, the light, the
## music and the weather all read from here, so they always agree.

const SUN_YAW := -102.0 # The sun's turn, as in Diorama.gd.
const DAY_MINUTES := 1440.0
const START_HOUR := 9.0
const SHOWER_UP := 0.16667 # Builds up in about six seconds...
const SHOWER_DOWN := 0.05 # ...and eases off in about twenty.
const WET_UP := 0.05 # Puddles gather within about twenty seconds of the rain...
const WET_DOWN := 0.00667 # ...and dry out over about two and a half minutes.
# Rain season: from 1 December (day 334) to 1 March (day 59 of the next year).
const RAIN_FROM := 334.0
const RAIN_TO := 59.0
const BLEND := 10.0 # Days either side of a change.
const RAIN_SCRIPT := preload("res://addons/nimblux_fx/nodes_3d/nimblux_rain_3d.gd")
# The rain is anchored to the world: drops and ripples sit in fixed grid cells (see the
# shaders), so the counts must match the grid: 23 x 23 cells x 10 layers of drops, 16 x 16
# cells of ripples and of splashes. Nothing follows the player; the grid only covers the view.
const RAIN_DROPS := 5290
const RAIN_RIPPLES := 768
const RAIN_SPLASHES := 384
const RAIN_AREA := Vector3(30.0, 40.0, 30.0) # Only for the bounds used to cull the layers.
const HORIZON_DAY := Color(0.815, 0.785, 0.755)
const HORIZON_NIGHT := Color(0.22, 0.28, 0.42)
const LIGHT_DAY := Color(0.74, 0.71, 0.88)
const LIGHT_NIGHT := Color(0.44, 0.50, 0.70)
const SUN_NOON := Color(1.0, 0.84, 0.64)
const SUN_LOW := Color(1.0, 0.52, 0.26)
const FOG_DUSK := Color(0.95, 0.56, 0.32)

var player: Node3D
var rain_intensity := 0.0 # 0 dry, 1 falling, while a rain spell is on.
var wet := 0.0 # How much of the ground lies under puddles.
var daylight := 1.0
var dusk := 0.0 # 1 while the sun touches the horizon (dawn and sunset).
var to_moon := Vector3(0.0, 1.0, 0.0)
var ground_at: Callable # The island's ground height, from Diorama (for the ripples).
var player_speed := 0.0 # 0 standing still, 1 running; read by the grass.
var to_sun := Vector3(0.0, 1.0, 0.0)

var _env: Environment
var _sun: DirectionalLight3D
var _moon: DirectionalLight3D
var _materials: Array[ShaderMaterial] = []
var _blades: Array[ShaderMaterial] = [] # Grass: also told where the player is.
var _last_at := Vector3.ZERO
var _minutes := START_HOUR * 60.0
var _clock := 0.0
var _shower := 0.0
var _debug_day := -1.0 # Set by the reviews only; below zero means the device's calendar.
var _forced_shower := -1 # Set by the reviews only; -1 means the clock decides.
var _snap := false
var _rain # NIMBLUX Lite rain (NimbluxRain3D).
var _lamps: Array = [] # [OmniLight3D, base energy] adopted from the "warm_lamps" group.
var _glows: Array = [] # [Sprite3D, base modulate] soft halos around those lamps.
var _lamp_ids: Dictionary = {}

func _ready() -> void:
	name = "Weather"
	add_to_group("weather")
	_moon = DirectionalLight3D.new()
	_moon.name = "Moonlight"
	_moon.light_color = Color(0.62, 0.72, 1.0)
	_moon.light_energy = 0.0
	_moon.shadow_enabled = false
	_moon.rotation_degrees = Vector3(-55.0, 150.0, 0.0)
	add_child(_moon)
	# The rain is NIMBLUX Lite's. It starts off, and only falls outdoors in the rain season.
	_rain = RAIN_SCRIPT.new()
	_rain.name = "Rain"
	_rain.autoplay = false
	_rain.max_drops = RAIN_DROPS
	_rain.max_ripples = RAIN_RIPPLES
	_rain.max_splashes = RAIN_SPLASHES
	_rain.area_size = RAIN_AREA
	_rain.look_ahead = 0.0 # Centred on the camera; the grid in the shader is what keeps it still.
	add_child(_rain)

## One soft radial falloff shared by every lamp halo and the pet glow, so a
## lamp spreads as haze, never as a hard disc. Built once, on first use.
static var _glow_texture: ImageTexture = null


static func glow_texture() -> ImageTexture:
	if _glow_texture != null:
		return _glow_texture
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(float(x) - size * 0.5 + 0.5, float(y) - size * 0.5 + 0.5).length() / (size * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a * (3.0 - 2.0 * a)))
	_glow_texture = ImageTexture.create_from_image(img)
	return _glow_texture


## Hands the world's own lights and sky to the clock. Called once by Diorama.
func setup(env: Environment, sun: DirectionalLight3D, sky: ShaderMaterial) -> void:
	_env = env
	_sun = sun
	track(sky)

## Every material that should take the weather: ground, sea, grass, leaves, sky.
func track(material: ShaderMaterial) -> void:
	if material != null and not _materials.has(material):
		_materials.append(material)

## Grass blades: as track(), and they also bend away from the player as she passes.
func track_blades(material: ShaderMaterial) -> void:
	track(material)
	if material != null and not _blades.has(material):
		_blades.append(material)

## The season the clock is in, as a day of the year (the device's calendar unless a review set one).
func season_day() -> float:
	return _debug_day if _debug_day >= 0.0 else day_now()

func hour() -> float:
	return _minutes / 60.0

## Jumps the clock to an hour: 6 dawn, 12 noon, 18 dusk, 0 midnight.
func set_hour(value: float) -> void:
	_minutes = fposmod(value * 60.0, DAY_MINUTES)
	_snap = true

func set_season_day(day: float) -> void:
	_debug_day = day
	_snap = true

func force_shower(on: int) -> void:
	_forced_shower = on
	_snap = true

## Smoothed wet-spell share (1 while a spell falls), for the music crossfade.
func wet_gain() -> float:
	return _shower

## Whether a rain spell is on at this minute of the day. Six-hour blocks of
## the clock each carry one shower of 70-120 game minutes (real seconds),
## placed pseudo-randomly per block but fixed for the day: the 09:00 start
## is always dry, and wet/dry hours alternate on every device date.
static func spell_falling(minutes: float) -> bool:
	var phase := fposmod(minutes + 180.0, 360.0)
	var block := int(floor((minutes + 180.0) / 360.0))
	var n := sin(float(block) * 12.9898 + 78.233) * 43758.5453
	var r: float = n - floor(n)
	var start: float = 140.0 + r * 50.0
	var length: float = 70.0 + (1.0 - r) * 50.0
	return phase >= start and phase < start + length

func _process(delta: float) -> void:
	_clock += delta
	_minutes = fposmod(_minutes + delta, DAY_MINUTES)
	var fast := _snap
	_snap = false
	var falling := spell_falling(_minutes)
	if _forced_shower >= 0:
		falling = _forced_shower == 1
	_shower = _toward(_shower, 1.0 if falling else 0.0, delta, SHOWER_UP, SHOWER_DOWN, fast)
	rain_intensity = _shower
	wet = _toward(wet, rain_intensity, delta, WET_UP, WET_DOWN, fast)
	var s := sin((_minutes / 60.0 - 6.0) / 24.0 * TAU)
	daylight = smoothstep(-0.12, 0.14, s)
	_light(s)
	_drives_lamps()
	_track_player(delta)
	_push()
	_show()

# How fast the player is moving, smoothed, for the grass to react to.
func _track_player(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var at := player.global_position
	var speed := Vector2(at.x - _last_at.x, at.z - _last_at.z).length() / maxf(delta, 0.0001)
	_last_at = at
	player_speed = move_toward(player_speed, clampf(speed / 4.0, 0.0, 1.0), delta * 4.0)

func _toward(value: float, target: float, delta: float, up: float, down: float, fast: bool) -> float:
	if fast:
		return target
	var rate := up if target > value else down
	return move_toward(value, target, delta * rate)

# The sun truly rises and sets: elevation crosses the horizon at 06:00 and
# 18:00, peaks at noon, and the light turns orange as it touches the edge.
# After sunset the moon crosses in the opposite azimuth until dawn.
func _light(s: float) -> void:
	var elevation := 52.0 * s
	var turn := Vector3(-elevation, SUN_YAW, 0.0)
	to_sun = Basis.from_euler(turn * PI / 180.0).z
	var warm := 1.0 - smoothstep(0.02, 0.45, absf(s))
	dusk = 1.0 - smoothstep(0.03, 0.18, absf(s))
	if _sun != null:
		_sun.rotation_degrees = turn
		_sun.light_color = SUN_NOON.lerp(SUN_LOW, warm)
		_sun.light_energy = 1.32 * smoothstep(-0.02, 0.12, s)
	var moon_s := sin((_minutes / 60.0 - 18.0) / 24.0 * TAU)
	var mturn := Vector3(-50.0 * moon_s, SUN_YAW + 180.0, 0.0)
	to_moon = Basis.from_euler(mturn * PI / 180.0).z
	_moon.rotation_degrees = mturn
	_moon.light_energy = 0.38 * smoothstep(-0.02, 0.12, moon_s)
	if _env != null:
		_env.ambient_light_color = LIGHT_NIGHT.lerp(LIGHT_DAY, daylight)
		_env.ambient_light_energy = lerpf(0.60, 0.66, daylight)
		_env.fog_light_color = HORIZON_NIGHT.lerp(HORIZON_DAY, daylight).lerp(FOG_DUSK, dusk * 0.7)
		_env.fog_density = lerpf(0.0048, 0.0052, daylight) + dusk * 0.0012


## Lamps breathe with the dark: banked to a gentle glow by day, full and
## warm once the sun is gone. Builders register through the "warm_lamps"
## group with meta base_energy / base_color; late-built lamps are adopted
## on the next frame. No new shadow-casting lights on a phone.
func _drives_lamps() -> void:
	for node in get_tree().get_nodes_in_group("warm_lamps"):
		var id := node.get_instance_id()
		if _lamp_ids.has(id):
			continue
		_lamp_ids[id] = true
		if node is OmniLight3D:
			var omni := node as OmniLight3D
			_lamps.append([omni, float(omni.get_meta("base_energy", omni.light_energy))])
		elif node is Sprite3D:
			var sprite := node as Sprite3D
			_glows.append([sprite, sprite.get_meta("base_color", Color(1.0, 0.8, 0.55, 0.32))])
	var dark := 1.0 - smoothstep(0.06, 0.45, daylight)
	var factor := 0.55 + 0.85 * dark
	for entry in _lamps:
		var omni := entry[0] as OmniLight3D
		if is_instance_valid(omni):
			omni.light_energy = float(entry[1]) * factor
	for entry in _glows:
		var sprite := entry[0] as Sprite3D
		if is_instance_valid(sprite):
			var c: Color = entry[1]
			c.a *= dark
			sprite.modulate = c

func _push() -> void:
	var night := 1.0 - daylight
	for material in _materials:
		material.set_shader_parameter("wet", wet)
		material.set_shader_parameter("night", night)
		material.set_shader_parameter("to_sun", to_sun)
		material.set_shader_parameter("to_moon", to_moon)
		material.set_shader_parameter("dusk", dusk)
	var at := player.global_position if is_instance_valid(player) else Vector3(0.0, -1000.0, 0.0)
	for material in _blades:
		material.set_shader_parameter("player", at)
		material.set_shader_parameter("player_speed", player_speed)

func _show() -> void:
	var inside := _indoors()
	var on := rain_intensity > 0.02 and not inside
	if on and not _rain.is_playing():
		_rain.play()
	elif not on and _rain.is_playing():
		_rain.stop()
	_rain.amount = clampf(rain_intensity, 0.0, 1.0) if on else 0.0
	if is_instance_valid(player) and ground_at.is_valid():
		_rain.ground_height = float(ground_at.call(Vector2(player.global_position.x, player.global_position.z)))

# Under the roof the rain is not heard or seen; the Lite rain has no roof of its own.
func _indoors() -> bool:
	return is_instance_valid(player) and (bool(player.get("inside_house")) or bool(player.get("inside_shop")) or bool(player.get("resting_on_bed")) or player.get("train_walk") != null)

## Share of each calendar season at a day of the year: {rain, sunny}, adding
## up to one. Kept for the music check; the rain that falls now follows the
## in-game spells above, not the device's calendar.
static func season_gains(day: float) -> Dictionary:
	var d := fposmod(day, 365.0)
	var from_start := fposmod(d - RAIN_FROM + 182.5, 365.0) - 182.5 # Days since 1 Dec, signed.
	var from_end := fposmod(d - RAIN_TO + 182.5, 365.0) - 182.5 # Days since 1 Mar, signed.
	var rain := smoothstep(-BLEND, BLEND, from_start) * (1.0 - smoothstep(-BLEND, BLEND, from_end))
	return {"rain": rain, "sunny": 1.0 - rain}

## Day of the year with the time of day as a fraction, on the device's clock.
static func day_now() -> float:
	var t := Time.get_datetime_dict_from_system()
	var before := [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]
	return float(before[int(t.month) - 1]) + float(int(t.day) - 1) + (float(t.hour) + float(t.minute) / 60.0) / 24.0
