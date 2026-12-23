extends Node3D
## Layered ice impacts for the sword: contact flash, slivers, tumbling shards,
## ground shockwave, a short light and, for the finisher, crystals.
## Everything is created once and reused, so a combo never allocates or piles up.

const FLASH_TIME := 0.17
const WAVE_TIME := 0.38
const SPIKE_TIME := 0.75
const LIGHT_TIME := 0.14
const SMALL_SLOTS := 3
const SHADERS := "res://game/characters/"

class Impact:
	var flash: MeshInstance3D
	var wave: MeshInstance3D
	var slivers: CPUParticles3D
	var shards: CPUParticles3D
	var age := INF

var _small: Array[Impact] = []
var _large: Impact
var _next := 0
var _spikes: MeshInstance3D
var _spike_age := INF
var _light: OmniLight3D
var _light_age := INF
var _light_energy := 0.0
var _swing: CPUParticles3D
var _warm_frames := 3

func _ready() -> void:
	name = "SwordVfx"
	top_level = true
	global_transform = Transform3D.IDENTITY
	for i in SMALL_SLOTS:
		_small.append(_make_impact(14, 8))
	_large = _make_impact(30, 18)
	_spikes = _quad(_spike_mesh(), "ice_spikes.gdshader")
	_light = OmniLight3D.new()
	_light.light_color = Color(0.45, 0.86, 1.0)
	_light.omni_range = 4.5
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	_swing = _particles(26, 0.30, _sliver_mesh(0.011, 0.10))
	_swing.one_shot = false
	_swing.explosiveness = 0.0
	_swing.spread = 38.0
	_swing.initial_velocity_min = 0.6
	_swing.initial_velocity_max = 2.6
	_swing.gravity = Vector3(0.0, -3.0, 0.0)
	_swing.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX

## Follow the blade; slivers shed only while it is really cutting the air.
func follow_blade(tip: Vector3, grip: Vector3, velocity: Vector3, strength: float) -> void:
	var active := strength > 0.35
	if active:
		_swing.global_position = tip.lerp(grip, 0.28)
		var reach := (tip - grip).abs() * 0.28
		_swing.emission_box_extents = reach + Vector3.ONE * 0.03
		_swing.direction = velocity.normalized()
	if _swing.emitting != active:
		_swing.emitting = active

## power: 0 opener .. 1 finisher. `on_ground` draws the shockwave under the hit.
func impact(point: Vector3, cut: Vector3, power: float, contact: bool, ground_y: float, finisher: bool) -> void:
	var slot := _large
	if not finisher:
		slot = _small[_next]
		_next = (_next + 1) % SMALL_SLOTS
	var direction := cut.normalized() if cut.length_squared() > 0.01 else Vector3.FORWARD
	var strength := lerpf(0.75, 1.35, power) * (1.0 if contact else 0.72)
	slot.age = 0.0
	slot.flash.global_position = point
	_param(slot.flash, "cut", direction)
	_param(slot.flash, "size", (1.5 if finisher else 0.95) * strength)
	slot.wave.global_position = Vector3(point.x, ground_y + 0.045, point.z)
	slot.wave.scale = Vector3.ONE * (2.5 if finisher else 1.25) * strength
	_param(slot.wave, "seed", fmod(point.x * 7.3 + point.z * 3.1, 50.0))
	slot.wave.visible = contact or finisher or point.y - ground_y < 0.55
	slot.flash.visible = true
	for burst in [slot.slivers, slot.shards]:
		burst.global_position = Vector3(point.x, maxf(point.y, ground_y + 0.08), point.z)
		burst.direction = (direction + Vector3.UP * (0.75 if burst == slot.shards else 0.35)).normalized()
		burst.speed_scale = 1.0
		burst.restart()
		burst.emitting = true
	slot.slivers.initial_velocity_max = 7.5 * strength
	slot.shards.initial_velocity_max = 4.6 * strength
	_light.global_position = point + Vector3.UP * 0.25
	_light_energy = 2.6 * strength
	_light_age = 0.0
	if finisher:
		_spike_age = 0.0
		_spikes.global_position = Vector3(point.x, ground_y, point.z)
		_spikes.rotation.y = atan2(direction.x, direction.z)

func clear() -> void:
	_swing.emitting = false

func is_idle() -> bool:
	for slot in _small + [_large]:
		if slot.age < WAVE_TIME:
			return false
	return _spike_age >= SPIKE_TIME and not _light.visible

func _process(delta: float) -> void:
	if _warm_frames > 0:
		_warm_up()
		return
	for slot in _small + [_large]:
		if slot.age > WAVE_TIME:
			continue
		slot.age += delta
		slot.flash.visible = slot.age < FLASH_TIME
		_param(slot.flash, "progress", clampf(slot.age / FLASH_TIME, 0.0, 1.0))
		_param(slot.wave, "progress", clampf(slot.age / WAVE_TIME, 0.0, 1.0))
		if slot.age >= WAVE_TIME:
			slot.wave.visible = false
	if _spike_age < SPIKE_TIME:
		_spike_age += delta
		_spikes.visible = _spike_age < SPIKE_TIME
		_param(_spikes, "progress", clampf(_spike_age / SPIKE_TIME, 0.0, 1.0))
	if _light_age < LIGHT_TIME:
		_light_age += delta
		_light.visible = _light_age < LIGHT_TIME
		_light.light_energy = _light_energy * (1.0 - _light_age / LIGHT_TIME)

# Draw every layer once under the opening curtain. Phones compile a shader on
# first sight, which would otherwise freeze the very first hit.
func _warm_up() -> void:
	var camera := get_viewport().get_camera_3d()
	_warm_frames -= 1
	var show := _warm_frames > 0 and camera != null
	for slot in _small + [_large]:
		for node in [slot.flash, slot.wave]:
			node.visible = show
			if show:
				node.global_position = camera.global_position - camera.global_basis.z * 3.0
		if show and slot == _small[0]:
			for burst in [slot.slivers, slot.shards]:
				burst.global_position = camera.global_position - camera.global_basis.z * 3.0
				burst.emitting = true
	_spikes.visible = show
	_light.visible = show
	_light.light_energy = 0.01
	if show:
		_spikes.global_position = camera.global_position - camera.global_basis.z * 3.0
		_param(_spikes, "progress", 0.5)

func _param(node: MeshInstance3D, parameter: String, value: Variant) -> void:
	(node.material_override as ShaderMaterial).set_shader_parameter(parameter, value)

func _make_impact(sliver_count: int, shard_count: int) -> Impact:
	var slot := Impact.new()
	var card := QuadMesh.new()
	card.size = Vector2(2.0, 2.0)
	slot.flash = _quad(card, "ice_flash.gdshader")
	var plate := PlaneMesh.new()
	plate.size = Vector2(2.0, 2.0)
	slot.wave = _quad(plate, "ice_shockwave.gdshader")
	slot.slivers = _particles(sliver_count, 0.32, _sliver_mesh(0.013, 0.17))
	slot.slivers.spread = 62.0
	slot.slivers.initial_velocity_min = 2.4
	slot.slivers.initial_velocity_max = 7.5
	slot.slivers.damping_min = 4.0
	slot.slivers.damping_max = 7.0
	slot.slivers.gravity = Vector3(0.0, -5.0, 0.0)
	slot.shards = _particles(shard_count, 0.62, _shard_mesh())
	slot.shards.particle_flag_align_y = false
	slot.shards.particle_flag_rotate_y = true
	slot.shards.angle_max = 360.0
	slot.shards.angular_velocity_min = -720.0
	slot.shards.angular_velocity_max = 720.0
	slot.shards.spread = 55.0
	slot.shards.initial_velocity_min = 1.6
	slot.shards.initial_velocity_max = 4.6
	slot.shards.gravity = Vector3(0.0, -11.0, 0.0)
	return slot

func _quad(mesh: Mesh, shader: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = load(SHADERS + shader)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node

func _particles(count: int, lifetime: float, mesh: Mesh) -> CPUParticles3D:
	var node := CPUParticles3D.new()
	node.emitting = false
	node.one_shot = true
	node.explosiveness = 1.0
	node.amount = count
	node.lifetime = lifetime
	node.local_coords = false
	node.particle_flag_align_y = true
	node.scale_amount_min = 0.45
	node.scale_amount_max = 1.15
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.55, 0.8))
	shrink.add_point(Vector2(1.0, 0.0))
	node.scale_amount_curve = shrink
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _sliver_mesh(width: float, length: float) -> Mesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(0.62, 0.95, 1.0)
	return _crystal(width, length, 3, material)

func _shard_mesh() -> Mesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	return _crystal(0.035, 0.13, 4, material)

# Pointed at both ends, flat facets with alternating tones.
func _crystal(radius: float, length: float, sides: int, material: Material) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tones := [Color(1.0, 1.0, 1.0), Color(0.30, 0.80, 1.0), Color(0.72, 0.96, 1.0), Color(0.12, 0.58, 1.0)]
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := Vector3(cos(a) * radius, length * 0.08, sin(a) * radius)
		var q := Vector3(cos(b) * radius, length * 0.08, sin(b) * radius)
		for end in [Vector3(0.0, length * 0.5, 0.0), Vector3(0.0, -length * 0.5, 0.0)]:
			tool.set_color(tones[(i + (1 if end.y < 0.0 else 0)) % tones.size()])
			tool.add_vertex(end)
			tool.add_vertex(p if end.y > 0.0 else q)
			tool.add_vertex(q if end.y > 0.0 else p)
	tool.set_material(material)
	return tool.commit()

# Nine crystals leaning outward, merged into one mesh.
func _spike_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	for n in 9:
		var angle := TAU * n / 9.0 + rng.randf_range(-0.2, 0.2)
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var distance := rng.randf_range(0.30, 1.05)
		var tall := rng.randf_range(0.45, 0.95) * (1.15 - distance * 0.35)
		var radius := rng.randf_range(0.07, 0.12)
		var base := outward * distance
		var top := base + outward * tall * 0.42 + Vector3.UP * tall
		for i in 5:
			var a := TAU * i / 5.0
			var b := TAU * (i + 1) / 5.0
			tool.set_color(Color(distance, [0.95, 0.25, 0.65, 0.1, 0.5][i], 0.0))
			tool.set_uv(Vector2(0.0, 1.0))
			tool.add_vertex(top)
			tool.set_uv(Vector2.ZERO)
			tool.add_vertex(base + Vector3(cos(a), 0.0, sin(a)) * radius)
			tool.add_vertex(base + Vector3(cos(b), 0.0, sin(b)) * radius)
	return tool.commit()
