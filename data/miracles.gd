class_name MiracleCatalog
extends RefCounted

## Canonical Faith Miracle Economy catalog for Pax Cultura Phase 6.
## No rigid Faith unlock tree: civilizations earn dynamic Faith Points (FP) that rise
## on good events and drop on bad events, and spend FP directly on miracles gated by
## their highest constructed holy building tier (Shrine -> Temple -> Cathedral -> Grand Basilica).

const HOLY_TIER_NAMES: Array[String] = [
	"None",
	"Shrine",
	"Temple",
	"Cathedral",
	"Grand Basilica",
]

const MIRACLES: Dictionary = {
	# --- TIER 1: SHRINE ---
	"bountiful_harvest": {
		"name": "Bountiful Harvest",
		"short_name": "Harvest",
		"holy_tier": 1,
		"fp_cost": 20,
		"cooldown": 16.0,
		"targeted": false,
		"radius": 0.0,
		"color": Color("6da34d"),
		"requires_purity": "",
		"summary": "Sprout berries & crops around town, +25 Food",
	},
	"mend": {
		"name": "Mend",
		"short_name": "Mend",
		"holy_tier": 1,
		"fp_cost": 18,
		"cooldown": 12.0,
		"targeted": true,
		"radius": 56.0,
		"color": Color("4fd1b5"),
		"requires_purity": "",
		"summary": "Heal friendly citizens (+45 HP) & repair buildings in area",
	},
	"gentle_rain": {
		"name": "Gentle Rain",
		"short_name": "Rain",
		"holy_tier": 1,
		"fp_cost": 22,
		"cooldown": 20.0,
		"targeted": true,
		"radius": 72.0,
		"color": Color("67b7dc"),
		"requires_purity": "",
		"summary": "Grow trees & fertile soil, extinguish fires in area",
	},

	# --- TIER 2: TEMPLE ---
	"inspire": {
		"name": "Inspire",
		"short_name": "Inspire",
		"holy_tier": 2,
		"fp_cost": 28,
		"cooldown": 22.0,
		"targeted": true,
		"radius": 64.0,
		"color": Color("ffdf73"),
		"requires_purity": "",
		"summary": "Boost allied speed, morale & combat damage for 12s",
	},
	"sanctuary_ward": {
		"name": "Sanctuary Ward",
		"short_name": "Sanctuary",
		"holy_tier": 2,
		"fp_cost": 32,
		"cooldown": 22.0,
		"targeted": true,
		"radius": 68.0,
		"color": Color("4fd1b5"),
		"requires_purity": "",
		"summary": "Heal allies +55 HP, repel foes & leave 8s heal field",
	},
	"divine_smite": {
		"name": "Smite",
		"short_name": "Smite",
		"holy_tier": 2,
		"fp_cost": 36,
		"cooldown": 20.0,
		"targeted": true,
		"radius": 44.0,
		"color": Color("ffdf73"),
		"requires_purity": "",
		"summary": "110 radiant dmg to foes & +45 HP to allies",
	},

	# --- TIER 3: CATHEDRAL ---
	"earthquake": {
		"name": "Earthquake",
		"short_name": "Quake",
		"holy_tier": 3,
		"fp_cost": 50,
		"cooldown": 30.0,
		"targeted": true,
		"radius": 72.0,
		"color": Color("b57a4a"),
		"requires_purity": "",
		"summary": "Massive siege damage to enemy structures & stun foes",
	},
	"great_flood": {
		"name": "Great Flood",
		"short_name": "Flood",
		"holy_tier": 3,
		"fp_cost": 55,
		"cooldown": 36.0,
		"targeted": true,
		"radius": 64.0,
		"color": Color("3c7899"),
		"requires_purity": "",
		"summary": "Sweep enemy raiders back & reshape coastal terrain",
	},
	"resurrection": {
		"name": "Resurrection",
		"short_name": "Revive",
		"holy_tier": 3,
		"fp_cost": 48,
		"cooldown": 34.0,
		"targeted": true,
		"radius": 60.0,
		"color": Color("f2efe9"),
		"requires_purity": "",
		"summary": "Revive recently fallen citizens as blessed defenders",
	},

	# --- TIER 4: GRAND BASILICA ---
	"radiant_avatar": {
		"name": "Radiant Avatar",
		"short_name": "Avatar",
		"holy_tier": 4,
		"fp_cost": 65,
		"cooldown": 40.0,
		"targeted": true,
		"radius": 28.0,
		"color": Color("ffdf73"),
		"requires_purity": "",
		"summary": "Summon a 420 HP Radiant Avatar champion",
	},
	"divine_judgment": {
		"name": "Divine Judgment",
		"short_name": "Judgment",
		"holy_tier": 4,
		"fp_cost": 80,
		"cooldown": 45.0,
		"targeted": true,
		"radius": 84.0,
		"color": Color("ffdf73"),
		"requires_purity": "",
		"summary": "Cataclysmic pillar dealing 180 radiant dmg across large AoE",
	},
	"age_of_miracles": {
		"name": "Age of Miracles",
		"short_name": "Miracle Age",
		"holy_tier": 4,
		"fp_cost": 75,
		"cooldown": 60.0,
		"targeted": false,
		"radius": 0.0,
		"color": Color("fff4c2"),
		"requires_purity": "",
		"summary": "All miracles cost -50% FP for 20s",
	},
	"ascension": {
		"name": "Ascension",
		"short_name": "Ascend",
		"holy_tier": 4,
		"fp_cost": 95,
		"cooldown": 75.0,
		"targeted": false,
		"radius": 0.0,
		"color": Color("ffdf73"),
		"requires_purity": "theocracy",
		"summary": "Theocracy Exclusive: Full-heal civ & empower all units with radiance",
	},
}

const MIRACLE_ORDER: Array[String] = [
	"bountiful_harvest",
	"mend",
	"gentle_rain",
	"inspire",
	"sanctuary_ward",
	"divine_smite",
	"earthquake",
	"great_flood",
	"resurrection",
	"radiant_avatar",
	"divine_judgment",
	"age_of_miracles",
	"ascension",
]

## Dynamic Faith Point shifts: Faith rises on good events and drops on bad events.
const FP_EVENTS: Dictionary = {
	"miracle_answered": 4.0,
	"skirmish_won": 5.0,
	"holy_building_built": 12.0,
	"prosperity_birth": 3.0,
	"famine_tick": -3.0,
	"citizen_killed": -2.0,
	"building_destroyed": -8.0,
	"heresy_cast": -6.0,
}


static func get_def(miracle_id: String) -> Dictionary:
	return MIRACLES.get(miracle_id, {})


static func has_miracle(miracle_id: String) -> bool:
	return MIRACLES.has(miracle_id)


static func get_all_ids() -> Array[String]:
	return MIRACLE_ORDER


static func get_fp_event_delta(event_id: String) -> float:
	return float(FP_EVENTS.get(event_id, 0.0))


static func is_miracle_available(miracle_id: String, holy_tier: int, is_theocracy: bool = false) -> bool:
	var def: Dictionary = MIRACLES.get(miracle_id, {})
	if def.is_empty():
		return false
	if holy_tier < int(def["holy_tier"]):
		return false
	var req_purity: String = str(def.get("requires_purity", ""))
	if not req_purity.is_empty():
		if req_purity == "theocracy" and not is_theocracy:
			return false
	return true


static func get_miracles_for_tier(holy_tier: int, is_theocracy: bool = false) -> Array[String]:
	var out: Array[String] = []
	for m_id in MIRACLE_ORDER:
		if is_miracle_available(m_id, holy_tier, is_theocracy):
			out.append(m_id)
	return out


static func get_effective_fp_cost(miracle_id: String, cost_mult: float = 1.0) -> int:
	var def: Dictionary = MIRACLES.get(miracle_id, {})
	if def.is_empty():
		return 999999
	return maxi(1, roundi(float(def["fp_cost"]) * maxf(0.1, cost_mult)))
