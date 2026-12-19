class_name EraCatalog
extends RefCounted

## Canonical 6-Era Technology Catalog for Pax Cultura (Stone -> Futuristic).
## Replaces the static menu tree with Organic Eureka Progression:
## - Every tech defines explicit `prereqs` forming natural eras without a tree UI.
## - Every tech defines 2-3 logical `eureka_triggers` (materials, study, combat, magic, faith).
## - Paced for 1-2 hour colony-growth matches via `research_work`, `eureka_base_chance`,
##   and a hidden `pity_threshold` scaled by acting citizen Intelligence & Libraries/Schools.

const ERA_ORDER: Array[String] = [
	"stone",
	"bronze",
	"medieval",
	"industrial",
	"modern",
	"futuristic",
]

const TRIGGER_DESCRIPTIONS: Dictionary = {
	"harvest_food": "foraging food",
	"harvest_wood": "chopping timber",
	"harvest_stone": "mining stone",
	"harvest_ore": "extracting ore",
	"harvest_oil": "drilling oil",
	"harvest_mana": "gathering mana crystals",
	"harvest_devotion": "tending sacred groves",
	"farm_work": "working the farms",
	"birth_citizen": "raising a new generation",
	"build_structure": "constructing buildings",
	"repair_structure": "repairing structures",
	"deliver_cargo": "hauling supplies",
	"hunt_animal": "hunting wild beasts",
	"melee_hit": "melee combat",
	"ranged_hit": "ranged combat",
	"take_damage": "weathering enemy attacks",
	"explore_tile": "exploring the island",
	"explore_ruin": "uncovering ancient ruins",
	"study_school": "studying at a School",
	"study_library": "researching in a Library",
	"pray_faith": "praying at holy sites",
	"cast_spell": "weaving arcane magic",
	"heal_unit": "healing wounded allies",
	"train_military": "training soldiers",
}

const ERAS: Dictionary = {
	"stone": {
		"id": "stone",
		"name": "Stone Age",
		"index": 0,
		"advance_cost": 0,
		"min_techs_required": 0,
		"tint_color": Color("c49a6c"),
		"unit_tier_name": "Spearman",
		"techs": ["foraging", "stoneworking", "woodcraft", "hunting"],
	},
	"bronze": {
		"id": "bronze",
		"name": "Bronze Age",
		"index": 1,
		"advance_cost": 50,
		"min_techs_required": 3,
		"tint_color": Color("d49b4b"),
		"unit_tier_name": "Swordsman",
		"techs": ["bronze_working", "writing", "masonry", "the_wheel"],
	},
	"medieval": {
		"id": "medieval",
		"name": "Medieval Age",
		"index": 2,
		"advance_cost": 70,
		"min_techs_required": 3,
		"tint_color": Color("9aa5b1"),
		"unit_tier_name": "Knight",
		"techs": ["iron_smelting", "engineering", "feudalism", "fortification"],
	},
	"industrial": {
		"id": "industrial",
		"name": "Industrial Age",
		"index": 3,
		"advance_cost": 120,
		"min_techs_required": 3,
		"tint_color": Color("7d6b5d"),
		"unit_tier_name": "Musketeer",
		"techs": ["steam_power", "gunpowder", "railways", "mass_production"],
	},
	"modern": {
		"id": "modern",
		"name": "Modern Age",
		"index": 4,
		"advance_cost": 190,
		"min_techs_required": 3,
		"tint_color": Color("5c8299"),
		"unit_tier_name": "Rifleman",
		"techs": ["electricity", "combustion", "medicine", "radio"],
	},
	"futuristic": {
		"id": "futuristic",
		"name": "Futuristic Age",
		"index": 5,
		"advance_cost": 280,
		"min_techs_required": 3,
		"tint_color": Color("4fd1b5"),
		"unit_tier_name": "Plasma Trooper",
		"techs": ["fusion", "robotics", "plasma_weapons", "orbital_networks"],
	},
}

const TECHS: Dictionary = {
	# --- STONE AGE ---
	"foraging": {
		"name": "Agriculture",
		"era": "stone",
		"cost": 18,
		"prereqs": [],
		"eureka_triggers": ["harvest_food", "farm_work", "birth_citizen"],
		"research_work": 90.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 90.0,
		"unlocks_buildings": ["farm"],
		"unlocks_units": [],
		"summary": "Unlocks Farm (assign worker for steady food/s)",
	},
	"stoneworking": {
		"name": "Stoneworking",
		"era": "stone",
		"cost": 22,
		"prereqs": [],
		"eureka_triggers": ["harvest_stone", "build_structure", "melee_hit"],
		"research_work": 110.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 90.0,
		"unlocks_buildings": ["watchtower", "barracks", "magic_school"],
		"unlocks_units": ["spearman"],
		"summary": "Unlocks Watchtower, Barracks, Magic Academy & Spearman",
	},
	"woodcraft": {
		"name": "Woodcraft",
		"era": "stone",
		"cost": 20,
		"prereqs": [],
		"eureka_triggers": ["harvest_wood", "build_structure", "deliver_cargo"],
		"research_work": 95.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 90.0,
		"unlocks_buildings": ["lumber_camp", "palisade"],
		"unlocks_units": [],
		"summary": "Unlocks Lumber Camp & Palisade walls",
	},
	"hunting": {
		"name": "Hunting",
		"era": "stone",
		"cost": 22,
		"prereqs": [],
		"eureka_triggers": ["hunt_animal", "ranged_hit", "explore_tile"],
		"research_work": 120.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 90.0,
		"unlocks_buildings": [],
		"unlocks_units": ["hunter"],
		"summary": "Unlocks Hunter ranged unit, +10% move speed",
	},

	# --- BRONZE AGE ---
	"bronze_working": {
		"name": "Bronze Working",
		"era": "bronze",
		"cost": 24,
		"prereqs": ["stoneworking"],
		"eureka_triggers": ["harvest_ore", "harvest_stone", "melee_hit"],
		"research_work": 210.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": ["barracks"],
		"unlocks_units": ["swordsman"],
		"summary": "Unlocks Barracks & Swordsman",
	},
	"writing": {
		"name": "Writing",
		"era": "bronze",
		"cost": 22,
		"prereqs": ["woodcraft"],
		"eureka_triggers": ["study_school", "pray_faith", "deliver_cargo"],
		"research_work": 180.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": ["library"],
		"unlocks_units": [],
		"summary": "Unlocks Library (boosts Eureka sparks & research speed)",
	},
	"masonry": {
		"name": "Masonry",
		"era": "bronze",
		"cost": 26,
		"prereqs": ["stoneworking"],
		"eureka_triggers": ["harvest_stone", "build_structure", "repair_structure"],
		"research_work": 240.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": ["watchtower", "stone_wall"],
		"unlocks_units": [],
		"summary": "Unlocks Watchtower & Stone Wall, +25% building HP",
	},
	"the_wheel": {
		"name": "The Wheel",
		"era": "bronze",
		"cost": 24,
		"prereqs": ["woodcraft"],
		"eureka_triggers": ["deliver_cargo", "harvest_wood", "explore_tile"],
		"research_work": 200.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": [],
		"unlocks_units": ["archer"],
		"summary": "Unlocks Archer, +2 worker carry capacity",
	},

	# --- MEDIEVAL (IRON) AGE ---
	"iron_smelting": {
		"name": "Iron Smelting",
		"era": "medieval",
		"cost": 42,
		"prereqs": ["bronze_working"],
		"eureka_triggers": ["harvest_ore", "train_military", "melee_hit"],
		"research_work": 380.0,
		"eureka_base_chance": 0.0045,
		"pity_threshold": 175.0,
		"unlocks_buildings": ["forge"],
		"unlocks_units": ["knight"],
		"summary": "Unlocks Forge & Knight heavy cavalry",
	},
	"engineering": {
		"name": "Engineering",
		"era": "medieval",
		"cost": 46,
		"prereqs": ["masonry", "the_wheel"],
		"eureka_triggers": ["build_structure", "repair_structure", "study_school"],
		"research_work": 440.0,
		"eureka_base_chance": 0.0045,
		"pity_threshold": 175.0,
		"unlocks_buildings": [],
		"unlocks_units": ["catapult"],
		"summary": "Unlocks Catapult siege unit, +25% tower range",
	},
	"feudalism": {
		"name": "Feudalism",
		"era": "medieval",
		"cost": 40,
		"prereqs": ["bronze_working", "writing"],
		"eureka_triggers": ["train_military", "build_structure", "pray_faith"],
		"research_work": 360.0,
		"eureka_base_chance": 0.0045,
		"pity_threshold": 175.0,
		"unlocks_buildings": ["castle_keep"],
		"unlocks_units": ["crossbowman"],
		"summary": "Unlocks Castle Keep (+pop & defense) & Crossbowman",
	},
	"fortification": {
		"name": "Fortification",
		"era": "medieval",
		"cost": 44,
		"prereqs": ["masonry"],
		"eureka_triggers": ["repair_structure", "take_damage", "build_structure"],
		"research_work": 410.0,
		"eureka_base_chance": 0.0045,
		"pity_threshold": 175.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "Walls & Keeps +35% HP, faster repair",
	},

	# --- INDUSTRIAL AGE ---
	"steam_power": {
		"name": "Steam Power",
		"era": "industrial",
		"cost": 68,
		"prereqs": ["iron_smelting", "engineering"],
		"eureka_triggers": ["harvest_ore", "harvest_oil", "study_library"],
		"research_work": 660.0,
		"eureka_base_chance": 0.0035,
		"pity_threshold": 220.0,
		"unlocks_buildings": ["factory"],
		"unlocks_units": [],
		"summary": "Unlocks Factory (+ore production)",
	},
	"gunpowder": {
		"name": "Gunpowder",
		"era": "industrial",
		"cost": 74,
		"prereqs": ["iron_smelting"],
		"eureka_triggers": ["harvest_ore", "ranged_hit", "cast_spell"],
		"research_work": 720.0,
		"eureka_base_chance": 0.0035,
		"pity_threshold": 220.0,
		"unlocks_buildings": [],
		"unlocks_units": ["musketeer", "cannon"],
		"summary": "Unlocks Musketeer & Cannon artillery",
	},
	"railways": {
		"name": "Railways",
		"era": "industrial",
		"cost": 70,
		"prereqs": ["steam_power", "the_wheel"],
		"eureka_triggers": ["deliver_cargo", "harvest_ore", "build_structure"],
		"research_work": 620.0,
		"eureka_base_chance": 0.0035,
		"pity_threshold": 220.0,
		"unlocks_buildings": ["rail_depot"],
		"unlocks_units": [],
		"summary": "Unlocks Rail Depot, +20% civ movement speed",
	},
	"mass_production": {
		"name": "Mass Production",
		"era": "industrial",
		"cost": 78,
		"prereqs": ["steam_power"],
		"eureka_triggers": ["deliver_cargo", "train_military", "build_structure"],
		"research_work": 760.0,
		"eureka_base_chance": 0.0035,
		"pity_threshold": 220.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "-20% military training cost, +25% build speed",
	},

	# --- MODERN AGE ---
	"electricity": {
		"name": "Electricity",
		"era": "modern",
		"cost": 105,
		"prereqs": ["steam_power"],
		"eureka_triggers": ["cast_spell", "study_library", "harvest_mana"],
		"research_work": 1000.0,
		"eureka_base_chance": 0.0028,
		"pity_threshold": 270.0,
		"unlocks_buildings": ["power_plant"],
		"unlocks_units": [],
		"summary": "Unlocks Power Plant (+Knowledge & production)",
	},
	"combustion": {
		"name": "Combustion",
		"era": "modern",
		"cost": 115,
		"prereqs": ["steam_power", "mass_production"],
		"eureka_triggers": ["harvest_oil", "deliver_cargo", "train_military"],
		"research_work": 1150.0,
		"eureka_base_chance": 0.0028,
		"pity_threshold": 270.0,
		"unlocks_buildings": [],
		"unlocks_units": ["tank"],
		"summary": "Unlocks Tank armored vehicle",
	},
	"medicine": {
		"name": "Medicine",
		"era": "modern",
		"cost": 100,
		"prereqs": ["foraging", "engineering"],
		"eureka_triggers": ["heal_unit", "harvest_food", "pray_faith"],
		"research_work": 950.0,
		"eureka_base_chance": 0.0028,
		"pity_threshold": 270.0,
		"unlocks_buildings": ["hospital"],
		"unlocks_units": [],
		"summary": "Unlocks Hospital (heals nearby citizens, +pop cap)",
	},
	"radio": {
		"name": "Radio",
		"era": "modern",
		"cost": 110,
		"prereqs": ["electricity", "writing"],
		"eureka_triggers": ["study_library", "explore_tile", "cast_spell"],
		"research_work": 1080.0,
		"eureka_base_chance": 0.0028,
		"pity_threshold": 270.0,
		"unlocks_buildings": [],
		"unlocks_units": ["rifleman"],
		"summary": "Unlocks Rifleman, +15% unit attack range",
	},

	# --- FUTURISTIC AGE ---
	"fusion": {
		"name": "Fusion",
		"era": "futuristic",
		"cost": 155,
		"prereqs": ["electricity", "combustion"],
		"eureka_triggers": ["harvest_mana", "study_library", "cast_spell"],
		"research_work": 1500.0,
		"eureka_base_chance": 0.0022,
		"pity_threshold": 320.0,
		"unlocks_buildings": ["fusion_core"],
		"unlocks_units": [],
		"summary": "Unlocks Fusion Core (+massive Knowledge & power)",
	},
	"robotics": {
		"name": "Robotics",
		"era": "futuristic",
		"cost": 165,
		"prereqs": ["electricity", "mass_production"],
		"eureka_triggers": ["study_school", "train_military", "build_structure"],
		"research_work": 1620.0,
		"eureka_base_chance": 0.0022,
		"pity_threshold": 320.0,
		"unlocks_buildings": ["mech_bay"],
		"unlocks_units": ["mech"],
		"summary": "Unlocks Mech Bay & Autonomous Combat Mech",
	},
	"plasma_weapons": {
		"name": "Plasma Weapons",
		"era": "futuristic",
		"cost": 160,
		"prereqs": ["electricity", "gunpowder"],
		"eureka_triggers": ["cast_spell", "ranged_hit", "harvest_mana"],
		"research_work": 1400.0,
		"eureka_base_chance": 0.0022,
		"pity_threshold": 320.0,
		"unlocks_buildings": [],
		"unlocks_units": ["plasma_trooper"],
		"summary": "Unlocks Plasma Trooper, +30% energy weapon dmg",
	},
	"orbital_networks": {
		"name": "Orbital Networks",
		"era": "futuristic",
		"cost": 180,
		"prereqs": ["radio", "fusion"],
		"eureka_triggers": ["explore_tile", "study_library", "pray_faith"],
		"research_work": 1700.0,
		"eureka_base_chance": 0.0022,
		"pity_threshold": 320.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "Unlocks Orbital Strike support & full map vision",
	},
}


static func get_era_def(era_id: String) -> Dictionary:
	return ERAS.get(era_id, {})


static func get_era_index(era_id: String) -> int:
	var def: Dictionary = ERAS.get(era_id, {})
	if def.is_empty():
		return 0
	return int(def["index"])


static func get_next_era(era_id: String) -> String:
	var idx: int = ERA_ORDER.find(era_id)
	if idx < 0 or idx + 1 >= ERA_ORDER.size():
		return ""
	return ERA_ORDER[idx + 1]


static func get_tech_def(tech_id: String) -> Dictionary:
	return TECHS.get(tech_id, {})


static func has_tech(tech_id: String) -> bool:
	return TECHS.has(tech_id)


static func get_era_techs(era_id: String) -> Array[String]:
	var result: Array[String] = []
	var def: Dictionary = ERAS.get(era_id, {})
	if def.is_empty():
		return result
	var raw_list: Array = def["techs"]
	for t_var in raw_list:
		result.append(str(t_var))
	return result


static func count_researched_in_era(era_id: String, researched_techs: Dictionary) -> int:
	var count: int = 0
	for t_id in get_era_techs(era_id):
		if researched_techs.has(t_id):
			count += 1
	return count


static func has_prereqs_met(tech_id: String, researched_techs: Dictionary) -> bool:
	var def: Dictionary = TECHS.get(tech_id, {})
	if def.is_empty():
		return false
	var prereqs: Array = def.get("prereqs", [])
	for p_var in prereqs:
		if not researched_techs.has(str(p_var)):
			return false
	return true


static func get_eligible_eureka_techs(action_id: String, researched_techs: Dictionary, discovered_ideas: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for t_id_var in TECHS.keys():
		var t_id: String = str(t_id_var)
		if researched_techs.has(t_id) or discovered_ideas.has(t_id):
			continue
		if not has_prereqs_met(t_id, researched_techs):
			continue
		var def: Dictionary = TECHS[t_id]
		var triggers: Array = def.get("eureka_triggers", [])
		if action_id == "explore_ruin" or triggers.has(action_id):
			result.append(t_id)
	return result


static func get_research_work_required(tech_id: String, cost_mult: float = 1.0) -> float:
	var def: Dictionary = TECHS.get(tech_id, {})
	if def.is_empty():
		return 999999.0
	var base_w: float = float(def.get("research_work", float(def.get("cost", 20)) * 5.0))
	return maxf(10.0, base_w * maxf(0.25, cost_mult))


static func describe_trigger(action_id: String) -> String:
	if TRIGGER_DESCRIPTIONS.has(action_id):
		return str(TRIGGER_DESCRIPTIONS[action_id])
	return action_id.replace("_", " ")


static func get_effective_tech_cost(tech_id: String, cost_mult: float = 1.0) -> int:
	var def: Dictionary = TECHS.get(tech_id, {})
	if def.is_empty():
		return 999999
	return maxi(1, roundi(float(def["cost"]) * maxf(0.1, cost_mult)))


static func get_effective_advance_cost(next_era_id: String, cost_mult: float = 1.0) -> int:
	var def: Dictionary = ERAS.get(next_era_id, {})
	if def.is_empty():
		return 999999
	return maxi(0, roundi(float(def["advance_cost"]) * maxf(0.1, cost_mult)))


static func can_research_tech(tech_id: String, current_era: String, researched_techs: Dictionary, knowledge: int, cost_mult: float = 1.0) -> bool:
	if researched_techs.has(tech_id) or not TECHS.has(tech_id):
		return false
	var def: Dictionary = TECHS[tech_id]
	var tech_era_idx: int = get_era_index(str(def["era"]))
	var cur_era_idx: int = get_era_index(current_era)
	if tech_era_idx > cur_era_idx:
		return false
	return knowledge >= get_effective_tech_cost(tech_id, cost_mult)


static func can_advance_era(current_era: String, researched_techs: Dictionary, knowledge: int, cost_mult: float = 1.0) -> bool:
	var next_era: String = get_next_era(current_era)
	if next_era.is_empty():
		return false
	var next_def: Dictionary = ERAS[next_era]
	var req_techs: int = int(next_def["min_techs_required"])
	if count_researched_in_era(current_era, researched_techs) < req_techs:
		return false
	return knowledge >= get_effective_advance_cost(next_era, cost_mult)
