extends SceneTree

# Dijalankan dengan --path direktori host kosong agar resource hanya berasal dari PCK.
class FakeBootGuard extends Node:
	signal game_ready

var ready_seen := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not ProjectSettings.load_resource_pack(args[0], false):
		_fail("PCK tidak dapat dimuat")
		return
	if not ResourceLoader.exists("res://game/main.tscn", "PackedScene"):
		_fail("res://game/main.tscn tidak ada di PCK")
		return
	var packed := ResourceLoader.load("res://game/main.tscn") as PackedScene
	if packed == null:
		_fail("main.tscn tidak tersedia dalam PCK")
		return
	var guard := FakeBootGuard.new()
	guard.name = "BootGuard"
	guard.game_ready.connect(func() -> void: ready_seen = true)
	root.add_child(guard)
	var game := packed.instantiate()
	root.add_child(game)
	await create_timer(0.3).timeout
	var player := game.get_node_or_null("Player") as CharacterBody3D
	var camera := game.get_node_or_null("Camera3D") as Camera3D
	var joystick := game.get_node_or_null("HUD/Joystick") as Control
	if not ready_seen or player == null or camera == null or not camera.is_current() or joystick == null:
		_fail("Sinyal siap, pemain, kamera, atau joystick tidak aktif")
		return
	var start := player.global_position
	var camera_start := camera.global_position
	var touch := InputEventScreenTouch.new()
	touch.index = 1
	touch.pressed = true
	touch.position = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5 + Vector2(0, -joystick.size.y * 0.3))
	joystick.call("_input", touch)
	await create_timer(0.5).timeout
	if player.global_position.distance_to(start) < 0.1:
		_fail("Joystick tidak menggerakkan pemain")
		return
	if camera.global_position.distance_to(camera_start) < 0.1:
		_fail("Kamera tidak mengikuti pemain")
		return
	var animation := player.get_node("AnimationTree") as AnimationTree
	var playback := animation.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if playback == null or playback.get_current_node() != &"lari":
		_fail("Animasi lari tidak aktif")
		return
	touch.pressed = false
	joystick.call("_input", touch)
	if joystick.call("get_direction") != Vector2.ZERO:
		_fail("Joystick tidak kembali ke tengah")
		return
	await create_timer(0.6).timeout
	if playback.get_current_node() != &"idle" or player.velocity.length() > 0.1:
		_fail("Pemain tidak melambat atau animasi idle tidak aktif")
		return
	for test_case in [[KEY_W, Vector3.FORWARD], [KEY_A, Vector3.LEFT], [KEY_S, Vector3.BACK], [KEY_D, Vector3.RIGHT]]:
		var keyboard_start := player.global_position
		var key := InputEventKey.new()
		key.physical_keycode = test_case[0]
		key.pressed = true
		Input.parse_input_event(key)
		await create_timer(0.35).timeout
		key.pressed = false
		Input.parse_input_event(key)
		var displacement := player.global_position - keyboard_start
		if displacement.dot(test_case[1]) < 0.1:
			_fail("Input fisik WASD tidak bergerak sesuai arah")
			return
		await create_timer(0.4).timeout
	# Jari kamera tidak merebut jari joystick; rotasi mengubah arah gerak.
	var look := InputEventScreenTouch.new()
	look.index = 2
	look.pressed = true
	look.position = Vector2(root.get_visible_rect().size.x * 0.8, 200)
	camera.call("_input", look)
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.relative = Vector2(-260, 0)
	camera.call("_input", drag)
	look.pressed = false
	camera.call("_input", look)
	await physics_frame
	await physics_frame
	var camera_forward := -camera.global_basis.z
	camera_forward.y = 0
	camera_forward = camera_forward.normalized()
	if absf(camera_forward.x) < 0.5:
		_fail("Geseran kanan tidak memutar kamera")
		return
	var rotated_start := player.global_position
	touch.pressed = true
	joystick.call("_input", touch)
	await create_timer(0.5).timeout
	var moved := player.global_position - rotated_start
	touch.pressed = false
	joystick.call("_input", touch)
	if moved.dot(camera_forward) < 0.1:
		_fail("Joystick tidak mengikuti arah kamera")
		return
	print("OK: PCK terisolasi, sinyal siap, kamera putar, joystick relatif, WASD, idle dan lari")
	quit(0)

func _fail(message: String) -> void:
	printerr("GAGAL: ", message)
	quit(1)
