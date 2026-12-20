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
var _shot_timer := 0.0
var _spell_fired := false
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
			# Keep the mage's staff, hat and cape; hide the extra book and wand.
			for item in ["Spellbook", "Spellbook_open", "1H_Wand"]:
				for node in model.find_children(item, "Node3D", true, false):
					node.visible = false
			# A smaller hat keeps the casting pose readable from behind.
			for hat in model.find_children("Mage_Hat", "Node3D", true, false):
				hat.scale *= 0.78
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
	if _shot_timer > 0.0 or not is_on_floor() or _animation == null or not _animation.has_animation("Spellcast_Shoot"):
		return
	_shot_timer = 0.94
	_spell_fired = false
	_shot_direction = Basis(Vector3.UP, _yaw) * Vector3.FORWARD
	_visual.rotation.y = atan2(_shot_direction.x, _shot_direction.z)
	_spawn_cast_ring()

func _physics_process(delta: float) -> void:
	var keyboard := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	var input := keyboard.normalized() if keyboard.length() > 0.0 else move_input
	if _shot_timer > 0.0:
		_shot_timer = maxf(0.0, _shot_timer - delta)
		if not _spell_fired and _shot_timer <= 0.49:
			_spell_fired = true
			_spawn_spell()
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
		_play_animation("Spellcast_Shoot", false)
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

# A short expanding circle gives the cast a readable anticipation beat.
func _spawn_cast_ring() -> void:
	var ring := MeshInstance3D.new()
	ring.name = "MagicCastRing"
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.55
	mesh.outer_radius = 0.59
	mesh.rings = 24
	mesh.ring_segments = 6
	ring.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.45, 0.8, 1.0)
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(ring)
	ring.global_position = global_position + Vector3.UP * 0.04
	ring.scale = Vector3.ONE * 0.35
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector3.ONE * 1.4, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "scale", Vector3.ONE * 0.01, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(ring.queue_free)

# A lightweight spell prototype: brief charge, luminous projectile and fade.
# Visuals are independent of hit/damage logic, which is not implemented yet.
func _spawn_spell() -> void:
	var orb := Node3D.new()
	orb.name = "MagicProjectile"
	get_parent().add_child(orb)
	orb.global_position = global_position + Vector3.UP * 1.3 + _shot_direction * 0.85
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.72, 0.91, 1.0)
	material.emission_enabled = true
	material.emission = Color(0.25, 0.65, 1.0)
	material.emission_energy_multiplier = 1.2
	var sphere := SphereMesh.new()
	sphere.radius = 0.19
	sphere.height = 0.38
	var core := MeshInstance3D.new()
	core.mesh = sphere
	core.material_override = material
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.add_child(core)
	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.albedo_color = Color(0.25, 0.62, 1.0, 0.28)
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = 0.34
	halo_mesh.height = 0.68
	var halo := MeshInstance3D.new()
	halo.mesh = halo_mesh
	halo.material_override = halo_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.add_child(halo)
	orb.scale = Vector3.ONE * 0.35
	var size_tween := orb.create_tween()
	size_tween.tween_property(orb, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	size_tween.tween_interval(0.73)
	size_tween.tween_property(orb, "scale", Vector3.ZERO, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var travel := orb.create_tween()
	travel.tween_property(orb, "global_position", orb.global_position + _shot_direction * 20.0, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	travel.tween_callback(orb.queue_free)

func _orbit(delta: Vector2) -> void:
	_yaw -= delta.x * 0.004
	_pitch = clampf(_pitch - delta.y * 0.003, -0.9, 0.25)
	_update_camera()

func _update_camera() -> void:
	if _pivot != null:
		_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
