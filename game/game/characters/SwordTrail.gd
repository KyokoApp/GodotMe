extends MeshInstance3D
## Thin ice ribbon drawn behind the sword's outer edge. The geometry is built
## from the real animated blade positions, so it always follows the swing.
const LIFETIME := 0.15
const SUBDIVISIONS := 6
const MIN_SPEED := 5.0
const FULL_SPEED := 14.0
const SHADER := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	// UV.y: 0 at the outer edge, 1 toward the hilt. UV.x: 0 fresh, 1 old.
	float edge = exp(-UV.y * 14.0);
	float sheet = pow(1.0 - UV.y, 2.0) * 0.30;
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
func sample(tip: Vector3, inner: Vector3, origin: Vector3, active: bool, delta: float) -> void:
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
		_samples.append({"tip": tip, "inner": inner, "age": 0.0, "strength": strength})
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
	_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var last := _samples.size() - 1
	for i in last:
		var p0: Dictionary = _samples[maxi(i - 1, 0)]
		var p1: Dictionary = _samples[i]
		var p2: Dictionary = _samples[i + 1]
		var p3: Dictionary = _samples[mini(i + 2, last)]
		for step in SUBDIVISIONS + (1 if i == last - 1 else 0):
			var t := float(step) / SUBDIVISIONS
			var tip: Vector3 = (p1.tip as Vector3).cubic_interpolate(p2.tip, p0.tip, p3.tip, t)
			var inner: Vector3 = (p1.inner as Vector3).cubic_interpolate(p2.inner, p0.inner, p3.inner, t)
			var age := clampf(lerpf(p1.age, p2.age, t) / LIFETIME, 0.0, 1.0)
			# The ribbon also narrows with age, leaving a pointed tail.
			inner = tip.lerp(inner, 1.0 - age * 0.75)
			var tint := Color(1.0, 1.0, 1.0, lerpf(p1.strength, p2.strength, t))
			_surface.surface_set_color(tint)
			_surface.surface_set_uv(Vector2(age, 0.0))
			_surface.surface_add_vertex(tip)
			_surface.surface_set_color(tint)
			_surface.surface_set_uv(Vector2(age, 1.0))
			_surface.surface_add_vertex(inner)
	_surface.surface_end()
