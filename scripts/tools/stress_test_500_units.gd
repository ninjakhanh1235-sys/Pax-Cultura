extends GameManager

## 500-Unit Performance Stress Test scene with live FPS / frame-time / unit-count HUD.

var _perf_label: Label
var _perf_timer: float = 0.0


func _ready() -> void:
	super._ready()
	_spawn_500_unit_stress_test()
	_build_perf_overlay()


func _spawn_500_unit_stress_test() -> void:
	if player_civ == null or world_map == null:
		return

	# Unlock Stone/Bronze/Iron techs so units & buildings are active across the map
	for c_var in all_civs:
		var cv: Civilization = c_var
		if cv == null:
			continue
		cv.max_pop_limit = 500
		cv.pop_cap = 500
		cv.stockpiles["food"] = 2500
		cv.food_float = 2500.0
		cv.stockpiles["gold"] = 5000
		for t_id in ["foraging", "stone_tools", "woodcraft", "hunting", "controlled_fire", "domestication", "language", "burial_rites", "bronze_working", "masonry", "iron_smelting"]:
			cv.researched_techs[t_id] = true

	var roles: Array[String] = [
		"worker", "worker", "worker",
		"spearman", "archer", "swordsman",
		"torchbearer", "shaman", "horseman", "knight",
	]

	# Top up player to 200 units and each rival civ to 100 units (total = 500 active units!)
	for c_var in all_civs:
		var cv: Civilization = c_var
		if cv == null:
			continue
		var target_n: int = 200 if cv == player_civ else 100
		var center_cell: Vector2i = world_map.world_to_cell(cv.get_drop_off_world_pos())
		var idx: int = 0
		var ring_r: int = 2
		var ring_cells: Array[Vector2i] = []
		while ring_cells.size() < target_n and ring_r <= 20:
			for dy in range(-ring_r, ring_r + 1):
				for dx in range(-ring_r, ring_r + 1):
					if abs(dx) != ring_r and abs(dy) != ring_r:
						continue
					var cell := center_cell + Vector2i(dx, dy)
					if world_map.is_in_bounds(cell) and world_map.is_walkable(cell):
						ring_cells.append(cell)
						if ring_cells.size() >= target_n:
							break
				if ring_cells.size() >= target_n:
					break
			ring_r += 1

		while cv.citizens.size() < target_n:
			var r_id: String = roles[idx % roles.size()]
			var u: Citizen = spawn_citizen_for_civ(cv, r_id)
			if u != null and idx < ring_cells.size():
				var cell: Vector2i = ring_cells[idx]
				u.global_position = world_map.cell_to_world(cell)
				if world_map.claim_unit_cell(u, cell, u._occupied_cell):
					u._occupied_cell = cell
			idx += 1

	# Reveal full map so you can watch all 500 units across the island
	player_civ.researched_techs["orbital_networks"] = true
	if fog_of_war != null:
		fog_of_war.refresh_vision()


func _build_perf_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(12, 62)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.16, 0.88)
	sb.border_color = Color("f07c38")
	sb.set_border_width_all(1)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)

	_perf_label = Label.new()
	_perf_label.add_theme_font_size_override("font_size", 13)
	_perf_label.add_theme_color_override("font_color", Color("ffdf73"))
	_perf_label.text = "Stress Test: 500 units"
	panel.add_child(_perf_label)


func _process(delta: float) -> void:
	super._process(delta)
	_perf_timer += delta
	if _perf_timer >= 0.25 and _perf_label != null:
		_perf_timer = 0.0
		var total_u: int = 0
		for c_var in all_civs:
			if c_var != null:
				total_u += (c_var as Civilization).citizens.size()
		var fps: float = Engine.get_frames_per_second()
		var ms: float = delta * 1000.0
		var cores: int = sim_worker_pool.worker_threads if sim_worker_pool != null else 1
		_perf_label.text = "STRESS TEST 500 | FPS: %.0f (%.1f ms) | Cores: %d | Units: %d" % [fps, ms, cores, total_u]
