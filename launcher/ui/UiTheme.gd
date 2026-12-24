class_name UiTheme
extends RefCounted
## Builds the calm, mature RPG UI theme for Re - Traveller using the clean HUD
## typeface (Barlow Semi Condensed) and restrained antique-bronze / pine-slate
## surfaces — matching the in-game HUD and loading screen.

const TEX := "res://ui/textures/"
const FONT_HUD := "res://ui/fonts/hud_label.ttf"
const FONT_LOGO := "res://ui/fonts/hud_label.ttf"
const FONT_BODY := "res://ui/fonts/hud_label.ttf"
const FONT_BOLD := "res://ui/fonts/hud_label.ttf"

# Restrained mature RPG palette (forest slate, aged ivory, antique bronze).
const COL_INK := Color(0.92, 0.89, 0.83)
const COL_INK_SOFT := Color(0.76, 0.72, 0.65)
const COL_INK_FAINT := Color(0.62, 0.58, 0.51)
const COL_DARK_INK := Color(0.09, 0.12, 0.13)
const COL_CREAM := Color(0.94, 0.90, 0.83)
const COL_PARCH := Color(0.85, 0.80, 0.71)
const COL_BRASS := Color(0.84, 0.75, 0.57)
const COL_BRASS_DIM := Color(0.66, 0.58, 0.45)
const COL_RUST := Color(0.86, 0.56, 0.44)
const COL_GREEN := Color(0.60, 0.76, 0.63)
const COL_TEAL := Color(0.55, 0.72, 0.70)
const COL_SHADOW := Color(0.04, 0.06, 0.07, 0.55)

static var _cache: Theme = null


static func get_theme() -> Theme:
	if _cache == null:
		_cache = build()
	return _cache


static func build() -> Theme:
	var t := Theme.new()
	var f_hud := _font(FONT_HUD)
	t.default_font = f_hud
	t.default_font_size = 19

	# ---------------------------------------------------------------- labels --
	t.set_font("font", "Label", f_hud)
	t.set_font_size("font_size", "Label", 19)
	t.set_color("font_color", "Label", COL_CREAM)
	t.set_color("font_shadow_color", "Label", COL_SHADOW)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_constant("line_spacing", "Label", 5)

	_label(t, "TitleLabel", f_hud, 54, COL_CREAM, 2)
	_label(t, "SubtitleLabel", f_hud, 21, COL_BRASS, 1)
	_label(t, "PanelHeading", f_hud, 16, COL_BRASS_DIM, 0)
	_label(t, "StateTitle", f_hud, 30, COL_CREAM, 1)
	_label(t, "DetailLabel", f_hud, 18, COL_INK_SOFT, 0)
	_label(t, "SmallLabel", f_hud, 16, COL_INK_SOFT, 0)
	_label(t, "TinyLabel", f_hud, 15, COL_INK_FAINT, 0)
	_label(t, "InkLabel", f_hud, 17, COL_BRASS, 0)
	_label(t, "VersionBadge", f_hud, 16, COL_BRASS, 0)
	_label(t, "ErrorLabel", f_hud, 18, COL_RUST, 0)

	# --------------------------------------------------------------- buttons --
	_button_variation(t, "PrimaryButton", f_hud, 22, COL_DARK_INK,
		_tex("button_gold_normal.png", 12, 22, 10), _tex("button_gold_hover.png", 12, 22, 10),
		_tex("button_gold_pressed.png", 12, 22, 10), _tex("button_gold_pressed.png", 12, 22, 10),
		false)
	_button_variation(t, "SecondaryButton", f_hud, 18, COL_CREAM,
		_tex("button_wood_normal.png", 12, 18, 8), _tex("button_wood_hover.png", 12, 18, 8),
		_tex("button_wood_pressed.png", 12, 18, 8), _tex("button_wood_pressed.png", 12, 18, 8),
		true)

	# ---------------------------------------------------------------- panels --
	t.set_type_variation("ParchmentPanel", "PanelContainer")
	t.set_stylebox("panel", "ParchmentPanel", _calm_panel(Color(0.075, 0.102, 0.110, 0.90), Color(0.71, 0.60, 0.45, 0.55), 6, 28, 24))
	t.set_type_variation("InkPanel", "PanelContainer")
	t.set_stylebox("panel", "InkPanel", _calm_panel(Color(0.068, 0.092, 0.100, 0.86), Color(0.71, 0.60, 0.45, 0.34), 5, 20, 14))
	t.set_type_variation("ModalPanel", "PanelContainer")
	t.set_stylebox("panel", "ModalPanel", _calm_panel(Color(0.078, 0.106, 0.115, 0.96), Color(0.76, 0.65, 0.49, 0.65), 8, 32, 26))
	t.set_type_variation("VersionBadgePanel", "PanelContainer")
	t.set_stylebox("panel", "VersionBadgePanel", _calm_panel(Color(0.105, 0.140, 0.148, 0.92), Color(0.71, 0.60, 0.45, 0.45), 4, 12, 4))
	t.set_stylebox("panel", "PanelContainer", _calm_panel(Color(0.068, 0.092, 0.100, 0.86), Color(0.71, 0.60, 0.45, 0.34), 5, 18, 14))
	t.set_type_variation("CrestFrame", "PanelContainer")
	t.set_stylebox("panel", "CrestFrame", _tex("icon_frame.png", 16, 12, 12))

	# ---------------------------------------------------------------- progress --
	var track := _calm_panel(Color(0.055, 0.075, 0.082, 0.95), Color(0.71, 0.60, 0.45, 0.42), 4, 2, 2)
	var fill := _calm_panel(Color(0.80, 0.69, 0.50, 1.0), Color(0.88, 0.78, 0.61, 0.75), 3, 2, 2)
	t.set_stylebox("background", "ProgressBar", track)
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_font_size("font_size", "ProgressBar", 0)

	# ------------------------------------------------------------- scrollbar --
	var grab := StyleBoxFlat.new()
	grab.bg_color = COL_BRASS_DIM
	grab.set_corner_radius_all(3)
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = COL_BRASS
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.08, 0.11, 0.12, 0.45)
	bar_bg.set_corner_radius_all(3)
	for sb in [grab, grab_hi, bar_bg] as Array[StyleBoxFlat]:
		sb.content_margin_left = 0
		sb.content_margin_right = 0
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
	t.set_stylebox("scroll", "VScrollBar", bar_bg)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab_hi)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab_hi)

	# -------------------------------------------------------------- rich text --
	t.set_font("normal_font", "RichTextLabel", f_hud)
	t.set_font("bold_font", "RichTextLabel", f_hud)
	t.set_font_size("normal_font_size", "RichTextLabel", 17)
	t.set_font_size("bold_font_size", "RichTextLabel", 17)
	t.set_color("default_color", "RichTextLabel", COL_INK_SOFT)
	t.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	t.set_constant("line_separation", "RichTextLabel", 6)

	# -------------------------------------------------------------- tooltip ----
	t.set_stylebox("panel", "TooltipPanel", _calm_panel(Color(0.068, 0.092, 0.100, 0.95), Color(0.71, 0.60, 0.45, 0.50), 5, 14, 10))
	t.set_font("font", "TooltipLabel", f_hud)
	t.set_font_size("font_size", "TooltipLabel", 16)
	t.set_color("font_color", "TooltipLabel", COL_CREAM)
	return t


# ------------------------------------------------------------------ helpers --
static func _calm_panel(bg: Color, border: Color, radius: int, mx: int, my: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func _font(path: String) -> FontFile:
	var f: FontFile = null
	if ResourceLoader.exists(path):
		f = load(path) as FontFile
	if f == null:
		f = FontFile.new()
		if f.load_dynamic_font(path) != OK:
			Log.warn("Font tidak bisa dimuat: %s" % path)
			return f
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_LIGHT
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	f.multichannel_signed_distance_field = false
	f.generate_mipmaps = false
	f.allow_system_fallback = false
	return f


static func _tex(file: String, margin: int, mx: int, my: int) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	var path := TEX + file
	if ResourceLoader.exists(path):
		sb.texture = load(path)
	sb.set_texture_margin_all(margin)
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	return sb


static func _label(t: Theme, variation: String, font: Font, size: int, color: Color, shadow_y: int = 1) -> void:
	t.set_type_variation(variation, "Label")
	t.set_font("font", variation, font)
	t.set_font_size("font_size", variation, size)
	t.set_color("font_color", variation, color)
	t.set_color("font_shadow_color", variation, COL_SHADOW)
	t.set_constant("shadow_offset_x", variation, 0)
	t.set_constant("shadow_offset_y", variation, shadow_y)
	t.set_constant("shadow_outline_size", variation, 0)
	t.set_constant("line_spacing", variation, 5)


static func _button_variation(t: Theme, variation: String, font: Font, size: int, color: Color,
		normal: StyleBox, hover: StyleBox, pressed: StyleBox, disabled: StyleBox,
		dark_outline: bool) -> void:
	t.set_type_variation(variation, "Button")
	t.set_font("font", variation, font)
	t.set_font_size("font_size", variation, size)
	t.set_color("font_color", variation, color)
	t.set_color("font_hover_color", variation, color)
	t.set_color("font_pressed_color", variation, color)
	t.set_color("font_focus_color", variation, color)
	t.set_color("font_disabled_color", variation, Color(color.r, color.g, color.b, 0.42))
	t.set_color("font_outline_color", variation, Color(0.06, 0.08, 0.09, 0.8) if dark_outline else Color(0.86, 0.76, 0.58, 0.35))
	t.set_constant("outline_size", variation, 0)
	t.set_constant("h_separation", variation, 10)
	t.set_stylebox("normal", variation, normal)
	t.set_stylebox("hover", variation, hover)
	t.set_stylebox("pressed", variation, pressed)
	t.set_stylebox("disabled", variation, disabled)
	t.set_stylebox("focus", variation, StyleBoxEmpty.new())
