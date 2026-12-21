class_name CivTacticalAI
extends RefCounted

## Tier 2 Deterministic Tactical Controller (runs at 1 Hz per rival civilization).
## Features:
## - District-Based City Planner (Residential Quarter, Agricultural Fields, Civic Core,
##   Military/Industrial Front, and Contiguous Front-Line Defensive Walls with Gate Gap).
## - Multi-Phase Progression (active Eureka research, in-place building upgrades,
##   diverse military unit training & specialist recruitment).
## - Coordinated Wave Attack State Machine (Mustering -> Wave Assault -> Retreat & Rebuild Cooldown).

var civ: Civilization
var world_map: WorldMap
var place_building_callable: Callable
var cast_spell_callable: Callable
var cast_miracle_callable: Callable
var upgrade_building_callable: Callable
var active_directive: Dictionary = {}
var directive_source: String = "offline"
var external_directive_ttl: float = 0.0

var _tick_count: int = 0
var _placed_count: int = 0
var _front_dir: Vector2 = Vector2.RIGHT

# Coordinated Wave Attack State Machine
var _wave_active_timer: float = 0.0
var _wave_cooldown_timer: float = 35.0 # No instant start-of-game rushes
var _train_role_cursor: int = 0


func setup(
	p_civ: Civilization,
	p_world: WorldMap,
	p_place_callable: Callable,
	p_spell_callable: Callable = Callable(),
	p_miracle_callable: Callable = Callable(),
	p_upgrade_callable: Callable = Callable()
) -> void:
	civ = p_civ
	world_map = p_world
	place_building_callable = p_place_callable
	cast_spell_callable = p_spell_callable
	cast_miracle_callable = p_miracle_callable
	upgrade_building_callable = p_upgrade_callable
	active_directive = {}
	directive_source = "offline"
	external_directive_ttl = 0.0
	_tick_count = 0
	_placed_count = 0
	_wave_active_timer = 0.0
	_wave_cooldown_timer = 40.0
	_train_role_cursor = 0
	_compute_front_direction()


func _compute_front_direction() -> void:
	if civ == null or world_map == null:
		_front_dir = Vector2.RIGHT
		return
	var map_center := Vector2(float(world_map.map_width) * 0.5, float(world_map.map_height) * 0.5)
	var home_v := Vector2(float(civ.home_cell.x), float(civ.home_cell.y))
	var diff: Vector2 = map_center - home_v
	if diff.length_squared() > 1.0:
		_front_dir = diff.normalized()
	else:
		_front_dir = Vector2.RIGHT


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
				val = maxf(0.18, val)
			elif k == "wood":
				val = maxf(0.12, val)
			if val > 0.0:
				cleaned[k] = val
				total += val
		if total > 0.0:
			for k_var in cleaned.keys():
				var k: String = str(k_var)
				cleaned[k] = float(cleaned[k]) / total
			civ.workforce_weights = cleaned

	if directive.has("target_military_ratio"):
		civ.target_military_ratio = clampf(float(directive["target_military_ratio"]), 0.15, 0.50)


func tick_tactical(all_civs: Array) -> void:
	if civ == null or not civ.is_alive() or world_map == null:
		return

	if external_directive_ttl > 0.0:
		external_directive_ttl = maxf(0.0, external_directive_ttl - 1.0)
	if _wave_cooldown_timer > 0.0:
		_wave_cooldown_timer = maxf(0.0, _wave_cooldown_timer - 1.0)

	if active_directive.is_empty() or (external_directive_ttl <= 0.0 and (_tick_count % 8 == 0 or civ.under_attack_timer > 12.5)):
		var dir: Dictionary = OfflineHeuristicPlanner.generate_directive(civ, all_civs)
		apply_directive(dir, "offline")
	_tick_count += 1

	_tick_progression_and_specialists()
	_tick_building_upgrades()
	_tick_building_placement()
	_tick_unit_training()
	_tick_military_orders(all_civs)


func get_buildings_placed_count() -> int:
	return _placed_count


func _tick_progression_and_specialists() -> void:
	# 1a. Smart Organic Eureka research selection following personality priorities
	if civ.active_research_id.is_empty() and not civ.discovered_ideas.is_empty():
		var chosen_tid: String = ""
		var prio_tech: String = str(active_directive.get("priority_tech", ""))
		if not prio_tech.is_empty() and civ.discovered_ideas.has(prio_tech):
			chosen_tid = prio_tech
		if chosen_tid.is_empty():
			var tech_list: Array = active_directive.get("tech_priorities", [])
			for t_var in tech_list:
				var tid: String = str(t_var)
				if civ.discovered_ideas.has(tid):
					chosen_tid = tid
					break
		if chosen_tid.is_empty():
			var best_work: float = INF
			for tid_var in civ.discovered_ideas.keys():
				var tid: String = str(tid_var)
				var w: float = EraCatalog.get_research_work_required(tid, 1.0)
				if w < best_work:
					best_work = w
					chosen_tid = tid
		if not chosen_tid.is_empty():
			civ.set_active_research(chosen_tid)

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


func _tick_building_upgrades() -> void:
	if _tick_count % 4 != 0 or not upgrade_building_callable.is_valid():
		return
	# Prioritize upgrading Training Grounds -> Barracks first, then Palisades -> Stone Walls
	var palisade_cand: Building = null
	for b_var in civ.buildings:
		if not is_instance_valid(b_var) or not (b_var is Building):
			continue
		var b: Building = b_var
		if not b.can_upgrade_in_place():
			continue
		if b.building_id == "training_grounds":
			upgrade_building_callable.call(b)
			return
		elif b.building_id == "palisade" and palisade_cand == null:
			palisade_cand = b
	if palisade_cand != null:
		upgrade_building_callable.call(palisade_cand)


func _tick_unit_training() -> void:
	# Actively queue diverse Era units at Training Grounds / Barracks / Mech Bay
	if _tick_count % 5 != 0:
		return
	var desired_mil: int = maxi(2, floori(float(civ.citizens.size()) * civ.target_military_ratio))
	if civ.count_military() >= desired_mil:
		return
	# Keep at least 4 workers for economy
	if civ.count_role("worker") <= 4:
		return

	var trainer: Building = null
	for b_var in civ.buildings:
		if not is_instance_valid(b_var) or not (b_var is Building) or not bool(b_var.get("is_constructed")):
			continue
		var bid: String = str(b_var.get("building_id"))
		if bid == "mech_bay" or bid == "barracks" or bid == "training_grounds":
			if (b_var as Building).pending_train_queue.size() < 2:
				trainer = b_var
				if bid != "training_grounds":
					break
	if trainer == null:
		return

	var front_r: String = civ.get_frontline_unit_role()
	var rang_r: String = civ.get_ranged_unit_role()
	if trainer.building_id == "training_grounds":
		if front_r != "clubman" and front_r != "spearman":
			front_r = "spearman" if civ.has_tech("stone_tools") else "clubman"
		if rang_r != "slingshotter" and rang_r != "archer":
			rang_r = "archer" if civ.has_tech("hunting") else "slingshotter"

	var roster: Array[String] = [front_r, rang_r, front_r]
	if civ.has_tech("controlled_fire") and civ.count_role("torchbearer") < 1:
		roster.append("torchbearer")
	if civ.has_tech("burial_rites") and civ.count_role("shaman") < 1:
		roster.append("shaman")
	if civ.has_tech("animal_training") and civ.count_role("horseman") < 2:
		roster.append("horseman")
	if civ.has_tech("chariots_and_wagons") and civ.count_role("chariot") < 2:
		roster.append("chariot")

	var pick_role: String = roster[_train_role_cursor % roster.size()]
	_train_role_cursor += 1
	var g_cost: int = Building.get_unit_gold_cost(pick_role, civ)
	if civ.can_afford({ "gold": g_cost + 20 }): # Keep small Gold buffer for buildings
		trainer.queue_unit_training(pick_role)


func _tick_building_placement() -> void:
	if not place_building_callable.is_valid():
		return
	if civ.count_unfinished_blueprints() >= 1:
		return

	# AI sells surplus stock above 75% cap to generate Gold for construction
	for rk in ["wood", "stone", "ore", "oil"]:
		var have: int = int(civ.stockpiles.get(rk, 0))
		var cap: int = civ.get_resource_cap(rk)
		if cap > 0 and have >= int(float(cap) * 0.75):
			civ.sell_resource(rk, 10)

	var prio_list: Array = active_directive.get("priority_buildings", ["house", "school", "farm", "training_grounds", "library", "lumber_camp", "watchtower", "barracks"])
	var chosen_id: String = ""

	# Always ensure housing headroom before stalling population growth
	if civ.citizens.size() >= civ.pop_cap - 1 and civ.count_buildings("house", true) < 6 and civ.pop_cap < civ.max_pop_limit:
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
	var cell: Vector2i = _find_district_build_cell(chosen_id, fp)
	if cell.x >= 0:
		var built: Node2D = place_building_callable.call(civ, chosen_id, cell, false)
		if built != null:
			_placed_count += 1


func _needs_more_of(b_id: String) -> bool:
	var existing: int = civ.count_buildings(b_id, true)
	var phase: int = int(active_directive.get("phase", 0))
	match b_id:
		"house":
			var target_h: int = 2 if phase == 0 else (4 if phase == 1 else 6)
			return existing < target_h and civ.pop_cap < civ.max_pop_limit
		"farm":
			var target_f: int = 2 if phase <= 1 else 3
			return existing < target_f
		"pasture":
			return existing < (1 if phase <= 1 else 2)
		"training_grounds":
			# Don't build another Training Grounds if we already have Barracks
			return existing < 1 and civ.count_buildings("barracks", true) == 0
		"barracks":
			# Prefer upgrading Training Grounds in-place; only build new Barracks if none exist
			return existing < 1 and civ.count_buildings("training_grounds", true) == 0
		"shed_house":
			return existing < 1
		"lumber_camp", "school", "library", "arcane_obelisk", "magic_school", "wayshrine", "church", "temple", "cathedral", "grand_basilica", "forge", "castle_keep", "factory", "rail_depot", "power_plant", "hospital", "fusion_core", "mech_bay":
			return existing < 1
		"watchtower":
			return existing < (2 if phase <= 1 else 3)
		"palisade":
			# Build a cohesive 5-tile front line (not random isolated posts!)
			return phase >= 1 and (existing + civ.count_buildings("stone_wall", true)) < 5
		"stone_wall":
			return (existing + civ.count_buildings("palisade", true)) < 6
		_:
			return false


func _find_district_build_cell(b_id: String, footprint: Vector2i) -> Vector2i:
	var home: Vector2i = civ.home_cell
	var home_center := Vector2(float(home.x) + 1.0, float(home.y) + 1.0)
	var side_dir := Vector2(-_front_dir.y, _front_dir.x)

	# Special case: Contiguous defensive wall line perpendicular to _front_dir
	if b_id == "palisade" or b_id == "stone_wall":
		return _find_contiguous_wall_cell(home_center, side_dir)

	var landmark_cell: Vector2i = Vector2i(-1, -1)
	if b_id == "lumber_camp":
		landmark_cell = world_map.find_nearest_resource(home, "wood", 18, {})
	elif b_id == "arcane_obelisk":
		landmark_cell = world_map.find_nearest_resource(home, "mana", 16, {})
	elif b_id == "wayshrine":
		landmark_cell = world_map.find_nearest_resource(home, "devotion", 16, {})

	# Collect existing district anchors so buildings cluster organically
	var house_cells: Array[Vector2] = []
	var farm_cells: Array[Vector2] = []
	var tower_cells: Array[Vector2] = []
	for b_var in civ.buildings:
		if not is_instance_valid(b_var):
			continue
		var bid: String = str(b_var.get("building_id"))
		var oc: Vector2i = b_var.get("origin_cell")
		var v := Vector2(float(oc.x), float(oc.y))
		if bid == "house":
			house_cells.append(v)
		elif bid == "farm" or bid == "pasture":
			farm_cells.append(v)
		elif bid == "watchtower":
			tower_cells.append(v)

	var best_cell := Vector2i(-1, -1)
	var best_score: float = -99999.0

	for dy in range(-10, 11):
		for dx in range(-10, 11):
			var cand := home + Vector2i(dx, dy)
			if not world_map.can_place_building(cand, footprint):
				continue
			var cand_center := Vector2(float(cand.x) + float(footprint.x) * 0.5, float(cand.y) + float(footprint.y) * 0.5)
			var rel: Vector2 = cand_center - home_center
			var dist_home: float = rel.length()
			if dist_home < 2.8 or dist_home > 10.5:
				continue

			var fwd_proj: float = rel.dot(_front_dir) # >0 toward frontline, <0 toward safe back
			var side_proj: float = rel.dot(side_dir)
			var score: float = 0.0

			if world_map.has_resource(cand):
				score -= 8.0

			match b_id:
				"house":
					# Residential Quarter: cozy neighborhood on the SAFE back/flank side
					score = 24.0 - absf(dist_home - 4.0) * 3.0
					if fwd_proj < 0.5:
						score += 10.0 # Prefer behind Town Hall
					else:
						score -= fwd_proj * 3.0
					if not house_cells.is_empty():
						var nearest_h: float = 99.0
						for hc in house_cells:
							nearest_h = minf(nearest_h, cand_center.distance_to(hc + Vector2(0.5, 0.5)))
						# Ideal spacing: 2.0-2.6 tiles (leaves a clean 1-tile walking lane, no messy scatter!)
						score += 14.0 - absf(nearest_h - 2.2) * 5.0

				"farm", "pasture":
					# Agricultural District: cluster adjacent fields on fertile/safe flank
					score = 20.0 - absf(dist_home - 5.2) * 2.2
					if b_id == "farm" and world_map.get_terrain(cand) == WorldMap.TerrainType.FERTILE_SOIL:
						score += 14.0
					if fwd_proj < 1.5:
						score += 6.0 # Keep farms off the frontline
					if not farm_cells.is_empty():
						var nearest_f: float = 99.0
						for fc in farm_cells:
							nearest_f = minf(nearest_f, cand_center.distance_to(fc + Vector2(1.0, 1.0)))
						# Adjacent 2x2 fields sit at distance ~2.0-2.8 -> looks like a real farmstead!
						score += 16.0 - absf(nearest_f - 2.3) * 4.0

				"school", "library", "shed_house", "church", "temple", "cathedral", "grand_basilica", "hospital":
					# Civic & Education Core: tight inner ring (3.2-4.8 tiles) flanking Town Hall
					score = 26.0 - absf(dist_home - 3.8) * 3.5
					if absf(side_proj) > 1.5:
						score += 5.0
					if fwd_proj < 1.0:
						score += 4.0

				"training_grounds", "barracks", "forge", "magic_school", "castle_keep", "factory", "mech_bay", "power_plant":
					# Military & Industrial Front: facing the frontline (4.2-6.2 tiles)
					score = 24.0 - absf(dist_home - 5.0) * 2.8
					score += clampf(fwd_proj, -4.0, 6.0) * 2.5

				"watchtower":
					# Defensive Watchtowers: forward perimeter, spaced >= 4.5 tiles apart, High Ground preferred
					score = 22.0 - absf(dist_home - 6.8) * 2.6 + clampf(fwd_proj, -3.0, 7.0) * 3.2
					if world_map.is_high_ground(cand):
						score += 10.0
					for tc in tower_cells:
						var dt: float = cand_center.distance_to(tc + Vector2(0.5, 0.5))
						if dt < 4.2:
							score -= 22.0

				"lumber_camp", "arcane_obelisk", "wayshrine":
					# Resource-anchored right beside forest / Leyline / Sacred Grove
					score = 18.0 - absf(dist_home - 5.5) * 1.5
					if landmark_cell.x >= 0:
						var dl: float = Vector2(float(cand.x), float(cand.y)).distance_to(Vector2(float(landmark_cell.x), float(landmark_cell.y)))
						score += maxf(0.0, 16.0 - dl) * 3.0

				_:
					score = 20.0 - absf(dist_home - 5.0) * 2.5

			if score > best_score:
				best_score = score
				best_cell = cand

	return best_cell


func _find_contiguous_wall_cell(home_center: Vector2, side_dir: Vector2) -> Vector2i:
	# Build an actual connected defensive wall line perpendicular to _front_dir at radius ~6.5 tiles,
	# leaving a clean 2-tile central gate gap (offset -0.5..+0.5) so friendly troops never get trapped.
	var wall_center: Vector2 = home_center + _front_dir * 6.5
	var slots: Array[float] = [-2.0, 2.0, -3.0, 3.0, -4.0, 4.0, -5.0, 5.0]
	for off in slots:
		var target_v: Vector2 = wall_center + side_dir * off
		var cand := Vector2i(roundi(target_v.x), roundi(target_v.y))
		if world_map.can_place_building(cand, Vector2i(1, 1)):
			return cand
		# Small 1-tile fallback nudge if exact slot is blocked by a tree/rock
		var nudges: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		for nudge in nudges:
			var alt: Vector2i = cand + nudge
			if world_map.can_place_building(alt, Vector2i(1, 1)):
				return alt
	return Vector2i(-1, -1)


func _tick_military_orders(all_civs: Array) -> void:
	var mil_order: Dictionary = active_directive.get("military_order", {})
	var action: String = str(mil_order.get("action", "defend_borders"))
	var target_id: String = str(mil_order.get("target_id", ""))
	var mil_count: int = civ.count_military()
	var min_wave: int = int(active_directive.get("min_wave_size", 5))

	# If currently executing a coordinated wave attack:
	if civ.raid_active:
		_wave_active_timer += 1.0
		var target_civ: Civilization = _find_civ_by_id(target_id, all_civs)
		var should_retreat: bool = civ.under_attack_timer > 0.0 \
			or mil_count <= 2 \
			or _wave_active_timer >= 55.0 \
			or target_civ == null \
			or not target_civ.is_alive()
		if should_retreat:
			civ.raid_active = false
			_wave_active_timer = 0.0
			_wave_cooldown_timer = 55.0 # Regroup, retrain, and upgrade before next wave
		else:
			civ.raid_target_pos = target_civ.get_drop_off_world_pos()
		return

	# Launch a new coordinated wave only when cooldown is ready and full strike force is mustered
	if action == "raid_target" and _wave_cooldown_timer <= 0.0 and mil_count >= min_wave and civ.under_attack_timer <= 0.0:
		var target_civ: Civilization = _find_civ_by_id(target_id, all_civs)
		if target_civ != null and target_civ.is_alive():
			civ.raid_active = true
			_wave_active_timer = 0.0
			civ.raid_target_pos = target_civ.get_drop_off_world_pos()
			return

	civ.raid_active = false


func _find_civ_by_id(id: String, all_civs: Array) -> Civilization:
	for c_var in all_civs:
		var c: Civilization = c_var
		if c != null and c.civ_id == id:
			return c
	return null
