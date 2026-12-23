extends Control
## A part of the HUD that seldom changes. It is drawn directly while it changes;
## once it rests, its many shapes are painted into one picture of the same pixels
## and the screen gets that single picture instead.
const REST := 6 # Frames without a change before the picture is made.

var painter: Callable # func(canvas: CanvasItem) -> void
var _view: SubViewport
var _easel: Node2D # A Control of no size would be culled.
var _picture: TextureRect
var _key: Array = []
var _area := Rect2()
var _still := 0

func _init(paint: Callable) -> void:
	painter = paint
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	_view = SubViewport.new()
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.canvas_item_default_texture_filter = get_viewport().canvas_item_default_texture_filter
	add_child(_view)
	_easel = Node2D.new()
	_easel.texture_filter = (get_parent() as CanvasItem).texture_filter
	_easel.draw.connect(func() -> void: painter.call(_easel))
	_view.add_child(_easel)
	_picture = TextureRect.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.visible = false
	# What was blended onto an empty picture is already multiplied by its alpha.
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_picture.material = blend
	add_child(_picture)

## Call every frame: `area` holds everything the painter draws and `key` all it
## depends on.
func update(area: Rect2, key: Array) -> void:
	var stretch := get_viewport().get_final_transform().get_scale()
	key.append(stretch)
	if area != _area or key != _key:
		_area = area
		_key = key
		_still = 0
		_picture.visible = false
		queue_redraw()
		return
	if _still > REST + 2:
		return
	_still += 1
	if _still == REST:
		# Whole screen pixels, so the picture lands exactly where the shapes were.
		var origin := global_position * stretch
		var from := (origin + area.position * stretch).floor() - origin
		var to := (origin + area.end * stretch).ceil() - origin
		_view.size = Vector2i((to - from).round())
		_view.canvas_transform = Transform2D(0.0, stretch, 0.0, -from)
		_view.oversampling_override = stretch.x
		_easel.queue_redraw()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		_picture.texture = _view.get_texture()
		_picture.position = from / stretch
		_picture.size = (to - from) / stretch
	elif _still == REST + 3:
		_picture.visible = true
		queue_redraw()

## The same for a part in constant motion: redrawn on a change, never a picture.
func update_live(key: Array) -> void:
	if key != _key:
		_key = key
		queue_redraw()

func _draw() -> void:
	if not _picture.visible:
		painter.call(self)
