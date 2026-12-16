extends Node

## Automated integration test for Phase 1:
## Verifies island generation, AStarGrid2D pathing, autonomous citizen gathering,
## RTS context orders (Harvest + Move), and seamless release back to AUTO.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/Main.tscn")

var _gm: GameManager
var _spawn_positions: Array[Vector2] = []


func _ready() -> void:
	_gm = MAIN_SCENE.instantiate()
	add_child(_gm)

	for c in _gm.player_civ.citizens:
		_spawn_positions.append(c.global_position)

	Engine.time_scale = 4.0
	_run_checks()


func _run_checks() -> void:
	# Wait 6.0 simulated seconds (~1.5s real at 4x) for autonomous movement & harvesting
	await get_tree().create_timer(6.0, true, false, false).timeout

	var civ: Civilization = _gm.player_civ
	var world: WorldMap = _gm.world_map
	var ctrl: TouchInputController = _gm.input_controller

	if civ.citizens.size() != 8:
		_fail("Expected 8 citizens, got %d" % civ.citizens.size())
		return

	var moved_count: int = 0
	for i in range(civ.citizens.size()):
		var c: Citizen = civ.citizens[i]
		if c.global_position.distance_to(_spawn_positions[i]) > 8.0:
			moved_count += 1
	if moved_count < 6:
		_fail("Expected at least 6 autonomous citizens moving, got %d" % moved_count)
		return

	# Select first 2 citizens and dispatch a context Harvest order on a nearby tree/berry
	var c0: Citizen = civ.citizens[0]
	var c1: Citizen = civ.citizens[1]
	ctrl.set_selected_citizens([c0, c1])

	var res_cell: Vector2i = world.find_nearest_resource(civ.home_cell, "wood", 20, {})
	if res_cell.x < 0:
		res_cell = world.find_nearest_resource(civ.home_cell, "food", 20, {})
	if res_cell.x < 0:
		_fail("No nearby wood/food resource found for RTS Harvest test")
		return

	var harvest_order_type: String = ctrl.dispatch_context_order_at_world(world.cell_to_world(res_cell))
	if harvest_order_type != "harvest" or not c0.is_manual() or not c1.is_manual():
		_fail("Harvest RTS order failed: type=%s c0_manual=%s c1_manual=%s" % [harvest_order_type, str(c0.is_manual()), str(c1.is_manual())])
		return

	# Dispatch a context Move order to a clear walkable tile on citizen 1
	ctrl.set_selected_citizens([c1])
	var move_cell: Vector2i = Vector2i(-1, -1)
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			var cand: Vector2i = civ.home_cell + Vector2i(dx, dy)
			if world.is_walkable(cand) and not world.has_resource(cand) and cand.distance_to(civ.home_cell) >= 2.5:
				move_cell = cand
				break
		if move_cell.x >= 0:
			break
	if move_cell.x < 0:
		_fail("Could not find empty walkable tile for RTS Move test")
		return

	var move_order_type: String = ctrl.dispatch_context_order_at_world(world.cell_to_world(move_cell))
	if move_order_type != "move" or not c1.is_manual():
		_fail("Move RTS order failed: type=%s c1_manual=%s" % [move_order_type, str(c1.is_manual())])
		return

	# Let RTS orders run 2.4 simulated seconds, then release back to AUTO
	await get_tree().create_timer(2.4, true, false, false).timeout

	ctrl.set_selected_citizens([c0, c1])
	ctrl.release_selected_to_auto()
	if c0.is_manual() or c1.is_manual():
		_fail("release_selected_to_auto failed: c0_manual=%s c1_manual=%s" % [str(c0.is_manual()), str(c1.is_manual())])
		return

	Engine.time_scale = 1.0
	print("PHASE1_SMOKE_TEST: PASS citizens=%d moved=%d food=%d wood=%d stone=%d" % [
		civ.citizens.size(),
		moved_count,
		int(civ.stockpiles["food"]),
		int(civ.stockpiles["wood"]),
		int(civ.stockpiles["stone"]),
	])


func _fail(reason: String) -> void:
	Engine.time_scale = 1.0
	print("PHASE1_SMOKE_TEST: FAIL %s" % reason)
