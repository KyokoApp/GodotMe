extends MeshInstance3D
## Thin ice ribbon drawn behind the sword's outer edge. The geometry is built
## from the real animated blade positions, so it always follows the swing.
const LIFETIME := 0.12
const EDGE_WIDTH := 0.016
const RIBBON := 0.28 # Share of the blade, from the tip inward.
const SUBDIVISIONS := 6
const MIN_SPEED := 5.0
const FULL_SPEED := 14.0
const SHADER := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	// UV.y: 0 at the outer edge, 1 toward the hilt. UV.x: 0 fresh, 1 old.
	// UV2.x marks the camera-facing edge line, which keeps a vertical chop
	// readable when the ribbon itself is seen exactly side-on.
	float line = pow(1.0 - abs(UV.y * 2.0 - 1.0), 1.4);
	float edge = mix(exp(-UV.y * 14.0), line, UV2.x);
	float sheet = pow(1.0 - UV.y, 1.6) * 0.42 * (1.0 - UV2.x);
	float fade = pow(1.0 - UV.x, 1.6) * COLOR.a;
	ALBEDO = mix(vec3(0.16, 0.58, 1.0), vec3(0.80, 0.97, 1.0), edge);
	ALPHA = clamp((edge * 0.85 + sheet) * fade, 0.0, 1.0);
}
"

var _samples: Array[Dictionary] = []
var _last_local := Vector3.INF
var _surface := ImmediateMesh.new()

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader := Shader.new()
	shader.code = SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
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
	_last_local = local
	var strength := smoothstep(MIN_SPEED, FULL_SPEED, speed) if active else 0.0
	# Keep a transparent sample beside each visible run so both ends taper off.
	if strength > 0.0 or not _samples.is_empty():
		_samples.append({"grip": grip, "blade": tip - grip, "age": 0.0, "strength": strength})
	_rebuild()

func clear() -> void:
	_samples.clear()
	_last_local = Vector3.INF
	_surface.clear_surfaces()

func is_drawing() -> bool:
	return _surface.get_surface_count() > 0

func _rebuild() -> void:
	_surface.clear_surfaces()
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
	var last := _samples.size() - 1
	for i in last:
		var p0: Dictionary = _samples[maxi(i - 1, 0)]
		var p1: Dictionary = _samples[i]
		var p2: Dictionary = _samples[i + 1]
		var p3: Dictionary = _samples[mini(i + 2, last)]
		for step in SUBDIVISIONS + (1 if i == last - 1 else 0):
			var t := float(step) / SUBDIVISIONS
			var grip: Vector3 = (p1.grip as Vector3).cubic_interpolate(p2.grip, p0.grip, p3.grip, t)
			var blade: Vector3 = (p1.blade as Vector3).cubic_interpolate(p2.blade, p0.blade, p3.blade, t)
			var reach := lerpf((p1.blade as Vector3).length(), (p2.blade as Vector3).length(), t)
			blade = blade.normalized() * reach
			var age := clampf(lerpf(p1.age, p2.age, t) / LIFETIME, 0.0, 1.0)
			tips.append(grip + blade)
			# The ribbon narrows with age, leaving a pointed tail.
			inners.append(grip + blade * (1.0 - RIBBON * (1.0 - age * 0.8)))
			ages.append(age)
			tints.append(Color(1.0, 1.0, 1.0, lerpf(p1.strength, p2.strength, t)))
	_strip(tips, inners, ages, tints, 0.0)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in tips.size():
		var along := tips[mini(i + 1, tips.size() - 1)] - tips[maxi(i - 1, 0)]
		var side := along.cross(camera.global_position - tips[i]).normalized() * EDGE_WIDTH * (1.0 - ages[i] * 0.7)
		left.append(tips[i] - side)
		right.append(tips[i] + side)
	_strip(left, right, ages, tints, 1.0)

func _strip(a: PackedVector3Array, b: PackedVector3Array, ages: PackedFloat32Array, tints: PackedColorArray, line: float) -> void:
	_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in a.size():
		for edge in 2:
			_surface.surface_set_color(tints[i])
			_surface.surface_set_uv(Vector2(ages[i], edge))
			_surface.surface_set_uv2(Vector2(line, 0.0))
			_surface.surface_add_vertex(b[i] if edge == 1 else a[i])
	_surface.surface_end()
