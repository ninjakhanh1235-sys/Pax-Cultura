class_name Pixelizer
extends RefCounted

## 7-Stage AI-to-Standard-Pixel-Art converter for Pax Cultura.
## Converts high-res AI PNG/JPG/WebP assets into crisp, palette-locked,
## binary-alpha pixel sprites or tiles with optional outlines and team masks.

const OUTLINE_COLOR: Color = Color(0.0784314, 0.0627451, 0.0745098, 1.0) # #141013
const DEFAULT_PALETTE_PATH: String = "res://tools/palettes/pax_cultura_32.hex"
const BAYER_2X2: Array[float] = [-0.035, 0.015, 0.035, -0.015]


static func load_palette(hex_path: String) -> PackedColorArray:
	var colors := PackedColorArray()
	if not FileAccess.file_exists(hex_path):
		push_warning("Pixelizer: Palette not found at %s" % hex_path)
		return colors
	var f := FileAccess.open(hex_path, FileAccess.READ)
	if f == null:
		return colors
	while not f.eof_reached():
		var line: String = f.get_line().strip_edges()
		if line.is_empty() or line.begins_with("//") or line.begins_with(";"):
			continue
		if line.begins_with("#"):
			line = line.substr(1).strip_edges()
		if line.length() == 6 or line.length() == 8:
			colors.append(Color.html(line))
	return colors


static func convert_image(src_img: Image, options: Dictionary = {}) -> Dictionary:
	var target_size: Vector2i = options.get("target_size", Vector2i(16, 16))
	var mode: String = str(options.get("mode", "sprite"))
	var pivot: String = str(options.get("pivot", "bottom_center"))
	var add_outline: bool = bool(options.get("add_outline", mode == "sprite"))
	var dither: bool = bool(options.get("dither", false))
	var extract_team_mask: bool = bool(options.get("extract_team_mask", false))
	var chroma_tolerance: float = float(options.get("chroma_tolerance", 0.14))
	var palette_path: String = str(options.get("palette_path", DEFAULT_PALETTE_PATH))
	var palette: PackedColorArray = options.get("palette", PackedColorArray())
	if palette.is_empty() and not palette_path.is_empty():
		palette = load_palette(palette_path)

	# Stage 1: Copy to RGBA8, strip opaque uniform background via border BFS, hard-snap alpha.
	var work: Image = src_img.duplicate()
	if work.get_format() != Image.FORMAT_RGBA8:
		work.convert(Image.FORMAT_RGBA8)
	if mode != "tile":
		_strip_opaque_background(work, chroma_tolerance)
	_snap_binary_alpha(work, 0.5)

	# Stage 2: Auto-trim opaque bounds and compute target draw rect with outline-safe margin.
	var src_rect: Rect2i = Rect2i(Vector2i.ZERO, work.get_size())
	var dst_rect: Rect2i = Rect2i(Vector2i.ZERO, target_size)

	if mode != "tile":
		src_rect = _find_opaque_bounds(work)
		if src_rect.size.x <= 0 or src_rect.size.y <= 0:
			var empty_img := Image.create(target_size.x, target_size.y, false, Image.FORMAT_RGBA8)
			var empty_mask := Image.create(target_size.x, target_size.y, false, Image.FORMAT_RGBA8)
			empty_mask.fill(Color(0, 0, 0, 1))
			return { "image": empty_img, "mask": empty_mask }

		var pad: int = 1 if add_outline else 0
		var avail_w: int = maxi(1, target_size.x - pad * 2)
		var avail_h: int = maxi(1, target_size.y - pad * 2)
		var scale_x: float = float(avail_w) / float(src_rect.size.x)
		var scale_y: float = float(avail_h) / float(src_rect.size.y)
		var fit_scale: float = minf(scale_x, scale_y)
		var draw_w: int = clampi(roundi(float(src_rect.size.x) * fit_scale), 1, avail_w)
		var draw_h: int = clampi(roundi(float(src_rect.size.y) * fit_scale), 1, avail_h)
		var off_x: int = pad + floori(float(avail_w - draw_w) * 0.5)
		var off_y: int = pad + (avail_h - draw_h) if pivot == "bottom_center" else pad + floori(float(avail_h - draw_h) * 0.5)
		dst_rect = Rect2i(off_x, off_y, draw_w, draw_h)

	# Stage 3: Anti-mixel opaque-cell medoid downsampling.
	var out_img := Image.create(target_size.x, target_size.y, false, Image.FORMAT_RGBA8)
	out_img.fill(Color(0, 0, 0, 0))
	_downsample_opaque_medoid(work, src_rect, out_img, dst_rect)

	# Stage 4: Dynamic faction team-mask extraction (before palette quantization!).
	var mask_img: Image = null
	var masked_flags := PackedByteArray()
	masked_flags.resize(target_size.x * target_size.y)
	if extract_team_mask:
		mask_img = Image.create(target_size.x, target_size.y, false, Image.FORMAT_RGBA8)
		mask_img.fill(Color(0, 0, 0, 1))
		_extract_team_mask(out_img, mask_img, masked_flags)

	# Stage 5: Master palette quantization (+ optional 2x2 Bayer dithering).
	if not palette.is_empty():
		_quantize_to_palette(out_img, palette, dither, masked_flags)

	# Stage 6: 1px crisp silhouette outline on transparent 4-neighbors of opaque pixels.
	if add_outline and mode != "tile":
		_apply_outline(out_img, OUTLINE_COLOR)

	return { "image": out_img, "mask": mask_img }


static func convert_path(in_path: String, out_path: String, options: Dictionary = {}) -> Array[String]:
	var written: Array[String] = []
	var extract_team_mask: bool = bool(options.get("extract_team_mask", false))
	var pack_into_atlas: bool = bool(options.get("pack_atlas", false))
	var target_size: Vector2i = options.get("target_size", Vector2i(16, 16))

	var files: Array[String] = []
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(in_path)):
		var dir := DirAccess.open(in_path)
		if dir != null:
			dir.list_dir_begin()
			var fname: String = dir.get_next()
			while not fname.is_empty():
				if not dir.current_is_dir():
					var ext: String = fname.get_extension().to_lower()
					if ext in ["png", "jpg", "jpeg", "webp"]:
						files.append(in_path.path_join(fname))
				fname = dir.get_next()
			dir.list_dir_end()
			files.sort()
	elif FileAccess.file_exists(in_path):
		files.append(in_path)

	if files.is_empty():
		return written

	var global_out: String = ProjectSettings.globalize_path(out_path)
	var out_is_dir: bool = files.size() > 1 or out_path.get_extension().is_empty()
	if out_is_dir:
		DirAccess.make_dir_recursive_absolute(global_out)
	else:
		DirAccess.make_dir_recursive_absolute(global_out.get_base_dir())

	var converted_images: Array[Image] = []
	for file_path in files:
		var src := Image.new()
		var err: Error = src.load(ProjectSettings.globalize_path(file_path))
		if err != OK:
			push_warning("Pixelizer: Failed to load %s (err=%d)" % [file_path, err])
			continue
		var res: Dictionary = convert_image(src, options)
		var out_img: Image = res["image"]
		var mask_img: Image = res["mask"]
		converted_images.append(out_img)

		var dest_file: String = out_path
		if out_is_dir:
			var stem: String = file_path.get_file().get_basename()
			dest_file = out_path.path_join(stem + ".png")
		var global_dest: String = ProjectSettings.globalize_path(dest_file)
		out_img.save_png(global_dest)
		written.append(dest_file)

		if extract_team_mask and mask_img != null:
			var mask_file: String = dest_file.get_basename() + "_mask.png"
			mask_img.save_png(ProjectSettings.globalize_path(mask_file))
			written.append(mask_file)

	if pack_into_atlas and converted_images.size() > 1:
		var atlas: Image = pack_atlas(converted_images, target_size, mini(8, converted_images.size()))
		var atlas_path: String = out_path.path_join("spritesheet_atlas.png") if out_is_dir else out_path.get_basename() + "_atlas.png"
		atlas.save_png(ProjectSettings.globalize_path(atlas_path))
		written.append(atlas_path)

	return written


static func pack_atlas(images: Array[Image], cell_size: Vector2i, columns: int = 8) -> Image:
	var count: int = images.size()
	var cols: int = maxi(1, mini(columns, count))
	var rows: int = ceili(float(count) / float(cols))
	var atlas := Image.create(cols * cell_size.x, rows * cell_size.y, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	for i in range(count):
		var cx: int = i % cols
		var cy: int = floori(float(i) / float(cols))
		var src: Image = images[i]
		atlas.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(cx * cell_size.x, cy * cell_size.y))
	return atlas


static func _strip_opaque_background(img: Image, tolerance: float) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	if w < 2 or h < 2:
		return
	var c0: Color = img.get_pixel(0, 0)
	var c1: Color = img.get_pixel(w - 1, 0)
	var c2: Color = img.get_pixel(0, h - 1)
	var c3: Color = img.get_pixel(w - 1, h - 1)
	if c0.a < 0.8 or c1.a < 0.8 or c2.a < 0.8 or c3.a < 0.8:
		return
	if _rgb_dist(c0, c1) > 0.16 or _rgb_dist(c0, c2) > 0.16 or _rgb_dist(c0, c3) > 0.16:
		return

	var bg: Color = Color(
		(c0.r + c1.r + c2.r + c3.r) * 0.25,
		(c0.g + c1.g + c2.g + c3.g) * 0.25,
		(c0.b + c1.b + c2.b + c3.b) * 0.25,
		1.0
	)
	var visited := PackedByteArray()
	visited.resize(w * h)
	var queue: Array[Vector2i] = []

	for x in range(w):
		_try_enqueue_bg(img, x, 0, bg, tolerance, visited, queue, w)
		_try_enqueue_bg(img, x, h - 1, bg, tolerance, visited, queue, w)
	for y in range(1, h - 1):
		_try_enqueue_bg(img, 0, y, bg, tolerance, visited, queue, w)
		_try_enqueue_bg(img, w - 1, y, bg, tolerance, visited, queue, w)

	var head: int = 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		if p.x > 0:
			_try_enqueue_bg(img, p.x - 1, p.y, bg, tolerance, visited, queue, w)
		if p.x + 1 < w:
			_try_enqueue_bg(img, p.x + 1, p.y, bg, tolerance, visited, queue, w)
		if p.y > 0:
			_try_enqueue_bg(img, p.x, p.y - 1, bg, tolerance, visited, queue, w)
		if p.y + 1 < h:
			_try_enqueue_bg(img, p.x, p.y + 1, bg, tolerance, visited, queue, w)


static func _try_enqueue_bg(img: Image, x: int, y: int, bg: Color, tolerance: float, visited: PackedByteArray, queue: Array[Vector2i], w: int) -> void:
	var idx: int = y * w + x
	if visited[idx] != 0:
		return
	var px: Color = img.get_pixel(x, y)
	if px.a < 0.5 or _rgb_dist(px, bg) <= tolerance:
		visited[idx] = 1
		queue.append(Vector2i(x, y))


static func _snap_binary_alpha(img: Image, threshold: float) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a < threshold:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif c.a < 1.0:
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))


static func _find_opaque_bounds(img: Image) -> Rect2i:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a >= 0.5:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y
	if max_x < min_x or max_y < min_y:
		return Rect2i(0, 0, 0, 0)
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


static func _downsample_opaque_medoid(src: Image, src_rect: Rect2i, dst: Image, dst_rect: Rect2i) -> void:
	var step_x: float = float(src_rect.size.x) / float(dst_rect.size.x)
	var step_y: float = float(src_rect.size.y) / float(dst_rect.size.y)
	var src_w: int = src.get_width()
	var src_h: int = src.get_height()

	for dy in range(dst_rect.size.y):
		var sy0: int = clampi(src_rect.position.y + floori(float(dy) * step_y), 0, src_h - 1)
		var sy1: int = clampi(src_rect.position.y + ceili(float(dy + 1) * step_y), sy0 + 1, src_h)
		for dx in range(dst_rect.size.x):
			var sx0: int = clampi(src_rect.position.x + floori(float(dx) * step_x), 0, src_w - 1)
			var sx1: int = clampi(src_rect.position.x + ceili(float(dx + 1) * step_x), sx0 + 1, src_w)

			var total: int = 0
			var opaque_samples: Array[Color] = []
			var sum_r: float = 0.0
			var sum_g: float = 0.0
			var sum_b: float = 0.0

			for sy in range(sy0, sy1):
				for sx in range(sx0, sx1):
					total += 1
					var c: Color = src.get_pixel(sx, sy)
					if c.a >= 0.5:
						opaque_samples.append(c)
						sum_r += c.r
						sum_g += c.g
						sum_b += c.b

			if opaque_samples.is_empty() or float(opaque_samples.size()) < float(total) * 0.35:
				continue

			var inv: float = 1.0 / float(opaque_samples.size())
			var mean_c := Color(sum_r * inv, sum_g * inv, sum_b * inv, 1.0)
			var best_c: Color = opaque_samples[0]
			var best_d: float = _perceptual_dist_sq(best_c, mean_c)
			for i in range(1, opaque_samples.size()):
				var cand: Color = opaque_samples[i]
				var d: float = _perceptual_dist_sq(cand, mean_c)
				if d < best_d:
					best_d = d
					best_c = cand

			dst.set_pixel(dst_rect.position.x + dx, dst_rect.position.y + dy, Color(best_c.r, best_c.g, best_c.b, 1.0))


static func _extract_team_mask(img: Image, mask_img: Image, masked_flags: PackedByteArray) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if c.s > 0.45 and c.v > 0.35 and c.h >= 0.78 and c.h <= 0.93:
				mask_img.set_pixel(x, y, Color(1, 1, 1, 1))
				masked_flags[y * w + x] = 1
				var lum: float = clampf(c.v * 0.85, 0.35, 0.95)
				img.set_pixel(x, y, Color(lum, lum, lum, 1.0))


static func _quantize_to_palette(img: Image, palette: PackedColorArray, dither: bool, masked_flags: PackedByteArray) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in range(h):
		for x in range(w):
			if masked_flags[y * w + x] != 0:
				continue
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var sample: Color = c
			if dither:
				var b_idx: int = (y % 2) * 2 + (x % 2)
				var offset: float = BAYER_2X2[b_idx]
				sample = Color(
					clampf(c.r + offset, 0.0, 1.0),
					clampf(c.g + offset, 0.0, 1.0),
					clampf(c.b + offset, 0.0, 1.0),
					1.0
				)
			var best: Color = palette[0]
			var best_d: float = _perceptual_dist_sq(sample, best)
			for i in range(1, palette.size()):
				var p: Color = palette[i]
				var d: float = _perceptual_dist_sq(sample, p)
				if d < best_d:
					best_d = d
					best = p
			img.set_pixel(x, y, Color(best.r, best.g, best.b, 1.0))


static func _apply_outline(img: Image, outline_color: Color) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var snap: Image = img.duplicate()
	for y in range(h):
		for x in range(w):
			if snap.get_pixel(x, y).a >= 0.5:
				continue
			var touches_opaque: bool = false
			if x > 0 and snap.get_pixel(x - 1, y).a >= 0.5:
				touches_opaque = true
			elif x + 1 < w and snap.get_pixel(x + 1, y).a >= 0.5:
				touches_opaque = true
			elif y > 0 and snap.get_pixel(x, y - 1).a >= 0.5:
				touches_opaque = true
			elif y + 1 < h and snap.get_pixel(x, y + 1).a >= 0.5:
				touches_opaque = true
			if touches_opaque:
				img.set_pixel(x, y, outline_color)


static func _rgb_dist(a: Color, b: Color) -> float:
	var dr: float = a.r - b.r
	var dg: float = a.g - b.g
	var db: float = a.b - b.b
	return sqrt(dr * dr + dg * dg + db * db)


static func _perceptual_dist_sq(a: Color, b: Color) -> float:
	var r_mean: float = (a.r + b.r) * 0.5
	var dr: float = a.r - b.r
	var dg: float = a.g - b.g
	var db: float = a.b - b.b
	return (2.0 + r_mean) * dr * dr + 4.0 * dg * dg + (3.0 - r_mean) * db * db
