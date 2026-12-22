extends Node3D
## A small hovering cube follows the player's shoulder. Only its mesh spins;
## the tracking node and projectile aim remain independent of that spin.
const FOLLOW_OFFSET := Vector3(0.48, 1.40, 0.15)
const ATTACK_DURATION := 0.875
const CUBE_SIZE := 0.18
const TO_HAND_TIME := 0.24
const HAND_HOLD_TIME := 2.0
const RETURN_TIME := 0.40
# hand_r is the wrist; the middle-finger root is approximately the knuckle.
# Keep at least 10 cm from the knuckle even at the cube's widest rotation.
const FIST_GAP := 0.10
const CUBE_MAX_RADIUS := CUBE_SIZE * 0.8660254 # half the box diagonal
enum HandState { FOLLOW, TO_HAND, HAND, HOLD, RETURN }
var owner_player: CharacterBody3D
var model: MeshInstance3D
var attack_left := 0.0
var clock := 0.0
var ready_model := false
var hand_state := HandState.FOLLOW
var _transition_start := Vector3.ZERO
var _transition_elapsed := 0.0
var _hold_left := 0.0
var _hand_attachment: BoneAttachment3D
var _hand_offset := Vector3(0, 0.36, 0)
var _hold_pending := false
var _random := RandomNumberGenerator.new()
var _axis := Vector3(0.6, 0.8, 0.1).normalized()
var _next_axis := Vector3(0.1, 0.7, 0.7).normalized()
var _axis_time := 0.0
var _charging := false
var _charge := 0.0
var _glow := 0.0
var _slash_recording := false
var _slash_points: Array[Dictionary] = []
var _slash_mesh: MeshInstance3D
var _slash_material: StandardMaterial3D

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
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.65, 1.0)
	mat.emission_energy_multiplier = 0.0
	model.material_override = mat
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
	_add_ink_details()
	position = _desired_offset()
	rotation.y = _player_facing_yaw()
	# Apply after Player copies animation to the selected skin skeleton.
	process_priority = 110
	ready_model = true
	bind_right_hand(owner_player.call("visible_hand_skeleton"))

# A single multimesh supplies the 12 black outlines; cracks are one small
# double-sided mesh, parented to the cube so they rotate with it.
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

func _player_facing_yaw() -> float:
	var visual := owner_player.get_node_or_null("CharacterVisual") as Node3D
	return visual.rotation.y if visual != null else PI

func _desired_offset() -> Vector3:
	return Basis(Vector3.UP, _player_facing_yaw()) * FOLLOW_OFFSET + Vector3.UP * (0.025 * sin(clock * 3.0))

func _physics_process(delta: float) -> void:
	if not ready_model or not is_instance_valid(owner_player):
		return
	visible = not owner_player.get("wardrobe_open")
	# The visual can be parented to the skeleton, so it needs its own visibility.
	model.visible = not owner_player.get("wardrobe_open")
	clock += delta
	if hand_state == HandState.FOLLOW:
		position = _desired_offset()
	rotation.y = _player_facing_yaw()
	_axis_time -= delta
	if _axis_time <= 0.0:
		_next_axis = Vector3(_random.randf_range(-1, 1), _random.randf_range(-1, 1), _random.randf_range(-1, 1)).normalized()
		if _next_axis.length_squared() < 0.1:
			_next_axis = Vector3.UP
		_axis_time = _random.randf_range(1.0, 2.0)
	_axis = _axis.lerp(_next_axis, 1.0 - exp(-0.6 * delta)).normalized()
	if _charging:
		_charge = minf(1.0, _charge + delta / 2.5)
	_glow = lerpf(_glow, _charge if _charging else 0.0, 1.0 - exp(-delta * (3.0 if _charging else 5.0)))
	var mat := model.material_override as StandardMaterial3D
	mat.emission_energy_multiplier = _glow * 2.8
	mat.albedo_color = Color(0.56, 0.57, 0.59).lerp(Color(0.75, 0.9, 1.0), _glow * 0.7)
	if _axis.length_squared() > 0.1:
		model.rotate(_axis, delta * (1.4 + 8.0 * smoothstep(0.0, 1.0, _charge if _charging else 0.0)))
	if attack_left > 0.0:
		attack_left = maxf(0.0, attack_left - delta)

func begin_attack(_direction: Vector3) -> bool:
	if not ready_model or attack_left > 0.0 or not is_instance_valid(owner_player):
		return false
	attack_left = ATTACK_DURATION
	return true

func start_charge() -> void:
	_charging = true
	_charge = 0.0

func release_charge() -> void:
	_charging = false
	_slash_recording = true
	_slash_points.clear()
	_ensure_slash_mesh()

func cancel_charge() -> void:
	_charging = false
	_charge = 0.0
	_slash_recording = false

func _ensure_slash_mesh() -> void:
	if is_instance_valid(_slash_mesh):
		return
	_slash_mesh = MeshInstance3D.new()
	_slash_mesh.name = "SwordSlashTrail"
	_slash_mesh.top_level = true
	_slash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slash_material = StandardMaterial3D.new()
	_slash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_slash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_slash_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_slash_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_slash_material.vertex_color_use_as_albedo = true
	_slash_mesh.material_override = _slash_material
	add_child(_slash_mesh)
	_slash_mesh.global_transform = Transform3D.IDENTITY

# A tapered ribbon follows actual cube movement, so it never invents a sword
# or turns the avatar. Samples live in world space and fade individually.
func _update_slash(delta: float) -> void:
	for point in _slash_points:
		point.age += delta
	while not _slash_points.is_empty() and _slash_points[0].age > 0.22:
		_slash_points.pop_front()
	if _slash_recording and is_instance_valid(model) and model.is_visible_in_tree():
		var pos := model.global_position
		if _slash_points.is_empty() or pos.distance_to(_slash_points.back().position) > 0.015:
			_slash_points.append({"position": pos, "age": 0.0})
	if not is_instance_valid(_slash_mesh):
		return
	if _slash_points.size() < 2:
		_slash_mesh.mesh = null
		return
	var camera := get_viewport().get_camera_3d()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Share each vertex's direction between adjacent segments to avoid sharp
	# wedges when the animated hand changes direction between samples.
	var sides: Array[Vector3] = []
	for i in range(_slash_points.size()):
		var previous: Vector3 = _slash_points[maxi(0, i - 1)].position
		var next: Vector3 = _slash_points[mini(_slash_points.size() - 1, i + 1)].position
		var current: Vector3 = _slash_points[i].position
		var tangent := (next - previous).normalized()
		var view: Vector3 = ((camera.global_position - current).normalized() if camera else Vector3.FORWARD)
		var side := tangent.cross(view).normalized()
		if side.length_squared() < 0.01:
			side = sides.back() if not sides.is_empty() else Vector3.UP
		if not sides.is_empty() and sides.back().dot(side) < 0.0:
			side = -side
		sides.append(side)
	for i in range(_slash_points.size() - 1):
		var a: Dictionary = _slash_points[i]
		var b: Dictionary = _slash_points[i + 1]
		var wa: float = 0.12 * (1.0 - a.age / 0.22)
		var wb: float = 0.12 * (1.0 - b.age / 0.22)
		var ca := Color(0.42, 0.78, 1.0, 0.65 * (1.0 - a.age / 0.22))
		var cb := Color(0.72, 0.93, 1.0, 0.65 * (1.0 - b.age / 0.22))
		for vertex in [[a.position - sides[i] * wa, ca], [a.position + sides[i] * wa, ca], [b.position - sides[i + 1] * wb, cb], [b.position - sides[i + 1] * wb, cb], [a.position + sides[i] * wa, ca], [b.position + sides[i + 1] * wb, cb]]:
			surface.set_color(vertex[1])
			surface.add_vertex(vertex[0])
	_slash_mesh.mesh = surface.commit()

func muzzle_position() -> Vector3:
	return model.global_position if is_instance_valid(model) else global_position

func facing_direction() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()

# hand_r's positive local Y points from wrist toward the middle-finger root in
# each supplied rig. Bind to the *visible* rig, not the hidden mannequin.
func bind_right_hand(rig: Skeleton3D) -> void:
	if not is_instance_valid(model):
		return
	reset_hand_follow()
	if is_instance_valid(_hand_attachment):
		_hand_attachment.queue_free()
	_hand_attachment = null
	if not is_instance_valid(rig) or rig.find_bone("hand_r") < 0:
		return
	var finger := rig.find_bone("middle_01_r")
	var wrist_to_knuckle := 0.10
	if finger >= 0:
		wrist_to_knuckle = maxf(0.0, rig.get_bone_rest(finger).origin.y)
	_hand_offset = Vector3(0, wrist_to_knuckle + FIST_GAP + CUBE_MAX_RADIUS, 0)
	_hand_attachment = BoneAttachment3D.new()
	_hand_attachment.name = "CubeRightHandAttachment"
	_hand_attachment.bone_name = "hand_r"
	rig.add_child(_hand_attachment)

func hand_target_world_position() -> Vector3:
	return _hand_attachment.to_global(_hand_offset) if is_instance_valid(_hand_attachment) else global_position

# Preserve the cube's world transform during parenting changes. The tracking
# root stays independent so movement and the projectile aim never inherit hand rotation.
func _detach_visual() -> void:
	if not is_instance_valid(model) or model.get_parent() == self:
		return
	var prior := model.global_transform
	model.reparent(self, true)
	global_position = prior.origin
	model.position = Vector3.ZERO
	model.global_basis = prior.basis

func _attach_visual() -> void:
	if not is_instance_valid(_hand_attachment) or model.get_parent() == _hand_attachment:
		return
	var prior_basis := model.global_basis
	model.reparent(_hand_attachment, true)
	model.position = _hand_offset
	model.global_basis = prior_basis

func begin_hand_follow() -> void:
	if not ready_model or not is_instance_valid(_hand_attachment):
		return
	_hold_left = 0.0
	_hold_pending = false
	if model.get_parent() == _hand_attachment:
		hand_state = HandState.HAND
		return
	_transition_start = position
	_transition_elapsed = 0.0
	hand_state = HandState.TO_HAND

func finish_hand_follow() -> void:
	_slash_recording = false
	if hand_state == HandState.TO_HAND:
		# If an attack is interrupted before arrival, finish the transition first.
		_hold_pending = true
	elif hand_state == HandState.HAND or hand_state == HandState.HOLD:
		hand_state = HandState.HOLD
		_hold_left = HAND_HOLD_TIME

func reset_hand_follow() -> void:
	_detach_visual()
	hand_state = HandState.FOLLOW
	_hold_pending = false
	_hold_left = 0.0
	position = _desired_offset()

func _process(delta: float) -> void:
	if not ready_model or not is_instance_valid(owner_player):
		return
	_update_slash(delta)
	if hand_state == HandState.FOLLOW:
		return
	var hand: Vector3 = owner_player.to_local(hand_target_world_position())
	if hand_state == HandState.TO_HAND:
		_transition_elapsed = minf(TO_HAND_TIME, _transition_elapsed + delta)
		var weight := smoothstep(0.0, 1.0, _transition_elapsed / TO_HAND_TIME)
		# Arcing, banked travel rather than a rigid straight-line slide.
		position = _transition_start.lerp(hand, weight) + Vector3.UP * (sin(weight * PI) * 0.12)
		model.rotate_object_local(Vector3.FORWARD, sin(weight * PI) * delta * 2.0)
		if _transition_elapsed >= TO_HAND_TIME:
			_attach_visual()
			if _hold_pending:
				hand_state = HandState.HOLD
				_hold_left = HAND_HOLD_TIME
				_hold_pending = false
			else:
				hand_state = HandState.HAND
	elif hand_state == HandState.HAND:
		position = hand
	elif hand_state == HandState.HOLD:
		position = hand
		_hold_left -= delta
		if _hold_left <= 0.0:
			_detach_visual()
			_transition_start = position
			_transition_elapsed = 0.0
			hand_state = HandState.RETURN
	elif hand_state == HandState.RETURN:
		_transition_elapsed = minf(RETURN_TIME, _transition_elapsed + delta)
		var weight := smoothstep(0.0, 1.0, _transition_elapsed / RETURN_TIME)
		position = _transition_start.lerp(_desired_offset(), weight)
		if _transition_elapsed >= RETURN_TIME:
			hand_state = HandState.FOLLOW
