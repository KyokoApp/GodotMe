extends Control
## Re - Traveller : boot shell (Project B).
##
## Boots the island diorama straight into play (no loading screen: the
## world, HUD and save are built synchronously at boot) and warps map
## teleport and house entry instantly. Keeps the two obligations
## of the pack contract:
##   1. report a healthy boot to the launcher (user://retraveller/boot_ok.json)
##   2. load every texture off the pack at runtime (no .import files exist)

const STYLE := preload("res://game/characters/HudStyle.gd")
const DIORAMA := "res://game/world/Diorama.tscn"
const LOBBY := "res://game/world/LobbyIsland.tscn" # The boot island: the plan's round mesa.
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
var _diorama: Node3D
var _hud_root: Control
var _gear_button: Button # Gear icon, top right: opens the settings panel.
var _settings_panel: Control
var _backpack_ui: Control
var _placement: Node3D
var _farm_world: Node3D
var _progression: Node
var _fps_label: Label
var _fps_clock := 0.0
const GameSettings := preload("res://game/GameSettings.gd")
const SaveGame := preload("res://game/SaveGame.gd")
var _transitioning := false
var _save_clock := 0.0
var _saved_at := Vector3.INF
var _saved_health := -1.0
var force_world := "" # Set before add_child to boot a specific island (tests).


## A cog drawn in the HUD's cream, for the settings button.
class GearIcon:
	extends Control

	func _draw() -> void:
		var c := size * 0.5
		var r_out := minf(size.x, size.y) * 0.46
		var r_root := r_out * 0.72
		var col := Color(0.98, 0.93, 0.85)
		for i in 8:
			var a := TAU * float(i) / 8.0 + 0.196
			var dir := Vector2(cos(a), sin(a))
			var side := Vector2(-dir.y, dir.x)
			var w0 := r_out * 0.17
			var w1 := r_out * 0.115
			draw_colored_polygon(PackedVector2Array([
				c + dir * r_root + side * w0,
				c + dir * r_out + side * w1,
				c + dir * r_out - side * w1,
				c + dir * r_root - side * w0]), col)
		draw_arc(c, r_root, 0.0, TAU, 48, col, r_out * 0.30, true)
		draw_circle(c, r_out * 0.34, col)
		draw_circle(c, r_out * 0.17, Color(0.40, 0.26, 0.18))

func _ready() -> void:
	if FileAccess.file_exists("res://game/FAIL_BOOT"):
		printerr("[GAME] Penanda kerusakan ditemukan, sengaja gagal boot.")
		OS.crash("Simulasi paket rusak (FAIL_BOOT)")

	# Two samples are enough to keep the thin toon outline from shimmering.
	get_viewport().msaa_3d = Viewport.MSAA_2X
	# Settings first, so the world is built with the saved quality, and sounds are routed.
	GameSettings.ensure_buses()
	var boot_values := GameSettings.load_values()
	GameSettings.apply(boot_values, get_viewport())
	# Reviews boot the game twice in one process, so the routing must be claimed
	# once and released on the way out instead of erroring on the second boot.
	if not get_tree().node_added.is_connected(GameSettings.route_sfx):
		get_tree().node_added.connect(GameSettings.route_sfx)
	GameSettings.route_tree(get_tree().root)
	_font_body = _font(FONT_BODY, 1)
	_font_title = _font(FONT_TITLE, 3)
	# Build world, HUD, and the healthy boot report synchronously, so the
	# island is simply there on frame 0 (headless reviews rely on that).
	_build_world()
	_build_hud()
	_apply_save()
	_apply_boot_settings(boot_values)
	_report_healthy_boot()
	_maybe_capture_or_quit()


func _exit_tree() -> void:
	if get_tree() != null and get_tree().node_added.is_connected(GameSettings.route_sfx):
		get_tree().node_added.disconnect(GameSettings.route_sfx)


func _process(delta: float) -> void:
	_save_clock += delta
	if _save_clock >= 5.0:
		_save_clock = 0.0
		_maybe_save()
	if _fps_label != null and _fps_label.visible:
		_fps_clock += delta
		if _fps_clock >= 0.25:
			_fps_clock = 0.0
			_fps_label.text = "FPS %d" % Engine.get_frames_per_second()

## The saved settings that only take hold once the world and HUD exist:
## camera sensitivity, the sun's shadows and the FPS counter.
func _apply_boot_settings(values: Dictionary) -> void:
	if _diorama == null:
		return
	var boot_player: Node = _diorama.get("player")
	if boot_player != null:
		boot_player.set("look_sensitivity", float(values.get("sensitivity", 1.0)))
	var sun := _diorama.get_node_or_null("Sunlight") as DirectionalLight3D
	GameSettings.apply_shadows(values, sun)
	if _fps_label != null:
		_fps_label.visible = bool(values.get("show_fps", false))

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_progress()



# -------------------------------------------------- teleport & house loading --
func request_teleport(dest_id: String, world_pos: Vector2, label: String, icon_key: String) -> void:
	if _transitioning or _diorama == null or not is_instance_valid(_diorama):
		return
	_transitioning = true
	var player: Node = _diorama.get("player")
	if is_instance_valid(player):
		player.set("velocity", Vector3.ZERO)
	# No loading veil: prepare the destination content, then warp.
	if _diorama.has_method("ensure_house_interior"):
		_diorama.call("ensure_house_interior")
	await get_tree().process_frame
	if is_instance_valid(player):
		player.call("teleport_to_world_pos", world_pos, dest_id)
	_transitioning = false


# ------------------------------------------------------------------ world ----
func _build_world() -> void:
	# The lobby island is where she boots now. The map plan keeps its own scene,
	# untouched, until the way out of the lobby is built. Reviews and the package
	# smoke still ask for the old island by name, so both worlds stay reachable.
	var wanted := force_world
	for arg in OS.get_cmdline_user_args():
		if String(arg).begins_with("--world="):
			wanted = String(arg).substr("--world=".length())
	var order: Array[String] = []
	if wanted == "diorama":
		order = [DIORAMA]
	elif wanted == "lobby":
		order = [LOBBY]
	else:
		order = [LOBBY, DIORAMA]
	for scene_path in order:
		if ResourceLoader.exists(scene_path):
			_diorama = load(scene_path).instantiate() as Node3D
			add_child(_diorama)
			return
	# A missing world pack must not look like a crash: say it plainly.
	_diorama = null


## True while she stands on the lobby island: no map overlay, no far island,
## no saved place from anywhere else.
func _in_lobby() -> bool:
	return _diorama != null and _diorama.get("lobby_world") == true

# ------------------------------------------------------------ save progress --
# Her place, health, facing and the world's clock, so reopening the game
# continues where she left off. Autosaved every few seconds while anything
# important moves and whenever the app is backgrounded; a death never
# overwrites the last good save.

func save_progress() -> void:
	if _diorama == null or not is_instance_valid(_diorama):
		return
	var player: Node = _diorama.get("player")
	if not is_instance_valid(player):
		return
	var health := float(player.get("health"))
	if health <= 0.0:
		return
	var pos := (player as Node3D).global_position
	var weather: Node = _diorama.get("weather")
	SaveGame.save_values({
		"pos_x": pos.x,
		"pos_y": pos.y,
		"pos_z": pos.z,
		"health": health,
		"yaw": float(player.get("_yaw")),
		"minutes": float(weather.get("_minutes")) if is_instance_valid(weather) else -1.0,
		"character": String(player.get("character_id")) if player.get("character_id") != null else "zhao",
	})
	_saved_at = pos
	_saved_health = health

func _maybe_save() -> void:
	if _diorama == null or not is_instance_valid(_diorama):
		return
	var player: Node = _diorama.get("player")
	if not is_instance_valid(player):
		return
	var pos := (player as Node3D).global_position
	if pos.distance_to(_saved_at) > 0.75 or absf(float(player.get("health")) - _saved_health) > 0.5:
		save_progress()

func _apply_save() -> void:
	if _diorama == null or not is_instance_valid(_diorama) or not SaveGame.has_save():
		return
	var values := SaveGame.load_values()
	if values.is_empty():
		return
	var player: Node = _diorama.get("player")
	if not is_instance_valid(player):
		return
	# Her place belongs to the island she was standing on. The lobby keeps
	# her at the tower; health, outfit and the clock still come back.
	if not _in_lobby():
		var at := Vector3(float(values.get("pos_x", 0.0)), float(values.get("pos_y", 0.0)), float(values.get("pos_z", 0.0)))
		# A place saved on another island is not dropped into this one. Worlds
		# without an opinion of their own (the map plan's island) take anything.
		if not _diorama.has_method("accepts_spawn") or _diorama.call("accepts_spawn", at):
			(player as Node3D).global_position = at
			player.set("velocity", Vector3.ZERO)
			var yaw := float(values.get("yaw", 0.0))
			player.set("_yaw", yaw)
			player.set("_turn_target", PI + yaw)
	player.set("health", clampf(float(values.get("health", 1.0)), 1.0, float(player.get("max_health"))))
	_saved_at = (player as Node3D).global_position
	_saved_health = float(player.get("health"))
	var saved_character := String(values.get("character", "zhao"))
	if saved_character != "zhao" and player.has_method("set_character"):
		player.call("set_character", saved_character)
	var weather: Node = _diorama.get("weather")
	var minutes := float(values.get("minutes", -1.0))
	if minutes >= 0.0 and is_instance_valid(weather):
		weather.set("_minutes", minutes)

# -------------------------------------------------------------------- hud ----
func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.name = "HUD"
	_hud.layer = 2
	add_child(_hud)

	var root := Control.new()
	root.name = "HUDRoot"
	_hud_root = root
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
		# The map lies on the panel the overlay draws. The lobby has no map yet:
		# its minimap would draw the islands she cannot reach from here.
		if not _in_lobby():
			var minimap := Control.new()
			minimap.set_script(load("res://game/world/MiniMap.gd"))
			minimap.set("player", _diorama.get("player"))
			root.add_child(minimap)

	# --- gear icon, top right: opens the settings panel (the way back to
	# the launcher now lives inside that panel)
	_gear_button = Button.new()
	_gear_button.name = "SettingsButton"
	_gear_button.tooltip_text = "Pengaturan"
	_gear_button.focus_mode = Control.FOCUS_NONE
	STYLE.dress_rpg(_gear_button, STYLE.font(), 17)
	_gear_button.custom_minimum_size = Vector2(48, 48)
	_gear_button.anchor_left = 1.0
	_gear_button.anchor_right = 1.0
	_gear_button.anchor_top = 0.0
	_gear_button.anchor_bottom = 0.0
	_gear_button.offset_left = -72.0
	_gear_button.offset_right = -24.0
	_gear_button.offset_top = 16.0
	_gear_button.offset_bottom = 64.0
	_gear_button.pressed.connect(_toggle_settings)
	root.add_child(_gear_button)
	var gear_icon := GearIcon.new()
	gear_icon.name = "GearIcon"
	gear_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_icon.anchor_left = 0.5
	gear_icon.anchor_right = 0.5
	gear_icon.anchor_top = 0.5
	gear_icon.anchor_bottom = 0.5
	gear_icon.offset_left = -14.0
	gear_icon.offset_right = 14.0
	gear_icon.offset_top = -14.0
	gear_icon.offset_bottom = 14.0
	_gear_button.add_child(gear_icon)

	# FPS counter, shown only when the setting asks for it.
	_fps_label = Label.new()
	_fps_label.name = "FpsLabel"
	_fps_label.position = Vector2(16, 14)
	_fps_label.add_theme_font_override("font", STYLE.font())
	_fps_label.add_theme_font_size_override("font_size", 16)
	_fps_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	_fps_label.add_theme_color_override("font_shadow_color", Color(0.10, 0.07, 0.05, 0.8))
	_fps_label.add_theme_constant_override("shadow_offset_x", 1)
	_fps_label.add_theme_constant_override("shadow_offset_y", 1)
	_fps_label.visible = false
	root.add_child(_fps_label)

	_add_wardrobe(root)
	_add_backpack(root)
	_add_farming(root)

# HUD scripts come straight from the packs mounted for this boot. A plain
# load() would happily hand back a script cached from an earlier boot in the
# same process, which is how an updated install can keep drawing the old HUD.
func _fresh_script(path: String) -> GDScript:
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as GDScript

# Character customization restored alongside the original mobile HUD.
func _add_backpack(root: Control) -> void:
	if _diorama != null:
		var backpack := Control.new()
		backpack.name = "BackpackUI"
		backpack.set_script(_fresh_script("res://game/characters/BackpackUI.gd"))
		backpack.set("player", _diorama.get("player"))
		root.add_child(backpack)
		_backpack_ui = backpack

func _add_farming(root: Control) -> void:
	if _diorama != null:
		var farm_world := Node3D.new()
		farm_world.name = "Farming"
		farm_world.set_script(_fresh_script("res://game/world/Farming.gd"))
		farm_world.set("player", _diorama.get("player"))
		_farm_world = farm_world
		_diorama.add_child(farm_world)
		var farm_ui := Control.new()
		farm_ui.name = "FarmingUI"
		farm_ui.set_script(_fresh_script("res://game/characters/FarmingUI.gd"))
		farm_ui.set("farm", farm_world)
		root.add_child(farm_ui)
		_add_progression()
		_add_shop(root)
		_add_placement()

func _add_progression() -> void:
	if _farm_world == null:
		return
	var prog := Node.new()
	prog.name = "Progression"
	prog.set_script(_fresh_script("res://game/world/Progression.gd"))
	prog.set("farm", _farm_world)
	_diorama.add_child(prog)
	_progression = prog


func _add_shop(root: Control) -> void:
	if _farm_world == null or _backpack_ui == null:
		return
	var shop := Control.new()
	shop.name = "ShopUI"
	shop.set_script(_fresh_script("res://game/characters/ShopUI.gd"))
	shop.set("farm", _farm_world)
	shop.set("backpack", _backpack_ui)
	shop.set("progression", _progression)
	root.add_child(shop)


func _add_placement() -> void:
	if _diorama == null or _backpack_ui == null:
		return
	var placement := Node3D.new()
	placement.name = "Placement"
	placement.set_script(_fresh_script("res://game/world/PlacementMode.gd"))
	placement.set("player", _diorama.get("player"))
	placement.set("backpack", _backpack_ui)
	_diorama.add_child(placement)
	_backpack_ui.set("placement", placement)
	_placement = placement


func _add_wardrobe(root: Control) -> void:
	if _diorama != null:
		var wardrobe := Control.new()
		wardrobe.set_script(_fresh_script("res://game/characters/Wardrobe.gd"))
		wardrobe.set("player", _diorama.get("player"))
		root.add_child(wardrobe)

func _toggle_settings() -> void:
	_ensure_settings_panel()
	if _settings_panel.visible:
		_settings_panel.call("close_panel")
	else:
		_settings_panel.call("open_panel")

func _ensure_settings_panel() -> void:
	if _settings_panel != null:
		return
	_settings_panel = Control.new()
	_settings_panel.name = "SettingsPanel"
	_settings_panel.set_script(_fresh_script("res://game/characters/SettingsPanel.gd"))
	if _diorama != null:
		_settings_panel.set("player", _diorama.get("player"))
	_hud_root.add_child(_settings_panel)
	_settings_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_panel.connect("back_to_launcher", _on_back_pressed)
	_settings_panel.connect("fps_toggled", func(on: bool) -> void:
		if _fps_label != null:
			_fps_label.visible = on)

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/Launcher.tscn")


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
			elif "--capture-lobby" in OS.get_cmdline_user_args() and _diorama != null:
				# Fixed views of the lobby island, for the plan review.
				await get_tree().create_timer(1.6).timeout
				var view := "plaza"
				for arg3 in OS.get_cmdline_user_args():
					if String(arg3).begins_with("--capture-lobby-view="):
						view = String(arg3).substr("--capture-lobby-view=".length())
				var spots := {
					"plaza": [Vector3(0.0, 9.0, 26.0), Vector3(0.0, 4.2, 1.0), 52.0],
					"market": [Vector3(28.0, 8.0, 24.0), Vector3(46.0, 3.4, 44.0), 55.0],
					# Down the alley into the first row of houses: near enough that
					# the fog leaves the plaster and the roofs readable.
					"district": [Vector3(-27.0, 7.5, -23.0), Vector3(4.0, 3.4, 6.0), 58.0],
					# Shot from out on the water, eye 8.5 m up and 65 m back: sea in the lower
					# third, the shadowed face above it, the grass lip, and the near
					# rim's roofs and the tower cresting the edge. Every one of those
					# angles was solved against the island profile, so the whole drop
					# - sea, face, lip, roofs - lands inside the frame.
					"cliff": [Vector3(6.0, 8.5, 170.0), Vector3(2.0, 3.0, 104.0), 70.0],
					# A low overview of the district and the tower, not a satellite
					# shot: from up here the whole island would be fog.
					"aerial": [Vector3(0.0, 34.0, 22.0), Vector3(0.0, 2.2, -14.0), 70.0],
				}
				var spec: Array = spots.get(view, spots["plaza"])
				var lobby_player = _diorama.get("player")
				if lobby_player != null:
					lobby_player.global_position = _diorama.get("home")
					lobby_player.velocity = Vector3.ZERO
				var lobby_camera := Camera3D.new()
				lobby_camera.fov = float(spec[2])
				_diorama.add_child(lobby_camera)
				lobby_camera.global_position = spec[0]
				lobby_camera.look_at(spec[1], Vector3.UP)
				lobby_camera.current = true
				_hud.visible = false
				await get_tree().create_timer(0.6).timeout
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
