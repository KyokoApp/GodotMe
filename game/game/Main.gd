extends Control
## Re - Traveller : boot shell (Project B).
##
## Until Phase 2 adds actors, this is the game's front door: it boots the first
## HD-2D diorama, applies the tilt-shift pass and shows the themed HUD. It also
## keeps the two obligations of the pack contract:
##   1. report a healthy boot to the launcher (user://retraveller/boot_ok.json)
##   2. load every texture off the pack at runtime (no .import files exist)
##
## The sample screen's honesty note stays: this is still engine work, not a world
## with people in it.

const DIORAMA := "res://game/world/Diorama.tscn"
const WORLD_SCRIPT = preload("res://game/world/Diorama.gd")
const TILT_SHIFT := "res://game/world/tiltshift.gdshader"

const FONT_BODY := "res://game/assets/PixelifySans.woff2"
const FONT_TITLE := "res://game/assets/PixelifySans-SemiBold.woff2"
const PARCH := "res://game/assets/parchment.png"
const CREST := "res://game/assets/crest.png"

const INK := Color(0.17, 0.12, 0.09)
const INK_SOFT := Color(0.36, 0.28, 0.20)
const BRASS := Color(0.78, 0.62, 0.33)
const CREAM := Color(0.98, 0.94, 0.86)

var _font_body: Font
var _font_title: Font
var _hud: CanvasLayer
var _hint: Label
var _diorama: Node3D


func _ready() -> void:
	if FileAccess.file_exists("res://game/FAIL_BOOT"):
		printerr("[GAME] Penanda kerusakan ditemukan, sengaja gagal boot.")
		OS.crash("Simulasi paket rusak (FAIL_BOOT)")

	_report_healthy_boot()
	_font_body = _font(FONT_BODY, 1)
	_font_title = _font(FONT_TITLE, 3)
	_build_world()
	_build_hud()
	_fade_in()
	_maybe_capture_or_quit()


func _process(_delta: float) -> void:
	if _hint != null and _diorama != null and is_instance_valid(_diorama.get("player")):
		_hint.visible = not bool(_diorama.get("player").get("skill_menu_open"))

# ------------------------------------------------------------------ world ----
func _build_world() -> void:
	if ResourceLoader.exists(DIORAMA):
		_diorama = load(DIORAMA).instantiate() as Node3D
		add_child(_diorama)
	else:
		# A missing world pack must not look like a crash: say it plainly.
		_diorama = null

# -------------------------------------------------------------------- hud ----
func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.name = "HUD"
	_hud.layer = 2
	add_child(_hud)

	var root := Control.new()
	root.name = "HUDRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(root)
	# CanvasLayer has no Control parent to size against: use the viewport,
	# and keep the overlay aligned when the device rotates/resizes.
	root.size = get_viewport().get_visible_rect().size
	get_viewport().size_changed.connect(func() -> void:
		if is_instance_valid(root):
			root.size = get_viewport().get_visible_rect().size)

	# North-up minimap replaces the old area title plaque.
	if _diorama != null:
		var minimap := Control.new()
		minimap.set_script(load("res://game/world/MiniMap.gd"))
		minimap.set("player", _diorama.get("player"))
		minimap.set("world_radius", WORLD_SCRIPT.WORLD_RADIUS)
		minimap.set("coastline", WORLD_SCRIPT.coast_outline())
		root.add_child(minimap)
	else:
		var error_label := Label.new()
		error_label.text = "Dunia tidak termuat"
		error_label.position = Vector2(24, 24)
		root.add_child(error_label)

	# Mouse-transparent controls mirror the touch input owned by the player.
	if _diorama != null:
		var overlay_script = load("res://game/characters/TouchOverlay.gd")
		var overlay := Control.new()
		overlay.set_script(overlay_script)
		overlay.set("player", _diorama.get("player"))
		root.add_child(overlay)

	# --- back to the launcher, top right
	var back := Button.new()
	back.text = "Peluncur"
	var back_style := StyleBoxFlat.new()
	back_style.bg_color = Color(0.04, 0.06, 0.08, 0.60)
	back_style.border_color = Color(0.88, 0.93, 0.95, 0.50)
	back_style.set_border_width_all(1)
	back_style.set_corner_radius_all(22)
	back.add_theme_stylebox_override("normal", back_style)
	back.add_theme_stylebox_override("hover", back_style)
	back.add_theme_stylebox_override("pressed", back_style)
	back.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	back.add_theme_font_size_override("font_size", 16)
	back.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	back.custom_minimum_size = Vector2(150, 46)
	back.anchor_left = 1.0
	back.anchor_right = 1.0
	back.anchor_top = 0.0
	back.anchor_bottom = 0.0
	back.offset_left = -176.0
	back.offset_right = -26.0
	back.offset_top = 24.0
	back.offset_bottom = 70.0
	back.pressed.connect(_on_back_pressed)
	root.add_child(back)

	# --- one-time control hint near the bottom centre
	_hint = Label.new()
	_hint.text = "Gerak: hadapkan karakter · tahan serang · lepas untuk lempar"
	_hint.add_theme_font_override("font", _font_body)
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", CREAM)
	_hint.add_theme_color_override("font_shadow_color", Color(0.05, 0.03, 0.02, 0.9))
	_hint.add_theme_constant_override("shadow_offset_y", 2)
	_hint.add_theme_constant_override("shadow_outline_size", 4)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.anchor_left = 0.0
	_hint.anchor_right = 1.0
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = 180.0
	_hint.offset_right = -180.0
	_hint.offset_top = -116.0
	_hint.offset_bottom = -88.0
	root.add_child(_hint)
	var tw := create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(_hint, "modulate:a", 0.0, 1.2)
	_add_wardrobe(root)

# Character customization restored alongside the original mobile HUD.
func _add_wardrobe(root: Control) -> void:
	if _diorama != null:
		var wardrobe := Control.new()
		wardrobe.set_script(load("res://game/characters/Wardrobe.gd"))
		wardrobe.set("player", _diorama.get("player"))
		root.add_child(wardrobe)

func _on_back_pressed() -> void:
	var tree := get_tree()
	await _fade_out()
	tree.change_scene_to_file("res://scenes/Launcher.tscn")


# ---------------------------------------------------------------- curtain ----
func _fade_in() -> void:
	var curtain := _make_curtain()
	add_child(curtain)
	var tw := create_tween()
	tw.tween_property(curtain, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(curtain.queue_free)


func _fade_out() -> void:
	var curtain := _make_curtain()
	curtain.modulate.a = 0.0
	add_child(curtain)
	var tw := create_tween()
	tw.tween_property(curtain, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)
	await tw.finished


func _make_curtain() -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(0.07, 0.05, 0.04, 1.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


# --------------------------------------------------------------- contract ----
func _report_healthy_boot() -> void:
	var version := "0.1.0"
	var active := "user://retraveller/active.json"
	if FileAccess.file_exists(active):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(active))
		if typeof(parsed) == TYPE_DICTIONARY:
			version = String((parsed as Dictionary).get("version", version))
	DirAccess.make_dir_recursive_absolute("user://retraveller")
	var f := FileAccess.open("user://retraveller/boot_ok.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"version": version,
			"schema": 1,
			"scene": "res://game/Main.tscn",
			"at": Time.get_datetime_string_from_system(true),
		}, "  "))
		f.flush()
		f = null
	print("[GAME] boot_ok ditulis untuk versi %s" % version)


func _maybe_capture_or_quit() -> void:
	for arg in OS.get_cmdline_user_args():
		var a := String(arg)
		if a.begins_with("--capture-fireimpact="):
			await _capture_fire_impact(a.substr("--capture-fireimpact=".length()))
			get_tree().quit()
			return
		if a.begins_with("--capture-transition="):
			await _capture_transition_sequence(a.substr("--capture-transition=".length()))
			get_tree().quit(0)
			return
		if a.begins_with("--test-quit-after="):
			var secs := float(a.substr("--test-quit-after=".length()))
			await get_tree().create_timer(secs).timeout
			print("[GAME] keluar otomatis untuk pengujian.")
			get_tree().quit(0)
			return
		if a.begins_with("--capture="):
			var dir: String = a.substr("--capture=".length())
			var shot_name := "08_diorama"
			for arg2 in OS.get_cmdline_user_args():
				var b := String(arg2)
				if b.begins_with("--capture-name="):
					shot_name = b.substr("--capture-name=".length())
			# Optional deterministic action for CI screenshot review only.
			if "--capture-character" in OS.get_cmdline_user_args() and _diorama != null:
				await get_tree().create_timer(1.0).timeout
				var wardrobe = find_child("Wardrobe", true, false)
				wardrobe.open_wardrobe()
				await get_tree().create_timer(1.0).timeout
			elif "--capture-zhao-attack" in OS.get_cmdline_user_args() and _diorama != null:
				await get_tree().create_timer(1.5).timeout
				var fighter = _diorama.get("player")
				var camera := Camera3D.new()
				camera.fov = 37.0
				fighter.add_child(camera)
				camera.global_position = fighter.global_position + Vector3(2.4, 1.45, -3.0)
				camera.look_at(fighter.global_position + Vector3(0, 0.65, 0), Vector3.UP)
				camera.current = true
				_hud.visible = false
				if not fighter.request_sword_attack():
					push_error("Zhao sword capture could not start")
				await get_tree().create_timer(1.08).timeout
			elif "--capture-coast" in OS.get_cmdline_user_args() and _diorama != null:
				await get_tree().create_timer(1.4).timeout
				var player = _diorama.get("player")
				var coast: float = _diorama.call("coast_radius", 0.0)
				player.global_position = Vector3(coast * 0.90, 0.05, 0.0)
				player.velocity = Vector3.ZERO
				var coast_camera := Camera3D.new()
				coast_camera.fov = 55.0
				_diorama.add_child(coast_camera)
				coast_camera.global_position = Vector3(coast * 0.90 - 18.0, 13.0, 18.0)
				coast_camera.look_at(Vector3(coast + 5.0, 0.0, 0.0), Vector3.UP)
				coast_camera.current = true
				await get_tree().create_timer(0.4).timeout
			elif "--capture-artifact" in OS.get_cmdline_user_args() and _diorama != null:
				await get_tree().create_timer(1.4).timeout
				var player = _diorama.get("player")
				player.global_position = Vector3(0, 0.05, 3.0)
				player.velocity = Vector3.ZERO
				await get_tree().process_frame
				var artifact = _diorama.get_node("HologramArtifact")
				if "--capture-scanner" in OS.get_cmdline_user_args():
					artifact.start_fight()
					await get_tree().create_timer(2.45).timeout
				elif "--capture-enemies" in OS.get_cmdline_user_args():
					artifact.start_fight()
					await get_tree().create_timer(3.6).timeout
				else:
					await get_tree().create_timer(0.4).timeout
			elif "--capture-skill-picker" in OS.get_cmdline_user_args() and _diorama != null:
				await get_tree().create_timer(1.4).timeout
				_diorama.get("player").set("skill_menu_open", true)
				_hint.visible = false
				await get_tree().process_frame
			elif "--capture-magic" in OS.get_cmdline_user_args() and _diorama != null:
				await get_tree().create_timer(1.4).timeout
				_diorama.get("player").request_shot()
				await get_tree().create_timer(0.33).timeout
			else:
				await get_tree().create_timer(1.8).timeout
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(dir)
			var img := get_viewport().get_texture().get_image()
			var path := dir.path_join(shot_name + ".png")
			var err := img.save_png(path)
			print("[GAME] capture %s -> %s (err %d, %dx%d)" % [
				shot_name, path, err, img.get_width(), img.get_height()])
			get_tree().quit(0)
			return


# Deterministic CI capture of the actual in-game controller, not a pose mockup.
# Run at --fixed-fps 60: run, release movement, then cast and return to idle.
func _capture_transition_sequence(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var player = _diorama.get("player")
	if "--capture-binbun" in OS.get_cmdline_user_args():
		player.select_skill(1)
	for i in range(2, 5):
		if "--capture-skill=%d" % i in OS.get_cmdline_user_args():
			player.select_skill(i)
	await get_tree().create_timer(1.4).timeout
	var sword_capture := "--capture-sword" in OS.get_cmdline_user_args()
	if sword_capture:
		# Side view of the character throwing.
		var side_camera := Camera3D.new()
		side_camera.fov = 38.0
		player.add_child(side_camera)
		side_camera.position = Vector3(3.8, 1.8, 0.0)
		side_camera.look_at(player.global_position + Vector3(0, 1.05, 0), Vector3.UP)
		side_camera.current = true
		_hud.visible = false
	var frame_set := [36, 45, 48, 51, 54, 57, 60, 70, 90, 98, 105, 110, 114, 118, 122, 126, 130, 138, 142, 146, 150, 154, 158, 162, 166, 170, 174, 180]
	var wind_capture := "--capture-wind" in OS.get_cmdline_user_args()
	if wind_capture:
		frame_set = [181, 184, 187, 190, 193, 196, 199, 202, 205, 208]
	if not sword_capture:
		player.set_move_input(Vector2(0, -1))
	for frame in range(215 if wind_capture else 185):
		if frame == 45:
			player.set_move_input(Vector2.ZERO)
		elif frame == 75 and not sword_capture:
			# Strafe right while casting toward the unchanged camera aim.
			player.set_move_input(Vector2(1, 0))
		elif frame == 90:
			if sword_capture:
				player.begin_spear_charge()
			else:
				player.request_shot()
		elif frame == (183 if wind_capture else 130) and sword_capture:
			player.release_spear_charge()
		elif frame == 170:
			player.set_move_input(Vector2.ZERO)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if frame in frame_set:
			var path := dir.path_join("transition_%03d.png" % frame)
			var err := get_viewport().get_texture().get_image().save_png(path)
			if err != OK:
				printerr("[GAME] transition capture failed: %d" % err)
	print("[GAME] transition capture complete")


# CI-only: real downward projectile and real ground collision from a side view.
func _capture_fire_impact(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var player = _diorama.get("player")
	await get_tree().create_timer(1.4).timeout
	var projectile := Node3D.new()
	projectile.set_script(load("res://game/characters/Fireball.gd"))
	projectile.name = "ImpactCaptureProjectile"
	player.get_parent().add_child(projectile)
	projectile.global_position = player.global_position + Vector3(1.0, 2.0, -2.0)
	projectile.call("launch", Vector3.DOWN, player)
	load("res://game/characters/FireEffects.gd").add_flames(projectile, Vector3.DOWN)
	for frame in range(65):
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if frame in [7, 10, 13, 16, 20, 25, 30, 36, 44, 54]:
			get_viewport().get_texture().get_image().save_png(dir.path_join("impact_%03d.png" % frame))
	print("[GAME] fire impact capture complete")


# ---------------------------------------------------------------- helpers ----
func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = _font_body
	t.default_font_size = 18
	return t


func _tex(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var data := FileAccess.get_file_as_bytes(path)
	var img := Image.new()
	if img.load_png_from_buffer(data) != OK:
		return null
	return ImageTexture.create_from_image(img)


## Pixelify packs its glyphs tight; a FontVariation adds tracking without
## touching the letterforms (same trick as the launcher's small print).
func _font(path: String, tracking: int = 0) -> Font:
	var f := FontFile.new()
	if f.load_dynamic_font(path) != OK:
		return ThemeDB.fallback_font
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	if tracking == 0:
		return f
	var v := FontVariation.new()
	v.base_font = f
	v.spacing_glyph = tracking
	v.spacing_space = tracking * 2
	return v


func _nine(path: String, margin: int, mx: int, my: int) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = _tex(path)
	sb.set_texture_margin_all(margin)
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	return sb
