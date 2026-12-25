extends Node
## One clock and one weather for the whole island.
## A game day lasts 24 real minutes: one real second is one game minute, so dawn is
## at 06:00, noon at 12:00, dusk at 18:00 and midnight at 00:00, with 12 minutes of
## day and 12 of night. The seasons follow the device's calendar and blend for a few
## days either side of each change. Rain and snow come in showers. Afterwards the
## ground keeps its puddles and snow, and lets them go slowly. The sun, the sky, the
## light, the music and the weather all read from here, so they always agree.

const SUN_YAW := -102.0 # The sun's turn, as in Diorama.gd.
const DAY_MINUTES := 1440.0
const START_HOUR := 9.0
const SHOWER_CYCLE := 540.0 # Real seconds from one shower to the next: nine minutes.
const SHOWER_ON := 200.0 # Of which it falls for this long.
const SHOWER_UP := 0.16667 # Builds up in about six seconds...
const SHOWER_DOWN := 0.05 # ...and eases off in about twenty.
const WET_UP := 0.05 # Puddles gather within about twenty seconds of the rain...
const WET_DOWN := 0.00667 # ...and dry out over about two and a half minutes.
const SNOW_UP := 0.04 # Snow lies within about twenty-five seconds of the season...
const SNOW_DOWN := 0.01111 # ...and melts over about ninety seconds.
# First day of each season (0 = 1 January): rain from 1 Dec, sunny from 1 Mar,
# dry from 1 Jun, snow from 1 Sep.
const STARTS := [334.0, 59.0, 151.0, 243.0]
const SEASONS := ["rain", "sunny", "dry", "snow"]
const BLEND := 10.0 # Days either side of a change.
const HORIZON_DAY := Color(0.815, 0.785, 0.755)
const HORIZON_NIGHT := Color(0.22, 0.28, 0.42)
const LIGHT_DAY := Color(0.74, 0.71, 0.88)
const LIGHT_NIGHT := Color(0.44, 0.50, 0.70)
const SUN_NOON := Color(1.0, 0.84, 0.64)
const SUN_LOW := Color(1.0, 0.64, 0.42)

var player: Node3D
var rain_intensity := 0.0 # 0 dry, 1 falling. Only ever above 0 in the rain season.
var snow_falling := 0.0 # Likewise, in the snow season.
var wet := 0.0 # How much of the ground lies under puddles.
var snow_cover := 0.0 # How much of the ground is under snow.
var autumn := 0.0 # Dry season: leaves turn and fall.
var daylight := 1.0
var to_sun := Vector3(0.0, 1.0, 0.0)

var _env: Environment
var _sun: DirectionalLight3D
var _moon: DirectionalLight3D
var _materials: Array[ShaderMaterial] = []
var _minutes := START_HOUR * 60.0
var _clock := 0.0
var _shower := 0.0
var _debug_day := -1.0 # Set by the reviews only; below zero means the device's calendar.
var _forced_shower := -1 # Set by the reviews only; -1 means the clock decides.
var _snap := false
var _rain_fx: GPUParticles3D
var _leaf_fx: GPUParticles3D
var _snow_fx: GPUParticles3D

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
	_rain_fx = _particles(_quad(Vector2(0.035, 0.5), 0.45), 240, 0.75, Vector3(13.0, 1.5, 13.0), Vector2(13.0, 16.0), Vector3.ZERO, false, Color(0.80, 0.86, 0.96, 1.0))
	_leaf_fx = _particles(_quad(Vector2(0.16, 0.11), 0.95), 36, 9.0, Vector3(24.0, 3.0, 24.0), Vector2(0.3, 0.9), Vector3(0.0, -0.35, 0.0), true, Color(0.86, 0.52, 0.22, 1.0))
	_snow_fx = _particles(_quad(Vector2(0.10, 0.10), 0.90), 220, 7.0, Vector3(16.0, 3.0, 16.0), Vector2(0.2, 0.6), Vector3(0.0, -1.1, 0.0), true, Color(0.97, 0.98, 1.0, 1.0))

## Hands the world's own lights and sky to the clock. Called once by Diorama.
func setup(env: Environment, sun: DirectionalLight3D, sky: ShaderMaterial) -> void:
	_env = env
	_sun = sun
	track(sky)

## Every material that should take the weather: ground, sea, grass, leaves, sky.
func track(material: ShaderMaterial) -> void:
	if material != null and not _materials.has(material):
		_materials.append(material)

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

func _process(delta: float) -> void:
	_clock += delta
	_minutes = fposmod(_minutes + delta, DAY_MINUTES)
	var fast := _snap
	_snap = false
	var season: Dictionary = season_gains(season_day())
	var falling := fposmod(_clock, SHOWER_CYCLE) < SHOWER_ON
	if _forced_shower >= 0:
		falling = _forced_shower == 1
	_shower = _toward(_shower, 1.0 if falling else 0.0, delta, SHOWER_UP, SHOWER_DOWN, fast)
	rain_intensity = float(season.rain) * _shower
	snow_falling = float(season.snow) * _shower
	wet = _toward(wet, rain_intensity, delta, WET_UP, WET_DOWN, fast)
	snow_cover = _toward(snow_cover, float(season.snow), delta, SNOW_UP, SNOW_DOWN, fast)
	autumn = float(season.dry)
	var s := sin((_minutes / 60.0 - 6.0) / 24.0 * TAU)
	daylight = smoothstep(-0.12, 0.14, s)
	_light(s)
	_push()
	_show()

func _toward(value: float, target: float, delta: float, up: float, down: float, fast: bool) -> float:
	if fast:
		return target
	var rate := up if target > value else down
	return move_toward(value, target, delta * rate)

# The sun climbs to noon and sinks below the hills at night; the moon takes over.
func _light(s: float) -> void:
	var elevation := 18.0 + 30.0 * s
	var turn := Vector3(-elevation, SUN_YAW, 0.0)
	to_sun = Basis.from_euler(turn * PI / 180.0).z
	var warm := 1.0 - smoothstep(0.3, 0.9, s)
	if _sun != null:
		_sun.rotation_degrees = turn
		_sun.light_color = SUN_NOON.lerp(SUN_LOW, warm)
		_sun.light_energy = 1.32 * smoothstep(-0.05, 0.12, s)
	_moon.light_energy = 0.34 * (1.0 - daylight)
	if _env != null:
		_env.ambient_light_color = LIGHT_NIGHT.lerp(LIGHT_DAY, daylight)
		_env.ambient_light_energy = lerpf(0.60, 0.66, daylight)
		_env.fog_light_color = HORIZON_NIGHT.lerp(HORIZON_DAY, daylight)
		_env.fog_density = lerpf(0.0040, 0.0052, daylight)

func _push() -> void:
	var night := 1.0 - daylight
	for material in _materials:
		material.set_shader_parameter("wet", wet)
		material.set_shader_parameter("snow", snow_cover)
		material.set_shader_parameter("autumn", autumn)
		material.set_shader_parameter("night", night)
		material.set_shader_parameter("to_sun", to_sun)

func _show() -> void:
	var at := player.global_position if is_instance_valid(player) else Vector3.ZERO
	_rain_fx.global_position = at + Vector3(0.0, 8.0, 0.0)
	_leaf_fx.global_position = at + Vector3(0.0, 6.0, 0.0)
	_snow_fx.global_position = at + Vector3(0.0, 8.0, 0.0)
	_set_fx(_rain_fx, rain_intensity)
	_set_fx(_leaf_fx, autumn)
	_set_fx(_snow_fx, snow_falling)

func _set_fx(fx: GPUParticles3D, ratio: float) -> void:
	fx.amount_ratio = clampf(ratio, 0.0, 1.0)
	fx.emitting = ratio > 0.02
	fx.visible = ratio > 0.02

func _quad(size: Vector2, alpha: float) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = Color(1.0, 1.0, 1.0, alpha)
	mesh.material = mat
	return mesh

func _particles(mesh: QuadMesh, amount: int, life: float, extents: Vector3, speed: Vector2, gravity: Vector3, spin: bool, tint: Color) -> GPUParticles3D:
	var fx := GPUParticles3D.new()
	fx.top_level = true
	fx.amount = amount
	fx.lifetime = life
	fx.preprocess = life
	fx.visibility_aabb = AABB(Vector3(-40.0, -12.0, -40.0), Vector3(80.0, 40.0, 80.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3.DOWN
	pm.spread = 12.0
	pm.initial_velocity_min = speed.x
	pm.initial_velocity_max = speed.y
	pm.gravity = gravity
	pm.color = tint
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.1 if spin else 0.4
	pm.turbulence_noise_scale = 3.0
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.2
	if spin:
		pm.angle_min = 0.0
		pm.angle_max = 360.0
		pm.angular_velocity_min = -90.0
		pm.angular_velocity_max = 90.0
	else:
		pm.particle_flag_align_y = true
	fx.process_material = pm
	fx.draw_pass_1 = mesh
	fx.emitting = false
	fx.visible = false
	add_child(fx)
	return fx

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

## Day of the year with the time of day as a fraction, on the device's clock.
static func day_now() -> float:
	var t := Time.get_datetime_dict_from_system()
	var before := [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]
	return float(before[int(t.month) - 1]) + float(int(t.day) - 1) + (float(t.hour) + float(t.minute) / 60.0) / 24.0
