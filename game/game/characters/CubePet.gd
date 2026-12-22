extends Node3D
## The former companion is now the player body. Shoes are separate from the
## spinning cube; there are deliberately no legs between the two.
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
var _shoes: Array[Node3D] = []
var _stride := 0.0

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
	_make_shoes()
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

func _make_shoes() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var bytes := FileAccess.get_file_as_bytes("res://game/characters/shoes/sneaker.glb")
	if doc.append_from_buffer(bytes, "", state) != OK:
		push_error("Shoe model could not be loaded")
		return
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://game/characters/shoes/sneaker_gray.png")) != OK:
		push_error("Shoe texture could not be loaded")
		return
	var texture := ImageTexture.create_from_image(image)
	for i in range(2):
		var shoe := doc.generate_scene(state) as Node3D
		shoe.name = "LeftShoe" if i == 0 else "RightShoe"
		add_child(shoe)
		# Source toe points +X. Rotate to the avatar's +Z forward direction.
		shoe.rotation.y = -PI / 2.0
		shoe.scale = Vector3.ONE * 1.28
		for mesh in shoe.find_children("*", "MeshInstance3D", true, false):
			var original := mesh.mesh.surface_get_material(0) as StandardMaterial3D
			if original != null:
				var material := original.duplicate() as StandardMaterial3D
				material.albedo_texture = texture
				material.albedo_color = Color(0.9, 0.9, 0.92)
				mesh.material_override = material
		_shoes.append(shoe)

func _physics_process(delta: float) -> void:
	if not ready_model or not is_instance_valid(owner_player):
		return
	clock += delta
	var visual := owner_player.get_node_or_null("CharacterVisual") as Node3D
	if visual != null:
		rotation.y = visual.rotation.y
	var speed := Vector2(owner_player.velocity.x, owner_player.velocity.z).length()
	var stride_weight := clampf(speed / 3.0, 0.0, 1.0)
	_stride += delta * (4.0 + speed * 1.6)
	model.position = Vector3(0.0, 0.91 + 0.035 * sin(clock * 3.0), 0.0)
	for i in range(_shoes.size()):
		var phase := _stride + PI * i
		var shoe := _shoes[i]
		shoe.position = Vector3(-0.21 if i == 0 else 0.21, 0.02 + maxf(0.0, sin(phase)) * 0.12 * stride_weight, cos(phase) * 0.17 * stride_weight)
		shoe.rotation.z = sin(phase) * 0.20 * stride_weight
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
