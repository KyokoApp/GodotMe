extends SceneTree
## The final UI, exactly as the owner drew it: one small medallion in the corner,
## the round map, the HP banner that grows out of the map's edge (portrait, green
## HP slab and strip, violet ULT bar, the numbers, the four shards), the four grey
## round action buttons with white glyphs lifted from the picture and no outline,
## the bag and round emblem in the top right corner, and the cream settings panel.
##
## Only the shots that matter are captured: the finished HUD and the panel.
##   godot --path game --fixed-fps 60 --script res://tests/hud_review.gd -- OUT
var _player: CharacterBody3D
var _world: Node3D
var _map: Control
var _overlay: Control
var _settings: Node
var _out := ""
var _failed := false


func _initialize() -> void:
	call_deferred("_run")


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
	root.get_texture().get_image().save_png(_out.path_join(label + ".png"))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(90)
	_player = scene.find_child("Player", true, false)
	_world = _player.get_parent()
	_map = scene.find_child("MiniMap", true, false)
	_overlay = scene.find_child("TouchOverlay", true, false)
	_settings = scene.find_child("Settings", true, false)

	# ------------------------------------------------------------- the pieces ---
	_check(_overlay._icons.has("portrait") and _overlay._icons.has("glyph_attack") and _overlay._icons.has("disc_action"), "the painted HUD art is loaded")
	_check(_overlay._icons.has("shard") and _overlay._icons.has("knob") and _overlay._icons.has("disc_stick"), "the shard, the knob and the stick face are loaded")
	_check(_overlay._icons.has("glyph_ult") and _overlay._icons.has("glyph_skill") and _overlay._icons.has("glyph_dash"), "all four button glyphs are loaded")
	_check(_map != null and _map._picture != null, "the round map has its picture")
	_check(_overlay._parts.has("status") and _overlay._parts.has("medal") and not _overlay._parts.has("goals"), "the banner and the medallion, and no destination card")
	_check(scene.find_child("AutoAimButton", true, false) == null, "no auto aim switch")

	# ------------------------------------------------------------- the layout ---
	var unit: float = _overlay._u
	var map_center: Vector2 = _map.get_global_rect().get_center()
	_check(map_center.distance_to(Vector2(182.0, 116.0) * unit) < 42.0, "the round map sits top left (%.0f, %.0f)" % [map_center.x, map_center.y])
	var medal: Rect2 = _overlay._parts.medal._area
	var med_center: Vector2 = medal.position + medal.size * 0.5
	_check(med_center.distance_to(Vector2(81.0, 45.0) * unit) < 26.0, "the small medallion sits in the corner beside the map (%.0f, %.0f)" % [med_center.x, med_center.y])
	var banner: Rect2 = _overlay._parts.status._area
	var disc: Rect2 = _overlay._parts.atk._area
	_check(banner.position.x < disc.position.x and banner.position.y < disc.position.y, "the banner reaches in from the map at the top left")
	# The banner is one piece with the plate: portrait, HP slab and strip, ULT bar.
	var box: Rect2 = _overlay.PORTRAIT_BOX
	_check(box.position.x > 300.0 and box.size.x > 150.0 and box.end.y > 100.0, "the portrait fills the deep part of the plate")
	_check(_overlay.HP_STRIP[0].x <= _overlay.HP_SLAB[2].x, "the HP slab runs on into its strip without a seam")
	_check(_overlay.HP_STRIP[0].y == _overlay.ULT_BAR[0].y - 16.0, "the ULT bar lies under the strip")
	_check(_overlay.ULT_BAR[1].x - _overlay.ULT_BAR[0].x > _overlay.HP_STRIP[4].x - _overlay.HP_STRIP[0].x - 12.0, "the ULT bar runs the length of the strip")

	# ------------------------------------------------------------- the buttons ---
	var view: Vector2 = _overlay.size
	var atk: Vector2 = _player.sword_button_center(view)
	var ult: Vector2 = _player.ult_button_center(view)
	var dash: Vector2 = _player.evade_button_center(view)
	var skill: Vector2 = _player.skill_button_center(view)
	_check(ult.x > atk.x and dash.x > atk.x and skill.x < atk.x, "ULT and DASH sit right of ATTACK, SKILL left of it")
	_check(ult.y < dash.y and absf(ult.x - dash.x) < 2.0, "ULT is straight above DASH")
	_check(dash.y > atk.y and ult.y < atk.y and skill.y > atk.y, "ATTACK stands between them")
	_check(not _overlay._parts.interact.visible, "no fifth button is always on screen")
	_check(_player.hud_button_at(atk, view) == "atk" and _player.hud_button_at(skill, view) == "skill", "the drawn circle is the touch area (attack, skill)")
	_check(_player.hud_button_at(dash, view) == "evade" and _player.hud_button_at(ult, view) == "ult", "the drawn circle is the touch area (dash, ult)")
	var gear: Control = scene.find_child("SettingsGear", true, false)
	_check(gear != null and gear.get_global_rect().get_center().x > view.x - 200.0, "the gear sits in the top right corner")
	var top: Control = scene.find_child("OpenCharacter", true, false)
	_check(top != null and top.get_global_rect().get_center().x < gear.get_global_rect().get_center().x, "the character icon sits left of the gear")

	# ---------------------------------------------------------------- the shot ---
	await _step(10)
	await _shot("01_hud")

	# -------------------------------------------------------------- the panel ---
	_check(_settings != null, "the settings panel is in the HUD")
	if _settings != null:
		_settings.call("open_panel")
		await _step(24)
		_check(_player.settings_open and _settings._panel.visible, "the gear opens the settings")
		await _shot("02_pengaturan")
		# Every setting on the card works and is written down.
		var before: Dictionary = _settings._values.duplicate()
		_settings.call("_changed", "quality", 2)
		await _step(4)
		var written: Dictionary = load("res://game/GameSettings.gd").load_values()
		_check(int(written.get("quality", -1)) == 2, "a setting is written to disk at once")
		_check(is_equal_approx(get_root().get_viewport().scaling_3d_scale, 1.0), "and it takes effect on the picture")
		_settings.call("_changed", "quality", int(before.quality))
		await _step(4)
		_settings.call("close_panel")
		await _step(16)
		_check(not _player.settings_open and not _settings._panel.visible, "and closes again")

	# ------------------------------------------------- the same screen, flat ---
	# The world is taken away and the clear colour is set to the owner's own
	# background, so this shot can be laid over his picture and measured.
	var hud_root := scene.find_child("HUDRoot", true, false) as Control
	print("LAYOUT screen=", root.size, " hud_root=", hud_root.size, " overlay=", _overlay.size, " panel_view=", _settings.get_viewport_rect(), " unit=", _overlay._u, " map=", _map.size, " map_rect=", _map.get_global_rect())
	if hud_root != null:
		var card := ColorRect.new()
		card.name = "FlatCard"
		card.color = Color8(176, 187, 198)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.size = _overlay.size
		hud_root.add_child(card)
		hud_root.move_child(card, 0)
	await _step(8)
	await _shot("03_hud_flat")

	# ------------------------------------------------------- the phone screen ---
	root.size = Vector2i(2400, 1080)
	await _step(16)
	await _shot("04_hud_2400x1080")
	print("UI_REVIEW_FAILED" if _failed else "UI_REVIEW_OK")
	quit(1 if _failed else 0)
