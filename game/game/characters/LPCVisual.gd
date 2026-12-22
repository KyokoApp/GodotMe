extends Sprite3D
## LPC animation frames: upstream rows are north, west, south, east.
const SHEETS := {"walk": ["walk.png", 9, 4], "slash": ["slash.png", 6, 4], "spellcast": ["spellcast.png", 7, 4], "hurt": ["hurt.png", 6, 1]}
var textures := {}
var facing := 2
var animation := "walk"
var elapsed := 0.0
var hurt_time := 0.0

func _ready() -> void:
	name = "LPCVisual"
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shaded = false
	transparent = true
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	pixel_size = 0.035
	position.y = 1.05
	for key in SHEETS:
		var image := Image.new()
		var path: String = "res://game/characters/lpc/" + SHEETS[key][0]
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			textures[key] = ImageTexture.create_from_image(image)
	set_animation("walk")

func set_animation(next: String) -> void:
	if not textures.has(next):
		return
	if animation != next or texture == null:
		animation = next
		elapsed = 0.0
		texture = textures[next]
		hframes = SHEETS[next][1]
		vframes = SHEETS[next][2]

func update_visual(direction: Vector3, moving: bool, shot_timer: float, delta: float) -> void:
	if direction.length_squared() > 0.01:
		if absf(direction.x) > absf(direction.z):
			facing = 3 if direction.x > 0 else 1
		else:
			facing = 2 if direction.z > 0 else 0
	if hurt_time > 0.0:
		hurt_time -= delta
		set_animation("hurt")
	elif shot_timer > 0.0:
		set_animation("slash" if shot_timer > 0.64 else "spellcast")
	else:
		set_animation("walk")
	elapsed += delta
	var col := 0
	if animation == "walk" and moving:
		col = int(elapsed * 10.0) % hframes
	elif animation != "walk":
		col = mini(int(elapsed * 11.0), hframes - 1)
	frame = (0 if animation == "hurt" else facing) * hframes + col

func play_hurt() -> void:
	hurt_time = 0.45
	set_animation("hurt")
	elapsed = 0.0
