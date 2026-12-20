extends MeshInstance3D

func _ready() -> void:
	# Tekstur kotak placeholder dibuat lokal, tanpa impor aset atau shader khusus.
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var tile := ((x >> 4) + (y >> 4)) % 2
			var color := Color(0.12, 0.21, 0.20) if tile == 0 else Color(0.15, 0.25, 0.23)
			if x % 16 == 0 or y % 16 == 0:
				color *= 0.75
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_repeat = true
	material.uv1_scale = Vector3(30, 30, 1)
	material.roughness = 1.0
	material_override = material
