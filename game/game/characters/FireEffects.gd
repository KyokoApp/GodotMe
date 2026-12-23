extends RefCounted
## Flight plume and impact sound of the thrown skill.

const IMPACT_AUDIO := "res://game/audio/sfx/fire_impact.wav"

static func add_flames(orb: Node3D, _direction: Vector3) -> void:
	var plume := Node3D.new()
	plume.name = "FirePlume"
	plume.set_script(load("res://game/characters/FirePlume.gd"))
	orb.add_child(plume)
	plume.call("configure", false, orb)

# The visible impact is the shared ice burst (SwordVfx.gd); this is its sound.
static func play_impact_sound(parent: Node, point: Vector3, on_ground: bool) -> void:
	var audio := AudioStreamPlayer3D.new()
	audio.name = "FireImpactAudio"
	audio.stream = _impact_sound()
	audio.volume_db = -4.0 if on_ground else -6.0
	audio.max_distance = 30.0
	parent.add_child(audio)
	audio.global_position = point
	if audio.stream != null:
		audio.play()
	parent.get_tree().create_timer(1.0).timeout.connect(audio.queue_free)

static func _impact_sound() -> AudioStreamWAV:
	if not FileAccess.file_exists(IMPACT_AUDIO):
		return null
	var bytes := FileAccess.get_file_as_bytes(IMPACT_AUDIO)
	if bytes.size() < 44 or bytes.slice(36, 40).get_string_from_ascii() != "data":
		return null
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.stereo = false
	stream.data = bytes.slice(44)
	return stream
