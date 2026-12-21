class_name GameManager
extends Node2D

## Root orchestrator for Pax Cultura (Phases 1-5 Complete).
## Wires WorldMap, ProjectilePool, Camera2D, TouchInputController, GameHUD (Minimap,
## Speed Controls, Spells, Progression, AI Council, Gemini Settings), AutosaveLifecycle,
## GeminiCommander, Player settlement, and 3 Rival Civilizations.

const WORLD_MAP_SCENE: PackedScene = preload("res://scenes/world/WorldMap.tscn")
const CITIZEN_SCENE: PackedScene = preload("res://scenes/entities/Citizen.tscn")
const BUILDING_SCENE: PackedScene = preload("res://scenes/entities/Building.tscn")
const GAME_HUD_SCENE: PackedScene = preload("res://scenes/ui/GameHUD.tscn")
const AppUpdaterScript = preload("res://scripts/core/app_updater.gd")
const SimWorkerPoolScript = preload("res://scripts/core/sim_worker_pool.gd")

@export var player_starting_citizens: int = 4
@export var rival_starting_citizens: int = 4
@export var initial_seed: int = 20261213

var world_map: WorldMap
var fog_of_war: FogOfWarLayer
var projectile_pool: ProjectilePool
var camera: Camera2D
var input_controller: TouchInputController
var hud: GameHUD
var autosave_lifecycle: AutosaveLifecycle
var gemini_commander: GeminiCommander
var app_updater: AppUpdaterScript
var sim_worker_pool: SimWorkerPoolScript = SimWorkerPoolScript.new()

var player_civ: Civilization
var all_civs: Array = []
var rival_ais: Array = []
var ancient_shrines: Array = []
var ancient_ruins: Array = []
var wild_animals: Array = []
var dropped_grimoires: Array = []

var user_tactical_paused: bool = false
var sim_speed: float = 1.0
var endless_sandbox: bool = false
var match_outcome: String = "" # "", "victory", "defeat"

var _unit_textures: Dictionary = {}
var _building_textures: Dictionary = {}
var _next_citizen_id: int = 0
var _ai_tick_accum: float = 0.0
var _ai_tick_index: int = 0
var _outcome_timer: float = 0.0
var _relic_spawn_timer: float = 0.0
var world_relics: Array[Dictionary] = [] # [{ "pos": Vector2, "legendary_id": String, "name": String }]
var _seed_rng := RandomNumberGenerator.new()


func _ready() -> void:
	# Simulation nodes inherit PAUSABLE from GameManager; camera/HUD/input/autosave override ALWAYS.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_seed_rng.randomize()
	_unit_textures = PixelAtlasFactory.build_all_unit_textures()
	_building_textures = PixelAtlasFactory.build_all_building_textures()

	world_map = WORLD_MAP_SCENE.instantiate()
	add_child(world_map)

	projectile_pool = ProjectilePool.new()
	projectile_pool.name = "ProjectilePool"
	add_child(projectile_pool)

	fog_of_war = FogOfWarLayer.new()
	fog_of_war.name = "FogOfWarLayer"
	add_child(fog_of_war)

	camera = Camera2D.new()
	camera.name = "MainCamera"
	camera.process_mode = Node.PROCESS_MODE_ALWAYS
	camera.zoom = Vector2(2.0, 2.0)
	camera.position_smoothing_enabled = false
	add_child(camera)
	camera.make_current()

	input_controller = TouchInputController.new()
	input_controller.name = "TouchInputController"
	add_child(input_controller)

	hud = GAME_HUD_SCENE.instantiate()
	add_child(hud)

	autosave_lifecycle = AutosaveLifecycle.new()
	autosave_lifecycle.name = "AutosaveLifecycle"
	autosave_lifecycle.game_manager_ref = self
	add_child(autosave_lifecycle)

	gemini_commander = GeminiCommander.new()
	gemini_commander.name = "GeminiCommander"
	add_child(gemini_commander)

	input_controller.selection_changed.connect(hud.update_selection)
	input_controller.building_selected.connect(hud.update_selected_building)
	input_controller.resource_inspected.connect(hud.update_inspected_resource)
	input_controller.box_mode_changed.connect(hud.set_box_mode_visual)
	input_controller.placement_mode_changed.connect(hud.update_placement_bar)
	input_controller.spell_targeting_changed.connect(hud.update_spell_confirm_bar)
	input_controller.radial_hold_opened.connect(_on_radial_hold_opened)
	input_controller.radial_hold_dragged.connect(func(pos: Vector2) -> void: hud.radial_menu.update_pointer(pos))
	input_controller.radial_hold_released.connect(func(pos: Vector2) -> void: hud.radial_menu.release_and_execute(pos))
	hud.radial_action_requested.connect(_on_radial_action_requested)

	hud.new_island_requested.connect(_on_new_island_requested)
	hud.return_auto_requested.connect(input_controller.release_selected_to_auto)
	hud.select_all_requested.connect(input_controller.select_all_citizens)
	hud.deselect_requested.connect(input_controller.clear_selection)
	hud.build_selected.connect(input_controller.begin_building_placement)
	hud.confirm_build_requested.connect(input_controller.confirm_building_placement)
	hud.cancel_build_requested.connect(input_controller.cancel_building_placement)
	hud.train_unit_role_requested.connect(_on_train_unit_role_requested)
	hud.upgrade_building_requested.connect(_on_upgrade_building_requested)
	hud.unlock_node_requested.connect(_on_unlock_node_requested)
	hud.recruit_specialist_requested.connect(_on_recruit_specialist_requested)
	hud.research_tech_requested.connect(_on_research_tech_requested)
	hud.advance_era_requested.connect(_on_advance_era_requested)
	hud.miracle_selected.connect(_on_miracle_selected)
	hud.spell_selected.connect(_on_spell_selected)
	hud.confirm_spell_requested.connect(input_controller.confirm_spell_cast)
	hud.cancel_spell_requested.connect(input_controller.cancel_spell_targeting)
	hud.speed_selected.connect(set_simulation_speed)
	hud.continue_sandbox_requested.connect(continue_endless_sandbox)
	hud.minimap_jump_requested.connect(input_controller.jump_camera_to_world)
	hud.force_council_requested.connect(gemini_commander.request_council_now)
	hud.gemini_settings_saved.connect(_on_gemini_settings_saved)
	hud.gemini_test_requested.connect(gemini_commander.send_test_connection)

	gemini_commander.status_changed.connect(hud.set_ai_status_badge)
	gemini_commander.proclamation_issued.connect(_on_proclamation_issued)
	gemini_commander.test_connection_finished.connect(hud.set_gemini_test_result)

	app_updater = AppUpdaterScript.new()
	app_updater.name = "AppUpdater"
	add_child(app_updater)
	app_updater.update_available.connect(hud.show_update_available_modal)
	hud.update_download_requested.connect(app_updater.open_update_download)
	app_updater.call_deferred("check_for_updates")

	start_new_island(initial_seed)
	hud.sync_gemini_settings(gemini_commander.get_settings_dict())
	hud.set_ai_status_badge(gemini_commander.last_status_text)

	print("PAX_PHASE5_READY: map=%dx%d civs=%d resources=%d spells=%d minimap=ok player_home=%s" % [
		world_map.map_width,
		world_map.map_height,
		all_civs.size(),
		world_map.resources.size(),
		SpellCatalog.get_all_ids().size(),
		str(player_civ.home_cell),
	])


func _process(delta: float) -> void:
	# Multi-core spatial enemy scanning (WorkerThreadPool across all CPU cores at 4 Hz)
	if sim_worker_pool != null:
		sim_worker_pool.tick_enemy_scans(delta, all_civs, world_map)

	# Centralized civilization & citizen tick loop (avoids 500+ separate Godot C++ _process dispatches)
	for civ_var in all_civs:
		var civ: Civilization = civ_var
		if civ != null:
			civ.tick_civilization(delta)
			for c_var in civ.citizens:
				if is_instance_valid(c_var):
					(c_var as Citizen).tick_citizen(delta)

	# Stagger rival CivTacticalAI ticks (~1 Hz per rival civ)
	if not rival_ais.is_empty():
		var step_interval: float = 1.0 / float(rival_ais.size())
		_ai_tick_accum += delta
		if _ai_tick_accum >= step_interval:
			_ai_tick_accum -= step_interval
			var ai: CivTacticalAI = rival_ais[_ai_tick_index % rival_ais.size()]
			ai.tick_tactical(all_civs)
			_ai_tick_index = (_ai_tick_index + 1) % rival_ais.size()

	_outcome_timer += delta
	if _outcome_timer >= 1.0:
		_outcome_timer = 0.0
		check_match_outcome()
		check_world_relic_pickups()
		check_ancient_ruin_pickups()

	_relic_spawn_timer += delta
	if _relic_spawn_timer >= 75.0:
		_relic_spawn_timer = 0.0
		if world_relics.size() < 2:
			spawn_world_relic()


func set_simulation_speed(mult: float) -> void:
	if mult <= 0.0:
		user_tactical_paused = true
		sim_speed = 0.0
		get_tree().paused = true
	else:
		user_tactical_paused = false
		sim_speed = clampf(mult, 0.5, 8.0)
		Engine.time_scale = sim_speed
		get_tree().paused = false
	if hud != null:
		hud.set_speed_visual(sim_speed, user_tactical_paused)


func check_match_outcome() -> String:
	if endless_sandbox or not match_outcome.is_empty() or player_civ == null:
		return match_outcome
	if not player_civ.is_alive():
		match_outcome = "defeat"
		hud.show_outcome_modal("defeat")
		return match_outcome

	var any_rival_alive: bool = false
	for c_var in all_civs:
		var c: Civilization = c_var
		if c != null and c != player_civ and c.is_alive():
			any_rival_alive = true
			break
	if not any_rival_alive:
		match_outcome = "victory"
		hud.show_outcome_modal("victory")
	return match_outcome


func continue_endless_sandbox() -> void:
	endless_sandbox = true
	if hud != null:
		hud.hide_outcome_modal()


func start_new_island(seed_val: int) -> void:
	set_simulation_speed(1.0)
	endless_sandbox = false
	match_outcome = ""
	if hud != null:
		hud.hide_outcome_modal()

	if world_map.entity_layer != null:
		for child in world_map.entity_layer.get_children():
			child.queue_free()
	if projectile_pool != null:
		projectile_pool.clear_all()

	all_civs.clear()
	rival_ais.clear()
	ancient_shrines.clear()
	ancient_ruins.clear()
	wild_animals.clear()
	dropped_grimoires.clear()
	world_relics.clear()
	_next_citizen_id = 0
	_ai_tick_accum = 0.0
	_ai_tick_index = 0
	_outcome_timer = 0.0
	_relic_spawn_timer = 0.0

	world_map.generate_world(seed_val)
	var total_civs: int = 1 + CivArchetypes.RIVAL_PRESETS.size()
	var spawns: Array[Vector2i] = world_map.find_multi_civ_spawns(total_civs)

	var p_preset: Dictionary = CivArchetypes.PLAYER_PRESET
	player_civ = _create_civ(
		str(p_preset["id"]),
		str(p_preset["name"]),
		p_preset["color"],
		spawns[0],
		str(p_preset["archetype"]),
		player_starting_citizens
	)

	for i in range(CivArchetypes.RIVAL_PRESETS.size()):
		var rp: Dictionary = CivArchetypes.RIVAL_PRESETS[i]
		var rival: Civilization = _create_civ(
			str(rp["id"]),
			str(rp["name"]),
			rp["color"],
			spawns[i + 1],
			str(rp["archetype"]),
			rival_starting_citizens
		)
		var ai := CivTacticalAI.new()
		ai.setup(rival, world_map, Callable(self, "place_building"), Callable(self, "execute_spell"), Callable(self, "execute_miracle"), Callable(self, "upgrade_building_for_civ"))
		rival_ais.append(ai)

	_spawn_ancient_shrines(3)
	_spawn_ancient_ruins(6)
	_spawn_wild_animals(12)
	world_map.wild_animals_ref = wild_animals
	if fog_of_war != null:
		fog_of_war.setup(world_map, player_civ, all_civs, ancient_ruins, wild_animals)

	input_controller.setup(camera, world_map, player_civ, all_civs, Callable(self, "place_building"), Callable(self, "execute_spell"), Callable(self, "execute_miracle"), ancient_shrines, ancient_ruins, wild_animals)
	gemini_commander.setup(world_map, all_civs, rival_ais)
	hud.bind_civilization(player_civ, all_civs, rival_ais)
	hud.bind_minimap(world_map, camera, all_civs)
	hud.update_selection([])


func _create_civ(c_id: String, c_name: String, color: Color, home_cell: Vector2i, archetype: String, start_units: int) -> Civilization:
	var civ := Civilization.new()
	civ.setup(c_id, c_name, color, home_cell, archetype)
	civ.spawn_citizen_callable = Callable(self, "spawn_citizen_for_civ")
	civ.promote_citizen_callable = Callable(self, "promote_citizen_role")
	civ.summon_golem_callable = Callable(self, "summon_golem_for_civ")
	civ.drop_grimoire_callable = Callable(self, "spawn_dropped_grimoire")
	civ.chronicle_notice.connect(_on_civ_chronicle_notice)
	civ.eureka_sparked.connect(_on_civ_eureka_sparked)
	civ.research_completed.connect(_on_civ_research_completed)
	all_civs.append(civ)

	place_building(civ, "town_hall", home_cell, true)

	for i in range(start_units):
		spawn_citizen_for_civ(civ, "worker")
	spawn_citizen_for_civ(civ, "scout")

	return civ


func place_building(civ: Civilization, b_id: String, origin_cell: Vector2i, free_and_complete: bool = false) -> Building:
	var def: Dictionary = BuildingCatalog.get_def(b_id)
	if def.is_empty():
		return null
	var fp: Vector2i = def["size"]
	if not world_map.can_place_building(origin_cell, fp):
		return null
	if not free_and_complete:
		var cost: Dictionary = def["cost"]
		if not civ.spend_cost(cost):
			return null

	var b: Building = BUILDING_SCENE.instantiate()
	b.name = "%s_%s_%d_%d" % [civ.civ_id, b_id, origin_cell.x, origin_cell.y]
	world_map.entity_layer.add_child(b)
	var tex_dict: Dictionary = _building_textures.get(b_id, _building_textures["house"])
	b.setup(b_id, civ, world_map, projectile_pool, origin_cell, tex_dict, free_and_complete, all_civs)
	return b


func spawn_citizen_for_civ(civ: Civilization, role: String = "worker") -> Citizen:
	var spawn_offsets: Array[Vector2i] = [
		Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(2, 0), Vector2i(2, 1),
		Vector2i(0, -1), Vector2i(1, -1), Vector2i(0, 2), Vector2i(1, 2),
		Vector2i(-1, -1), Vector2i(2, 2), Vector2i(-1, 2), Vector2i(2, -1),
	]
	var offset: Vector2i = spawn_offsets[civ.citizens.size() % spawn_offsets.size()]
	var spawn_cell: Vector2i = world_map.find_nearest_walkable(civ.home_cell + offset, Vector2.ZERO, 5)
	if spawn_cell.x < 0:
		spawn_cell = civ.home_cell
	return spawn_unit_at_world(civ, role, world_map.cell_to_world(spawn_cell))


func spawn_unit_at_world(civ: Civilization, role: String, target_world: Vector2) -> Citizen:
	var cell: Vector2i = world_map.find_nearest_walkable(world_map.world_to_cell(target_world), target_world, 5)
	if cell.x < 0:
		cell = civ.home_cell
	var citizen: Citizen = CITIZEN_SCENE.instantiate()
	var cid: int = _next_citizen_id
	_next_citizen_id += 1
	citizen.name = "%s_%s_%d" % [civ.civ_id, role, cid]
	world_map.entity_layer.add_child(citizen)

	var tex_dict: Dictionary = _unit_textures.get(role, _unit_textures["worker"])
	citizen.managed_by_game_manager = true
	citizen.set_process(false)
	citizen.setup(cid, civ, world_map, world_map.cell_to_world(cell), tex_dict, projectile_pool, all_civs, role)
	civ.citizens.append(citizen)
	civ.stockpiles_changed.emit(civ)
	return citizen


func promote_citizen_role(citizen: Node2D, new_role: String) -> void:
	if not is_instance_valid(citizen) or not citizen.has_method("apply_role"):
		return
	var tex_dict: Dictionary = _unit_textures.get(new_role, _unit_textures["worker"])
	citizen.call("apply_role", new_role, tex_dict)


func summon_golem_for_civ(civ: Civilization) -> Citizen:
	var golem: Citizen = spawn_citizen_for_civ(civ, "stone_golem")
	if golem != null and projectile_pool != null:
		projectile_pool.spawn_burst(golem.global_position, 18.0, Color("e68cf7"))
	return golem


func execute_spell(civ: Civilization, spell_id: String, target_world: Vector2, selected_units: Array = []) -> bool:
	if civ == null or not SpellCatalog.has_spell(spell_id):
		return false

	if spell_id == "fertility_blessing":
		var sprouted: int = civ.cast_fertility_blessing(world_map)
		if sprouted > 0 or civ.get_spell_cooldown("fertility_blessing") > 0.0:
			if projectile_pool != null:
				projectile_pool.spawn_burst(civ.get_drop_off_world_pos(), 48.0, Color("6da34d"))
			return true
		return false

	if not civ.spend_and_start_spell_cooldown(spell_id):
		return false

	match spell_id:
		"sanctuary_ward":
			_apply_sanctuary_ward(civ, target_world)
		"meteor_strike":
			_apply_meteor_strike(civ, target_world)
		"mass_blink":
			_apply_mass_blink(civ, target_world, selected_units)
		"divine_smite":
			_apply_divine_smite(civ, target_world)
		"radiant_avatar":
			var av: Citizen = spawn_unit_at_world(civ, "radiant_avatar", target_world)
			if av != null and projectile_pool != null:
				projectile_pool.spawn_pillar_fx(av.global_position, 36.0, Color("ffdf73"))
		_:
			return false
	return true


func execute_miracle(civ: Civilization, miracle_id: String, target_world: Vector2) -> bool:
	if civ == null or not MiracleCatalog.has_miracle(miracle_id):
		return false
	if not civ.spend_and_start_miracle_cooldown(miracle_id):
		return false

	var answered_impact: bool = false
	match miracle_id:
		"bountiful_harvest":
			var origin: Vector2i = civ.home_cell
			var sprouted: int = 0
			for dy in range(-7, 8):
				for dx in range(-7, 8):
					if sprouted >= 8:
						break
					var c := origin + Vector2i(dx, dy)
					if c.distance_to(origin) >= 3.0 and world_map.is_walkable(c) and not world_map.has_resource(c):
						if ((dx * 13 + dy * 7) & 3) == 0:
							world_map.spawn_resource_at(c, WorldMap.ResourceTile.BERRY if (sprouted % 2 == 0) else WorldMap.ResourceTile.TREE)
							sprouted += 1
			civ.deposit_resource("food", 20)
			for c_var in civ.citizens:
				if is_instance_valid(c_var):
					var c: Citizen = c_var
					c.heal(20.0)
			if projectile_pool != null:
				projectile_pool.spawn_burst(civ.get_drop_off_world_pos(), 52.0, Color("6da34d"))
				projectile_pool.spawn_rising_motes(civ.get_drop_off_world_pos(), 48.0, Color("6da34d"), "spark", 18)
			answered_impact = true
		"mend":
			var r_m: float = 56.0
			if projectile_pool != null:
				projectile_pool.spawn_burst(target_world, r_m, Color("4fd1b5"))
				projectile_pool.spawn_rising_motes(target_world, r_m, Color("4fd1b5"), "cross", 16)
			for c_var in civ.citizens:
				if is_instance_valid(c_var):
					var c: Citizen = c_var
					if c.global_position.distance_to(target_world) <= r_m:
						if c.hp < c.max_hp:
							answered_impact = true
						c.heal(40.0)
			for b_var in civ.buildings:
				if is_instance_valid(b_var):
					var b: Building = b_var
					if b.global_position.distance_to(target_world) <= r_m + 12.0:
						if b.hp < b.max_hp:
							answered_impact = true
						b.repair_damage(40.0)
		"gentle_rain":
			var r_g: float = 72.0
			var center_c: Vector2i = world_map.world_to_cell(target_world)
			var planted: int = 0
			for dy in range(-4, 5):
				for dx in range(-4, 5):
					if planted >= 6:
						break
					var cell := center_c + Vector2i(dx, dy)
					if world_map.is_walkable(cell) and not world_map.has_resource(cell) and ((dx + dy) & 1) == 0:
						world_map.spawn_resource_at(cell, WorldMap.ResourceTile.TREE)
						planted += 1
			for c_var in civ.citizens:
				if is_instance_valid(c_var):
					var c: Citizen = c_var
					if c.global_position.distance_to(target_world) <= r_g:
						c.heal(15.0)
			if projectile_pool != null:
				projectile_pool.spawn_rain_fx(target_world, r_g, 2.4)
			answered_impact = planted > 0
		"inspire":
			var r_i: float = 64.0
			if projectile_pool != null:
				projectile_pool.spawn_burst(target_world, r_i, Color("ffdf73"))
				projectile_pool.spawn_rising_motes(target_world, r_i, Color("ffdf73"), "spark", 18)
			for c_var in civ.citizens:
				if is_instance_valid(c_var):
					var c: Citizen = c_var
					if c.global_position.distance_to(target_world) <= r_i:
						c.inspired_timer = maxf(c.inspired_timer, 12.0)
						answered_impact = true
		"sanctuary_ward":
			_apply_sanctuary_ward(civ, target_world)
			answered_impact = true
		"divine_smite":
			_apply_divine_smite(civ, target_world)
			answered_impact = true
		"earthquake":
			var r_eq: float = 72.0
			if projectile_pool != null:
				projectile_pool.spawn_quake_fx(target_world, r_eq)
			for other_var in all_civs:
				var other: Civilization = other_var
				if other == null or other == civ:
					continue
				for b_var in other.buildings.duplicate():
					if is_instance_valid(b_var):
						var b: Building = b_var
						if b.global_position.distance_to(target_world) <= r_eq + 12.0:
							b.take_damage(220.0, null)
							answered_impact = true
				for u_var in other.citizens.duplicate():
					if is_instance_valid(u_var):
						var u: Citizen = u_var
						if u.global_position.distance_to(target_world) <= r_eq:
							u.stun_timer = maxf(u.stun_timer, 3.5)
							u.take_damage(20.0, null)
							answered_impact = true
		"great_flood":
			var r_fl: float = 68.0
			if projectile_pool != null:
				projectile_pool.spawn_wave_fx(target_world, r_fl)
			world_map.flood_cells_to_mud(world_map.world_to_cell(target_world), 3)
			for other_var in all_civs:
				var other: Civilization = other_var
				if other == null or other == civ:
					continue
				for u_var in other.citizens.duplicate():
					if is_instance_valid(u_var):
						var u: Citizen = u_var
						if u.global_position.distance_to(target_world) <= r_fl:
							var push: Vector2 = (u.global_position - target_world).normalized()
							if push == Vector2.ZERO:
								push = Vector2.RIGHT
							var dest_c: Vector2i = world_map.find_nearest_walkable(world_map.world_to_cell(u.global_position + push * 72.0), u.global_position, 5)
							if dest_c.x >= 0:
								u.global_position = world_map.cell_to_world(dest_c)
							u.slow_timer = maxf(u.slow_timer, 5.0)
							u.take_damage(25.0, null)
							answered_impact = true
		"resurrection":
			if projectile_pool != null:
				projectile_pool.spawn_pillar_fx(target_world, 34.0, Color("f2efe9"))
				projectile_pool.spawn_rising_motes(target_world, 42.0, Color("fff4c2"), "soul", 18)
			var revived: int = 0
			while revived < 2 and civ.citizens.size() < civ.pop_cap and not civ.recent_fallen.is_empty():
				var entry: Dictionary = civ.recent_fallen.pop_back()
				var rev_role: String = str(entry.get("role", "soldier"))
				var spawned: Citizen = spawn_unit_at_world(civ, rev_role, target_world)
				if spawned != null:
					spawned.hp = maxf(10.0, spawned.max_hp * 0.60)
					revived += 1
			answered_impact = revived > 0
		"radiant_avatar":
			var av: Citizen = spawn_unit_at_world(civ, "radiant_avatar", target_world)
			if av != null and projectile_pool != null:
				projectile_pool.spawn_pillar_fx(av.global_position, 36.0, Color("ffdf73"))
				projectile_pool.spawn_rising_motes(av.global_position, 28.0, Color("ffdf73"), "spark", 14)
			answered_impact = av != null
		"divine_judgment":
			var r_dj: float = 84.0
			if projectile_pool != null:
				projectile_pool.spawn_judgment_barrage(target_world, r_dj, civ, all_civs)
			answered_impact = true
		"age_of_miracles":
			civ.age_of_miracles_timer = 15.0
			if projectile_pool != null:
				projectile_pool.spawn_burst(civ.get_drop_off_world_pos(), 72.0, Color("fff4c2"))
				projectile_pool.spawn_rising_motes(civ.get_drop_off_world_pos(), 64.0, Color("fff4c2"), "spark", 22)
			answered_impact = true
		"ascension":
			if projectile_pool != null:
				projectile_pool.spawn_pillar_fx(civ.get_drop_off_world_pos(), 84.0, Color("ffdf73"))
				projectile_pool.spawn_rising_motes(civ.get_drop_off_world_pos(), 78.0, Color("ffdf73"), "spark", 26)
			for c_var in civ.citizens:
				if is_instance_valid(c_var):
					var c: Citizen = c_var
					c.hp = c.max_hp
					c.inspired_timer = 20.0
			for b_var in civ.buildings:
				if is_instance_valid(b_var):
					var b: Building = b_var
					b.hp = b.max_hp
			answered_impact = true
		_:
			return false

	if answered_impact:
		civ.apply_fp_event("miracle_answered")
	return true


func _apply_sanctuary_ward(civ: Civilization, center: Vector2) -> void:
	var radius: float = 68.0
	if projectile_pool != null:
		projectile_pool.spawn_sanctuary_zone(center, radius, civ, 8.0)
		projectile_pool.spawn_burst(center, radius, Color("4fd1b5"))
	for c_var in civ.citizens:
		if is_instance_valid(c_var):
			var c: Citizen = c_var
			if c.global_position.distance_to(center) <= radius:
				c.heal(55.0)
	for b_var in civ.buildings:
		if is_instance_valid(b_var):
			var b: Building = b_var
			if b.global_position.distance_to(center) <= radius + 12.0:
				b.repair_damage(55.0)
	# Repel & damage enemy raiders inside the Sanctuary
	for other_var in all_civs:
		var other: Civilization = other_var
		if other == null or other == civ:
			continue
		for u_var in other.citizens:
			if is_instance_valid(u_var):
				var u: Citizen = u_var
				var d: float = u.global_position.distance_to(center)
				if d <= radius:
					var push_dir: Vector2 = (u.global_position - center).normalized()
					if push_dir == Vector2.ZERO:
						push_dir = Vector2.RIGHT
					var push_cell: Vector2i = world_map.find_nearest_walkable(world_map.world_to_cell(u.global_position + push_dir * 32.0), u.global_position, 3)
					if push_cell.x >= 0:
						u.global_position = world_map.cell_to_world(push_cell)
					u.take_damage(18.0, null)


func _apply_meteor_strike(civ: Civilization, center: Vector2) -> void:
	var core_r: float = 56.0
	var outer_r: float = 76.0
	if projectile_pool != null:
		projectile_pool.spawn_pillar_fx(center, core_r, Color("f07c38"))
		projectile_pool.spawn_burst(center, outer_r, Color("f07c38"))

	# Clear natural trees/rocks inside impact crater
	var center_cell: Vector2i = world_map.world_to_cell(center)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var c := center_cell + Vector2i(dx, dy)
			if world_map.has_resource(c):
				var rk: String = world_map.get_resource_key(c)
				if rk != "mana" and rk != "devotion":
					world_map.clear_resource_cell(c)

	for other_var in all_civs:
		var other: Civilization = other_var
		if other == null or other == civ:
			continue
		var enemy_units: Array = other.citizens.duplicate()
		for u_var in enemy_units:
			if is_instance_valid(u_var):
				var u: Citizen = u_var
				var d: float = u.global_position.distance_to(center)
				if d <= outer_r:
					u.take_damage(95.0 if d <= core_r else 48.0, null)
		var enemy_blds: Array = other.buildings.duplicate()
		for b_var in enemy_blds:
			if is_instance_valid(b_var):
				var b: Building = b_var
				var d: float = b.global_position.distance_to(center)
				if d <= outer_r + 12.0:
					b.take_damage(120.0 if d <= core_r + 8.0 else 60.0, null)


func _apply_mass_blink(civ: Civilization, target_world: Vector2, selected_units: Array) -> void:
	var squad: Array = []
	for u_var in selected_units:
		if is_instance_valid(u_var) and u_var.get("civ") == civ:
			squad.append(u_var)
	if squad.is_empty():
		for c_var in civ.citizens:
			if is_instance_valid(c_var) and str(c_var.get("role")) != "worker":
				squad.append(c_var)
				if squad.size() >= 6:
					break
	if squad.is_empty():
		return

	var dest_center: Vector2i = world_map.find_nearest_walkable(world_map.world_to_cell(target_world), target_world, 5)
	if dest_center.x < 0:
		return

	if projectile_pool != null:
		projectile_pool.spawn_burst(squad[0].global_position, 32.0, Color("e68cf7"))
		projectile_pool.spawn_burst(world_map.cell_to_world(dest_center), 40.0, Color("e68cf7"))

	var offsets: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1),
	]
	for i in range(squad.size()):
		var c: Citizen = squad[i]
		var slot_cell: Vector2i = world_map.find_nearest_walkable(dest_center + offsets[i % offsets.size()], target_world, 3)
		if slot_cell.x < 0:
			slot_cell = dest_center
		c.global_position = world_map.cell_to_world(slot_cell)
		c.current_path = PackedVector2Array()
		c.path_index = 0
		c.state = Citizen.State.IDLE


func _apply_divine_smite(civ: Civilization, center: Vector2) -> void:
	# Precision radiant lightning bolt: strikes the strongest enemy unit in a tight radius for heavy single-target dmg + stun
	var radius: float = 28.0
	var primary_target: Citizen = null
	var highest_hp: float = -1.0
	for other_var in all_civs:
		var other: Civilization = other_var
		if other == null or other == civ:
			continue
		for u_var in other.citizens:
			if is_instance_valid(u_var):
				var u: Citizen = u_var
				if u.global_position.distance_to(center) <= radius + 12.0 and u.hp > highest_hp:
					highest_hp = u.hp
					primary_target = u

	var strike_pos: Vector2 = primary_target.global_position if primary_target != null else center
	if projectile_pool != null:
		projectile_pool.spawn_lightning_bolt(strike_pos, radius, Color("ffdf73"))

	for c_var in civ.citizens:
		if is_instance_valid(c_var):
			var c: Citizen = c_var
			if c.global_position.distance_to(strike_pos) <= radius + 8.0:
				c.heal(30.0)

	if primary_target != null and is_instance_valid(primary_target):
		primary_target.stun_timer = maxf(primary_target.stun_timer, 1.5)
		primary_target.take_damage(125.0, null)

	for other_var in all_civs:
		var other: Civilization = other_var
		if other == null or other == civ:
			continue
		for u_var in other.citizens.duplicate():
			if is_instance_valid(u_var) and u_var != primary_target:
				var u: Citizen = u_var
				if u.global_position.distance_to(strike_pos) <= radius:
					u.take_damage(35.0, null)
		if primary_target == null:
			for b_var in other.buildings.duplicate():
				if is_instance_valid(b_var):
					var b: Building = b_var
					if b.global_position.distance_to(strike_pos) <= radius + 8.0:
						b.take_damage(45.0, null)


func build_autosave_snapshot() -> Dictionary:
	var civ_entries: Array = []
	for civ_var in all_civs:
		var civ: Civilization = civ_var
		if civ == null:
			continue
		var b_list: Array = []
		for b_var in civ.buildings:
			if is_instance_valid(b_var):
				var b: Building = b_var
				b_list.append({
					"id": b.building_id,
					"cell": [b.origin_cell.x, b.origin_cell.y],
					"hp": b.hp,
					"constructed": b.is_constructed,
				})
		var u_list: Array = []
		for c_var in civ.citizens:
			if is_instance_valid(c_var):
				var c: Citizen = c_var
				u_list.append({
					"role": c.role,
					"pos": [roundi(c.global_position.x), roundi(c.global_position.y)],
					"hp": roundi(c.hp),
					"hunger": roundi(c.hunger),
				})
		civ_entries.append({
			"civ_id": civ.civ_id,
			"name": civ.civ_name,
			"archetype": civ.archetype,
			"pop_cap": civ.pop_cap,
			"stockpiles": civ.stockpiles.duplicate(),
			"unlocked_nodes": civ.unlocked_nodes.keys(),
			"active_synergies": civ.active_synergies.duplicate(),
			"current_era": civ.current_era,
			"researched_techs": civ.researched_techs.keys(),
			"discovered_ideas": civ.discovered_ideas.duplicate(true),
			"active_research_id": civ.active_research_id,
			"research_progress": civ.research_progress.duplicate(),
			"faith_points": roundf(civ.faith_points),
			"spell_archive": civ.spell_archive.duplicate(true),
			"lost_lore": civ.lost_lore.duplicate(true),
			"path_investments": civ.path_investments.duplicate(),
			"alignment": civ.alignment_state.duplicate(true),
			"buildings": b_list,
			"citizens": u_list,
		})
	return {
		"version": 6,
		"seed": world_map.current_seed,
		"endless_sandbox": endless_sandbox,
		"saved_at_unix": Time.get_unix_time_from_system(),
		"civs": civ_entries,
	}


func _on_miracle_selected(miracle_id: String) -> void:
	if player_civ == null or not player_civ.can_cast_miracle(miracle_id):
		return
	var def: Dictionary = MiracleCatalog.get_def(miracle_id)
	if bool(def.get("targeted", false)):
		input_controller.begin_miracle_targeting(miracle_id)
	else:
		execute_miracle(player_civ, miracle_id, player_civ.get_drop_off_world_pos())


func _on_spell_selected(spell_id: String) -> void:
	if player_civ == null or not player_civ.can_cast_spell(spell_id):
		return
	var def: Dictionary = SpellCatalog.get_def(spell_id)
	if bool(def.get("targeted", false)):
		input_controller.begin_spell_targeting(spell_id)
	else:
		execute_spell(player_civ, spell_id, player_civ.get_drop_off_world_pos(), input_controller.selected_citizens)


func _on_train_militia_requested() -> void:
	if player_civ != null:
		player_civ.try_train_military(true)


func _on_train_unit_role_requested(role_id: String) -> void:
	if player_civ == null:
		return
	var trainer: Building = null
	if input_controller != null and is_instance_valid(input_controller.selected_building):
		var sb: Node2D = input_controller.selected_building
		var sb_id: String = str(sb.get("building_id"))
		if (sb_id == "training_grounds" or sb_id == "barracks" or sb_id == "mech_bay") and sb is Building:
			trainer = sb
	if trainer == null:
		for b_var in player_civ.buildings:
			if is_instance_valid(b_var) and b_var is Building and bool(b_var.get("is_constructed")):
				var bid: String = str(b_var.get("building_id"))
				if bid == "training_grounds" or bid == "barracks" or bid == "mech_bay":
					trainer = b_var
					break
	if trainer != null:
		trainer.queue_unit_training(role_id)


func upgrade_building_for_civ(building: Node2D) -> bool:
	if not is_instance_valid(building) or not (building is Building):
		return false
	var b: Building = building
	var target_id: String = b.get_upgrade_target_id()
	if target_id.is_empty():
		return false
	var new_tex: Dictionary = _building_textures.get(target_id, {})
	return b.upgrade_in_place(new_tex)


func _on_upgrade_building_requested(building: Node2D) -> void:
	if upgrade_building_for_civ(building):
		var b: Building = building as Building
		if player_civ != null and b != null:
			player_civ.chronicle_notice.emit(player_civ, "Upgraded to %s!" % b.display_name)
		if hud != null:
			hud.update_selected_building(b)


func _on_unlock_node_requested(node_id: String) -> void:
	if player_civ != null:
		player_civ.try_unlock_node(node_id)


func _on_recruit_specialist_requested(spec_role: String) -> void:
	if player_civ != null:
		player_civ.try_recruit_specialist(spec_role, true)


func _on_research_tech_requested(tech_id: String) -> void:
	if player_civ != null:
		if tech_id.is_empty():
			player_civ.pause_active_research()
		else:
			player_civ.set_active_research(tech_id)


func _on_civ_eureka_sparked(civ: Civilization, tech_id: String, citizen: Node2D, _trigger_action: String) -> void:
	# Grant immediate underpowered "free sample" in the world to build hype before research finishes
	_grant_eureka_free_sample(civ, tech_id, citizen)

	if civ != player_civ:
		return
	var is_idea: bool = EraCatalog.is_idea(tech_id)
	var vfx_col: Color = Color("e68cf7") if is_idea else Color("ffdf73")
	if projectile_pool != null:
		var pos: Vector2 = citizen.global_position if is_instance_valid(citizen) else civ.get_drop_off_world_pos()
		projectile_pool.spawn_burst(pos, 30.0, vfx_col)
		projectile_pool.spawn_rising_motes(pos, 26.0, vfx_col, "spark", 18)
	if hud != null:
		var c_name: String = ""
		if is_instance_valid(citizen):
			c_name = str(citizen.get("citizen_name"))
		if c_name.is_empty() and not civ.citizens.is_empty() and is_instance_valid(civ.citizens[0]):
			c_name = str(civ.citizens[0].get("citizen_name"))
		hud.show_eureka_banner(tech_id, c_name)


func _grant_eureka_free_sample(civ: Civilization, tech_id: String, inventor: Node2D) -> void:
	if civ == null:
		return
	var target_c: Citizen = inventor as Citizen if is_instance_valid(inventor) and inventor is Citizen else null
	if target_c == null:
		for c_var in civ.citizens:
			if is_instance_valid(c_var) and c_var is Citizen:
				target_c = c_var
				break

	match tech_id:
		"stone_tools":
			if target_c != null:
				target_c.has_stone_tools_sample = true
				target_c.queue_redraw()
		"controlled_fire":
			if target_c != null:
				target_c.has_torch_sample = true
				target_c.refresh_stats_from_civ(false)
			if is_instance_valid(civ.town_hall):
				civ.town_hall.queue_redraw()
		"domestication":
			# Tame the nearest wild animal (or spawn a small tame companion) and send it trotting to Town Hall!
			var spawn_pos: Vector2 = target_c.global_position if target_c != null else civ.get_drop_off_world_pos() + Vector2(28, 10)
			var nearest_a: WildAnimal = null
			var best_d: float = 220.0
			for a_var in wild_animals:
				if is_instance_valid(a_var) and a_var is WildAnimal:
					var d: float = (a_var as Node2D).global_position.distance_to(spawn_pos)
					if d < best_d:
						best_d = d
						nearest_a = a_var
			if nearest_a != null:
				spawn_pos = nearest_a.global_position
				wild_animals.erase(nearest_a)
				nearest_a.queue_free()
			var tame_pup: Citizen = spawn_citizen_for_civ(civ, "dog")
			if tame_pup != null:
				tame_pup.is_tame_sample = true
				tame_pup.global_position = spawn_pos
				tame_pup.refresh_stats_from_civ(true)
				tame_pup.issue_move_order(civ.get_drop_off_world_pos() + Vector2(18, 12))
		"foraging":
			if world_map != null:
				world_map.sprout_fertility_flora(civ.home_cell, 4, 2)


func _on_civ_research_completed(civ: Civilization, tech_id: String) -> void:
	if is_instance_valid(civ.town_hall):
		civ.town_hall.queue_redraw()
	if civ != player_civ:
		return
	if projectile_pool != null:
		var pos: Vector2 = civ.get_drop_off_world_pos()
		projectile_pool.spawn_burst(pos, 36.0, Color("a3c95b"))
		projectile_pool.spawn_rising_motes(pos, 32.0, Color("ffdf73"), "spark", 22)
	if hud != null:
		hud.show_invention_complete_banner(tech_id)


func _on_advance_era_requested() -> void:
	if player_civ != null:
		player_civ.advance_era()


func _on_proclamation_issued(_civ_id: String, civ_name: String, banner_color: Color, stance: String, proclamation: String, source: String) -> void:
	hud.push_chronicle_message(civ_name, banner_color, stance, proclamation, source)


func _on_civ_chronicle_notice(civ: Civilization, message: String) -> void:
	if hud != null and civ != null:
		hud.push_chronicle_message(civ.civ_name, civ.banner_color, "ARCANE", message, "offline")


func spawn_dropped_grimoire(world_pos: Vector2, spell_data: Dictionary) -> DroppedGrimoire:
	if spell_data.is_empty() or world_map == null or world_map.entity_layer == null:
		return null
	var tome := DroppedGrimoire.new()
	tome.name = "DroppedGrimoire_%d" % dropped_grimoires.size()
	world_map.entity_layer.add_child(tome)
	tome.setup(world_pos, spell_data, all_civs, projectile_pool)
	dropped_grimoires.append(tome)
	return tome


func _spawn_ancient_shrines(count: int) -> void:
	var center := Vector2i(floori(float(world_map.map_width) * 0.5), floori(float(world_map.map_height) * 0.5))
	var offsets: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(-18, 12),
		Vector2i(18, -12),
		Vector2i(-14, -16),
		Vector2i(14, 16),
	]
	for i in range(mini(count, offsets.size())):
		var cell: Vector2i = world_map.find_nearest_walkable(center + offsets[i], Vector2.ZERO, 12)
		if cell.x < 0:
			continue
		var shrine := AncientShrine.new()
		shrine.name = "AncientShrine_%d" % i
		world_map.entity_layer.add_child(shrine)
		shrine.setup(cell, world_map, all_civs, projectile_pool)
		ancient_shrines.append(shrine)


func spawn_world_relic(target_cell: Vector2i = Vector2i(-1, -1), legendary_id: String = "") -> Dictionary:
	var cell: Vector2i = target_cell
	if cell.x < 0:
		var center := Vector2i(floori(float(world_map.map_width) * 0.5), floori(float(world_map.map_height) * 0.5))
		var rx: int = _seed_rng.randi_range(-28, 28)
		var ry: int = _seed_rng.randi_range(-28, 28)
		cell = world_map.find_nearest_walkable(center + Vector2i(rx, ry), Vector2.ZERO, 12)
	if cell.x < 0:
		return {}
	var leg_keys: Array[String] = ["meteor_swarm", "time_stop", "mass_blink"]
	var chosen_id: String = legendary_id if ArcaneSpellGenerator.LEGENDARY_SPELLS.has(legendary_id) else leg_keys[_seed_rng.randi() % leg_keys.size()]
	var sp: Dictionary = ArcaneSpellGenerator.get_legendary_spell(chosen_id)
	var pos: Vector2 = world_map.cell_to_world(cell)
	var relic: Dictionary = {
		"pos": pos,
		"legendary_id": chosen_id,
		"name": str(sp.get("name", chosen_id)),
	}
	world_relics.append(relic)
	if projectile_pool != null:
		projectile_pool.spawn_pillar_fx(pos, 32.0, Color("e68cf7"))
	if hud != null:
		hud.push_chronicle_message("World Event", Color("e68cf7"), "RELIC", "A Fallen Star Relic (%s) has appeared!" % str(relic["name"]), "offline")
	return relic


func check_world_relic_pickups() -> int:
	if world_relics.is_empty():
		return 0
	var claimed_count: int = 0
	var ri: int = world_relics.size() - 1
	while ri >= 0:
		var relic: Dictionary = world_relics[ri]
		var r_pos: Vector2 = relic["pos"]
		var finder: Citizen = null
		var finder_civ: Civilization = null
		for civ_var in all_civs:
			var c_civ: Civilization = civ_var
			if c_civ == null:
				continue
			for u_var in c_civ.citizens:
				if is_instance_valid(u_var):
					var u: Citizen = u_var
					if u.global_position.distance_to(r_pos) <= 28.0:
						finder = u
						finder_civ = c_civ
						break
			if finder != null:
				break
		if finder != null and finder_civ != null:
			var sp: Dictionary = ArcaneSpellGenerator.get_legendary_spell(str(relic["legendary_id"]))
			if not finder.is_magic_capable():
				finder.train_affinity(ArcaneSpellGenerator.AFFINITY_THRESHOLD)
			finder.learn_spell(sp)
			if finder_civ.count_buildings("library", false) > 0:
				finder_civ.archive_spell(sp)
			else:
				finder_civ.record_path_investment("magic", 24.0)
			if projectile_pool != null:
				projectile_pool.spawn_burst(r_pos, 40.0, Color("ffdf73"))
			finder_civ.chronicle_notice.emit(finder_civ, "Unearthed legendary spell %s!" % str(sp["name"]))
			world_relics.remove_at(ri)
			claimed_count += 1
		ri -= 1
	return claimed_count


func _on_gemini_settings_saved(p_enabled: bool, p_key: String, p_url: String, p_preset: String, p_interval: float) -> void:
	gemini_commander.save_settings(p_enabled, p_key, p_url, p_preset, p_interval)
	hud.sync_gemini_settings(gemini_commander.get_settings_dict())


func _on_radial_hold_opened(screen_pos: Vector2, world_pos: Vector2) -> void:
	var has_sel: bool = not input_controller.selected_citizens.is_empty()
	var over_wp: bool = _find_workplace_at_world(world_pos) != null
	hud.open_radial_menu(screen_pos, world_pos, has_sel, over_wp)


func _on_radial_action_requested(action_id: String, world_pos: Vector2) -> void:
	if action_id == "assign_best":
		assign_best_worker_to(world_pos)


func _find_workplace_at_world(world_pos: Vector2) -> Node2D:
	for s_var in ancient_shrines:
		if is_instance_valid(s_var) and (s_var as Node2D).global_position.distance_to(world_pos) <= 32.0:
			return s_var
	if world_map != null and player_civ != null:
		var b: Node2D = world_map.get_building_at_cell(world_map.world_to_cell(world_pos))
		if is_instance_valid(b) and b.get("civ") == player_civ and bool(b.get("is_constructed")):
			if not str(b.get("channel_currency")).is_empty():
				return b
	return null


func assign_best_worker_to(world_pos: Vector2) -> Citizen:
	if player_civ == null:
		return null
	var wp: Node2D = _find_workplace_at_world(world_pos)
	if wp == null:
		return null
	var stat_key: String = "intelligence"
	if wp is AncientShrine:
		stat_key = "faith"
	else:
		var b_id: String = str(wp.get("building_id"))
		match b_id:
			"farm":
				stat_key = "strength"
			"magic_school", "arcane_obelisk":
				stat_key = "magic_aptitude"
			"church", "wayshrine", "temple", "cathedral", "grand_basilica":
				stat_key = "faith"
			_:
				stat_key = "intelligence"
	var best_var: Node2D = player_civ.find_best_citizen_for_stat(stat_key, true)
	if not is_instance_valid(best_var):
		return null
	var best_c: Citizen = best_var
	best_c.issue_channel_order(wp)
	return best_c


func _spawn_ancient_ruins(count: int) -> void:
	if world_map == null or world_map.entity_layer == null:
		return
	var kinds: Array[String] = ["tablets", "idol", "arcane", "supplies", "tablets", "supplies"]
	var placed: Array[Vector2i] = []
	var tries: int = 0
	while placed.size() < count and tries < 220:
		tries += 1
		var cx: int = _seed_rng.randi_range(16, world_map.map_width - 17)
		var cy: int = _seed_rng.randi_range(16, world_map.map_height - 17)
		var c := Vector2i(cx, cy)
		if not world_map.is_walkable(c) or world_map.occupied_cells.has(c) or world_map.resources.has(c):
			continue
		var too_close: bool = false
		for civ_var in all_civs:
			var cv: Civilization = civ_var
			if cv != null and c.distance_to(cv.home_cell) < 14.0:
				too_close = true
				break
		if too_close:
			continue
		for prev in placed:
			if c.distance_to(prev) < 16.0:
				too_close = true
				break
		if too_close:
			continue
		var ruin := AncientRuin.new()
		ruin.name = "AncientRuin_%d" % placed.size()
		world_map.entity_layer.add_child(ruin)
		var kind: String = kinds[placed.size() % kinds.size()]
		ruin.setup(c, kind, world_map.cell_to_world(c))
		ancient_ruins.append(ruin)
		placed.append(c)


func _spawn_wild_animals(count: int) -> void:
	if world_map == null or world_map.entity_layer == null:
		return
	var placed: Array[Vector2i] = []
	var tries: int = 0
	while placed.size() < count and tries < 280:
		tries += 1
		var cx: int = _seed_rng.randi_range(14, world_map.map_width - 15)
		var cy: int = _seed_rng.randi_range(14, world_map.map_height - 15)
		var c := Vector2i(cx, cy)
		if not world_map.is_walkable(c) or world_map.occupied_cells.has(c):
			continue
		var too_close: bool = false
		for civ_var in all_civs:
			var cv: Civilization = civ_var
			if cv != null and c.distance_to(cv.home_cell) < 13.0:
				too_close = true
				break
		if too_close:
			continue
		for prev in placed:
			if c.distance_to(prev) < 9.0:
				too_close = true
				break
		if too_close:
			continue
		var animal := WildAnimal.new()
		var sp: String = "wolf" if (placed.size() % 2 == 0) else "boar"
		animal.name = "Wild_%s_%d" % [sp, placed.size()]
		animal.add_to_group("wild_animals")
		world_map.entity_layer.add_child(animal)
		animal.setup(sp, world_map, projectile_pool, world_map.cell_to_world(c), all_civs, _seed_rng.randi())
		wild_animals.append(animal)
		placed.append(c)


func check_ancient_ruin_pickups() -> int:
	var explored_now: int = 0
	for r_var in ancient_ruins:
		if not is_instance_valid(r_var):
			continue
		var ruin: AncientRuin = r_var
		if ruin.is_explored:
			continue
		var finder: Node2D = null
		for civ_var in all_civs:
			var cv: Civilization = civ_var
			if cv == null:
				continue
			for c_var in cv.citizens:
				if is_instance_valid(c_var) and c_var is Node2D:
					if (c_var as Node2D).global_position.distance_to(ruin.global_position) <= 28.0:
						finder = c_var
						break
			if finder != null:
				break
		if finder != null:
			ruin.explore_by(finder, projectile_pool)
			var finder_civ: Civilization = finder.get("civ")
			if finder_civ != null:
				finder_civ.record_eureka_action("explore_ruin", finder)
			explored_now += 1
	return explored_now


func _on_new_island_requested() -> void:
	start_new_island(_seed_rng.randi_range(1, 999999))
