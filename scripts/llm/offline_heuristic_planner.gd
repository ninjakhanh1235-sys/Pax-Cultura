class_name OfflineHeuristicPlanner
extends RefCounted

## Multi-Phase, Personality-Driven Offline Strategic Planner.
## Moves each rival civilization naturally through 4 macro phases:
##   1. Foundation (food security, housing, School, early Eureka sparks — no suicidal early rush)
##   2. Consolidation (Training Grounds, Pasture, Library, defensive perimeter & garrison)
##   3. Mid-Game Expansion (in-place Barracks/Stone Wall upgrades, Forge/Church/Academy, mixed armies)
##   4. Late-Game War Machine (Castle Keep, Cathedrals, Factories, coordinated multi-wave assaults)


static func generate_directive(civ: Civilization, all_civs: Array) -> Dictionary:
	var mil_count: int = civ.count_military()
	var food_stock: int = int(civ.stockpiles.get("food", 0))
	var pop_count: int = civ.citizens.size()
	var under_attack: bool = civ.under_attack_timer > 0.0
	var era_idx: int = EraCatalog.get_era_index(civ.current_era)
	var food_buildings: int = civ.count_buildings("farm", true) + civ.count_buildings("pasture", true)
	var has_trainer: bool = civ.count_buildings("training_grounds", false) > 0 \
		or civ.count_buildings("barracks", false) > 0 \
		or civ.count_buildings("mech_bay", false) > 0

	# Determine current macro phase (0=Foundation, 1=Consolidation, 2=Expansion, 3=Late-Game)
	var phase: int = 0
	if era_idx >= 3 or pop_count >= 16:
		phase = 3
	elif era_idx >= 1 or (pop_count >= 11 and has_trainer and food_buildings >= 2):
		phase = 2
	elif pop_count >= 7 and (food_buildings >= 1 or civ.count_buildings("school", true) >= 1):
		phase = 1

	var target_civ: Civilization = _pick_strategic_target(civ, all_civs)
	var target_id: String = target_civ.civ_id if target_civ != null else ""
	var target_mil: int = target_civ.count_military() if target_civ != null else 0

	var strategy: String = "foundation"
	var path_focus: String = "hybrid"
	var thought: String = "Establishing a thriving settlement core."
	var weights: Dictionary = { "food": 0.44, "wood": 0.36, "stone": 0.20 }
	var priority_buildings: Array[String] = []
	var tech_priorities: Array[String] = []
	var unlock_plan: Array[String] = ["agriculture", "masonry", "woodworking", "metallurgy"]
	var mil_action: String = "defend_borders"
	var mil_ratio: float = 0.22
	var min_wave_size: int = 6
	var stance: String = "wary"
	var proclamation: String = "Our banners rise across this shore."

	match civ.archetype:
		"warmonger":
			# Crimson Vanguard -> Disciplined martial & Faith crusader empire
			path_focus = "faith"
			unlock_plan = ["woodworking", "shrine_worship", "metallurgy", "zealotry", "masonry", "divine_avatar"]
			tech_priorities = ["woodcraft", "stone_tools", "foraging", "hunting", "controlled_fire", "burial_rites", "bronze_working", "masonry", "iron_smelting", "siegecraft", "feudalism"]
			if phase == 0:
				strategy = "muster_foundations"
				weights = { "food": 0.44, "wood": 0.36, "stone": 0.20 }
				priority_buildings = ["house", "farm", "school", "training_grounds", "lumber_camp", "wayshrine"]
				mil_ratio = 0.26
				min_wave_size = 5
				stance = "wary"
				thought = "Building our food base and Training Grounds before marching."
			elif phase == 1:
				strategy = "fortify_and_muster"
				weights = { "food": 0.36, "wood": 0.32, "stone": 0.24, "devotion": 0.08 }
				priority_buildings = ["training_grounds", "house", "farm", "pasture", "wayshrine", "church", "watchtower", "palisade", "shed_house", "library"]
				mil_ratio = 0.38
				min_wave_size = 5
				stance = "hostile"
				thought = "Muster a full warband and fortify our front border."
			else:
				strategy = "holy_crusade"
				weights = { "food": 0.32, "wood": 0.24, "stone": 0.20, "ore": 0.16, "devotion": 0.08 }
				priority_buildings = ["barracks", "training_grounds", "forge", "temple", "cathedral", "castle_keep", "watchtower", "stone_wall", "house", "farm", "pasture", "library", "hospital"]
				mil_ratio = 0.44
				min_wave_size = 6 if phase == 2 else 7
				stance = "hostile"
				thought = "Forge armored legions and crush rival citadels in coordinated waves."
			proclamation = "The Crimson Vanguard prepares for war."

		"harmonist":
			# Golden Hearth -> Economic, Tech & Infrastructure powerhouse
			path_focus = "tech"
			unlock_plan = ["agriculture", "fertility_blessing", "shrine_worship", "masonry", "sanctuary", "engineering"]
			tech_priorities = ["foraging", "woodcraft", "language", "stone_tools", "pottery", "writing", "the_wheel", "irrigation", "masonry", "currency", "code_of_laws", "road_networks", "iron_plow", "philosophy", "iron_smelting"]
			if phase == 0:
				strategy = "civic_foundation"
				weights = { "food": 0.46, "wood": 0.34, "stone": 0.20 }
				priority_buildings = ["house", "school", "farm", "lumber_camp", "shed_house", "training_grounds"]
				mil_ratio = 0.18
				min_wave_size = 7
				stance = "peaceful"
				thought = "Growing population, Schools, and farmland in harmony."
			elif phase == 1:
				strategy = "tech_consolidation"
				weights = { "food": 0.38, "wood": 0.30, "stone": 0.24, "ore": 0.08 }
				priority_buildings = ["school", "library", "farm", "pasture", "house", "shed_house", "training_grounds", "watchtower", "palisade", "lumber_camp"]
				mil_ratio = 0.25
				min_wave_size = 7
				stance = "peaceful"
				thought = "Advancing scholarship and securing defensive watchtowers."
			else:
				strategy = "industrial_hegemony"
				weights = { "food": 0.32, "wood": 0.22, "stone": 0.20, "ore": 0.22, "devotion": 0.04 }
				priority_buildings = ["library", "barracks", "forge", "factory", "power_plant", "hospital", "watchtower", "stone_wall", "castle_keep", "house", "farm", "pasture", "mech_bay"]
				mil_ratio = 0.34
				min_wave_size = 7
				stance = "wary"
				thought = "Out-tech rivals with superior industry and disciplined armies."
			proclamation = "Knowledge and industry light the path of the Golden Hearth."

		"archmage":
			# Astral Conclave -> Arcane research & spellcaster dominance
			path_focus = "magic"
			unlock_plan = ["leyline_attunement", "pyromancy", "geomancy", "metallurgy", "arcane_wards", "astral_mastery"]
			tech_priorities = ["foraging", "language", "controlled_fire", "stone_tools", "woodcraft", "writing", "masonry", "burial_rites", "philosophy", "bronze_working", "iron_smelting"]
			if phase == 0:
				strategy = "arcane_roots"
				weights = { "food": 0.42, "wood": 0.32, "stone": 0.20, "mana": 0.06 }
				priority_buildings = ["house", "school", "farm", "arcane_obelisk", "lumber_camp", "training_grounds"]
				mil_ratio = 0.20
				min_wave_size = 6
				stance = "wary"
				thought = "Establishing mana channels and training scholars."
			elif phase == 1:
				strategy = "arcane_academy"
				weights = { "food": 0.35, "wood": 0.26, "stone": 0.25, "mana": 0.14 }
				priority_buildings = ["magic_school", "library", "arcane_obelisk", "house", "farm", "training_grounds", "watchtower", "palisade", "shed_house"]
				mil_ratio = 0.30
				min_wave_size = 6
				stance = "wary"
				thought = "Inventing spells at the Magic Academy and archiving grimoires."
			else:
				strategy = "arcane_ascension"
				weights = { "food": 0.30, "wood": 0.20, "stone": 0.20, "ore": 0.14, "mana": 0.16 }
				priority_buildings = ["magic_school", "library", "barracks", "arcane_obelisk", "forge", "watchtower", "stone_wall", "castle_keep", "house", "farm", "hospital"]
				mil_ratio = 0.36
				min_wave_size = 6
				stance = "hostile"
				thought = "Unleash spellcasters and golems alongside armored infantry."
			proclamation = "The leylines answer only to the Astral Conclave."

		_:
			# Balanced fallback
			priority_buildings = ["house", "farm", "school", "training_grounds", "library", "lumber_camp", "watchtower", "barracks", "palisade"]
			tech_priorities = ["foraging", "woodcraft", "stone_tools", "hunting", "language", "writing", "bronze_working", "masonry"]

	# Only authorize a raid wave once out of Phase 0, with a real strike force that isn't outmatched
	if not under_attack and phase >= 1 and not target_id.is_empty():
		var power_advantage: bool = mil_count >= min_wave_size and (mil_count >= target_mil + 1 or mil_count >= min_wave_size + 2)
		if power_advantage:
			mil_action = "raid_target"
			stance = "hostile"
			thought = "Strike force ready (%d vs %d); launch coordinated wave on %s!" % [mil_count, target_mil, target_civ.civ_name]
			proclamation = "Our armies march in formation against %s!" % target_civ.civ_name

	# Pick next legacy unlock
	var priority_unlock: String = ""
	for node_id in unlock_plan:
		if not civ.has_unlock(node_id) and ProgressionCatalog.is_prereq_met(node_id, civ.unlocked_nodes):
			priority_unlock = node_id
			break

	# Pick best sparked idea from our personality tech priority list
	var priority_tech: String = ""
	for tid in tech_priorities:
		if civ.discovered_ideas.has(tid) and not civ.has_tech(tid):
			priority_tech = tid
			break
	if priority_tech.is_empty():
		for t_id in EraCatalog.get_era_techs(civ.current_era):
			if not civ.has_tech(t_id):
				priority_tech = t_id
				break

	# Emergency overrides: Under Attack or Food Crisis
	if under_attack:
		mil_action = "defend_borders"
		stance = "hostile"
		thought = "Our settlement is under attack! Rally all defenders immediately."
		proclamation = "Sound the alarm! Defend our halls to the last!"
	elif civ.is_starving() or (food_stock < maxi(14, pop_count * 3) and civ.net_food_per_sec <= 0.1):
		weights = { "food": 0.60, "wood": 0.26, "stone": 0.14 }
		priority_buildings = ["farm", "pasture", "house", "lumber_camp", "training_grounds"]
		thought = "Food output is falling behind population; expanding farms and pastures."

	return {
		"civ_id": civ.civ_id,
		"phase": phase,
		"min_wave_size": min_wave_size,
		"thought": thought,
		"grand_strategy": strategy,
		"path_focus": path_focus,
		"workforce_focus": weights,
		"priority_tech": priority_tech,
		"tech_priorities": tech_priorities,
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


static func _pick_strategic_target(civ: Civilization, all_civs: Array) -> Civilization:
	# Evaluate ALL living rivals (including other AIs) by proximity & vulnerability
	var best: Civilization = null
	var best_score: float = -INF
	var origin: Vector2 = civ.get_drop_off_world_pos()
	var my_mil: int = civ.count_military()

	for other_var in all_civs:
		var other: Civilization = other_var
		if other == null or other == civ or not other.is_alive():
			continue
		var dist_tiles: float = origin.distance_to(other.get_drop_off_world_pos()) / float(WorldMap.TILE_SIZE)
		var other_mil: int = other.count_military()
		# Prefer closer targets and targets we can realistically contest (avoid suiciding into a 2x stronger juggernaut)
		var score: float = 100.0 - dist_tiles * 0.9
		if my_mil >= other_mil:
			score += 22.0 + float(mini(8, my_mil - other_mil)) * 3.0
		else:
			score -= float(other_mil - my_mil) * 7.0
		# Slight bonus to contest whoever is leading in tech/buildings
		score += float(other.researched_techs.size()) * 1.5
		if score > best_score:
			best_score = score
			best = other
	return best
