class_name GeminiCommander
extends Node

## Tier 3 Async Strategic Overlord optimized for the Gemini Interactions API (v1/interactions).
## Batches all active rival civilizations into one shared HTTP request every ~38s,
## uses gemini-3.5-flash-lite (thinking: minimal) for routine ticks and escalates to
## gemini-4-hydrogen (thinking: low) for War Council / crisis ticks, with encrypted
## Android BYOK storage, custom serverless proxy support, and seamless offline fallback.

signal directives_applied(directives_by_civ: Dictionary, source: String, model_used: String, latency_ms: int)
signal proclamation_issued(civ_id: String, civ_name: String, banner_color: Color, stance: String, proclamation: String, source: String)
signal status_changed(status_text: String)
signal test_connection_finished(success: bool, message: String)

const DEFAULT_ENDPOINT: String = "https://generativelanguage.googleapis.com/v1/interactions"
const MODEL_LITE: String = "gemini-3.5-flash-lite"
const MODEL_HYDROGEN: String = "gemini-4-hydrogen"
const SETTINGS_PATH: String = "user://gemini_settings.cfg"
const SETTINGS_PASS_SALT: String = "pax_cultura_gemini_v4_android"

# User-configurable settings
var enabled: bool = true
var api_key: String = ""
var endpoint_url: String = DEFAULT_ENDPOINT
var model_preset: String = "auto" # "auto", "economy_lite", "war_council"
var tick_interval_sec: float = 38.0

# Bound world references
var world_map: WorldMap
var all_civs: Array = []
var rival_ais: Array = []

# Telemetry & rolling history
var last_status_text: String = "Offline AI (Set Gemini Key)"
var last_model_used: String = "offline"
var last_latency_ms: int = 0
var total_batches_completed: int = 0
var civ_chronicles: Dictionary = {} # civ_id -> Array[String] (max 3)
var world_chronicle: Array[Dictionary] = [] # max 25

var _council_http: HTTPRequest
var _test_http: HTTPRequest
var _request_in_flight: bool = false
var _request_start_msec: int = 0
var _active_model: String = MODEL_LITE
var _test_start_msec: int = 0
var _test_model: String = MODEL_LITE

var _council_timer: float = 8.0 # First council check shortly after start
var _crisis_cooldown: float = 0.0
var _using_env_key: bool = false


func _ready() -> void:
	_council_http = HTTPRequest.new()
	_council_http.name = "CouncilHTTP"
	_council_http.timeout = 22.0
	add_child(_council_http)
	_council_http.request_completed.connect(_on_council_request_completed)

	_test_http = HTTPRequest.new()
	_test_http.name = "TestHTTP"
	_test_http.timeout = 15.0
	add_child(_test_http)
	_test_http.request_completed.connect(_on_test_request_completed)

	load_settings()


func setup(p_world: WorldMap, p_all_civs: Array, p_rival_ais: Array) -> void:
	world_map = p_world
	all_civs = p_all_civs
	rival_ais = p_rival_ais
	civ_chronicles.clear()
	world_chronicle.clear()
	_council_timer = 4.0
	_crisis_cooldown = 0.0
	_update_idle_status()


func _process(delta: float) -> void:
	if rival_ais.is_empty():
		return
	if _crisis_cooldown > 0.0:
		_crisis_cooldown = maxf(0.0, _crisis_cooldown - delta)

	_council_timer -= delta
	if _council_timer <= 0.0:
		_council_timer = clampf(tick_interval_sec, 15.0, 120.0)
		request_council_now()


func has_live_credentials() -> bool:
	if not enabled:
		return false
	var has_key: bool = not api_key.strip_edges().is_empty()
	var is_custom_proxy: bool = (not endpoint_url.strip_edges().is_empty()) and (endpoint_url.strip_edges() != DEFAULT_ENDPOINT)
	return has_key or is_custom_proxy


func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err: Error = cfg.load_encrypted_pass(SETTINGS_PATH, SETTINGS_PASS_SALT)
	if err == OK:
		enabled = bool(cfg.get_value("gemini", "enabled", true))
		api_key = str(cfg.get_value("gemini", "api_key", ""))
		endpoint_url = str(cfg.get_value("gemini", "endpoint_url", DEFAULT_ENDPOINT))
		model_preset = str(cfg.get_value("gemini", "model_preset", "auto"))
		tick_interval_sec = clampf(float(cfg.get_value("gemini", "tick_interval_sec", 38.0)), 15.0, 120.0)
	else:
		enabled = true
		api_key = ""
		endpoint_url = DEFAULT_ENDPOINT
		model_preset = "auto"
		tick_interval_sec = 38.0

	_using_env_key = false
	if api_key.strip_edges().is_empty():
		var env_k: String = OS.get_environment("GEMINI_API_KEY").strip_edges()
		if not env_k.is_empty():
			api_key = env_k
			_using_env_key = true

	if endpoint_url.strip_edges().is_empty():
		endpoint_url = DEFAULT_ENDPOINT
	_update_idle_status()


func save_settings(p_enabled: bool, p_key: String, p_url: String, p_preset: String, p_interval: float) -> bool:
	enabled = p_enabled
	api_key = p_key.strip_edges()
	endpoint_url = p_url.strip_edges()
	if endpoint_url.is_empty():
		endpoint_url = DEFAULT_ENDPOINT
	model_preset = p_preset if p_preset in ["auto", "economy_lite", "war_council"] else "auto"
	tick_interval_sec = clampf(p_interval, 15.0, 120.0)
	_using_env_key = false

	var cfg := ConfigFile.new()
	cfg.set_value("gemini", "enabled", enabled)
	cfg.set_value("gemini", "api_key", api_key)
	cfg.set_value("gemini", "endpoint_url", endpoint_url)
	cfg.set_value("gemini", "model_preset", model_preset)
	cfg.set_value("gemini", "tick_interval_sec", tick_interval_sec)
	var err: Error = cfg.save_encrypted_pass(SETTINGS_PATH, SETTINGS_PASS_SALT)

	if api_key.is_empty():
		var env_k: String = OS.get_environment("GEMINI_API_KEY").strip_edges()
		if not env_k.is_empty():
			api_key = env_k
			_using_env_key = true

	_update_idle_status()
	return err == OK


func get_settings_dict() -> Dictionary:
	return {
		"enabled": enabled,
		"api_key": "" if _using_env_key else api_key,
		"using_env_key": _using_env_key,
		"endpoint_url": endpoint_url,
		"model_preset": model_preset,
		"tick_interval_sec": tick_interval_sec,
	}


func select_model_for_state(rival_civs: Array) -> String:
	if model_preset == "economy_lite":
		return MODEL_LITE
	if model_preset == "war_council":
		return MODEL_HYDROGEN
	# Auto preset: routine ticks use fast flash-lite; war/synergy escalates to 4-hydrogen (low)
	for r_var in rival_civs:
		var c: Civilization = r_var
		if c == null:
			continue
		if c.under_attack_timer > 0.0 or c.raid_active or not c.active_synergies.is_empty():
			return MODEL_HYDROGEN
	return MODEL_LITE


static func build_interaction_payload(model_name: String, system_inst: String, input_text: String, schema: Dictionary) -> Dictionary:
	# gemini-4-hydrogen defaults to 'high' and does not support 'minimal'; 'low' is optimal for fast JSON.
	# gemini-3.5-flash-lite supports 'minimal' for lowest latency & mobile battery cost.
	var thinking: String = "low" if model_name.begins_with("gemini-4") else "minimal"
	return {
		"model": model_name,
		"system_instruction": system_inst,
		"input": input_text,
		"store": false,
		"generation_config": {
			"thinking_level": thinking,
			"max_output_tokens": 1024,
		},
		"response_format": {
			"type": "text",
			"mime_type": "application/json",
			"schema": schema,
		},
	}


static func extract_output_text(interaction_resp: Dictionary) -> String:
	# Direct passthrough support if a custom serverless proxy already unwrapped the directive payload
	if interaction_resp.has("directives"):
		return JSON.stringify(interaction_resp)

	var steps_var: Variant = interaction_resp.get("steps", [])
	if not (steps_var is Array):
		return ""
	var steps: Array = steps_var
	var chunks: Array[String] = []

	# Collect trailing consecutive model_output text parts (matches Google GenAI SDK output_text)
	var idx: int = steps.size() - 1
	while idx >= 0:
		var step_var: Variant = steps[idx]
		if not (step_var is Dictionary):
			break
		var step: Dictionary = step_var
		if str(step.get("type", "")) != "model_output":
			if not chunks.is_empty():
				break
			idx -= 1
			continue
		var content_var: Variant = step.get("content", [])
		if content_var is Array:
			var step_texts: Array[String] = []
			for part_var in content_var:
				if part_var is Dictionary:
					var part: Dictionary = part_var
					if str(part.get("type", "")) == "text":
						step_texts.append(str(part.get("text", "")))
			if not step_texts.is_empty():
				chunks.push_front("".join(step_texts))
		idx -= 1

	return "".join(chunks).strip_edges()


func append_chronicle_event(civ_id: String, text: String) -> void:
	var list: Array = civ_chronicles.get(civ_id, [])
	list.append(text)
	while list.size() > 3:
		list.remove_at(0)
	civ_chronicles[civ_id] = list


func notify_crisis_event(civ_id: String, reason: String) -> void:
	append_chronicle_event(civ_id, reason)
	if _crisis_cooldown <= 0.0 and not _request_in_flight:
		_crisis_cooldown = 18.0
		_council_timer = minf(_council_timer, 1.5)


func request_council_now() -> void:
	var living_rivals: Array = _get_living_rivals()
	if living_rivals.is_empty():
		return

	if not has_live_credentials():
		_run_offline_council_tick(living_rivals)
		return

	if _request_in_flight or _council_http == null:
		return

	var snap: Dictionary = WorldCouncilPromptBuilder.build_batch_snapshot(living_rivals, all_civs, world_map, civ_chronicles)
	var input_json: String = JSON.stringify(snap)
	var sys_inst: String = WorldCouncilPromptBuilder.build_system_instruction()
	var schema: Dictionary = WorldCouncilPromptBuilder.build_response_schema()
	_active_model = select_model_for_state(living_rivals)

	var payload: Dictionary = build_interaction_payload(_active_model, sys_inst, input_json, schema)
	var headers: PackedStringArray = PackedStringArray(["Content-Type: application/json"])
	if not api_key.strip_edges().is_empty():
		headers.append("x-goog-api-key: " + api_key.strip_edges())

	var err: Error = _council_http.request(endpoint_url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		_set_status("HTTP start failed (%d) — Offline Fallback" % err)
		_run_offline_council_tick(living_rivals)
		return

	_request_in_flight = true
	_request_start_msec = Time.get_ticks_msec()
	_set_status("Gemini Council Thinking (%s)..." % _short_model_name(_active_model))


func _on_council_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_request_in_flight = false
	var latency_ms: int = maxi(1, Time.get_ticks_msec() - _request_start_msec)
	var living_rivals: Array = _get_living_rivals()

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_set_status("Gemini HTTP %d (fallback active)" % response_code)
		_run_offline_council_tick(living_rivals)
		return

	var body_text: String = body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(body_text)
	if not (parsed is Dictionary):
		_set_status("Gemini JSON error (fallback active)")
		_run_offline_council_tick(living_rivals)
		return

	ingest_raw_interaction_response(parsed, _active_model, latency_ms)


func ingest_raw_interaction_response(resp_dict: Dictionary, model_used: String, latency_ms: int) -> Dictionary:
	var living_rivals: Array = _get_living_rivals()
	var raw_text: String = extract_output_text(resp_dict)
	var validation: Dictionary = DirectiveValidator.parse_and_validate_batch(raw_text, living_rivals, all_civs)
	var directives_map: Dictionary = validation["directives_by_civ"]
	var used_gemini: bool = bool(validation["ok"])

	last_model_used = model_used if used_gemini else "offline"
	last_latency_ms = latency_ms
	total_batches_completed += 1

	_dispatch_validated_directives(directives_map, used_gemini, model_used, latency_ms)
	return validation


func _run_offline_council_tick(living_rivals: Array) -> void:
	var directives_map: Dictionary = {}
	for r_var in living_rivals:
		var civ: Civilization = r_var
		var dir: Dictionary = OfflineHeuristicPlanner.generate_directive(civ, all_civs)
		dir["source"] = "offline"
		directives_map[civ.civ_id] = dir
	last_model_used = "offline"
	last_latency_ms = 0
	total_batches_completed += 1
	_dispatch_validated_directives(directives_map, false, "offline", 0)


func _dispatch_validated_directives(directives_map: Dictionary, used_gemini: bool, model_used: String, latency_ms: int) -> void:
	var latest_speaker_emitted: bool = false
	for ai_var in rival_ais:
		var ai: CivTacticalAI = ai_var
		if ai == null or ai.civ == null or not directives_map.has(ai.civ.civ_id):
			continue
		var dir: Dictionary = directives_map[ai.civ.civ_id]
		var src: String = str(dir.get("source", "offline"))
		ai.apply_directive(dir, src)

		var dip: Dictionary = dir.get("diplomacy", {})
		var stance: String = str(dip.get("stance", "wary"))
		var proc: String = str(dip.get("proclamation", "")).strip_edges()
		if not proc.is_empty():
			append_chronicle_event(ai.civ.civ_id, "%s: %s" % [str(dir.get("grand_strategy", "expand")), proc])
			var entry: Dictionary = {
				"civ_id": ai.civ.civ_id,
				"civ_name": ai.civ.civ_name,
				"color": ai.civ.banner_color,
				"stance": stance,
				"proclamation": proc,
				"source": src,
			}
			world_chronicle.append(entry)
			while world_chronicle.size() > 25:
				world_chronicle.remove_at(0)
			if not latest_speaker_emitted or src == "gemini":
				proclamation_issued.emit(ai.civ.civ_id, ai.civ.civ_name, ai.civ.banner_color, stance, proc, src)
				latest_speaker_emitted = true

	var src_label: String = "gemini" if used_gemini else "offline"
	if used_gemini:
		_set_status("Gemini %s (%dms)" % [_short_model_name(model_used), latency_ms])
	else:
		_update_idle_status()
	directives_applied.emit(directives_map, src_label, model_used, latency_ms)


func send_test_connection() -> void:
	if _test_http == null:
		test_connection_finished.emit(false, "HTTP client unavailable")
		return
	if not has_live_credentials():
		test_connection_finished.emit(false, "Enter a Gemini API Key or custom Proxy URL first.")
		return

	_test_model = MODEL_HYDROGEN if model_preset == "war_council" else MODEL_LITE
	var ping_schema: Dictionary = {
		"type": "object",
		"properties": { "ok": { "type": "boolean" } },
		"required": ["ok"],
	}
	var payload: Dictionary = build_interaction_payload(
		_test_model,
		"Return JSON confirming connectivity.",
		"Reply with {\"ok\": true}.",
		ping_schema
	)
	var headers: PackedStringArray = PackedStringArray(["Content-Type: application/json"])
	if not api_key.strip_edges().is_empty():
		headers.append("x-goog-api-key: " + api_key.strip_edges())

	_test_start_msec = Time.get_ticks_msec()
	var err: Error = _test_http.request(endpoint_url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		test_connection_finished.emit(false, "Request failed to start (err=%d)" % err)


func _on_test_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var ms: int = maxi(1, Time.get_ticks_msec() - _test_start_msec)
	if result != HTTPRequest.RESULT_SUCCESS:
		test_connection_finished.emit(false, "Network error (result=%d)" % result)
		return
	if response_code < 200 or response_code >= 300:
		var snippet: String = body.get_string_from_utf8().substr(0, 90)
		test_connection_finished.emit(false, "HTTP %d: %s" % [response_code, snippet])
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is Dictionary:
		var out_txt: String = extract_output_text(parsed)
		if not out_txt.is_empty():
			test_connection_finished.emit(true, "Connected to %s (%dms)" % [_short_model_name(_test_model), ms])
			return
	test_connection_finished.emit(false, "Unexpected response format (HTTP %d)" % response_code)


func _get_living_rivals() -> Array:
	var list: Array = []
	for ai_var in rival_ais:
		var ai: CivTacticalAI = ai_var
		if ai != null and ai.civ != null and ai.civ.is_alive():
			list.append(ai.civ)
	return list


func _short_model_name(m: String) -> String:
	if m == MODEL_LITE:
		return "3.5-Flash-Lite"
	if m == MODEL_HYDROGEN:
		return "4-Hydrogen"
	return m


func _update_idle_status() -> void:
	if has_live_credentials():
		var m_lbl: String = "Auto (3.5-Lite/4-H2)" if model_preset == "auto" else _short_model_name(MODEL_HYDROGEN if model_preset == "war_council" else MODEL_LITE)
		_set_status("Gemini Ready: %s" % m_lbl)
	elif not enabled:
		_set_status("Offline AI (Gemini Disabled)")
	else:
		_set_status("Offline AI (Set Gemini Key)")


func _set_status(txt: String) -> void:
	last_status_text = txt
	status_changed.emit(txt)
