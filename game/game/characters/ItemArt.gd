extends Control
## Little drawn pictures for the medieval pieces the shop sells, and for
## the shop button itself: chunky wood, stone and iron shapes drawn in the
## HUD's faded-orange family, at whatever size the slot asks for.

var item_id := ""

const WOOD_DARK := Color(0.40, 0.26, 0.17)
const WOOD_MID := Color(0.56, 0.37, 0.22)
const WOOD_LIGHT := Color(0.68, 0.47, 0.28)
const MORTAR := Color(0.30, 0.29, 0.28)
const STONE_A := Color(0.55, 0.55, 0.52)
const STONE_B := Color(0.68, 0.68, 0.63)
const IRON := Color(0.23, 0.22, 0.25)
const GOLD := Color(0.92, 0.72, 0.30)
const GLOW := Color(1.0, 0.78, 0.38)
const RED := Color(0.72, 0.30, 0.24)
const CREAM := Color(0.98, 0.93, 0.85)


func _draw() -> void:
	var w := size.x
	var h := size.y
	match item_id:
		"fence":
			_draw_fence(w, h)
		"wood_wall":
			_draw_wood_wall(w, h)
		"gate":
			_draw_gate(w, h)
		"stone_wall":
			_draw_stone_wall(w, h)
		"lantern":
			_draw_lantern(w, h)
		"barrel":
			_draw_barrel(w, h)
		"crate":
			_draw_crate(w, h)
		"torch":
			_draw_torch(w, h)
		"shop":
			_draw_shop(w, h)


func _post(x: float, w: float, h: float, top: float, bottom: float) -> void:
	draw_rect(Rect2(x * w, top * h, 0.11 * w, (bottom - top) * h), WOOD_DARK)
	draw_colored_polygon(PackedVector2Array([
		Vector2(x * w, top * h), Vector2((x + 0.11) * w, top * h),
		Vector2((x + 0.055) * w, (top - 0.09) * h)]), WOOD_MID)


func _draw_fence(w: float, h: float) -> void:
	for y in [0.36, 0.60]:
		draw_rect(Rect2(0.06 * w, y * h, 0.88 * w, 0.10 * h), WOOD_MID)
	for x in [0.16, 0.445, 0.73]:
		_post(x, w, h, 0.20, 0.86)


func _draw_wood_wall(w: float, h: float) -> void:
	for i in 4:
		var c := WOOD_MID if i % 2 == 0 else WOOD_LIGHT
		draw_rect(Rect2(0.08 * w, (0.14 + i * 0.20) * h, 0.84 * w, 0.17 * h), c)
	for x in [0.14, 0.43, 0.72]:
		draw_rect(Rect2(x * w, 0.08 * h, 0.13 * w, 0.84 * h), WOOD_DARK)
	draw_rect(Rect2(0.06 * w, 0.06 * h, 0.88 * w, 0.10 * h), WOOD_DARK)


func _draw_gate(w: float, h: float) -> void:
	for x in [0.10, 0.79]:
		draw_rect(Rect2(x * w, 0.12 * h, 0.11 * w, 0.80 * h), WOOD_DARK)
	draw_rect(Rect2(0.06 * w, 0.06 * h, 0.88 * w, 0.11 * h), WOOD_DARK)
	for side in [0.21, 0.50]:
		draw_rect(Rect2(side * w, 0.17 * h, 0.29 * w, 0.75 * h), WOOD_MID)
		for i in 3:
			draw_line(Vector2((side + 0.10 + i * 0.09) * w, 0.20 * h),
					Vector2((side + 0.10 + i * 0.09) * w, 0.89 * h), WOOD_DARK, 0.035 * w, true)
	for y in [0.34, 0.62]:
		draw_rect(Rect2(0.21 * w, y * h, 0.58 * w, 0.07 * h), IRON)
	for x in [0.44, 0.56]:
		draw_arc(Vector2(x * w, 0.52 * h), 0.045 * w, 0.0, TAU, 20, IRON, 0.045 * w, true)


func _draw_stone_wall(w: float, h: float) -> void:
	draw_rect(Rect2(0.08 * w, 0.14 * h, 0.84 * w, 0.74 * h), MORTAR)
	for row in 3:
		var y := (0.17 + row * 0.245) * h
		var offset := 0.0 if row % 2 == 0 else 0.17
		for col in 4:
			var x := (0.11 + offset + col * 0.21) * w
			if x > 0.80 * w:
				continue
			var bw: float = minf(0.18 * w, 0.89 * w - x)
			draw_rect(Rect2(x, y, bw, 0.20 * h), STONE_A if (row + col) % 2 == 0 else STONE_B)


func _draw_lantern(w: float, h: float) -> void:
	draw_rect(Rect2(0.16 * w, 0.88 * h, 0.30 * w, 0.07 * h), WOOD_DARK)
	draw_rect(Rect2(0.27 * w, 0.30 * h, 0.09 * w, 0.60 * h), WOOD_DARK)
	draw_rect(Rect2(0.27 * w, 0.14 * h, 0.42 * w, 0.09 * h), WOOD_DARK)
	draw_line(Vector2(0.60 * w, 0.23 * h), Vector2(0.60 * w, 0.30 * h), IRON, 0.05 * w, true)
	draw_circle(Vector2(0.60 * w, 0.44 * h), 0.20 * w, Color(1.0, 0.80, 0.40, 0.22))
	draw_rect(Rect2(0.50 * w, 0.30 * h, 0.20 * w, 0.28 * h), IRON)
	draw_rect(Rect2(0.54 * w, 0.34 * h, 0.12 * w, 0.20 * h), GLOW)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.47 * w, 0.30 * h), Vector2(0.73 * w, 0.30 * h),
		Vector2(0.60 * w, 0.20 * h)]), IRON)


func _draw_barrel(w: float, h: float) -> void:
	draw_rect(Rect2(0.26 * w, 0.12 * h, 0.48 * w, 0.76 * h), WOOD_MID)
	draw_rect(Rect2(0.26 * w, 0.12 * h, 0.12 * w, 0.76 * h), WOOD_DARK)
	draw_rect(Rect2(0.62 * w, 0.12 * h, 0.12 * w, 0.76 * h), WOOD_DARK)
	draw_rect(Rect2(0.22 * w, 0.08 * h, 0.56 * w, 0.09 * h), WOOD_LIGHT)
	for y in [0.30, 0.66]:
		draw_rect(Rect2(0.24 * w, y * h, 0.52 * w, 0.07 * h), IRON)


func _draw_crate(w: float, h: float) -> void:
	draw_rect(Rect2(0.16 * w, 0.20 * h, 0.68 * w, 0.68 * h), WOOD_MID)
	for i in 3:
		draw_line(Vector2(0.16 * w, (0.36 + i * 0.17) * h),
				Vector2(0.84 * w, (0.36 + i * 0.17) * h), WOOD_DARK, 0.04 * w, true)
	draw_line(Vector2(0.19 * w, 0.24 * h), Vector2(0.81 * w, 0.84 * h), WOOD_DARK, 0.07 * w, true)
	draw_line(Vector2(0.81 * w, 0.24 * h), Vector2(0.19 * w, 0.84 * h), WOOD_DARK, 0.07 * w, true)
	draw_rect(Rect2(0.16 * w, 0.20 * h, 0.68 * w, 0.68 * h), WOOD_DARK, false, 0.06 * w)


func _draw_torch(w: float, h: float) -> void:
	draw_line(Vector2(0.34 * w, 0.94 * h), Vector2(0.54 * w, 0.46 * h), WOOD_DARK, 0.11 * w, true)
	draw_line(Vector2(0.40 * w, 0.81 * h), Vector2(0.46 * w, 0.75 * h), IRON, 0.13 * w, true)
	draw_line(Vector2(0.46 * w, 0.73 * h), Vector2(0.52 * w, 0.67 * h), IRON, 0.13 * w, true)
	draw_circle(Vector2(0.57 * w, 0.34 * h), 0.17 * w, Color(1.0, 0.62, 0.24, 0.25))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.57 * w, 0.08 * h), Vector2(0.70 * w, 0.28 * h),
		Vector2(0.68 * w, 0.46 * h), Vector2(0.47 * w, 0.46 * h),
		Vector2(0.45 * w, 0.28 * h)]), Color(0.95, 0.55, 0.20))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.57 * w, 0.20 * h), Vector2(0.64 * w, 0.34 * h),
		Vector2(0.62 * w, 0.46 * h), Vector2(0.53 * w, 0.46 * h),
		Vector2(0.51 * w, 0.34 * h)]), GOLD)


func _draw_shop(w: float, h: float) -> void:
	# Striped awning over a market counter, with a gold coin.
	var awning := PackedVector2Array([
		Vector2(0.10 * w, 0.44 * h), Vector2(0.90 * w, 0.44 * h),
		Vector2(0.79 * w, 0.16 * h), Vector2(0.21 * w, 0.16 * h)])
	draw_colored_polygon(awning, RED)
	for i in 3:
		var x0 := (0.30 + i * 0.20) * w
		var y0 := 0.16 * h
		draw_colored_polygon(PackedVector2Array([
			Vector2(x0, y0), Vector2(x0 + 0.10 * w, y0),
			Vector2((x0 + 0.10 * w) * 1.0 + 0.045 * w, 0.44 * h),
			Vector2(x0 + 0.045 * w, 0.44 * h)]), CREAM)
	for x in [0.16, 0.79]:
		draw_rect(Rect2(x * w, 0.44 * h, 0.07 * w, 0.46 * h), WOOD_DARK)
	draw_rect(Rect2(0.18 * w, 0.66 * h, 0.64 * w, 0.24 * h), WOOD_MID)
	draw_rect(Rect2(0.14 * w, 0.60 * h, 0.72 * w, 0.08 * h), WOOD_LIGHT)
	draw_circle(Vector2(0.50 * w, 0.52 * h), 0.085 * w, GOLD)
	draw_arc(Vector2(0.50 * w, 0.52 * h), 0.05 * w, 0.0, TAU, 20, WOOD_DARK, 0.03 * w, true)
