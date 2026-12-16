class_name WorldCouncilPromptBuilder
extends RefCounted

## Builds compact World Council multi-civ JSON snapshots (~450-650 tokens total for all
## rivals combined) and a Gemini Interactions v1-safe JSON Schema for response_format.


static func build_system_instruction() -> String:
	return (
		"You are the World Council Overlord for Pax Cultura, a 2D pixel civilization RTS with 3 asymmetric paths: "
		+ "6-Era Tech Tree (Stone->Futuristic via Knowledge), Faith Point Miracles (Shrine->Grand Basilica), and Wild Magic (Arcane Affinity, Magic Schools, Library Spell Archives). "
		+ "Sticking >=70% to one path grants Purity bonuses (Rationalist, Theocracy, Arcanum); mixing unlocks synergies (Magitek, Crusader Order, Mystic Theocracy) but risks side effects (Arcane Smog, Secularization, Heresy, Identity Crisis). "
		+ "Output ONE strategic directive per rival in 'rivals', faithful to its archetype ('warmonger', 'harmonist', 'archmage'). "
		+ "Choose priority_tech from 'available_techs' and path_focus from ['tech','faith','magic','hybrid']. "
		+ "Choose priority_buildings ONLY from valid buildings (house, farm, lumber_camp, palisade, watchtower, barracks, library, arcane_obelisk, magic_school, wayshrine, temple, cathedral, grand_basilica, stone_wall, forge, castle_keep, factory, rail_depot, power_plant, hospital, fusion_core, mech_bay). "
		+ "Write a concise 1-sentence 'thought' and a vivid 1-sentence 'proclamation' (<110 chars)."
	)


static func build_batch_snapshot(rival_civs: Array, all_civs: Array, world_map: WorldMap, chronicles: Dictionary = {}) -> Dictionary:
	var player_summary: Dictionary = {}
	for c_var in all_civs:
		var c: Civilization = c_var
		if c != null and c.civ_id == "player":
			player_summary = {
				"civ_id": c.civ_id,
				"name": c.civ_name,
				"pop": c.citizens.size(),
				"military": c.count_military(),
				"synergies": c.active_synergies.duplicate(),
			}
			break

	var rivals_arr: Array = []
	for r_var in rival_civs:
		var civ: Civilization = r_var
		if civ == null or not civ.is_alive():
			continue

		var b_counts: Dictionary = {}
		for b_var in civ.buildings:
			if is_instance_valid(b_var):
				var bid: String = str(b_var.get("building_id"))
				if bid != "town_hall":
					b_counts[bid] = int(b_counts.get(bid, 0)) + 1

		var avail_unlocks: Array[String] = []
		for n_var in ProgressionCatalog.NODES.keys():
			var n_id: String = str(n_var)
			if not civ.has_unlock(n_id) and ProgressionCatalog.is_prereq_met(n_id, civ.unlocked_nodes):
				var ndef: Dictionary = ProgressionCatalog.get_node_def(n_id)
				avail_unlocks.append("%s(%d%s)" % [n_id, int(ndef["cost"]), str(ndef["currency"]).substr(0, 1).to_upper()])

		var avail_techs: Array[String] = []
		for t_id in EraCatalog.get_era_techs(civ.current_era):
			if not civ.has_tech(t_id):
				avail_techs.append(t_id)

		var nearest_info: Dictionary = _find_nearest_enemy_summary(civ, all_civs)
		var landmarks: Array[String] = _find_nearby_landmarks(civ, world_map)
		var hist: Array = chronicles.get(civ.civ_id, [])

		rivals_arr.append({
			"civ_id": civ.civ_id,
			"name": civ.civ_name,
			"archetype": civ.archetype,
			"era": civ.current_era,
			"fp": roundi(civ.faith_points),
			"wizards": civ.count_wizards(),
			"purity": str(civ.alignment_state.get("purity", "")),
			"under_attack": civ.under_attack_timer > 0.0,
			"pop": civ.citizens.size(),
			"pop_cap": civ.pop_cap,
			"military": civ.count_military(),
			"stockpiles": {
				"food": int(civ.stockpiles.get("food", 0)),
				"wood": int(civ.stockpiles.get("wood", 0)),
				"stone": int(civ.stockpiles.get("stone", 0)),
				"knowledge": int(civ.stockpiles.get("knowledge", 0)),
				"mana": int(civ.stockpiles.get("mana", 0)),
				"devotion": int(civ.stockpiles.get("devotion", 0)),
			},
			"buildings": b_counts,
			"available_techs": avail_techs,
			"available_unlocks": avail_unlocks,
			"nearest_rival": nearest_info,
			"landmarks": landmarks,
			"recent_chronicle": hist,
		})

	return {
		"player": player_summary,
		"rivals": rivals_arr,
	}


static func build_response_schema() -> Dictionary:
	return {
		"type": "object",
		"properties": {
			"directives": {
				"type": "array",
				"items": {
					"type": "object",
					"properties": {
						"civ_id": { "type": "string" },
						"thought": { "type": "string", "description": "1-sentence internal strategic reasoning." },
						"grand_strategy": {
							"type": "string",
							"enum": ["expand", "turtle", "tech_rush", "arcane_ascension", "holy_crusade", "total_war"],
						},
						"path_focus": {
							"type": "string",
							"enum": ["tech", "faith", "magic", "hybrid"],
						},
						"workforce_focus": {
							"type": "object",
							"properties": {
								"food": { "type": "number" },
								"wood": { "type": "number" },
								"stone": { "type": "number" },
								"ore": { "type": "number" },
								"mana": { "type": "number" },
								"devotion": { "type": "number" },
							},
							"required": ["food", "wood", "stone"],
						},
						"priority_tech": { "type": "string" },
						"priority_unlock": { "type": "string" },
						"priority_buildings": {
							"type": "array",
							"items": { "type": "string" },
						},
						"diplomacy": {
							"type": "object",
							"properties": {
								"target_civ_id": { "type": "string" },
								"stance": {
									"type": "string",
									"enum": ["peaceful", "wary", "hostile", "allied"],
								},
								"proclamation": { "type": "string" },
							},
							"required": ["target_civ_id", "stance", "proclamation"],
						},
						"military_order": {
							"type": "object",
							"properties": {
								"action": {
									"type": "string",
									"enum": ["defend_borders", "raid_target", "capture_feature", "rally_home"],
								},
								"target_id": { "type": "string" },
							},
							"required": ["action", "target_id"],
						},
					},
					"required": [
						"civ_id",
						"thought",
						"grand_strategy",
						"workforce_focus",
						"priority_unlock",
						"priority_buildings",
						"diplomacy",
						"military_order",
					],
				},
			},
		},
		"required": ["directives"],
	}


static func _find_nearest_enemy_summary(civ: Civilization, all_civs: Array) -> Dictionary:
	var best: Civilization = null
	var best_d: float = INF
	var origin: Vector2 = civ.get_drop_off_world_pos()
	for other_var in all_civs:
		var other: Civilization = other_var
		if other == null or other == civ or not other.is_alive():
			continue
		var d: float = origin.distance_to(other.get_drop_off_world_pos())
		if d < best_d:
			best_d = d
			best = other
	if best == null:
		return {}
	return {
		"civ_id": best.civ_id,
		"dist_tiles": roundi(best_d / float(WorldMap.TILE_SIZE)),
		"military": best.count_military(),
	}


static func _find_nearby_landmarks(civ: Civilization, world_map: WorldMap) -> Array[String]:
	var found: Array[String] = []
	if world_map == null:
		return found
	var ley: Vector2i = world_map.find_nearest_resource(civ.home_cell, "mana", 18, {})
	if ley.x >= 0:
		found.append("leyline_%dt" % roundi(civ.home_cell.distance_to(ley)))
	var grove: Vector2i = world_map.find_nearest_resource(civ.home_cell, "devotion", 18, {})
	if grove.x >= 0:
		found.append("sacred_grove_%dt" % roundi(civ.home_cell.distance_to(grove)))
	return found
