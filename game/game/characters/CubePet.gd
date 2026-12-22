extends Node3D
## Floating cube player, with independent soft wind wisps underneath.
const CUBE_SIZE := 0.65
const ATTACK_DURATION := 0.875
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

# Three tapered strokes are animated as continuous flowing air, rather than
# stacked rings. Their vertical plane always faces the camera at any orbit.
func _make_wind() -> void:
	_wind = Node3D.new()
	_wind.name = "HoverWind"
	add_child(_wind)
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float phase = 0.0;
void vertex() {
    float x = UV.x;
    VERTEX.y += 0.035 * sin(x * 8.0 - TIME * 2.0 + phase);
    VERTEX.x += 0.045 * sin(TIME * 1.15 + phase);
}
void fragment() {
    float ends = pow(max(0.0, sin(UV.x * 3.14159265)), 1.3);
    float edge = 1.0 - abs(UV.y * 2.0 - 1.0);
    float pulse = 0.72 + 0.28 * sin(UV.x * 9.0 - TIME * 2.0 + phase);
    ALBEDO = vec3(0.65, 0.82, 0.96);
    ALPHA = ends * edge * pulse * 0.44;
}
"""
	for i in range(3):
		var ribbon := MeshInstance3D.new()
		ribbon.name = "WindWisp%d" % i
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var length := 0.96 - 0.13 * i
		var height := 0.065
		var y := 0.16 + i * 0.105
		# Subdivide for gentle, genuinely curved motion in the vertex shader.
		for segment in range(24):
			var u0 := float(segment) / 24.0
			var u1 := float(segment + 1) / 24.0
			for uv in [Vector2(u0, 0), Vector2(u1, 0), Vector2(u0, 1), Vector2(u0, 1), Vector2(u1, 0), Vector2(u1, 1)]:
				surface.set_uv(uv)
				surface.add_vertex(Vector3((uv.x - 0.5) * length, y + (uv.y - 0.5) * height, 0.012 * i))
		ribbon.mesh = surface.commit()
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("phase", float(i) * 1.7)
		ribbon.material_override = material
		_wind.add_child(ribbon)

func _physics_process(delta: float) -> void:
	if not ready_model or not is_instance_valid(owner_player):
		return
	clock += delta
	var visual := owner_player.get_node_or_null("CharacterVisual") as Node3D
	if visual != null:
		rotation.y = visual.rotation.y
	model.position = Vector3(0.0, 0.91 + 0.035 * sin(clock * 3.0), 0.0)
	var camera := get_viewport().get_camera_3d()
	if camera != null and is_instance_valid(_wind):
		var toward := camera.global_position - _wind.global_position
		if Vector2(toward.x, toward.z).length_squared() > 0.001:
			_wind.global_rotation.y = atan2(toward.x, toward.z)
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

func begin_attack(_direction: Vector3) -> bool:
	if not ready_model or attack_left > 0.0 or not is_instance_valid(owner_player):
		return false
	attack_left = ATTACK_DURATION
	return true

func muzzle_position() -> Vector3:
	return model.global_position if is_instance_valid(model) else global_position

func facing_direction() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()
