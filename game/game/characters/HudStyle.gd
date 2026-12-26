extends RefCounted
## The look every part of the HUD shares: flat black panels with slanted ends, grey
## and white lines, one plain label typeface. Colour is left to the two bars.
const BLACK := Color(0.055, 0.055, 0.063)
const TROUGH := Color(0.185, 0.185, 0.20)
const GREY := Color(0.46, 0.46, 0.49)
const WHITE := Color(0.96, 0.96, 0.96)
const SLANT := 0.5 # Sideways per height of every slanted end.
const FONT_PATH := "res://game/hud/hud_label.ttf"

# Line icons in a circle of radius 100. "L" joins its points with straight lines,
# "C" is a chain of cubic curves: point, two handles, point, two handles, ...
const ICONS := {
	"interact": [["L", [0, 46, 0, -40]], ["L", [-36, -6, 0, -44, 36, -6]]], # Up arrow: talk, board, enter.
	"atk": [
		["C", [-58, 40, -52, -8, -14, -50, 56, -56, 14, -36, -22, -4, -58, 40]],
		["C", [-34, 48, -10, 14, 18, -8, 58, -26]],
		["C", [-6, 48, 8, 28, 26, 14, 48, 6]]
	],
	"ult": [
		["C", [0, 54, -28, 54, -44, 34, -40, 10, -37, -8, -24, -16, -22, -36, -12, -30, -8, -20, -8, -12, 4, -26, 6, -44, -4, -62, 22, -48, 42, -16, 40, 14, 38, 38, 24, 54, 0, 54]],
		["C", [0, 54, -15, 52, -21, 38, -15, 25, -11, 15, 0, 10, 2, -5, 14, 7, 21, 21, 18, 34, 16, 46, 9, 54, 0, 54]]
	],
	"evade": [
		["L", [2, -40, 30, 0, 2, 40]],
		["L", [28, -40, 56, 0, 28, 40]],
		["L", [-52, -24, -14, -24]],
		["L", [-60, 0, 2, 0]],
		["L", [-52, 24, -14, 24]]
	],
	"skill": [
		["*", [0, -11, 0, -58]],
		["*", [-14, -50, 0, -36, 14, -50]],
		["*", [-11, -33, 0, -22, 11, -33]]
	]
}

static func font() -> Font:
	var face := FontFile.new()
	face.data = FileAccess.get_file_as_bytes(FONT_PATH)
	if face.data.is_empty():
		push_error("The HUD typeface failed to load")
		return ThemeDB.fallback_font
	face.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return face

## The strokes of an icon; "*" is one arm of six.
static func strokes(icon: String) -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	for stroke: Array in ICONS[icon]:
		var points := PackedVector2Array()
		var raw: Array = stroke[1]
		for i in range(0, raw.size(), 2):
			points.append(Vector2(raw[i], raw[i + 1]) * 0.01)
		if stroke[0] == "C":
			var curve := PackedVector2Array([points[0]])
			for i in range(0, points.size() - 1, 3):
				for k in range(1, 13):
					curve.append(points[i].bezier_interpolate(points[i + 1], points[i + 2], points[i + 3], k / 12.0))
			points = curve
		if stroke[0] == "*":
			for arm in 6:
				lines.append(Transform2D(TAU * arm / 6.0, Vector2.ZERO) * points)
		else:
			lines.append(points)
	return lines

## A bar or plate leaning to the right; `at` is its upper left corner before the lean.
static func leaning(at: Vector2, extent: Vector2) -> PackedVector2Array:
	var lean := extent.y * SLANT
	return PackedVector2Array([at + Vector2(lean, 0.0), at + Vector2(extent.x + lean, 0.0), at + extent, at + Vector2(0.0, extent.y)])

static func dress(button: Button, face: Font, font_size := 17) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(BLACK, 0.86) if state != "pressed" else Color(0.30, 0.30, 0.32, 0.95)
		box.border_color = Color(WHITE, 0.75)
		box.set_border_width_all(0)
		box.border_width_bottom = 2
		box.skew = Vector2(0.28, 0.0)
		box.anti_aliasing = true
		button.add_theme_stylebox_override(state, box)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, WHITE)
	button.add_theme_font_override("font", face)
	button.add_theme_font_size_override("font_size", font_size)

## Calm, mature RPG action button: matte pine-slate surface, antique-bronze rim,
## warm aged-ivory label, crisp balanced padding — no harsh debug strips.
static func dress_rpg(button: Button, face: Font, font_size := 19) -> void:
	var ivory := Color(0.93, 0.90, 0.83)
	var brass := Color(0.74, 0.67, 0.54, 0.88)
	var brass_hi := Color(0.88, 0.82, 0.70, 0.98)
	var normal_bg := Color(0.12, 0.17, 0.16, 0.92)
	var hover_bg := Color(0.17, 0.23, 0.21, 0.96)
	var press_bg := Color(0.22, 0.29, 0.26, 0.98)
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		if state == "pressed":
			box.bg_color = press_bg
			box.border_color = brass_hi
			box.set_border_width_all(2)
		elif state == "hover":
			box.bg_color = hover_bg
			box.border_color = brass_hi
			box.set_border_width_all(2)
		else:
			box.bg_color = normal_bg
			box.border_color = brass
			box.set_border_width_all(1)
		box.set_corner_radius_all(18)
		box.content_margin_left = 16.0
		box.content_margin_right = 16.0
		box.content_margin_top = 8.0
		box.content_margin_bottom = 8.0
		box.anti_aliasing = true
		button.add_theme_stylebox_override(state, box)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, ivory)
	button.add_theme_font_override("font", face)
	button.add_theme_font_size_override("font_size", font_size)
