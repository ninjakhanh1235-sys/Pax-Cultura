extends Node

## Automated integration test for Phase 2:
## Verifies 4-civ spawning, player building blueprints & construction + pop_cap growth,
## rival CivTacticalAI autonomous building, pooled Watchtower/Archer combat, and AutosaveLifecycle.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/Main.tscn")

var _gm: GameManager


func _ready() -> void:
	_gm = MAIN_SCENE.instantiate()
	add_child(_gm)
	Engine.time_scale = 5.0
	_run_checks()


func _run_checks() -> void:
	await get_tree().process_frame

	if _gm.all_civs.size() != 4:
		_fail("Expected 4 civilizations, got %d" % _gm.all_civs.size())
		return

	var p_civ: Civilization = _gm.player_civ
	var world: WorldMap = _gm.world_map
	var ctrl: TouchInputController = _gm.input_controller

	# Verify every civ spawned with a constructed Town Hall
	for c_var in _gm.all_civs:
		var civ: Civilization = c_var
		if civ.count_buildings("town_hall", false) != 1:
			_fail("Civ %s missing constructed Town Hall" % civ.civ_id)
			return

	# Grant test resources to player & rivals so building placement tests deterministically
	p_civ.deposit_resource("wood", 120)
	p_civ.deposit_resource("stone", 80)
	p_civ.deposit_resource("food", 60)
	for ai_var in _gm.rival_ais:
		var ai: CivTacticalAI = ai_var
		ai.civ.deposit_resource("wood", 50)
		ai.civ.deposit_resource("stone", 30)

	# 1. Test player building blueprint placement + RTS build order + completion
	var house_cell: Vector2i = _find_free_spot(world, p_civ.home_cell, Vector2i(1, 1))
	if house_cell.x < 0:
		_fail("No valid cell for player House")
		return
	var house: Building = _gm.place_building(p_civ, "house", house_cell, false)
	if house == null or house.is_constructed:
		_fail("House blueprint failed to place cleanly")
		return

	# Select 3 player workers and dispatch context "build" order on House
	ctrl.set_selected_citizens([p_civ.citizens[0], p_civ.citizens[1], p_civ.citizens[2]])
	var order_res: String = ctrl.dispatch_context_order_at_world(house.global_position)
	if order_res != "build":
		_fail("Expected context 'build' order on blueprint, got '%s'" % order_res)
		return

	# Wait 11.0 simulated seconds (~2.2s real at 5x) for construction & rival CivTacticalAI ticks
	await get_tree().create_timer(11.0, true, false, false).timeout

	if not is_instance_valid(house) or not house.is_constructed:
		_fail("Player House blueprint did not finish construction (progress=%.1f/%.1f)" % [
			house.build_progress if is_instance_valid(house) else -1.0,
			house.build_work_required if is_instance_valid(house) else -1.0,
		])
		return
	if p_civ.pop_cap < 12:
		_fail("Expected player pop_cap >= 12 after House, got %d" % p_civ.pop_cap)
		return

	# 2. Verify rival CivTacticalAI autonomously placed buildings
	var rival_placed: int = 0
	for ai_var in _gm.rival_ais:
		var ai: CivTacticalAI = ai_var
		rival_placed += ai.get_buildings_placed_count()
	if rival_placed < 2:
		_fail("Expected rival CivTacticalAI to place >= 2 buildings, got %d" % rival_placed)
		return

	# 3. Test Pooled Ranged Combat (Player Watchtower + Archer vs Enemy Rival Soldier)
	var tower_cell: Vector2i = _find_free_spot(world, p_civ.home_cell, Vector2i(1, 1))
	var tower: Building = _gm.place_building(p_civ, "watchtower", tower_cell, true)
	if tower == null:
		_fail("Failed to place completed Watchtower for combat test")
		return

	var archer: Citizen = p_civ.citizens[3]
	_gm.promote_citizen_role(archer, "archer")
	archer.global_position = tower.global_position + Vector2(18, 0)

	var rival_civ: Civilization = _gm.all_civs[1]
	var enemy: Citizen = rival_civ.citizens[0]
	_gm.promote_citizen_role(enemy, "soldier")
	enemy.global_position = tower.global_position + Vector2(56, 0)
	var enemy_start_hp: float = enemy.hp

	ctrl.set_selected_citizens([archer])
	var atk_res: String = ctrl.dispatch_context_order_at_world(enemy.global_position)
	if atk_res != "attack":
		_fail("Expected context 'attack' order on enemy soldier, got '%s'" % atk_res)
		return

	await get_tree().create_timer(4.0, true, false, false).timeout

	var enemy_damaged: bool = (not is_instance_valid(enemy)) or (enemy.hp < enemy_start_hp)
	if _gm.projectile_pool.total_fired_count < 2 or not enemy_damaged:
		_fail("Pooled combat check failed: fired=%d enemy_damaged=%s" % [
			_gm.projectile_pool.total_fired_count, str(enemy_damaged)
		])
		return

	# 4. Test AutosaveLifecycle JSON persistence
	var save_ok: bool = _gm.autosave_lifecycle.trigger_autosave()
	if not save_ok or not FileAccess.file_exists(AutosaveLifecycle.AUTOSAVE_PATH):
		_fail("AutosaveLifecycle failed to write user://autosave.json")
		return
	var raw_json: String = FileAccess.get_file_as_string(AutosaveLifecycle.AUTOSAVE_PATH)
	var parsed: Variant = JSON.parse_string(raw_json)
	if not (parsed is Dictionary):
		_fail("Autosave JSON failed to parse")
		return
	var parsed_dict: Dictionary = parsed
	var saved_civs: Array = parsed_dict.get("civs", [])
	if saved_civs.size() != 4:
		_fail("Autosave expected 4 civs, got %d" % saved_civs.size())
		return

	Engine.time_scale = 1.0
	print("PHASE2_SMOKE_TEST: PASS civs=4 pop_cap=%d rival_new_buildings=%d projectiles_fired=%d autosave=ok" % [
		p_civ.pop_cap,
		rival_placed,
		_gm.projectile_pool.total_fired_count,
	])


func _find_free_spot(world: WorldMap, near: Vector2i, fp: Vector2i) -> Vector2i:
	for r in range(3, 10):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := near + Vector2i(dx, dy)
				if world.can_place_building(c, fp):
					return c
	return Vector2i(-1, -1)


func _fail(reason: String) -> void:
	Engine.time_scale = 1.0
	print("PHASE2_SMOKE_TEST: FAIL %s" % reason)
