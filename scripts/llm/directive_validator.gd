class_name DirectiveValidator
extends RefCounted

## Parses, clamps, normalizes, and cross-checks Gemini batched StrategicDirective JSON
## against canonical BuildingCatalog and ProgressionCatalog registries, falling back
## gracefully via OfflineHeuristicPlanner for any missing or invalid rival entries.

const VALID_STRATEGIES: Array[String] = [
	"expand", "turtle", "tech_rush", "arcane_ascension", "holy_crusade", "total_war"
]
const VALID_PATH_FOCUSES: Array[String] = ["tech", "faith", "magic", "hybrid"]
const VALID_STANCES: Array[String] = ["peaceful", "wary", "hostile", "allied"]
const VALID_MIL_ACTIONS: Array[String] = ["defend_borders", "raid_target", "capture_feature", "rally_home"]
const FALLBACK_BUILDINGS: Array[String] = ["house", "farm", "library", "watchtower", "barracks"]


static func parse_and_validate_batch(raw_text: String, rival_civs: Array, all_civs: Array) -> Dictionary:
	var errors: Array[String] = []
	var result_map: Dictionary = {}

	var civ_by_id: Dictionary = {}
	for r_var in rival_civs:
		var c: Civilization = r_var
		if c != null and c.is_alive():
			civ_by_id[c.civ_id] = c

	var cleaned_text: String = _strip_markdown_fences(raw_text)
	var parsed: Variant = JSON.parse_string(cleaned_text)
	var raw_items: Array = []

	if parsed is Dictionary:
		var p_dict: Dictionary = parsed
		if p_dict.has("directives") and p_dict["directives"] is Array:
			raw_items = p_dict["directives"]
		elif p_dict.has("civ_id"):
			raw_items = [p_dict]
		else:
			errors.append("JSON missing 'directives' array")
	elif parsed is Array:
		raw_items = parsed
	else:
		errors.append("Invalid JSON payload from LLM")

	var gemini_count: int = 0
	for item_var in raw_items:
		if not (item_var is Dictionary):
			continue
		var item: Dictionary = item_var
		var c_id: String = str(item.get("civ_id", "")).strip_edges()
		if not civ_by_id.has(c_id):
			continue
		var civ: Civilization = civ_by_id[c_id]
		var sanitized: Dictionary = _sanitize_single_directive(item, civ, all_civs)
		sanitized["source"] = "gemini"
		result_map[c_id] = sanitized
		gemini_count += 1

	# Fill any living rival civ omitted by the model using OfflineHeuristicPlanner
	for c_id_var in civ_by_id.keys():
		var c_id: String = str(c_id_var)
		if not result_map.has(c_id):
			var civ: Civilization = civ_by_id[c_id]
			var fb: Dictionary = OfflineHeuristicPlanner.generate_directive(civ, all_civs)
			fb["source"] = "offline_fallback"
			result_map[c_id] = fb

	return {
		"ok": gemini_count > 0,
		"gemini_count": gemini_count,
		"directives_by_civ": result_map,
		"errors": errors,
	}


static func _sanitize_single_directive(raw: Dictionary, civ: Civilization, all_civs: Array) -> Dictionary:
	var fallback: Dictionary = OfflineHeuristicPlanner.generate_directive(civ, all_civs)

	# 1. Strategy & Phase 6 path_focus
	var strategy: String = str(raw.get("grand_strategy", "")).to_lower().strip_edges()
	if not VALID_STRATEGIES.has(strategy):
		strategy = str(fallback.get("grand_strategy", "expand"))

	var path_focus: String = str(raw.get("path_focus", "")).to_lower().strip_edges()
	if not VALID_PATH_FOCUSES.has(path_focus):
		path_focus = str(fallback.get("path_focus", "hybrid"))

	# 2. Thought
	var thought: String = str(raw.get("thought", "")).strip_edges()
	if thought.is_empty():
		thought = str(fallback.get("thought", "Consolidating settlement."))
	elif thought.length() > 180:
		thought = thought.substr(0, 177) + "..."

	# 3. Workforce focus (clamp >= 0, enforce food survival floor, normalize to sum 1.0)
	var raw_wf_var: Variant = raw.get("workforce_focus", {})
	var raw_wf: Dictionary = raw_wf_var if raw_wf_var is Dictionary else {}
	var wf: Dictionary = _normalize_workforce(raw_wf, civ)

	# 4a. Phase 6B priority_tech (strip cost suffix, validate against EraCatalog & current era)
	var raw_tech: String = str(raw.get("priority_tech", "")).strip_edges()
	var t_paren: int = raw_tech.find("(")
	if t_paren > 0:
		raw_tech = raw_tech.substr(0, t_paren).strip_edges()
	var valid_tech: String = ""
	if EraCatalog.has_tech(raw_tech) and not civ.has_tech(raw_tech):
		var tdef: Dictionary = EraCatalog.get_tech_def(raw_tech)
		if EraCatalog.get_era_index(str(tdef["era"])) <= EraCatalog.get_era_index(civ.current_era):
			valid_tech = raw_tech
	if valid_tech.is_empty():
		valid_tech = str(fallback.get("priority_tech", ""))

	# 4b. Priority unlock (strip accidental "(15K)" cost suffix if LLM echoed available_unlocks format)
	var raw_unlock: String = str(raw.get("priority_unlock", "")).strip_edges()
	var paren_idx: int = raw_unlock.find("(")
	if paren_idx > 0:
		raw_unlock = raw_unlock.substr(0, paren_idx).strip_edges()
	var valid_unlock: String = ""
	if ProgressionCatalog.has_node(raw_unlock) \
		and not civ.has_unlock(raw_unlock) \
		and ProgressionCatalog.is_prereq_met(raw_unlock, civ.unlocked_nodes):
		valid_unlock = raw_unlock
	else:
		valid_unlock = _pick_first_valid_unlock(civ, str(fallback.get("priority_unlock", "")))

	# 5. Priority buildings (filter against BuildingCatalog, never allow town_hall)
	var valid_buildings: Array[String] = []
	var raw_b_var: Variant = raw.get("priority_buildings", [])
	if raw_b_var is Array:
		for b_var in raw_b_var:
			var b_id: String = str(b_var).to_lower().strip_edges()
			if b_id != "town_hall" and BuildingCatalog.has_building(b_id) and not valid_buildings.has(b_id):
				valid_buildings.append(b_id)
	for fb_b in FALLBACK_BUILDINGS:
		if not valid_buildings.has(fb_b):
			valid_buildings.append(fb_b)

	# 6. Diplomacy (supports both object {"target_civ_id", "stance", "proclamation"} and array of objects)
	var dip_dict: Dictionary = {}
	var raw_dip: Variant = raw.get("diplomacy", {})
	if raw_dip is Dictionary:
		dip_dict = raw_dip
	elif raw_dip is Array and not raw_dip.is_empty() and raw_dip[0] is Dictionary:
		dip_dict = raw_dip[0]

	var stance: String = str(dip_dict.get("stance", "wary")).to_lower().strip_edges()
	if not VALID_STANCES.has(stance):
		stance = "wary"
	var dip_target: String = str(dip_dict.get("target_civ_id", "player")).strip_edges()
	if dip_target.is_empty():
		dip_target = "player"
	var proclamation: String = str(dip_dict.get("proclamation", "")).strip_edges()
	if proclamation.length() > 140:
		proclamation = proclamation.substr(0, 137) + "..."

	# 7. Military order & target_military_ratio derived from strategy
	var raw_mil_var: Variant = raw.get("military_order", {})
	var raw_mil: Dictionary = raw_mil_var if raw_mil_var is Dictionary else {}
	var mil_action: String = str(raw_mil.get("action", "defend_borders")).to_lower().strip_edges()
	if not VALID_MIL_ACTIONS.has(mil_action):
		mil_action = "defend_borders"
	var mil_target: String = str(raw_mil.get("target_id", "")).strip_edges()
	if mil_action == "raid_target" and not _is_valid_other_civ(mil_target, civ, all_civs):
		var fb_mil: Dictionary = fallback.get("military_order", {})
		mil_target = str(fb_mil.get("target_id", "player"))

	var mil_ratio: float = 0.30
	match strategy:
		"total_war", "holy_crusade":
			mil_ratio = 0.44
		"expand", "tech_rush":
			mil_ratio = 0.24
		"arcane_ascension", "turtle":
			mil_ratio = 0.32

	return {
		"civ_id": civ.civ_id,
		"thought": thought,
		"grand_strategy": strategy,
		"path_focus": path_focus,
		"workforce_focus": wf,
		"priority_tech": valid_tech,
		"priority_unlock": valid_unlock,
		"unlock_plan": fallback.get("unlock_plan", []),
		"priority_buildings": valid_buildings,
		"target_military_ratio": mil_ratio,
		"diplomacy": {
			"target_civ_id": dip_target,
			"stance": stance,
			"proclamation": proclamation,
		},
		"military_order": {
			"action": mil_action,
			"target_id": mil_target,
		},
	}


static func _normalize_workforce(raw_wf: Dictionary, civ: Civilization) -> Dictionary:
	var keys: Array[String] = ["food", "wood", "stone", "ore", "mana", "devotion"]
	var weights: Dictionary = {}
	var total: float = 0.0
	for k in keys:
		var v: float = maxf(0.0, float(raw_wf.get(k, 0.0)))
		weights[k] = v
		total += v

	if total <= 0.001:
		weights = { "food": 0.40, "wood": 0.35, "stone": 0.25, "ore": 0.0, "mana": 0.0, "devotion": 0.0 }
		total = 1.0

	# Normalize first
	for k in keys:
		weights[k] = float(weights[k]) / total

	# Enforce survival floor on food during famine
	var starving: bool = int(civ.stockpiles.get("food", 0)) < maxi(12, civ.citizens.size() * 4)
	var min_food: float = 0.35 if starving else 0.15
	if float(weights["food"]) < min_food:
		weights["food"] = min_food
	if float(weights["wood"]) < 0.10:
		weights["wood"] = 0.10

	var final_sum: float = 0.0
	for k in keys:
		final_sum += float(weights[k])
	for k in keys:
		weights[k] = float(weights[k]) / final_sum
	return weights


static func _pick_first_valid_unlock(civ: Civilization, preferred: String) -> String:
	if not preferred.is_empty() and ProgressionCatalog.has_node(preferred) \
		and not civ.has_unlock(preferred) and ProgressionCatalog.is_prereq_met(preferred, civ.unlocked_nodes):
		return preferred
	for n_var in ProgressionCatalog.NODES.keys():
		var n_id: String = str(n_var)
		if not civ.has_unlock(n_id) and ProgressionCatalog.is_prereq_met(n_id, civ.unlocked_nodes):
			return n_id
	return ""


static func _is_valid_other_civ(target_id: String, self_civ: Civilization, all_civs: Array) -> bool:
	if target_id.is_empty() or target_id == self_civ.civ_id:
		return false
	for c_var in all_civs:
		var c: Civilization = c_var
		if c != null and c.civ_id == target_id and c.is_alive():
			return true
	return false


static func _strip_markdown_fences(txt: String) -> String:
	var s: String = txt.strip_edges()
	if s.begins_with("```"):
		var first_nl: int = s.find("\n")
		if first_nl >= 0:
			s = s.substr(first_nl + 1)
		if s.ends_with("```"):
			s = s.substr(0, s.length() - 3)
	return s.strip_edges()
