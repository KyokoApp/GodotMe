extends SceneTree

# Masukkan setiap file res://game/ tanpa membawa resource launcher atau project.godot.
# godot --headless --path phase0/game --script res://build_pack.gd -- /absolute/path/game.pck
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path():
		printerr("Gunakan: -- /path/absolut/game.pck")
		quit(1)
		return
	var output := args[0].simplify_path()
	var game_dir := ProjectSettings.globalize_path("res://game").simplify_path()
	if output == game_dir or output.begins_with(game_dir + "/"):
		printerr("Simpan PCK di luar res://game/.")
		quit(1)
		return
	var packer := PCKPacker.new()
	var err := packer.pck_start(output)
	if err == OK:
		err = _add_directory(packer, "res://game")
	if err == OK:
		err = packer.flush()
	if err != OK:
		printerr("Gagal membuat PCK: ", err)
		quit(1)
		return
	print("PCK dibuat: ", output)
	quit(0)

func _add_directory(packer: PCKPacker, path: String) -> Error:
	var dir := DirAccess.open(path)
	if dir == null:
		return DirAccess.get_open_error()
	dir.include_hidden = true
	var names: Array[String] = []
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		if name != "." and name != "..":
			names.append(name)
		name = dir.get_next()
	dir.list_dir_end()
	names.sort()
	for entry in names:
		var full := path.path_join(entry)
		var err := _add_directory(packer, full) if dir.dir_exists(entry) else packer.add_file(full, ProjectSettings.globalize_path(full))
		if err != OK:
			printerr("Gagal menambahkan ", full, ": ", err)
			return err
		if not dir.dir_exists(entry):
			print("PCK: ", full)
	return OK
