class_name AncientRuin
extends Node2D

## Discoverable wilderness landmark placed in Fog of War.
## Exploring a ruin with any citizen grants an early burst of Knowledge, Faith,
## Arcane lore, or Supplies—rewarding active scouting in the Stone Age.

var origin_cell: Vector2i = Vector2i.ZERO
var ruin_kind: String = "tablets" # "tablets", "idol", "arcane", "supplies"
var is_explored: bool = false
var _pulse: float = 0.0
var _sprite: Sprite2D


func setup(p_cell: Vector2i, p_kind: String, world_pos: Vector2) -> void:
	origin_cell = p_cell
	ruin_kind = p_kind
	global_position = world_pos
	z_index = 2
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)
	_sprite.texture = _build_ruin_texture()
	queue_redraw()


func _process(delta: float) -> void:
	if not is_explored:
		_pulse += delta * 2.8
		queue_redraw()


func get_display_name() -> String:
	match ruin_kind:
		"tablets":
			return "Ancient Ruins (Tablets)"
		"idol":
			return "Weathered Idol Ruins"
		"arcane":
			return "Sunken Arcane Vault"
		_:
			return "Forgotten Outpost"


func get_summary_text() -> String:
	if is_explored:
		return "Explored ruin — its ancient secrets have already been claimed."
	return "Unexplored wilderness ruin — send any unit close to claim Knowledge, Faith, Magic, or Supplies!"


func explore_by(citizen: Node2D, projectile_pool: ProjectilePool = null) -> Dictionary:
	if is_explored or not is_instance_valid(citizen):
		return {}
	var civ_var: Variant = citizen.get("civ")
	if civ_var == null:
		return {}
	var civ: Civilization = civ_var
	is_explored = true
	var reward_text: String = ""
	var burst_col: Color = Color("ffdf73")

	match ruin_kind:
		"tablets":
			civ.deposit_resource("knowledge", 18)
			civ.record_path_investment("tech", 10.0)
			reward_text = "Explored Ancient Ruins: +18 Knowledge!"
			burst_col = Color("4fd1b5")
		"idol":
			civ.add_faith_points(15.0, "ruin_idol")
			civ.deposit_resource("devotion", 10)
			civ.record_path_investment("faith", 10.0)
			reward_text = "Explored Weathered Idol: +15 FP & +10 Devotion!"
			burst_col = Color("ffdf73")
		"arcane":
			civ.deposit_resource("mana", 15)
			civ.record_path_investment("magic", 10.0)
			if citizen.has_method("try_spontaneous_discovery"):
				citizen.call("try_spontaneous_discovery", "relic_channel", true)
			reward_text = "Explored Arcane Vault: +15 Mana & Arcane Awakening!"
			burst_col = Color("e68cf7")
		_:
			civ.deposit_resource("gold", 35)
			civ.deposit_resource("wood", 15)
			civ.deposit_resource("stone", 10)
			reward_text = "Explored Forgotten Outpost: +35 Gold, +15 Wood & +10 Stone!"
			burst_col = Color("e0a96d")

	if citizen.has_method("gain_stat_xp"):
		citizen.call("gain_stat_xp", "intelligence", 2.0)
		citizen.call("gain_stat_xp", "resolve", 1.2)

	civ.chronicle_notice.emit(civ, reward_text)
	if projectile_pool != null:
		projectile_pool.spawn_burst(global_position + Vector2(0, -4), 22.0, burst_col)
	if _sprite != null:
		_sprite.modulate = Color(0.68, 0.70, 0.74, 0.85)
	queue_redraw()
	return { "kind": ruin_kind, "text": reward_text }


func _draw() -> void:
	# Grounded contact shadow
	draw_set_transform(Vector2(0.0, 8.0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 10.5, Color(0.05, 0.05, 0.10, 0.24))
	draw_circle(Vector2.ZERO, 7.5, Color(0.05, 0.05, 0.10, 0.36))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if not is_explored:
		var glow_col: Color = Color("4fd1b5") if ruin_kind == "tablets" else (Color("e68cf7") if ruin_kind == "arcane" else Color("ffdf73"))
		var alpha: float = 0.22 + 0.14 * sin(_pulse)
		draw_arc(Vector2(0.0, 2.0), 11.5, 0.0, TAU, 20, Color(glow_col.r, glow_col.g, glow_col.b, alpha), 1.3)


func _build_ruin_texture() -> ImageTexture:
	var img: Image = Image.create(24, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("161a24")
	var stone_d := Color("59606e")
	var stone_m := Color("828a99")
	var stone_l := Color("abb3c2")
	var moss := Color("4f8a4c")
	var rune_c := Color("4fd1b5") if ruin_kind == "tablets" else (Color("e68cf7") if ruin_kind == "arcane" else Color("ffdf73"))

	# Base stone plinth
	for y in range(15, 21):
		for x in range(3, 21):
			var c: Color = outline if (x == 3 or x == 20 or y == 15 or y == 20) else (stone_d if y >= 18 else stone_m)
			img.set_pixel(x, y, c)
	# Left broken pillar
	for y in range(5, 16):
		for x in range(5, 10):
			var c: Color = outline if (x == 5 or x == 9 or y == 5) else (stone_l if x == 6 else (stone_d if x == 8 else stone_m))
			img.set_pixel(x, y, c)
	# Right shorter broken pillar
	for y in range(8, 16):
		for x in range(14, 19):
			var c: Color = outline if (x == 14 or x == 18 or y == 8) else (stone_l if x == 15 else (stone_d if x == 17 else stone_m))
			img.set_pixel(x, y, c)
	# Moss patches & glowing center rune
	img.set_pixel(6, 6, moss)
	img.set_pixel(7, 6, moss)
	img.set_pixel(15, 9, moss)
	img.set_pixel(16, 16, moss)
	img.set_pixel(11, 13, rune_c)
	img.set_pixel(12, 13, rune_c)
	img.set_pixel(11, 14, rune_c)
	img.set_pixel(12, 14, rune_c)
	return ImageTexture.create_from_image(img)
