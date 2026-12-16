class_name OfflineHeuristicPlanner
extends RefCounted

## Deterministic personality-driven strategic planner emitting the canonical
## StrategicDirective JSON schema (with Open Hybrid Tech/Magic/Faith unlocks).


static func generate_directive(civ: Civilization, all_civs: Array) -> Dictionary:
	var mil_count: int = civ.count_military()
	var food_stock: int = int(civ.stockpiles.get("food", 0))
	var pop_count: int = civ.citizens.size()
	var under_attack: bool = civ.under_attack_timer > 0.0

	var target_civ: Civilization = _find_nearest_rival(civ, all_civs)
	var target_id: String = target_civ.civ_id if target_civ != null else ""

	var strategy: String = "expand"
	var path_focus: String = "hybrid"
	var thought: String = "Developing settlement infrastructure and securing steady resources."
	var weights: Dictionary = { "food": 0.40, "wood": 0.35, "stone": 0.25 }
	var priority_buildings: Array[String] = ["house", "farm", "library", "lumber_camp", "watchtower", "barracks"]
	var unlock_plan: Array[String] = ["agriculture", "masonry", "woodworking", "metallurgy"]
	var mil_action: String = "defend_borders"
	var mil_ratio: float = 0.28
	var stance: String = "wary"
	var proclamation: String = "Our banners rise across this shore."

	match civ.archetype:
		"warmonger":
			# Crimson Vanguard -> Theocracy / Crusader Faith focus
			strategy = "holy_crusade"
			path_focus = "faith"
			weights = { "food": 0.36, "wood": 0.34, "stone": 0.25, "devotion": 0.05 }
			priority_buildings = ["barracks", "wayshrine", "temple", "cathedral", "library", "house", "castle_keep", "watchtower", "farm"]
			unlock_plan = ["woodworking", "shrine_worship", "metallurgy", "zealotry", "masonry", "divine_avatar"]
			mil_ratio = 0.42
			stance = "hostile"
			if mil_count >= 3 and not under_attack and not target_id.is_empty():
				mil_action = "raid_target"
				thought = "Our crusade is forged; strike against %s!" % target_civ.civ_name
				proclamation = "Steel and sacred fire march upon %s!" % target_civ.civ_name
			else:
				thought = "Raise Temples and muster Crusaders in the name of Faith."
				proclamation = "Sharpen your blades, mortals—the Crimson Vanguard expands."
		"harmonist":
			# Golden Hearth -> Rationalist Tech Era focus
			strategy = "tech_rush"
			path_focus = "tech"
			weights = { "food": 0.42, "wood": 0.33, "stone": 0.20, "ore": 0.05 }
			priority_buildings = ["farm", "library", "house", "lumber_camp", "palisade", "factory", "hospital", "power_plant", "watchtower", "barracks"]
			unlock_plan = ["agriculture", "fertility_blessing", "shrine_worship", "masonry", "sanctuary", "engineering"]
			mil_ratio = 0.24
			stance = "peaceful"
			if mil_count >= 5 and not under_attack and not target_id.is_empty():
				mil_action = "raid_target"
				stance = "wary"
				thought = "Modern industry thrives; project order toward %s." % target_civ.civ_name
				proclamation = "Our scholars and engines lead the age; trespass not."
			else:
				thought = "Advance through the Tech Eras with Libraries and industry."
				proclamation = "May knowledge and steady harvests bless our neighbors."
		"archmage":
			# Astral Conclave -> Arcanum Wild Magic focus
			strategy = "arcane_ascension"
			path_focus = "magic"
			weights = { "food": 0.35, "wood": 0.30, "stone": 0.25, "mana": 0.10 }
			priority_buildings = ["magic_school", "library", "arcane_obelisk", "house", "watchtower", "farm", "barracks"]
			unlock_plan = ["leyline_attunement", "pyromancy", "geomancy", "metallurgy", "arcane_wards", "astral_mastery"]
			mil_ratio = 0.32
			stance = "wary"
			if mil_count >= 4 and not under_attack and not target_id.is_empty():
				mil_action = "raid_target"
				stance = "hostile"
				thought = "Our wizards and grimoires stand ready; contest %s." % target_civ.civ_name
				proclamation = "The leylines belong to the Conclave; step aside!"
			else:
				thought = "Train wizards at the Magic School and archive invented spells."
				proclamation = "Do not meddle with the arcane spires of the Astral Conclave."

	var priority_unlock: String = ""
	for node_id in unlock_plan:
		if not civ.has_unlock(node_id) and ProgressionCatalog.is_prereq_met(node_id, civ.unlocked_nodes):
			priority_unlock = node_id
			break

	var priority_tech: String = ""
	for t_id in EraCatalog.get_era_techs(civ.current_era):
		if not civ.has_tech(t_id):
			priority_tech = t_id
			break

	if under_attack:
		mil_action = "defend_borders"
		stance = "hostile"
		thought = "Our settlement is under attack! Rally all defenders immediately."
		proclamation = "Sound the alarm! Defend our halls to the last!"
	elif food_stock < maxi(16, pop_count * 4):
		weights = { "food": 0.58, "wood": 0.28, "stone": 0.14 }
		priority_buildings = ["farm", "house", "wayshrine", "lumber_camp", "watchtower"]
		thought = "Food reserves are thin; prioritize foraging and farms."

	return {
		"civ_id": civ.civ_id,
		"thought": thought,
		"grand_strategy": strategy,
		"path_focus": path_focus,
		"workforce_focus": weights,
		"priority_tech": priority_tech,
		"priority_unlock": priority_unlock,
		"unlock_plan": unlock_plan,
		"priority_buildings": priority_buildings,
		"target_military_ratio": mil_ratio,
		"diplomacy": {
			"target_civ_id": target_id if not target_id.is_empty() else "player",
			"stance": stance,
			"proclamation": proclamation,
		},
		"military_order": {
			"action": mil_action,
			"target_id": target_id,
		},
	}


static func _find_nearest_rival(civ: Civilization, all_civs: Array) -> Civilization:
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
	return best
