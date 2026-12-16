extends SceneTree

## Standalone headless CLI runner for Pax Cultura's AI-to-Standard-Pixel-Art pipeline.
## Example:
##   godot --headless -s res://tools/pixelize_assets.gd -- \
##     --in raw_assets/buildings --out assets/sprites/buildings \
##     --size 32x32 --palette res://tools/palettes/pax_cultura_32.hex \
##     --outline --team-mask --pivot bottom_center


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var in_path: String = ""
	var out_path: String = ""
	var target_size: Vector2i = Vector2i(16, 16)
	var palette_path: String = Pixelizer.DEFAULT_PALETTE_PATH
	var mode: String = "sprite"
	var pivot: String = "bottom_center"
	var add_outline: bool = false
	var dither: bool = false
	var team_mask: bool = false
	var pack_atlas: bool = false

	var i: int = 0
	while i < args.size():
		var a: String = args[i]
		match a:
			"--in":
				i += 1
				if i < args.size(): in_path = args[i]
			"--out":
				i += 1
				if i < args.size(): out_path = args[i]
			"--size":
				i += 1
				if i < args.size():
					var parts: PackedStringArray = args[i].to_lower().split("x")
					if parts.size() == 2:
						target_size = Vector2i(maxi(4, int(parts[0])), maxi(4, int(parts[1])))
					elif parts.size() == 1:
						var s: int = maxi(4, int(parts[0]))
						target_size = Vector2i(s, s)
			"--palette":
				i += 1
				if i < args.size(): palette_path = args[i]
			"--mode":
				i += 1
				if i < args.size(): mode = args[i].to_lower()
			"--pivot":
				i += 1
				if i < args.size(): pivot = args[i].to_lower()
			"--outline":
				add_outline = true
			"--dither":
				dither = true
			"--team-mask":
				team_mask = true
			"--atlas":
				pack_atlas = true
			"--help", "-h":
				_print_usage()
				quit(0)
				return
		i += 1

	if in_path.is_empty() or out_path.is_empty():
		_print_usage()
		quit(1)
		return

	var options: Dictionary = {
		"target_size": target_size,
		"palette_path": palette_path,
		"mode": mode,
		"pivot": pivot,
		"add_outline": add_outline,
		"dither": dither,
		"extract_team_mask": team_mask,
		"pack_atlas": pack_atlas,
	}
	var written: Array[String] = Pixelizer.convert_path(in_path, out_path, options)
	print("Pixelizer CLI: Converted %d file(s) from '%s' -> '%s' (%dx%d)" % [
		written.size(), in_path, out_path, target_size.x, target_size.y
	])
	for p in written:
		print("  + %s" % p)
	quit(0 if not written.is_empty() else 1)


func _print_usage() -> void:
	print("Usage: godot --headless -s res://tools/pixelize_assets.gd -- --in <file_or_dir> --out <file_or_dir> [options]")
	print("Options: --size 16x16|32x32|48x48  --palette <hex_file>  --mode sprite|tile  --pivot bottom_center|center  --outline  --dither  --team-mask  --atlas")
