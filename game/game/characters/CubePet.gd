extends Node3D
## Floating cube player with slow, noise-softened wind rings underneath.
const CUBE_SIZE := 0.65
const ATTACK_DURATION := 0.875
# Each ring takes this many seconds to expand and fade; phases are evenly spaced.
const WIND_RING_COUNT := 3
const WIND_RING_DURATION := 2.7
const WIND_START_RADIUS := 0.28
const WIND_END_RADIUS := 0.72
const WIND_HEIGHT_BELOW_CUBE := 0.72
const WIND_OPACITY := 0.50
const WIND_COLOR := Color(0.57, 0.93, 0.96, 1.0)
const WIND_SHADER := "res://game/characters/vfx/hover_wind/wind_ring.gdshader"
var owner_player: CharacterBody3D
var model: MeshInstance3D
var attack_left := 0.0
var ready_model := false
var clock := 0.0
var _random := RandomNumberGenerator.new()
var _axis := Vector3(0.6, 0.8, 0.1).normalized()
var _next_axis := Vector3(0.1, 0.7, 0.7).normalized()
var _axis_time := 0.0
var _wind: Node3D
var _wind_rings: Array[MeshInstance3D] = []

func configure(player: CharacterBody3D) -> void:
	owner_player = player
	_random.randomize()
	model = MeshInstance3D.new()
	model.name = "CubeModel"
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * CUBE_SIZE
	model.mesh = cube
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.56, 0.57, 0.59)
	mat.roughness = 0.9
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.rim_enabled = true
	mat.rim = 0.22
	mat.rim_tint = 0.15
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.36, 0.08)
	mat.emission_energy_multiplier = 0.0
	model.material_override = mat
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
	_add_ink_details()
	_make_wind()
	process_priority = 110
	ready_model = true

func _add_ink_details() -> void:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color(0.025, 0.025, 0.03)
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lines := MultiMesh.new()
	lines.transform_format = MultiMesh.TRANSFORM_3D
	var edge_mesh := BoxMesh.new()
	edge_mesh.size = Vector3.ONE
	edge_mesh.material = ink
	lines.mesh = edge_mesh
	lines.instance_count = 12
	var half := CUBE_SIZE * 0.5
	var width := 0.006
	var index := 0
	for axis in range(3):
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				var edge_pos := Vector3.ZERO
				var edge_size := Vector3.ONE * width
				edge_size[axis] = CUBE_SIZE + width
				edge_pos[(axis + 1) % 3] = a * half
				edge_pos[(axis + 2) % 3] = b * half
				lines.set_instance_transform(index, Transform3D(Basis.IDENTITY.scaled(edge_size), edge_pos))
				index += 1
	var outline := MultiMeshInstance3D.new()
	outline.name = "ToonOutline"
	outline.multimesh = lines
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(outline)

	var crack_mesh := SurfaceTool.new()
	crack_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Three branching hairline cuts, repeated on every face so they remain
	# visible while the cube spins. Coordinates are fractions of its size.
	var segments := [
		[Vector2(-0.30, 0.34), Vector2(-0.10, 0.12)],
		[Vector2(-0.10, 0.12), Vector2(-0.18, -0.04)],
		[Vector2(-0.18, -0.04), Vector2(0.08, -0.32)],
		[Vector2(-0.10, 0.12), Vector2(0.16, 0.02)],
		[Vector2(0.16, 0.02), Vector2(0.27, 0.09)],
	]
	for axis in range(3):
		for side in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			v[(axis + 2) % 3] = 1.0
			var centre := normal * (half + 0.001)
			for segment in segments:
				var start: Vector2 = segment[0] * CUBE_SIZE
				var end: Vector2 = segment[1] * CUBE_SIZE
				var perpendicular := Vector2(-(end - start).y, (end - start).x).normalized() * 0.0015
				var p0 := centre + u * (start.x + perpendicular.x) + v * (start.y + perpendicular.y)
				var p1 := centre + u * (start.x - perpendicular.x) + v * (start.y - perpendicular.y)
				var p2 := centre + u * (end.x + perpendicular.x) + v * (end.y + perpendicular.y)
				var p3 := centre + u * (end.x - perpendicular.x) + v * (end.y - perpendicular.y)
				for point in [p0, p1, p2, p2, p1, p3]:
					crack_mesh.add_vertex(point)
	var cracks := MeshInstance3D.new()
	cracks.name = "CrackLines"
	cracks.mesh = crack_mesh.commit()
	cracks.material_override = ink
	cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(cracks)

# An annular mesh shared by the independent ring instances. The UV seam is
# sampled in circular coordinates by the shader, so the noise wraps cleanly.
func _make_wind() -> void:
	_wind = Node3D.new()
	_wind.name = "HoverWind"
	add_child(_wind)
	var shader := load(WIND_SHADER) as Shader
	if shader == null:
		push_error("Hover wind shader missing from character pack")
		return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in range(96):
		var u0 := float(segment) / 96.0
		var u1 := float(segment + 1) / 96.0
		for point in [Vector2(u0, 0), Vector2(u1, 0), Vector2(u0, 1), Vector2(u0, 1), Vector2(u1, 0), Vector2(u1, 1)]:
			var uv: Vector2 = point
			var angle := uv.x * TAU
			var radius := lerpf(0.72, 1.0, uv.y)
			surface.set_uv(uv)
			surface.add_vertex(Vector3(cos(angle) * radius, 0.0, sin(angle) * radius))
	var ring_mesh := surface.commit()
	for i in range(WIND_RING_COUNT):
		var ring := MeshInstance3D.new()
		ring.name = "WindRing%d" % i
		ring.mesh = ring_mesh
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Include the shader's vertical wave in visibility culling.
		ring.extra_cull_margin = 0.12
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("wind_color", WIND_COLOR)
		material.set_shader_parameter("ring_phase", float(i) * 2.3)
		ring.material_override = material
		_wind.add_child(ring)
		_wind_rings.append(ring)
	_update_wind()

func _update_wind() -> void:
	if not is_instance_valid(_wind) or not is_instance_valid(model):
		return
	# Follow the cube center/bob without inheriting its random mesh rotation.
	_wind.position = model.position - Vector3.UP * WIND_HEIGHT_BELOW_CUBE
	for i in range(_wind_rings.size()):
		var age := fposmod(clock / WIND_RING_DURATION + float(i) / WIND_RING_COUNT, 1.0)
		var ease_out := 1.0 - pow(1.0 - age, 3.0)
		var radius := lerpf(WIND_START_RADIUS, WIND_END_RADIUS, ease_out)
		var fade_in := smoothstep(0.0, 0.16, age)
		var fade_out := 1.0 - smoothstep(0.52, 1.0, age)
		var ring := _wind_rings[i]
		ring.scale = Vector3(radius, 1.0, radius)
		(ring.material_override as ShaderMaterial).set_shader_parameter("opacity", WIND_OPACITY * fade_in * fade_out)

func _physics_process(delta: float) -> void:
	if not ready_model or not is_instance_valid(owner_player):
		return
	clock += delta
	var visual := owner_player.get_node_or_null("CharacterVisual") as Node3D
	if visual != null:
		rotation.y = visual.rotation.y
	model.position = Vector3(0.0, 0.91 + 0.035 * sin(clock * 3.0), 0.0)
	_update_wind()
	_axis_time -= delta
	if _axis_time <= 0.0:
		_next_axis = Vector3(_random.randf_range(-1, 1), _random.randf_range(-1, 1), _random.randf_range(-1, 1)).normalized()
		if _next_axis.length_squared() < 0.1:
			_next_axis = Vector3.UP
		_axis_time = _random.randf_range(1.0, 2.0)
	_axis = _axis.lerp(_next_axis, 1.0 - exp(-0.6 * delta)).normalized()
	if _axis.length_squared() > 0.1:
		model.rotate(_axis, delta * 1.1)
	attack_left = maxf(0.0, attack_left - delta)

# Anticipation is visual only: no aim, cooldown, or movement changes.
func show_fire_anticipation() -> void:
	if not is_instance_valid(model):
		return
	var material := model.material_override as StandardMaterial3D
	if material == null:
		return
	var tween := create_tween()
	tween.tween_property(material, "emission_energy_multiplier", 0.65, 0.18).set_trans(Tween.TRANS_SINE)
	tween.tween_property(material, "emission_energy_multiplier", 0.0, 0.22).set_trans(Tween.TRANS_SINE)
	# Four small diamonds gather toward the cube, then vanish before release.
	var glints := Node3D.new()
	glints.name = "FireChargeGlints"
	add_child(glints)
	glints.position = model.position
	var glint_mesh := BoxMesh.new()
	glint_mesh.size = Vector3(0.025, 0.075, 0.025)
	var glint_material := StandardMaterial3D.new()
	glint_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint_material.albedo_color = Color(1.0, 0.72, 0.27)
	glint_mesh.material = glint_material
	for i in range(4):
		var glint := MeshInstance3D.new()
		glint.mesh = glint_mesh
		glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle := TAU * i / 4.0 + PI / 4.0
		var start := Vector3(cos(angle) * 0.58, sin(angle) * 0.58, 0.0)
		glint.position = start
		glint.rotation.z = -angle
		glints.add_child(glint)
		var t := glint.create_tween().set_parallel(true)
		t.tween_property(glint, "position", start * 0.68, 0.35).set_trans(Tween.TRANS_SINE)
		t.tween_property(glint, "scale", Vector3.ZERO, 0.14).set_delay(0.25)
	get_tree().create_timer(0.41).timeout.connect(glints.queue_free)

func begin_attack(_direction: Vector3) -> bool:
	if not ready_model or attack_left > 0.0 or not is_instance_valid(owner_player):
		return false
	attack_left = ATTACK_DURATION
	return true

func muzzle_position() -> Vector3:
	return model.global_position if is_instance_valid(model) else global_position

func facing_direction() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()
