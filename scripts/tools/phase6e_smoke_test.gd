extends Node

## Automated integration test for Phase 6E (Mixing Side Effects, Rival AI, Gemini Schema):
## Verifies Phase 6 World Council snapshot & schema (path_focus, priority_tech),
## DirectiveValidator sanitization of path_focus & era-gated priority_tech,
## Rival CivTacticalAI autonomous Era research/advancement & Faith Miracle casting,
## and Heresy / Identity Crisis mixing unrest events.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/Main.tscn")

var _gm: GameManager


func _ready() -> void:
	_gm = MAIN_SCENE.instantiate()
	add_child(_gm)
	_run_checks()


func _run_checks() -> void:
	await get_tree().process_frame

	var rival_civs: Array = []
	for ai_var in _gm.rival_ais:
		var ai: CivTacticalAI = ai_var
		rival_civs.append(ai.civ)

	# 1. Verify Phase 6 World Council snapshot & schema fields
	var snap: Dictionary = WorldCouncilPromptBuilder.build_batch_snapshot(rival_civs, _gm.all_civs, _gm.world_map, {})
	var snap_json: String = JSON.stringify(snap)
	if snap_json.length() >= 3200:
		_fail("Phase 6 snapshot exceeded compact budget: %d bytes" % snap_json.length())
		return
	var r0_snap: Dictionary = snap["rivals"][0]
	if not r0_snap.has("era") or not r0_snap.has("fp") or not r0_snap.has("wizards") or not r0_snap.has("available_techs"):
		_fail("Phase 6 snapshot missing era/fp/wizards/available_techs: %s" % str(r0_snap.keys()))
		return

	var schema: Dictionary = WorldCouncilPromptBuilder.build_response_schema()
	var item_props: Dictionary = schema["properties"]["directives"]["items"]["properties"]
	if not item_props.has("path_focus") or not item_props.has("priority_tech"):
		_fail("Response schema missing path_focus or priority_tech")
		return

	# 2. Verify DirectiveValidator sanitizes path_focus & era-gated priority_tech
	var mock_payload: Dictionary = {
		"directives": [
			{
				"civ_id": "civ_crimson",
				"thought": "Focus on Faith and Stoneworking.",
				"grand_strategy": "holy_crusade",
				"path_focus": "faith",
				"workforce_focus": { "food": 0.4, "wood": 0.35, "stone": 0.25 },
				"priority_tech": "stoneworking(14K)",
				"priority_unlock": "shrine_worship",
				"priority_buildings": ["temple", "wayshrine", "barracks"],
				"diplomacy": { "target_civ_id": "player", "stance": "hostile", "proclamation": "Faith shall prevail!" },
				"military_order": { "action": "defend_borders", "target_id": "player" },
			},
			{
				"civ_id": "civ_violet",
				"thought": "Try to jump straight to Fusion!",
				"grand_strategy": "arcane_ascension",
				"path_focus": "invalid_path_name",
				"workforce_focus": { "food": 0.4, "wood": 0.3, "stone": 0.3 },
				"priority_tech": "fusion",
				"priority_unlock": "leyline_attunement",
				"priority_buildings": ["magic_school", "library"],
				"diplomacy": { "target_civ_id": "player", "stance": "wary", "proclamation": "The Conclave experiments." },
				"military_order": { "action": "defend_borders", "target_id": "player" },
			},
		],
	}
	var res: Dictionary = DirectiveValidator.parse_and_validate_batch(JSON.stringify(mock_payload), rival_civs, _gm.all_civs)
	var by_civ: Dictionary = res["directives_by_civ"]
	var d_crim: Dictionary = by_civ["civ_crimson"]
	var d_viol: Dictionary = by_civ["civ_violet"]
	if str(d_crim["path_focus"]) != "faith" or str(d_crim["priority_tech"]) != "stoneworking":
		_fail("Crimson validation failed: path=%s tech=%s" % [str(d_crim["path_focus"]), str(d_crim["priority_tech"])])
		return
	if str(d_viol["path_focus"]) != "magic" or str(d_viol["priority_tech"]) == "fusion":
		_fail("Violet future-tech/invalid-path sanitization failed: path=%s tech=%s" % [str(d_viol["path_focus"]), str(d_viol["priority_tech"])])
		return

	# 3. Verify Rival CivTacticalAI autonomously researches Stone techs, advances to Bronze, and casts Faith Miracle
	var ai0: CivTacticalAI = _gm.rival_ais[0]
	var r_civ: Civilization = ai0.civ
	r_civ.deposit_resource("knowledge", 300)
	r_civ.stockpiles["food"] = 10
	r_civ.add_faith_points(80.0, "test")
	var sh_cell: Vector2i = _find_free_spot(_gm.world_map, r_civ.home_cell, Vector2i(1, 1))
	_gm.place_building(r_civ, "wayshrine", sh_cell, true)

	for _tick in range(5):
		ai0.tick_tactical(_gm.all_civs)
	if r_civ.current_era != "bronze":
		_fail("Expected rival AI to advance to 'bronze', got '%s'" % r_civ.current_era)
		return
	if r_civ.get_miracle_cooldown("bountiful_harvest") <= 0.0:
		_fail("Expected rival AI to cast bountiful_harvest miracle when food was low")
		return

	# 4. Verify Mixing Unrest events (Identity Crisis + Heresy Schism)
	var p_civ: Civilization = _gm.player_civ
	p_civ.record_path_investment("tech", 40.0)
	p_civ.record_path_investment("faith", 40.0)
	p_civ.record_path_investment("magic", 40.0)
	var u1: String = p_civ.trigger_mixing_unrest_event()
	p_civ.heresy_level = 65.0
	var u2: String = p_civ.trigger_mixing_unrest_event()
	if u1 != "identity_crisis" or u2 != "heresy_schism" or p_civ.unrest_events_triggered < 2:
		_fail("Mixing unrest check failed: u1='%s' u2='%s' count=%d" % [u1, u2, p_civ.unrest_events_triggered])
		return

	print("PHASE6E_SMOKE_TEST: PASS snap_bytes=%d rival_era=%s unrest_events=%d schema=ok" % [
		snap_json.length(),
		r_civ.current_era,
		p_civ.unrest_events_triggered,
	])


func _find_free_spot(world: WorldMap, origin: Vector2i, fp: Vector2i) -> Vector2i:
	for r in range(2, 18):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := origin + Vector2i(dx, dy)
				if world.can_place_building(c, fp):
					return c
	return Vector2i(-1, -1)


func _fail(reason: String) -> void:
	print("PHASE6E_SMOKE_TEST: FAIL %s" % reason)
