extends Control
## Little drawn pictures for the medieval pieces the shop sells, and for
## the shop button itself: chunky wood, stone and iron shapes drawn in the
## HUD's faded-orange family, at whatever size the slot asks for.

var item_id := ""

const WOOD_DARK := Color(0.23, 0.13, 0.08)
const WOOD_MID := Color(0.62, 0.42, 0.25)
const WOOD_LIGHT := Color(0.74, 0.53, 0.32)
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
		"coin":
			_draw_coin(w, h)
		"food_apple":
			_draw_apple(w, h)
		"food_bread":
			_draw_bread(w, h)
		"food_berry":
			_draw_berry_juice(w, h)
		"food_milk":
			_draw_spiced_milk(w, h)
		"food_soup":
			_draw_mushroom_soup(w, h)
		"food_travel":
			_draw_travel_pack(w, h)


func _ellipse(cx: float, cy: float, rx: float, ry: float, w: float, h: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		pts.append(Vector2((cx + cos(a) * rx) * w, (cy + sin(a) * ry) * h))
	return pts


func _steam(x: float, w: float, h: float) -> void:
	var c := Color(0.92, 0.90, 0.86, 0.55)
	for s in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 5:
			var off := 0.035 * w * sin(float(i) * 1.7 + (1.0 if s > 0.0 else 0.0))
			pts.append(Vector2((x + s * 0.07) * w + off, (0.34 - float(i) * 0.055) * h))
		for i in 4:
			draw_line(pts[i], pts[i + 1], c, 0.032 * w, true)


func _draw_coin(w: float, h: float) -> void:
	var c := Vector2(0.5 * w, 0.5 * h)
	draw_circle(c, 0.36 * w, GOLD)
	draw_arc(c, 0.30 * w, 0.0, TAU, 28, Color(0.72, 0.50, 0.16), 0.05 * w, true)
	draw_circle(c, 0.23 * w, Color(1.0, 0.84, 0.45))
	var spark := PackedVector2Array([
		c + Vector2(0.0, -0.13) * w, c + Vector2(0.035, -0.035) * w,
		c + Vector2(0.11, 0.0) * w, c + Vector2(0.035, 0.035) * w,
		c + Vector2(0.0, 0.13) * w, c + Vector2(-0.035, 0.035) * w,
		c + Vector2(-0.11, 0.0) * w, c + Vector2(-0.035, -0.035) * w])
	draw_colored_polygon(spark, Color(0.72, 0.50, 0.16))
	draw_circle(Vector2(0.38 * w, 0.36 * h), 0.05 * w, Color(1.0, 1.0, 1.0, 0.45))


func _draw_apple(w: float, h: float) -> void:
	var red := Color(0.78, 0.22, 0.16)
	draw_circle(Vector2(0.40 * w, 0.60 * h), 0.26 * w, red)
	draw_circle(Vector2(0.60 * w, 0.60 * h), 0.26 * w, red)
	draw_circle(Vector2(0.50 * w, 0.66 * h), 0.25 * w, red)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.56 * w, 0.24 * h), Vector2(0.80 * w, 0.16 * h),
		Vector2(0.82 * w, 0.32 * h), Vector2(0.60 * w, 0.38 * h)]), Color(0.35, 0.62, 0.25))
	draw_line(Vector2(0.50 * w, 0.42 * h), Vector2(0.55 * w, 0.20 * h), WOOD_DARK, 0.06 * w, true)
	draw_circle(Vector2(0.38 * w, 0.50 * h), 0.07 * w, Color(1.0, 1.0, 1.0, 0.5))


func _draw_bread(w: float, h: float) -> void:
	var crust := Color(0.85, 0.62, 0.34)
	var dark := Color(0.72, 0.48, 0.24)
	draw_circle(Vector2(0.5 * w, 0.44 * h), 0.32 * w, crust)
	draw_rect(Rect2(0.18 * w, 0.44 * h, 0.64 * w, 0.34 * h), crust)
	draw_rect(Rect2(0.18 * w, 0.70 * h, 0.64 * w, 0.08 * h), dark)
	for i in 3:
		var x := (0.36 + float(i) * 0.14) * w
		draw_line(Vector2(x, 0.30 * h), Vector2(x + 0.07 * w, 0.40 * h), Color(0.96, 0.86, 0.62), 0.045 * w, true)


func _draw_berry_juice(w: float, h: float) -> void:
	var liquid := Color(0.66, 0.24, 0.42)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.32 * w, 0.38 * h), Vector2(0.68 * w, 0.38 * h),
		Vector2(0.63 * w, 0.84 * h), Vector2(0.37 * w, 0.84 * h)]), liquid)
	draw_line(Vector2(0.37 * w, 0.80 * h), Vector2(0.44 * w, 0.80 * h), Color(1.0, 1.0, 1.0, 0.35), 0.05 * w, true)
	draw_rect(Rect2(0.28 * w, 0.30 * h, 0.44 * w, 0.07 * h), CREAM)
	draw_line(Vector2(0.30 * w, 0.36 * h), Vector2(0.38 * w, 0.84 * h), CREAM, 0.045 * w, true)
	draw_line(Vector2(0.70 * w, 0.36 * h), Vector2(0.62 * w, 0.84 * h), CREAM, 0.045 * w, true)
	draw_line(Vector2(0.60 * w, 0.34 * h), Vector2(0.74 * w, 0.10 * h), RED, 0.075 * w, true)
	draw_circle(Vector2(0.34 * w, 0.28 * h), 0.09 * w, Color(0.42, 0.22, 0.58))
	draw_circle(Vector2(0.31 * w, 0.25 * h), 0.03 * w, Color(1.0, 1.0, 1.0, 0.5))


func _draw_spiced_milk(w: float, h: float) -> void:
	_steam(0.5, w, h)
	var cream := Color(0.94, 0.87, 0.72)
	draw_rect(Rect2(0.28 * w, 0.42 * h, 0.44 * w, 0.40 * h), cream)
	draw_arc(Vector2(0.72 * w, 0.62 * h), 0.13 * w, -PI * 0.5, PI * 0.5, 16, cream, 0.07 * w, true)
	draw_colored_polygon(_ellipse(0.5, 0.42, 0.22, 0.07, w, h), Color(0.80, 0.60, 0.38))
	draw_circle(Vector2(0.44 * w, 0.70 * h), 0.05 * w, Color(0.72, 0.50, 0.30))
	draw_circle(Vector2(0.58 * w, 0.64 * h), 0.035 * w, Color(0.72, 0.50, 0.30))
	draw_rect(Rect2(0.28 * w, 0.76 * h, 0.44 * w, 0.06 * h), Color(0.80, 0.68, 0.50))


func _draw_mushroom_soup(w: float, h: float) -> void:
	_steam(0.5, w, h)
	var bowl_pts := PackedVector2Array()
	for i in 13:
		var a := PI * float(i) / 12.0
		bowl_pts.append(Vector2((0.5 + cos(a) * 0.36) * w, (0.50 + sin(a) * 0.28) * h))
	draw_colored_polygon(bowl_pts, Color(0.45, 0.30, 0.20))
	draw_colored_polygon(_ellipse(0.5, 0.50, 0.36, 0.10, w, h), CREAM)
	draw_colored_polygon(_ellipse(0.5, 0.51, 0.31, 0.075, w, h), Color(0.86, 0.62, 0.32))
	# Mushroom cap and stem riding the soup.
	draw_rect(Rect2(0.38 * w, 0.46 * h, 0.09 * w, 0.09 * h), CREAM)
	var cap_pts := PackedVector2Array()
	for i in 10:
		var a2 := PI + PI * float(i) / 9.0
		cap_pts.append(Vector2((0.425 + cos(a2) * 0.14) * w, (0.47 + sin(a2) * 0.10) * h))
	cap_pts.append(Vector2(0.565 * w, 0.47 * h))
	cap_pts.append(Vector2(0.285 * w, 0.47 * h))
	draw_colored_polygon(cap_pts, Color(0.72, 0.30, 0.20))
	draw_circle(Vector2(0.63 * w, 0.53 * h), 0.055 * w, CREAM)
	draw_rect(Rect2(0.38 * w, 0.76 * h, 0.24 * w, 0.06 * h), WOOD_DARK)


func _draw_travel_pack(w: float, h: float) -> void:
	var sack := Color(0.78, 0.60, 0.38)
	draw_circle(Vector2(0.5 * w, 0.62 * h), 0.31 * w, sack)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.40 * w, 0.46 * h), Vector2(0.60 * w, 0.46 * h),
		Vector2(0.55 * w, 0.30 * h), Vector2(0.45 * w, 0.30 * h)]), sack)
	draw_rect(Rect2(0.41 * w, 0.42 * h, 0.18 * w, 0.07 * h), RED)
	# A loaf peeking out of the top, and an apple tucked on the front.
	draw_circle(Vector2(0.64 * w, 0.30 * h), 0.13 * w, Color(0.85, 0.62, 0.34))
	draw_line(Vector2(0.58 * w, 0.24 * h), Vector2(0.66 * w, 0.32 * h), Color(0.96, 0.86, 0.62), 0.04 * w, true)
	draw_circle(Vector2(0.40 * w, 0.66 * h), 0.09 * w, Color(0.78, 0.22, 0.16))
	draw_line(Vector2(0.40 * w, 0.58 * h), Vector2(0.44 * w, 0.50 * h), WOOD_DARK, 0.035 * w, true)
	draw_rect(Rect2(0.56 * w, 0.72 * h, 0.14 * w, 0.12 * h), Color(0.68, 0.50, 0.30))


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
