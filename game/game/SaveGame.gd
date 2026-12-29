extends RefCounted
## Player progress kept in user://savegame.cfg and loaded at boot by Main.gd:
## her place, health, facing and the world's clock, so reopening the game
## continues where she left off instead of starting over. Settings live in
## GameSettings.gd; this file is progress only.

const PATH := "user://savegame.cfg"
const SECTION := "progress"
const KEYS := ["pos_x", "pos_y", "pos_z", "health", "yaw", "minutes", "character"]

static func has_save() -> bool:
	return FileAccess.file_exists(PATH)

static func save_values(values: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for key in KEYS:
		if values.has(key):
			cfg.set_value(SECTION, key, values[key])
	cfg.save(PATH)

static func load_values() -> Dictionary:
	var values := {}
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for key in KEYS:
			if cfg.has_section_key(SECTION, key):
				values[key] = cfg.get_value(SECTION, key)
	return values
