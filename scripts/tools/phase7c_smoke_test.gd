extends Node

## Automated integration test for Phase 7C (Food-Per-Second Economy & Assigned Agriculture):
## Verifies Agriculture tech unlocking Farms, unstaffed Farm = 0 food/s vs staffed Farm > 0 food/s
## scaled by worker Strength/Endurance, continuous food/s upkeep, organic spawning when stored food
## is in surplus AND net_food_per_sec > 0, and Starvation debuff mitigated by Resolve.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/Main.tscn")

var _gm: GameManager


func _ready() -> void:
	_gm = MAIN_SCENE.instantiate()
	add_child(_gm)
	Engine.time_scale = 5.0
	_run_checks()


func _run_checks() -> void:
	await get_tree().process_frame

	var civ: Civilization = _gm.player_civ
	var world: WorldMap = _gm.world_map
	if civ == null or world == null:
		_fail("Missing player_civ or world_map")
		return

	# 1. Verify Farm is locked until Stone Age Agriculture ('foraging') is researched
	if civ.is_building_unlocked("farm"):
		_fail("Farm should be locked before researching Agriculture")
		return
	civ.deposit_resource("knowledge", 50)
	if not civ.research_tech("foraging") or not civ.is_building_unlocked("farm"):
		_fail("Researching Agriculture ('foraging') failed to unlock Farm")
		return

	# 2. Place two Farms: unstaffed must produce 0.0 food/s; staffed must scale with Strength/Endurance
	var f1_cell: Vector2i = _find_free_spot(world, civ.home_cell, Vector2i(2, 2))
	var farm1: Building = _gm.place_building(civ, "farm", f1_cell, true)
	var f2_cell: Vector2i = _find_free_spot(world, civ.home_cell, Vector2i(2, 2))
	var farm2: Building = _gm.place_building(civ, "farm", f2_cell, true)
	if farm1 == null or farm2 == null:
		_fail("Failed to place Farms")
		return
	if not is_equal_approx(farm1.get_farm_food_per_sec(), 0.0):
		_fail("Unstaffed Farm should produce 0.0 food/s, got %.2f" % farm1.get_farm_food_per_sec())
		return

	var w1: Citizen = civ.citizens[0]
	var w2: Citizen = civ.citizens[1]
	w1.stats["strength"] = 30.0
	w1.stats["endurance"] = 30.0
	w2.stats["strength"] = 90.0
	w2.stats["endurance"] = 90.0
	w1.global_position = farm1.global_position
	w1.issue_channel_order(farm1)
	w2.global_position = farm2.global_position
	w2.issue_channel_order(farm2)

	var r1: float = farm1.get_farm_food_per_sec()
	var r2: float = farm2.get_farm_food_per_sec()
	if r1 <= 0.5 or r2 <= r1 + 0.35:
		_fail("Expected staffed Farm rate to scale with worker stats: r1=%.2f r2=%.2f" % [r1, r2])
		return

	# 3. Verify positive net_food_per_sec + surplus food + pop headroom triggers organic citizen spawn
	var h_cell: Vector2i = _find_free_spot(world, civ.home_cell, Vector2i(1, 1))
	_gm.place_building(civ, "house", h_cell, true) # raises pop_cap to 12
	civ.deposit_resource("food", 120)
	var pop_before: int = civ.citizens.size()
	civ._growth_timer = 9.9
	civ.tick_civilization(0.2)
	if civ.net_food_per_sec <= 0.0 or civ.citizens.size() <= pop_before:
		_fail("Expected organic citizen spawn on positive net food/s & surplus: net=%.2f pop %d->%d" % [
			civ.net_food_per_sec, pop_before, civ.citizens.size(),
		])
		return

	# 4. Verify Starvation debuff when food == 0 & net_food_per_sec < 0, mitigated by Resolve
	farm1.take_damage(9999.0, null)
	farm2.take_damage(9999.0, null)
	for c_var in civ.citizens:
		if is_instance_valid(c_var):
			var cc: Citizen = c_var
			cc.issue_move_order(civ.home_cell)
	civ.food_float = 0.0
	civ.stockpiles["food"] = 0
	civ.tick_civilization(0.1)
	if not civ.is_starving():
		_fail("Expected civ.is_starving() == true when food=0 and net=%.2f" % civ.net_food_per_sec)
		return

	var low_res: Citizen = civ.citizens[2]
	var high_res: Citizen = civ.citizens[3]
	low_res.stats["resolve"] = 10.0
	high_res.stats["resolve"] = 95.0
	low_res.hp = 100.0
	high_res.hp = 100.0
	await get_tree().create_timer(2.5, true, false, false).timeout
	if not low_res.is_starving or low_res.hp >= 98.0 or high_res.hp <= low_res.hp + 0.5:
		_fail("Resolve starvation mitigation failed: low_res_hp=%.2f high_res_hp=%.2f" % [low_res.hp, high_res.hp])
		return

	print("PHASE7C_SMOKE_TEST: PASS farm_r1=%.2f farm_r2=%.2f net_pos_spawn=ok low_res_hp=%.1f high_res_hp=%.1f" % [
		r1, r2, low_res.hp, high_res.hp,
	])


func _find_free_spot(world: WorldMap, origin: Vector2i, fp: Vector2i) -> Vector2i:
	for r in range(2, 22):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := origin + Vector2i(dx, dy)
				if world.can_place_building(c, fp):
					return c
	return Vector2i(-1, -1)


func _fail(reason: String) -> void:
	print("PHASE7C_SMOKE_TEST: FAIL %s" % reason)
