extends SceneTree
## Visual proof for the maid removal: boot the real game, verify that the
## character screen offers only Zhao, and save two legible screenshots.
var _out := ""
var _failed := false

func _check(ok: bool, label: String) -> void:
	print(("CHECK ok " if ok else "CHECK FAILED ") + label)
	_failed = _failed or not ok

func _step(count := 1) -> void:
	for i in count:
		await physics_frame

func _shot(label: String) -> void:
	if _out.is_empty():
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(label + ".jpg"), 0.92)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(90)
	var player: Node = scene.find_child("Player", true, false)
	var wardrobe: Control = scene.find_child("Wardrobe", true, false)
	_check(player != null and wardrobe != null, "game and wardrobe booted")
	_check(wardrobe.find_child("CharacterMaid", true, false) == null, "no Maid button on the character screen")
	_check(wardrobe.find_child("CharacterZhao", true, false) != null, "Zhao button remains")
	_check(String(player.get("character_id")) == "zhao", "Zhao is the active character")
	_check(player.get("_zhao") != null and String((player.get("_zhao") as Node).get_script().resource_path).ends_with("ZhaoVisual.gd"), "ZhaoVisual drives the body")
	await _shot("01_zhao_dunia")
	wardrobe.open_wardrobe()
	await _step(60)
	_check(wardrobe._panel.visible, "character screen opens")
	await _shot("02_karakter_tanpa_maid")
	if _failed:
		printerr("MAID_REMOVAL_FAILED")
	else:
		print("MAID_REMOVAL_OK")
	quit(1 if _failed else 0)

func _initialize() -> void:
	call_deferred("_run")
