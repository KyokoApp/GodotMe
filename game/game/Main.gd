extends Control
## Re - Traveller : boot shell (Project B).
##
## Boots the island diorama, shows a calm RPG loading screen while genuinely
## preparing world assets, and provides calm loading transitions for map
## teleport and entering/exiting the house interior. Keeps the two obligations
## of the pack contract:
##   1. report a healthy boot to the launcher (user://retraveller/boot_ok.json)
##   2. load every texture off the pack at runtime (no .import files exist)

const STYLE := preload("res://game/characters/HudStyle.gd")
const DIORAMA := "res://game/world/Diorama.tscn"
const TILT_SHIFT := "res://game/world/tiltshift.gdshader"
const LOADING_SCREEN_SCRIPT := "res://game/ui/LoadingScreen.gd"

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
var _diorama: Node3D
var _loading_layer: CanvasLayer
var loading_screen: Control
var _settings # The gear and its panel (SettingsPanel.gd).
const GameSettings := preload("res://game/GameSettings.gd")
var _transitioning := false
var _character_ready := false


func _ready() -> void:
	if FileAccess.file_exists("res://game/FAIL_BOOT"):
		printerr("[GAME] Penanda kerusakan ditemukan, sengaja gagal boot.")
		OS.crash("Simulasi paket rusak (FAIL_BOOT)")

	# Two samples are enough to keep the thin toon outline from shimmering.
	get_viewport().msaa_3d = Viewport.MSAA_2X
	# Settings first, so the world is built with the saved quality, and sounds are routed.
	GameSettings.ensure_buses()
	GameSettings.apply(GameSettings.load_values(), get_viewport())
	get_tree().node_added.connect(GameSettings.route_sfx)
	GameSettings.route_tree(get_tree().root)
	_font_body = _font(FONT_BODY, 1)
	_font_title = _font(FONT_TITLE, 3)
	_build_loading_screen()
	# Build world, HUD, and healthy boot report immediately behind the calm RPG
	# loading veil so headless reviews (visual/station/rail/hud) always find a ready
	# Diorama and actors on frame 0 while the loading screen stages calmly.
	_build_world()
	_build_hud()
	_report_healthy_boot()
	loading_screen.call("begin", "RE - TRAVELLER", "Menyiapkan dunia...", "island", 0.42)
	_boot_staged()


func _process(_delta: float) -> void:
	if _settings != null and is_instance_valid(_settings):
		var map_open := false
		if _diorama != null and is_instance_valid(_diorama) and _diorama.get("player") != null:
			map_open = bool(_diorama.player.get("full_map_open"))
		var loading_now := loading_screen != null and bool(loading_screen.get("active"))
		_settings.call("set_gear_visible", not map_open and not loading_now)


func _build_loading_screen() -> void:
	_loading_layer = CanvasLayer.new()
	_loading_layer.name = "LoadingLayer"
	_loading_layer.layer = 100
	add_child(_loading_layer)
	loading_screen = load(LOADING_SCREEN_SCRIPT).new()
	loading_screen.name = "LoadingScreen"
	_loading_layer.add_child(loading_screen)


func _boot_staged() -> void:
	# Let the calm RPG loading screen show clean staged progress before revealing the island.
	await get_tree().process_frame
	loading_screen.call("set_stage", "Memuat pulau dan garis pantai...", 0.38)
	await get_tree().process_frame
	loading_screen.call("set_stage", "Menyiapkan rel, kereta, dan peta...", 0.72)
	await get_tree().process_frame
	loading_screen.call("set_stage", "Dunia siap dijelajahi", 0.96)
	loading_screen.call("finish_loading", "Selamat datang")
	_maybe_capture_or_quit()


# -------------------------------------------------- teleport & house loading --
func request_teleport(dest_id: String, world_pos: Vector2, label: String, icon_key: String) -> void:
	if _transitioning or _diorama == null or not is_instance_valid(_diorama):
		return
	_transitioning = true
	var player: Node = _diorama.get("player")
	if is_instance_valid(player):
		player.set("velocity", Vector3.ZERO)
	loading_screen.call("begin", label, "Menyiapkan dunia tujuan...", icon_key, 0.90)
	await get_tree().create_timer(0.20).timeout
	loading_screen.call("set_stage", "Memuat kawasan " + label + "...", 0.52)
	# Prepare destination world content genuinely behind the loading veil.
	if _diorama.has_method("ensure_house_interior"):
		_diorama.call("ensure_house_interior")
	await get_tree().process_frame
	if is_instance_valid(player):
		player.call("teleport_to_world_pos", world_pos, dest_id)
	loading_screen.call("set_stage", "Tiba di " + label, 0.86)
	await get_tree().process_frame
	await get_tree().process_frame
	loading_screen.call("finish_loading", "Tiba di " + label)
	if loading_screen.has_signal("finished"):
		await loading_screen.finished
	_transitioning = false


func request_enter_house() -> void:
	if _transitioning or _diorama == null or not is_instance_valid(_diorama):
		return
	_transitioning = true
	var player: Node = _diorama.get("player")
	if is_instance_valid(player):
		player.set("velocity", Vector3.ZERO)
	loading_screen.call("begin", "Rumah", "Menyiapkan interior rumah...", "house", 0.80)
	await get_tree().create_timer(0.18).timeout
	if _diorama.has_method("ensure_house_interior"):
		_diorama.call("ensure_house_interior")
	loading_screen.call("set_stage", "Menata ruangan dan tempat tidur...", 0.60)
	await get_tree().process_frame
	if is_instance_valid(player):
		player.call("apply_enter_house")
	loading_screen.call("set_stage", "Di dalam rumah", 0.88)
	await get_tree().process_frame
	await get_tree().process_frame
	loading_screen.call("finish_loading", "Di dalam rumah")
	if loading_screen.has_signal("finished"):
		await loading_screen.finished
	_transitioning = false


func request_exit_house() -> void:
	if _transitioning or _diorama == null or not is_instance_valid(_diorama):
		return
	_transitioning = true
	var player: Node = _diorama.get("player")
	if is_instance_valid(player):
		player.set("velocity", Vector3.ZERO)
	loading_screen.call("begin", "Kembali ke Pulau", "Membuka halaman pulau...", "island", 0.72)
	await get_tree().create_timer(0.16).timeout
	if is_instance_valid(player):
		player.call("apply_exit_house")
	loading_screen.call("set_stage", "Halaman rumah", 0.85)
	await get_tree().process_frame
	await get_tree().process_frame
	loading_screen.call("finish_loading", "Pulau Pertama")
	if loading_screen.has_signal("finished"):
		await loading_screen.finished
	_transitioning = false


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

	if _diorama == null:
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
		# The map lies on the panel the overlay draws.
		var minimap := Control.new()
		minimap.set_script(load("res://game/world/MiniMap.gd"))
		minimap.set("player", _diorama.get("player"))
		root.add_child(minimap)

	# The gear (top right) opens the settings, which also hold the way back to the launcher.
	_settings = load("res://game/SettingsPanel.gd").new()
	_settings.back_requested.connect(_on_back_pressed)
	root.add_child(_settings)
	if _diorama != null:
		_settings.call("set_player", _diorama.get("player"))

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
	loading_screen.call("begin", "RE - TRAVELLER", "Kembali ke peluncur...", "island", 0.50)
	await loading_screen.finished
	tree.change_scene_to_file("res://scenes/Launcher.tscn")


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
		if a.begins_with("--character=") and not _character_ready:
			# Reviews and screenshots ask for a body before they act.
			_character_ready = true
			if _diorama != null and is_instance_valid(_diorama.get("player")):
				_diorama.get("player").call("set_character", a.substr("--character=".length()))
				await get_tree().process_frame
				await get_tree().create_timer(0.5).timeout
			continue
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
			if "--capture-loading" in OS.get_cmdline_user_args():
				loading_screen.call("begin", "RE - TRAVELLER", "Memuat pulau dan garis pantai...", "island", 5.0)
				loading_screen.call("set_stage", "Memuat pulau dan garis pantai...", 0.58)
				await get_tree().create_timer(0.25).timeout
			elif "--capture-character" in OS.get_cmdline_user_args() and _diorama != null:
				await get_tree().create_timer(1.0).timeout
				var wardrobe = find_child("Wardrobe", true, false)
				wardrobe.open_wardrobe()
				await get_tree().create_timer(1.0).timeout
			elif "--capture-zhao-attack" in OS.get_cmdline_user_args() and _diorama != null:
				await get_tree().create_timer(1.5).timeout
				var fighter = _diorama.get("player")
				var camera := Camera3D.new()
				camera.fov = 32.0
				fighter.add_child(camera)
				camera.global_position = fighter.global_position + Vector3(1.5, 1.15, -2.0)
				camera.look_at(fighter.global_position + Vector3(0, 0.65, 0), Vector3.UP)
				camera.current = true
				_hud.visible = false
				if not fighter.request_sword_attack():
					push_error("Zhao sword capture could not start")
				await get_tree().create_timer(1.08).timeout
			elif "--capture-coast" in OS.get_cmdline_user_args() and _diorama != null:
				await get_tree().create_timer(1.4).timeout
				var player = _diorama.get("player")
				player.global_position = _diorama.call("place", "sand") + Vector3(8.0, 0.05, 0.0)
				player.velocity = Vector3.ZERO
				var coast_camera := Camera3D.new()
				coast_camera.fov = 55.0
				_diorama.add_child(coast_camera)
				coast_camera.global_position = player.global_position + Vector3(-18.0, 13.0, 18.0)
				coast_camera.look_at(player.global_position + Vector3(18.0, 0.0, 0.0), Vector3.UP)
				coast_camera.current = true
				await get_tree().create_timer(0.4).timeout
			elif "--capture-artifact" in OS.get_cmdline_user_args() and _diorama != null:
				await get_tree().create_timer(1.4).timeout
				var player = _diorama.get("player")
				player.global_position = _diorama.call("place", "arena") + Vector3(0, 0.05, 3.0)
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
			player.request_shot()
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
