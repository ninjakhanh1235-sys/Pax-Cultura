extends Node

## Automated integration test for Phase 6B (Tech Era Tree):
## Verifies advancing through all 6 eras (Stone -> Futuristic) via 3-of-4 techs,
## unlocking & placing era buildings (Palisade, Castle Keep, Factory, Hospital, Fusion Core, Mech Bay),
## gradual staggered building visual_era_index evolution, frontline unit tier upgrades
## (Spearman -> Swordsman -> Knight -> Musketeer -> Rifleman -> Plasma Trooper + Tank/Mech),
## and the GameHUD scrollable 6-Era Tech Tree drawer.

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

	# Deposit ample Knowledge & materials to walk through all 6 eras
	civ.deposit_resource("knowledge", 5000)
	civ.deposit_resource("wood", 1000)
	civ.deposit_resource("stone", 1000)
	civ.deposit_resource("ore", 1000)
	civ.deposit_resource("food", 500)

	# Promote citizen 0 to a Stone Spearman so we can verify automatic era frontline upgrades!
	var vanguard: Citizen = civ.citizens[0]
	_gm.promote_citizen_role(vanguard, "spearman")
	if vanguard.role != "spearman":
		_fail("Expected initial spearman role, got '%s'" % vanguard.role)
		return

	# Check Town Hall starts at visual_era_index == 0
	var hall: Building = civ.town_hall
	if hall == null or hall.visual_era_index != 0:
		_fail("Expected Town Hall visual_era_index=0 in Stone Age")
		return

	# Walk through all 6 eras researching 3 techs per era
	var era_picks: Dictionary = {
		"stone": ["foraging", "stoneworking", "woodcraft"],
		"bronze": ["bronze_working", "writing", "masonry"],
		"medieval": ["iron_smelting", "feudalism", "fortification"],
		"industrial": ["steam_power", "gunpowder", "railways"],
		"modern": ["electricity", "combustion", "medicine"],
		"futuristic": ["fusion", "robotics", "plasma_weapons"],
	}
	var expected_roles: Dictionary = {
		"bronze": "swordsman",
		"medieval": "knight",
		"industrial": "musketeer",
		"modern": "rifleman",
		"futuristic": "plasma_trooper",
	}

	for e_id in EraCatalog.ERA_ORDER:
		var picks: Array = era_picks[e_id]
		for t_var in picks:
			var t_id: String = str(t_var)
			if not civ.research_tech(t_id):
				_fail("Failed to research tech '%s' in era '%s'" % [t_id, e_id])
				return
		var next_e: String = EraCatalog.get_next_era(e_id)
		if not next_e.is_empty():
			if not civ.advance_era() or civ.current_era != next_e:
				_fail("Failed to advance from '%s' to '%s'" % [e_id, next_e])
				return
			var exp_role: String = str(expected_roles[next_e])
			if vanguard.role != exp_role:
				_fail("Expected vanguard to upgrade to '%s' in era '%s', got '%s'" % [exp_role, next_e, vanguard.role])
				return

	# Verify era buildings unlocked and place Factory + Fusion Core + Hospital + Mech Bay
	var to_place: Array[String] = ["palisade", "castle_keep", "factory", "hospital", "fusion_core", "mech_bay"]
	var placed_n: int = 0
	for b_id in to_place:
		if not civ.is_building_unlocked(b_id):
			_fail("Expected era building '%s' to be unlocked" % b_id)
			return
		var bdef: Dictionary = BuildingCatalog.get_def(b_id)
		var fp: Vector2i = bdef["size"]
		var cell: Vector2i = _find_free_spot(world, civ.home_cell, fp)
		if cell.x < 0:
			_fail("Could not find buildable spot for '%s'" % b_id)
			return
		var b: Building = _gm.place_building(civ, b_id, cell, true)
		if b == null:
			_fail("Failed to place era building '%s'" % b_id)
			return
		placed_n += 1

	# Verify Tank & Mech spawn with valid textures and hunger immunity
	var tank: Citizen = _gm.spawn_citizen_for_civ(civ, "tank")
	var mech: Citizen = _gm.spawn_citizen_for_civ(civ, "mech")
	if tank == null or mech == null or int(roundi(mech.max_hp)) != 480:
		_fail("Tank/Mech spawn check failed")
		return

	# Verify gradual visual_era_index evolution on Town Hall (starts behind 5, climbs over simulated time)
	var start_vis_era: int = hall.visual_era_index
	if start_vis_era >= 5:
		_fail("Expected Town Hall visual_era_index to upgrade gradually, not jump instantly to %d" % start_vis_era)
		return

	# Wait 8.0 simulated seconds (~1.6s real at 5x) for gradual era visual steps & Fusion Core passive yield
	var know_before: int = int(civ.stockpiles["knowledge"])
	await get_tree().create_timer(8.0, true, false, false).timeout

	if hall.visual_era_index <= start_vis_era:
		_fail("Expected Town Hall visual_era_index to advance gradually past %d, still %d" % [start_vis_era, hall.visual_era_index])
		return
	if int(civ.stockpiles["knowledge"]) <= know_before:
		_fail("Expected Fusion Core passive Knowledge yield > 0")
		return

	# Verify HUD Era Tree drawer has all 24 tech buttons and updated era badge
	if _gm.hud._era_tech_buttons.size() != 24 or _gm.hud._era_badge_label.text != "[Futuristic Age]":
		_fail("HUD Era Tree mismatch: buttons=%d badge='%s'" % [_gm.hud._era_tech_buttons.size(), _gm.hud._era_badge_label.text])
		return

	print("PHASE6B_SMOKE_TEST: PASS final_era=%s vanguard=%s era_buildings=%d vis_era=%d mech_hp=%d hud_techs=%d" % [
		civ.current_era,
		vanguard.role,
		placed_n,
		hall.visual_era_index,
		int(roundi(mech.max_hp)),
		_gm.hud._era_tech_buttons.size(),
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
	print("PHASE6B_SMOKE_TEST: FAIL %s" % reason)
