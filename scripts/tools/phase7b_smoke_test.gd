extends Node

## Automated integration test for Phase 7B (Hidden 10-Stat Citizen System, Inheritance & Learning Appraisal):
## Verifies all 10 stats (including Intelligence), 25% generational inheritance across 2 parents,
## +25% XP cap above birth stats, School/Magic Academy/Church appraisal reveal gating & stat training,
## HUD hidden-until-appraised display, and Civilization.find_best_citizen_for_stat().

const MAIN_SCENE: PackedScene = preload("res://scenes/main/Main.tscn")

var _gm: GameManager


func _ready() -> void:
	_gm = MAIN_SCENE.instantiate()
	add_child(_gm)
	_run_checks()


func _run_checks() -> void:
	await get_tree().process_frame

	var civ: Civilization = _gm.player_civ
	var world: WorldMap = _gm.world_map
	if civ == null or world == null or civ.citizens.size() < 2:
		_fail("Missing player_civ or citizens")
		return

	# 1. Verify all 10 hidden stats exist (including intelligence) and are hidden in HUD before appraisal
	var u0: Citizen = civ.citizens[0]
	for k in CitizenStats.ALL_STAT_KEYS:
		if not u0.stats.has(k) or not u0.birth_stats.has(k):
			_fail("Citizen missing stat '%s'" % k)
			return
	if civ.is_pillar_appraised("tech") or civ.is_pillar_appraised("magic") or civ.is_pillar_appraised("faith"):
		_fail("No pillar should be appraised before constructing School / Magic Academy / Church")
		return

	_gm.input_controller.set_selected_citizens([u0])
	if _gm.hud._sel_stats_label.visible:
		_fail("Hidden stats label should be hidden before any learning building is built")
		return

	# 2. Verify 25% generational inheritance on intelligence & strength
	var rng := RandomNumberGenerator.new()
	rng.seed = 777123
	var low_p: Dictionary = { "intelligence": 15.0, "strength": 15.0 }
	var high_p: Dictionary = { "intelligence": 95.0, "strength": 95.0 }
	var avg_low: float = 0.0
	var avg_high: float = 0.0
	for _i in range(120):
		avg_low += float(CitizenStats.roll_birth_stats(rng, low_p, low_p)["intelligence"])
		avg_high += float(CitizenStats.roll_birth_stats(rng, high_p, high_p)["intelligence"])
	avg_low /= 120.0
	avg_high /= 120.0
	if avg_high <= avg_low + 12.0:
		_fail("25%% inheritance on Intelligence too weak: low=%.1f high=%.1f" % [avg_low, avg_high])
		return

	# 3. Verify School, Magic Academy, and Church reveal pillars AND train stats (capped at +25% birth)
	var school_c: Vector2i = _find_free_spot(world, civ.home_cell, Vector2i(2, 2))
	var school: Building = _gm.place_building(civ, "school", school_c, true)
	var acad_c: Vector2i = _find_free_spot(world, civ.home_cell, Vector2i(2, 2))
	var acad: Building = _gm.place_building(civ, "magic_school", acad_c, true)
	var church_c: Vector2i = _find_free_spot(world, civ.home_cell, Vector2i(2, 2))
	var church: Building = _gm.place_building(civ, "church", church_c, true)
	if school == null or acad == null or church == null:
		_fail("Failed to place School, Magic Academy, or Church")
		return

	if not civ.is_pillar_appraised("tech") or not civ.is_pillar_appraised("magic") or not civ.is_pillar_appraised("faith"):
		_fail("Expected all 3 pillars appraised after School + Magic Academy + Church")
		return

	# Train u0 at School & Church and verify Intelligence/Faith grow but NEVER exceed +25% above birth!
	u0.birth_stats["intelligence"] = 60.0
	u0.stats["intelligence"] = 60.0
	u0.birth_stats["faith"] = 50.0
	u0.stats["faith"] = 50.0
	for _t in range(40):
		school.perform_channel_tick_for(u0)
		church.perform_channel_tick_for(u0)
	var int_after: float = u0.get_stat("intelligence")
	var fth_after: float = u0.get_stat("faith")
	if not is_equal_approx(int_after, 75.0) or not is_equal_approx(fth_after, 62.5):
		_fail("XP +25%% cap mismatch: int=%.2f (exp 75.0) faith=%.2f (exp 62.5)" % [int_after, fth_after])
		return

	# 4. Verify HUD now shows appraised stats & find_best_citizen_for_stat picks highest
	_gm.hud._refresh_dynamic_labels()
	if not _gm.hud._sel_stats_label.visible or not _gm.hud._sel_stats_label.text.contains("INT:"):
		_fail("Expected HUD appraised stats to show INT:, got visible=%s text='%s'" % [
			str(_gm.hud._sel_stats_label.visible), _gm.hud._sel_stats_label.text,
		])
		return

	var star: Citizen = civ.citizens[1]
	star.stats["intelligence"] = 99.0
	var best_scholar: Node2D = civ.find_best_citizen_for_stat("intelligence", true)
	if best_scholar != star:
		_fail("find_best_citizen_for_stat failed to pick highest Intelligence worker")
		return

	print("PHASE7B_SMOKE_TEST: PASS stats=10 int_cap=%.1f faith_cap=%.1f appraised=3 assign_best=ok" % [
		int_after,
		fth_after,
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
	print("PHASE7B_SMOKE_TEST: FAIL %s" % reason)
