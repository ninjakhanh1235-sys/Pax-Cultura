extends GameManager

## Playable Sandbox scene with ALL upgrades, technologies, buildings, miracles,
## spells, Pillar Harmony synergies, and abundant resources unlocked for the player.


func _ready() -> void:
	super._ready()
	_grant_all_player_upgrades()


func _grant_all_player_upgrades() -> void:
	if player_civ == null or world_map == null:
		return

	# 1. Unlock all 24 technologies across all 6 eras (populates the full 6-ring Research Bubble Map!)
	for t_id_var in EraCatalog.TECHS.keys():
		player_civ.researched_techs[str(t_id_var)] = true
	player_civ.discovered_ideas.clear()
	player_civ.active_research_id = ""
	player_civ.current_era = "futuristic"

	# 2. Unlock all legacy progression nodes & synergies
	for n_id_var in ProgressionCatalog.NODES.keys():
		player_civ.unlocked_nodes[str(n_id_var)] = true

	# 3. Activate full 3-pillar mixing (Magitek + Crusader Order + Mystic Theocracy + Pax Harmony)
	player_civ.path_investments["tech"] = 180.0
	player_civ.path_investments["faith"] = 180.0
	player_civ.path_investments["magic"] = 180.0

	# 4. Place key completed endgame buildings around the capital
	var showcase_buildings: Array[String] = [
		"school",
		"library",
		"barracks",
		"mech_bay",
		"magic_school",
		"grand_basilica",
		"farm",
		"hospital",
		"fusion_core",
	]
	for b_id in showcase_buildings:
		var def: Dictionary = BuildingCatalog.get_def(b_id)
		if def.is_empty():
			continue
		var fp: Vector2i = def["size"]
		var cell: Vector2i = _find_open_building_cell(player_civ.home_cell, fp)
		if cell.x >= 0:
			place_building(player_civ, b_id, cell, true)

	# 5. Expand storage caps & grant abundant stockpiles + Faith Points
	player_civ.storage_max_total = 1000
	player_civ.resource_caps = {
		"food": 200,
		"wood": 200,
		"stone": 200,
		"ore": 200,
		"oil": 200,
	}
	player_civ.stockpiles["gold"] = 2500
	player_civ.stockpiles["food"] = 180
	player_civ.food_float = 180.0
	player_civ.stockpiles["wood"] = 180
	player_civ.stockpiles["stone"] = 180
	player_civ.stockpiles["ore"] = 180
	player_civ.stockpiles["oil"] = 120
	player_civ.stockpiles["knowledge"] = 500
	player_civ.stockpiles["mana"] = 200
	player_civ.stockpiles["devotion"] = 200
	player_civ.faith_points = 300.0

	# 6. Populate Magic Archive with 3 invented procedural spells
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for _i in range(3):
		var sp: Dictionary = ArcaneSpellGenerator.invent_spell(rng, player_civ.get_archived_combo_keys(), 25)
		player_civ.archive_spell(sp)

	# 7. Refresh stats, era visuals, pop cap & spawn showcase endgame units
	player_civ.recalculate_alignment()
	player_civ.recalculate_pop_cap()
	for b_var in player_civ.buildings:
		if is_instance_valid(b_var):
			if b_var.has_method("refresh_max_hp_from_civ"):
				b_var.call("refresh_max_hp_from_civ")
			if b_var.has_method("schedule_era_visual_upgrade"):
				b_var.call("schedule_era_visual_upgrade", 5, 0.1)

	for extra_role in ["plasma_trooper", "mech", "pyromancer", "priest", "templar"]:
		spawn_citizen_for_civ(player_civ, extra_role)

	for c_var in player_civ.citizens:
		if is_instance_valid(c_var) and c_var.has_method("refresh_stats_from_civ"):
			c_var.call("refresh_stats_from_civ", true)

	# 8. Refresh fog of war (Orbital Networks reveals full map) & HUD
	if fog_of_war != null:
		fog_of_war.refresh_vision()
	player_civ.stockpiles_changed.emit(player_civ)
	player_civ.progression_changed.emit(player_civ)
	player_civ.chronicle_notice.emit(player_civ, "SANDBOX: All 24 technologies, buildings, miracles, spells & Pax Harmony unlocked!")


func _find_open_building_cell(home: Vector2i, fp: Vector2i) -> Vector2i:
	for radius in range(3, 14):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var cand := home + Vector2i(dx, dy)
				if world_map.can_place_building(cand, fp):
					return cand
	return Vector2i(-1, -1)
