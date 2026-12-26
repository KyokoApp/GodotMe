extends SceneTree
## Audit the HUD that the *shipped packs* provide, mounted exactly like the
## launcher mounts them (ascending load_order, replace_files=true).
##
## The regular capture jobs run the game project from loose source files, which
## proves the repo renders the final HUD but says nothing about the packs.
## This audit instead mounts the FixtureBuilder output on the launcher project
## (which has no game/ folder of its own), then reads back the TouchOverlay
## source the packs actually serve, instantiates the real main scene from the
## packs, checks the final-HUD parts are alive, and optionally captures the
## viewport. Diagnostic/release gate only - excluded from the exported APK.
##
## Run:
##   godot --path launcher res://tests/PackHudAudit.gd -- \
##     /abs/packs [--shot=/abs/shot.png] [--probe-cache] \
##     --expect-TouchOverlay.gd=<sha256> [--expect-HudLayer.gd=<sha256> ...]
##
## --probe-cache additionally mounts a one-file probe pack whose TouchOverlay
## carries a marker comment, then reports whether a plain load() in this same
## process still serves the previously cached script (the stale-boot hazard)
## and whether CACHE_MODE_REPLACE serves the probe. Informational only.

func _initialize() -> void:
	call_deferred("_run")


func _sha256_of(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_fail("Missing package directory")
		return
	var packs_dir := String(args[0])
	var shot := ""
	var probe_cache := false
	var expected := {}
	for arg in args:
		var a := String(arg)
		if a.begins_with("--shot="):
			shot = a.substr("--shot=".length())
		elif a == "--probe-cache":
			probe_cache = true
		elif a.begins_with("--expect-"):
			var kv := a.substr("--expect-".length()).split("=", true, 1)
			if kv.size() == 2:
				expected[kv[0]] = kv[1].to_lower()
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(packs_dir.get_base_dir().path_join("v100.json")))
	if typeof(manifest) != TYPE_DICTIONARY:
		_fail("Missing manifest next to the packages")
		return
	var packages: Array = manifest["packages"]
	packages.sort_custom(func(a, b): return int(a["load_order"]) < int(b["load_order"]))
	for pkg in packages:
		if not ProjectSettings.load_resource_pack(packs_dir.path_join(String(pkg["url"]).get_file()), true):
			_fail("Cannot mount " + String(pkg["name"]))
			return
	print("PACK_HUD mounted %d packages in load order" % packages.size())

	# The exact bytes the engine serves for the HUD scripts, whoever wins the
	# pack layering. This is the check that would have caught an old HUD being
	# shipped or shadowed.
	for rel in ["game/characters/TouchOverlay.gd", "game/characters/HudLayer.gd",
			"game/characters/HudStyle.gd", "game/world/MiniMap.gd"]:
		var data := FileAccess.get_file_as_bytes("res://" + rel)
		var got := _sha256_of(data)
		var want := String(expected.get(rel.get_file(), ""))
		var verdict := "?" if want == "" else ("MATCH" if got == want else "MISMATCH")
		print("PACK_HUD_FILE %s sha256=%s expected=%s %s" % [rel, got, want, verdict])
		if verdict == "MISMATCH":
			_fail("Mounted %s is not the repo HUD script" % rel)
			return

	var scene := load("res://game/Main.tscn") as PackedScene
	if scene == null:
		_fail("Missing main scene in packs")
		return
	var game := scene.instantiate()
	root.add_child(game)
	# Let the loading veil finish like a real boot, then judge the HUD.
	var screen: Variant = game.get("loading_screen")
	for i in range(60 * 12):
		await process_frame
		if screen != null and not bool((screen as Object).get("active")):
			break
	await create_timer(0.6).timeout

	var hud := root.find_child("TouchOverlay", true, false)
	if hud == null:
		_fail("No TouchOverlay node from the packs")
		return
	var parts := hud.get("_parts") as Dictionary
	print("PACK_HUD parts=%s" % str(parts.keys()))
	for need in ["status", "medal", "stick", "ult", "evade", "skill", "atk"]:
		if not parts.has(need):
			_fail("HUD part missing from packs: " + need)
			return
	var icons := hud.get("_icons") as Dictionary
	print("PACK_HUD icons=%s" % str(icons.keys()))
	for need in ["portrait", "medal", "disc_action", "disc_stick", "glyph_attack",
			"glyph_ult", "glyph_skill", "glyph_dash", "knob", "shard"]:
		if not icons.has(need):
			_fail("HUD artwork missing from packs: " + need)
			return
	var minimap := root.find_child("MiniMap", true, false)
	if minimap == null or minimap.get("_picture") == null:
		_fail("Round map picture missing from packs")
		return
	if hud.get("_label") == ThemeDB.fallback_font:
		_fail("HUD label font fell back (hud_label.ttf missing from packs)")
		return

	if shot != "":
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(shot.get_base_dir())
		var err: int = img.save_png(shot)
		print("PACK_HUD shot -> %s (err %d, %dx%d)" % [shot, err, img.get_width(), img.get_height()])
		if err != OK:
			_fail("Screenshot save failed")
			return

	if probe_cache:
		_probe_cache()

	print("PACK_HUD_AUDIT_OK")
	quit(0)


## Mount a one-file pack whose TouchOverlay.gd differs by a marker comment,
## then ask a plain load() and a CACHE_MODE_REPLACE load() which script they
## serve in this same process (TouchOverlay was already loaded by the boot
## above, exactly like a first boot before an in-process update).
func _probe_cache() -> void:
	var path := "res://game/characters/TouchOverlay.gd"
	var original := FileAccess.get_file_as_bytes(path)
	if original.is_empty():
		print("PACK_CACHE_PROBE unavailable: no TouchOverlay bytes")
		return
	var probed := original.duplicate()
	probed.append_array("\n# PACK_CACHE_PROBE_MARKER\n".to_utf8_buffer())
	var scratch := "/tmp/pack_probe_touch.gd"
	var f := FileAccess.open(scratch, FileAccess.WRITE)
	if f == null:
		print("PACK_CACHE_PROBE unavailable: cannot write scratch")
		return
	f.store_buffer(probed)
	f.flush()
	f = null
	var packer := PCKPacker.new()
	var pack_path := "/tmp/pack_probe.pck"
	if packer.pck_start(pack_path, 32) != OK or packer.add_file(path, scratch) != OK:
		print("PACK_CACHE_PROBE unavailable: PCKPacker failed")
		return
	packer.flush()
	if not ProjectSettings.load_resource_pack(pack_path, true):
		print("PACK_CACHE_PROBE unavailable: cannot mount probe pack")
		return
	var before := load(path) as GDScript
	var plain := load(path) as GDScript
	var fresh := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as GDScript
	var plain_probe := plain != null and plain.source_code.contains("PACK_CACHE_PROBE_MARKER")
	var fresh_probe := fresh != null and fresh.source_code.contains("PACK_CACHE_PROBE_MARKER")
	print("PACK_CACHE_PROBE plain_load_serves_probe=%s replace_load_serves_probe=%s" % [str(plain_probe), str(fresh_probe)])
	print("PACK_CACHE_PROBE_ID before=%d plain=%d fresh=%d plain_is_before=%s fresh_is_before=%s fresh_is_plain=%s" % [
		before.get_instance_id() if before != null else -1,
		plain.get_instance_id() if plain != null else -1,
		fresh.get_instance_id() if fresh != null else -1,
		str(plain == before), str(fresh == before), str(fresh == plain)])
	print("PACK_CACHE_PROBE_LEN before=%d plain=%d fresh=%d probed_bytes=%d" % [
		before.source_code.length() if before != null else -1,
		plain.source_code.length() if plain != null else -1,
		fresh.source_code.length() if fresh != null else -1,
		probed.size()])


func _fail(message: String) -> void:
	printerr("PACK_HUD_AUDIT_FAILED: " + message)
	quit(1)
