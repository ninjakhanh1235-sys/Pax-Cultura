extends Node2D

## Displays the newly redrawn School, Farm, and Church 32x32 sprites
## using PixelAtlasFactory + team_tint.gdshader across multiple faction colors
## and scales (in-game 2x + crisp 5x close-up).

const TEAM_SHADER := preload("res://assets/shaders/team_tint.gdshader")

const SHOWCASE_BUILDINGS: Array[Dictionary] = [
	{ "id": "school", "label": "School" },
	{ "id": "farm", "label": "Farm" },
	{ "id": "church", "label": "Church" },
]

const TEAM_PRESETS: Array[Dictionary] = [
	{ "name": "Royal Blue", "color": Color("257ec4") },
	{ "name": "Crimson", "color": Color("d13b40") },
	{ "name": "Emerald", "color": Color("3e9c58") },
	{ "name": "Royal Gold", "color": Color("d4a237") },
	{ "name": "Arcane Violet", "color": Color("8e4ec6") },
]

var _active_team_idx: int = 0
var _tinted_sprites: Array[Sprite2D] = []
var _team_label: Label


func _ready() -> void:
	var all_b: Dictionary = PixelAtlasFactory.build_all_building_textures()

	# Meadow background + subtle grid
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
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(header_hbox)

	var title := Label.new()
	title.text = "Pax Cultura — Redrawn Building Sprites (32x32)"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("ffdf73"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(title)

	_team_label = Label.new()
	_team_label.add_theme_font_size_override("font_size", 15)
	_team_label.add_theme_color_override("font_color", Color("f2efe9"))
	header_hbox.add_child(_team_label)

	var cycle_btn := Button.new()
	cycle_btn.text = "Cycle Faction Color (Space)"
	cycle_btn.custom_minimum_size = Vector2(200, 34)
	cycle_btn.pressed.connect(_cycle_team_color)
	header_hbox.add_child(cycle_btn)

	# Spawn large 5x hero sprites + 2.5x faction row across 3 columns
	var vp_size: Vector2 = get_viewport_rect().size
	var col_xs: Array[float] = [vp_size.x * 0.22, vp_size.x * 0.50, vp_size.x * 0.78]
	var hero_y: float = vp_size.y * 0.43
	var swatch_y: float = vp_size.y * 0.80

	for i in range(SHOWCASE_BUILDINGS.size()):
		var spec: Dictionary = SHOWCASE_BUILDINGS[i]
		var b_id: String = str(spec["id"])
		var b_name: String = str(spec["label"])
		var tex_dict: Dictionary = all_b.get(b_id, {})
		var base_tex: Texture2D = tex_dict.get("base", null)
		var mask_tex: Texture2D = tex_dict.get("mask", null)
		if base_tex == null:
			continue

		var cx: float = col_xs[i]

		# Ground contact shadow ellipse under hero sprite
		var shadow := Polygon2D.new()
		var pts := PackedVector2Array()
		for k in range(20):
			var ang: float = TAU * float(k) / 20.0
			pts.append(Vector2(cos(ang) * 76.0, sin(ang) * 20.0))
		shadow.polygon = pts
		shadow.color = Color(0.08, 0.12, 0.08, 0.42)
		shadow.position = Vector2(cx, hero_y + 72.0)
		add_child(shadow)

		# Hero 5x sprite (cycles with faction button)
		var hero := _make_building_sprite(base_tex, mask_tex, TEAM_PRESETS[_active_team_idx]["color"], Vector2(5.0, 5.0))
		hero.position = Vector2(cx, hero_y)
		add_child(hero)
		_tinted_sprites.append(hero)

		# Column title below hero
		var lbl := Label.new()
		lbl.text = "%s (%s.png)" % [b_name, b_id]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(cx - 110.0, hero_y + 92.0)
		lbl.custom_minimum_size = Vector2(220.0, 28.0)
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_color_override("font_color", Color("f2efe9"))
		add_child(lbl)

		# Mini row below: Unmasked base + 3 faction swatches at 2x
		var mini_colors: Array = [null, Color("257ec4"), Color("d13b40"), Color("3e9c58")]
		for m_idx in range(mini_colors.size()):
			var mx: float = cx + (float(m_idx) - 1.5) * 66.0
			var mc: Variant = mini_colors[m_idx]
			var mini := _make_building_sprite(base_tex, mask_tex if mc != null else null, mc if mc != null else Color.WHITE, Vector2(2.0, 2.0))
			mini.position = Vector2(mx, swatch_y)
			add_child(mini)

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
