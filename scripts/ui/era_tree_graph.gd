class_name EraTreeGraph
extends Control

## Visual horizontal Tech Tree Map (Stone -> Futuristic) with branching connector lines,
## interactive tech nodes (4 per era), and clickable Era Gate milestone nodes between eras.

signal tech_clicked(tech_id: String)
signal tech_inspected(tech_id: String)
signal advance_era_clicked

const NODE_W: float = 162.0
const NODE_H: float = 46.0
const GATE_W: float = 112.0
const GATE_H: float = 48.0
const COL_STRIDE: float = 330.0 # tech col (162) + gap (34) + gate (112) + gap (22)
const ROW_STRIDE: float = 54.0
const TOP_PAD: float = 36.0
const LEFT_PAD: float = 18.0

var tech_buttons: Dictionary = {} # tech_id -> Button
var gate_buttons: Dictionary = {} # era_id (bronze..futuristic) -> Button
var selected_tech_id: String = ""

var _civ_ref: Civilization = null
var _tech_rects: Dictionary = {} # tech_id -> Rect2
var _gate_rects: Dictionary = {} # era_id -> Rect2


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_graph_nodes()


func _build_graph_nodes() -> void:
	var era_count: int = EraCatalog.ERA_ORDER.size()
	var total_w: float = LEFT_PAD * 2.0 + float(era_count - 1) * COL_STRIDE + NODE_W + 24.0
	var total_h: float = TOP_PAD + 4.0 * ROW_STRIDE + 18.0
	custom_minimum_size = Vector2(total_w, total_h)

	for e_idx in range(era_count):
		var e_id: String = EraCatalog.ERA_ORDER[e_idx]
		var edef: Dictionary = EraCatalog.get_era_def(e_id)
		var ecol: Color = edef.get("tint_color", Color("c49a6c"))
		var col_x: float = LEFT_PAD + float(e_idx) * COL_STRIDE

		# Era column title label
		var hdr := Label.new()
		hdr.text = str(edef["name"])
		hdr.position = Vector2(col_x, 8.0)
		hdr.size = Vector2(NODE_W, 22.0)
		hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hdr.add_theme_font_size_override("font_size", 13)
		hdr.add_theme_color_override("font_color", ecol)
		add_child(hdr)

		# 4 Tech nodes stacked vertically in this Era column
		var techs: Array[String] = EraCatalog.get_era_techs(e_id)
		for row_i in range(techs.size()):
			var t_id: String = techs[row_i]
			var tdef: Dictionary = EraCatalog.get_tech_def(t_id)
			var pos := Vector2(col_x, TOP_PAD + float(row_i) * ROW_STRIDE)
			var btn := Button.new()
			btn.position = pos
			btn.size = Vector2(NODE_W, NODE_H)
			btn.text = "%s (%dK)" % [str(tdef["name"]), int(tdef["cost"])]
			btn.tooltip_text = str(tdef["summary"])
			btn.clip_text = true
			btn.add_theme_font_size_override("font_size", 11)
			btn.pressed.connect(func() -> void: _on_tech_button_pressed(t_id))
			btn.mouse_entered.connect(func() -> void: tech_inspected.emit(t_id))
			add_child(btn)
			tech_buttons[t_id] = btn
			_tech_rects[t_id] = Rect2(pos, Vector2(NODE_W, NODE_H))

		# Era Gate Milestone Node connecting this Era to the next Era
		var next_era: String = EraCatalog.get_next_era(e_id)
		if not next_era.is_empty():
			var next_def: Dictionary = EraCatalog.get_era_def(next_era)
			var gate_x: float = col_x + NODE_W + 30.0
			var gate_y: float = TOP_PAD + 1.5 * ROW_STRIDE - (GATE_H - NODE_H) * 0.5
			var gbtn := Button.new()
			gbtn.position = Vector2(gate_x, gate_y)
			gbtn.size = Vector2(GATE_W, GATE_H)
			gbtn.text = "%s\n(%dK)" % [str(next_def["name"]).replace(" Age", ""), int(next_def["advance_cost"])]
			gbtn.tooltip_text = "Requires 3/4 techs in %s to advance to %s" % [str(edef["name"]), str(next_def["name"])]
			gbtn.add_theme_font_size_override("font_size", 11)
			gbtn.pressed.connect(func() -> void: advance_era_clicked.emit())
			add_child(gbtn)
			gate_buttons[next_era] = gbtn
			_gate_rects[next_era] = Rect2(Vector2(gate_x, gate_y), Vector2(GATE_W, GATE_H))


func refresh_for_civ(civ: Civilization) -> void:
	_civ_ref = civ
	if civ == null:
		return

	var cur_era: String = civ.current_era
	var cur_era_idx: int = EraCatalog.get_era_index(cur_era)
	var cost_mult: float = float(civ.alignment_state.get("tech_cost_mult", 1.0))
	var know: int = int(civ.stockpiles.get("knowledge", 0))

	for t_id_var in tech_buttons.keys():
		var t_id: String = str(t_id_var)
		var btn: Button = tech_buttons[t_id]
		var tdef: Dictionary = EraCatalog.get_tech_def(t_id)
		var t_name: String = str(tdef["name"])
		var t_era_idx: int = EraCatalog.get_era_index(str(tdef["era"]))
		var eff_cost: int = EraCatalog.get_effective_tech_cost(t_id, cost_mult)
		var is_done: bool = civ.has_tech(t_id)
		var can_buy: bool = EraCatalog.can_research_tech(t_id, cur_era, civ.researched_techs, know, cost_mult)
		var is_sel: bool = (t_id == selected_tech_id)
		var short_desc: String = _short_summary(tdef)

		# Keep every node clickable so players can tap any tech (even locked/future) to read its description
		btn.disabled = false
		if is_done:
			btn.text = "[OK] %s\n%s" % [t_name, short_desc]
			_style_node(btn, Color("2e5a36"), Color("ffdf73"), Color("ffdf73") if is_sel else Color("6da34d"))
		elif can_buy:
			btn.text = "%s (%dK)\n%s" % [t_name, eff_cost, short_desc]
			_style_node(btn, Color("257ec4"), Color("f2efe9"), Color("ffdf73") if is_sel else Color("4fd1b5"))
		elif t_era_idx <= cur_era_idx:
			btn.text = "%s (%dK)\n%s" % [t_name, eff_cost, short_desc]
			_style_node(btn, Color("24384a"), Color("c2c7cc"), Color("ffdf73") if is_sel else Color("576069"))
		else:
			btn.text = "%s (%dK)\n%s" % [t_name, eff_cost, short_desc]
			_style_node(btn, Color("171f29"), Color("7a8594"), Color("ffdf73") if is_sel else Color("383f47"))

	var next_from_cur: String = EraCatalog.get_next_era(cur_era)
	for g_era_var in gate_buttons.keys():
		var g_era: String = str(g_era_var)
		var gbtn: Button = gate_buttons[g_era]
		var g_idx: int = EraCatalog.get_era_index(g_era)
		var gdef: Dictionary = EraCatalog.get_era_def(g_era)
		var short_era: String = str(gdef["name"]).replace(" Age", "")
		var adv_cost: int = EraCatalog.get_effective_advance_cost(g_era, cost_mult)

		if cur_era_idx >= g_idx:
			gbtn.text = "[ERA]\n%s" % short_era
			gbtn.disabled = true
			_style_node(gbtn, Color("3e7343"), Color("ffdf73"), Color("ffdf73"))
		elif g_era == next_from_cur:
			var done_n: int = EraCatalog.count_researched_in_era(cur_era, civ.researched_techs)
			var can_adv: bool = EraCatalog.can_advance_era(cur_era, civ.researched_techs, know, cost_mult)
			gbtn.text = "-> %s\n%d/3 · %dK" % [short_era, mini(done_n, 3), adv_cost]
			gbtn.disabled = not can_adv
			if can_adv:
				_style_node(gbtn, Color("4fd1b5"), Color("141013"), Color("ffdf73"))
			else:
				_style_node(gbtn, Color("284b63"), Color("c2c7cc"), Color("6bb8c9"))
		else:
			gbtn.text = "%s\n(%dK)" % [short_era, adv_cost]
			gbtn.disabled = true
			_style_node(gbtn, Color("141013"), Color("576069"), Color("383f47"))

	queue_redraw()


func _draw() -> void:
	var cur_era_idx: int = EraCatalog.get_era_index(_civ_ref.current_era) if _civ_ref != null else 0

	# Draw subtle era column backdrops & branching tree connectors
	for e_idx in range(EraCatalog.ERA_ORDER.size()):
		var e_id: String = EraCatalog.ERA_ORDER[e_idx]
		var edef: Dictionary = EraCatalog.get_era_def(e_id)
		var ecol: Color = edef.get("tint_color", Color("c49a6c"))
		var col_x: float = LEFT_PAD + float(e_idx) * COL_STRIDE
		var bg_alpha: float = 0.14 if e_idx == cur_era_idx else 0.06
		draw_rect(Rect2(col_x - 6.0, 4.0, NODE_W + 12.0, custom_minimum_size.y - 8.0), Color(ecol.r, ecol.g, ecol.b, bg_alpha), true)
		if e_idx == cur_era_idx:
			draw_rect(Rect2(col_x - 6.0, 4.0, NODE_W + 12.0, custom_minimum_size.y - 8.0), Color(ecol.r, ecol.g, ecol.b, 0.55), false, 1.5)

		var next_era: String = EraCatalog.get_next_era(e_id)
		if next_era.is_empty() or not _gate_rects.has(next_era):
			continue

		var gate_r: Rect2 = _gate_rects[next_era]
		var gate_left := Vector2(gate_r.position.x, gate_r.position.y + gate_r.size.y * 0.5)
		var gate_right := Vector2(gate_r.position.x + gate_r.size.x, gate_r.position.y + gate_r.size.y * 0.5)
		var mid_in_x: float = gate_left.x - 14.0
		var mid_out_x: float = gate_right.x + 12.0

		# Branches from current Era's 4 techs -> Era Gate
		var cur_techs: Array[String] = EraCatalog.get_era_techs(e_id)
		var min_y: float = 9999.0
		var max_y: float = -9999.0
		for t_id in cur_techs:
			var tech_r: Rect2 = _tech_rects[t_id]
			var start_pt := Vector2(tech_r.position.x + tech_r.size.x, tech_r.position.y + tech_r.size.y * 0.5)
			var is_done: bool = _civ_ref != null and _civ_ref.has_tech(t_id)
			var line_col: Color = Color("ffdf73") if is_done else Color("4a5568")
			draw_line(start_pt, Vector2(mid_in_x, start_pt.y), line_col, 2.0 if is_done else 1.5)
			min_y = minf(min_y, start_pt.y)
			max_y = maxf(max_y, start_pt.y)

		var gate_reached: bool = cur_era_idx >= e_idx + 1
		var bus_col: Color = Color("ffdf73") if gate_reached else Color("4a5568")
		draw_line(Vector2(mid_in_x, min_y), Vector2(mid_in_x, max_y), bus_col, 2.0)
		draw_line(Vector2(mid_in_x, gate_left.y), gate_left, bus_col, 2.5 if gate_reached else 1.5)

		# Branches from Era Gate -> Next Era's 4 techs
		var next_techs: Array[String] = EraCatalog.get_era_techs(next_era)
		var out_col: Color = Color("4fd1b5") if gate_reached else Color("383f47")
		draw_line(gate_right, Vector2(mid_out_x, gate_right.y), out_col, 2.5 if gate_reached else 1.5)
		draw_line(Vector2(mid_out_x, min_y), Vector2(mid_out_x, max_y), out_col, 2.0 if gate_reached else 1.5)
		for nt_id in next_techs:
			var ntr: Rect2 = _tech_rects[nt_id]
			var end_pt := Vector2(ntr.position.x, ntr.position.y + ntr.size.y * 0.5)
			draw_line(Vector2(mid_out_x, end_pt.y), end_pt, out_col, 2.0 if gate_reached else 1.5)


func _style_node(btn: Button, bg: Color, fg: Color, border: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 4
	normal.content_margin_right = 4
	normal.content_margin_top = 2
	normal.content_margin_bottom = 2
	btn.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = bg.lightened(0.14)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = bg.darkened(0.14)
	btn.add_theme_stylebox_override("pressed", pressed)
	var disabled_s: StyleBoxFlat = normal.duplicate()
	disabled_s.bg_color = bg
	btn.add_theme_stylebox_override("disabled", disabled_s)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_disabled_color", fg)


func select_tech(tech_id: String) -> void:
	selected_tech_id = tech_id
	if _civ_ref != null:
		refresh_for_civ(_civ_ref)
	tech_inspected.emit(tech_id)


func _on_tech_button_pressed(t_id: String) -> void:
	if selected_tech_id == t_id and _civ_ref != null:
		var cost_mult: float = float(_civ_ref.alignment_state.get("tech_cost_mult", 1.0))
		var know: int = int(_civ_ref.stockpiles.get("knowledge", 0))
		if EraCatalog.can_research_tech(t_id, _civ_ref.current_era, _civ_ref.researched_techs, know, cost_mult):
			tech_clicked.emit(t_id)
			return
	select_tech(t_id)


func _short_summary(tdef: Dictionary) -> String:
	var raw: String = str(tdef.get("summary", "")).replace("Unlocks ", "")
	if raw.length() > 24:
		return raw.substr(0, 23) + "…"
	return raw
