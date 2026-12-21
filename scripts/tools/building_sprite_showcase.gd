extends Node2D

## Displays the redrawn School, Church, and all 4 randomized Farm crop field
## 32x32 sprites using PixelAtlasFactory + team_tint.gdshader.

const TEAM_SHADER := preload("res://assets/shaders/team_tint.gdshader")

const TEAM_PRESETS: Array[Dictionary] = [
	{ "name": "Royal Blue", "color": Color("257ec4") },
	{ "name": "Crimson", "color": Color("d13b40") },
	{ "name": "Emerald", "color": Color("3e9c58") },
	{ "name": "Royal Gold", "color": Color("d4a237") },
	{ "name": "Arcane Violet", "color": Color("8e4ec6") },
]

const FARM_VARIANT_LABELS: Array[String] = [
	"Wheat (farm.png)",
	"Pumpkins (farm_1.png)",
	"Veggies (farm_2.png)",
	"Sunflowers (farm_3.png)",
]

var _active_team_idx: int = 0
var _tinted_sprites: Array[Sprite2D] = []
var _team_label: Label


func _ready() -> void:
	var all_b: Dictionary = PixelAtlasFactory.build_all_building_textures()

	# Meadow background
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("3c5e3a")
	bg_layer.add_child(bg)

	# Title & Controls HUD
	var ui := CanvasLayer.new()
	ui.layer = 10
	add_child(ui)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(header_hbox)

	var title := Label.new()
	title.text = "Pax Cultura — School, Church & 4 Random Farm Variants (32x32)"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("ffdf73"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(title)

	_team_label = Label.new()
	_team_label.add_theme_font_size_override("font_size", 14)
	_team_label.add_theme_color_override("font_color", Color("f2efe9"))
	header_hbox.add_child(_team_label)

	var cycle_btn := Button.new()
	cycle_btn.text = "Cycle Faction Color (Space)"
	cycle_btn.custom_minimum_size = Vector2(190, 32)
	cycle_btn.pressed.connect(_cycle_team_color)
	header_hbox.add_child(cycle_btn)

	var vp_size: Vector2 = get_viewport_rect().size

	# --- TOP ROW: School & Church at 4x + small faction swatches ---
	var top_specs: Array[Dictionary] = [
		{ "id": "school", "label": "School (school.png)", "x": vp_size.x * 0.30 },
		{ "id": "church", "label": "Church (church.png)", "x": vp_size.x * 0.70 },
	]
	var top_y: float = vp_size.y * 0.30
	for spec in top_specs:
		var b_id: String = str(spec["id"])
		var tex_dict: Dictionary = all_b.get(b_id, {})
		var base_tex: Texture2D = tex_dict.get("base", null)
		var mask_tex: Texture2D = tex_dict.get("mask", null)
		if base_tex == null:
			continue
		var cx: float = float(spec["x"])

		var shadow := _make_shadow(64.0, 16.0)
		shadow.position = Vector2(cx, top_y + 58.0)
		add_child(shadow)

		var hero := _make_building_sprite(base_tex, mask_tex, TEAM_PRESETS[_active_team_idx]["color"], Vector2(4.0, 4.0))
		hero.position = Vector2(cx, top_y)
		add_child(hero)
		_tinted_sprites.append(hero)

		var lbl := _make_caption(str(spec["label"]), Vector2(cx - 105.0, top_y + 70.0), 210.0, 14)
		add_child(lbl)

		# 3 mini faction swatches beside each hero
		var swatch_cols: Array[Color] = [Color("257ec4"), Color("d13b40"), Color("3e9c58")]
		for s_idx in range(swatch_cols.size()):
			var sw := _make_building_sprite(base_tex, mask_tex, swatch_cols[s_idx], Vector2(1.75, 1.75))
			sw.position = Vector2(cx + 108.0, top_y - 44.0 + float(s_idx) * 44.0)
			add_child(sw)

	# --- BOTTOM ROW: All 4 Random Fence-Free Farm Crop Field Variations at 3.5x ---
	var farm_dict: Dictionary = all_b.get("farm", {})
	var farm_variants: Array = farm_dict.get("variants", [])
	var farm_y: float = vp_size.y * 0.76
	var count: int = maxi(1, farm_variants.size())
	for idx in range(farm_variants.size()):
		var v_dict: Dictionary = farm_variants[idx]
		var f_base: Texture2D = v_dict.get("base", null)
		var f_mask: Texture2D = v_dict.get("mask", null)
		if f_base == null:
			continue
		var fx: float = vp_size.x * (float(idx) + 0.5) / float(count)

		var f_sp := _make_building_sprite(f_base, f_mask, Color.WHITE, Vector2(3.5, 3.5))
		f_sp.position = Vector2(fx, farm_y)
		add_child(f_sp)

		var cap_txt: String = FARM_VARIANT_LABELS[idx] if idx < FARM_VARIANT_LABELS.size() else "Farm #%d" % idx
		var f_lbl := _make_caption(cap_txt, Vector2(fx - 95.0, farm_y + 62.0), 190.0, 13)
		add_child(f_lbl)

	_apply_team_color()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_C:
			_cycle_team_color()


func _cycle_team_color() -> void:
	_active_team_idx = (_active_team_idx + 1) % TEAM_PRESETS.size()
	_apply_team_color()


func _apply_team_color() -> void:
	var preset: Dictionary = TEAM_PRESETS[_active_team_idx]
	var col: Color = preset["color"]
	if _team_label != null:
		_team_label.text = "Faction: %s" % str(preset["name"])
		_team_label.add_theme_color_override("font_color", col.lightened(0.25))
	for sp in _tinted_sprites:
		var mat := sp.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("team_color", col)


func _make_shadow(rx: float, ry: float) -> Polygon2D:
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for k in range(20):
		var ang: float = TAU * float(k) / 20.0
		pts.append(Vector2(cos(ang) * rx, sin(ang) * ry))
	shadow.polygon = pts
	shadow.color = Color(0.08, 0.12, 0.08, 0.42)
	return shadow


func _make_caption(txt: String, pos: Vector2, width: float, fsize: int) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = pos
	lbl.custom_minimum_size = Vector2(width, 24.0)
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", Color("f2efe9"))
	return lbl


func _make_building_sprite(base_tex: Texture2D, mask_tex: Texture2D, team_col: Color, scale_vec: Vector2) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = base_tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = scale_vec
	var mat := ShaderMaterial.new()
	mat.shader = TEAM_SHADER
	mat.set_shader_parameter("has_mask", mask_tex != null)
	if mask_tex != null:
		mat.set_shader_parameter("mask_tex", mask_tex)
	mat.set_shader_parameter("team_color", team_col)
	mat.set_shader_parameter("shading_strength", 0.22)
	sp.material = mat
	return sp
