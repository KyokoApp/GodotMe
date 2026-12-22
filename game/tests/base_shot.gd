extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 60: await process_frame
	var player = scene.find_child("Player", true, false)
	player.request_sword_attack()
	for i in 60:
		await process_frame
		if i % 10 == 5: root.get_texture().get_image().save_png("/tmp/out/base_%02d.png" % i)
	quit(0)
