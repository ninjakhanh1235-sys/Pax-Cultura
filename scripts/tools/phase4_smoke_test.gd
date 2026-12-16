extends Node

## Automated integration test for Phase 4:
## Verifies WorldCouncilPromptBuilder compact snapshot & JSON schema, Gemini v1 payload
## (store: false, thinking_level minimal vs low), steps extraction, DirectiveValidator
## fuzzing/clamping/fallback, CivTacticalAI TTL lock, World Chronicle, and encrypted settings.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/Main.tscn")

var _gm: GameManager


func _ready() -> void:
	_gm = MAIN_SCENE.instantiate()
	add_child(_gm)
	_run_checks()


func _run_checks() -> void:
	await get_tree().process_frame

	var cmd: GeminiCommander = _gm.gemini_commander
	var rival_civs: Array = []
	for ai_var in _gm.rival_ais:
		var ai: CivTacticalAI = ai_var
		rival_civs.append(ai.civ)

	# 1. Verify compact batched snapshot & Gemini v1 interaction payloads
	var snap: Dictionary = WorldCouncilPromptBuilder.build_batch_snapshot(rival_civs, _gm.all_civs, _gm.world_map, {})
	var snap_json: String = JSON.stringify(snap)
	if snap_json.length() <= 50 or snap_json.length() >= 3200:
		_fail("Snapshot size out of expected compact range: %d bytes" % snap_json.length())
		return

	var sys_inst: String = WorldCouncilPromptBuilder.build_system_instruction()
	var schema: Dictionary = WorldCouncilPromptBuilder.build_response_schema()

	var lite_payload: Dictionary = GeminiCommander.build_interaction_payload("gemini-3.5-flash-lite", sys_inst, snap_json, schema)
	var lite_gen: Dictionary = lite_payload["generation_config"]
	var lite_fmt: Dictionary = lite_payload["response_format"]
	if bool(lite_payload["store"]) != false or str(lite_gen["thinking_level"]) != "minimal" or str(lite_fmt["mime_type"]) != "application/json":
		_fail("Lite payload invalid: %s" % JSON.stringify(lite_payload))
		return

	var h2_payload: Dictionary = GeminiCommander.build_interaction_payload("gemini-4-hydrogen", sys_inst, snap_json, schema)
	var h2_gen: Dictionary = h2_payload["generation_config"]
	if str(h2_gen["thinking_level"]) != "low":
		_fail("Expected thinking_level='low' for gemini-4-hydrogen, got '%s'" % str(h2_gen["thinking_level"]))
		return

	# 2. Verify Gemini v1 steps extraction, DirectiveValidator sanitization & missing-civ fallback
	var inner_directives: Dictionary = {
		"directives": [
			{
				"civ_id": "civ_crimson",
				"thought": "Player is building slowly; launch a fiery crusade!",
				"grand_strategy": "holy_crusade",
				"workforce_focus": { "food": 2.0, "wood": 1.0, "stone": 1.0, "mana": -0.5 },
				"priority_unlock": "warp_drive_hallucination",
				"priority_buildings": ["plasma_cannon", "barracks", "town_hall", "wayshrine"],
				"diplomacy": {
					"target_civ_id": "player",
					"stance": "hostile",
					"proclamation": "Kneel before the Crimson flame!",
				},
				"military_order": { "action": "raid_target", "target_id": "player" },
			},
			{
				"civ_id": "civ_violet",
				"thought": "Secure the crystal spires and awaken Pyromancy.",
				"grand_strategy": "arcane_ascension",
				"workforce_focus": { "food": 0.35, "wood": 0.25, "stone": 0.20, "mana": 0.20 },
				"priority_unlock": "leyline_attunement(12M)",
				"priority_buildings": ["arcane_obelisk", "library"],
				"diplomacy": {
					"target_civ_id": "player",
					"stance": "wary",
					"proclamation": "The leylines answer only to the Astral Conclave.",
				},
				"military_order": { "action": "defend_borders", "target_id": "player" },
			},
		],
	}
	# Intentionally omit civ_amber to verify automatic OfflineHeuristicPlanner fallback!
	var mock_v1_envelope: Dictionary = {
		"id": "v1_smoke_test_interaction",
		"status": "completed",
		"model": "gemini-3.5-flash-lite",
		"steps": [
			{
				"type": "model_output",
				"content": [
					{ "type": "text", "text": JSON.stringify(inner_directives) },
				],
			},
		],
	}

	var val_res: Dictionary = cmd.ingest_raw_interaction_response(mock_v1_envelope, "gemini-3.5-flash-lite", 315)
	if not bool(val_res["ok"]) or int(val_res["gemini_count"]) != 2:
		_fail("Expected ok=true and gemini_count=2, got %s" % str(val_res))
		return

	var directives_by_civ: Dictionary = val_res["directives_by_civ"]
	if directives_by_civ.size() != 3:
		_fail("Expected all 3 rival civs in directives_by_civ, got %d" % directives_by_civ.size())
		return

	# Check Crimson sanitization (hallucinations stripped, weights sum to 1.0)
	var crimson_dir: Dictionary = directives_by_civ["civ_crimson"]
	var wf: Dictionary = crimson_dir["workforce_focus"]
	var wf_sum: float = 0.0
	for k_var in wf.keys():
		var v: float = float(wf[k_var])
		if v < 0.0:
			_fail("Negative weight survived validation: %s=%f" % [str(k_var), v])
			return
		wf_sum += v
	if absf(wf_sum - 1.0) > 0.01:
		_fail("Expected normalized workforce sum=1.0, got %.4f" % wf_sum)
		return

	var c_blds: Array = crimson_dir["priority_buildings"]
	if c_blds.has("plasma_cannon") or c_blds.has("town_hall") or not c_blds.has("barracks"):
		_fail("Building sanitization failed: %s" % str(c_blds))
		return

	var c_unlock: String = str(crimson_dir["priority_unlock"])
	if c_unlock == "warp_drive_hallucination" or not ProgressionCatalog.has_node(c_unlock):
		_fail("Unlock sanitization failed: '%s'" % c_unlock)
		return

	# Check Violet stripped '(12M)' cost suffix cleanly
	var violet_dir: Dictionary = directives_by_civ["civ_violet"]
	if str(violet_dir["priority_unlock"]) != "leyline_attunement":
		_fail("Expected stripped 'leyline_attunement', got '%s'" % str(violet_dir["priority_unlock"]))
		return

	# Check CivTacticalAI sources & TTL
	var ai_sources: Dictionary = {}
	for ai_var in _gm.rival_ais:
		var ai: CivTacticalAI = ai_var
		ai_sources[ai.civ.civ_id] = ai.directive_source
		if ai.civ.civ_id == "civ_crimson" and ai.external_directive_ttl < 40.0:
			_fail("Expected external_directive_ttl > 40 on Gemini directive, got %.1f" % ai.external_directive_ttl)
			return
	if str(ai_sources.get("civ_crimson", "")) != "gemini" \
		or str(ai_sources.get("civ_violet", "")) != "gemini" \
		or str(ai_sources.get("civ_amber", "")) != "offline_fallback":
		_fail("Unexpected CivTacticalAI sources: %s" % str(ai_sources))
		return

	if cmd.world_chronicle.size() < 2:
		_fail("Expected world_chronicle >= 2 proclamations, got %d" % cmd.world_chronicle.size())
		return

	# 3. Verify encrypted BYOK/proxy settings round-trip (preserving existing user config if any)
	var orig_cfg: Dictionary = cmd.get_settings_dict()
	var saved_ok: bool = cmd.save_settings(true, "test_key_abc", "https://proxy.example.com/v1/interactions", "war_council", 45.0)
	if not saved_ok:
		_fail("Failed to save encrypted gemini settings")
		return
	var verifier := GeminiCommander.new()
	verifier.load_settings()
	var rt_ok: bool = (
		verifier.enabled == true
		and verifier.api_key == "test_key_abc"
		and verifier.endpoint_url == "https://proxy.example.com/v1/interactions"
		and verifier.model_preset == "war_council"
		and is_equal_approx(verifier.tick_interval_sec, 45.0)
	)
	verifier.free()
	# Restore original settings cleanly
	cmd.save_settings(
		bool(orig_cfg["enabled"]),
		str(orig_cfg["api_key"]),
		str(orig_cfg["endpoint_url"]),
		str(orig_cfg["model_preset"]),
		float(orig_cfg["tick_interval_sec"])
	)
	if not rt_ok:
		_fail("Encrypted settings round-trip mismatch")
		return

	print("PHASE4_SMOKE_TEST: PASS snap_bytes=%d validated_civs=3 chronicles=%d encrypted_cfg=ok" % [
		snap_json.length(),
		cmd.world_chronicle.size(),
	])


func _fail(reason: String) -> void:
	print("PHASE4_SMOKE_TEST: FAIL %s" % reason)
