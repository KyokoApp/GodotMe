extends CharacterBody3D
## Prototype third-person controller. Touch: left stick to move, drag the right
## half to orbit, tap the lower-right button to jump. Desktop: WASD/arrows,
## Space, and drag with the left mouse button to orbit.

const MODEL := "res://game/characters/traveller.glb"
const SPEED := 4.8
const ACCEL := 18.0
const GRAVITY := 20.0
const JUMP_SPEED := 6.5
const STICK_RADIUS := 65.0

var world_radius := 17.2
var move_input := Vector2.ZERO
var stick_center := Vector2.ZERO
var stick_knob := Vector2.ZERO
var stick_touch := -1
var look_touch := -1
var _jump_requested := false
var _mouse_looking := false
var _yaw := 0.0
var _pitch := -0.20
var _pivot: Node3D
var _visual: Node3D
var _animation: AnimationPlayer
var _active_animation := ""
var _was_on_floor := false
var _landing_time := 0.0
var _bow: Node3D
var _shot_timer := 0.0
var _arrow_fired := false
var _shot_direction := Vector3.FORWARD

func _ready() -> void:
	var hitbox := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.65
	hitbox.shape = capsule
	hitbox.position.y = 0.825
	add_child(hitbox)

	_visual = Node3D.new()
	_visual.name = "CharacterVisual"
	_visual.rotation.y = PI
	add_child(_visual)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var result := doc.append_from_buffer(FileAccess.get_file_as_bytes(MODEL), "", state)
	if result == OK:
		var model := doc.generate_scene(state) as Node3D
		if model != null:
			model.name = "TravellerModel"
			_visual.add_child(model)
			# KayKit packs every weapon on the rig, visible by default.
			for item in ["Knife", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable", "Rogue_Cape"]:
				for node in model.find_children(item, "Node3D", true, false):
					node.visible = false
			var weapon_slots := model.find_children("2H_Crossbow", "Node3D", true, false)
			if not weapon_slots.is_empty():
				var crossbow := weapon_slots[0] as Node3D
				_bow = Node3D.new()
				_bow.name = "PrototypeBow"
				crossbow.get_parent().add_child(_bow)
				_bow.transform = crossbow.transform
				_create_bow(_bow)
				_bow.visible = false
			var players := model.find_children("*", "AnimationPlayer", true, false)
			if not players.is_empty():
				_animation = players[0] as AnimationPlayer
				_play_animation("Idle")
	else:
		push_error("Model karakter gagal dimuat: %d" % result)

	_pivot = Node3D.new()
	_pivot.name = "CameraRig"
	_pivot.position.y = 1.35
	add_child(_pivot)
	var spring := SpringArm3D.new()
	spring.name = "SpringArm"
	spring.spring_length = 5.0
	spring.margin = 0.15
	_pivot.add_child(spring)
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 60.0
	camera.near = 0.1
	camera.far = 180.0
	camera.current = true
	spring.add_child(camera)
	_update_camera()

func set_move_input(value: Vector2) -> void:
	move_input = value.limit_length(1.0)

func request_jump() -> void:
	_jump_requested = true

func request_shot() -> void:
	if _shot_timer > 0.0 or not is_on_floor() or _animation == null or not _animation.has_animation("2H_Ranged_Shoot"):
		return
	_shot_timer = 1.07
	_arrow_fired = false
	_shot_direction = Basis(Vector3.UP, _yaw) * Vector3.FORWARD
	_visual.rotation.y = atan2(_shot_direction.x, _shot_direction.z)
	if _bow != null:
		_bow.visible = true

func _physics_process(delta: float) -> void:
	var keyboard := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	var input := keyboard.normalized() if keyboard.length() > 0.0 else move_input
	if _shot_timer > 0.0:
		_shot_timer = maxf(0.0, _shot_timer - delta)
		if not _arrow_fired and _shot_timer <= 0.58:
			_arrow_fired = true
			_spawn_arrow()
		if _shot_timer <= 0.0 and _bow != null:
			_bow.visible = false
		input = Vector2.ZERO
	var direction := Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)
	velocity.x = move_toward(velocity.x, direction.x * SPEED, ACCEL * delta)
	velocity.z = move_toward(velocity.z, direction.z * SPEED, ACCEL * delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif _jump_requested:
		velocity.y = JUMP_SPEED
	_jump_requested = false
	move_and_slide()
	# The playable area is circular even though the visual horizon continues.
	var horizontal := Vector2(position.x, position.z).limit_length(world_radius)
	position.x = horizontal.x
	position.z = horizontal.y
	if direction.length_squared() > 0.01:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(direction.x, direction.z), minf(1.0, delta * 12.0))
	var grounded := is_on_floor()
	if grounded and not _was_on_floor and velocity.y <= 0.0:
		_landing_time = 0.22
	_was_on_floor = grounded
	if _shot_timer > 0.0:
		_play_animation("2H_Ranged_Shoot", false)
	elif not grounded:
		_landing_time = 0.0
		_play_animation("Jump_Start" if velocity.y > 0.0 else "Jump_Idle", false)
	elif _landing_time > 0.0:
		_landing_time -= delta
		_play_animation("Jump_Land", false)
	elif direction.length_squared() > 0.01:
		_play_animation("Walking_A" if input.length() < 0.55 else "Running_A")
	else:
		_play_animation("Idle")

func _play_animation(anim_name: String, looping: bool = true) -> void:
	if _animation == null or anim_name == _active_animation:
		return
	if _animation.has_animation(anim_name):
		var animation := _animation.get_animation(anim_name)
		animation.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
		_animation.play(anim_name, 0.15)
		_active_animation = anim_name

func _input(event: InputEvent) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.x < viewport_size.x * 0.46 and touch.position.y > viewport_size.y * 0.40 and stick_touch == -1:
				stick_touch = touch.index
				stick_center = touch.position
				stick_knob = touch.position
			elif touch.position.distance_to(Vector2(viewport_size.x - 195, viewport_size.y - 185)) <= 48:
				request_shot()
			elif touch.position.x > viewport_size.x * 0.82 and touch.position.y > viewport_size.y * 0.72:
				request_jump()
			elif touch.position.x >= viewport_size.x * 0.46 and touch.position.y > 85 and look_touch == -1:
				look_touch = touch.index
		else:
			if touch.index == stick_touch:
				stick_touch = -1
				set_move_input(Vector2.ZERO)
			elif touch.index == look_touch:
				look_touch = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == stick_touch:
			var offset := (drag.position - stick_center).limit_length(STICK_RADIUS)
			stick_knob = stick_center + offset
			set_move_input(offset / STICK_RADIUS)
		elif drag.index == look_touch:
			_orbit(drag.relative)
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_SPACE:
				request_jump()
			elif key.keycode == KEY_F:
				request_shot()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_mouse_looking = button.pressed and button.position.x > viewport_size.x * 0.46
	elif event is InputEventMouseMotion and _mouse_looking:
		_orbit((event as InputEventMouseMotion).relative)

# The included rig has ranged clips but no bow, so the prototype bow is
# assembled from simple geometry and attached to its existing hand slot.
func _create_bow(bow: Node3D) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.48, 0.27, 0.12)
	wood.roughness = 0.9
	var string_mat := StandardMaterial3D.new()
	string_mat.albedo_color = Color(0.93, 0.84, 0.64)
	var points := [Vector3(0, -0.62, 0.14), Vector3(0, -0.35, 0.02), Vector3.ZERO, Vector3(0, 0.35, 0.02), Vector3(0, 0.62, 0.14)]
	for i in range(points.size() - 1):
		_add_rod(bow, points[i], points[i + 1], 0.028, wood)
	_add_rod(bow, points[0], points[4], 0.006, string_mat)

func _add_rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 6
	var rod := MeshInstance3D.new()
	rod.mesh = mesh
	rod.material_override = material
	rod.position = (a + b) * 0.5
	rod.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	parent.add_child(rod)

func _spawn_arrow() -> void:
	var arrow := Node3D.new()
	arrow.name = "ShotArrow"
	get_parent().add_child(arrow)
	arrow.global_position = global_position + Vector3.UP * 1.05 + _shot_direction * 0.65
	arrow.rotation.y = atan2(_shot_direction.x, _shot_direction.z)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.67, 0.49, 0.29)
	_add_rod(arrow, Vector3(0, 0, -0.38), Vector3(0, 0, 0.38), 0.018, wood)
	var point_mat := StandardMaterial3D.new()
	point_mat.albedo_color = Color(0.78, 0.83, 0.91)
	_add_rod(arrow, Vector3(0, 0, 0.37), Vector3(0, 0, 0.52), 0.035, point_mat)
	var tween := arrow.create_tween()
	tween.tween_property(arrow, "global_position", arrow.global_position + _shot_direction * 22.0, 1.1)
	tween.tween_callback(arrow.queue_free)

func _orbit(delta: Vector2) -> void:
	_yaw -= delta.x * 0.004
	_pitch = clampf(_pitch - delta.y * 0.003, -0.9, 0.25)
	_update_camera()

func _update_camera() -> void:
	if _pivot != null:
		_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
