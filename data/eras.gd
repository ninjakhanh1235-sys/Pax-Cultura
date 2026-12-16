class_name EraCatalog
extends RefCounted

## Canonical 6-Era Technology Tree for Pax Cultura (Stone -> Futuristic).
## Each era contains 4 technologies; researching any 3 of 4 unlocks advancing to the next era.

const ERA_ORDER: Array[String] = [
	"stone",
	"bronze",
	"medieval",
	"industrial",
	"modern",
	"futuristic",
]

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
		"unlocks_buildings": ["farm"],
		"unlocks_units": [],
		"summary": "Unlocks Farm (assign worker for steady food/s)",
	},
	"stoneworking": {
		"name": "Stoneworking",
		"era": "stone",
		"cost": 22,
		"unlocks_buildings": ["watchtower", "barracks", "school", "magic_school"],
		"unlocks_units": ["spearman"],
		"summary": "Unlocks Watchtower, Barracks, School, Magic Academy & Spearman",
	},
	"woodcraft": {
		"name": "Woodcraft",
		"era": "stone",
		"cost": 20,
		"unlocks_buildings": ["lumber_camp", "palisade"],
		"unlocks_units": [],
		"summary": "Unlocks Lumber Camp & Palisade walls",
	},
	"hunting": {
		"name": "Hunting",
		"era": "stone",
		"cost": 22,
		"unlocks_buildings": [],
		"unlocks_units": ["hunter"],
		"summary": "Unlocks Hunter ranged unit, +10% move speed",
	},

	# --- BRONZE AGE ---
	"bronze_working": {
		"name": "Bronze Working",
		"era": "bronze",
		"cost": 24,
		"unlocks_buildings": ["barracks"],
		"unlocks_units": ["swordsman"],
		"summary": "Unlocks Barracks & Swordsman",
	},
	"writing": {
		"name": "Writing",
		"era": "bronze",
		"cost": 22,
		"unlocks_buildings": ["library"],
		"unlocks_units": [],
		"summary": "Unlocks Library (Knowledge & Spell Archive)",
	},
	"masonry": {
		"name": "Masonry",
		"era": "bronze",
		"cost": 26,
		"unlocks_buildings": ["watchtower", "stone_wall"],
		"unlocks_units": [],
		"summary": "Unlocks Watchtower & Stone Wall, +25% building HP",
	},
	"the_wheel": {
		"name": "The Wheel",
		"era": "bronze",
		"cost": 24,
		"unlocks_buildings": [],
		"unlocks_units": ["archer"],
		"summary": "Unlocks Archer, +2 worker carry capacity",
	},

	# --- MEDIEVAL (IRON) AGE ---
	"iron_smelting": {
		"name": "Iron Smelting",
		"era": "medieval",
		"cost": 42,
		"unlocks_buildings": ["forge"],
		"unlocks_units": ["knight"],
		"summary": "Unlocks Forge & Knight heavy cavalry",
	},
	"engineering": {
		"name": "Engineering",
		"era": "medieval",
		"cost": 46,
		"unlocks_buildings": [],
		"unlocks_units": ["catapult"],
		"summary": "Unlocks Catapult siege unit, +25% tower range",
	},
	"feudalism": {
		"name": "Feudalism",
		"era": "medieval",
		"cost": 40,
		"unlocks_buildings": ["castle_keep"],
		"unlocks_units": ["crossbowman"],
		"summary": "Unlocks Castle Keep (+pop & defense) & Crossbowman",
	},
	"fortification": {
		"name": "Fortification",
		"era": "medieval",
		"cost": 44,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "Walls & Keeps +35% HP, faster repair",
	},

	# --- INDUSTRIAL AGE ---
	"steam_power": {
		"name": "Steam Power",
		"era": "industrial",
		"cost": 68,
		"unlocks_buildings": ["factory"],
		"unlocks_units": [],
		"summary": "Unlocks Factory (+production, emits Arcane Smog)",
	},
	"gunpowder": {
		"name": "Gunpowder",
		"era": "industrial",
		"cost": 74,
		"unlocks_buildings": [],
		"unlocks_units": ["musketeer", "cannon"],
		"summary": "Unlocks Musketeer & Cannon artillery",
	},
	"railways": {
		"name": "Railways",
		"era": "industrial",
		"cost": 70,
		"unlocks_buildings": ["rail_depot"],
		"unlocks_units": [],
		"summary": "Unlocks Rail Depot, +20% civ movement speed",
	},
	"mass_production": {
		"name": "Mass Production",
		"era": "industrial",
		"cost": 78,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "-20% military training cost, +25% build speed",
	},

	# --- MODERN AGE ---
	"electricity": {
		"name": "Electricity",
		"era": "modern",
		"cost": 105,
		"unlocks_buildings": ["power_plant"],
		"unlocks_units": [],
		"summary": "Unlocks Power Plant (+Knowledge & production)",
	},
	"combustion": {
		"name": "Combustion",
		"era": "modern",
		"cost": 115,
		"unlocks_buildings": [],
		"unlocks_units": ["tank"],
		"summary": "Unlocks Tank armored vehicle",
	},
	"medicine": {
		"name": "Medicine",
		"era": "modern",
		"cost": 100,
		"unlocks_buildings": ["hospital"],
		"unlocks_units": [],
		"summary": "Unlocks Hospital (heals nearby citizens, +pop cap)",
	},
	"radio": {
		"name": "Radio",
		"era": "modern",
		"cost": 110,
		"unlocks_buildings": [],
		"unlocks_units": ["rifleman"],
		"summary": "Unlocks Rifleman, +15% unit attack range",
	},

	# --- FUTURISTIC AGE ---
	"fusion": {
		"name": "Fusion",
		"era": "futuristic",
		"cost": 155,
		"unlocks_buildings": ["fusion_core"],
		"unlocks_units": [],
		"summary": "Unlocks Fusion Core (+massive Knowledge & power)",
	},
	"robotics": {
		"name": "Robotics",
		"era": "futuristic",
		"cost": 165,
		"unlocks_buildings": ["mech_bay"],
		"unlocks_units": ["mech"],
		"summary": "Unlocks Mech Bay & Autonomous Combat Mech",
	},
	"plasma_weapons": {
		"name": "Plasma Weapons",
		"era": "futuristic",
		"cost": 160,
		"unlocks_buildings": [],
		"unlocks_units": ["plasma_trooper"],
		"summary": "Unlocks Plasma Trooper, +30% energy weapon dmg",
	},
	"orbital_networks": {
		"name": "Orbital Networks",
		"era": "futuristic",
		"cost": 180,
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
