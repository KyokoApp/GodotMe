extends "res://game/enemies/MonsterVfx.gd"
## Water of WaterMonster: flying balls, splashes with a puddle, the cannon's stream,
## the wave that runs outwards, the circle under the big ball and the pool it rises
## from. Everything is created once and reused, and nothing runs while it rests.

const BALL_SHADER := preload("res://game/enemies/water_ball.gdshader")
const SPLASH_SHADER := preload("res://game/enemies/water_splash.gdshader")
const WATER_GROUND := preload("res://game/enemies/water_ground.gdshader")
const JET_SHADER := preload("res://game/enemies/water_jet.gdshader")
const BALLS := 4 # Three small ones and the big one.
const SPLASHES := 5
const SPLASH_TIME := 0.62
const PUDDLE_TIME := 1.25
const WAVE_TIME := 0.62
const POOL_TIME := 2.2

class Splash:
	var card: MeshInstance3D
	var puddle: MeshInstance3D
	var drops: CPUParticles3D
	var age := INF

var splashes := 0 # For the tests.
var balls: Array[MeshInstance3D] = []
var _splash: Array[Splash] = []
var _next_splash := 0
var _spray: CPUParticles3D # At the far end of the stream.
var _bubbles: CPUParticles3D
var _jet: MeshInstance3D
var _wave: MeshInstance3D
var _wave_ring: MeshInstance3D
var _wave_drops: CPUParticles3D
var _wave_age := INF
var _wave_reach := 3.0
var _circle: MeshInstance3D
var _pool: MeshInstance3D
var _pool_age := INF
var _warm := 0

func setup(_trail_count: int) -> void:
	name = "WaterVfx"
	top_level = true
	global_transform = Transform3D.IDENTITY
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 18
	sphere.rings = 10
	var card := QuadMesh.new()
	card.size = Vector2(2.0, 2.0)
	var plate := PlaneMesh.new()
	plate.size = Vector2(2.0, 2.0)
	var drop := _drop_mesh(0.045, 0.15)
	for i in BALLS:
		var ball := _quad(sphere, BALL_SHADER)
		_param(ball, "seed", i * 2.1)
		_param(ball, "core", 1.0 if i == BALLS - 1 else 0.0)
		balls.append(ball)
	for i in SPLASHES:
		var slot := Splash.new()
		slot.card = _quad(card, SPLASH_SHADER)
		slot.puddle = _quad(plate, WATER_GROUND)
		slot.drops = _particles(14, 0.62, drop)
		slot.drops.spread = 62.0
		slot.drops.gravity = Vector3(0.0, -13.0, 0.0)
		_splash.append(slot)
	_spray = _particles(26, 0.45, drop)
	_spray.one_shot = false
	_spray.explosiveness = 0.0
	_spray.spread = 58.0
	_spray.initial_velocity_min = 2.0
	_spray.initial_velocity_max = 5.5
	_spray.gravity = Vector3(0.0, -10.0, 0.0)
	_bubbles = _particles(26, 1.35, _bubble_mesh(sphere))
	_bubbles.particle_flag_align_y = false
	_bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_bubbles.emission_sphere_radius = 0.55
	_bubbles.explosiveness = 0.75
	_bubbles.direction = Vector3.UP
	_bubbles.spread = 75.0
	_bubbles.initial_velocity_min = 0.5
	_bubbles.initial_velocity_max = 2.4
	_bubbles.damping_min = 1.2
	_bubbles.damping_max = 2.0
	_bubbles.gravity = Vector3(0.0, 0.9, 0.0)
	_bubbles.scale_amount_min = 0.35
	_jet = _quad(_tube(true), JET_SHADER)
	_wave = _quad(_tube(false), JET_SHADER)
	_param(_wave, "wall", 1.0)
	_wave_ring = _quad(plate, WATER_GROUND)
	_wave_drops = _particles(30, 0.7, drop)
	_wave_drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_wave_drops.emission_ring_axis = Vector3.UP
	_wave_drops.emission_ring_radius = 1.0
	_wave_drops.emission_ring_inner_radius = 0.7
	_wave_drops.emission_ring_height = 0.2
	_wave_drops.spread = 40.0
	_wave_drops.gravity = Vector3(0.0, -10.0, 0.0)
	_circle = _quad(plate, WATER_GROUND)
	_param(_circle, "mode", 1.0)
	_pool = _quad(plate, WATER_GROUND)
	_param(_pool, "mode", 2.0)
	_param(_pool, "seed", 3.0)
	if not get_tree().has_meta("water_warm"): # Once per game, not once per monster.
		get_tree().set_meta("water_warm", true)
		_warm = 4
	set_process(_warm > 0)

func rest() -> void:
	pass # It has no ribbons.

## Ball `index` this tick; `along` stretches it in flight.
func ball(index: int, at: Vector3, size: float, along := Vector3.ZERO) -> void:
	var node := balls[index]
	node.visible = size > 0.001
	if not node.visible:
		return
	node.global_position = at
	if along.length_squared() < 0.001:
		node.global_basis = Basis.from_scale(Vector3.ONE * size)
		return
	var ahead := along.normalized()
	var side := ahead.cross(Vector3.UP).normalized() if absf(ahead.y) < 0.98 else Vector3.RIGHT
	node.global_basis = Basis(side * size * 0.88, side.cross(ahead) * size * 0.88, ahead * size * 1.28)

func ball_off(index: int) -> void:
	balls[index].visible = false

## Water bursts at a point. `puddle` above 0 is the radius of the wet ground.
func splash(at: Vector3, size: float, ground_y: float, puddle := 0.0, away := Vector3.UP) -> void:
	splashes += 1
	var slot := _splash[_next_splash]
	_next_splash = (_next_splash + 1) % SPLASHES
	slot.age = 0.0
	slot.card.global_position = at
	slot.card.visible = true
	_param(slot.card, "size", size)
	_param(slot.card, "seed", randf() * 20.0)
	_param(slot.card, "progress", 0.0)
	slot.puddle.visible = puddle > 0.0
	slot.puddle.global_position = Vector3(at.x, ground_y + 0.05 + _next_splash * 0.004, at.z)
	slot.puddle.scale = Vector3.ONE * maxf(puddle, 0.01)
	_param(slot.puddle, "seed", randf() * 20.0)
	_param(slot.puddle, "progress", 0.0)
	slot.drops.initial_velocity_min = 1.6 + size
	slot.drops.initial_velocity_max = 3.2 + size * 2.2
	slot.drops.scale_amount_max = 0.8 + size * 0.45
	_burst(slot.drops, at, away)
	set_process(true)

## Her blade in its body.
func hurt(point: Vector3, push: Vector3) -> void:
	splash(point, 0.75, point.y, 0.0, push * 0.7 + Vector3.UP * 0.6)

## The whole body bursts.
func burst(at: Vector3, ground_y: float) -> void:
	splash(at, 2.3, ground_y, 2.4)
	splash(at + Vector3(0.3, 0.55, 0.2), 1.3, ground_y)
	splash(at - Vector3(0.35, 0.45, 0.1), 1.5, ground_y)
	bubbles(at, 26)

func bubbles(at: Vector3, count: int) -> void:
	_bubbles.amount = count
	_burst(_bubbles, at, Vector3.UP)

## The stream from the cannon; `power` 0 to 1 is how full it runs.
func jet(from: Vector3, to: Vector3, girth: float, power: float) -> void:
	var length := from.distance_to(to)
	_jet.visible = power > 0.02 and length > 0.1
	if not _jet.visible:
		jet_off()
		return
	var ahead := (to - from) / length
	var side := Vector3.UP.cross(ahead).normalized()
	_jet.global_transform = Transform3D(Basis(side * girth, ahead.cross(side) * girth, ahead * length), from)
	_param(_jet, "power", power)
	_spray.global_position = from + (to - from) * 0.93
	_spray.direction = (Vector3.UP * 0.9 - ahead * 0.6).normalized()
	_spray.emitting = true

func jet_off() -> void:
	_jet.visible = false
	_spray.emitting = false

func wave(at: Vector3, reach: float) -> void:
	_wave_age = 0.0
	_wave_reach = reach
	_wave.global_position = at + Vector3.UP * 0.02
	_wave_ring.global_position = at + Vector3.UP * 0.06
	_wave_ring.scale = Vector3.ONE * reach * 1.15
	_param(_wave_ring, "seed", randf() * 20.0)
	_wave_drops.initial_velocity_min = 2.0
	_wave_drops.initial_velocity_max = 5.0
	_burst(_wave_drops, at + Vector3.UP * 0.4, Vector3.UP)
	set_process(true)

## The circle where the big ball comes down; it fills until it lands.
func circle(at: Vector3, radius: float, progress: float) -> void:
	_circle.visible = true
	_circle.global_position = at + Vector3.UP * 0.07
	_circle.scale = Vector3.ONE * radius
	_param(_circle, "progress", progress)

func circle_off() -> void:
	_circle.visible = false

## The pool it comes out of. Falling apart has its own burst.
func gate(at: Vector3, size: float, rising: bool) -> void:
	if not rising:
		return
	_pool_age = 0.0
	_pool.global_position = at + Vector3.UP * 0.06
	_pool.scale = Vector3.ONE * size
	_pool.visible = true
	bubbles(at + Vector3.UP * 0.25, 18)
	set_process(true)

func is_idle() -> bool:
	return not is_processing() and not _jet.visible and not _circle.visible and not balls.any(func(node: Node3D) -> bool: return node.visible)

func _process(delta: float) -> void:
	if _warm > 0:
		_warm_up()
		return
	var busy := false
	for slot in _splash:
		if slot.age >= PUDDLE_TIME:
			continue
		slot.age += delta
		slot.card.visible = slot.age < SPLASH_TIME
		_param(slot.card, "progress", minf(slot.age / SPLASH_TIME, 1.0))
		_param(slot.puddle, "progress", minf(slot.age / PUDDLE_TIME, 1.0))
		if slot.age >= PUDDLE_TIME:
			slot.puddle.visible = false
		else:
			busy = true
	if _wave_age < PUDDLE_TIME:
		_wave_age += delta
		var t := minf(_wave_age / WAVE_TIME, 1.0)
		var grow := 1.0 - pow(1.0 - t, 2.2)
		var radius := lerpf(0.55, _wave_reach, grow)
		_wave.visible = t < 1.0
		_wave.scale = Vector3(radius, 1.05 * sin(PI * clampf(0.16 + t * 0.84, 0.0, 1.0)) + 0.05, radius)
		_param(_wave, "progress", t)
		_wave_ring.visible = _wave_age < PUDDLE_TIME
		_param(_wave_ring, "progress", minf(_wave_age / PUDDLE_TIME, 1.0))
		busy = busy or _wave_ring.visible
	if _pool_age < POOL_TIME:
		_pool_age += delta
		_param(_pool, "progress", minf(_pool_age / POOL_TIME, 1.0))
		_pool.visible = _pool_age < POOL_TIME
		busy = busy or _pool.visible
	if not busy:
		set_process(false)

# Every shader is drawn once, tiny, under the opening curtain: a shader that is
# first needed in a fight would stop the game while it compiles.
func _warm_up() -> void:
	_warm -= 1
	var camera := get_viewport().get_camera_3d()
	var on := _warm > 0 and camera != null
	for node: MeshInstance3D in [balls[0], _splash[0].card, _splash[0].puddle, _jet, _wave]:
		node.visible = on
		if on:
			node.global_position = camera.global_position - camera.global_basis.z * 3.0
			node.scale = Vector3.ONE * 0.01
	_param(_splash[0].card, "size", 0.02 if on else 1.0)
	_param(_splash[0].card, "progress", 0.3)
	if on:
		_burst(_splash[0].drops, camera.global_position - camera.global_basis.z * 3.0, Vector3.UP)
		_burst(_bubbles, camera.global_position - camera.global_basis.z * 3.0, Vector3.UP)
	if _warm == 0:
		_splash[0].card.scale = Vector3.ONE
		set_process(false)

# A tube of unit size without ends: lying along +Z for the stream, standing and
# leaning outwards for the wave.
func _tube(lying: bool) -> ArrayMesh:
	var around := 14 if lying else 40
	var rows := 14 if lying else 4
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows + 1:
		var along := float(row) / rows
		for i in around + 1:
			var turn := TAU * i / around
			var ring := Vector2(cos(turn), sin(turn))
			tool.set_uv(Vector2(float(i) / around, along))
			if lying:
				tool.set_normal(Vector3(ring.x, ring.y, 0.0))
				tool.add_vertex(Vector3(ring.x, ring.y, along))
			else: # Row 0 is the crest, which hangs over.
				tool.set_normal(Vector3(ring.x, 0.0, ring.y))
				var out := 1.0 + 0.10 * pow(1.0 - along, 2.0)
				tool.add_vertex(Vector3(ring.x * out, 1.0 - along, ring.y * out))
	for row in rows:
		for i in around:
			var a := row * (around + 1) + i
			for corner in [a, a + 1, a + around + 1, a + 1, a + around + 2, a + around + 1]:
				tool.add_index(corner)
	return tool.commit()

func _drop_mesh(radius: float, length: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = length
	mesh.radial_segments = 6
	mesh.rings = 3
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.45, 0.86, 1.0, 0.88)
	mesh.material = material
	return mesh

func _bubble_mesh(sphere: SphereMesh) -> SphereMesh:
	var mesh := sphere.duplicate() as SphereMesh
	mesh.radius = 0.13
	mesh.height = 0.26
	mesh.radial_segments = 12
	mesh.rings = 6
	var material := ShaderMaterial.new()
	material.shader = BALL_SHADER
	mesh.material = material
	return mesh
