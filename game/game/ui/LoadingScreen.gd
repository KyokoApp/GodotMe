extends Control
class_name RpgLoadingScreen
## Calm, restrained RPG loading overlay for Re - Traveller.
## Used for genuine staged world boot, map teleport, and house enter/exit.

signal finished

const STYLE := preload("res://game/characters/HudStyle.gd")
const FONT_PATH := "res://game/hud/hud_label.ttf"
const BACKDROP_PATH := "res://game/ui/loading_backdrop.png"

const ICON_PATHS := {
	"island": "res://game/ui/icons/icon_island.png",
	"house": "res://game/ui/icons/icon_house.png",
	"railway": "res://game/ui/icons/icon_railway.png",
	"character": "res://game/ui/icons/icon_character.png",
	"waypoint": "res://game/ui/icons/icon_waypoint.png",
	"station": "res://game/ui/icons/icon_station.png",
	"arena": "res://game/ui/icons/icon_arena.png",
	"lake": "res://game/ui/icons/icon_lake.png",
	"bed": "res://game/ui/icons/icon_bed.png",
	"map": "res://game/ui/icons/icon_map.png",
	"check": "res://game/ui/icons/icon_check.png",
}

var active: bool = false
var _title: String = "RE - TRAVELLER"
var _subtitle: String = "Menyiapkan dunia..."
var _icon_key: String = "island"
var _target_progress: float = 0.0
var _display_progress: float = 0.0
var _elapsed: float = 0.0
var _min_duration: float = 0.45
var _fade_out_duration: float = 0.22
var _fade_out_elapsed: float = -1.0
var _alpha: float = 1.0
var _ready_to_close: bool = false
var _font: Font = null
var _backdrop: Texture2D = null
var _icons: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false
	_sync_size()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_sync_size):
		vp.size_changed.connect(_sync_size)
	_load_assets()


func _sync_size() -> void:
	var vp := get_viewport()
	if vp != null:
		var sz := vp.get_visible_rect().size
		if sz.x >= 10.0 and sz.y >= 10.0:
			anchor_left = 0.0
			anchor_top = 0.0
			anchor_right = 0.0
			anchor_bottom = 0.0
			position = Vector2.ZERO
			size = sz


func _load_assets() -> void:
	if _font == null:
		_font = STYLE.font()
		if _font == null:
			_font = ThemeDB.fallback_font
	if _backdrop == null:
		_backdrop = _load_png(BACKDROP_PATH)
	for key in ICON_PATHS.keys():
		if not _icons.has(key):
			_icons[key] = _load_png(ICON_PATHS[key])


func _load_png(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	return ImageTexture.create_from_image(img)


func begin(title_text: String, subtitle_text: String, icon_key: String = "island", min_duration: float = 0.55) -> void:
	_load_assets()
	_sync_size()
	_title = title_text
	_subtitle = subtitle_text
	_icon_key = icon_key if _icons.has(icon_key) else "island"
	_target_progress = 0.06
	_display_progress = 0.0
	_elapsed = 0.0
	_min_duration = maxf(0.25, min_duration)
	_fade_out_elapsed = -1.0
	_alpha = 1.0
	_ready_to_close = false
	active = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func set_stage(subtitle_text: String, progress: float) -> void:
	_subtitle = subtitle_text
	_target_progress = clampf(maxf(_target_progress, progress), 0.0, 1.0)
	queue_redraw()


func finish_loading(subtitle_text: String = "") -> void:
	if subtitle_text != "":
		_subtitle = subtitle_text
	_target_progress = 1.0
	_ready_to_close = true
	queue_redraw()


func _process(delta: float) -> void:
	if not active:
		return
	_elapsed += delta
	# Smooth, honest monotonic progress fill
	var fill_speed := 2.6 if _ready_to_close else 3.2
	_display_progress = move_toward(_display_progress, _target_progress, delta * fill_speed)

	if _ready_to_close and _elapsed >= _min_duration and _display_progress >= 0.985:
		_display_progress = 1.0
		if _fade_out_elapsed < 0.0:
			_fade_out_elapsed = 0.0
		_fade_out_elapsed += delta
		var t := clampf(_fade_out_elapsed / _fade_out_duration, 0.0, 1.0)
		_alpha = 1.0 - smoothstep(0.0, 1.0, t)
		if t >= 1.0:
			active = false
			visible = false
			mouse_filter = Control.MOUSE_FILTER_IGNORE
			_alpha = 0.0
			finished.emit()
	queue_redraw()


func _draw() -> void:
	if not visible or _alpha <= 0.001:
		return
	var rect := get_rect()
	var vw := rect.size.x
	var vh := rect.size.y
	if vw < 10.0 or vh < 10.0:
		return
	var a := _alpha

	# Full-bleed calm painterly coastal horizon backdrop
	if _backdrop != null:
		draw_texture_rect(_backdrop, rect, false, Color(1.0, 1.0, 1.0, a))
	else:
		draw_rect(rect, Color(0.09, 0.13, 0.12, a))

	var scale_f := clampf(minf(vw / 1280.0, vh / 720.0), 0.55, 1.35)
	var cx := vw * 0.5
	var cy := vh * 0.50

	# Restrained calm RPG crest icon
	var crest_size := roundf(96.0 * scale_f)
	var crest_pos := Vector2(cx - crest_size * 0.5, cy - 132.0 * scale_f)
	if _icons.has(_icon_key):
		draw_texture_rect(_icons[_icon_key], Rect2(crest_pos, Vector2(crest_size, crest_size)), false, Color(1.0, 1.0, 1.0, a))

	# Calm tracked title
	var title_size := maxi(20, roundi(32.0 * scale_f))
	var title_col := Color(0.93, 0.90, 0.83, a)
	_draw_centered_text(_title, Vector2(cx, cy + 4.0 * scale_f), title_size, title_col)

	# Subtle antique-bronze ornament line + central lozenge
	var rule_y := roundf(cy + 26.0 * scale_f)
	var rule_hw := roundf(138.0 * scale_f)
	var brass := Color(0.76, 0.70, 0.57, 0.72 * a)
	draw_line(Vector2(cx - rule_hw, rule_y), Vector2(cx - 14.0 * scale_f, rule_y), brass, maxf(1.0, 1.5 * scale_f))
	draw_line(Vector2(cx + 14.0 * scale_f, rule_y), Vector2(cx + rule_hw, rule_y), brass, maxf(1.0, 1.5 * scale_f))
	var r_d := 4.0 * scale_f
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx, rule_y - r_d),
		Vector2(cx + r_d, rule_y),
		Vector2(cx, rule_y + r_d),
		Vector2(cx - r_d, rule_y),
	]), Color(0.88, 0.84, 0.74, 0.88 * a))

	# Calm slim progress bar (clean matte slate track & soft sage-ivory fill)
	var bar_w := roundf(292.0 * scale_f)
	var bar_h := roundf(8.0 * scale_f)
	var bar_rect := Rect2(roundf(cx - bar_w * 0.5), roundf(cy + 54.0 * scale_f), bar_w, bar_h)
	draw_rect(bar_rect.grow(2.0 * scale_f), Color(0.08, 0.11, 0.10, 0.85 * a))
	draw_rect(bar_rect.grow(1.0 * scale_f), Color(0.65, 0.59, 0.48, 0.65 * a), false, maxf(1.0, 1.2 * scale_f))
	draw_rect(bar_rect, Color(0.11, 0.15, 0.14, 0.95 * a))
	var fw := roundf(bar_w * clampf(_display_progress, 0.0, 1.0))
	if fw >= 2.0:
		var fill_rect := Rect2(bar_rect.position, Vector2(fw, bar_h))
		draw_rect(fill_rect, Color(0.66, 0.74, 0.67, 0.94 * a))
		draw_rect(Rect2(fill_rect.position, Vector2(fw, maxf(1.0, bar_h * 0.35))), Color(0.84, 0.88, 0.82, 0.55 * a))

	# Calm status caption
	var sub_size := maxi(13, roundi(18.0 * scale_f))
	var sub_col := Color(0.76, 0.74, 0.67, 0.92 * a)
	_draw_centered_text(_subtitle, Vector2(cx, cy + 88.0 * scale_f), sub_size, sub_col)


func _draw_centered_text(text: String, baseline_center: Vector2, font_size: int, col: Color) -> void:
	if _font == null or text == "":
		return
	var sz := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pos := Vector2(roundf(baseline_center.x - sz.x * 0.5), roundf(baseline_center.y + sz.y * 0.28))
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
