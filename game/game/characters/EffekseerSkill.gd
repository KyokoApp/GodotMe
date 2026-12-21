extends Node3D
## Plays the original CC0 Effekseer effect on the moving projectile. The game
## packages PNG files raw, so populate Godot's resource cache before import.

const BASE := "res://game/characters/vfx/effekseer/"
const FILES := {
	"MagicCold": ["Fog3001.png", "SnowCrystals_M.png", "SnowCrystals_S.png"],
	"MagicThunder": ["Burst01.png", "Thunder10.png", "t0002.png"],
	"MagicWater": ["Foam001.png", "Foam002.png", "Foam003.png", "PolkaDot.png"],
}
# Keep these references alive: the native resource loader retrieves them by path.
static var cached_textures := {}
static var cached_sounds := {}
static var cached_effects := {}
var projectile: Node3D

func configure(effect_name: String, source_projectile: Node3D) -> void:
	projectile = source_projectile
	global_position = projectile.global_position
	if not FILES.has(effect_name) or not ClassDB.class_exists("EffekseerEffect"):
		push_error("Effekseer runtime unavailable: " + effect_name)
		return
	for file_name in FILES[effect_name]:
		var path: String = BASE + "Texture/" + file_name
		if not cached_textures.has(path):
			var image := Image.new()
			if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
				push_error("Missing Effekseer texture: " + path)
				return
			var texture := ImageTexture.create_from_image(image)
			texture.take_over_path(path)
			cached_textures[path] = texture
	# These two original audio files are absent from the supplied archive. Cache
	# empty streams so the unchanged MagicWater effect remains silent, not noisy.
	if effect_name == "MagicWater":
		for sound_name in ["effects_35.wav", "effects_36.wav"]:
			var path: String = BASE + "Sound/" + sound_name
			if not cached_sounds.has(path):
				var silent := AudioStreamWAV.new()
				silent.data = PackedByteArray([128])
				silent.take_over_path(path)
				cached_sounds[path] = silent
	var path: String = BASE + effect_name + ".efkefc"
	if not cached_effects.has(path):
		var effect: Resource = ClassDB.instantiate("EffekseerEffect")
		effect.call("import", path, true)
		effect.take_over_path(path)
		cached_effects[path] = effect
	var emitter: Node3D = ClassDB.instantiate("EffekseerEmitter3D")
	emitter.name = effect_name + "Emitter"
	emitter.set("effect", cached_effects[path])
	emitter.set("autoplay", false)
	add_child(emitter)
	emitter.connect("finished", queue_free)
	emitter.call("play")
	# Safety cleanup if the backend cannot emit a finished signal.
	get_tree().create_timer(12.0).timeout.connect(_cleanup_if_alive)

func _process(_delta: float) -> void:
	if is_instance_valid(projectile) and not projectile.is_queued_for_deletion():
		global_position = projectile.global_position

func _cleanup_if_alive() -> void:
	queue_free()
