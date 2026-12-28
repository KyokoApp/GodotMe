extends Node3D
## Lavender's voice: eight recorded lines (Japanese, high and bright) with
## the Indonesian subtitle floating above her head while she speaks. The
## shop panel (LavenderShop.gd) drives the lines: greeting on open, the
## menu suggestion after it, thanks on a buy, how to pay when Zhao is
## short, goodbye on close, and the night-time line after dark. This node
## owns only the player, the subtitle label and the timing.

signal finished_line

const STYLE := preload("res://game/characters/HudStyle.gd")

const LINES: Array[String] = [
	"lav01_sapaan", "lav02_tawaran", "lav03_makanan", "lav04_minuman",
	"lav05_bayar", "lav06_terima_kasih", "lav07_sampai_jumpa", "lav08_malam",
]
const SUBTITLES: Array[String] = [
	"Selamat datang! Selamat datang di Toko Lavender! Santai saja di sini ya!",
	"Rekomendasi hari ini sup hangat dan jus beri manis!",
	"Lapar nggak? Makan yang enak pasti bikin kamu segar lagi!",
	"Haus nggak? Ada teh dingin juga loh!",
	"Bayarnya pakai kayu atau batu saja, boleh kok!",
	"Makasih! Nih, silakan! Selamat makan!",
	"Datang lagi kapan saja ya! Hati-hati di jalan!",
	"Sudah malam ya. Mau istirahat sebentar dengan minuman hangat?",
]
const DIR := "res://game/audio/lavender/"
const SUBTITLE_Y := 1.85

var _player: AudioStreamPlayer3D = null
var _label: Label3D = null
var _left := 0.0
var _current := 0
var _streams: Dictionary = {}


func _ready() -> void:
	_player = AudioStreamPlayer3D.new()
	_player.name = "VoicePlayer"
	_player.max_distance = 32.0
	add_child(_player)
	_label = Label3D.new()
	_label.name = "Subtitle"
	_label.position = Vector3(0.0, SUBTITLE_Y, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 64
	_label.pixel_size = 0.0016
	_label.width = 720.0
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.outline_size = 18
	_label.outline_modulate = Color(0.16, 0.10, 0.05, 0.95)
	_label.modulate = Color(1.0, 0.98, 0.92)
	_label.font = STYLE.font()
	_label.visible = false
	add_child(_label)


## Plays one of her eight lines (1..8) and raises its subtitle. A line
## already playing is cut short, as a new sentence would be.
func say(line: int) -> void:
	if line < 1 or line > LINES.size():
		return
	# From raw pack bytes, like every other sound in the game.
	var stream: AudioStream = _streams.get(line) as AudioStream
	if stream == null:
		var bytes := FileAccess.get_file_as_bytes(DIR + LINES[line - 1] + ".mp3")
		stream = AudioStreamMP3.load_from_buffer(bytes) if not bytes.is_empty() else null
		if stream != null:
			_streams[line] = stream
	if stream == null:
		push_error("LavenderVoice: missing line %d" % line)
		return
	_current = line
	_player.stream = stream
	_player.play()
	_label.text = SUBTITLES[line - 1]
	_label.visible = true
	_left = stream.get_length() + 0.8


func stop_line() -> void:
	if _player != null:
		_player.stop()
	_left = 0.0
	_current = 0
	if _label != null:
		_label.visible = false


func is_speaking() -> bool:
	return _left > 0.0


func current_line() -> int:
	return _current


func subtitle_label() -> Label3D:
	return _label


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		_current = 0
		if _label != null:
			_label.visible = false
		finished_line.emit()
