extends Node

## Automated verification scene for the 7-stage Pixelizer pipeline.
## Generates a noisy 256x256 "raw AI watchtower" with soft alpha edges, cream background,
## out-of-palette gradients, and a bright magenta banner, then validates the 32x32 output.


func _ready() -> void:
	var raw := _make_synthetic_ai_tower(256, 256)
	var palette: PackedColorArray = Pixelizer.load_palette(Pixelizer.DEFAULT_PALETTE_PATH)
	if palette.size() != 32:
		print("PIXELIZER_SELF_TEST: FAIL expected 32 palette colors, got %d" % palette.size())
		get_tree().quit(1)
		return

	var res: Dictionary = Pixelizer.convert_image(raw, {
		"target_size": Vector2i(32, 32),
		"palette": palette,
		"mode": "sprite",
		"pivot": "bottom_center",
		"add_outline": true,
		"extract_team_mask": true,
	})

	var out_img: Image = res["image"]
	var mask_img: Image = res["mask"]
	if out_img == null or mask_img == null:
		print("PIXELIZER_SELF_TEST: FAIL missing output image or mask")
		get_tree().quit(1)
		return

	if out_img.get_size() != Vector2i(32, 32) or mask_img.get_size() != Vector2i(32, 32):
		print("PIXELIZER_SELF_TEST: FAIL wrong output size %s" % str(out_img.get_size()))
		get_tree().quit(1)
		return

	out_img.save_png(ProjectSettings.globalize_path("user://pixelizer_test_tower.png"))
	mask_img.save_png(ProjectSettings.globalize_path("user://pixelizer_test_tower_mask.png"))

	var opaque_count: int = 0
	var outline_count: int = 0
	var mask_count: int = 0
	var non_binary_alpha: int = 0
	var non_palette: int = 0

	for y in range(32):
		for x in range(32):
			var c: Color = out_img.get_pixel(x, y)
			var m: Color = mask_img.get_pixel(x, y)
			if c.a > 0.01 and c.a < 0.99:
				non_binary_alpha += 1
			if c.a >= 0.5:
				opaque_count += 1
				if m.r > 0.5:
					mask_count += 1
				else:
					if _color_eq(c, Pixelizer.OUTLINE_COLOR):
						outline_count += 1
					if not _in_palette(c, palette):
						non_palette += 1

	var ok: bool = (
		opaque_count > 100
		and non_binary_alpha == 0
		and non_palette == 0
		and outline_count > 10
		and mask_count > 4
	)
	if ok:
		print("PIXELIZER_SELF_TEST: PASS size=32x32 opaque=%d outline=%d team_mask=%d non_binary=0 non_palette=0" % [
			opaque_count, outline_count, mask_count
		])
	else:
		print("PIXELIZER_SELF_TEST: FAIL opaque=%d outline=%d mask=%d non_binary=%d non_palette=%d" % [
			opaque_count, outline_count, mask_count, non_binary_alpha, non_palette
		])
	await get_tree().create_timer(15.0, true, false, true).timeout
	get_tree().quit(0 if ok else 1)


func _make_synthetic_ai_tower(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.957, 0.945, 0.918, 1.0)) # Solid cream AI background
	for y in range(40, 224):
		for x in range(72, 184):
			# Stone tower body with out-of-palette noisy gradient
			var grad: float = float(x - 72) / 112.0
			var noise_v: float = sin(float(x) * 0.31) * 0.04
			var col := Color(0.55 + grad * 0.12 + noise_v, 0.57 + grad * 0.10, 0.61 + grad * 0.08, 1.0)
			# Soft anti-aliased border pixels to simulate raw AI edges
			if x <= 74 or x >= 181:
				col = col.lerp(Color(0.957, 0.945, 0.918, 1.0), 0.45)
			img.set_pixel(x, y, col)
	# Bright magenta banner on top-center for team-mask extraction
	for y in range(52, 92):
		for x in range(100, 156):
			var shade: float = 0.85 + 0.15 * float(156 - x) / 56.0
			img.set_pixel(x, y, Color(shade, 0.05, shade * 0.95, 1.0))
	# Dark arched doorway
	for y in range(175, 224):
		for x in range(112, 144):
			img.set_pixel(x, y, Color(0.24, 0.16, 0.11, 1.0))
	return img


func _color_eq(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.015 and absf(a.g - b.g) < 0.015 and absf(a.b - b.b) < 0.015


func _in_palette(c: Color, palette: PackedColorArray) -> bool:
	for p in palette:
		if _color_eq(c, p):
			return true
	return false
