class_name ProgressionCatalog
extends RefCounted

## Canonical Open-Hybrid Tech, Arcane Magic, and Divine Faith progression catalog
## plus emergent cross-branch synergies for Pax Cultura Phase 3+.

const NODES: Dictionary = {
	# --- TECH BRANCH (Knowledge) ---
	"agriculture": {
		"name": "Agriculture",
		"branch": "tech",
		"tier": 1,
		"currency": "knowledge",
		"cost": 15,
		"requires_any": [],
		"summary": "Farms +2 Food, +1 foraging yield",
	},
	"masonry": {
		"name": "Masonry",
		"branch": "tech",
		"tier": 1,
		"currency": "knowledge",
		"cost": 20,
		"requires_any": [],
		"summary": "Unlocks Stone Wall, +25% building HP",
	},
	"woodworking": {
		"name": "Woodworking",
		"branch": "tech",
		"tier": 1,
		"currency": "knowledge",
		"cost": 18,
		"requires_any": [],
		"summary": "Lumber +1 Wood, Archers +20% dmg",
	},
	"metallurgy": {
		"name": "Metallurgy",
		"branch": "tech",
		"tier": 2,
		"currency": "knowledge",
		"cost": 35,
		"requires_any": ["agriculture", "masonry", "woodworking"],
		"summary": "Unlocks Forge & Swordsmen, +1 harvest",
	},
	"engineering": {
		"name": "Engineering",
		"branch": "tech",
		"tier": 2,
		"currency": "knowledge",
		"cost": 40,
		"requires_any": ["masonry", "woodworking"],
		"summary": "+20% move speed, +25% Tower range",
	},
	"alchemy": {
		"name": "Alchemy",
		"branch": "tech",
		"tier": 3,
		"currency": "knowledge",
		"cost": 70,
		"requires_any": ["metallurgy", "engineering"],
		"summary": "Explosive Tower bolts & +50% mining",
	},

	# --- ARCANE MAGIC BRANCH (Mana) ---
	"leyline_attunement": {
		"name": "Leyline Attunement",
		"branch": "magic",
		"tier": 1,
		"currency": "mana",
		"cost": 12,
		"requires_any": [],
		"summary": "Obelisks +1 Mana, faster crystal harvest",
	},
	"pyromancy": {
		"name": "Pyromancy",
		"branch": "magic",
		"tier": 1,
		"currency": "mana",
		"cost": 22,
		"requires_any": [],
		"summary": "Recruit Pyromancers (AoE firebolts)",
	},
	"geomancy": {
		"name": "Geomancy",
		"branch": "magic",
		"tier": 2,
		"currency": "mana",
		"cost": 38,
		"requires_any": ["leyline_attunement", "pyromancy"],
		"summary": "Summon Stone Golems (tank & builder)",
	},
	"arcane_wards": {
		"name": "Arcane Wards",
		"branch": "magic",
		"tier": 2,
		"currency": "mana",
		"cost": 35,
		"requires_any": ["leyline_attunement"],
		"summary": "Buildings regenerate +3.5 HP/sec",
	},
	"astral_mastery": {
		"name": "Astral Mastery",
		"branch": "magic",
		"tier": 3,
		"currency": "mana",
		"cost": 70,
		"requires_any": ["geomancy", "arcane_wards"],
		"summary": "Pyromancers +40% AoE & damage",
	},

	# --- DIVINE FAITH BRANCH (Devotion) ---
	"shrine_worship": {
		"name": "Shrine Worship",
		"branch": "faith",
		"tier": 1,
		"currency": "devotion",
		"cost": 15,
		"requires_any": [],
		"summary": "Recruit Priests (heal aura), Shrine +1",
	},
	"fertility_blessing": {
		"name": "Fertility Blessing",
		"branch": "faith",
		"tier": 1,
		"currency": "devotion",
		"cost": 20,
		"requires_any": [],
		"summary": "Unlocks Fertility Blessing miracle",
	},
	"zealotry": {
		"name": "Zealotry",
		"branch": "faith",
		"tier": 2,
		"currency": "devotion",
		"cost": 36,
		"requires_any": ["shrine_worship"],
		"summary": "Recruit Templars (Devotion-scaled)",
	},
	"sanctuary": {
		"name": "Sanctuary",
		"branch": "faith",
		"tier": 2,
		"currency": "devotion",
		"cost": 35,
		"requires_any": ["shrine_worship", "fertility_blessing"],
		"summary": "Hall & Shrines heal nearby allies",
	},
	"divine_avatar": {
		"name": "Divine Avatar",
		"branch": "faith",
		"tier": 3,
		"currency": "devotion",
		"cost": 75,
		"requires_any": ["zealotry", "sanctuary"],
		"summary": "Holy units +25% max HP & radiance",
	},
}

const BRANCH_ORDER: Dictionary = {
	"tech": ["agriculture", "masonry", "woodworking", "metallurgy", "engineering", "alchemy"],
	"magic": ["leyline_attunement", "pyromancy", "geomancy", "arcane_wards", "astral_mastery"],
	"faith": ["shrine_worship", "fertility_blessing", "zealotry", "sanctuary", "divine_avatar"],
}

const SYNERGIES: Dictionary = {
	"magitek": {
		"name": "Magitek",
		"requires_all": ["metallurgy", "geomancy"],
		"summary": "Runed Iron Golems (360 HP) & +5 melee dmg",
	},
	"crusader_order": {
		"name": "Crusader Order",
		"requires_all": ["metallurgy", "zealotry"],
		"summary": "Armored Paladins (250 HP, 28 dmg)",
	},
	"mystic_theocracy": {
		"name": "Mystic Theocracy",
		"requires_all": ["leyline_attunement", "shrine_worship"],
		"summary": "Obelisks & Shrines cross-gen + faster miracles",
	},
}


static func get_node_def(node_id: String) -> Dictionary:
	return NODES.get(node_id, {})


static func has_node(node_id: String) -> bool:
	return NODES.has(node_id)


static func get_branch_nodes(branch: String) -> Array[String]:
	var result: Array[String] = []
	var raw: Array = BRANCH_ORDER.get(branch, [])
	for item in raw:
		result.append(str(item))
	return result


static func get_synergy_def(syn_id: String) -> Dictionary:
	return SYNERGIES.get(syn_id, {})


static func is_prereq_met(node_id: String, unlocked: Dictionary) -> bool:
	var def: Dictionary = get_node_def(node_id)
	if def.is_empty():
		return false
	var reqs: Array = def.get("requires_any", [])
	if reqs.is_empty():
		return true
	for r_var in reqs:
		if unlocked.has(str(r_var)):
			return true
	return false


static func can_unlock(node_id: String, unlocked: Dictionary, stockpiles: Dictionary) -> bool:
	if not has_node(node_id) or unlocked.has(node_id):
		return false
	if not is_prereq_met(node_id, unlocked):
		return false
	var def: Dictionary = get_node_def(node_id)
	var curr: String = str(def["currency"])
	var cost: int = int(def["cost"])
	return int(stockpiles.get(curr, 0)) >= cost


static func evaluate_synergies(unlocked: Dictionary) -> Array[String]:
	var active: Array[String] = []
	for syn_var in SYNERGIES.keys():
		var syn_id: String = str(syn_var)
		var def: Dictionary = SYNERGIES[syn_id]
		var reqs: Array = def.get("requires_all", [])
		var all_ok: bool = not reqs.is_empty()
		for r_var in reqs:
			if not unlocked.has(str(r_var)):
				all_ok = false
				break
		if all_ok:
			active.append(syn_id)
	active.sort()
	return active
