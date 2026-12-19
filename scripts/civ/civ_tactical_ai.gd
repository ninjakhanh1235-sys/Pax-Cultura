class_name CivTacticalAI
extends RefCounted

## Tier 2 Deterministic Tactical Controller (runs at 1 Hz per rival civilization).
## Translates the active StrategicDirective into workforce ratios, spatial building
## placement (including landmark-aware Obelisks/Shrines), hybrid progression unlocks,
## specialist recruitment/summoning, miracles, and raid squads.

var civ: Civilization
var world_map: WorldMap
var place_building_callable: Callable
var cast_spell_callable: Callable
var cast_miracle_callable: Callable
var active_directive: Dictionary = {}
var directive_source: String = "offline"
var external_directive_ttl: float = 0.0

var _tick_count: int = 0
var _placed_count: int = 0


func setup(p_civ: Civilization, p_world: WorldMap, p_place_callable: Callable, p_spell_callable: Callable = Callable(), p_miracle_callable: Callable = Callable()) -> void:
	civ = p_civ
	world_map = p_world
	place_building_callable = p_place_callable
	cast_spell_callable = p_spell_callable
	cast_miracle_callable = p_miracle_callable
	active_directive = {}
	directive_source = "offline"
	external_directive_ttl = 0.0
	_tick_count = 0
	_placed_count = 0


func apply_directive(directive: Dictionary, p_source: String = "offline") -> void:
	if directive.is_empty():
		return
	active_directive = directive
	directive_source = p_source
	if p_source == "gemini":
		external_directive_ttl = 65.0
	var wf: Dictionary = directive.get("workforce_focus", {})
	if not wf.is_empty():
		var cleaned: Dictionary = {}
		var total: float = 0.0
		for k_var in ["food", "wood", "stone", "ore", "mana", "devotion"]:
			var k: String = str(k_var)
			var val: float = maxf(0.0, float(wf.get(k, 0.0)))
			if k == "food":
				val = maxf(0.15, val)
			elif k == "wood":
				val = maxf(0.10, val)
			if val > 0.0:
				cleaned[k] = val
				total += val
		if total > 0.0:
			for k_var in cleaned.keys():
				var k: String = str(k_var)
				cleaned[k] = float(cleaned[k]) / total
			civ.workforce_weights = cleaned

	if directive.has("target_military_ratio"):
		civ.target_military_ratio = clampf(float(directive["target_military_ratio"]), 0.15, 0.55)


func tick_tactical(all_civs: Array) -> void:
	if civ == null or not civ.is_alive() or world_map == null:
		return

	if external_directive_ttl > 0.0:
		external_directive_ttl = maxf(0.0, external_directive_ttl - 1.0)

	if active_directive.is_empty() or (external_directive_ttl <= 0.0 and (_tick_count % 10 == 0 or civ.under_attack_timer > 12.5)):
		var dir: Dictionary = OfflineHeuristicPlanner.generate_directive(civ, all_civs)
		apply_directive(dir, "offline")
	_tick_count += 1

	_tick_progression_and_specialists()
	_tick_building_placement()
	_tick_military_orders(all_civs)


func get_buildings_placed_count() -> int:
	return _placed_count


func _tick_progression_and_specialists() -> void:
	# 1a. Organic Eureka research project selection (pick 1 idea from permanent backlog)
	if civ.active_research_id.is_empty() and not civ.discovered_ideas.is_empty():
		var prio_tech: String = str(active_directive.get("priority_tech", ""))
		if not prio_tech.is_empty() and civ.discovered_ideas.has(prio_tech):
			civ.set_active_research(prio_tech)
		else:
			var best_tid: String = ""
			var best_work: float = INF
			for tid_var in civ.discovered_ideas.keys():
				var tid: String = str(tid_var)
				var w: float = EraCatalog.get_research_work_required(tid, 1.0)
				if w < best_work:
					best_work = w
					best_tid = tid
			if not best_tid.is_empty():
				civ.set_active_research(best_tid)

	# 1b. Legacy hybrid node unlock (for Phase 3-5 compatibility)
	var prio_unlock: String = str(active_directive.get("priority_unlock", ""))
	if not prio_unlock.is_empty() and civ.try_unlock_node(prio_unlock):
		pass
	else:
		var plan: Array = active_directive.get("unlock_plan", [])
		for n_var in plan:
			var n_id: String = str(n_var)
			if civ.try_unlock_node(n_id):
				break

	# 2a. Phase 6C Direct Faith Miracle casting
	if cast_miracle_callable.is_valid() and civ.get_holy_tier() > 0:
		var in_fight: bool = civ.under_attack_timer > 0.0 or civ.raid_active
		var b_pos: Vector2 = civ.last_attack_pos if civ.under_attack_timer > 0.0 else civ.raid_target_pos
		if in_fight:
			if civ.can_cast_miracle("radiant_avatar") and civ.count_role("radiant_avatar") < 1:
				cast_miracle_callable.call(civ, "radiant_avatar", civ.get_drop_off_world_pos())
			elif civ.can_cast_miracle("divine_judgment"):
				cast_miracle_callable.call(civ, "divine_judgment", b_pos)
			elif civ.can_cast_miracle("divine_smite"):
				cast_miracle_callable.call(civ, "divine_smite", b_pos)
			elif civ.can_cast_miracle("inspire"):
				cast_miracle_callable.call(civ, "inspire", civ.get_drop_off_world_pos())
		elif civ.can_cast_miracle("bountiful_harvest") and int(civ.stockpiles.get("food", 0)) < 40:
			cast_miracle_callable.call(civ, "bountiful_harvest", civ.get_drop_off_world_pos())

	# 2b. Legacy Fertility Blessing & combat spells
	if civ.can_cast_fertility_blessing():
		civ.cast_fertility_blessing(world_map)
	if cast_spell_callable.is_valid():
		var in_combat: bool = civ.under_attack_timer > 0.0 or civ.raid_active
		var battle_pos: Vector2 = civ.last_attack_pos if civ.under_attack_timer > 0.0 else civ.raid_target_pos
		if in_combat:
			if civ.can_cast_spell("radiant_avatar") and civ.count_role("radiant_avatar") < 1:
				cast_spell_callable.call(civ, "radiant_avatar", civ.get_drop_off_world_pos(), [])
			elif civ.can_cast_spell("meteor_strike"):
				cast_spell_callable.call(civ, "meteor_strike", battle_pos, [])
			elif civ.can_cast_spell("divine_smite"):
				cast_spell_callable.call(civ, "divine_smite", battle_pos, [])
			elif civ.can_cast_spell("sanctuary_ward") and civ.under_attack_timer > 0.0:
				cast_spell_callable.call(civ, "sanctuary_ward", civ.last_attack_pos, [])

	# 3. Recruit/Summon unlocked specialists up to balanced caps
	if civ.count_role("stone_golem") < 2 and civ.can_recruit_specialist("stone_golem"):
		civ.try_recruit_specialist("stone_golem", false)
	elif civ.count_role("pyromancer") < 2 and civ.can_recruit_specialist("pyromancer"):
		civ.try_recruit_specialist("pyromancer", false)
	elif civ.count_role("priest") < 2 and civ.can_recruit_specialist("priest"):
		civ.try_recruit_specialist("priest", false)
	elif civ.count_role("templar") < 3 and civ.can_recruit_specialist("templar"):
		civ.try_recruit_specialist("templar", false)


func _tick_building_placement() -> void:
	if not place_building_callable.is_valid():
		return
	if civ.count_unfinished_blueprints() >= 1:
		return

	# AI sells surplus stock above 70% cap to generate Gold for construction
	for rk in ["wood", "stone", "ore", "oil"]:
		var have: int = int(civ.stockpiles.get(rk, 0))
		var cap: int = civ.get_resource_cap(rk)
		if cap > 0 and have >= int(float(cap) * 0.75):
			civ.sell_resource(rk, 10)

	var prio_list: Array = active_directive.get("priority_buildings", ["house", "school", "farm", "library", "lumber_camp", "watchtower", "barracks"])
	var chosen_id: String = ""

	if civ.citizens.size() >= civ.pop_cap - 1 and civ.count_buildings("house", true) < 4:
		var house_def: Dictionary = BuildingCatalog.get_def("house")
		if civ.can_afford(house_def["cost"]):
			chosen_id = "house"

	if chosen_id.is_empty():
		for b_var in prio_list:
			var b_id: String = str(b_var)
			if not BuildingCatalog.has_building(b_id):
				continue
			if not civ.is_building_unlocked(b_id):
				continue
			if not _needs_more_of(b_id):
				continue
			var cand_def: Dictionary = BuildingCatalog.get_def(b_id)
			var cost: Dictionary = cand_def["cost"]
			if civ.can_afford(cost):
				chosen_id = b_id
				break

	if chosen_id.is_empty():
		return

	var def: Dictionary = BuildingCatalog.get_def(chosen_id)
	var fp: Vector2i = def["size"]
	var cell: Vector2i = _find_best_build_cell(chosen_id, fp)
	if cell.x >= 0:
		var built: Node2D = place_building_callable.call(civ, chosen_id, cell, false)
		if built != null:
			_placed_count += 1


func _needs_more_of(b_id: String) -> bool:
	var existing: int = civ.count_buildings(b_id, true)
	match b_id:
		"house":
			return existing < 4 and civ.pop_cap < civ.max_pop_limit
		"farm":
			return existing < 2
		"lumber_camp", "barracks", "school", "library", "arcane_obelisk", "magic_school", "wayshrine", "temple", "cathedral", "grand_basilica", "forge", "castle_keep", "factory", "rail_depot", "power_plant", "hospital", "fusion_core", "mech_bay":
			return existing < 1
		"watchtower":
			return existing < 2
		"stone_wall", "palisade":
			return existing < 3
		_:
			return false


func _find_best_build_cell(b_id: String, footprint: Vector2i) -> Vector2i:
	var home: Vector2i = civ.home_cell
	var map_center := Vector2(float(world_map.map_width) * 0.5, float(world_map.map_height) * 0.5)
	var best_cell := Vector2i(-1, -1)
	var best_score: float = -99999.0

	var landmark_cell: Vector2i = Vector2i(-1, -1)
	if b_id == "lumber_camp":
		landmark_cell = world_map.find_nearest_resource(home, "wood", 18, {})
	elif b_id == "arcane_obelisk":
		landmark_cell = world_map.find_nearest_resource(home, "mana", 16, {})
	elif b_id == "wayshrine":
		landmark_cell = world_map.find_nearest_resource(home, "devotion", 16, {})

	for dy in range(-9, 10):
		for dx in range(-9, 10):
			var dist_home: float = sqrt(float(dx * dx + dy * dy))
			if dist_home < 3.0 or dist_home > 9.5:
				continue
			var cand := home + Vector2i(dx, dy)
			if not world_map.can_place_building(cand, footprint):
				continue

			var score: float = 20.0 - absf(dist_home - 5.2) * 2.2
			if world_map.has_resource(cand):
				score -= 6.0

			if b_id == "watchtower" or b_id == "stone_wall":
				var d_center: float = Vector2(float(cand.x), float(cand.y)).distance_to(map_center)
				score += (60.0 - d_center) * 0.35
			elif (b_id == "lumber_camp" or b_id == "arcane_obelisk" or b_id == "wayshrine") and landmark_cell.x >= 0:
				score += maxf(0.0, 14.0 - cand.distance_to(landmark_cell)) * 2.0
			elif b_id == "farm":
				if world_map.get_terrain(cand) == WorldMap.TerrainType.FERTILE_SOIL:
					score += 8.0

			if score > best_score:
				best_score = score
				best_cell = cand

	return best_cell


func _tick_military_orders(all_civs: Array) -> void:
	var mil_order: Dictionary = active_directive.get("military_order", {})
	var action: String = str(mil_order.get("action", "defend_borders"))
	var target_id: String = str(mil_order.get("target_id", ""))

	if action == "raid_target" and civ.count_military() >= 3 and civ.under_attack_timer <= 0.0:
		var target_civ: Civilization = _find_civ_by_id(target_id, all_civs)
		if target_civ != null and target_civ.is_alive():
			civ.raid_active = true
			civ.raid_target_pos = target_civ.get_drop_off_world_pos()
			return

	civ.raid_active = false


func _find_civ_by_id(id: String, all_civs: Array) -> Civilization:
	for c_var in all_civs:
		var c: Civilization = c_var
		if c != null and c.civ_id == id:
			return c
	return null
