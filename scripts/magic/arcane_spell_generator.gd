class_name ArcaneSpellGenerator
extends RefCounted

## Procedural Wild Magic engine for Pax Cultura Phase 6:
## - Per-citizen Arcane Affinity (0-100) with light inheritance (25% parents' innate + 75% roll + 2% prodigy)
## - Inherent per-unit personal Mana pool & regen scaling with affinity
## - 2 spell slots per wizard, autonomous casting, rare (~5%) Wild Surges on unstable spells
## - Offline compositional spell names (Quirk + Element + Form)

const AFFINITY_THRESHOLD: float = 60.0
const MAX_WIZARD_SPELLS: int = 2
const PRODIGY_CHANCE: float = 0.02
const PRODIGY_BONUS: float = 25.0

const ELEMENTS: Dictionary = {
	"fire": { "name": "Fire", "color": Color("f07c38") },
	"frost": { "name": "Frost", "color": Color("67b7dc") },
	"storm": { "name": "Storm", "color": Color("ffe066") },
	"earth": { "name": "Earth", "color": Color("b57a4a") },
	"life": { "name": "Life", "color": Color("6da34d") },
	"void": { "name": "Void", "color": Color("c77dff") },
}

const ELEMENT_ORDER: Array[String] = ["fire", "frost", "storm", "earth", "life", "void"]

const FORMS: Dictionary = {
	"bolt": { "name": "Bolt", "base_mana": 14.0, "range": 108.0, "radius": 14.0, "cooldown": 2.2 },
	"nova": { "name": "Nova", "base_mana": 24.0, "range": 84.0, "radius": 44.0, "cooldown": 4.2 },
	"ward": { "name": "Ward", "base_mana": 18.0, "range": 72.0, "radius": 38.0, "cooldown": 5.0 },
	"summon": { "name": "Summon", "base_mana": 30.0, "range": 56.0, "radius": 24.0, "cooldown": 8.0 },
	"curse": { "name": "Curse", "base_mana": 20.0, "range": 96.0, "radius": 32.0, "cooldown": 4.5 },
	"blink": { "name": "Blink", "base_mana": 16.0, "range": 96.0, "radius": 24.0, "cooldown": 5.5 },
}

const FORM_ORDER: Array[String] = ["bolt", "nova", "ward", "summon", "curse", "blink"]

const QUIRKS: Dictionary = {
	"": { "name": "", "power_mod": 0, "stability_mod": 5 },
	"chaining": { "name": "Chaining", "power_mod": 6, "stability_mod": -6 },
	"lingering": { "name": "Lingering", "power_mod": 4, "stability_mod": -4 },
	"vampiric": { "name": "Vampiric", "power_mod": 5, "stability_mod": -8 },
	"volatile": { "name": "Volatile", "power_mod": 16, "stability_mod": -18 },
	"echoing": { "name": "Echoing", "power_mod": 8, "stability_mod": -10 },
}

const QUIRK_ORDER: Array[String] = ["", "chaining", "lingering", "vampiric", "volatile", "echoing"]

const CANTRIPS: Dictionary = {
	"spark": {
		"id": "cantrip_spark",
		"name": "Spark",
		"element": "fire",
		"form": "bolt",
		"quirk": "",
		"power": 24,
		"stability": 92,
		"mana_cost": 8.0,
		"cooldown": 2.0,
		"wild_surge_chance": 0.0,
		"is_cantrip": true,
		"is_legendary": false,
		"combo_key": "cantrip:spark",
	},
	"mend_cantrip": {
		"id": "cantrip_mend",
		"name": "Mend",
		"element": "life",
		"form": "ward",
		"quirk": "",
		"power": 22,
		"stability": 95,
		"mana_cost": 9.0,
		"cooldown": 3.0,
		"wild_surge_chance": 0.0,
		"is_cantrip": true,
		"is_legendary": false,
		"combo_key": "cantrip:mend",
	},
	"gust": {
		"id": "cantrip_gust",
		"name": "Gust",
		"element": "storm",
		"form": "nova",
		"quirk": "",
		"power": 20,
		"stability": 90,
		"mana_cost": 8.0,
		"cooldown": 2.6,
		"wild_surge_chance": 0.0,
		"is_cantrip": true,
		"is_legendary": false,
		"combo_key": "cantrip:gust",
	},
	"glimmer": {
		"id": "cantrip_glimmer",
		"name": "Glimmer",
		"element": "void",
		"form": "bolt",
		"quirk": "",
		"power": 22,
		"stability": 92,
		"mana_cost": 8.0,
		"cooldown": 2.2,
		"wild_surge_chance": 0.0,
		"is_cantrip": true,
		"is_legendary": false,
		"combo_key": "cantrip:glimmer",
	},
	"stoneskin": {
		"id": "cantrip_stoneskin",
		"name": "Stoneskin",
		"element": "earth",
		"form": "ward",
		"quirk": "",
		"power": 24,
		"stability": 94,
		"mana_cost": 10.0,
		"cooldown": 3.5,
		"wild_surge_chance": 0.0,
		"is_cantrip": true,
		"is_legendary": false,
		"combo_key": "cantrip:stoneskin",
	},
}

const CANTRIP_ORDER: Array[String] = ["spark", "mend_cantrip", "gust", "glimmer", "stoneskin"]

const LEGENDARY_SPELLS: Dictionary = {
	"meteor_swarm": {
		"id": "legendary_meteor_swarm",
		"name": "Meteor Swarm",
		"element": "fire",
		"form": "nova",
		"quirk": "lingering",
		"power": 96,
		"stability": 88,
		"mana_cost": 42.0,
		"cooldown": 10.0,
		"wild_surge_chance": 0.0,
		"is_cantrip": false,
		"is_legendary": true,
		"combo_key": "legendary:meteor_swarm",
	},
	"time_stop": {
		"id": "legendary_time_stop",
		"name": "Time Stop",
		"element": "void",
		"form": "curse",
		"quirk": "lingering",
		"power": 92,
		"stability": 90,
		"mana_cost": 40.0,
		"cooldown": 12.0,
		"wild_surge_chance": 0.0,
		"is_cantrip": false,
		"is_legendary": true,
		"combo_key": "legendary:time_stop",
	},
	"mass_blink": {
		"id": "legendary_mass_blink",
		"name": "Mass Blink",
		"element": "storm",
		"form": "blink",
		"quirk": "echoing",
		"power": 90,
		"stability": 92,
		"mana_cost": 35.0,
		"cooldown": 9.0,
		"wild_surge_chance": 0.0,
		"is_cantrip": false,
		"is_legendary": true,
		"combo_key": "legendary:mass_blink",
	},
}

static var _next_spell_seq: int = 1


static func roll_birth_affinity(
	rng: RandomNumberGenerator,
	parent_a_innate: float = -1.0,
	parent_b_innate: float = -1.0,
	arcanum_bonus: float = 0.0,
	smog_penalty: float = 0.0
) -> float:
	# Skewed low so most citizens are mundane and a minority cross the 60 threshold naturally.
	var base_roll: float = pow(rng.randf(), 1.65) * 85.0
	var innate: float = base_roll
	if parent_a_innate >= 0.0 and parent_b_innate >= 0.0:
		var parent_avg: float = (parent_a_innate + parent_b_innate) * 0.5
		innate = parent_avg * 0.25 + base_roll * 0.75
	elif parent_a_innate >= 0.0:
		innate = parent_a_innate * 0.25 + base_roll * 0.75

	if rng.randf() < PRODIGY_CHANCE:
		innate += PRODIGY_BONUS

	innate += arcanum_bonus - smog_penalty
	return clampf(innate, 0.0, 100.0)


static func compute_max_mana(effective_affinity: float) -> float:
	if effective_affinity < AFFINITY_THRESHOLD:
		return 0.0
	return roundf(35.0 + (effective_affinity - AFFINITY_THRESHOLD) * 1.5)


static func compute_mana_regen(effective_affinity: float) -> float:
	if effective_affinity < AFFINITY_THRESHOLD:
		return 0.0
	return 2.5 + (effective_affinity - AFFINITY_THRESHOLD) * 0.08


static func roll_random_cantrip(rng: RandomNumberGenerator) -> Dictionary:
	var key: String = CANTRIP_ORDER[rng.randi() % CANTRIP_ORDER.size()]
	var base: Dictionary = CANTRIPS[key]
	return base.duplicate(true)


static func get_legendary_spell(legendary_id: String) -> Dictionary:
	var base: Dictionary = LEGENDARY_SPELLS.get(legendary_id, {})
	if base.is_empty():
		return {}
	return base.duplicate(true)


static func compose_offline_name(element_id: String, form_id: String, quirk_id: String) -> String:
	var el_def: Dictionary = ELEMENTS.get(element_id, {})
	var fm_def: Dictionary = FORMS.get(form_id, {})
	var qk_def: Dictionary = QUIRKS.get(quirk_id, {})
	var el_name: String = str(el_def.get("name", element_id.capitalize()))
	var fm_name: String = str(fm_def.get("name", form_id.capitalize()))
	var qk_name: String = str(qk_def.get("name", ""))
	if qk_name.is_empty():
		return "%s %s" % [el_name, fm_name]
	return "%s %s %s" % [qk_name, el_name, fm_name]


static func compute_wild_surge_chance(stability: int) -> float:
	# Rare wild surges: 0% at stability >= 75, scaling gently up to ~6% at very low stability.
	if stability >= 75:
		return 0.0
	var instability: float = float(75 - clampi(stability, 10, 75)) / 65.0
	return clampf(0.015 + instability * 0.05, 0.0, 0.07)


static func invent_spell(
	rng: RandomNumberGenerator,
	existing_combo_keys: Dictionary = {},
	stability_bonus: int = 0
) -> Dictionary:
	# Build pool of undiscovered Element x Form combos (lost spells re-enter with no bonus).
	var candidates: Array[Dictionary] = []
	for el in ELEMENT_ORDER:
		for fm in FORM_ORDER:
			var ck: String = "%s:%s" % [el, fm]
			if not existing_combo_keys.has(ck):
				candidates.append({ "element": el, "form": fm, "combo_key": ck })

	var chosen_el: String = ELEMENT_ORDER[rng.randi() % ELEMENT_ORDER.size()]
	var chosen_fm: String = FORM_ORDER[rng.randi() % FORM_ORDER.size()]
	var combo_key: String = "%s:%s" % [chosen_el, chosen_fm]
	if not candidates.is_empty():
		var pick: Dictionary = candidates[rng.randi() % candidates.size()]
		chosen_el = str(pick["element"])
		chosen_fm = str(pick["form"])
		combo_key = str(pick["combo_key"])

	# ~55% chance to roll a quirk, ~45% pure Element + Form
	var chosen_qk: String = ""
	if rng.randf() < 0.55:
		var non_empty_idx: int = 1 + (rng.randi() % (QUIRK_ORDER.size() - 1))
		chosen_qk = QUIRK_ORDER[non_empty_idx]

	var qk_def: Dictionary = QUIRKS[chosen_qk]
	var fm_def: Dictionary = FORMS[chosen_fm]

	var raw_power: int = rng.randi_range(40, 88) + int(qk_def["power_mod"])
	var raw_stability: int = rng.randi_range(35, 85) + int(qk_def["stability_mod"]) + stability_bonus
	var power: int = clampi(raw_power, 25, 100)
	var stability: int = clampi(raw_stability, 15, 100)

	var mana_cost: float = roundf(float(fm_def["base_mana"]) * (0.75 + float(power) / 140.0))
	var spell_id: String = "spell_%d_%s_%s" % [_next_spell_seq, chosen_el, chosen_fm]
	_next_spell_seq += 1

	return {
		"id": spell_id,
		"name": compose_offline_name(chosen_el, chosen_fm, chosen_qk),
		"element": chosen_el,
		"form": chosen_fm,
		"quirk": chosen_qk,
		"combo_key": combo_key,
		"power": power,
		"stability": stability,
		"mana_cost": mana_cost,
		"cooldown": float(fm_def["cooldown"]),
		"range": float(fm_def["range"]),
		"radius": float(fm_def["radius"]),
		"wild_surge_chance": compute_wild_surge_chance(stability),
		"is_cantrip": false,
		"is_legendary": false,
	}
