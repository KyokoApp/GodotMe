extends SceneTree

class FakeBootGuard extends Node:
	signal game_ready

var ready_seen := false

func _initialize() -> void:
	call_deferred("run_test")

func run_test() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not ProjectSettings.load_resource_pack(args[0], false):
		_fail("PCK tidak dapat dimuat")
		return
	var guard := FakeBootGuard.new()
	guard.name = "BootGuard"
	guard.game_ready.connect(func() -> void: ready_seen = true)
	root.add_child(guard)
	var scene := load("res://game/main.tscn") as PackedScene
	if scene == null:
		_fail("Scene konten tidak ada")
		return
	root.add_child(scene.instantiate())
	await create_timer(1.0).timeout
	if not ready_seen:
		_fail("Konten tidak mengirim sinyal siap")
		return
	print("OK: PCK konten terisolasi dan sinyal siap")
	quit(0)

func _fail(message: String) -> void:
	printerr("GAGAL: ", message)
	quit(1)
