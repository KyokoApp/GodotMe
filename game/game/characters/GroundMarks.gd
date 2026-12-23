extends Node3D
## Ice left on the ground by the sword: a cracked slash where the blade lands and
## a torn line wherever it drags. Two fixed pools, each one MultiMesh and one draw
## call; when a pool is full its oldest mark is reused.

const MAX_IMPACTS := 12
const MAX_SCRATCHES := 40
## Tip height that still counts as touching. The blade is broad, so its edge is
## already on the grass when the measured tip bone is a little above it.
const TOUCH_HEIGHT := 0.14
const STRIKE_HEIGHT := 0.22
const DROP_HEIGHT := 0.35 # How high the tip must have been for a real landing.
const DROP_SPEED := 5.0
const DRAG_SPEED := 1.0
const SEGMENT_LENGTH := 0.35
const SCRATCH_LIFE := 1.05
const SCRATCH_WIDTH := 0.24
const REPEAT_TIME := 0.25
const REPEAT_DISTANCE := 0.6

class Mark:
	var age := INF
	var life := 1.0
	var a := 0.0
	var b := 0.0
	var born := 0

var impacts_made := 0
var scratches_made := 0
var last_impact := Vector3.ZERO
var last_contact := Vector3.ZERO
var _impacts: Array[Mark] = []
var _scratches: Array[Mark] = []
var _impact_mesh: MultiMeshInstance3D
var _scratch_mesh: MultiMeshInstance3D
var _made := 0
var _warm_frames := 3
var _known := false
var _tip := Vector3.ZERO
var _contact := Vector3.ZERO
var _clearance := 1.0
var _peak := 0.0
var _segment := -1
var _anchor := Vector3.ZERO
var _travelled := 0.0
var _since_impact := INF

func _ready() -> void:
	name = "GroundMarks"
	top_level = true
	global_transform = Transform3D.IDENTITY
	_scratch_mesh = _pool(_strip(), "ground_scratch.gdshader", MAX_SCRATCHES, _scratches, 1)
	_impact_mesh = _pool(_crack_mesh(), "ground_impact.gdshader", MAX_IMPACTS, _impacts, 2)

func active_impacts() -> int:
	return _count(_impacts)

func active_scratches() -> int:
	return _count(_scratches)

func is_idle() -> bool:
	return active_impacts() == 0 and active_scratches() == 0

## Called once per physics tick with the posed blade. `struck` marks the tick of a
## damage frame, `power` is 0 for the opener and 1 for the finisher.
func follow(tip: Vector3, grip: Vector3, body: CollisionObject3D, facing: Vector3, attacking: bool, struck: bool, power: float, finisher: bool, delta: float) -> void:
	_since_impact += delta
	var normal := Vector3.UP
	var ground := body.global_position.y
	if attacking and tip.y - ground < 1.0:
		var from := Vector3(tip.x, ground + 1.0, tip.z)
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1, [body.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.normal.y > 0.7:
			ground = hit.position.y
			normal = hit.normal
	var clearance := tip.y - ground
	# A tip under the surface means the blade cuts it further up, towards the grip.
	var contact := Vector3(tip.x, ground, tip.z)
	if clearance < 0.0 and grip.y > ground:
		contact = tip.lerp(grip, (ground - tip.y) / (grip.y - tip.y))
	if not _known or tip.distance_to(_tip) > 4.0 or not attacking:
		_end_scratch()
		_peak = maxf(clearance, 0.0)
		_remember(tip, contact, clearance)
		return
	var touching := clearance <= TOUCH_HEIGHT
	_peak = maxf(_peak, clearance)
	var fall := (_tip.y - tip.y) / delta
	var landed := touching and _clearance > TOUCH_HEIGHT and _peak >= DROP_HEIGHT and fall >= DROP_SPEED
	if landed or (struck and clearance <= STRIKE_HEIGHT):
		var cut := tip - _tip
		cut.y = 0.0
		if cut.length() < 0.12:
			cut = Vector3(tip.x - grip.x, 0.0, tip.z - grip.z)
		if cut.length() < 0.05:
			cut = facing
		impact(contact, cut if cut.dot(facing) >= 0.0 else -cut, normal, power, finisher)
	if touching:
		_peak = 0.0
	# Swings this fast cross the threshold between two ticks: start and end the
	# line where the blade really met the ground, so even one tick leaves a mark.
	if touching:
		if _clearance > TOUCH_HEIGHT:
			_end_scratch()
			_anchor = _contact.lerp(contact, (_clearance - TOUCH_HEIGHT) / (_clearance - clearance))
			_anchor.y = contact.y
		elif _segment < 0:
			_anchor = _contact
		if contact.distance_to(_contact) >= DRAG_SPEED * delta or _clearance > TOUCH_HEIGHT:
			_drag_to(contact, body.global_position, normal)
		else:
			_end_scratch()
	elif _clearance <= TOUCH_HEIGHT:
		var last := _contact.lerp(contact, (TOUCH_HEIGHT - _clearance) / (clearance - _clearance))
		last.y = contact.y
		if _segment < 0:
			_anchor = _contact
		_drag_to(last, body.global_position, normal)
		_end_scratch()
	if touching:
		last_contact = contact
	_remember(tip, contact, clearance)

## One cracked slash. `cut` is the swing direction along the ground.
func impact(point: Vector3, cut: Vector3, normal: Vector3, power: float, finisher: bool) -> void:
	if _since_impact < REPEAT_TIME and point.distance_to(last_impact) < REPEAT_DISTANCE:
		return
	_since_impact = 0.0
	last_impact = point
	impacts_made += 1
	var i := _take(_impacts)
	var mark := _impacts[i]
	mark.life = 1.8 if finisher else lerpf(1.3, 1.5, power)
	mark.a = randf() * 40.0
	var size := 1.75 if finisher else lerpf(0.95, 1.2, power)
	var basis := _on_ground(cut, normal)
	var mirror := 1.0 if randf() < 0.5 else -1.0
	basis = Basis(basis.x * size * randf_range(0.95, 1.1), basis.y * size, basis.z * size * mirror * randf_range(0.9, 1.1))
	_impact_mesh.multimesh.set_instance_transform(i, Transform3D(basis, point + normal * (0.030 + 0.001 * (i % 4))))
	_show_impact(i)

func _remember(tip: Vector3, contact: Vector3, clearance: float) -> void:
	_known = true
	_tip = tip
	_contact = contact
	_clearance = clearance

func _drag_to(point: Vector3, body: Vector3, normal: Vector3) -> void:
	var path := point - _anchor
	var length := path.length()
	if length < 0.02:
		return
	var first := _segment < 0
	if first:
		_segment = _take(_scratches)
		_scratches[_segment].b = 1.0
		_scratches[_segment].life = SCRATCH_LIFE
		scratches_made += 1
	var mark := _scratches[_segment]
	mark.age = 0.0
	var basis := _on_ground(path, normal)
	# A swing turns around the body, so a long tick is drawn as an arc.
	var a := Vector2(_anchor.x - body.x, _anchor.z - body.z)
	var b := Vector2(point.x - body.x, point.z - body.z)
	var turn := a.angle_to(b)
	var sagitta := 0.0
	if absf(turn) < 2.5 and a.length() > 0.2 and b.length() > 0.2:
		var middle := a.rotated(turn * 0.5).normalized() * (a.length() + b.length()) * 0.5
		var off := middle - (a + b) * 0.5
		sagitta = clampf(Vector3(off.x, 0.0, off.y).dot(basis.z), -length * 0.45, length * 0.45)
	mark.a = sagitta / SCRATCH_WIDTH
	basis = Basis(basis.x * length, basis.y, basis.z * SCRATCH_WIDTH)
	_scratch_mesh.multimesh.set_instance_transform(_segment, Transform3D(basis, _anchor + normal * (0.018 + 0.001 * (_segment % 5))))
	_show_scratch(_segment)
	if length >= SEGMENT_LENGTH:
		# Full length: the next piece starts here and carries on the same line.
		_travelled = fmod(_travelled + length, 16.0)
		_anchor = point
		mark.b = fmod(mark.b, 2.0)
		_show_scratch(_segment)
		_segment = _take(_scratches)
		_scratches[_segment].age = INF
		_scratches[_segment].b = 0.0
		_scratches[_segment].life = SCRATCH_LIFE
		scratches_made += 1

func _end_scratch() -> void:
	if _segment >= 0 and _scratches[_segment].age < SCRATCH_LIFE:
		_scratches[_segment].b += 2.0
	_segment = -1

func _on_ground(along: Vector3, normal: Vector3) -> Basis:
	var x := along.slide(normal)
	x = x.normalized() if x.length_squared() > 0.000001 else Vector3.RIGHT
	return Basis(x, normal, x.cross(normal))

# A free slot, otherwise the oldest one.
func _take(pool: Array[Mark]) -> int:
	var best := 0
	for i in pool.size():
		if pool[i].age >= pool[i].life:
			best = i
			break
		if pool[i].born < pool[best].born:
			best = i
	_made += 1
	pool[best].born = _made
	pool[best].age = 0.0
	return best

func _count(pool: Array[Mark]) -> int:
	var total := 0
	for mark in pool:
		total += int(mark.age < mark.life)
	return total

func _show_impact(i: int) -> void:
	var mark := _impacts[i]
	_impact_mesh.multimesh.set_instance_custom_data(i, Color(mark.age, mark.life, mark.a, 0.0))
	_impact_mesh.visible = true

func _show_scratch(i: int) -> void:
	var mark := _scratches[i]
	_scratch_mesh.multimesh.set_instance_custom_data(i, Color(mark.age / mark.life, mark.a, _travel_of(i), mark.b))
	_scratch_mesh.visible = true

func _travel_of(i: int) -> float:
	if i == _segment:
		_scratch_mesh.set_meta(str(i), _travelled)
	return _scratch_mesh.get_meta(str(i), 0.0)

func _process(delta: float) -> void:
	if _warm_frames > 0:
		_warm_up()
		return
	_advance(_impacts, _impact_mesh, delta, _show_impact)
	_advance(_scratches, _scratch_mesh, delta, _show_scratch)

func _advance(pool: Array[Mark], node: MultiMeshInstance3D, delta: float, show_mark: Callable) -> void:
	if not node.visible:
		return
	var alive := false
	for i in pool.size():
		var mark := pool[i]
		if mark.age >= mark.life:
			continue
		mark.age += delta
		if mark.age >= mark.life:
			node.multimesh.set_instance_transform(i, _hidden())
		else:
			alive = true
			show_mark.call(i)
	node.visible = alive

func _hidden() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0.0, -50.0, 0.0))

# Compile both shaders under the opening curtain instead of on the first hit.
func _warm_up() -> void:
	_warm_frames -= 1
	var camera := get_viewport().get_camera_3d()
	var show := _warm_frames > 0 and camera != null
	for node in [_impact_mesh, _scratch_mesh]:
		node.visible = show
		node.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, camera.global_position - camera.global_basis.z * 3.0 + Vector3.DOWN * 0.5) if show else _hidden())
		node.multimesh.set_instance_custom_data(0, Color(0.3, 1.3, 0.0, 0.0))

func _pool(mesh: Mesh, shader: String, count: int, marks: Array[Mark], priority: int) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = count
	node.multimesh = many
	var material := ShaderMaterial.new()
	material.shader = load("res://game/characters/" + shader)
	material.render_priority = priority
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -600.0, Vector3.ONE * 1200.0)
	node.visible = false
	for i in count:
		marks.append(Mark.new())
		many.set_instance_transform(i, _hidden())
	add_child(node)
	return node

# Flat strip from x=0 to x=1, split so that the shader can bend it into an arc.
func _strip() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var u := i / 10.0
		var v := (i + 1) / 10.0
		for corner in [Vector2(u, 0), Vector2(v, 0), Vector2(v, 1), Vector2(u, 0), Vector2(v, 1), Vector2(u, 1)]:
			tool.set_uv(corner)
			tool.add_vertex(Vector3(corner.x, 0.0, corner.y - 0.5))
	return tool.commit()

# Every layer of an impact in one mesh. UV2.x names the layer: 0 frost, 1 crack,
# 2 slash, 3 standing shard, 4 flying shard. UV2.y is distance from the centre.
func _crack_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_vertex(tool, Vector3(corner.x * 1.35, 0.0, corner.y * 1.0), corner * 0.5 + Vector2.ONE * 0.5, 0, 0.0)
	var tips: Array[Vector2] = []
	const BRANCHES := 9
	for n in BRANCHES:
		var angle := TAU * (n + rng.randf_range(-0.28, 0.28)) / BRANCHES
		# Longer along the swing than across it.
		var reach := lerpf(0.55, 1.05, absf(cos(angle))) * rng.randf_range(0.8, 1.1)
		_branch(tool, rng, Vector2.ZERO, angle, reach, 0.055, 0.0, 2, tips)
	_ribbon(tool, PackedVector2Array([Vector2(-1.15, 0.03), Vector2(-0.6, -0.015), Vector2(0.0, 0.0), Vector2(0.7, 0.02), Vector2(1.35, -0.03)]), [0.0, 0.10, 0.15, 0.10, 0.0], 2, [0.7, 0.35, 0.0, 0.35, 0.8])
	for n in 9:
		var at := tips[(n * 5) % tips.size()] * rng.randf_range(0.30, 0.75)
		_shard(tool, rng, Vector3(at.x, 0.0, at.y), rng.randf_range(0.10, 0.22), 3, at.length())
	for n in 11:
		var angle := rng.randf() * TAU
		_shard(tool, rng, Vector3(cos(angle), 0.0, sin(angle)) * 0.12, rng.randf_range(0.05, 0.10), 4, rng.randf())
	return tool.commit()

func _branch(tool: SurfaceTool, rng: RandomNumberGenerator, from: Vector2, angle: float, reach: float, width: float, start: float, depth: int, tips: Array[Vector2]) -> void:
	var points := PackedVector2Array([from])
	var widths := [width]
	var orders := [start]
	var steps := 5 if depth == 2 else 3
	var heading := angle
	for i in steps:
		heading = angle + rng.randf_range(-0.55, 0.55)
		points.append(points[i] + Vector2.from_angle(heading) * reach / steps * rng.randf_range(0.7, 1.3))
		var along := float(i + 1) / steps
		widths.append(width * (1.0 - along * 0.9))
		orders.append(start + along * reach)
		if depth > 0 and i > 0 and i < steps - 1 or (depth > 0 and steps == 3 and i == 0):
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			_branch(tool, rng, points[i + 1], heading + side * rng.randf_range(0.55, 1.05), reach * rng.randf_range(0.28, 0.48), width * 0.62, orders[-1], depth - 1, tips)
	tips.append(points[-1])
	_ribbon(tool, points, widths, 1, orders)

func _ribbon(tool: SurfaceTool, points: PackedVector2Array, widths: Array, layer: int, orders: Array) -> void:
	var sides := PackedVector2Array()
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		sides.append(tangent.orthogonal() * widths[i])
	for i in points.size() - 1:
		for corner in [[i, -1], [i + 1, -1], [i + 1, 1], [i, -1], [i + 1, 1], [i, 1]]:
			var k: int = corner[0]
			var at: Vector2 = points[k] + sides[k] * corner[1]
			_vertex(tool, Vector3(at.x, 0.0, at.y), Vector2(float(k) / (points.size() - 1), corner[1] * 0.5 + 0.5), layer, orders[k])

# Three-sided splinter. COLOR holds its facet tone and, when flying, its heading.
func _shard(tool: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, tall: float, layer: int, order: float) -> void:
	var outward := Vector3(at.x, 0.0, at.z).normalized()
	var top := outward * tall * 0.45 + Vector3.UP * tall
	var turn := rng.randf() * TAU
	var tones := [0.95, 0.35, 0.65]
	for i in 3:
		var a := Vector3(cos(turn + TAU * i / 3.0), 0.0, sin(turn + TAU * i / 3.0)) * tall * 0.22
		var b := Vector3(cos(turn + TAU * (i + 1) / 3.0), 0.0, sin(turn + TAU * (i + 1) / 3.0)) * tall * 0.22
		for point in [top, a, b]:
			tool.set_color(Color(tones[i], outward.x * 0.5 + 0.5, outward.z * 0.5 + 0.5))
			_vertex(tool, at + point, Vector2(point.y / tall, 0.0), layer, order, false)

func _vertex(tool: SurfaceTool, at: Vector3, uv: Vector2, layer: int, order: float, plain := true) -> void:
	if plain:
		tool.set_color(Color.WHITE)
	tool.set_uv(uv)
	tool.set_uv2(Vector2(layer, order))
	tool.add_vertex(at)
