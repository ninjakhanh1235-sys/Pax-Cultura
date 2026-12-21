class_name EraCatalog
extends RefCounted

## Canonical 7-Era Organic Eureka Progression Catalog for Pax Cultura
## (Stone -> Bronze -> Iron -> Medieval -> Industrial -> Modern -> Futuristic).
## - Shared Queue: Physical Technologies ("tech") and Social/Systemic Ideas ("idea")
##   share the single active research slot (`active_research_id`).
## - Routine Triggers (~0.8% base spark chance) steadily build hidden pity so players
##   are never soft-locked by map spawns.
## - Unique Story Triggers (25%-50% INT-scaled spark chance or instant +45.0 pity jump)
##   reward emergent world events and deliberate repeat-run strategies.

const ERA_ORDER: Array[String] = [
	"stone",
	"bronze",
	"iron",
	"medieval",
	"industrial",
	"modern",
	"futuristic",
]

const TRIGGER_DESCRIPTIONS: Dictionary = {
	# Routine triggers
	"harvest_food": "foraging food",
	"harvest_wood": "chopping timber",
	"harvest_stone": "mining stone",
	"harvest_ore": "extracting ore",
	"harvest_oil": "drilling oil",
	"harvest_mana": "gathering mana crystals",
	"harvest_devotion": "tending sacred groves",
	"farm_work": "working the fields",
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
	# Unique Story Triggers
	"depleted_grove": "harvesting a berry grove down to bare roots",
	"fertile_footprint": "hauling food across fertile meadows",
	"blessed_earth": "blessing open earth with divine rain",
	"unarmed_scrap": "fighting off a beast bare-handed",
	"ruin_salvage": "studying carved stonework at an Ancient Ruin",
	"rough_quarry": "quarrying stone on high ground",
	"clearing_ground": "clearing trees around the Town Hall",
	"housing_crunch": "hitting the population cap while hauling timber",
	"unwalled_raid": "defending an unwalled Town Hall",
	"first_blood": "surviving a beast attack on the hunt",
	"starving_trek": "venturing far afield during hunger",
	"high_ground_shot": "landing a ranged shot from high ground",
	"arcane_ignition": "arcane flames sparking near timber",
	"storm_miracle": "divine lightning striking the woods",
	"cold_feast": "bringing raw food past stacked timber",
	"overflow_waste": "overflowing Town Hall storage",
	"mud_and_heat": "trudging through marsh clay after mastering fire",
	"flood_aftermath": "wading through flood-soaked clay",
	"corralled_beast": "corralling a wild beast inside town borders",
	"scavenger_beast": "observing a peaceful wild animal near food",
	"wounded_escape": "driving a wounded boar against a wall or cliff",
	"first_contact": "first contact with a rival civilization",
	"crowded_hearth": "citizens gathering tightly around the Town Hall",
	"passing_the_torch": "mentoring a younger generation",
	"first_loss": "mourning the colony's first fallen citizen",
	"standing_vigil": "keeping vigil where a citizen fell",
	"sacred_discovery": "discovering an Ancient Shrine or Idol",
	"arcane_smelt": "arcane fire heating raw ore",
	"outmatched_steel": "facing metal-armed foes with stone spears",
	"broken_timber": "wooden defenses buckling under raid",
	"long_haul": "hauling heavy stone or ore across the island",
	"exhausted_hauler": "pushing through exhaustion under heavy cargo",
	"blessed_fields": "blessing a working Farm with rain or flood",
	"drought_lesson": "recovering from famine with working Farms",
	"generational_herd": "tending multiple thriving Pastures",
	"strong_lineage": "witnessing a prodigy born of strong lineage",
	"pack_bond": "taming wolves near the settlement",
	"long_scout": "a Scout returning from a distant expedition",
	"lost_lore": "losing an unarchived spell with a fallen mage",
	"ancient_tablets": "deciphering Ancient Tablets",
	"surplus_trade": "repeated surplus sales at the Capital",
	"full_coffers": "filling a Storage Shed to capacity",
	"growing_town": "growing into a bustling town of 10+ citizens",
	"shared_roof": "blending buildings from multiple pillars",
	"dry_vein": "mining an ore vein completely dry",
	"heavy_clash": "prevailing in a clash against heavy armor",
	"heavy_convoy": "hauling heavy convoys after inventing the Wheel",
	"mounted_skirmish": "landing strikes from horseback",
	"stone_stalemate": "besieging enemy stone fortifications",
	"tower_stand": "a Watchtower holding off repeated attackers",
	"worn_trail": "wearing down a busy supply trail",
	"bogged_down": "heavy cargo bogging down in marshland",
	"hard_earth": "plowing regular grass into farmland",
	"famine_recovery": "overcoming famine in the Iron Age",
	"riverside_craft": "building workshops beside flowing water",
	"three_pillar_synthesis": "achieving Pax Harmony across all three pillars",
	"arcane_debate": "casting magic beside a School or Library",
	"far_horizons": "mapping the far corners of the island",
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
		"techs": [
			"foraging", "stone_tools", "woodcraft", "hunting",
			"controlled_fire", "pottery", "domestication",
			"language", "burial_rites",
		],
	},
	"bronze": {
		"id": "bronze",
		"name": "Bronze Age",
		"index": 1,
		"advance_cost": 50,
		"min_techs_required": 3,
		"tint_color": Color("d49b4b"),
		"unit_tier_name": "Swordsman",
		"techs": [
			"bronze_working", "masonry", "the_wheel", "irrigation",
			"selective_breeding", "animal_training",
			"writing", "currency", "code_of_laws",
		],
	},
	"iron": {
		"id": "iron",
		"name": "Iron Age",
		"index": 2,
		"advance_cost": 70,
		"min_techs_required": 3,
		"tint_color": Color("8fa3b0"),
		"unit_tier_name": "Knight",
		"techs": [
			"iron_smelting", "chariots_and_wagons", "siegecraft", "road_networks",
			"iron_plow", "waterwheel",
			"philosophy", "cartography",
		],
	},
	"medieval": {
		"id": "medieval",
		"name": "Medieval Age",
		"index": 3,
		"advance_cost": 95,
		"min_techs_required": 3,
		"tint_color": Color("9aa5b1"),
		"unit_tier_name": "Knight",
		"techs": ["engineering", "feudalism", "fortification"],
	},
	"industrial": {
		"id": "industrial",
		"name": "Industrial Age",
		"index": 4,
		"advance_cost": 120,
		"min_techs_required": 3,
		"tint_color": Color("7d6b5d"),
		"unit_tier_name": "Musketeer",
		"techs": ["steam_power", "gunpowder", "railways", "mass_production"],
	},
	"modern": {
		"id": "modern",
		"name": "Modern Age",
		"index": 5,
		"advance_cost": 190,
		"min_techs_required": 3,
		"tint_color": Color("5c8299"),
		"unit_tier_name": "Rifleman",
		"techs": ["electricity", "combustion", "medicine", "radio"],
	},
	"futuristic": {
		"id": "futuristic",
		"name": "Futuristic Age",
		"index": 6,
		"advance_cost": 280,
		"min_techs_required": 3,
		"tint_color": Color("4fd1b5"),
		"unit_tier_name": "Plasma Trooper",
		"techs": ["fusion", "robotics", "plasma_weapons", "orbital_networks"],
	},
}

const TECHS: Dictionary = {
	# ====================================================================
	# STONE AGE (RING 0) — TECHNOLOGIES
	# ====================================================================
	"foraging": {
		"name": "Agriculture",
		"era": "stone",
		"kind": "tech",
		"cost": 18,
		"prereqs": [],
		"eureka_triggers": ["harvest_food", "farm_work", "birth_citizen"],
		"story_triggers": ["depleted_grove", "fertile_footprint", "blessed_earth"],
		"research_work": 90.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 90.0,
		"unlocks_buildings": ["farm"],
		"unlocks_units": [],
		"summary": "Unlocks Farm (staffed food/s) & +1 foraging yield",
	},
	"stone_tools": {
		"name": "Stone Tools",
		"era": "stone",
		"kind": "tech",
		"cost": 22,
		"prereqs": [],
		"eureka_triggers": ["harvest_stone", "build_structure", "melee_hit"],
		"story_triggers": ["unarmed_scrap", "ruin_salvage", "rough_quarry"],
		"research_work": 105.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 90.0,
		"unlocks_buildings": [],
		"unlocks_units": ["spearman"],
		"summary": "+1 stone/wood harvest yield & unlocks Spearman",
	},
	"woodcraft": {
		"name": "Woodcraft",
		"era": "stone",
		"kind": "tech",
		"cost": 20,
		"prereqs": [],
		"eureka_triggers": ["harvest_wood", "build_structure", "deliver_cargo"],
		"story_triggers": ["clearing_ground", "housing_crunch", "unwalled_raid"],
		"research_work": 95.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 90.0,
		"unlocks_buildings": ["training_grounds", "lumber_camp", "palisade"],
		"unlocks_units": ["clubman", "wood_shield", "slingshotter"],
		"summary": "Unlocks Training Grounds, Lumber Camp & Palisade walls",
	},
	"hunting": {
		"name": "Archery",
		"era": "stone",
		"kind": "tech",
		"cost": 22,
		"prereqs": [],
		"eureka_triggers": ["hunt_animal", "ranged_hit", "explore_tile"],
		"story_triggers": ["first_blood", "starving_trek", "high_ground_shot"],
		"research_work": 110.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 90.0,
		"unlocks_buildings": [],
		"unlocks_units": ["archer"],
		"summary": "Unlocks Archer ranged unit, +10% move speed & +5 bonus Food from hunting",
	},
	"controlled_fire": {
		"name": "Fire",
		"era": "stone",
		"kind": "tech",
		"cost": 20,
		"prereqs": [],
		"eureka_triggers": ["hunt_animal", "harvest_wood", "cast_spell"],
		"story_triggers": ["arcane_ignition", "storm_miracle", "cold_feast"],
		"research_work": 100.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 90.0,
		"unlocks_buildings": [],
		"unlocks_units": ["torchbearer"],
		"summary": "-20% food upkeep, slower starvation & unlocks Torchbearer",
	},
	"pottery": {
		"name": "Pottery",
		"era": "stone",
		"kind": "tech",
		"cost": 24,
		"prereqs": ["stone_tools", "controlled_fire"],
		"eureka_triggers": ["harvest_food", "harvest_stone", "deliver_cargo"],
		"story_triggers": ["overflow_waste", "mud_and_heat", "flood_aftermath"],
		"research_work": 120.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 95.0,
		"unlocks_buildings": ["shed_house"],
		"unlocks_units": [],
		"summary": "Unlocks Shed House & increases Town Hall food storage cap",
	},
	"domestication": {
		"name": "Domestication",
		"era": "stone",
		"kind": "tech",
		"cost": 24,
		"prereqs": [],
		"eureka_triggers": ["hunt_animal", "farm_work", "explore_tile"],
		"story_triggers": ["corralled_beast", "scavenger_beast", "wounded_escape"],
		"research_work": 125.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 95.0,
		"unlocks_buildings": ["pasture"],
		"unlocks_units": [],
		"summary": "Unlocks Pasture (staffed food on grass) & -20% heavy cargo slowdown",
	},

	# ====================================================================
	# STONE AGE (RING 0) — IDEAS
	# ====================================================================
	"language": {
		"name": "Language",
		"era": "stone",
		"kind": "idea",
		"cost": 20,
		"prereqs": [],
		"eureka_triggers": ["birth_citizen", "deliver_cargo", "explore_ruin"],
		"story_triggers": ["first_contact", "crowded_hearth", "passing_the_torch"],
		"research_work": 100.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 90.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "35% parental inheritance, +15% Eureka sparks & 2x spell passdown range",
	},
	"burial_rites": {
		"name": "Burial Rites",
		"era": "stone",
		"kind": "idea",
		"cost": 20,
		"prereqs": [],
		"eureka_triggers": ["take_damage", "pray_faith", "harvest_devotion"],
		"story_triggers": ["first_loss", "standing_vigil", "sacred_discovery"],
		"research_work": 100.0,
		"eureka_base_chance": 0.008,
		"pity_threshold": 90.0,
		"unlocks_buildings": [],
		"unlocks_units": ["shaman"],
		"summary": "Fallen citizens grant +2 FP remembrance, +resolve XP & unlocks Shaman",
	},

	# ====================================================================
	# BRONZE AGE (RING 1) — TECHNOLOGIES
	# ====================================================================
	"bronze_working": {
		"name": "Bronze Working",
		"era": "bronze",
		"kind": "tech",
		"cost": 28,
		"prereqs": ["stone_tools", "controlled_fire"],
		"eureka_triggers": ["harvest_ore", "melee_hit"],
		"story_triggers": ["arcane_smelt", "outmatched_steel"],
		"research_work": 210.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": ["barracks"],
		"unlocks_units": ["swordsman"],
		"summary": "Unlocks Barracks upgrade, Swordsman & +1 Ore harvest yield",
	},
	"masonry": {
		"name": "Masonry",
		"era": "bronze",
		"kind": "tech",
		"cost": 28,
		"prereqs": ["stone_tools"],
		"eureka_triggers": ["harvest_stone", "build_structure", "repair_structure"],
		"story_triggers": ["broken_timber", "rough_quarry"],
		"research_work": 225.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": ["watchtower", "stone_wall", "magic_school"],
		"unlocks_units": [],
		"summary": "Unlocks Watchtower, Stone Wall, Magic Academy & +25% building HP",
	},
	"the_wheel": {
		"name": "The Wheel",
		"era": "bronze",
		"kind": "tech",
		"cost": 26,
		"prereqs": ["woodcraft"],
		"eureka_triggers": ["deliver_cargo", "harvest_wood"],
		"story_triggers": ["long_haul", "exhausted_hauler"],
		"research_work": 200.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "+2 worker carry capacity & reduces heavy cargo slowdown",
	},
	"irrigation": {
		"name": "Irrigation",
		"era": "bronze",
		"kind": "tech",
		"cost": 26,
		"prereqs": ["foraging"],
		"eureka_triggers": ["farm_work", "harvest_food"],
		"story_triggers": ["blessed_fields", "drought_lesson"],
		"research_work": 195.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "+35% Farm output & bonus yield near water or fertile soil",
	},
	"selective_breeding": {
		"name": "Selective Breeding",
		"era": "bronze",
		"kind": "tech",
		"cost": 28,
		"prereqs": ["domestication"],
		"eureka_triggers": ["farm_work", "birth_citizen", "harvest_food"],
		"story_triggers": ["generational_herd", "strong_lineage"],
		"research_work": 215.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "+35% Pasture output & +15% HP/speed for Dogs, Cavalry, Chariots & Wagons",
	},
	"animal_training": {
		"name": "Animal Training",
		"era": "bronze",
		"kind": "tech",
		"cost": 28,
		"prereqs": ["domestication"],
		"eureka_triggers": ["hunt_animal", "explore_tile", "train_military"],
		"story_triggers": ["pack_bond", "long_scout"],
		"research_work": 215.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": [],
		"unlocks_units": ["dog", "horseman"],
		"summary": "Unlocks War Dogs (anti-stealth) & Light Horsemen",
	},

	# ====================================================================
	# BRONZE AGE (RING 1) — IDEAS
	# ====================================================================
	"writing": {
		"name": "Writing",
		"era": "bronze",
		"kind": "idea",
		"cost": 26,
		"prereqs": ["language"],
		"eureka_triggers": ["study_school", "pray_faith"],
		"story_triggers": ["lost_lore", "ancient_tablets"],
		"research_work": 190.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": ["library"],
		"unlocks_units": [],
		"summary": "Unlocks Library (boosts Eureka sparks, research speed & spell archiving)",
	},
	"currency": {
		"name": "Currency",
		"era": "bronze",
		"kind": "idea",
		"cost": 28,
		"prereqs": ["writing"],
		"eureka_triggers": ["deliver_cargo", "harvest_ore"],
		"story_triggers": ["surplus_trade", "full_coffers"],
		"research_work": 210.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "+25% Gold from Capital overflow sales & -15% building upgrade cost",
	},
	"code_of_laws": {
		"name": "Code of Laws",
		"era": "bronze",
		"kind": "idea",
		"cost": 28,
		"prereqs": ["writing", "burial_rites"],
		"eureka_triggers": ["birth_citizen", "build_structure"],
		"story_triggers": ["growing_town", "shared_roof"],
		"research_work": 215.0,
		"eureka_base_chance": 0.006,
		"pity_threshold": 130.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "+2 Town Hall pop cap, +10% pillar synergy & faster CHA/RES XP",
	},

	# ====================================================================
	# IRON AGE (RING 2) — TECHNOLOGIES
	# ====================================================================
	"iron_smelting": {
		"name": "Iron Smelting",
		"era": "iron",
		"kind": "tech",
		"cost": 42,
		"prereqs": ["bronze_working"],
		"eureka_triggers": ["harvest_ore", "train_military"],
		"story_triggers": ["dry_vein", "heavy_clash"],
		"research_work": 360.0,
		"eureka_base_chance": 0.0045,
		"pity_threshold": 170.0,
		"unlocks_buildings": ["forge"],
		"unlocks_units": ["knight"],
		"summary": "Unlocks Forge, Knight frontline upgrade & +1 mining yield",
	},
	"chariots_and_wagons": {
		"name": "Chariots & Wagons",
		"era": "iron",
		"kind": "tech",
		"cost": 42,
		"prereqs": ["animal_training", "the_wheel"],
		"eureka_triggers": ["deliver_cargo", "train_military", "explore_tile"],
		"story_triggers": ["heavy_convoy", "mounted_skirmish"],
		"research_work": 350.0,
		"eureka_base_chance": 0.0045,
		"pity_threshold": 170.0,
		"unlocks_buildings": [],
		"unlocks_units": ["chariot", "wagon"],
		"summary": "Unlocks Chariots (fast shock units) & Horse-Drawn Wagons (3x cargo)",
	},
	"siegecraft": {
		"name": "Siegecraft",
		"era": "iron",
		"kind": "tech",
		"cost": 44,
		"prereqs": ["masonry", "the_wheel"],
		"eureka_triggers": ["ranged_hit", "take_damage"],
		"story_triggers": ["stone_stalemate", "tower_stand"],
		"research_work": 380.0,
		"eureka_base_chance": 0.0045,
		"pity_threshold": 170.0,
		"unlocks_buildings": [],
		"unlocks_units": ["catapult"],
		"summary": "+25% Watchtower range, unlocks Catapult & bonus building damage",
	},
	"road_networks": {
		"name": "Road Networks",
		"era": "iron",
		"kind": "tech",
		"cost": 40,
		"prereqs": ["masonry", "the_wheel"],
		"eureka_triggers": ["deliver_cargo", "build_structure"],
		"story_triggers": ["worn_trail", "bogged_down"],
		"research_work": 340.0,
		"eureka_base_chance": 0.0045,
		"pity_threshold": 170.0,
		"unlocks_buildings": ["paved_road"],
		"unlocks_units": [],
		"summary": "Unlocks Paved Roads (+25% speed, removes mud/rough slowdown)",
	},
	"iron_plow": {
		"name": "Iron Plow",
		"era": "iron",
		"kind": "tech",
		"cost": 40,
		"prereqs": ["iron_smelting", "irrigation"],
		"eureka_triggers": ["farm_work", "harvest_food"],
		"story_triggers": ["hard_earth", "famine_recovery"],
		"research_work": 340.0,
		"eureka_base_chance": 0.0045,
		"pity_threshold": 170.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "Farms on grass produce at full fertile rates & +20% farmer STR/END XP",
	},
	"waterwheel": {
		"name": "Waterwheel",
		"era": "iron",
		"kind": "tech",
		"cost": 42,
		"prereqs": ["woodcraft", "masonry"],
		"eureka_triggers": ["build_structure", "harvest_wood"],
		"story_triggers": ["riverside_craft"],
		"research_work": 355.0,
		"eureka_base_chance": 0.0045,
		"pity_threshold": 170.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "+30% output on Lumber Camps, Forges & Farms near Shallow Water",
	},

	# ====================================================================
	# IRON AGE (RING 2) — IDEAS
	# ====================================================================
	"philosophy": {
		"name": "Philosophy",
		"era": "iron",
		"kind": "idea",
		"cost": 42,
		"prereqs": ["writing", "code_of_laws"],
		"eureka_triggers": ["study_library", "study_school"],
		"story_triggers": ["three_pillar_synthesis", "arcane_debate"],
		"research_work": 360.0,
		"eureka_base_chance": 0.0045,
		"pity_threshold": 170.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "Raises INT/MAG/FTH XP cap to 1.40x & +20% School/Library research speed",
	},
	"cartography": {
		"name": "Cartography",
		"era": "iron",
		"kind": "idea",
		"cost": 40,
		"prereqs": ["writing", "hunting"],
		"eureka_triggers": ["explore_tile", "explore_ruin"],
		"story_triggers": ["far_horizons"],
		"research_work": 340.0,
		"eureka_base_chance": 0.0045,
		"pity_threshold": 170.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "+30% Scout vision radius & highlights unexplored Ruins & Shrines",
	},

	# ====================================================================
	# MEDIEVAL AGE (RING 3)
	# ====================================================================
	"engineering": {
		"name": "Engineering",
		"era": "medieval",
		"kind": "tech",
		"cost": 52,
		"prereqs": ["waterwheel", "siegecraft"],
		"eureka_triggers": ["build_structure", "repair_structure", "study_school"],
		"story_triggers": [],
		"research_work": 480.0,
		"eureka_base_chance": 0.004,
		"pity_threshold": 190.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "+20% build speed & advanced mechanical infrastructure",
	},
	"feudalism": {
		"name": "Feudalism",
		"era": "medieval",
		"kind": "idea",
		"cost": 50,
		"prereqs": ["iron_smelting", "code_of_laws"],
		"eureka_triggers": ["train_military", "build_structure", "pray_faith"],
		"story_triggers": [],
		"research_work": 460.0,
		"eureka_base_chance": 0.004,
		"pity_threshold": 190.0,
		"unlocks_buildings": ["castle_keep"],
		"unlocks_units": ["crossbowman"],
		"summary": "Unlocks Castle Keep (+pop & defense) & Crossbowman",
	},
	"fortification": {
		"name": "Fortification",
		"era": "medieval",
		"kind": "tech",
		"cost": 52,
		"prereqs": ["masonry", "siegecraft"],
		"eureka_triggers": ["repair_structure", "take_damage", "build_structure"],
		"story_triggers": [],
		"research_work": 470.0,
		"eureka_base_chance": 0.004,
		"pity_threshold": 190.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "Walls & Keeps +35% HP, faster repair",
	},

	# ====================================================================
	# INDUSTRIAL AGE (RING 4)
	# ====================================================================
	"steam_power": {
		"name": "Steam Power",
		"era": "industrial",
		"kind": "tech",
		"cost": 68,
		"prereqs": ["iron_smelting", "engineering"],
		"eureka_triggers": ["harvest_ore", "harvest_oil", "study_library"],
		"story_triggers": [],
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
		"kind": "tech",
		"cost": 74,
		"prereqs": ["iron_smelting"],
		"eureka_triggers": ["harvest_ore", "ranged_hit", "cast_spell"],
		"story_triggers": [],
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
		"kind": "tech",
		"cost": 70,
		"prereqs": ["steam_power", "road_networks"],
		"eureka_triggers": ["deliver_cargo", "harvest_ore", "build_structure"],
		"story_triggers": [],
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
		"kind": "idea",
		"cost": 78,
		"prereqs": ["steam_power"],
		"eureka_triggers": ["deliver_cargo", "train_military", "build_structure"],
		"story_triggers": [],
		"research_work": 760.0,
		"eureka_base_chance": 0.0035,
		"pity_threshold": 220.0,
		"unlocks_buildings": [],
		"unlocks_units": [],
		"summary": "-20% military training cost, +25% build speed",
	},

	# ====================================================================
	# MODERN AGE (RING 5)
	# ====================================================================
	"electricity": {
		"name": "Electricity",
		"era": "modern",
		"kind": "tech",
		"cost": 105,
		"prereqs": ["steam_power"],
		"eureka_triggers": ["cast_spell", "study_library", "harvest_mana"],
		"story_triggers": [],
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
		"kind": "tech",
		"cost": 115,
		"prereqs": ["steam_power", "mass_production"],
		"eureka_triggers": ["harvest_oil", "deliver_cargo", "train_military"],
		"story_triggers": [],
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
		"kind": "idea",
		"cost": 100,
		"prereqs": ["foraging", "engineering"],
		"eureka_triggers": ["heal_unit", "harvest_food", "pray_faith"],
		"story_triggers": [],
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
		"kind": "tech",
		"cost": 110,
		"prereqs": ["electricity", "writing"],
		"eureka_triggers": ["study_library", "explore_tile", "cast_spell"],
		"story_triggers": [],
		"research_work": 1080.0,
		"eureka_base_chance": 0.0028,
		"pity_threshold": 270.0,
		"unlocks_buildings": [],
		"unlocks_units": ["rifleman"],
		"summary": "Unlocks Rifleman, +15% unit attack range",
	},

	# ====================================================================
	# FUTURISTIC AGE (RING 6)
	# ====================================================================
	"fusion": {
		"name": "Fusion",
		"era": "futuristic",
		"kind": "tech",
		"cost": 155,
		"prereqs": ["electricity", "combustion"],
		"eureka_triggers": ["harvest_mana", "study_library", "cast_spell"],
		"story_triggers": [],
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
		"kind": "tech",
		"cost": 165,
		"prereqs": ["electricity", "mass_production"],
		"eureka_triggers": ["study_school", "train_military", "build_structure"],
		"story_triggers": [],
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
		"kind": "tech",
		"cost": 160,
		"prereqs": ["electricity", "gunpowder"],
		"eureka_triggers": ["cast_spell", "ranged_hit", "harvest_mana"],
		"story_triggers": [],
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
		"kind": "idea",
		"cost": 180,
		"prereqs": ["radio", "fusion"],
		"eureka_triggers": ["explore_tile", "study_library", "pray_faith"],
		"story_triggers": [],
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


static func is_idea(tech_id: String) -> bool:
	var def: Dictionary = TECHS.get(tech_id, {})
	return str(def.get("kind", "tech")) == "idea"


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


static func get_eligible_story_techs(story_id: String, researched_techs: Dictionary, discovered_ideas: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for t_id_var in TECHS.keys():
		var t_id: String = str(t_id_var)
		if researched_techs.has(t_id) or discovered_ideas.has(t_id):
			continue
		if not has_prereqs_met(t_id, researched_techs):
			continue
		var def: Dictionary = TECHS[t_id]
		var stories: Array = def.get("story_triggers", [])
		if stories.has(story_id):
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
