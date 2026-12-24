extends MeshInstance3D
## Wide, bright ice ribbon drawn behind the sword's whole blade. The geometry is
## built from the real animated blade positions, so it always follows the swing.
const LIFETIME := 0.26
const EDGE_WIDTH := 0.026
const RIBBON := 0.88 # Share of the blade, from the tip inward.
const SUBDIVISIONS := 6
const MIN_SPEED := 5.0
const FULL_SPEED := 14.0
const SHADER := preload("res://game/characters/sword_trail.gdshader")
# How far the glow runs past the steel, per unit of power.
const OVERREACH := 0.24

# 0 for the opener .. 1 for the finisher: a wider sheet and a longer reach.
var power := 0.0
# 1 for a plain steel slash, 0 for ice.
var steel := 0.0
var swing_velocity := Vector3.ZERO
var strength := 0.0
var _travel := 0.0
var _samples: Array[Dictionary] = []
var _last_local := Vector3.INF
var _surface := ImmediateMesh.new()

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.render_priority = 1
	mesh = _surface
	material_override = material

## Call once per animation tick. `origin` removes body travel from blade speed.
func sample(tip: Vector3, grip: Vector3, origin: Vector3, active: bool, delta: float) -> void:
	for item in _samples:
		item.age += delta
	while not _samples.is_empty() and _samples[0].age >= LIFETIME:
		_samples.pop_front()
	var local := tip - origin
	var speed := local.distance_to(_last_local) / delta if _last_local.is_finite() and delta > 0.0 else 0.0
	if _last_local.is_finite() and delta > 0.0:
		swing_velocity = (local - _last_local) / delta
	_travel += speed * delta
	_last_local = local
	strength = smoothstep(MIN_SPEED, FULL_SPEED, speed) if active else 0.0
	# Keep a transparent sample beside each visible run so both ends taper off.
	if strength > 0.0 or not _samples.is_empty():
		_samples.append({"grip": grip, "blade": tip - grip, "age": 0.0, "strength": strength, "travel": _travel})
	_rebuild()

func clear() -> void:
	_samples.clear()
	_last_local = Vector3.INF
	strength = 0.0
	_surface.clear_surfaces()

func is_drawing() -> bool:
	return _surface.get_surface_count() > 0

func _rebuild() -> void:
	_surface.clear_surfaces()
	(material_override as ShaderMaterial).set_shader_parameter("steel", steel)
	var visible_run := false
	for item in _samples:
		visible_run = visible_run or item.strength > 0.0
	if _samples.size() < 2 or not visible_run:
		return
	# Interpolate the blade around the hand so fast swings stay round arcs.
	var tips := PackedVector3Array()
	var inners := PackedVector3Array()
	var ages := PackedFloat32Array()
	var tints := PackedColorArray()
	var lengths := PackedFloat32Array()
	var halo_tips := PackedVector3Array()
	var halo_inners := PackedVector3Array()
	var reach_scale := 1.0 + OVERREACH * lerpf(0.4, 1.6, power)
	var ribbon := RIBBON * lerpf(0.82, 1.0, power)
	var last := _samples.size() - 1
	# The clips are keyed at 30 fps: soften the corner at every key.
	var points := _samples.duplicate()
	for i in range(1, last):
		var smoothed: Dictionary = _samples[i].duplicate()
		for part in ["grip", "blade"]:
			smoothed[part] = (_samples[i - 1][part] + _samples[i][part] * 2.0 + _samples[i + 1][part]) * 0.25
		points[i] = smoothed
	for i in last:
		var p0: Dictionary = points[maxi(i - 1, 0)]
		var p1: Dictionary = points[i]
		var p2: Dictionary = points[i + 1]
		var p3: Dictionary = points[mini(i + 2, last)]
		for step in SUBDIVISIONS + (1 if i == last - 1 else 0):
			var t := float(step) / SUBDIVISIONS
			var grip: Vector3 = (p1.grip as Vector3).cubic_interpolate(p2.grip, p0.grip, p3.grip, t)
			var blade: Vector3 = (p1.blade as Vector3).cubic_interpolate(p2.blade, p0.blade, p3.blade, t)
			var reach := lerpf((p1.blade as Vector3).length(), (p2.blade as Vector3).length(), t)
			blade = blade.normalized() * reach
			var age := clampf(lerpf(p1.age, p2.age, t) / LIFETIME, 0.0, 1.0)
			tips.append(grip + blade * reach_scale)
			# The ribbon narrows with age, leaving a pointed tail.
			inners.append(grip + blade * (reach_scale - ribbon * (1.0 - age * age * 0.85)))
			halo_tips.append(grip + blade * (reach_scale + 0.22 * (1.0 - age)))
			halo_inners.append(grip + blade * (reach_scale - 0.42 * (1.0 - age * 0.5)))
			lengths.append(lerpf(p1.travel, p2.travel, t))
			ages.append(age)
			tints.append(Color(1.0, 1.0, 1.0, lerpf(p1.strength, p2.strength, t)))
	_strip(halo_tips, halo_inners, ages, tints, lengths, 2.0)
	_strip(tips, inners, ages, tints, lengths, 0.0)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in tips.size():
		var along := tips[mini(i + 1, tips.size() - 1)] - tips[maxi(i - 1, 0)]
		var side := along.cross(camera.global_position - tips[i]).normalized() * EDGE_WIDTH * lerpf(0.8, 1.5, power) * (1.0 - ages[i] * 0.7)
		left.append(tips[i] - side)
		right.append(tips[i] + side)
	_strip(left, right, ages, tints, lengths, 1.0)

func _strip(a: PackedVector3Array, b: PackedVector3Array, ages: PackedFloat32Array, tints: PackedColorArray, lengths: PackedFloat32Array, layer: float) -> void:
	_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in a.size():
		for edge in 2:
			_surface.surface_set_color(tints[i])
			_surface.surface_set_uv(Vector2(ages[i], edge))
			_surface.surface_set_uv2(Vector2(layer, lengths[i]))
			_surface.surface_add_vertex(b[i] if edge == 1 else a[i])
	_surface.surface_end()
