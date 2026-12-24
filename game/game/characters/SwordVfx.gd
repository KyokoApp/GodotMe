extends Node3D
## Layered ice impacts for the sword: contact flash with a feathered frost burst,
## slivers, tumbling shards, ground shockwave, a short light and, for the
## finisher, crystals in cold mist that shatter. ULT adds size and a light column.
## Everything is created once and reused, so a combo never allocates or piles up.

signal shattered

const FLASH_TIME := 0.34
const WAVE_TIME := 0.38
const SPIKE_TIME := 0.85
const GRAND_TIME := 1.25
const SHATTER_AT := 0.56 # Share of the crystals' life; the same number as in ice_spikes.gdshader.
const BEAM_TIME := 0.42
const LIGHT_TIME := 0.14
const FLOOR_TIME := 1.7
const ARC_TIME := 0.30
const ARC_FLIGHT := 3.4 # Metres.
const ARC_SLOTS := 4
const ROW_LIFE := 1.45 # Of the last crystal; the same as in ice_row.gdshader.
const ROW_FANS := [0.0, 0.24, -0.24] # Radians.
const ROW_COUNT := 17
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
var _spike_time := SPIKE_TIME
var _mist: MeshInstance3D
var _beam: MeshInstance3D
var _beam_age := INF
var _light: OmniLight3D
var _light_age := INF
var _light_energy := 0.0
var _light_time := LIGHT_TIME
var _floor: MeshInstance3D
var _floor_age := INF
var _arcs: Array[MeshInstance3D] = []
var _arc_ages: Array[float] = []
var _arc_from: Array[Vector3] = []
var _arc_way: Array[Vector3] = []
var _next_arc := 0
var _rows: MultiMeshInstance3D
var _row_age := INF
var _row_end := 0.0
var _row_reach := 0.0
var _row_speed := 1.0
var _row_from := Vector3.ZERO
var _row_way := Vector3.FORWARD
var _row_dust: CPUParticles3D
var _swing: CPUParticles3D
var _warm_frames := 3
var _samples: Node3D

func _ready() -> void:
	name = "SwordVfx"
	top_level = true
	global_transform = Transform3D.IDENTITY
	for i in SMALL_SLOTS:
		_small.append(_make_impact(14, 8))
	_large = _make_impact(30, 18)
	_spikes = _quad(_spike_mesh(), "ice_spikes.gdshader")
	var card := QuadMesh.new()
	card.size = Vector2(4.4, 1.5)
	card.center_offset.y = 0.70
	_mist = _quad(card, "ice_mist.gdshader")
	var column := QuadMesh.new()
	column.size = Vector2(1.0, 5.2)
	column.center_offset.y = 2.6
	_beam = _quad(column, "ice_beam.gdshader")
	var plate := PlaneMesh.new()
	plate.size = Vector2(2.0, 2.0)
	_floor = _quad(plate, "ice_floor.gdshader")
	for i in ARC_SLOTS:
		_arcs.append(_quad(plate, "ice_arc.gdshader"))
		_arc_ages.append(INF)
		_arc_from.append(Vector3.ZERO)
		_arc_way.append(Vector3.FORWARD)
	_make_rows()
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
func impact(point: Vector3, cut: Vector3, power: float, contact: bool, ground_y: float, finisher: bool, grand := false) -> void:
	var slot := _large
	if not finisher:
		slot = _small[_next]
		_next = (_next + 1) % SMALL_SLOTS
	var direction := cut.normalized() if cut.length_squared() > 0.01 else Vector3.FORWARD
	var strength := lerpf(0.75, 1.35, power) * (1.0 if contact else 0.72)
	slot.age = 0.0
	slot.flash.global_position = point
	_param(slot.flash, "cut", direction)
	_param(slot.flash, "size", (2.0 if finisher else 1.45) * strength)
	_param(slot.flash, "burst", 1.0 if contact else 0.0)
	_param(slot.flash, "seed", fmod(absf(point.x * 5.1 + point.z * 8.7) + _next * 3.7, 40.0))
	_param(slot.flash, "progress", 0.0)
	slot.wave.global_position = Vector3(point.x, ground_y + 0.045, point.z)
	slot.wave.scale = Vector3.ONE * (5.6 if grand else 2.5 if finisher else 1.25) * strength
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
	_light_time = 0.45 if grand else LIGHT_TIME
	if finisher:
		_spike_age = 0.0
		_spike_time = GRAND_TIME if grand else SPIKE_TIME
		var size := 1.75 if grand else 1.0
		_spikes.scale = Vector3.ONE * size
		_param(_spikes, "progress", 0.0)
		_mist.global_position = _spikes_at(point, ground_y)
		_param(_mist, "size", size)
		_param(_mist, "progress", 0.0)
		if grand:
			_beam_age = 0.0
			_beam.global_position = _spikes_at(point, ground_y)
		_spikes.global_position = _spikes_at(point, ground_y)
		_spikes.rotation.y = atan2(direction.x, direction.z)

## Two blades meet: the large star with its shards, and a wide ring on the ground.
func clash(point: Vector3, cut: Vector3, ground_y: float) -> void:
	_burst_with(_large, point, cut, 1.75, ground_y, 3.0)
	_light_energy = 4.0

## The ground freezes around a planted sword and lights up blue.
func freeze(at: Vector3, radius: float) -> void:
	_floor_age = 0.0
	_floor.global_position = at + Vector3.UP * 0.055
	_floor.scale = Vector3(radius, 1.0, radius)
	_param(_floor, "metres", radius)
	_param(_floor, "seed", fmod(absf(at.x * 3.1 + at.z * 1.7), 20.0))
	_param(_floor, "progress", 0.0)
	_light.global_position = at + Vector3.UP * 0.6
	_light_energy = 4.5
	_light_time = 0.6
	_light_age = 0.0

## A crescent of ice leaves the blade. `roll` tilts it: 0 lies flat, a quarter turn
## stands upright.
func arc(at: Vector3, way: Vector3, roll: float, size: float) -> void:
	var node := _arcs[_next_arc]
	_arc_ages[_next_arc] = 0.0
	_arc_from[_next_arc] = at
	_arc_way[_next_arc] = way
	_next_arc = (_next_arc + 1) % ARC_SLOTS
	var side := Vector3.UP.cross(way).normalized().rotated(way, roll)
	node.global_transform = Transform3D(Basis(side * size, way.cross(side) * size, way * size), at)
	_param(node, "seed", randf() * 20.0)
	_param(node, "progress", 0.0)

## Three rows of crystals run away from `from`, `length` metres far. `world` knows the
## height of the ground, if it is not flat.
func row(from: Vector3, way: Vector3, length: float, speed: float, world: Node) -> void:
	var uneven := world != null and world.has_method("ground_at")
	var field := _rows.multimesh
	var index := 0
	for fan in ROW_FANS.size():
		var along := way.rotated(Vector3.UP, ROW_FANS[fan])
		var side := along.cross(Vector3.UP)
		var reach := length * (1.0 if fan == 0 else 0.72)
		for i in ROW_COUNT:
			var share := (i + 1.0) / ROW_COUNT
			var far := lerpf(0.7, reach, share)
			var at := from + along * far + side * randf_range(-0.28, 0.28)
			at.y = float(world.call("ground_at", Vector2(at.x, at.z))) if uneven else from.y
			# Grows along the way, the tallest just before the end.
			var tall := lerpf(0.75, 2.1 if fan == 0 else 1.35, sin(minf(share * 1.1, 1.0) * PI * 0.5)) * randf_range(0.78, 1.18)
			var thick := tall * randf_range(0.75, 1.0)
			var lean := along * randf_range(0.18, 0.42) + side * randf_range(-0.28, 0.28)
			var turn := Basis(Vector3.UP, randf() * TAU)
			var basis := Basis(turn.x * thick, (Vector3.UP + lean) * tall, turn.z * thick)
			field.set_instance_transform(index, Transform3D(basis, at - Vector3.UP * 0.08))
			field.set_instance_custom_data(index, Color(far / speed, randf(), 0.0, 0.0))
			index += 1
	_rows.custom_aabb = AABB(from - Vector3.ONE * (length + 2.0), Vector3.ONE * (length + 2.0) * 2.0)
	_row_age = 0.0
	_row_end = length / speed + ROW_LIFE
	_row_reach = length
	_row_speed = speed
	_row_from = from
	_row_way = way
	_param(_rows, "age", 0.0)
	_row_dust.direction = (way + Vector3.UP * 1.3).normalized()
	freeze(from, 5.0)

## Frost racing outward from her feet: a blow was dodged at the last moment.
func ring(feet: Vector3) -> void:
	_burst_with(_large, feet + Vector3.UP * 0.6, Vector3.UP, 1.5, feet.y, 4.4)

func _burst_with(slot: Impact, point: Vector3, cut: Vector3, size: float, ground_y: float, wave: float) -> void:
	var kept := _next
	var small := _small[_next]
	_small[_next] = slot
	impact(point, cut, 1.0, true, ground_y, false)
	_small[kept] = small
	_param(slot.flash, "size", size)
	slot.wave.scale = Vector3.ONE * wave

func _spikes_at(point: Vector3, ground_y: float) -> Vector3:
	return Vector3(point.x, ground_y, point.z)

func clear() -> void:
	_swing.emitting = false

func is_idle() -> bool:
	for slot in _small + [_large]:
		if slot.age < WAVE_TIME:
			return false
	return _spike_age >= _spike_time and _beam_age >= BEAM_TIME and _row_age >= _row_end and _floor_age >= FLOOR_TIME and not _light.visible

func _process(delta: float) -> void:
	if _warm_frames > 0:
		_warm_up()
		return
	delta /= Engine.time_scale # Her effects keep her own pace; only the shards hang.
	for slot in _small + [_large]:
		if slot.age > WAVE_TIME:
			continue
		slot.age += delta
		slot.flash.visible = slot.age < FLASH_TIME
		_param(slot.flash, "progress", clampf(slot.age / FLASH_TIME, 0.0, 1.0))
		_param(slot.wave, "progress", clampf(slot.age / WAVE_TIME, 0.0, 1.0))
		if slot.age >= WAVE_TIME:
			slot.wave.visible = false
	if _spike_age < _spike_time:
		var before := _spike_age / _spike_time
		_spike_age += delta
		var progress := clampf(_spike_age / _spike_time, 0.0, 1.0)
		_spikes.visible = progress < 1.0
		_mist.visible = progress < 1.0
		_param(_spikes, "progress", progress)
		_param(_mist, "progress", progress)
		if before < SHATTER_AT and progress >= SHATTER_AT and _spike_time == GRAND_TIME:
			shattered.emit()
	if _beam_age < BEAM_TIME:
		_beam_age += delta
		_beam.visible = _beam_age < BEAM_TIME
		_param(_beam, "progress", clampf(_beam_age / BEAM_TIME, 0.0, 1.0))
	if _floor_age < FLOOR_TIME:
		_floor_age += delta
		_floor.visible = _floor_age < FLOOR_TIME
		_param(_floor, "progress", clampf(_floor_age / FLOOR_TIME, 0.0, 1.0))
	for i in ARC_SLOTS:
		if _arc_ages[i] >= ARC_TIME:
			continue
		_arc_ages[i] += delta
		var share := clampf(_arc_ages[i] / ARC_TIME, 0.0, 1.0)
		_arcs[i].visible = share < 1.0
		_arcs[i].global_position = _arc_from[i] + _arc_way[i] * ARC_FLIGHT * (1.0 - pow(1.0 - share, 2.0))
		_param(_arcs[i], "progress", share)
	if _row_age < _row_end:
		_row_age += delta
		_rows.visible = _row_age < _row_end
		_param(_rows, "age", _row_age)
		var running := _row_age * _row_speed < _row_reach
		if running:
			_row_dust.global_position = _row_from + _row_way * _row_age * _row_speed + Vector3.UP * 0.2
		if _row_dust.emitting != running:
			_row_dust.emitting = running
	if _light_age < _light_time:
		_light_age += delta
		_light.visible = _light_age < _light_time
		_light.light_energy = _light_energy * (1.0 - _light_age / _light_time)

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
	for node in [_spikes, _mist, _beam, _floor, _arcs[0], _rows]:
		node.visible = show
	_light.visible = show
	_light.light_energy = 0.01
	# A lit object needs another version of its shader. Reach everything now, or
	# the ground, the grass and the enemy compile theirs during the first hit.
	_light.omni_range = 60.0 if show else 4.5
	if show and _samples == null:
		_show_samples(camera)
	elif not show and _samples != null:
		_samples.queue_free()
		_samples = null
	if show:
		_light.global_position = camera.global_position
		for node in [_spikes, _mist, _beam, _floor, _arcs[0]]:
			node.global_position = camera.global_position - camera.global_basis.z * 3.0
			_param(node, "progress", 0.5)
		_rows.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.02), camera.global_position - camera.global_basis.z * 3.0))
		_rows.multimesh.set_instance_custom_data(0, Color(0.0, 0.5, 0.0, 0.0))
		_param(_rows, "age", 0.4)
	else:
		_param(_rows, "age", 9.0)

# A speck of every material in the world, also of what is hidden or off screen.
func _show_samples(camera: Camera3D) -> void:
	_samples = Node3D.new()
	add_child(_samples)
	_samples.global_position = camera.global_position - camera.global_basis.z * 3.0
	var seen := {}
	for node: GeometryInstance3D in get_parent().find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = node.get("multimesh").mesh if node is MultiMeshInstance3D and node.multimesh != null else node.get("mesh") as Mesh
		var many := node is MultiMeshInstance3D or node is CPUParticles3D
		var materials: Array[Material] = [node.material_override]
		if mesh != null:
			for surface in mesh.get_surface_count():
				materials.append(mesh.surface_get_material(surface))
				if node is MeshInstance3D and surface < node.get_surface_override_material_count():
					materials.append(node.get_surface_override_material(surface))
		for material in materials:
			var key := [material.shader if material is ShaderMaterial else material, many]
			if material == null or seen.has(key):
				continue
			seen[key] = true
			_samples.add_child(_sample(material, many))

func _sample(material: Material, many: bool) -> GeometryInstance3D:
	var speck := QuadMesh.new()
	speck.size = Vector2.ONE * 0.01
	var node: GeometryInstance3D
	if many:
		var field := MultiMesh.new()
		field.transform_format = MultiMesh.TRANSFORM_3D
		field.mesh = speck
		field.instance_count = 1
		field.set_instance_transform(0, Transform3D.IDENTITY)
		node = MultiMeshInstance3D.new()
		node.multimesh = field
	else:
		node = MeshInstance3D.new()
		node.mesh = speck
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _param(node: GeometryInstance3D, parameter: String, value: Variant) -> void:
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

func _make_rows() -> void:
	var field := MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.use_custom_data = true
	field.mesh = _cluster_mesh()
	field.instance_count = ROW_FANS.size() * ROW_COUNT
	for i in field.instance_count:
		field.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3.ZERO))
	_rows = MultiMeshInstance3D.new()
	_rows.name = "IceRows"
	_rows.multimesh = field
	var material := ShaderMaterial.new()
	material.shader = load(SHADERS + "ice_row.gdshader")
	_rows.material_override = material
	_rows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rows.custom_aabb = AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)
	_rows.visible = false
	add_child(_rows)
	_row_dust = _particles(40, 0.55, _shard_mesh())
	_row_dust.one_shot = false
	_row_dust.explosiveness = 0.0
	_row_dust.particle_flag_align_y = false
	_row_dust.particle_flag_rotate_y = true
	_row_dust.angle_max = 360.0
	_row_dust.spread = 50.0
	_row_dust.initial_velocity_min = 2.0
	_row_dust.initial_velocity_max = 6.0
	_row_dust.gravity = Vector3(0.0, -12.0, 0.0)
	_row_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_row_dust.emission_box_extents = Vector3(1.4, 0.1, 1.4)

# One tall, sharp crystal of height 1 with two smaller ones leaning off its foot.
func _cluster_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tones := [0.95, 0.15, 0.60, 0.05, 0.45]
	for spike: Array in [[Vector3.ZERO, Vector3(0.0, 1.0, 0.0), 0.125], [Vector3(0.12, 0.0, 0.05), Vector3(0.42, 0.52, 0.12), 0.075], [Vector3(-0.10, 0.0, -0.06), Vector3(-0.34, 0.40, -0.16), 0.065]]:
		var base: Vector3 = spike[0]
		var top: Vector3 = spike[1]
		var waist := base.lerp(top, 0.52)
		for i in 5:
			var a := Vector3(cos(TAU * i / 5.0), 0.0, sin(TAU * i / 5.0)) * float(spike[2])
			var b := Vector3(cos(TAU * (i + 1) / 5.0), 0.0, sin(TAU * (i + 1) / 5.0)) * float(spike[2])
			for corner: Array in [[waist + a, 0.0, 0.52], [base + a * 0.8, 0.0, 0.0], [base + b * 0.8, 1.0, 0.0], [waist + a, 0.0, 0.52], [base + b * 0.8, 1.0, 0.0], [waist + b, 1.0, 0.52], [top, 0.5, 1.0], [waist + a, 0.0, 0.52], [waist + b, 1.0, 0.52]]:
				tool.set_uv(Vector2(corner[1], corner[2]))
				tool.set_uv2(Vector2(tones[i], 0.0))
				tool.add_vertex(corner[0])
	return tool.commit()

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

# A crown of leaning crystals merged into one mesh. Each has two pieces that
# ice_spikes.gdshader throws apart at the end: UV2 and COLOR.b hold the centre of a
# piece, COLOR.r its distance, COLOR.g the facet tone, COLOR.a a random number.
func _spike_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	for n in 21:
		var inner := n < 6
		var angle := TAU * n / 6.0 if inner else TAU * (n - 6) / 15.0
		angle += rng.randf_range(-0.22, 0.22)
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var distance := rng.randf_range(0.15, 0.42) if inner else rng.randf_range(0.52, 1.05)
		var tall := rng.randf_range(0.50, 1.10) if inner else rng.randf_range(0.18, 0.68)
		var radius := tall * rng.randf_range(0.075, 0.125)
		var base := outward * distance
		var top := base + outward * tall * (rng.randf_range(0.15, 0.50) if inner else rng.randf_range(0.45, 1.0)) + Vector3.UP * tall
		var waist := base.lerp(top, rng.randf_range(0.42, 0.60))
		var turn := rng.randf() * TAU
		var chance := rng.randf()
		for i in 5:
			var tone: float = [0.95, 0.20, 0.60, 0.08, 0.45][i]
			var a := turn + TAU * i / 5.0
			var b := turn + TAU * (i + 1) / 5.0
			var low_a := base + Vector3(cos(a), 0.0, sin(a)) * radius * 0.75
			var low_b := base + Vector3(cos(b), 0.0, sin(b)) * radius * 0.75
			var mid_a := waist + Vector3(cos(a), 0.0, sin(a)) * radius
			var mid_b := waist + Vector3(cos(b), 0.0, sin(b)) * radius
			var height := waist.y / tall
			var piece := (base + waist) * 0.5
			for corner in [[mid_a, 0.0, height], [low_a, 0.0, 0.0], [low_b, 1.0, 0.0], [mid_a, 0.0, height], [low_b, 1.0, 0.0], [mid_b, 1.0, height]]:
				_spike_vertex(tool, corner, piece, Color(minf(distance, 1.0), tone, piece.y, chance))
			piece = waist.lerp(top, 0.3)
			for corner in [[top, 0.5, 1.0], [mid_a, 0.0, height], [mid_b, 1.0, height]]:
				_spike_vertex(tool, corner, piece, Color(minf(distance, 1.0), tone, piece.y, fmod(chance + 0.37, 1.0)))
	return tool.commit()

func _spike_vertex(tool: SurfaceTool, corner: Array, piece: Vector3, data: Color) -> void:
	tool.set_color(data)
	tool.set_uv(Vector2(corner[1], corner[2]))
	tool.set_uv2(Vector2(piece.x, piece.z))
	tool.add_vertex(corner[0])
