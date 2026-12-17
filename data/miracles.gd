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
		"fp_cost": 35,
		"cooldown": 32.0,
		"targeted": false,
		"radius": 0.0,
		"color": Color("6da34d"),
		"requires_purity": "",
		"summary": "Sprout berries & crops around town, +20 Food",
	},
	"mend": {
		"name": "Mend",
		"short_name": "Mend",
		"holy_tier": 1,
		"fp_cost": 30,
		"cooldown": 28.0,
		"targeted": true,
		"radius": 56.0,
		"color": Color("4fd1b5"),
		"requires_purity": "",
		"summary": "Heal friendly citizens (+40 HP) & repair buildings in area",
	},
	"gentle_rain": {
		"name": "Gentle Rain",
		"short_name": "Rain",
		"holy_tier": 1,
		"fp_cost": 32,
		"cooldown": 34.0,
		"targeted": true,
		"radius": 72.0,
		"color": Color("67b7dc"),
		"requires_purity": "",
		"summary": "Summon rain to grow trees & refresh allies in area",
	},

	# --- TIER 2: TEMPLE ---
	"inspire": {
		"name": "Inspire",
		"short_name": "Inspire",
		"holy_tier": 2,
		"fp_cost": 50,
		"cooldown": 40.0,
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
		"fp_cost": 55,
		"cooldown": 42.0,
		"targeted": true,
		"radius": 68.0,
		"color": Color("4fd1b5"),
		"requires_purity": "",
		"summary": "Heal allies +45 HP, repel foes & leave 8s heal field",
	},
	"divine_smite": {
		"name": "Smite",
		"short_name": "Smite",
		"holy_tier": 2,
		"fp_cost": 60,
		"cooldown": 38.0,
		"targeted": true,
		"radius": 28.0,
		"color": Color("ffdf73"),
		"requires_purity": "",
		"summary": "Precision radiant bolt: 125 dmg & 1.5s stun to strongest foe",
	},

	# --- TIER 3: CATHEDRAL ---
	"earthquake": {
		"name": "Earthquake",
		"short_name": "Quake",
		"holy_tier": 3,
		"fp_cost": 90,
		"cooldown": 60.0,
		"targeted": true,
		"radius": 72.0,
		"color": Color("b57a4a"),
		"requires_purity": "",
		"summary": "Shatter enemy buildings (220 siege dmg) & stun foes for 3.5s",
	},
	"great_flood": {
		"name": "Great Flood",
		"short_name": "Flood",
		"holy_tier": 3,
		"fp_cost": 85,
		"cooldown": 58.0,
		"targeted": true,
		"radius": 68.0,
		"color": Color("3c7899"),
		"requires_purity": "",
		"summary": "Tidal wave sweeps foes back, turns ground to mud & slows 5s",
	},
	"resurrection": {
		"name": "Resurrection",
		"short_name": "Revive",
		"holy_tier": 3,
		"fp_cost": 110,
		"cooldown": 75.0,
		"targeted": true,
		"radius": 60.0,
		"color": Color("f2efe9"),
		"requires_purity": "",
		"summary": "Revive up to 2 recently fallen citizens at 60% HP (respects pop cap)",
	},

	# --- TIER 4: GRAND BASILICA ---
	"radiant_avatar": {
		"name": "Radiant Avatar",
		"short_name": "Avatar",
		"holy_tier": 4,
		"fp_cost": 135,
		"cooldown": 90.0,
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
		"fp_cost": 150,
		"cooldown": 95.0,
		"targeted": true,
		"radius": 84.0,
		"color": Color("ffdf73"),
		"requires_purity": "",
		"summary": "Call 5 staggered radiant pillars across a wide zone",
	},
	"age_of_miracles": {
		"name": "Age of Miracles",
		"short_name": "Miracle Age",
		"holy_tier": 4,
		"fp_cost": 130,
		"cooldown": 110.0,
		"targeted": false,
		"radius": 0.0,
		"color": Color("fff4c2"),
		"requires_purity": "",
		"summary": "All miracles cost -30% FP for 15s",
	},
	"ascension": {
		"name": "Ascension",
		"short_name": "Ascend",
		"holy_tier": 4,
		"fp_cost": 180,
		"cooldown": 120.0,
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
	"miracle_answered": 0.0,
	"skirmish_won": 3.0,
	"holy_building_built": 8.0,
	"prosperity_birth": 1.5,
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
