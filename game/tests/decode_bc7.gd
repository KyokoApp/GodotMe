extends SceneTree
## Decode BC7 DDS textures through Godot's own DDS loader and save PNGs.
## Pillow and texture2ddecoder both mis-decode some BC7 blocks (hue shifts
## in jacket/hair regions); Godot's loader is the authority for this game.
## Run: --script res://tests/decode_bc7.gd -- <in_dir_res_path> <out_dir_abs>

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		printerr("BC7FAIL args")
		quit(1)
		return
	var in_dir: String = args[0]
	var out_dir: String = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	print("BC7 has load_dds_from_buffer: ", ClassDB.class_has_method("Image", "load_dds_from_buffer"))
	for f in DirAccess.get_files_at(in_dir):
		if not f.to_lower().ends_with(".dds"):
			continue
		var path := in_dir.path_join(f)
		var bytes := FileAccess.get_file_as_bytes(path)
		var img: Image = null
		if ClassDB.class_has_method("Image", "load_dds_from_buffer"):
			var probe := Image.new()
			if probe.load_dds_from_buffer(bytes) == OK:
				img = probe
		if img == null or img.is_empty():
			var tex := load(path) as Texture2D
			if tex != null:
				img = tex.get_image()
		if img != null and not img.is_empty():
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			var out := out_dir.path_join(f.get_basename() + ".png")
			var err := img.save_png(out)
			print("BC7OK ", f, " ", img.get_width(), "x", img.get_height(), " err=", err)
		else:
			print("BC7FAIL ", f)
	quit(0)
