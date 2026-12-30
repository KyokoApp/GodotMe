extends RefCounted
## Settings kept in user://settings.cfg and applied at once: graphics quality, camera
## sensitivity, music and sound volume, and the frame rate limit. Music has its own bus;
## every other sound is moved to the SFX bus as it appears, so one slider covers it all.

const PATH := "user://settings.cfg"
const SECTION := "game"
const SCALES := [0.7, 0.85, 1.0] # Share of the screen's pixels the 3D scene is drawn at.
const FPS_LIMITS := [30, 60, 0] # 0 means no limit.
const DEFAULTS := {"quality": 1, "sensitivity": 1.0, "music": 0.8, "sfx": 1.0, "fps": 1, "show_fps": false, "shadow": 2} # shadow: 0 off, 1 low, 2 high.
# Phones render fewer pixels and a shorter shadow reach by default, which cuts
# frame-time spikes without touching desktop quality or any saved preference.
const MOBILE_DEFAULTS := {"quality": 0, "sensitivity": 1.0, "music": 0.8, "sfx": 1.0, "fps": 1, "show_fps": false, "shadow": 1}

static func load_values() -> Dictionary:
	var values := (MOBILE_DEFAULTS if OS.has_feature("mobile") else DEFAULTS).duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for key in DEFAULTS:
			values[key] = cfg.get_value(SECTION, key, DEFAULTS[key])
	return values

static func save(values: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for key in values:
		cfg.set_value(SECTION, key, values[key])
	cfg.save(PATH)

static func ensure_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")

## Shadow reach of the sun: off, low (near and soft), or high (the full
## reach the island was built with). Applied at boot and whenever the
## settings panel changes it, so the choice sticks.
static func apply_shadows(values: Dictionary, sun: DirectionalLight3D) -> void:
	if sun == null:
		return
	match clampi(int(values.get("shadow", 2)), 0, 2):
		0:
			sun.shadow_enabled = false
		1:
			sun.shadow_enabled = true
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 16.0
			sun.shadow_blur = 2.4
		_:
			sun.shadow_enabled = true
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 35.0
			sun.shadow_blur = 1.4

static func apply(values: Dictionary, viewport: Viewport) -> void:
	viewport.scaling_3d_scale = SCALES[clampi(int(values.quality), 0, 2)]
	Engine.max_fps = FPS_LIMITS[clampi(int(values.fps), 0, 2)]
	_set_volume("Music", float(values.music))
	_set_volume("SFX", float(values.sfx))

static func _set_volume(bus_name: String, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index != -1:
		AudioServer.set_bus_volume_db(index, linear_to_db(linear) if linear > 0.001 else -80.0)

# Called for every node added to the tree, and once for the nodes already there.
static func route_sfx(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		if String(node.name).begins_with("Music_"):
			return
		if String(node.get("bus")) == "Master" and AudioServer.get_bus_index("SFX") != -1:
			node.set("bus", "SFX")

static func route_tree(node: Node) -> void:
	route_sfx(node)
	for child in node.get_children():
		route_tree(child)
