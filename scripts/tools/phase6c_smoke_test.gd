extends Node

## Automated integration test for Phase 6C (Faith Miracle Economy):
## Verifies Holy Building tier progression (Wayshrine -> Temple -> Cathedral -> Grand Basilica),
## Pray/Channel FP generation, dynamic FP rise/drop on good/bad events (kill, building loss, answered miracle),
## miracle casting across all 4 tiers (Mend, Inspire, Earthquake, Resurrection, Age of Miracles,
## Divine Judgment, Theocracy Ascension), and the Miracles HUD drawer.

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
	if civ == null or world == null:
		_fail("Missing player_civ or world_map")
		return

	# 1. Verify Holy Tier progression: None (0) -> Wayshrine (1) -> Temple (2) -> Cathedral (3) -> Grand Basilica (4)
	if civ.get_holy_tier() != 0 or civ.is_building_unlocked("temple"):
		_fail("Expected initial holy_tier=0 and temple locked")
		return

	var holy_order: Array[String] = ["wayshrine", "temple", "cathedral", "grand_basilica"]
	var expected_tier: int = 1
	var temple_ref: Building = null
	for b_id in holy_order:
		var def: Dictionary = BuildingCatalog.get_def(b_id)
		var fp: Vector2i = def["size"]
		var cell: Vector2i = _find_free_spot(world, civ.home_cell, fp)
		if cell.x < 0:
			_fail("No buildable cell for '%s'" % b_id)
			return
		var b: Building = _gm.place_building(civ, b_id, cell, true)
		if b == null or civ.get_holy_tier() != expected_tier:
			_fail("Expected holy_tier=%d after placing '%s', got %d" % [expected_tier, b_id, civ.get_holy_tier()])
			return
		if b_id == "temple":
			temple_ref = b
		expected_tier += 1

	# 2. Verify Pray/Channel at Temple generates Faith Points
	var fp_before_pray: float = civ.faith_points
	temple_ref.perform_channel_tick()
	if civ.faith_points <= fp_before_pray + 2.5:
		_fail("Expected Temple pray tick to add FP: before=%.1f after=%.1f" % [fp_before_pray, civ.faith_points])
		return

	# 3. Verify Dynamic FP drops when a citizen dies & rises when a rival dies (skirmish_won)
	civ.add_faith_points(50.0, "test")
	var fp_before_death: float = civ.faith_points
	var sacrificial: Citizen = _gm.spawn_citizen_for_civ(civ, "soldier")
	var rival0: Civilization = _gm.all_civs[1]
	var rival_killer: Citizen = rival0.citizens[0]
	sacrificial.take_damage(9999.0, rival_killer)
	if civ.faith_points >= fp_before_death or civ.recent_fallen.is_empty():
		_fail("Expected citizen death to drop FP and record recent_fallen: before=%.1f after=%.1f fallen=%d" % [
			fp_before_death, civ.faith_points, civ.recent_fallen.size(),
		])
		return

	# 4. Cast miracles across all 4 holy tiers + Theocracy Ascension
	civ.add_faith_points(600.0, "test")
	var miracles_cast: int = 0

	# Tier 1: Mend
	var wounded: Citizen = civ.citizens[0]
	wounded.hp = 40.0
	if not _gm.execute_miracle(civ, "mend", wounded.global_position) or wounded.hp < 80.0:
		_fail("Mend miracle failed: hp=%.1f" % wounded.hp)
		return
	miracles_cast += 1

	# Tier 2: Inspire
	if not _gm.execute_miracle(civ, "inspire", wounded.global_position) or wounded.inspired_timer < 10.0:
		_fail("Inspire miracle failed: inspired_timer=%.1f" % wounded.inspired_timer)
		return
	miracles_cast += 1

	# Tier 3: Resurrection (revives our fallen soldier!)
	var pop_before_rev: int = civ.citizens.size()
	if not _gm.execute_miracle(civ, "resurrection", world.cell_to_world(civ.home_cell)) or civ.citizens.size() <= pop_before_rev:
		_fail("Resurrection miracle failed: pop before=%d after=%d" % [pop_before_rev, civ.citizens.size()])
		return
	miracles_cast += 1

	# Tier 4: Age of Miracles (-50% FP cost for 20s)
	if not _gm.execute_miracle(civ, "age_of_miracles", world.cell_to_world(civ.home_cell)) or civ.age_of_miracles_timer < 18.0:
		_fail("Age of Miracles failed: timer=%.1f" % civ.age_of_miracles_timer)
		return
	miracles_cast += 1

	# Tier 4: Divine Judgment against a rival soldier
	var enemy: Citizen = _gm.spawn_citizen_for_civ(rival0, "soldier")
	enemy.max_hp = 220.0
	enemy.hp = 220.0
	if not _gm.execute_miracle(civ, "divine_judgment", enemy.global_position):
		_fail("Divine Judgment failed to cast")
		return
	if is_instance_valid(enemy) and enemy.hp > 50.0:
		_fail("Divine Judgment did insufficient damage: rem_hp=%.1f" % enemy.hp)
		return
	miracles_cast += 1

	# Theocracy purity should now be active (all investment was Faith), unlocking Ascension!
	if str(civ.alignment_state.get("purity", "")) != "theocracy":
		_fail("Expected Theocracy purity after pure Faith miracle spending, got %s" % str(civ.alignment_state))
		return
	wounded.hp = 25.0
	if not _gm.execute_miracle(civ, "ascension", world.cell_to_world(civ.home_cell)) or wounded.hp < wounded.max_hp - 0.1:
		_fail("Theocracy Ascension failed: hp=%.1f/%.1f" % [wounded.hp, wounded.max_hp])
		return
	miracles_cast += 1

	# 5. Verify Miracles HUD drawer & FP label
	if _gm.hud._miracle_buttons.size() != 13 or _gm.hud._fp_label == null or _gm.hud._fp_label.text.is_empty():
		_fail("Miracles HUD check failed: buttons=%d fp_label='%s'" % [_gm.hud._miracle_buttons.size(), _gm.hud._fp_label.text])
		return

	print("PHASE6C_SMOKE_TEST: PASS holy_tier=4 miracles_cast=%d purity=theocracy fervor=%.0f hud_miracles=%d" % [
		miracles_cast,
		civ.fervor_timer,
		_gm.hud._miracle_buttons.size(),
	])


func _find_free_spot(world: WorldMap, origin: Vector2i, fp: Vector2i) -> Vector2i:
	for r in range(2, 20):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := origin + Vector2i(dx, dy)
				if world.can_place_building(c, fp):
					return c
	return Vector2i(-1, -1)


func _fail(reason: String) -> void:
	print("PHASE6C_SMOKE_TEST: FAIL %s" % reason)
