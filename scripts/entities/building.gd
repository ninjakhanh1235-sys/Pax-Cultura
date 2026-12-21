class_name Building
extends Node2D

## Unified constructible structure entity (Town Hall, House, Farm, Lumber Camp, Watchtower,
## Barracks, Library, Arcane Obelisk, Wayshrine, Stone Wall, Forge).
## Supports blueprints, repair, passive & landmark-boosted progression yields, channeling,
## Arcane Wards regeneration, Sanctuary healing aura, Watchtower defense, and militia training.

signal construction_completed(building: Building)
signal building_destroyed(building: Building)

const TEAM_SHADER: Shader = preload("res://assets/shaders/team_tint.gdshader")

var building_id: String = "house"
var display_name: String = "House"
var civ: Civilization
var world_map: WorldMap
var projectile_pool: ProjectilePool
var all_civs_ref: Array = []

var origin_cell: Vector2i = Vector2i.ZERO
var footprint: Vector2i = Vector2i(1, 1)
var walkable: bool = false
var is_dropoff: bool = false
var channel_currency: String = ""

var base_max_hp: float = 100.0
var hp: float = 100.0
var max_hp: float = 100.0
var is_constructed: bool = false
var build_progress: float = 0.0
var build_work_required: float = 5.0
var is_selected: bool = false

## Physical Logistics: per-building local inventory, Shed min-reserve requests, & Barracks supply queue
const SHED_MAX_STORAGE: int = 100
var local_inventory: Dictionary = { "wood": 0, "stone": 0, "ore": 0, "oil": 0 }
var min_resource_requests: Dictionary = { "wood": 0, "stone": 0, "ore": 0, "oil": 0 }
var pending_train_queue: Array[Dictionary] = [] # [{ "role": String, "res_key": String, "res_amt": int }]

var _food_yield: int = 0
var _food_interval: float = 0.0
var _farm_base_rate: float = 0.0
var _wood_yield: int = 0
var _wood_interval: float = 0.0
var _passive_currency: String = ""
var _passive_yield: int = 0
var _passive_interval: float = 0.0
var _bonus_resource_key: String = ""
var _near_landmark_bonus: bool = false

var _attack_range: float = 0.0
var _attack_damage: float = 0.0
var _attack_cooldown: float = 1.25
var _train_interval: float = 0.0
var _heal_aura_radius: float = 0.0
var _heal_aura_amount: float = 0.0
var _holy_tier: int = 0
var _fp_yield: float = 0.0
var _fp_interval: float = 0.0
var _fp_timer: float = 0.0

## Gradual Era Visual Evolution: buildings shift era trim one-by-one over several seconds
var visual_era_index: int = 0
var _target_era_index: int = 0
var _era_upgrade_timer: float = 0.0

var _prod_timer: float = 0.0
var _attack_timer: float = 0.0
var _scan_timer: float = 0.0
var _train_timer: float = 0.0
var _sanctuary_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _ambient_fx_timer: float = 0.0
var _cached_target: Node2D = null
var _exp_rng := RandomNumberGenerator.new()

var _sprite: Sprite2D


func setup(
	p_id: String,
	p_civ: Civilization,
	p_world: WorldMap,
	p_pool: ProjectilePool,
	p_origin: Vector2i,
	textures: Dictionary,
	start_complete: bool,
	p_all_civs: Array
) -> void:
	building_id = p_id
	civ = p_civ
	world_map = p_world
	projectile_pool = p_pool
	origin_cell = p_origin
	all_civs_ref = p_all_civs

	var def: Dictionary = BuildingCatalog.get_def(building_id)
	display_name = str(def.get("name", building_id.capitalize()))
	footprint = def.get("size", Vector2i(1, 1))
	base_max_hp = float(def.get("max_hp", 140.0))
	max_hp = base_max_hp * civ.get_building_hp_multiplier()
	build_work_required = float(def.get("build_work", 5.0))
	walkable = bool(def.get("walkable", false))
	is_dropoff = bool(def.get("is_dropoff", false))
	channel_currency = str(def.get("channel_currency", ""))

	_food_yield = int(def.get("food_yield", 0))
	_food_interval = float(def.get("food_interval", 0.0))
	_farm_base_rate = float(def.get("farm_base_rate", 0.0))
	_wood_yield = int(def.get("wood_yield", 0))
	_wood_interval = float(def.get("wood_interval", 0.0))
	_passive_currency = str(def.get("passive_currency", ""))
	_passive_yield = int(def.get("passive_yield", 0))
	_passive_interval = float(def.get("passive_interval", 0.0))
	_bonus_resource_key = str(def.get("bonus_resource_key", ""))
	_attack_range = float(def.get("attack_range", 0.0))
	_attack_damage = float(def.get("attack_damage", 0.0))
	_attack_cooldown = float(def.get("attack_cooldown", 1.25))
	_train_interval = float(def.get("train_interval", 0.0))
	_heal_aura_radius = float(def.get("heal_aura_radius", 0.0))
	_heal_aura_amount = float(def.get("heal_aura_amount", 0.0))
	_holy_tier = int(def.get("holy_tier", 0))
	_fp_yield = float(def.get("fp_yield", 0.0))
	_fp_interval = float(def.get("fp_interval", 0.0))
	visual_era_index = EraCatalog.get_era_index(civ.current_era)
	_target_era_index = visual_era_index
	_exp_rng.seed = int(origin_cell.x * 313 + origin_cell.y * 977 + 19)

	if not _bonus_resource_key.is_empty() and world_map != null:
		var near_node: Vector2i = world_map.find_nearest_resource(origin_cell, _bonus_resource_key, 6, {})
		_near_landmark_bonus = (near_node.x >= 0)

	global_position = (Vector2(origin_cell) + Vector2(footprint) * 0.5) * float(WorldMap.TILE_SIZE)

	is_constructed = start_complete
	if is_constructed:
		build_progress = build_work_required
		hp = max_hp
	else:
		build_progress = 0.0
		hp = max_hp * 0.25

	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)

	var base_tex: Texture2D = textures["base"]
	var mask_tex: Texture2D = textures["mask"]
	var variants: Variant = textures.get("variants", null)
	if variants is Array and not variants.is_empty():
		var pick: Dictionary = variants[randi() % variants.size()]
		base_tex = pick.get("base", base_tex)
		mask_tex = pick.get("mask", mask_tex)
	_sprite.texture = base_tex
	_sprite.position = Vector2.ZERO
	if base_tex != null:
		var target_px: float = float(maxi(footprint.x, footprint.y)) * float(WorldMap.TILE_SIZE)
		var tex_max: float = float(maxi(base_tex.get_width(), base_tex.get_height()))
		if tex_max > target_px:
			var sc: float = target_px / tex_max
			_sprite.scale = Vector2(sc, sc)
		else:
			_sprite.scale = Vector2.ONE
	_sprite.modulate.a = 1.0 if is_constructed else 0.55

	var mat := ShaderMaterial.new()
	mat.shader = TEAM_SHADER
	mat.set_shader_parameter("mask_tex", mask_tex)
	mat.set_shader_parameter("has_mask", mask_tex != null)
	mat.set_shader_parameter("team_color", civ.banner_color)
	if walkable:
		z_index = -5
		mat.set_shader_parameter("shading_strength", 0.0)
	else:
		z_index = 0
	_sprite.material = mat

	world_map.register_building(self, origin_cell, footprint, walkable)
	civ.buildings.append(self)
	if building_id == "town_hall":
		civ.town_hall = self
	civ.recalculate_pop_cap()
	civ.recalculate_storage_cap()
	if is_constructed and _holy_tier > 0:
		civ.recalculate_alignment()
	queue_redraw()


func refresh_max_hp_from_civ() -> void:
	if civ == null:
		return
	var new_max: float = base_max_hp * civ.get_building_hp_multiplier(building_id)
	if new_max > max_hp:
		var diff: float = new_max - max_hp
		max_hp = new_max
		if is_constructed:
			hp = minf(max_hp, hp + diff)
		queue_redraw()


func schedule_era_visual_upgrade(new_era_idx: int, delay_sec: float) -> void:
	if new_era_idx <= visual_era_index:
		return
	_target_era_index = new_era_idx
	if _era_upgrade_timer <= 0.0:
		_era_upgrade_timer = maxf(0.1, delay_sec)


func _process(delta: float) -> void:
	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _sprite != null:
			_sprite.self_modulate = Color(1.8, 1.8, 1.8, 1.0) if _hit_flash_timer > 0.0 else Color.WHITE

	if not is_constructed or civ == null:
		return

	# Ambient visual progression FX: flickering Town Hall campfire (Fire) & Forge chimney glow (Iron Smelting)
	if building_id == "town_hall" and (civ.has_tech("controlled_fire") or civ.discovered_ideas.has("controlled_fire")):
		_ambient_fx_timer += delta
		if _ambient_fx_timer >= 0.22:
			_ambient_fx_timer = 0.0
			queue_redraw()
			if projectile_pool != null and _exp_rng.randf() < 0.14:
				projectile_pool.spawn_rising_motes(global_position + Vector2(-13.0, 12.0), 4.0, Color("f07c38"), "spark", 1)
	elif building_id == "forge" and civ.has_tech("iron_smelting"):
		_ambient_fx_timer += delta
		if _ambient_fx_timer >= 0.28:
			_ambient_fx_timer = 0.0
			queue_redraw()
			if projectile_pool != null and _exp_rng.randf() < 0.25:
				projectile_pool.spawn_rising_motes(global_position + Vector2(3.0, -9.0), 3.0, Color("f07c38"), "spark", 2)

	# Gradual era visual evolution (upgrades one step at a time per building)
	if visual_era_index < _target_era_index:
		_era_upgrade_timer -= delta
		if _era_upgrade_timer <= 0.0:
			visual_era_index += 1
			if projectile_pool != null:
				var e_id: String = EraCatalog.ERA_ORDER[clampi(visual_era_index, 0, EraCatalog.ERA_ORDER.size() - 1)]
				var e_def: Dictionary = EraCatalog.get_era_def(e_id)
				var e_col: Color = e_def.get("tint_color", Color("ffdf73"))
				projectile_pool.spawn_burst(global_position, 14.0, e_col)
			if visual_era_index < _target_era_index:
				_era_upgrade_timer = 1.2
			queue_redraw()

	# Arcane Wards passive structure regeneration
	if hp < max_hp and civ.has_unlock("arcane_wards"):
		hp = minf(max_hp, hp + 3.5 * delta)
		queue_redraw()

	# Farm & Lumber Camp yields (with Tech bonuses)
	if _food_yield > 0 and _food_interval > 0.0:
		_prod_timer += delta
		if _prod_timer >= _food_interval:
			_prod_timer = 0.0
			var bonus_f: int = 2 if civ.has_unlock("agriculture") else 0
			civ.deposit_resource("food", _food_yield + bonus_f)
	elif _wood_yield > 0 and _wood_interval > 0.0:
		_prod_timer += delta
		if _prod_timer >= _wood_interval:
			_prod_timer = 0.0
			var bonus_w: int = 1 if civ.has_unlock("woodworking") else 0
			civ.deposit_resource("wood", _wood_yield + bonus_w)
	elif not _passive_currency.is_empty() and _passive_yield > 0 and _passive_interval > 0.0:
		_prod_timer += delta
		if _prod_timer >= _passive_interval:
			_prod_timer = 0.0
			var amt: int = _passive_yield * (2 if _near_landmark_bonus else 1)
			if building_id == "arcane_obelisk" and civ.has_unlock("leyline_attunement"):
				amt += 1
			elif building_id == "wayshrine" and civ.has_unlock("shrine_worship"):
				amt += 1
			var prod_mult: float = float(civ.alignment_state.get("production_mult", 1.0))
			amt = maxi(1, roundi(float(amt) * prod_mult))
			civ.deposit_resource(_passive_currency, amt)
			# Mystic Theocracy cross-generation synergy
			if civ.has_synergy("mystic_theocracy"):
				if building_id == "arcane_obelisk":
					civ.deposit_resource("devotion", 1)
				elif building_id == "wayshrine":
					civ.deposit_resource("mana", 1)

	# Holy building passive Faith Point generation
	if _fp_yield > 0.0 and _fp_interval > 0.0:
		_fp_timer += delta
		if _fp_timer >= _fp_interval:
			_fp_timer = 0.0
			var fp_amt: float = _fp_yield * (2.0 if _near_landmark_bonus else 1.0)
			civ.add_faith_points(fp_amt, "holy_building")

	# Sanctuary healing aura on Town Hall/Wayshrines OR Hospital medical aura
	var has_sanctuary_aura: bool = (building_id == "town_hall" or building_id == "wayshrine") and civ.has_unlock("sanctuary")
	if has_sanctuary_aura or _heal_aura_radius > 0.0:
		_sanctuary_timer += delta
		if _sanctuary_timer >= 1.5:
			_sanctuary_timer = 0.0
			var aura_r: float = _heal_aura_radius if _heal_aura_radius > 0.0 else 88.0
			var aura_heal: float = _heal_aura_amount if _heal_aura_amount > 0.0 else 6.0
			for u_var in civ.citizens:
				if is_instance_valid(u_var) and u_var is Node2D:
					var u: Node2D = u_var
					if u.global_position.distance_to(global_position) <= aura_r:
						var u_hp: float = float(u.get("hp"))
						var u_max: float = float(u.get("max_hp"))
						if u_hp < u_max and u.has_method("heal"):
							u.call("heal", aura_heal)

	# Watchtower ranged defense (with Siegecraft / Engineering range & Alchemy explosive bolts)
	if _attack_range > 0.0 and _attack_damage > 0.0 and projectile_pool != null:
		var range_mult: float = 1.25 if (civ.has_tech("siegecraft") or civ.has_unlock("engineering")) else 1.0
		var eff_range: float = _attack_range * range_mult
		_attack_timer = maxf(0.0, _attack_timer - delta)
		_scan_timer += delta
		if not _is_valid_enemy(_cached_target):
			_cached_target = null
		if _scan_timer >= 0.30:
			_scan_timer = 0.0
			if _cached_target == null or global_position.distance_to(_cached_target.global_position) > eff_range:
				_cached_target = _find_nearest_enemy(eff_range)
		if _attack_timer <= 0.0 and _cached_target != null:
			if global_position.distance_to(_cached_target.global_position) <= eff_range:
				var splash: float = 22.0 if civ.has_unlock("alchemy") else 0.0
				var bolt_col: Color = Color("f07c38") if splash > 0.0 else Color("ffdf73")
				projectile_pool.fire(global_position + Vector2(0, -8), _cached_target, _attack_damage, 195.0, bolt_col, splash, civ, all_civs_ref)
				_attack_timer = _attack_cooldown * (0.85 if civ.has_unlock("masonry") else 1.0)

	# Barracks automatic militia training (uses physical supply queue if needed)
	if _train_interval > 0.0:
		_train_timer += delta
		if _train_timer >= _train_interval:
			_train_timer = 0.0
			if not pending_train_queue.is_empty():
				try_process_train_queue()
			elif civ != null and civ.civ_id != "player":
				civ.try_train_military(false)


func perform_channel_tick_for(worker: Node2D) -> int:
	if not is_constructed or civ == null or not is_instance_valid(worker):
		return 0
	if building_id == "farm" or building_id == "pasture":
		var xp_m: float = 1.20 if (building_id == "farm" and civ.has_tech("iron_plow")) else 1.0
		if worker.has_method("gain_stat_xp"):
			worker.call("gain_stat_xp", "strength", 0.4 * xp_m)
			worker.call("gain_stat_xp", "endurance", 0.5 * xp_m)
		civ.record_eureka_action("farm_work", worker)
		if building_id == "pasture" and civ.count_buildings("pasture", false) >= 2:
			civ.record_story_eureka("generational_herd", worker)
		return 1
	if building_id == "lumber_camp":
		var str_bonus: int = 1 if (worker.has_method("get_stat") and float(worker.call("get_stat", "strength")) >= 65.0) else 0
		if worker.has_method("gain_stat_xp"):
			worker.call("gain_stat_xp", "strength", 0.5)
			worker.call("gain_stat_xp", "endurance", 0.4)
		var wood_amt: int = 3 + str_bonus + (1 if civ.has_unlock("woodworking") else 0)
		if civ.has_tech("waterwheel") and _is_near_shallow_water():
			wood_amt = maxi(wood_amt + 1, roundi(float(wood_amt) * 1.30))
		civ.deposit_resource("wood", wood_amt)
		return wood_amt
	if building_id == "school":
		# School improves Physical/Tech stats (especially Intelligence) & generates Knowledge when staffed
		var int_bonus: int = 1 if (worker.has_method("get_stat") and float(worker.call("get_stat", "intelligence")) >= 65.0) else 0
		if worker.has_method("gain_stat_xp"):
			worker.call("gain_stat_xp", "intelligence", 1.6)
			worker.call("gain_stat_xp", "strength", 0.6)
			worker.call("gain_stat_xp", "endurance", 0.6)
			worker.call("gain_stat_xp", "speed", 0.6)
		var k_amt: int = 3 + int_bonus
		civ.deposit_resource("knowledge", k_amt)
		civ.record_eureka_action("study_school", worker)
		return k_amt
	if building_id == "church":
		# Church improves Faith pillar stats & generates modest Faith Points when staffed
		var faith_mult: float = 1.0 + (float(worker.call("get_stat", "faith")) / 200.0 if worker.has_method("get_stat") else 0.0)
		if worker.has_method("gain_stat_xp"):
			worker.call("gain_stat_xp", "faith", 1.6)
			worker.call("gain_stat_xp", "charisma", 0.8)
			worker.call("gain_stat_xp", "resolve", 0.8)
		var fp_gain: float = 1.2 * faith_mult * (1.25 if _near_landmark_bonus else 1.0)
		civ.add_faith_points(fp_gain, "church_study")
		civ.record_eureka_action("pray_faith", worker)
		return roundi(fp_gain)
	if building_id == "wayshrine":
		var faith_m: float = 1.0 + (float(worker.call("get_stat", "faith")) / 220.0 if worker.has_method("get_stat") else 0.0)
		if worker.has_method("gain_stat_xp"):
			worker.call("gain_stat_xp", "faith", 0.9)
		var fp_s: float = 0.9 * faith_m * (1.25 if _near_landmark_bonus else 1.0)
		civ.add_faith_points(fp_s, "wayshrine_prayer")
		civ.deposit_resource("devotion", 1)
		civ.record_eureka_action("pray_faith", worker)
		return roundi(fp_s)
	if building_id == "arcane_obelisk":
		var mag_bonus: int = 1 if (worker.has_method("get_stat") and float(worker.call("get_stat", "magic_aptitude")) >= 60.0) else 0
		if worker.has_method("gain_stat_xp"):
			worker.call("gain_stat_xp", "magic_aptitude", 0.9)
			worker.call("gain_stat_xp", "mana", 0.9)
		var m_amt: int = (3 + mag_bonus) * (2 if _near_landmark_bonus else 1)
		civ.deposit_resource("mana", m_amt)
		return m_amt
	if building_id == "magic_school":
		if worker.has_method("gain_stat_xp"):
			worker.call("gain_stat_xp", "magic_aptitude", 1.2)
			worker.call("gain_stat_xp", "mana", 1.2)
		if worker.has_method("is_magic_capable") and not bool(worker.call("is_magic_capable")):
			if worker.has_method("train_affinity"):
				worker.call("train_affinity", 6.0)
			civ.record_path_investment("magic", 4.0)
			civ.record_eureka_action("cast_spell", worker)
			return 1
		civ.record_eureka_action("cast_spell", worker)
		var invented: Dictionary = run_magic_experiment(worker, false)
		return 1 if not invented.is_empty() else 0
	if building_id == "library":
		if worker.has_method("gain_stat_xp"):
			worker.call("gain_stat_xp", "intelligence", 0.8)
		var amt: int = 1
		civ.deposit_resource("knowledge", amt)
		civ.record_eureka_action("study_library", worker)
		if worker.has_method("is_magic_capable") and bool(worker.call("is_magic_capable")):
			sync_wizard_with_library(worker)
		return amt
	return perform_channel_tick()


func run_magic_experiment(wizard: Node2D, force_invent: bool = false) -> Dictionary:
	if civ == null or not is_instance_valid(wizard):
		return {}
	if wizard.has_method("is_magic_capable") and not bool(wizard.call("is_magic_capable")):
		return {}
	var mult: float = float(civ.alignment_state.get("experiment_chance_mult", 1.0))
	var invent_chance: float = clampf(0.14 * mult, 0.05, 0.65)
	if force_invent or _exp_rng.randf() < invent_chance:
		var stab_bonus: int = int(civ.alignment_state.get("spell_stability_bonus", 0))
		var new_spell: Dictionary = ArcaneSpellGenerator.invent_spell(_exp_rng, civ.get_archived_combo_keys(), stab_bonus)
		if wizard.has_method("learn_spell"):
			wizard.call("learn_spell", new_spell)
		civ.record_path_investment("magic", 18.0)
		civ.chronicle_notice.emit(civ, "Invented %s (Pwr %d, Stab %d)!" % [
			str(new_spell["name"]),
			int(new_spell["power"]),
			int(new_spell["stability"]),
		])
		if projectile_pool != null:
			projectile_pool.spawn_burst(global_position, 24.0, Color("e68cf7"))
		civ.progression_changed.emit(civ)
		return new_spell
	# Rare experiment mishap (~6%): lab spark or affinity fluctuation
	if _exp_rng.randf() < 0.06:
		if projectile_pool != null:
			projectile_pool.spawn_burst(global_position, 20.0, Color("f07c38"))
		if wizard.has_method("take_damage"):
			wizard.call("take_damage", 12.0, null)
		if wizard.has_method("train_affinity"):
			wizard.call("train_affinity", 5.0 if _exp_rng.randf() < 0.5 else -5.0)
	return {}


func sync_wizard_with_library(wizard: Node2D) -> int:
	if civ == null or not is_instance_valid(wizard):
		return 0
	var archived_now: int = 0
	var k_list: Array = wizard.get("known_spells")
	for sp_var in k_list:
		if sp_var is Dictionary:
			var sp: Dictionary = sp_var
			if not bool(sp.get("is_cantrip", false)):
				var s_id: String = str(sp.get("id", ""))
				if not s_id.is_empty() and not civ.spell_archive.has(s_id):
					civ.archive_spell(sp)
					archived_now += 1
	# Also teach the wizard the strongest archived spell they don't know yet
	var best_sp: Dictionary = {}
	var best_pow: int = -1
	for arch_var in civ.spell_archive.values():
		if arch_var is Dictionary:
			var asp: Dictionary = arch_var
			if int(asp.get("power", 0)) > best_pow:
				best_pow = int(asp.get("power", 0))
				best_sp = asp
	if not best_sp.is_empty() and wizard.has_method("learn_spell"):
		wizard.call("learn_spell", best_sp)
	return archived_now


func _is_near_shallow_water(radius: int = 3) -> bool:
	if world_map == null:
		return false
	for dy in range(-radius, footprint.y + radius):
		for dx in range(-radius, footprint.x + radius):
			var c := origin_cell + Vector2i(dx, dy)
			if world_map.is_in_bounds(c) and world_map.get_terrain(c) == WorldMap.TerrainType.SHALLOW_WATER:
				return true
	return false


func _is_on_fertile_soil() -> bool:
	if world_map == null:
		return false
	for dy in range(footprint.y):
		for dx in range(footprint.x):
			var c := origin_cell + Vector2i(dx, dy)
			if world_map.is_in_bounds(c) and world_map.get_terrain(c) == WorldMap.TerrainType.FERTILE_SOIL:
				return true
	return false


func get_farm_food_per_sec() -> float:
	if not is_constructed or _farm_base_rate <= 0.0 or civ == null:
		return 0.0
	var best_worker: Node2D = null
	for c_var in civ.citizens:
		if is_instance_valid(c_var) and c_var.get("target_building") == self:
			var c_state: int = int(c_var.get("state"))
			if c_state == Citizen.State.CHANNELING or (c_var as Node2D).global_position.distance_to(global_position) <= get_interaction_radius() + 14.0:
				best_worker = c_var
				break
	if best_worker == null:
		return 0.0
	var str_v: float = float(best_worker.call("get_stat", "strength")) if best_worker.has_method("get_stat") else 50.0
	var end_v: float = float(best_worker.call("get_stat", "endurance")) if best_worker.has_method("get_stat") else 50.0
	var stat_mult: float = 0.80 + (str_v + end_v) / 250.0
	var tech_mult: float = 1.25 if civ.has_unlock("agriculture") else 1.0
	if building_id == "pasture":
		if civ.has_tech("selective_breeding"):
			tech_mult *= 1.35
	elif building_id == "farm":
		var on_fertile: bool = _is_on_fertile_soil()
		var near_water: bool = _is_near_shallow_water(2)
		if on_fertile or civ.has_tech("iron_plow"):
			tech_mult *= 1.20
		if civ.has_tech("irrigation"):
			tech_mult *= 1.35
			if near_water or on_fertile:
				tech_mult *= 1.15
		if civ.has_tech("waterwheel") and _is_near_shallow_water(3):
			tech_mult *= 1.30
	var prod_mult: float = float(civ.alignment_state.get("production_mult", 1.0))
	return _farm_base_rate * stat_mult * tech_mult * prod_mult


func get_upgrade_target_id() -> String:
	var def: Dictionary = BuildingCatalog.get_def(building_id)
	return str(def.get("upgrade_to", ""))


func get_upgrade_gold_cost() -> int:
	var def: Dictionary = BuildingCatalog.get_def(building_id)
	var ucost: Dictionary = def.get("upgrade_cost", {})
	var base_g: int = int(ucost.get("gold", 0))
	if base_g <= 0:
		return 0
	var mult: float = civ.get_building_upgrade_cost_mult() if civ != null else 1.0
	return maxi(5, roundi(float(base_g) * mult))


func can_upgrade_in_place() -> bool:
	if not is_constructed or civ == null:
		return false
	var target_id: String = get_upgrade_target_id()
	if target_id.is_empty():
		return false
	var def: Dictionary = BuildingCatalog.get_def(building_id)
	var req_tech: String = str(def.get("upgrade_requires_tech", ""))
	if not req_tech.is_empty() and not civ.has_tech(req_tech):
		return false
	var g_cost: int = get_upgrade_gold_cost()
	return civ.can_afford({ "gold": g_cost })


func upgrade_in_place(new_textures: Dictionary) -> bool:
	if not can_upgrade_in_place():
		return false
	var target_id: String = get_upgrade_target_id()
	var g_cost: int = get_upgrade_gold_cost()
	if not civ.spend_cost({ "gold": g_cost }):
		return false
	var tdef: Dictionary = BuildingCatalog.get_def(target_id)
	building_id = target_id
	display_name = str(tdef.get("name", target_id.capitalize()))
	var old_max: float = max_hp
	base_max_hp = float(tdef.get("max_hp", base_max_hp))
	max_hp = base_max_hp * civ.get_building_hp_multiplier(building_id)
	hp = minf(max_hp, hp + maxf(0.0, max_hp - old_max))
	_train_interval = float(tdef.get("train_interval", _train_interval))
	var base_tex: Texture2D = new_textures.get("base", null)
	var mask_tex: Texture2D = new_textures.get("mask", null)
	if _sprite != null and base_tex != null:
		_sprite.texture = base_tex
		var mat := _sprite.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("mask_tex", mask_tex)
			mat.set_shader_parameter("has_mask", mask_tex != null)
	if projectile_pool != null:
		projectile_pool.spawn_burst(global_position, 18.0, Color("ffdf73"))
	civ.recalculate_pop_cap()
	civ.recalculate_storage_cap()
	queue_redraw()
	return true


func perform_channel_tick() -> int:
	if not is_constructed or civ == null or channel_currency.is_empty():
		return 0
	if channel_currency == "faith":
		civ.add_faith_points(1.3, "pray")
		return 1
	var amt: int = 1 if channel_currency == "knowledge" else 2
	civ.deposit_resource(channel_currency, amt)
	if channel_currency == "devotion":
		civ.add_faith_points(0.9, "pray")
	return amt


func add_build_work(work: float) -> bool:
	if is_constructed:
		repair_damage(work * 14.0)
		return true
	build_progress = minf(build_work_required, build_progress + work)
	var ratio: float = clampf(build_progress / maxf(0.1, build_work_required), 0.0, 1.0)
	hp = maxf(hp, max_hp * (0.25 + 0.75 * ratio))
	if build_progress >= build_work_required:
		is_constructed = true
		hp = max_hp
		if _sprite != null:
			_sprite.modulate.a = 1.0
		if civ != null:
			civ.recalculate_pop_cap()
			civ.recalculate_storage_cap()
			if _holy_tier > 0:
				civ.apply_fp_event("holy_building_built")
				civ.recalculate_alignment()
			# Story Eureka checks on structure completion
			if (building_id == "lumber_camp" or building_id == "farm" or building_id == "forge") and _is_near_shallow_water(3):
				civ.record_story_eureka("riverside_craft", null)
			if building_id == "farm" and not _is_on_fertile_soil():
				civ.record_story_eureka("hard_earth", null)
			var pillars_present: int = (1 if civ.count_buildings("school", false) > 0 else 0) \
				+ (1 if civ.count_buildings("magic_school", false) > 0 or civ.count_buildings("arcane_obelisk", false) > 0 else 0) \
				+ (1 if civ.get_holy_tier() > 0 else 0)
			if pillars_present >= 2:
				civ.record_story_eureka("shared_roof", null)
		construction_completed.emit(self)
	queue_redraw()
	return is_constructed


func repair_damage(amount: float) -> void:
	if hp >= max_hp:
		return
	hp = minf(max_hp, hp + amount)
	queue_redraw()


func take_damage(amount: float, _attacker: Node2D) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	_hit_flash_timer = 0.10
	if civ != null:
		civ.notify_under_attack(global_position)
		if building_id == "town_hall" and civ.count_buildings("palisade", false) == 0 and civ.count_buildings("stone_wall", false) == 0:
			civ.record_story_eureka("unwalled_raid", null)
	queue_redraw()
	if hp <= 0.0:
		if civ != null and (building_id == "palisade" or building_id == "house" or building_id == "lumber_camp" or building_id == "training_grounds"):
			civ.record_story_eureka("broken_timber", null)
		_destroy_building()


func _destroy_building() -> void:
	if world_map != null:
		world_map.unregister_building(origin_cell, footprint)
	if civ != null:
		var gold_refund: int = 0
		for q_item in pending_train_queue:
			gold_refund += int(q_item.get("gold_cost", 0))
		pending_train_queue.clear()
		if gold_refund > 0:
			civ.deposit_resource("gold", gold_refund)
		civ.buildings.erase(self)
		if civ.town_hall == self:
			civ.town_hall = null
		civ.apply_fp_event("building_destroyed")
		if building_id == "library" and civ.count_buildings("library", false) == 0:
			civ.burn_partial_archive(global_position)
		civ.recalculate_pop_cap()
		civ.recalculate_storage_cap()
		civ.sync_shed_stockpiles()
	building_destroyed.emit(self)
	queue_free()


static func get_unit_supply_requirement(role_id: String) -> Dictionary:
	match role_id:
		"slingshotter", "spearman":
			return { "gold": 15, "key": "stone", "amount": 5 }
		"clubman", "wood_shield", "hunter", "torchbearer":
			return { "gold": 15, "key": "wood", "amount": 5 }
		"shaman":
			return { "gold": 20, "key": "wood", "amount": 4 }
		"dog":
			return { "gold": 18, "key": "wood", "amount": 3 }
		"horseman":
			return { "gold": 28, "key": "wood", "amount": 6 }
		"chariot":
			return { "gold": 38, "key": "wood", "amount": 8 }
		"wagon":
			return { "gold": 30, "key": "wood", "amount": 8 }
		"archer":
			return { "gold": 20, "key": "wood", "amount": 5 }
		"crossbowman":
			return { "gold": 25, "key": "wood", "amount": 5 }
		"swordsman":
			return { "gold": 25, "key": "ore", "amount": 6 }
		"knight", "musketeer":
			return { "gold": 35, "key": "ore", "amount": 6 }
		"rifleman":
			return { "gold": 45, "key": "ore", "amount": 6 }
		"tank":
			return { "gold": 75, "key": "oil", "amount": 10 }
		"plasma_trooper":
			return { "gold": 60, "key": "ore", "amount": 12 }
		"mech":
			return { "gold": 100, "key": "ore", "amount": 12 }
		_:
			return { "gold": 15, "key": "wood", "amount": 5 }


static func get_unit_gold_cost(role_id: String, p_civ: Civilization = null) -> int:
	var req: Dictionary = get_unit_supply_requirement(role_id)
	var base_gold: int = int(req.get("gold", 15))
	if p_civ != null and p_civ.has_tech("mass_production"):
		return maxi(5, roundi(float(base_gold) * 0.8))
	return base_gold


func get_total_local_stock() -> int:
	var tot: int = 0
	for k in ["wood", "stone", "ore", "oil"]:
		tot += int(local_inventory.get(k, 0))
	return tot


func get_total_shed_min_requests() -> int:
	var tot: int = 0
	for k in ["wood", "stone", "ore", "oil"]:
		tot += int(min_resource_requests.get(k, 0))
	return tot


func set_shed_min_request(res_key: String, delta: int) -> bool:
	if building_id != "shed_house" or not min_resource_requests.has(res_key) or delta == 0:
		return false
	var cur: int = int(min_resource_requests[res_key])
	if delta < 0:
		min_resource_requests[res_key] = maxi(0, cur + delta)
	else:
		var free_req: int = maxi(0, SHED_MAX_STORAGE - get_total_shed_min_requests())
		if free_req <= 0:
			return false
		min_resource_requests[res_key] = cur + mini(delta, free_req)
	if civ != null:
		civ.stockpiles_changed.emit(civ)
	return true


func get_request_priority() -> int:
	if not is_constructed:
		return 0
	if building_id == "training_grounds" or building_id == "barracks" or building_id == "mech_bay":
		return 2
	if building_id == "shed_house":
		return 1
	return 0


func get_requested_amount(res_key: String) -> int:
	if not is_constructed or not local_inventory.has(res_key):
		return 0
	if building_id == "training_grounds" or building_id == "barracks" or building_id == "mech_bay":
		var needed: int = 0
		for item in pending_train_queue:
			if str(item.get("res_key", "")) == res_key:
				needed += int(item.get("res_amt", 0))
		return maxi(0, needed - int(local_inventory.get(res_key, 0)))
	if building_id == "shed_house":
		var space: int = maxi(0, SHED_MAX_STORAGE - get_total_local_stock())
		if space <= 0:
			return 0
		var deficit: int = maxi(0, int(min_resource_requests.get(res_key, 0)) - int(local_inventory.get(res_key, 0)))
		return mini(deficit, space)
	return 0


func deliver_local_resource(res_key: String, amount: int) -> int:
	if not is_constructed or amount <= 0 or not local_inventory.has(res_key):
		return 0
	var accepted: int = amount
	if building_id == "shed_house":
		var space: int = maxi(0, SHED_MAX_STORAGE - get_total_local_stock())
		accepted = mini(amount, space)
	if accepted <= 0:
		return 0
	local_inventory[res_key] = int(local_inventory.get(res_key, 0)) + accepted
	if civ != null:
		if building_id == "shed_house":
			civ.sync_shed_stockpiles()
			if get_total_local_stock() >= SHED_MAX_STORAGE:
				civ.record_story_eureka("full_coffers", null)
		else:
			civ.stockpiles_changed.emit(civ)
	if building_id == "training_grounds" or building_id == "barracks" or building_id == "mech_bay":
		try_process_train_queue()
	queue_redraw()
	return accepted


func take_local_resource(res_key: String, requested: int) -> int:
	if not is_constructed or requested <= 0 or not local_inventory.has(res_key):
		return 0
	var avail: int = int(local_inventory.get(res_key, 0))
	var taken: int = mini(requested, avail)
	if taken > 0:
		local_inventory[res_key] = avail - taken
		if civ != null and building_id == "shed_house":
			civ.sync_shed_stockpiles()
	return taken


func queue_unit_training(role_id: String) -> bool:
	if not is_constructed or civ == null:
		return false
	if pending_train_queue.size() >= 6:
		return false
	var req: Dictionary = get_unit_supply_requirement(role_id)
	var gold_cost: int = get_unit_gold_cost(role_id, civ)
	if gold_cost > 0 and not civ.spend_cost({ "gold": gold_cost }):
		civ.chronicle_notice.emit(civ, "Need %dG to train %s!" % [
			gold_cost, role_id.replace("_", " ").capitalize()
		])
		return false
	pending_train_queue.append({
		"role": role_id,
		"res_key": str(req["key"]),
		"res_amt": int(req["amount"]),
		"gold_cost": gold_cost,
	})
	if not try_process_train_queue():
		civ.chronicle_notice.emit(civ, "%s paid %dG and is requesting %d %s for %s!" % [
			display_name, gold_cost, int(req["amount"]), str(req["key"]).capitalize(), role_id.replace("_", " ").capitalize()
		])
	civ.stockpiles_changed.emit(civ)
	return true


func try_process_train_queue() -> bool:
	if not is_constructed or civ == null or pending_train_queue.is_empty():
		return false
	var trained_any: bool = false
	while not pending_train_queue.is_empty():
		var item: Dictionary = pending_train_queue[0]
		var r_id: String = str(item["role"])
		var rk: String = str(item["res_key"])
		var ramt: int = int(item["res_amt"])
		if int(local_inventory.get(rk, 0)) < ramt:
			break
		if r_id == "tank" or r_id == "mech" or r_id == "dog":
			if civ.citizens.size() >= civ.pop_cap or not civ.spawn_citizen_callable.is_valid():
				break
			local_inventory[rk] = int(local_inventory[rk]) - ramt
			pending_train_queue.remove_at(0)
			civ.spawn_citizen_callable.call(civ, r_id)
			trained_any = true
		else:
			if not civ.promote_citizen_callable.is_valid():
				break
			var cand: Node2D = null
			if r_id == "shaman":
				var best_score: float = 44.9
				for c_var in civ.citizens:
					if is_instance_valid(c_var) and str(c_var.get("role")) == "worker":
						var mag_v: float = float(c_var.call("get_stat", "magic_aptitude")) if c_var.has_method("get_stat") else 0.0
						var fth_v: float = float(c_var.call("get_stat", "faith")) if c_var.has_method("get_stat") else 0.0
						var sc: float = maxf(mag_v, fth_v)
						if sc > best_score:
							best_score = sc
							cand = c_var
			else:
				for c_var in civ.citizens:
					if is_instance_valid(c_var) and str(c_var.get("role")) == "worker":
						cand = c_var
						break
			if cand == null:
				break
			local_inventory[rk] = int(local_inventory[rk]) - ramt
			pending_train_queue.remove_at(0)
			civ.promote_citizen_callable.call(cand, r_id)
			trained_any = true
	if trained_any:
		civ.record_eureka_action("train_military", null)
		civ.stockpiles_changed.emit(civ)
	return trained_any


func get_interaction_radius() -> float:
	return float(maxi(footprint.x, footprint.y)) * float(WorldMap.TILE_SIZE) * 0.5 + 18.0


func set_selected(selected: bool) -> void:
	if is_selected != selected:
		is_selected = selected
		queue_redraw()


func _find_nearest_enemy(radius: float) -> Node2D:
	var best: Node2D = null
	var best_d: float = radius
	for other_civ_var in all_civs_ref:
		var other_civ: Civilization = other_civ_var
		if other_civ == null or other_civ == civ:
			continue
		for c_var in other_civ.citizens:
			if is_instance_valid(c_var) and c_var is Node2D:
				var c_node: Node2D = c_var
				var d: float = global_position.distance_to(c_node.global_position)
				if c_node.has_method("is_stealthed") and bool(c_node.call("is_stealthed")) and d > 42.0:
					continue
				if d <= best_d:
					best_d = d
					best = c_node
	return best


func _is_valid_enemy(node: Variant) -> bool:
	return node != null and is_instance_valid(node)


func _draw() -> void:
	var half_w: float = float(footprint.x) * float(WorldMap.TILE_SIZE) * 0.5
	var half_h: float = float(footprint.y) * float(WorldMap.TILE_SIZE) * 0.5

	if not walkable:
		# Grounded layered elliptical contact shadow hugging the building foundation
		var shd_y: float = half_h - (2.0 if footprint.y == 1 else 3.0)
		draw_set_transform(Vector2(0.0, shd_y), 0.0, Vector2(1.0, 0.30))
		draw_circle(Vector2.ZERO, half_w - 0.5, Color(0.05, 0.05, 0.10, 0.24))
		draw_circle(Vector2.ZERO, half_w - 3.0, Color(0.05, 0.05, 0.10, 0.38))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Gradual Era Architectural Accent (skip on flat walkable ground plots like farms/pastures/roads)
	if is_constructed and visual_era_index > 0 and not walkable:
		var e_id: String = EraCatalog.ERA_ORDER[clampi(visual_era_index, 0, EraCatalog.ERA_ORDER.size() - 1)]
		var e_def: Dictionary = EraCatalog.get_era_def(e_id)
		var trim_col: Color = e_def.get("tint_color", Color("d49b4b"))
		draw_line(Vector2(-half_w + 2.0, half_h - 2.0), Vector2(half_w - 2.0, half_h - 2.0), Color(trim_col.r, trim_col.g, trim_col.b, 0.85), 1.5)
		if visual_era_index >= 5:
			draw_rect(Rect2(-half_w + 1.0, -half_h + 1.0, half_w * 2.0 - 2.0, half_h * 2.0 - 2.0), Color(trim_col.r, trim_col.g, trim_col.b, 0.35), false, 1.0)

	# Subtle landmark resonance glow ring when Obelisk/Wayshrine sits near Leyline/Sacred Grove
	if is_constructed and _near_landmark_bonus:
		var glow_col: Color = Color("e68cf7") if building_id == "arcane_obelisk" else Color("ffdf73")
		draw_arc(Vector2.ZERO, half_w + 4.0, 0.0, TAU, 16, Color(glow_col.r, glow_col.g, glow_col.b, 0.45), 1.0)

	# Subtle faction territory corner brackets + settlement visual progression around Town Hall
	if building_id == "town_hall" and civ != null:
		# 1. Fire (free sample on discovery OR researched): warm flickering campfire outside Town Hall
		if civ.has_tech("controlled_fire") or civ.discovered_ideas.has("controlled_fire"):
			var cf := Vector2(-13.0, 13.0)
			var flick: float = 1.0 if int(Time.get_ticks_msec() / 180) % 2 == 0 else 0.0
			draw_circle(cf, 6.5 + flick * 1.2, Color(1.0, 0.55, 0.18, 0.22))
			draw_rect(Rect2(cf.x - 3.0, cf.y, 6.0, 2.0), Color("523324"), true)
			draw_rect(Rect2(cf.x - 2.0, cf.y - 2.0 - flick * 0.5, 4.0, 3.0), Color("f07c38"), true)
			draw_rect(Rect2(cf.x - 1.0, cf.y - 3.0 - flick, 2.0, 2.0), Color("ffdf73"), true)

		# 2. Pottery: decorative terracotta clay jars & supply crates nestled by Town Hall
		if civ.has_tech("pottery"):
			draw_rect(Rect2(11.0, 10.0, 4.0, 4.0), Color("141013"), true)
			draw_rect(Rect2(12.0, 11.0, 2.0, 2.0), Color("c46d3b"), true)
			draw_rect(Rect2(15.0, 11.0, 3.0, 3.0), Color("141013"), true)
			draw_rect(Rect2(16.0, 12.0, 1.0, 1.0), Color("d49b4b"), true)
			draw_rect(Rect2(8.0, 12.0, 3.0, 3.0), Color("523324"), true)
			draw_rect(Rect2(9.0, 13.0, 1.0, 1.0), Color("8a5a3b"), true)

		# 3. The Wheel: parked wooden handcart beside Town Hall
		if civ.has_tech("the_wheel"):
			draw_rect(Rect2(-19.0, 6.0, 6.0, 4.0), Color("8a5a3b"), true)
			draw_rect(Rect2(-18.0, 9.0, 2.0, 2.0), Color("141013"), true)
			draw_rect(Rect2(-15.0, 9.0, 2.0, 2.0), Color("141013"), true)

		# 4. Writing: small wooden notice board / scroll stand beside Town Hall
		if civ.has_tech("writing"):
			draw_rect(Rect2(15.0, 2.0, 5.0, 5.0), Color("523324"), true)
			draw_rect(Rect2(16.0, 3.0, 3.0, 3.0), Color("f2efe9"), true)
			draw_rect(Rect2(17.0, 7.0, 1.0, 3.0), Color("523324"), true)

		# 5. Burial Rites: small permanent stone cairns & memorial flowers on fallen citizen tiles
		if civ.has_tech("burial_rites") and not civ.recent_fallen.is_empty():
			for f_item in civ.recent_fallen:
				var f_pos: Vector2 = to_local(f_item.get("pos", global_position))
				draw_rect(Rect2(f_pos.x - 2.0, f_pos.y - 1.0, 5.0, 3.0), Color("576069"), true)
				draw_rect(Rect2(f_pos.x - 1.0, f_pos.y - 3.0, 3.0, 2.0), Color("8b939c"), true)
				draw_rect(Rect2(f_pos.x, f_pos.y - 4.0, 1.0, 1.0), Color("c2c7cc"), true)
				draw_rect(Rect2(f_pos.x + 2.0, f_pos.y, 1.0, 1.0), Color("ffdf73"), true)

		var terr_r: float = 11.0 * float(WorldMap.TILE_SIZE)
		var tc: Color = Color(civ.banner_color.r, civ.banner_color.g, civ.banner_color.b, 0.42)
		var arm: float = 14.0
		draw_line(Vector2(-terr_r, -terr_r), Vector2(-terr_r + arm, -terr_r), tc, 2.0)
		draw_line(Vector2(-terr_r, -terr_r), Vector2(-terr_r, -terr_r + arm), tc, 2.0)
		draw_line(Vector2(terr_r, -terr_r), Vector2(terr_r - arm, -terr_r), tc, 2.0)
		draw_line(Vector2(terr_r, -terr_r), Vector2(terr_r, -terr_r + arm), tc, 2.0)
		draw_line(Vector2(-terr_r, terr_r), Vector2(-terr_r + arm, terr_r), tc, 2.0)
		draw_line(Vector2(-terr_r, terr_r), Vector2(-terr_r, terr_r - arm), tc, 2.0)
		draw_line(Vector2(terr_r, terr_r), Vector2(terr_r - arm, terr_r), tc, 2.0)
		draw_line(Vector2(terr_r, terr_r), Vector2(terr_r, terr_r - arm), tc, 2.0)

	# Visual progression on Forge (Iron Smelting orange chimney glow) & Farm (Irrigation shimmer)
	if is_constructed and civ != null:
		if building_id == "forge" and civ.has_tech("iron_smelting"):
			var gf: float = 1.0 if int(Time.get_ticks_msec() / 200) % 2 == 0 else 0.0
			draw_circle(Vector2(3.0, -7.0), 5.0 + gf * 1.5, Color(1.0, 0.48, 0.12, 0.34))
			draw_rect(Rect2(2.0, -9.0 - gf * 0.5, 2.0, 2.0), Color("ffdf73"), true)
		elif building_id == "farm" and civ.has_tech("irrigation"):
			draw_line(Vector2(-half_w + 3.0, -half_h + 2.0), Vector2(half_w - 3.0, -half_h + 2.0), Color(0.42, 0.72, 0.79, 0.55), 1.0)
			draw_line(Vector2(-half_w + 3.0, half_h - 2.0), Vector2(half_w - 3.0, half_h - 2.0), Color(0.42, 0.72, 0.79, 0.55), 1.0)

	if not is_constructed:
		draw_rect(Rect2(-half_w, -half_h, half_w * 2.0, half_h * 2.0), Color("ffdf73"), false, 1.0)
		var bw: float = maxf(14.0, half_w * 1.6)
		var ratio: float = clampf(build_progress / maxf(0.1, build_work_required), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5, -half_h - 6.0, bw, 3.0), Color("141013"), true)
		draw_rect(Rect2(-bw * 0.5 + 1.0, -half_h - 5.0, (bw - 2.0) * ratio, 1.0), Color("4fd1b5"), true)
	elif hp < max_hp or is_selected:
		var bw: float = maxf(14.0, half_w * 1.6)
		var ratio: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		var bar_col: Color = Color("6da34d") if ratio > 0.45 else Color("d13b40")
		draw_rect(Rect2(-bw * 0.5, -half_h - 6.0, bw, 3.0), Color("141013"), true)
		draw_rect(Rect2(-bw * 0.5 + 1.0, -half_h - 5.0, (bw - 2.0) * ratio, 1.0), bar_col, true)

	if is_selected:
		draw_rect(Rect2(-half_w - 1.0, -half_h - 1.0, half_w * 2.0 + 2.0, half_h * 2.0 + 2.0), Color("ffdf73"), false, 1.5)
