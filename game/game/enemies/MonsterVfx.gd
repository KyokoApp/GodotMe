extends Node3D
## Lime effects of the two large monsters: a ribbon behind each weapon, a flash
## with a cracked, glowing ground under a blow, chips when one is hurt, and a
## circle with streaming light where one falls or returns. Everything is created
## once and reused; nothing is processed while the monster rests.

const TRAIL := preload("res://game/characters/SwordTrail.gd")
const TRAIL_SHADER := preload("res://game/enemies/monster_trail.gdshader")
const FLASH_SHADER := preload("res://game/enemies/monster_flash.gdshader")
const GROUND_SHADER := preload("res://game/enemies/monster_ground.gdshader")
const COLUMN_SHADER := preload("res://game/enemies/monster_column.gdshader")
const SLOTS := 3
const FLASH_TIME := 0.32
const CRACK_TIME := 1.5
const GATE_TIME := 2.4

class Blow:
	var flash: MeshInstance3D
	var ground: MeshInstance3D
	var sparks: CPUParticles3D
	var stones: CPUParticles3D
	var age := INF

var blows := 0 # For the tests.
var trails: Array[MeshInstance3D] = []
var _slots: Array[Blow] = []
var _next := 0
var _chips: CPUParticles3D
var _dust: CPUParticles3D
var _gate: MeshInstance3D
var _column: MeshInstance3D
var _motes: CPUParticles3D
var _gate_age := INF

func setup(trail_count: int) -> void:
	name = "MonsterVfx"
	top_level = true
	global_transform = Transform3D.IDENTITY
	for i in trail_count:
		var trail := TRAIL.new()
		add_child(trail)
		(trail.material_override as ShaderMaterial).shader = TRAIL_SHADER
		trail.power = 0.8
		trails.append(trail)
	var card := QuadMesh.new()
	card.size = Vector2(2.0, 2.0)
	var plate := PlaneMesh.new()
	plate.size = Vector2(2.0, 2.0)
	var spark := _splinter(0.016, 0.26, _bright())
	var stone := _splinter(0.055, 0.15, _stone())
	for i in SLOTS:
		var slot := Blow.new()
		slot.flash = _quad(card, FLASH_SHADER)
		slot.ground = _quad(plate, GROUND_SHADER)
		slot.sparks = _particles(16, 0.42, spark)
		slot.sparks.spread = 70.0
		slot.sparks.initial_velocity_min = 3.0
		slot.sparks.gravity = Vector3(0.0, -7.0, 0.0)
		slot.sparks.damping_min = 3.0
		slot.sparks.damping_max = 6.0
		slot.stones = _tumbling(10, 0.75, stone)
		_slots.append(slot)
	_chips = _tumbling(9, 0.6, stone)
	_dust = _particles(12, 0.35, spark)
	_dust.spread = 55.0
	_dust.initial_velocity_min = 2.0
	_dust.initial_velocity_max = 5.5
	_dust.gravity = Vector3(0.0, -6.0, 0.0)
	_gate = _quad(plate, GROUND_SHADER)
	_param(_gate, "gate", 1.0)
	var tall := QuadMesh.new()
	tall.size = Vector2(2.6, 4.2)
	tall.center_offset.y = 2.1
	_column = _quad(tall, COLUMN_SHADER)
	_motes = _particles(34, 1.5, _splinter(0.022, 0.10, spark.surface_get_material(0)))
	_motes.explosiveness = 0.15
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.direction = Vector3.UP
	_motes.spread = 14.0
	_motes.initial_velocity_min = 0.7
	_motes.initial_velocity_max = 2.4
	_motes.gravity = Vector3(0.0, 0.5, 0.0)
	set_process(false)

## Every tick of an attack: the posed weapon. `body` is what carries it.
func swing(index: int, tip: Vector3, grip: Vector3, body: Vector3, active: bool, delta: float) -> void:
	trails[index].sample(tip, grip, body, active, delta)

func rest() -> void:
	for trail in trails:
		if trail.is_drawing() or trail.strength > 0.0:
			trail.clear()
		trail._last_local = Vector3.INF

## `power` 0 is a light cut and 1 a slam. `cracked` marks the ground under it.
func blow(point: Vector3, cut: Vector3, power: float, ground_y: float, cracked: bool) -> void:
	blows += 1
	var slot := _slots[_next]
	_next = (_next + 1) % SLOTS
	var along := cut.normalized() if cut.length_squared() > 0.01 else Vector3.RIGHT
	slot.age = 0.0
	slot.flash.global_position = point
	slot.flash.visible = true
	_param(slot.flash, "cut", along)
	_param(slot.flash, "size", lerpf(1.35, 2.3, power))
	_param(slot.flash, "seed", randf() * 20.0)
	_param(slot.flash, "progress", 0.0)
	slot.ground.visible = cracked
	slot.ground.global_position = Vector3(point.x, ground_y + 0.05 + _next * 0.004, point.z)
	slot.ground.scale = Vector3.ONE * lerpf(1.3, 2.9, power)
	_param(slot.ground, "seed", randf() * 20.0)
	_param(slot.ground, "progress", 0.0)
	slot.sparks.initial_velocity_max = lerpf(6.0, 10.0, power)
	_burst(slot.sparks, Vector3(point.x, maxf(point.y, ground_y + 0.1), point.z), along * 0.5 + Vector3.UP)
	if cracked:
		slot.stones.initial_velocity_max = lerpf(3.5, 6.0, power)
		_burst(slot.stones, Vector3(point.x, ground_y + 0.1, point.z), along * 0.25 + Vector3.UP)
	set_process(true)

## Zhao's steel on the body: stone breaks off, away from her.
func hurt(point: Vector3, push: Vector3) -> void:
	_burst(_chips, point, push * 0.5 + Vector3.UP * 0.7)
	_burst(_dust, point, push + Vector3.UP * 0.4)

## The circle under a monster that falls apart (`rising` false) or comes back.
func gate(at: Vector3, size: float, rising: bool) -> void:
	_gate_age = 0.0
	_gate.global_position = at + Vector3.UP * 0.06
	_gate.scale = Vector3.ONE * size
	_param(_gate, "progress", 0.0)
	_gate.visible = true
	_column.global_position = at + Vector3.UP * 0.03
	_column.scale = Vector3.ONE * size * (0.62 if rising else 0.5)
	_param(_column, "progress", 0.0)
	_column.visible = true
	_motes.emission_box_extents = Vector3(size * 0.5, 0.25, size * 0.5)
	_burst(_motes, at + Vector3.UP * 0.35, Vector3.UP)
	set_process(true)

func is_idle() -> bool:
	return not is_processing()

func _process(delta: float) -> void:
	var busy := false
	for slot in _slots:
		if slot.age >= CRACK_TIME:
			continue
		slot.age += delta
		slot.flash.visible = slot.age < FLASH_TIME
		_param(slot.flash, "progress", clampf(slot.age / FLASH_TIME, 0.0, 1.0))
		_param(slot.ground, "progress", clampf(slot.age / CRACK_TIME, 0.0, 1.0))
		if slot.age >= CRACK_TIME:
			slot.ground.visible = false
		else:
			busy = true
	if _gate_age < GATE_TIME:
		_gate_age += delta
		var progress := clampf(_gate_age / GATE_TIME, 0.0, 1.0)
		_param(_gate, "progress", progress)
		_param(_column, "progress", progress)
		_gate.visible = progress < 1.0
		_column.visible = progress < 1.0
		busy = busy or progress < 1.0
	if not busy:
		set_process(false)

func _burst(node: CPUParticles3D, at: Vector3, direction: Vector3) -> void:
	node.global_position = at
	node.direction = direction.normalized()
	node.restart()
	node.emitting = true

func _param(node: MeshInstance3D, parameter: String, value: Variant) -> void:
	(node.material_override as ShaderMaterial).set_shader_parameter(parameter, value)

func _quad(mesh: Mesh, shader: Shader) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = shader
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
	node.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.6, 0.8))
	shrink.add_point(Vector2(1.0, 0.0))
	node.scale_amount_curve = shrink
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _tumbling(count: int, lifetime: float, mesh: Mesh) -> CPUParticles3D:
	var node := _particles(count, lifetime, mesh)
	node.particle_flag_align_y = false
	node.particle_flag_rotate_y = true
	node.angle_max = 360.0
	node.angular_velocity_min = -600.0
	node.angular_velocity_max = 600.0
	node.spread = 48.0
	node.initial_velocity_min = 1.8
	node.initial_velocity_max = 4.5
	node.gravity = Vector3(0.0, -11.0, 0.0)
	return node

func _bright() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(0.62, 1.0, 0.18)
	return material

func _stone() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	return material

# Three-sided and pointed at both ends; one facet in the glow of the veins.
func _splinter(radius: float, length: float, material: Material) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plain := material is StandardMaterial3D and (material as StandardMaterial3D).vertex_color_use_as_albedo
	var tones := [Color(0.16, 0.17, 0.20), Color(0.30, 0.31, 0.35), Color(0.50, 0.95, 0.10)] if plain else [Color.WHITE, Color.WHITE, Color.WHITE]
	for i in 3:
		var a := Vector3(cos(TAU * i / 3.0), 0.1, sin(TAU * i / 3.0)) * radius
		var b := Vector3(cos(TAU * (i + 1) / 3.0), 0.1, sin(TAU * (i + 1) / 3.0)) * radius
		for corner in [Vector3.UP * length * 0.5, a, b, Vector3.DOWN * length * 0.5, b, a]:
			tool.set_color(tones[i])
			tool.add_vertex(corner)
	tool.set_material(material)
	return tool.commit()
