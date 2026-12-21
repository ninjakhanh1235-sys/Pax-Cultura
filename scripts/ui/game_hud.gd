class_name GameHUD
extends CanvasLayer

## Safe-area-aware Android mobile & desktop HUD (PROCESS_MODE_ALWAYS for Tactical Pause)
## with Speed Controls (||, 1x, 2x, 4x), tap-to-jump MinimapWidget, World Chronicle ticker,
## Spells & Miracles drawer, Build drawer, 3-column Progression drawer, AI Inspector,
## Gemini Settings modal, and Victory / Endless Sandbox modal.

signal new_island_requested
signal return_auto_requested
signal select_all_requested
signal deselect_requested
signal build_selected(building_id: String)
signal confirm_build_requested
signal cancel_build_requested
signal train_unit_role_requested(role_id: String)
signal upgrade_building_requested(building: Node2D)
signal unlock_node_requested(node_id: String)
signal recruit_specialist_requested(spec_role: String)
const ResearchBubbleMapScript = preload("res://scripts/ui/research_bubble_map.gd")

signal research_tech_requested(tech_id: String)
@warning_ignore("unused_signal")
signal advance_era_requested
signal miracle_selected(miracle_id: String)
signal spell_selected(spell_id: String)
signal confirm_spell_requested
signal cancel_spell_requested
signal speed_selected(speed_mult: float)
signal continue_sandbox_requested
signal minimap_jump_requested(world_pos: Vector2)
signal force_council_requested
signal gemini_settings_saved(enabled: bool, api_key: String, endpoint_url: String, preset: String, interval_sec: float)
signal gemini_test_requested
signal update_download_requested(apk_url: String, release_url: String)
signal radial_action_requested(action_id: String, world_pos: Vector2)

var minimap: MinimapWidget
var radial_menu: RadialHoldMenu

var _safe_margin: MarginContainer
var _civ_title_label: Label
var _era_badge_label: Label
var _food_label: Label
var _gold_label: Label
var _wood_label: Label
var _stone_label: Label
var _ore_label: Label
var _know_label: Label
var _fp_label: Label
var _pop_label: Label
var _rivals_label: Label
var _ui_icons: Dictionary = {}

# Speed control buttons
var _speed_buttons: Dictionary = {} # float -> Button

# World Chronicle Ticker
var _ai_status_badge: Label
var _chronicle_speaker_label: Label
var _chronicle_text_label: Label

# Minimap dock
var _minimap_panel: PanelContainer
var _minimap_toggle_btn: Button

# Bottom buttons
var _box_btn: Button
var _build_toggle_btn: Button
var _eras_toggle_btn: Button
var _miracles_toggle_btn: Button
var _grimoire_toggle_btn: Button

# Drawers & Modals
var _build_drawer: PanelContainer
var _build_buttons: Dictionary = {}

var _grimoire_drawer: PanelContainer
var _grimoire_header_label: Label
var _grimoire_body_label: Label

var _miracles_drawer: PanelContainer
var _miracles_header_label: Label
var _miracle_buttons: Dictionary = {} # miracle_id -> Button

var _era_tree_drawer: PanelContainer
var _era_header_label: Label
var _era_alignment_label: Label
@warning_ignore("unused_private_class_variable")
var _era_tech_buttons: Dictionary = {} # preserved for compatibility
var _research_bubble_map: ResearchBubbleMapScript
var _selected_bubble_tech_id: String = ""
var _bubble_info_title: Label
var _bubble_info_desc: Label
var _bubble_info_bar: ProgressBar
var _bubble_info_action_btn: Button

var _update_modal: PanelContainer
var _update_title_label: Label
var _update_notes_label: Label
var _pending_apk_url: String = ""
var _pending_release_url: String = ""

# Discovery / Invention Milestone Banner
var _discovery_banner: PanelContainer
var _discovery_title_label: Label
var _discovery_body_label: Label
var _discovery_action_btn: Button
var _discovery_tech_id: String = ""
var _discovery_banner_timer: float = 0.0

var _barracks_panel: PanelContainer
var _barracks_title_label: Label
var _barracks_melee_btn: Button
var _barracks_ranged_btn: Button
var _barracks_heavy_btn: Button
var _barracks_upgrade_btn: Button
var _barracks_special_btns: Dictionary = {} # role_id -> Button
var _town_hall_panel: PanelContainer
var _th_header_label: Label
var _th_rows: Dictionary = {} # res_key -> { "stock": Label, "minus": Button, "plus": Button, "sell": Button, "auto": Button }
var _selected_building_ref: Node2D = null

var _resource_info_panel: PanelContainer
var _res_info_title_label: Label
var _res_info_body_label: Label

var _spells_drawer: PanelContainer
var _spell_buttons: Dictionary = {}

var _progression_drawer: PanelContainer
var _node_buttons: Dictionary = {}
var _synergy_label: Label
var _spec_buttons: Dictionary = {}

var _ai_inspector_drawer: PanelContainer
var _inspector_status_label: Label
var _inspector_cards_hbox: HBoxContainer

var _gemini_modal: PanelContainer
var _cfg_enabled_btn: Button
var _cfg_key_edit: LineEdit
var _cfg_url_edit: LineEdit
var _cfg_preset_btn: Button
var _cfg_interval_btn: Button
var _cfg_test_status_label: Label
var _cfg_enabled_val: bool = true
var _cfg_preset_val: String = "auto"
var _cfg_interval_val: float = 38.0

var _outcome_modal: PanelContainer
var _outcome_title_label: Label
var _outcome_body_label: Label
var _outcome_sandbox_btn: Button

var _placement_bar: PanelContainer
var _placement_label: Label
var _confirm_build_btn: Button

var _spell_confirm_bar: PanelContainer
var _spell_confirm_label: Label

var _selection_panel: PanelContainer
var _sel_header_label: Label
var _sel_detail_label: Label
var _sel_stats_label: Label
var _sel_exact_btn: Button
var _show_exact_stats: bool = false
var _auto_btn: Button
var _deselect_btn: Button

var _box_mode: bool = false
var _civ_ref: Civilization
var _all_civs_ref: Array = []
var _rival_ais_ref: Array = []
var _selected_ref: Array = []
var _refresh_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_apply_safe_area_margins()
	set_speed_visual(1.0, false)
	get_viewport().size_changed.connect(_apply_safe_area_margins)


func _process(delta: float) -> void:
	if _discovery_banner_timer > 0.0 and _discovery_banner != null:
		_discovery_banner_timer = maxf(0.0, _discovery_banner_timer - delta)
		if _discovery_banner_timer <= 0.0:
			_discovery_banner.visible = false
		elif _discovery_banner_timer < 0.75:
			_discovery_banner.modulate.a = clampf(_discovery_banner_timer / 0.75, 0.0, 1.0)
	_refresh_timer += delta
	if _refresh_timer >= 0.25:
		_refresh_timer = 0.0
		_refresh_dynamic_labels()


func bind_civilization(civ: Civilization, all_civs: Array = [], rival_ais: Array = []) -> void:
	_civ_ref = civ
	_all_civs_ref = all_civs
	_rival_ais_ref = rival_ais
	if not civ.stockpiles_changed.is_connected(_on_civ_updated):
		civ.stockpiles_changed.connect(_on_civ_updated)
	if not civ.progression_changed.is_connected(_on_civ_updated):
		civ.progression_changed.connect(_on_civ_updated)
	_civ_title_label.text = civ.civ_name
	_refresh_dynamic_labels()


func bind_minimap(world_map: WorldMap, camera: Camera2D, all_civs: Array) -> void:
	if minimap != null:
		minimap.bind_world(world_map, camera, all_civs)


func set_speed_visual(speed_mult: float, is_paused: bool) -> void:
	var active_key: float = 0.0 if is_paused else speed_mult
	for spd_var in _speed_buttons.keys():
		var spd: float = float(spd_var)
		var btn: Button = _speed_buttons[spd]
		var is_sel: bool = is_equal_approx(spd, active_key)
		if is_sel:
			_style_button(btn, Color("d4a237"), Color("141013"))
		else:
			_style_button(btn, Color("284b63"), Color("f2efe9"))


func show_outcome_modal(outcome: String) -> void:
	if _outcome_modal == null:
		return
	_close_all_drawers()
	if outcome == "victory":
		_outcome_title_label.text = "VICTORY — PAX CULTURA ACHIEVED!"
		_outcome_title_label.add_theme_color_override("font_color", Color("ffdf73"))
		_outcome_body_label.text = "All rival civilizations have fallen beneath your banner. Continue developing your civilization in Endless Sandbox or generate a new island."
		_outcome_sandbox_btn.text = "Continue Endless Sandbox"
	else:
		_outcome_title_label.text = "SETTLEMENT FALLEN"
		_outcome_title_label.add_theme_color_override("font_color", Color("d13b40"))
		_outcome_body_label.text = "Your civilization was overwhelmed. Watch the remaining Gemini-commanded civilizations battle in Spectator Sandbox or start anew."
		_outcome_sandbox_btn.text = "Spectate AI World"
	_outcome_modal.visible = true


func hide_outcome_modal() -> void:
	if _outcome_modal != null:
		_outcome_modal.visible = false


func sync_gemini_settings(cfg: Dictionary) -> void:
	_cfg_enabled_val = bool(cfg.get("enabled", true))
	_cfg_preset_val = str(cfg.get("model_preset", "auto"))
	_cfg_interval_val = float(cfg.get("tick_interval_sec", 38.0))
	if _cfg_key_edit != null:
		_cfg_key_edit.text = str(cfg.get("api_key", ""))
		if bool(cfg.get("using_env_key", false)):
			_cfg_key_edit.placeholder_text = "Using $GEMINI_API_KEY from environment (or paste override)"
		else:
			_cfg_key_edit.placeholder_text = "Paste Gemini API Key (encrypted in user://) or use Proxy"
	if _cfg_url_edit != null:
		_cfg_url_edit.text = str(cfg.get("endpoint_url", GeminiCommander.DEFAULT_ENDPOINT))
	_refresh_gemini_modal_buttons()


func set_ai_status_badge(status_txt: String) -> void:
	if _ai_status_badge != null:
		_ai_status_badge.text = "[%s]" % status_txt
	if _inspector_status_label != null:
		_inspector_status_label.text = "Council Status: %s" % status_txt


func push_chronicle_message(speaker: String, speaker_color: Color, stance: String, text: String, source: String) -> void:
	if _chronicle_speaker_label == null or _chronicle_text_label == null:
		return
	var src_tag: String = "GEMINI" if source == "gemini" else "AI"
	_chronicle_speaker_label.text = "%s (%s · %s):" % [speaker, stance.to_upper(), src_tag]
	_chronicle_speaker_label.add_theme_color_override("font_color", speaker_color.lightened(0.2))
	_chronicle_text_label.text = "\"%s\"" % text
	if _ai_inspector_drawer != null and _ai_inspector_drawer.visible:
		_refresh_ai_inspector()


func set_gemini_test_result(success: bool, message: String) -> void:
	if _cfg_test_status_label == null:
		return
	_cfg_test_status_label.text = ("OK: " if success else "ERR: ") + message
	_cfg_test_status_label.add_theme_color_override("font_color", Color("4fd1b5") if success else Color("d13b40"))


func update_selection(selected: Array) -> void:
	_selected_ref = selected
	if not selected.is_empty():
		_selected_building_ref = null
		if _barracks_panel != null:
			_barracks_panel.visible = false
		if _town_hall_panel != null:
			_town_hall_panel.visible = false
		if _resource_info_panel != null:
			_resource_info_panel.visible = false
	_refresh_dynamic_labels()


func update_selected_building(building: Node2D) -> void:
	_selected_building_ref = building if is_instance_valid(building) else null
	var b_id: String = str(_selected_building_ref.get("building_id")) if _selected_building_ref != null else ""
	var is_storage_b: bool = (b_id == "town_hall" or b_id == "shed_house")
	var has_upgrade: bool = _selected_building_ref != null and _selected_building_ref.has_method("get_upgrade_target_id") and not str(_selected_building_ref.call("get_upgrade_target_id")).is_empty()
	var is_train_b: bool = (b_id == "training_grounds" or b_id == "barracks" or b_id == "mech_bay" or has_upgrade)
	if _barracks_panel != null:
		_barracks_panel.visible = is_train_b
	if _town_hall_panel != null:
		_town_hall_panel.visible = is_storage_b
	if _selected_building_ref != null and _resource_info_panel != null:
		_resource_info_panel.visible = false
	if is_train_b:
		_refresh_barracks_panel()
	if is_storage_b:
		_refresh_town_hall_panel()


func update_inspected_resource(info: Dictionary) -> void:
	if _resource_info_panel == null:
		return
	if info.is_empty():
		_resource_info_panel.visible = false
		return
	var r_name: String = str(info.get("name", "Resource"))
	var amt: int = int(info.get("amount", -1))
	var max_amt: int = int(info.get("max_amount", -1))
	var summary: String = str(info.get("summary", ""))
	if amt >= 0 and max_amt > 0:
		_res_info_title_label.text = "%s  (%d / %d)" % [r_name, amt, max_amt]
	else:
		_res_info_title_label.text = r_name
	_res_info_body_label.text = summary
	_resource_info_panel.visible = true


func set_box_mode_visual(enabled: bool) -> void:
	_box_mode = enabled
	if _box_btn != null:
		_box_btn.text = "Box: ON" if enabled else "Box: OFF"
		_style_button(_box_btn, Color("d4a237") if enabled else Color("284b63"), Color("141013") if enabled else Color("f2efe9"))


func update_placement_bar(building_id: String, _cell: Vector2i, valid: bool) -> void:
	if _placement_bar == null:
		return
	if building_id.is_empty():
		_placement_bar.visible = false
		return
	var def: Dictionary = BuildingCatalog.get_def(building_id)
	var b_name: String = str(def.get("name", building_id))
	var cost_str: String = BuildingCatalog.format_cost(def.get("cost", {}))
	_placement_bar.visible = true
	_placement_label.text = "Place %s (%s) — Drag ghost, then tap Confirm" % [b_name, cost_str]
	_confirm_build_btn.disabled = not valid


func update_spell_confirm_bar(spell_id: String, _world_pos: Vector2) -> void:
	if _spell_confirm_bar == null:
		return
	if spell_id.is_empty():
		_spell_confirm_bar.visible = false
		return
	if spell_id.begins_with("miracle:"):
		var m_id: String = spell_id.substr(8)
		var mdef: Dictionary = MiracleCatalog.get_def(m_id)
		var m_name: String = str(mdef.get("name", m_id))
		var m_cost: int = MiracleCatalog.get_effective_fp_cost(m_id, _civ_ref.get_miracle_cost_mult() if _civ_ref != null else 1.0)
		_spell_confirm_bar.visible = true
		_spell_confirm_label.text = "Miracle: %s (%d FP) — Tap/Drag reticle, then Confirm" % [m_name, m_cost]
		return
	var def: Dictionary = SpellCatalog.get_def(spell_id)
	var s_name: String = str(def.get("name", spell_id))
	var curr: String = str(def.get("currency", "mana")).substr(0, 1).to_upper()
	var cost: int = int(def.get("cost", 30))
	_spell_confirm_bar.visible = true
	_spell_confirm_label.text = "Aim %s (%d%s) — Tap/Drag reticle, then tap Cast" % [s_name, cost, curr]


func _close_all_drawers() -> void:
	if _build_drawer != null: _build_drawer.visible = false
	if _era_tree_drawer != null: _era_tree_drawer.visible = false
	if _miracles_drawer != null: _miracles_drawer.visible = false
	if _grimoire_drawer != null: _grimoire_drawer.visible = false
	if _spells_drawer != null: _spells_drawer.visible = false
	if _progression_drawer != null: _progression_drawer.visible = false
	if _ai_inspector_drawer != null: _ai_inspector_drawer.visible = false
	if _gemini_modal != null: _gemini_modal.visible = false


func _on_civ_updated(_civ: Civilization) -> void:
	_refresh_dynamic_labels()


func _refresh_dynamic_labels() -> void:
	if _civ_ref == null:
		return
	var era_def: Dictionary = EraCatalog.get_era_def(_civ_ref.current_era)
	if _era_badge_label != null and not era_def.is_empty():
		_era_badge_label.text = "[%s]" % str(era_def["name"])
		_era_badge_label.add_theme_color_override("font_color", era_def.get("tint_color", Color("c49a6c")))

	var s: Dictionary = _civ_ref.stockpiles
	if _gold_label != null:
		_gold_label.text = "%d" % int(s.get("gold", 0))
	var food_val: int = int(s.get("food", 0))
	var net_f: float = _civ_ref.net_food_per_sec
	var surplus_req: int = _civ_ref.get_food_surplus_threshold()
	if _food_label != null:
		var sign_s: String = "+" if net_f >= 0.0 else ""
		_food_label.text = "%d (%s%.1f/s)" % [food_val, sign_s, net_f]
		if _civ_ref.is_starving():
			_food_label.add_theme_color_override("font_color", Color("d13b40"))
		elif food_val >= surplus_req and net_f > 0.0:
			_food_label.add_theme_color_override("font_color", Color("a3c95b"))
		else:
			_food_label.add_theme_color_override("font_color", Color("f2efe9"))
	if _wood_label != null:
		_wood_label.text = "%d" % int(s.get("wood", 0))
	if _stone_label != null:
		_stone_label.text = "%d" % int(s.get("stone", 0))
	if _ore_label != null:
		_ore_label.text = "%d" % int(s.get("ore", 0))
	_know_label.text = "%.1f/s" % _civ_ref.get_research_rate_per_sec()
	if _eras_toggle_btn != null:
		if not _civ_ref.active_research_id.is_empty():
			var pct: int = roundi(_civ_ref.get_research_progress_ratio(_civ_ref.active_research_id) * 100.0)
			_eras_toggle_btn.text = "Research\n%d%%" % pct
			_style_button(_eras_toggle_btn, Color("4fd1b5"), Color("141013"))
		elif not _civ_ref.discovered_ideas.is_empty():
			_eras_toggle_btn.text = "Research\nNEW (%d)" % _civ_ref.discovered_ideas.size()
			_style_button(_eras_toggle_btn, Color("ffdf73"), Color("141013"))
		else:
			_eras_toggle_btn.text = "Research"
			_style_button(_eras_toggle_btn, Color("284b63"), Color("f2efe9"))
	if _fp_label != null:
		var ferv: String = "*" if _civ_ref.fervor_timer > 0.0 else ""
		_fp_label.text = "%d%s" % [int(floorf(_civ_ref.faith_points)), ferv]

	var counts: Dictionary = _civ_ref.count_modes()
	_pop_label.text = "%d/%d" % [int(counts["total"]), _civ_ref.pop_cap]

	var alive_rivals: int = 0
	for c_var in _all_civs_ref:
		var other: Civilization = c_var
		if other != null and other != _civ_ref and other.is_alive():
			alive_rivals += 1
	_rivals_label.text = "%d" % alive_rivals

	for b_id_var in _build_buttons.keys():
		var b_id: String = str(b_id_var)
		var btn: Button = _build_buttons[b_id]
		var unlocked: bool = _civ_ref.is_building_unlocked(b_id)
		btn.visible = unlocked
		if unlocked:
			var def: Dictionary = BuildingCatalog.get_def(b_id)
			btn.disabled = not _civ_ref.can_afford(def.get("cost", {}))

	if _barracks_panel != null and _barracks_panel.visible:
		_refresh_barracks_panel()
	if _town_hall_panel != null and _town_hall_panel.visible:
		_refresh_town_hall_panel()
	if _era_tree_drawer != null and _era_tree_drawer.visible:
		_refresh_era_tree_drawer()
	if _miracles_drawer != null and _miracles_drawer.visible:
		_refresh_miracles_drawer()
	if _grimoire_drawer != null and _grimoire_drawer.visible:
		_refresh_grimoire_drawer()
	if _ai_inspector_drawer != null and _ai_inspector_drawer.visible:
		_refresh_ai_inspector()

	var valid_sel: Array = []
	for c in _selected_ref:
		if is_instance_valid(c):
			valid_sel.append(c)

	if _selection_panel != null:
		_selection_panel.visible = not valid_sel.is_empty()

	if valid_sel.is_empty():
		return
	elif valid_sel.size() == 1:
		var c: Citizen = valid_sel[0]
		var c_label: String = "%s (%s)" % [c.citizen_name, c.get_display_role_name()] if not c.citizen_name.is_empty() else "%s #%d" % [c.get_display_role_name(), c.citizen_id + 1]
		_sel_header_label.text = "%s  |  HP %.0f/%.0f  |  Stam %.0f%%" % [c_label, c.hp, c.max_hp, c.stamina]
		var cargo: String = "Cargo: %d/%d %s" % [c.carry_amount, c.carry_capacity, c.carry_type.capitalize()] if c.carry_amount > 0 else ("Spells: %s" % c.get_known_spell_names() if c.is_magic_capable() else "Hunger: %.0f%%" % c.hunger)
		_sel_detail_label.text = "%s  |  %s" % [c.get_status_text(), cargo]

		var stat_parts: Array[String] = []
		if _civ_ref.is_pillar_appraised("tech"):
			stat_parts.append(CitizenStats.format_pillar_summary(c.stats, "tech", _show_exact_stats))
		if _civ_ref.is_pillar_appraised("magic"):
			stat_parts.append(CitizenStats.format_pillar_summary(c.stats, "magic", _show_exact_stats))
		if _civ_ref.is_pillar_appraised("faith"):
			stat_parts.append(CitizenStats.format_pillar_summary(c.stats, "faith", _show_exact_stats))

		if _sel_stats_label != null:
			_sel_stats_label.visible = not stat_parts.is_empty()
			_sel_stats_label.text = "  |  ".join(stat_parts)
		if _sel_exact_btn != null:
			_sel_exact_btn.visible = not stat_parts.is_empty()
			_sel_exact_btn.text = "Grades" if _show_exact_stats else "Exact"

		_auto_btn.disabled = not c.is_manual()
		_deselect_btn.disabled = false
	else:
		var manual_n: int = 0
		var mil_sel: int = 0
		for c in valid_sel:
			if c.is_manual():
				manual_n += 1
			if c.role != "worker":
				mil_sel += 1
		_sel_header_label.text = "%d Selected (%d Mil, %d Manual)" % [valid_sel.size(), mil_sel, manual_n]
		_sel_detail_label.text = "Tap/Right-Click: Move, Harvest, Build, Study, Pray, Attack"
		if _sel_stats_label != null:
			_sel_stats_label.visible = false
		if _sel_exact_btn != null:
			_sel_exact_btn.visible = false
		_auto_btn.disabled = (manual_n == 0)
		_deselect_btn.disabled = false


func _refresh_barracks_panel() -> void:
	if _barracks_panel == null:
		return
	if _civ_ref == null or not is_instance_valid(_selected_building_ref):
		_barracks_panel.visible = false
		return
	var b_id: String = str(_selected_building_ref.get("building_id"))
	var is_trainer: bool = (b_id == "training_grounds" or b_id == "barracks" or b_id == "mech_bay")
	var b_name: String = str(_selected_building_ref.get("display_name")) if not str(_selected_building_ref.get("display_name")).is_empty() else b_id.replace("_", " ").capitalize()
	var inv: Dictionary = _selected_building_ref.get("local_inventory")
	var q_arr: Array = _selected_building_ref.get("pending_train_queue")
	var q_txt: String = " | Queue: %d" % q_arr.size() if not q_arr.is_empty() else ""
	if is_trainer:
		_barracks_title_label.text = "%s — Stock: %dW %dS %dO %dOil%s" % [
			b_name,
			int(inv.get("wood", 0)),
			int(inv.get("stone", 0)),
			int(inv.get("ore", 0)),
			int(inv.get("oil", 0)),
			q_txt,
		]
	else:
		_barracks_title_label.text = b_name

	# In-place building upgrade button (e.g. Training Grounds -> Barracks, Palisade -> Stone Wall)
	if _barracks_upgrade_btn != null:
		var up_id: String = str(_selected_building_ref.call("get_upgrade_target_id")) if _selected_building_ref.has_method("get_upgrade_target_id") else ""
		if not up_id.is_empty():
			var up_def: Dictionary = BuildingCatalog.get_def(up_id)
			var up_name: String = str(up_def.get("name", up_id.capitalize()))
			var up_g: int = int(_selected_building_ref.call("get_upgrade_gold_cost")) if _selected_building_ref.has_method("get_upgrade_gold_cost") else 0
			_barracks_upgrade_btn.visible = true
			_barracks_upgrade_btn.text = "Upgrade -> %s (%dG)" % [up_name, up_g]
			_barracks_upgrade_btn.disabled = not bool(_selected_building_ref.call("can_upgrade_in_place"))
		else:
			_barracks_upgrade_btn.visible = false

	_barracks_melee_btn.visible = is_trainer
	_barracks_ranged_btn.visible = is_trainer
	_barracks_heavy_btn.visible = is_trainer
	for sb_var in _barracks_special_btns.values():
		(sb_var as Button).visible = false
	if not is_trainer:
		return

	var has_worker: bool = false
	for c_var in _civ_ref.citizens:
		if is_instance_valid(c_var) and str(c_var.get("role")) == "worker":
			has_worker = true
			break
	var q_full: bool = q_arr.size() >= 6

	var front_r: String = _civ_ref.get_frontline_unit_role()
	if b_id == "training_grounds" and front_r != "clubman" and front_r != "spearman":
		front_r = "spearman" if _civ_ref.has_tech("stone_tools") else "clubman"
	var front_req: Dictionary = Building.get_unit_supply_requirement(front_r)
	var front_gold: int = Building.get_unit_gold_cost(front_r, _civ_ref)
	var rang_r: String = _civ_ref.get_ranged_unit_role()
	if b_id == "training_grounds" and rang_r != "slingshotter" and rang_r != "archer":
		rang_r = "archer" if _civ_ref.has_tech("hunting") else "slingshotter"
	var rang_req: Dictionary = Building.get_unit_supply_requirement(rang_r)
	var rang_gold: int = Building.get_unit_gold_cost(rang_r, _civ_ref)

	_barracks_melee_btn.text = "%s (%dG+%d%s)" % [front_r.replace("_", " ").capitalize(), front_gold, int(front_req["amount"]), str(front_req["key"]).substr(0, 1).to_upper()]
	_barracks_melee_btn.disabled = (not has_worker) or q_full or (not _civ_ref.can_afford({ "gold": front_gold }))
	_barracks_ranged_btn.text = "%s (%dG+%d%s)" % [rang_r.replace("_", " ").capitalize(), rang_gold, int(rang_req["amount"]), str(rang_req["key"]).substr(0, 1).to_upper()]
	_barracks_ranged_btn.disabled = (not has_worker) or q_full or (not _civ_ref.can_afford({ "gold": rang_gold }))

	# Unlockable specialist / era unit buttons (Torchbearer, Shaman, Dog, Horseman, Chariot, Wagon)
	var special_unlocks: Dictionary = {
		"torchbearer": _civ_ref.has_tech("controlled_fire"),
		"shaman": _civ_ref.has_tech("burial_rites"),
		"dog": _civ_ref.has_tech("animal_training"),
		"horseman": _civ_ref.has_tech("animal_training"),
		"chariot": _civ_ref.has_tech("chariots_and_wagons"),
		"wagon": _civ_ref.has_tech("chariots_and_wagons"),
	}
	for s_role in special_unlocks.keys():
		if _barracks_special_btns.has(s_role) and bool(special_unlocks[s_role]):
			var s_btn: Button = _barracks_special_btns[s_role]
			var s_req: Dictionary = Building.get_unit_supply_requirement(s_role)
			var s_gold: int = Building.get_unit_gold_cost(s_role, _civ_ref)
			s_btn.visible = true
			s_btn.text = "%s (%dG+%d%s)" % [s_role.capitalize(), s_gold, int(s_req["amount"]), str(s_req["key"]).substr(0, 1).to_upper()]
			var pop_ok: bool = (_civ_ref.citizens.size() < _civ_ref.pop_cap) if s_role == "dog" else has_worker
			s_btn.disabled = (not pop_ok) or q_full or (not _civ_ref.can_afford({ "gold": s_gold }))

	if b_id == "mech_bay" or _civ_ref.has_tech("robotics"):
		var mech_req: Dictionary = Building.get_unit_supply_requirement("mech")
		var mech_gold: int = Building.get_unit_gold_cost("mech", _civ_ref)
		_barracks_heavy_btn.visible = true
		_barracks_heavy_btn.text = "Mech (%dG + %d %s)" % [mech_gold, int(mech_req["amount"]), str(mech_req["key"]).capitalize()]
		_barracks_heavy_btn.disabled = _civ_ref.citizens.size() >= _civ_ref.pop_cap or q_full or (not _civ_ref.can_afford({ "gold": mech_gold }))
	elif _civ_ref.has_tech("combustion"):
		var tank_req: Dictionary = Building.get_unit_supply_requirement("tank")
		var tank_gold: int = Building.get_unit_gold_cost("tank", _civ_ref)
		_barracks_heavy_btn.visible = true
		_barracks_heavy_btn.text = "Tank (%dG + %d %s)" % [tank_gold, int(tank_req["amount"]), str(tank_req["key"]).capitalize()]
		_barracks_heavy_btn.disabled = _civ_ref.citizens.size() >= _civ_ref.pop_cap or q_full or (not _civ_ref.can_afford({ "gold": tank_gold }))
	else:
		var sh_req: Dictionary = Building.get_unit_supply_requirement("wood_shield")
		var sh_gold: int = Building.get_unit_gold_cost("wood_shield", _civ_ref)
		_barracks_heavy_btn.visible = true
		_barracks_heavy_btn.text = "Wood Shield (%dG + %d %s)" % [sh_gold, int(sh_req["amount"]), str(sh_req["key"]).capitalize()]
		_barracks_heavy_btn.disabled = (not has_worker) or q_full or (not _civ_ref.can_afford({ "gold": sh_gold }))


func _refresh_town_hall_panel() -> void:
	if _town_hall_panel == null:
		return
	if _civ_ref == null or not is_instance_valid(_selected_building_ref):
		_town_hall_panel.visible = false
		return
	var b_id: String = str(_selected_building_ref.get("building_id"))
	var is_shed: bool = (b_id == "shed_house")
	var gold_val: int = int(_civ_ref.stockpiles.get("gold", 0))

	if is_shed:
		var shed_b: Building = _selected_building_ref as Building
		var stored_tot: int = shed_b.get_total_local_stock() if shed_b != null else 0
		var req_tot: int = shed_b.get_total_shed_min_requests() if shed_b != null else 0
		if _th_header_label != null:
			_th_header_label.text = "Storage Shed — Stored: %d/%d  |  Min Requests: %d/%d (No Auto-Sell)" % [
				stored_tot, Building.SHED_MAX_STORAGE, req_tot, Building.SHED_MAX_STORAGE
			]
		for res_key in Civilization.STORABLE_RESOURCES:
			if not _th_rows.has(res_key):
				continue
			var row: Dictionary = _th_rows[res_key]
			var row_box: Control = row["box"]
			if res_key == "food":
				row_box.visible = false
				continue
			row_box.visible = true
			var have: int = int(shed_b.local_inventory.get(res_key, 0)) if shed_b != null else 0
			var min_req: int = int(shed_b.min_resource_requests.get(res_key, 0)) if shed_b != null else 0
			var lbl: Label = row["stock"]
			lbl.text = "%s: %d stored  |  Min Request: %d" % [res_key.capitalize(), have, min_req]
			lbl.add_theme_color_override("font_color", Color("a3c95b") if have >= min_req and min_req > 0 else Color("f2efe9"))
			var m_btn: Button = row["minus"]
			m_btn.disabled = (min_req <= 0)
			var p_btn: Button = row["plus"]
			p_btn.disabled = (req_tot >= Building.SHED_MAX_STORAGE)
			var s_btn: Button = row["sell"]
			s_btn.visible = false
			var a_btn: Button = row["auto"]
			a_btn.visible = false
		return

	# Capital (Town Hall): Auto-sells delivered Wood/Stone/Ore/Oil for Gold; stores Food
	var alloc: int = _civ_ref.get_allocated_storage_cap()
	var total_max: int = _civ_ref.storage_max_total
	var free_c: int = _civ_ref.get_free_storage_cap()
	if _th_header_label != null:
		_th_header_label.text = "Capital Trade Depot  |  Delivered Materials Auto-Sell -> Gold: %dG  |  Cap %d/%d" % [gold_val, alloc, total_max]
	for res_key in Civilization.STORABLE_RESOURCES:
		if not _th_rows.has(res_key):
			continue
		var row: Dictionary = _th_rows[res_key]
		var row_box: Control = row["box"]
		row_box.visible = true
		var have: int = int(_civ_ref.stockpiles.get(res_key, 0))
		var cap: int = _civ_ref.get_resource_cap(res_key)
		var price: int = _civ_ref.get_sell_price(res_key)
		var auto_on: bool = _civ_ref.is_auto_sell(res_key)
		var lbl: Label = row["stock"]
		var m_btn: Button = row["minus"]
		var p_btn: Button = row["plus"]
		var s_btn: Button = row["sell"]
		var a_btn: Button = row["auto"]
		if res_key == "food":
			lbl.text = "Food: %d / %d (%dG ea)" % [have, cap, price]
			lbl.add_theme_color_override("font_color", Color("ffdf73") if auto_on else Color("f2efe9"))
			m_btn.visible = true
			p_btn.visible = true
			m_btn.disabled = (cap <= 0)
			p_btn.disabled = (free_c <= 0)
			s_btn.visible = true
			var sell_n: int = mini(10, have)
			s_btn.text = "Sell %d (+%dG)" % [sell_n, sell_n * price] if sell_n > 0 else "Sell (0)"
			s_btn.disabled = (have <= 0)
			a_btn.visible = true
			a_btn.text = "Auto-Sell: ON" if auto_on else "Auto-Sell: OFF"
			_style_button(a_btn, Color("d4a237") if auto_on else Color("284b63"), Color("141013") if auto_on else Color("f2efe9"))
		else:
			lbl.text = "%s: %d in Sheds  |  Capital Auto-Sells (+%dG ea)" % [res_key.capitalize(), have, price]
			lbl.add_theme_color_override("font_color", Color("ffdf73"))
			m_btn.visible = false
			p_btn.visible = false
			s_btn.visible = false
			a_btn.visible = false


func _refresh_era_tree_drawer() -> void:
	if _civ_ref == null:
		return
	var cur_era: String = _civ_ref.current_era
	var era_def: Dictionary = EraCatalog.get_era_def(cur_era)
	var avg_int: int = roundi(_civ_ref.get_average_intelligence())
	var sch_n: int = _civ_ref.count_buildings("school", false)
	var lib_n: int = _civ_ref.count_buildings("library", false)
	var rate: float = _civ_ref.get_research_rate_per_sec()

	if _era_header_label != null:
		_era_header_label.text = "Research Map — %s  ·  %d Discovered  ·  %d Ideas  ·  Speed: %.1f/s" % [
			str(era_def.get("name", cur_era.capitalize())),
			_civ_ref.researched_techs.size(),
			_civ_ref.discovered_ideas.size(),
			rate,
		]

	if _era_alignment_label != null:
		var al: Dictionary = _civ_ref.alignment_state
		var t_pct: int = roundi(float(al.get("tech_ratio", 0.33)) * 100.0)
		var f_pct: int = roundi(float(al.get("faith_ratio", 0.33)) * 100.0)
		var m_pct: int = roundi(float(al.get("magic_ratio", 0.33)) * 100.0)
		var syn_list: Array = al.get("synergies", [])
		var syn_tag: String = ""
		if not syn_list.is_empty():
			var pretty: Array[String] = []
			for sv in syn_list:
				pretty.append(str(sv).replace("_", " ").capitalize())
			syn_tag = "  |  Synergies: %s" % ", ".join(pretty)
		_era_alignment_label.text = "Avg INT: %d · Schools: %d · Libraries: %d  |  Mix: T%d%% F%d%% M%d%%%s" % [
			avg_int, sch_n, lib_n, t_pct, f_pct, m_pct, syn_tag
		]

	# Auto-focus the active project (or first sparked idea) if nothing valid is selected
	if not _selected_bubble_tech_id.is_empty():
		var still_visible: bool = _civ_ref.has_tech(_selected_bubble_tech_id) or _civ_ref.discovered_ideas.has(_selected_bubble_tech_id)
		if not still_visible:
			_selected_bubble_tech_id = ""
	if _selected_bubble_tech_id.is_empty():
		if not _civ_ref.active_research_id.is_empty() and _civ_ref.discovered_ideas.has(_civ_ref.active_research_id):
			_selected_bubble_tech_id = _civ_ref.active_research_id
		elif not _civ_ref.discovered_ideas.is_empty():
			var first_ids: Array = _civ_ref.discovered_ideas.keys()
			first_ids.sort()
			_selected_bubble_tech_id = str(first_ids[0])

	if _research_bubble_map != null:
		_research_bubble_map.selected_tech_id = _selected_bubble_tech_id
		_research_bubble_map.refresh_for_civ(_civ_ref)

	_refresh_bubble_inspector()


func _refresh_bubble_inspector() -> void:
	if _civ_ref == null or _bubble_info_title == null or _bubble_info_desc == null or _bubble_info_bar == null or _bubble_info_action_btn == null:
		return

	if _selected_bubble_tech_id.is_empty() or not EraCatalog.has_tech(_selected_bubble_tech_id):
		var done_n: int = _civ_ref.researched_techs.size()
		var idea_n: int = _civ_ref.discovered_ideas.size()
		_bubble_info_title.text = "Research Constellation  ·  %d Completed  ·  %d Waiting Ideas" % [done_n, idea_n]
		_bubble_info_desc.text = "Drag to pan, scroll or use +/- to zoom, and tap any bubble to inspect. Tap a sparked idea twice (or click Research) to focus research on it."
		_bubble_info_bar.visible = false
		_bubble_info_action_btn.visible = false
		return

	var tid: String = _selected_bubble_tech_id
	var tdef: Dictionary = EraCatalog.get_tech_def(tid)
	var t_name: String = str(tdef.get("name", tid))
	var rate: float = _civ_ref.get_research_rate_per_sec()
	var cost_mult: float = float(_civ_ref.alignment_state.get("tech_cost_mult", 1.0))
	var req_w: float = EraCatalog.get_research_work_required(tid, cost_mult)
	var cur_w: float = float(_civ_ref.research_progress.get(tid, 0.0))
	var pct: float = clampf((cur_w / maxf(1.0, req_w)) * 100.0, 0.0, 100.0)
	var is_done: bool = _civ_ref.has_tech(tid)
	var is_active: bool = (_civ_ref.active_research_id == tid)

	_bubble_info_desc.text = _format_tech_detail_line(tdef)
	_bubble_info_action_btn.visible = true

	if is_done:
		_bubble_info_title.text = "%s  ·  Completed" % t_name
		_bubble_info_bar.visible = false
		_bubble_info_action_btn.text = "Done"
		_bubble_info_action_btn.disabled = true
		_style_button(_bubble_info_action_btn, Color("2e5a36"), Color("ffdf73"))
	elif is_active:
		var eta_sec: int = maxi(1, ceili((req_w - cur_w) / maxf(0.1, rate)))
		var eta_mins: int = floori(float(eta_sec) / 60.0)
		var eta_str: String = "%dm %ds" % [eta_mins, eta_sec % 60] if eta_mins > 0 else "%ds" % eta_sec
		_bubble_info_title.text = "%s  ·  Active  (%d/%d · %d%% · ~%s)" % [t_name, int(floorf(cur_w)), int(ceilf(req_w)), roundi(pct), eta_str]
		_bubble_info_bar.value = pct
		_bubble_info_bar.visible = true
		_bubble_info_action_btn.text = "Pause"
		_bubble_info_action_btn.disabled = false
		_style_button(_bubble_info_action_btn, Color("576069"), Color("f2efe9"))
	else:
		var meta: Dictionary = _civ_ref.discovered_ideas.get(tid, {})
		var trig_s: String = EraCatalog.describe_trigger(str(meta.get("trigger", "")))
		var saved_tag: String = "  ·  Saved %d%%" % roundi(pct) if cur_w > 0.5 else ""
		_bubble_info_title.text = "%s  ·  Sparked from %s%s" % [t_name, trig_s, saved_tag]
		_bubble_info_bar.value = pct
		_bubble_info_bar.visible = (cur_w > 0.5)
		_bubble_info_action_btn.text = "Resume" if cur_w > 0.5 else "Research"
		_bubble_info_action_btn.disabled = false
		_style_button(_bubble_info_action_btn, Color("4fd1b5"), Color("141013"))


func _format_tech_detail_line(tdef: Dictionary) -> String:
	var parts: Array[String] = [str(tdef.get("summary", ""))]
	var b_list: Array = tdef.get("unlocks_buildings", [])
	var u_list: Array = tdef.get("unlocks_units", [])
	var unlock_tags: Array[String] = []
	if not b_list.is_empty():
		var b_names: Array[String] = []
		for b_id_var in b_list:
			var bdef: Dictionary = BuildingCatalog.get_def(str(b_id_var))
			b_names.append(str(bdef.get("name", str(b_id_var).capitalize())))
		unlock_tags.append("Buildings: " + ", ".join(b_names))
	if not u_list.is_empty():
		var u_names: Array[String] = []
		for u_id_var in u_list:
			u_names.append(str(u_id_var).replace("_", " ").capitalize())
		unlock_tags.append("Units: " + ", ".join(u_names))
	if not unlock_tags.is_empty():
		parts.append(" | ".join(unlock_tags))
	return "\n".join(parts)


func _refresh_era_tech_inspector() -> void:
	_refresh_era_tree_drawer()


func _refresh_grimoire_drawer() -> void:
	if _civ_ref == null or _grimoire_header_label == null or _grimoire_body_label == null:
		return
	var wiz_n: int = _civ_ref.count_wizards()
	var arch_n: int = _civ_ref.spell_archive.size()
	var unarch: Array[Dictionary] = _civ_ref.get_unarchived_wizard_spells()
	var lost_n: int = _civ_ref.lost_lore.size()
	_grimoire_header_label.text = "Grimoire — Wizards: %d | Archived: %d | Unarchived: %d | Lost Lore: %d" % [wiz_n, arch_n, unarch.size(), lost_n]

	var lines: Array[String] = []
	if arch_n > 0:
		lines.append("[Archived in Library]")
		for sp_var in _civ_ref.spell_archive.values():
			if sp_var is Dictionary:
				var sp: Dictionary = sp_var
				lines.append("  • %s — Pwr %d · Stab %d · %.0f MP (Surge %.0f%%)" % [
					str(sp.get("name", "Spell")),
					int(sp.get("power", 0)),
					int(sp.get("stability", 0)),
					float(sp.get("mana_cost", 0.0)),
					float(sp.get("wild_surge_chance", 0.0)) * 100.0,
				])
	if not unarch.is_empty():
		lines.append("[Unarchived — Visit Library or Risk Losing!]")
		for sp in unarch:
			lines.append("  • %s — Pwr %d · Stab %d" % [str(sp.get("name", "Spell")), int(sp.get("power", 0)), int(sp.get("stability", 0))])
	if lost_n > 0:
		lines.append("[Lost Lore — Must Rediscover From Scratch]")
		for lore in _civ_ref.lost_lore:
			lines.append("  • %s (%s)" % [str(lore.get("name", "Unknown")), str(lore.get("element", "void")).capitalize()])
	if lines.is_empty():
		lines.append("Build a Magic School to train Arcane Affinity (>=60) and invent procedural spells, and a Library to archive them for future generations.")
	_grimoire_body_label.text = "\n".join(lines)


func _refresh_miracles_drawer() -> void:
	if _civ_ref == null:
		return
	var tier: int = _civ_ref.get_holy_tier()
	var tier_name: String = MiracleCatalog.HOLY_TIER_NAMES[clampi(tier, 0, MiracleCatalog.HOLY_TIER_NAMES.size() - 1)]
	var mult: float = _civ_ref.get_miracle_cost_mult()
	if _miracles_header_label != null:
		var bonus_s: String = ""
		if _civ_ref.age_of_miracles_timer > 0.0:
			bonus_s += " | Age of Miracles (%.0fs, -50%% FP)" % ceilf(_civ_ref.age_of_miracles_timer)
		if _civ_ref.fervor_timer > 0.0:
			bonus_s += " | Fervor (+25%% FP)"
		_miracles_header_label.text = "Faith Miracles — Holy Tier: %s | FP: %d%s" % [tier_name, int(floorf(_civ_ref.faith_points)), bonus_s]

	for m_id_var in _miracle_buttons.keys():
		var m_id: String = str(m_id_var)
		var btn: Button = _miracle_buttons[m_id]
		var def: Dictionary = MiracleCatalog.get_def(m_id)
		var short_n: String = str(def["short_name"])
		var req_t: int = int(def["holy_tier"])
		var req_t_name: String = MiracleCatalog.HOLY_TIER_NAMES[clampi(req_t, 0, MiracleCatalog.HOLY_TIER_NAMES.size() - 1)]
		var cost: int = MiracleCatalog.get_effective_fp_cost(m_id, mult)
		var avail: bool = _civ_ref.is_miracle_available(m_id)
		var cd: float = _civ_ref.get_miracle_cooldown(m_id)

		if not avail:
			var req_p: String = str(def.get("requires_purity", ""))
			btn.text = "%s [%s]" % [short_n, "Theocracy" if not req_p.is_empty() else req_t_name]
			btn.disabled = true
			_style_button(btn, Color("1b2632"), Color("576069"))
		elif cd > 0.1:
			btn.text = "%s (%.0fs)" % [short_n, ceilf(cd)]
			btn.disabled = true
			_style_button(btn, Color("284b63"), Color("8b939c"))
		else:
			btn.text = "%s (%d FP)" % [short_n, cost]
			var can_cast: bool = _civ_ref.can_cast_miracle(m_id)
			btn.disabled = not can_cast
			var mcol: Color = def.get("color", Color("ffdf73"))
			if can_cast:
				_style_button(btn, mcol.darkened(0.32), Color("f2efe9"))
			else:
				_style_button(btn, Color("284b63"), Color("8b939c"))


func _refresh_spells_drawer() -> void:
	if _civ_ref == null:
		return
	for s_id_var in _spell_buttons.keys():
		var s_id: String = str(s_id_var)
		var btn: Button = _spell_buttons[s_id]
		var def: Dictionary = SpellCatalog.get_def(s_id)
		var short_n: String = str(def["short_name"])
		var curr_tag: String = str(def["currency"]).substr(0, 1).to_upper()
		var cost: int = int(def["cost"])
		var unlocked: bool = _civ_ref.is_spell_unlocked(s_id)
		var cd: float = _civ_ref.get_spell_cooldown(s_id)

		if not unlocked:
			btn.text = "%s [Locked]" % short_n
			btn.disabled = true
		elif cd > 0.1:
			btn.text = "%s (%.0fs)" % [short_n, ceilf(cd)]
			btn.disabled = true
		else:
			btn.text = "%s (%d%s)" % [short_n, cost, curr_tag]
			btn.disabled = not _civ_ref.can_cast_spell(s_id)


func _refresh_progression_drawer() -> void:
	if _civ_ref == null:
		return
	for n_id_var in _node_buttons.keys():
		var n_id: String = str(n_id_var)
		var btn: Button = _node_buttons[n_id]
		var def: Dictionary = ProgressionCatalog.get_node_def(n_id)
		var n_name: String = str(def["name"])
		var curr: String = str(def["currency"])
		var cost_tag: String = "%d%s" % [int(def["cost"]), curr.substr(0, 1).to_upper()]
		var is_unlocked: bool = _civ_ref.has_unlock(n_id)
		var can_buy: bool = ProgressionCatalog.can_unlock(n_id, _civ_ref.unlocked_nodes, _civ_ref.stockpiles)
		var prereq_ok: bool = ProgressionCatalog.is_prereq_met(n_id, _civ_ref.unlocked_nodes)

		if is_unlocked:
			btn.text = "[OK] %s" % n_name
			btn.disabled = true
			_style_button(btn, Color("3e7343"), Color("ffdf73"))
		elif can_buy:
			btn.text = "%s (%s)" % [n_name, cost_tag]
			btn.disabled = false
			_style_button(btn, _branch_color(str(def["branch"])), Color("f2efe9"))
		else:
			btn.text = "%s (%s)%s" % [n_name, cost_tag, "" if prereq_ok else " [Locked]"]
			btn.disabled = true
			_style_button(btn, Color("284b63"), Color("8b939c"))

	if _civ_ref.active_synergies.is_empty():
		_synergy_label.text = "Hybrid Synergies: Mix Tech+Magic (Magitek), Tech+Faith (Crusaders), Magic+Faith (Theocracy)"
		_synergy_label.add_theme_color_override("font_color", Color("b8b0a4"))
	else:
		var syn_names: Array[String] = []
		for sid in _civ_ref.active_synergies:
			var sdef: Dictionary = ProgressionCatalog.get_synergy_def(sid)
			syn_names.append(str(sdef.get("name", sid)))
		_synergy_label.text = "Active Synergies: %s" % ", ".join(syn_names)
		_synergy_label.add_theme_color_override("font_color", Color("ffdf73"))

	for role_var in _spec_buttons.keys():
		var r: String = str(role_var)
		var sbtn: Button = _spec_buttons[r]
		sbtn.disabled = not _civ_ref.can_recruit_specialist(r)


func _refresh_ai_inspector() -> void:
	if _inspector_cards_hbox == null:
		return
	for ch in _inspector_cards_hbox.get_children():
		ch.queue_free()

	for ai_var in _rival_ais_ref:
		var ai: CivTacticalAI = ai_var
		if ai == null or ai.civ == null:
			continue
		var c: Civilization = ai.civ
		var dir: Dictionary = ai.active_directive
		var dip: Dictionary = dir.get("diplomacy", {})
		var wf: Dictionary = c.workforce_weights

		var card := _make_panel(Color("141013"), c.banner_color)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_inspector_cards_hbox.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		cv.add_child(_make_label("%s (%s)" % [c.civ_name, c.archetype.capitalize()], c.banner_color.lightened(0.25), 14))
		var e_def: Dictionary = EraCatalog.get_era_def(c.current_era)
		var pur: String = str(c.alignment_state.get("purity", ""))
		var pur_tag: String = pur.capitalize() if not pur.is_empty() else "Mixed"
		cv.add_child(_make_label("%s · %s · Pop %d/%d · Mil %d" % [
			str(e_def.get("name", c.current_era.capitalize())), pur_tag, c.citizens.size(), c.pop_cap, c.count_military()
		], Color("f2efe9"), 12))
		cv.add_child(_make_label("FP %d · Wizards %d · Archive %d" % [
			int(floorf(c.faith_points)), c.count_wizards(), c.spell_archive.size()
		], Color("e68cf7"), 11))

		var src_tag: String = "GEMINI" if ai.directive_source == "gemini" else "OFFLINE"
		var strat_txt: String = "[%s] %s · %s" % [
			src_tag,
			str(dir.get("grand_strategy", "expand")).to_upper(),
			str(dip.get("stance", "wary")).to_upper(),
		]
		cv.add_child(_make_label(strat_txt, Color("ffdf73") if ai.directive_source == "gemini" else Color("6bb8c9"), 12))

		var thought_lbl := _make_label("Thought: %s" % str(dir.get("thought", "Planning...")), Color("e8d29c"), 12)
		thought_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(thought_lbl)

		var focus_txt: String = "Focus: F:%d%% W:%d%% S:%d%%" % [
			roundi(float(wf.get("food", 0.0)) * 100.0),
			roundi(float(wf.get("wood", 0.0)) * 100.0),
			roundi(float(wf.get("stone", 0.0)) * 100.0),
		]
		cv.add_child(_make_label(focus_txt, Color("b8b0a4"), 11))

		var prio_u: String = str(dir.get("priority_unlock", "none"))
		cv.add_child(_make_label("Next Unlock: %s" % (prio_u if not prio_u.is_empty() else "Done"), Color("e68cf7"), 11))


func _refresh_gemini_modal_buttons() -> void:
	if _cfg_enabled_btn != null:
		_cfg_enabled_btn.text = "Gemini Live Overlord: ON" if _cfg_enabled_val else "Gemini Live Overlord: OFF"
		_style_button(_cfg_enabled_btn, Color("3e7343") if _cfg_enabled_val else Color("576069"), Color("f2efe9"))
	if _cfg_preset_btn != null:
		var p_txt: String = "Auto (3.5-Flash-Lite + 4-Hydrogen War)"
		if _cfg_preset_val == "economy_lite":
			p_txt = "Economy Lite (gemini-3.5-flash-lite, minimal)"
		elif _cfg_preset_val == "war_council":
			p_txt = "War Council (gemini-4-hydrogen, low)"
		_cfg_preset_btn.text = "Model: %s" % p_txt
	if _cfg_interval_btn != null:
		_cfg_interval_btn.text = "Council Interval: %.0fs" % _cfg_interval_val


func _branch_color(branch: String) -> Color:
	match branch:
		"magic":
			return Color("7a3ba3")
		"faith":
			return Color("d4a237")
		_:
			return Color("257ec4")


func _build_ui() -> void:
	_safe_margin = MarginContainer.new()
	_safe_margin.name = "SafeAreaMargin"
	_safe_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_safe_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 5)
	_safe_margin.add_child(root_vbox)

	# --- TOP BAR ---
	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_theme_constant_override("separation", 5)
	root_vbox.add_child(top_bar)

	var res_panel := _make_panel(Color("1b2632"), Color("576069"))
	res_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_panel.custom_minimum_size = Vector2(120, 0)
	top_bar.add_child(res_panel)

	var res_scroll := ScrollContainer.new()
	res_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	res_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	res_scroll.follow_focus = false
	res_panel.add_child(res_scroll)

	var res_hbox := HBoxContainer.new()
	res_hbox.add_theme_constant_override("separation", 4)
	res_scroll.add_child(res_hbox)

	_ui_icons = PixelAtlasFactory.build_ui_icon_textures()
	_civ_title_label = _make_label("Pax Settlement", Color("ffdf73"), 12)
	_era_badge_label = _make_label("[Stone Age]", Color("c49a6c"), 11)
	res_hbox.add_child(_civ_title_label)
	res_hbox.add_child(_era_badge_label)

	var gold_pill: Dictionary = _make_resource_pill(_ui_icons["gold"], "0", Color("ffdf73"), "Gold — earned by selling surplus or auto-sold resources at Town Hall")
	_gold_label = gold_pill["label"]
	res_hbox.add_child(gold_pill["panel"])

	var food_pill: Dictionary = _make_resource_pill(_ui_icons["food"], "22", Color("f2efe9"), "Food — sustains citizens; surplus spawns a new citizen")
	_food_label = food_pill["label"]
	res_hbox.add_child(food_pill["panel"])

	var wood_pill: Dictionary = _make_resource_pill(_ui_icons["wood"], "30", Color("e8d29c"), "Wood — used to build structures")
	_wood_label = wood_pill["label"]
	res_hbox.add_child(wood_pill["panel"])

	var stone_pill: Dictionary = _make_resource_pill(_ui_icons["stone"], "15", Color("c2c7cc"), "Stone — used to build structures")
	_stone_label = stone_pill["label"]
	res_hbox.add_child(stone_pill["panel"])

	var ore_pill: Dictionary = _make_resource_pill(_ui_icons["ore"], "0", Color("8b939c"), "Ore — advanced buildings & units")
	_ore_label = ore_pill["label"]
	res_hbox.add_child(ore_pill["panel"])

	var know_pill: Dictionary = _make_resource_pill(_ui_icons["knowledge"], "0", Color("6bb8c9"), "Knowledge — research Tech Tree eras")
	_know_label = know_pill["label"]
	res_hbox.add_child(know_pill["panel"])

	var fp_pill: Dictionary = _make_resource_pill(_ui_icons["faith"], "0", Color("ffdf73"), "Faith Points — spend on Miracles")
	_fp_label = fp_pill["label"]
	res_hbox.add_child(fp_pill["panel"])

	var pop_pill: Dictionary = _make_resource_pill(_ui_icons["pop"], "8/8", Color("a3c95b"), "Population / Housing Cap")
	_pop_label = pop_pill["label"]
	res_hbox.add_child(pop_pill["panel"])

	var riv_pill: Dictionary = _make_resource_pill(_ui_icons["rivals"], "3", Color("d13b40"), "Active Rival Civilizations")
	_rivals_label = riv_pill["label"]
	res_hbox.add_child(riv_pill["panel"])

	# Speed control buttons: ||, 1x, 2x, 4x
	var spd_panel := _make_panel(Color("1b2632"), Color("576069"))
	top_bar.add_child(spd_panel)
	var spd_hbox := HBoxContainer.new()
	spd_hbox.add_theme_constant_override("separation", 3)
	spd_panel.add_child(spd_hbox)

	var spd_defs: Array[Dictionary] = [
		{ "val": 0.0, "txt": "||" },
		{ "val": 1.0, "txt": "1x" },
		{ "val": 2.0, "txt": "2x" },
		{ "val": 4.0, "txt": "4x" },
	]
	for sd in spd_defs:
		var s_val: float = float(sd["val"])
		var s_btn := _make_thumb_button(str(sd["txt"]), Vector2(34, 36), Color("284b63"))
		s_btn.pressed.connect(func() -> void: speed_selected.emit(s_val))
		spd_hbox.add_child(s_btn)
		_speed_buttons[s_val] = s_btn

	var council_btn := _make_thumb_button("Council", Vector2(64, 40), Color("7a3ba3"))
	council_btn.pressed.connect(func() -> void:
		var open_next: bool = not _ai_inspector_drawer.visible
		_close_all_drawers()
		_ai_inspector_drawer.visible = open_next
		if open_next:
			_refresh_ai_inspector()
	)
	top_bar.add_child(council_btn)

	var gemini_btn := _make_thumb_button("Gemini", Vector2(60, 40), Color("257ec4"))
	gemini_btn.pressed.connect(func() -> void:
		var open_next: bool = not _gemini_modal.visible
		_close_all_drawers()
		_gemini_modal.visible = open_next
		if open_next:
			_refresh_gemini_modal_buttons()
	)
	top_bar.add_child(gemini_btn)

	var new_map_btn := _make_thumb_button("New", Vector2(48, 40), Color("3e7343"))
	new_map_btn.pressed.connect(func() -> void: new_island_requested.emit())
	top_bar.add_child(new_map_btn)

	# --- WORLD CHRONICLE PROCLAMATION TICKER (Hidden per user preference; rival info remains in Council drawer) ---
	var chronicle_panel := _make_panel(Color("141013"), Color("3c7899"))
	chronicle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chronicle_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chronicle_panel.visible = false
	root_vbox.add_child(chronicle_panel)

	var chron_hbox := HBoxContainer.new()
	chron_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chron_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chron_hbox.add_theme_constant_override("separation", 8)
	chronicle_panel.add_child(chron_hbox)

	_ai_status_badge = _make_label("[Offline AI]", Color("4fd1b5"), 12)
	_chronicle_speaker_label = _make_label("World Chronicle:", Color("ffdf73"), 12)
	_chronicle_text_label = _make_label("Rival overlords are surveying the island...", Color("f2efe9"), 12)
	_chronicle_text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chronicle_text_label.clip_text = true
	_chronicle_text_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for lbl in [_ai_status_badge, _chronicle_speaker_label, _chronicle_text_label]:
		chron_hbox.add_child(lbl)

	# --- MIDDLE AREA (Transparent left/center + Top-Right Interactive Minimap Dock) ---
	var mid_hbox := HBoxContainer.new()
	mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(mid_hbox)

	var mid_left_spacer := Control.new()
	mid_left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_hbox.add_child(mid_left_spacer)

	var minimap_col := VBoxContainer.new()
	minimap_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_col.add_theme_constant_override("separation", 4)
	mid_hbox.add_child(minimap_col)

	_minimap_panel = _make_panel(Color("1b2632"), Color("576069"))
	minimap_col.add_child(_minimap_panel)

	var mm_vbox := VBoxContainer.new()
	mm_vbox.add_theme_constant_override("separation", 4)
	_minimap_panel.add_child(mm_vbox)

	minimap = MinimapWidget.new()
	minimap.name = "MinimapWidget"
	minimap.minimap_jumped.connect(func(pos: Vector2) -> void: minimap_jump_requested.emit(pos))
	mm_vbox.add_child(minimap)

	_minimap_toggle_btn = _make_thumb_button("Hide Map", Vector2(132, 30), Color("284b63"))
	_minimap_toggle_btn.pressed.connect(func() -> void:
		minimap.visible = not minimap.visible
		_minimap_toggle_btn.text = "Hide Map" if minimap.visible else "Show Map"
	)
	mm_vbox.add_child(_minimap_toggle_btn)

	# --- VICTORY / SETTLEMENT FALLEN MODAL ---
	_outcome_modal = _make_panel(Color("1b2632"), Color("ffdf73"))
	_outcome_modal.visible = false
	root_vbox.add_child(_outcome_modal)

	var out_vbox := VBoxContainer.new()
	out_vbox.add_theme_constant_override("separation", 8)
	_outcome_modal.add_child(out_vbox)

	_outcome_title_label = _make_label("VICTORY", Color("ffdf73"), 18)
	_outcome_body_label = _make_label("", Color("f2efe9"), 14)
	_outcome_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out_vbox.add_child(_outcome_title_label)
	out_vbox.add_child(_outcome_body_label)

	var out_btns := HBoxContainer.new()
	out_btns.add_theme_constant_override("separation", 10)
	out_vbox.add_child(out_btns)

	_outcome_sandbox_btn = _make_thumb_button("Continue Endless Sandbox", Vector2(210, 50), Color("3e7343"))
	_outcome_sandbox_btn.pressed.connect(func() -> void: continue_sandbox_requested.emit())
	out_btns.add_child(_outcome_sandbox_btn)

	var out_new_btn := _make_thumb_button("New Island", Vector2(140, 50), Color("257ec4"))
	out_new_btn.pressed.connect(func() -> void:
		_outcome_modal.visible = false
		new_island_requested.emit()
	)
	out_btns.add_child(out_new_btn)

	# --- GEMINI SETTINGS MODAL ---
	_gemini_modal = _make_panel(Color("1b2632"), Color("4fd1b5"))
	_gemini_modal.visible = false
	root_vbox.add_child(_gemini_modal)

	var gm_vbox := VBoxContainer.new()
	gm_vbox.add_theme_constant_override("separation", 8)
	_gemini_modal.add_child(gm_vbox)

	var gm_hdr := HBoxContainer.new()
	gm_vbox.add_child(gm_hdr)
	var gm_title := _make_label("Gemini Interactions API Settings (Batched World Council)", Color("ffdf73"), 15)
	gm_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gm_hdr.add_child(gm_title)
	var gm_close := _make_thumb_button("Close", Vector2(76, 38), Color("576069"))
	gm_close.pressed.connect(func() -> void: _gemini_modal.visible = false)
	gm_hdr.add_child(gm_close)

	var gm_row1 := HBoxContainer.new()
	gm_row1.add_theme_constant_override("separation", 8)
	gm_vbox.add_child(gm_row1)

	_cfg_enabled_btn = _make_thumb_button("Gemini Live Overlord: ON", Vector2(210, 44), Color("3e7343"))
	_cfg_enabled_btn.pressed.connect(func() -> void:
		_cfg_enabled_val = not _cfg_enabled_val
		_refresh_gemini_modal_buttons()
	)
	gm_row1.add_child(_cfg_enabled_btn)

	_cfg_preset_btn = _make_thumb_button("Model: Auto", Vector2(310, 44), Color("284b63"))
	_cfg_preset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cfg_preset_btn.pressed.connect(func() -> void:
		if _cfg_preset_val == "auto": _cfg_preset_val = "economy_lite"
		elif _cfg_preset_val == "economy_lite": _cfg_preset_val = "war_council"
		else: _cfg_preset_val = "auto"
		_refresh_gemini_modal_buttons()
	)
	gm_row1.add_child(_cfg_preset_btn)

	_cfg_interval_btn = _make_thumb_button("Council Interval: 38s", Vector2(180, 44), Color("284b63"))
	_cfg_interval_btn.pressed.connect(func() -> void:
		if _cfg_interval_val < 30.0: _cfg_interval_val = 38.0
		elif _cfg_interval_val < 50.0: _cfg_interval_val = 60.0
		else: _cfg_interval_val = 25.0
		_refresh_gemini_modal_buttons()
	)
	gm_row1.add_child(_cfg_interval_btn)

	var key_row := HBoxContainer.new()
	key_row.add_theme_constant_override("separation", 8)
	gm_vbox.add_child(key_row)
	key_row.add_child(_make_label("API Key:", Color("f2efe9"), 13))
	_cfg_key_edit = LineEdit.new()
	_cfg_key_edit.secret = true
	_cfg_key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cfg_key_edit.custom_minimum_size = Vector2(320, 40)
	_cfg_key_edit.placeholder_text = "Paste Gemini API Key (encrypted in user://) or use Proxy"
	key_row.add_child(_cfg_key_edit)

	var url_row := HBoxContainer.new()
	url_row.add_theme_constant_override("separation", 8)
	gm_vbox.add_child(url_row)
	url_row.add_child(_make_label("Endpoint:", Color("f2efe9"), 13))
	_cfg_url_edit = LineEdit.new()
	_cfg_url_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cfg_url_edit.custom_minimum_size = Vector2(320, 40)
	_cfg_url_edit.text = GeminiCommander.DEFAULT_ENDPOINT
	url_row.add_child(_cfg_url_edit)

	var gm_actions := HBoxContainer.new()
	gm_actions.add_theme_constant_override("separation", 10)
	gm_vbox.add_child(gm_actions)

	_cfg_test_status_label = _make_label("Stored encrypted on device; custom proxy URL supported for Android release.", Color("b8b0a4"), 12)
	_cfg_test_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gm_actions.add_child(_cfg_test_status_label)

	var test_btn := _make_thumb_button("Test Connection", Vector2(142, 46), Color("257ec4"))
	test_btn.pressed.connect(func() -> void:
		gemini_settings_saved.emit(_cfg_enabled_val, _cfg_key_edit.text, _cfg_url_edit.text, _cfg_preset_val, _cfg_interval_val)
		_cfg_test_status_label.text = "Testing Gemini Interactions API..."
		gemini_test_requested.emit()
	)
	gm_actions.add_child(test_btn)

	var save_btn := _make_thumb_button("Save & Apply", Vector2(128, 46), Color("3e7343"))
	save_btn.pressed.connect(func() -> void:
		gemini_settings_saved.emit(_cfg_enabled_val, _cfg_key_edit.text, _cfg_url_edit.text, _cfg_preset_val, _cfg_interval_val)
		_cfg_test_status_label.text = "Settings saved (encrypted)."
		_cfg_test_status_label.add_theme_color_override("font_color", Color("4fd1b5"))
	)
	gm_actions.add_child(save_btn)

	# --- RIVAL AI INSPECTOR DRAWER ---
	_ai_inspector_drawer = _make_panel(Color("1b2632"), Color("e68cf7"))
	_ai_inspector_drawer.visible = false
	root_vbox.add_child(_ai_inspector_drawer)

	var ai_vbox := VBoxContainer.new()
	ai_vbox.add_theme_constant_override("separation", 6)
	_ai_inspector_drawer.add_child(ai_vbox)

	var ai_hdr := HBoxContainer.new()
	ai_hdr.add_theme_constant_override("separation", 8)
	ai_vbox.add_child(ai_hdr)

	_inspector_status_label = _make_label("Council Status: Offline AI", Color("ffdf73"), 14)
	_inspector_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ai_hdr.add_child(_inspector_status_label)

	var force_btn := _make_thumb_button("Force Council Tick", Vector2(150, 42), Color("7a3ba3"))
	force_btn.pressed.connect(func() -> void: force_council_requested.emit())
	ai_hdr.add_child(force_btn)

	var close_ai_btn := _make_thumb_button("Close", Vector2(76, 42), Color("576069"))
	close_ai_btn.pressed.connect(func() -> void: _ai_inspector_drawer.visible = false)
	ai_hdr.add_child(close_ai_btn)

	_inspector_cards_hbox = HBoxContainer.new()
	_inspector_cards_hbox.add_theme_constant_override("separation", 8)
	ai_vbox.add_child(_inspector_cards_hbox)

	# --- COLLAPSIBLE 3-COLUMN PROGRESSION & SPECIALISTS DRAWER ---
	_progression_drawer = _make_panel(Color("1b2632"), Color("b85cd6"))
	_progression_drawer.visible = false
	root_vbox.add_child(_progression_drawer)

	var prog_vbox := VBoxContainer.new()
	prog_vbox.add_theme_constant_override("separation", 6)
	_progression_drawer.add_child(prog_vbox)

	var prog_hdr := HBoxContainer.new()
	prog_vbox.add_child(prog_hdr)
	var prog_title := _make_label("Open Hybrid Progression (Tech / Arcane Magic / Divine Faith)", Color("ffdf73"), 15)
	prog_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_hdr.add_child(prog_title)
	var close_prog_btn := _make_thumb_button("Close", Vector2(78, 36), Color("576069"))
	close_prog_btn.pressed.connect(func() -> void: _progression_drawer.visible = false)
	prog_hdr.add_child(close_prog_btn)

	var cols_hbox := HBoxContainer.new()
	cols_hbox.add_theme_constant_override("separation", 10)
	prog_vbox.add_child(cols_hbox)

	var branch_specs: Array[Dictionary] = [
		{ "key": "tech", "title": "Tech (Knowledge)", "color": Color("6bb8c9") },
		{ "key": "magic", "title": "Arcane Magic (Mana)", "color": Color("e68cf7") },
		{ "key": "faith", "title": "Divine Faith (Devotion)", "color": Color("ffdf73") },
	]
	for bspec in branch_specs:
		var col_vbox := VBoxContainer.new()
		col_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_vbox.add_theme_constant_override("separation", 4)
		cols_hbox.add_child(col_vbox)

		col_vbox.add_child(_make_label(str(bspec["title"]), bspec["color"], 14))

		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0, 176)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		col_vbox.add_child(scroll)

		var list_vbox := VBoxContainer.new()
		list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list_vbox.add_theme_constant_override("separation", 4)
		scroll.add_child(list_vbox)

		for node_id in ProgressionCatalog.get_branch_nodes(str(bspec["key"])):
			var ndef: Dictionary = ProgressionCatalog.get_node_def(node_id)
			var nbtn := _make_thumb_button(str(ndef["name"]), Vector2(0, 40), Color("284b63"))
			nbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nbtn.tooltip_text = str(ndef["summary"])
			nbtn.pressed.connect(func() -> void: unlock_node_requested.emit(node_id))
			list_vbox.add_child(nbtn)
			_node_buttons[node_id] = nbtn

	_synergy_label = _make_label("Hybrid Synergies: None yet", Color("b8b0a4"), 13)
	prog_vbox.add_child(_synergy_label)

	var spec_hbox := HBoxContainer.new()
	spec_hbox.add_theme_constant_override("separation", 8)
	prog_vbox.add_child(spec_hbox)

	var spec_defs: Array[Dictionary] = [
		{ "role": "pyromancer", "label": "Pyromancer (15F 15M)", "col": Color("f07c38") },
		{ "role": "stone_golem", "label": "Stone Golem (20S 20M)", "col": Color("7a3ba3") },
		{ "role": "priest", "label": "Priest (15F 15D)", "col": Color("4fd1b5") },
		{ "role": "templar", "label": "Templar (15F 15D)", "col": Color("d4a237") },
	]
	for sd in spec_defs:
		var r_key: String = str(sd["role"])
		var sbtn := _make_thumb_button(str(sd["label"]), Vector2(150, 44), sd["col"])
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.pressed.connect(func() -> void: recruit_specialist_requested.emit(r_key))
		spec_hbox.add_child(sbtn)
		_spec_buttons[r_key] = sbtn

	# --- TOUCH SPELL AIM CONFIRM BAR ---
	_spell_confirm_bar = _make_panel(Color("1b2632"), Color("f07c38"))
	_spell_confirm_bar.visible = false
	root_vbox.add_child(_spell_confirm_bar)

	var sp_hbox := HBoxContainer.new()
	sp_hbox.add_theme_constant_override("separation", 12)
	_spell_confirm_bar.add_child(sp_hbox)

	_spell_confirm_label = _make_label("Aim Spell", Color("ffdf73"), 15)
	_spell_confirm_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_hbox.add_child(_spell_confirm_label)

	var cast_now_btn := _make_thumb_button("Cast Spell", Vector2(130, 52), Color("3e7343"))
	cast_now_btn.pressed.connect(func() -> void: confirm_spell_requested.emit())
	sp_hbox.add_child(cast_now_btn)

	var cancel_sp_btn := _make_thumb_button("Cancel", Vector2(96, 52), Color("8f2436"))
	cancel_sp_btn.pressed.connect(func() -> void: cancel_spell_requested.emit())
	sp_hbox.add_child(cancel_sp_btn)

	# --- TOUCH BUILDING PLACEMENT CONFIRM BAR ---
	_placement_bar = _make_panel(Color("1b2632"), Color("4fd1b5"))
	_placement_bar.visible = false
	root_vbox.add_child(_placement_bar)

	var pl_hbox := HBoxContainer.new()
	pl_hbox.add_theme_constant_override("separation", 12)
	_placement_bar.add_child(pl_hbox)

	_placement_label = _make_label("Place Building", Color("ffdf73"), 15)
	_placement_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pl_hbox.add_child(_placement_label)

	_confirm_build_btn = _make_thumb_button("Confirm Build", Vector2(142, 52), Color("3e7343"))
	_confirm_build_btn.pressed.connect(func() -> void: confirm_build_requested.emit())
	pl_hbox.add_child(_confirm_build_btn)

	var cancel_build_btn := _make_thumb_button("Cancel", Vector2(96, 52), Color("8f2436"))
	cancel_build_btn.pressed.connect(func() -> void: cancel_build_requested.emit())
	pl_hbox.add_child(cancel_build_btn)

	# --- ORGANIC EUREKA RESEARCH JOURNAL DRAWER (Full-inset overlay so it never clips on mobile) ---
	_era_tree_drawer = _make_panel(Color("1b2632"), Color("4fd1b5"))
	_era_tree_drawer.visible = false
	_era_tree_drawer.anchor_left = 0.04
	_era_tree_drawer.anchor_top = 0.05
	_era_tree_drawer.anchor_right = 0.96
	_era_tree_drawer.anchor_bottom = 0.95
	_era_tree_drawer.offset_left = 0.0
	_era_tree_drawer.offset_top = 0.0
	_era_tree_drawer.offset_right = 0.0
	_era_tree_drawer.offset_bottom = 0.0
	add_child(_era_tree_drawer)

	var era_vbox := VBoxContainer.new()
	era_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	era_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	era_vbox.add_theme_constant_override("separation", 5)
	_era_tree_drawer.add_child(era_vbox)

	var era_hdr := HBoxContainer.new()
	era_hdr.add_theme_constant_override("separation", 6)
	era_vbox.add_child(era_hdr)

	var era_titles := VBoxContainer.new()
	era_titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	era_hdr.add_child(era_titles)

	_era_header_label = _make_label("Research Map — Stone Age · 0 Discovered", Color("4fd1b5"), 13)
	_era_header_label.clip_text = true
	_era_header_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_era_alignment_label = _make_label("Avg INT: 50 · Schools: 0 · Libraries: 0", Color("c2c7cc"), 11)
	_era_alignment_label.clip_text = true
	_era_alignment_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	era_titles.add_child(_era_header_label)
	era_titles.add_child(_era_alignment_label)

	var zoom_out_btn := _make_thumb_button("-", Vector2(34, 34), Color("24384a"))
	zoom_out_btn.tooltip_text = "Zoom Out"
	zoom_out_btn.pressed.connect(func() -> void:
		if _research_bubble_map != null:
			_research_bubble_map.zoom_by(1.0 / 1.18)
	)
	era_hdr.add_child(zoom_out_btn)

	var zoom_in_btn := _make_thumb_button("+", Vector2(34, 34), Color("24384a"))
	zoom_in_btn.tooltip_text = "Zoom In"
	zoom_in_btn.pressed.connect(func() -> void:
		if _research_bubble_map != null:
			_research_bubble_map.zoom_by(1.18)
	)
	era_hdr.add_child(zoom_in_btn)

	var fit_btn := _make_thumb_button("Fit", Vector2(46, 34), Color("284b63"))
	fit_btn.tooltip_text = "Center & Fit All Discovered Bubbles"
	fit_btn.pressed.connect(func() -> void:
		if _research_bubble_map != null:
			_research_bubble_map.center_and_fit()
	)
	era_hdr.add_child(fit_btn)

	var era_close_btn := _make_thumb_button("Close", Vector2(64, 34), Color("576069"))
	era_close_btn.pressed.connect(func() -> void: _era_tree_drawer.visible = false)
	era_hdr.add_child(era_close_btn)

	# Interactive expanding Research Bubble Map centerpiece
	_research_bubble_map = ResearchBubbleMapScript.new()
	_research_bubble_map.name = "ResearchBubbleMap"
	_research_bubble_map.custom_minimum_size = Vector2(0, 140)
	_research_bubble_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_research_bubble_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_research_bubble_map.bubble_selected.connect(func(tid: String) -> void:
		_selected_bubble_tech_id = tid
		_refresh_bubble_inspector()
	)
	_research_bubble_map.research_requested.connect(func(tid: String) -> void:
		research_tech_requested.emit(tid)
	)
	era_vbox.add_child(_research_bubble_map)

	# Compact bottom inspector bar for the selected bubble
	var info_panel := _make_panel(Color("141b24"), Color("385a70"))
	era_vbox.add_child(info_panel)

	var info_vbox := VBoxContainer.new()
	info_vbox.add_theme_constant_override("separation", 4)
	info_panel.add_child(info_vbox)

	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 8)
	info_vbox.add_child(info_row)

	var info_txt := VBoxContainer.new()
	info_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_txt.add_theme_constant_override("separation", 2)
	info_row.add_child(info_txt)

	_bubble_info_title = _make_label("Research Constellation", Color("ffdf73"), 13)
	_bubble_info_desc = _make_label("Tap any discovered bubble to view details or start research.", Color("d6dde5"), 11)
	_bubble_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_txt.add_child(_bubble_info_title)
	info_txt.add_child(_bubble_info_desc)

	_bubble_info_action_btn = _make_thumb_button("Research", Vector2(104, 38), Color("4fd1b5"))
	_bubble_info_action_btn.visible = false
	_bubble_info_action_btn.pressed.connect(func() -> void:
		if _civ_ref == null or _selected_bubble_tech_id.is_empty():
			return
		if _civ_ref.active_research_id == _selected_bubble_tech_id:
			research_tech_requested.emit("")
		elif _civ_ref.discovered_ideas.has(_selected_bubble_tech_id):
			research_tech_requested.emit(_selected_bubble_tech_id)
	)
	info_row.add_child(_bubble_info_action_btn)

	_bubble_info_bar = ProgressBar.new()
	_bubble_info_bar.min_value = 0.0
	_bubble_info_bar.max_value = 100.0
	_bubble_info_bar.value = 0.0
	_bubble_info_bar.custom_minimum_size = Vector2(0, 12)
	_bubble_info_bar.show_percentage = false
	_bubble_info_bar.visible = false
	info_vbox.add_child(_bubble_info_bar)

	# --- COLLAPSIBLE GRIMOIRE DRAWER ---
	_grimoire_drawer = _make_panel(Color("1b2632"), Color("e68cf7"))
	_grimoire_drawer.visible = false
	root_vbox.add_child(_grimoire_drawer)

	var grim_vbox := VBoxContainer.new()
	grim_vbox.add_theme_constant_override("separation", 5)
	_grimoire_drawer.add_child(grim_vbox)

	var grim_hdr := HBoxContainer.new()
	grim_vbox.add_child(grim_hdr)
	_grimoire_header_label = _make_label("Grimoire — Wizards: 0 | Archived: 0 | Lost Lore: 0", Color("e68cf7"), 13)
	_grimoire_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grim_hdr.add_child(_grimoire_header_label)
	var grim_close := _make_thumb_button("Close", Vector2(68, 34), Color("576069"))
	grim_close.pressed.connect(func() -> void: _grimoire_drawer.visible = false)
	grim_hdr.add_child(grim_close)

	var grim_scroll := ScrollContainer.new()
	grim_scroll.custom_minimum_size = Vector2(0, 110)
	grim_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grim_vbox.add_child(grim_scroll)

	_grimoire_body_label = _make_label("", Color("f2efe9"), 12)
	_grimoire_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grimoire_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grim_scroll.add_child(_grimoire_body_label)

	# --- COLLAPSIBLE FAITH MIRACLES DRAWER ---
	_miracles_drawer = _make_panel(Color("1b2632"), Color("ffdf73"))
	_miracles_drawer.visible = false
	root_vbox.add_child(_miracles_drawer)

	var mir_vbox := VBoxContainer.new()
	mir_vbox.add_theme_constant_override("separation", 5)
	_miracles_drawer.add_child(mir_vbox)

	var mir_hdr := HBoxContainer.new()
	mir_vbox.add_child(mir_hdr)
	_miracles_header_label = _make_label("Faith Miracles — Holy Tier: None | FP: 0", Color("ffdf73"), 13)
	_miracles_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mir_hdr.add_child(_miracles_header_label)
	var mir_close := _make_thumb_button("Close", Vector2(68, 34), Color("576069"))
	mir_close.pressed.connect(func() -> void: _miracles_drawer.visible = false)
	mir_hdr.add_child(mir_close)

	var mir_scroll := ScrollContainer.new()
	mir_scroll.custom_minimum_size = Vector2(0, 56)
	mir_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mir_vbox.add_child(mir_scroll)

	var mir_hbox := HBoxContainer.new()
	mir_hbox.add_theme_constant_override("separation", 8)
	mir_scroll.add_child(mir_hbox)

	for m_id in MiracleCatalog.get_all_ids():
		var mdef: Dictionary = MiracleCatalog.get_def(m_id)
		var mcol: Color = mdef["color"]
		var mbtn := _make_thumb_button(str(mdef["short_name"]), Vector2(138, 50), mcol.darkened(0.35))
		mbtn.tooltip_text = str(mdef["summary"])
		mbtn.pressed.connect(func() -> void:
			_miracles_drawer.visible = false
			miracle_selected.emit(m_id)
		)
		mir_hbox.add_child(mbtn)
		_miracle_buttons[m_id] = mbtn

	# --- COLLAPSIBLE SPELLS & MIRACLES DRAWER ---
	_spells_drawer = _make_panel(Color("1b2632"), Color("f07c38"))
	_spells_drawer.visible = false
	root_vbox.add_child(_spells_drawer)

	var spell_scroll := ScrollContainer.new()
	spell_scroll.custom_minimum_size = Vector2(0, 56)
	spell_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_spells_drawer.add_child(spell_scroll)

	var spell_hbox := HBoxContainer.new()
	spell_hbox.add_theme_constant_override("separation", 8)
	spell_scroll.add_child(spell_hbox)

	for s_id in SpellCatalog.get_all_ids():
		var sdef: Dictionary = SpellCatalog.get_def(s_id)
		var scol: Color = sdef["color"]
		var sbtn := _make_thumb_button(str(sdef["short_name"]), Vector2(132, 50), scol.darkened(0.35))
		sbtn.tooltip_text = str(sdef["summary"])
		sbtn.pressed.connect(func() -> void:
			_spells_drawer.visible = false
			spell_selected.emit(s_id)
		)
		spell_hbox.add_child(sbtn)
		_spell_buttons[s_id] = sbtn

	# --- CONTEXTUAL TOWN HALL STORAGE & TRADE PANEL ---
	_town_hall_panel = _make_panel(Color("1b2632"), Color("d4a237"))
	_town_hall_panel.visible = false
	root_vbox.add_child(_town_hall_panel)

	var th_vbox := VBoxContainer.new()
	th_vbox.add_theme_constant_override("separation", 5)
	_town_hall_panel.add_child(th_vbox)

	var th_head := HBoxContainer.new()
	th_head.add_theme_constant_override("separation", 8)
	th_vbox.add_child(th_head)

	_th_header_label = _make_label("Town Hall Storage & Trade", Color("ffdf73"), 14)
	_th_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th_head.add_child(_th_header_label)

	var th_close := _make_thumb_button("X", Vector2(36, 32), Color("8f2436"))
	th_close.pressed.connect(func() -> void:
		_town_hall_panel.visible = false
		deselect_requested.emit()
	)
	th_head.add_child(th_close)

	for r_key in Civilization.STORABLE_RESOURCES:
		var rk: String = str(r_key)
		var r_hbox := HBoxContainer.new()
		r_hbox.add_theme_constant_override("separation", 6)
		th_vbox.add_child(r_hbox)

		if _ui_icons.has(rk):
			var ico := TextureRect.new()
			ico.texture = _ui_icons[rk]
			ico.custom_minimum_size = Vector2(18, 18)
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			r_hbox.add_child(ico)

		var st_lbl := _make_label("%s: 0 / 0" % rk.capitalize(), Color("f2efe9"), 13)
		st_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_hbox.add_child(st_lbl)

		var minus_btn := _make_thumb_button("-10", Vector2(46, 32), Color("284b63"))
		minus_btn.pressed.connect(func() -> void:
			if is_instance_valid(_selected_building_ref) and str(_selected_building_ref.get("building_id")) == "shed_house":
				(_selected_building_ref as Building).set_shed_min_request(rk, -10)
				_refresh_town_hall_panel()
			elif _civ_ref != null:
				_civ_ref.adjust_resource_cap(rk, -10)
				_refresh_town_hall_panel()
		)
		r_hbox.add_child(minus_btn)

		var plus_btn := _make_thumb_button("+10", Vector2(46, 32), Color("3e7343"))
		plus_btn.pressed.connect(func() -> void:
			if is_instance_valid(_selected_building_ref) and str(_selected_building_ref.get("building_id")) == "shed_house":
				(_selected_building_ref as Building).set_shed_min_request(rk, 10)
				_refresh_town_hall_panel()
			elif _civ_ref != null:
				_civ_ref.adjust_resource_cap(rk, 10)
				_refresh_town_hall_panel()
		)
		r_hbox.add_child(plus_btn)

		var sell_btn := _make_thumb_button("Sell 10", Vector2(106, 32), Color("8a5a3b"))
		sell_btn.pressed.connect(func() -> void:
			if _civ_ref != null:
				_civ_ref.sell_resource(rk, 10)
				_refresh_town_hall_panel()
		)
		r_hbox.add_child(sell_btn)

		var auto_btn := _make_thumb_button("Auto-Sell: OFF", Vector2(118, 32), Color("284b63"))
		auto_btn.pressed.connect(func() -> void:
			if _civ_ref != null:
				_civ_ref.set_auto_sell(rk, not _civ_ref.is_auto_sell(rk))
				_refresh_town_hall_panel()
		)
		r_hbox.add_child(auto_btn)

		_th_rows[rk] = {
			"box": r_hbox,
			"stock": st_lbl,
			"minus": minus_btn,
			"plus": plus_btn,
			"sell": sell_btn,
			"auto": auto_btn,
		}

	# --- SCROLLABLE COLLAPSIBLE BUILD DRAWER ---
	_build_drawer = _make_panel(Color("1b2632"), Color("d4a237"))
	_build_drawer.visible = false
	root_vbox.add_child(_build_drawer)

	var build_scroll := ScrollContainer.new()
	build_scroll.custom_minimum_size = Vector2(0, 56)
	build_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_build_drawer.add_child(build_scroll)

	var build_hbox := HBoxContainer.new()
	build_hbox.add_theme_constant_override("separation", 8)
	build_scroll.add_child(build_hbox)

	for b_id in BuildingCatalog.get_player_buildable_ids():
		var def: Dictionary = BuildingCatalog.get_def(b_id)
		var label_txt: String = "%s (%s)" % [str(def["short_name"]), BuildingCatalog.format_cost(def["cost"])]
		var btn := _make_thumb_button(label_txt, Vector2(124, 50), Color("284b63"))
		btn.pressed.connect(func() -> void:
			_build_drawer.visible = false
			build_selected.emit(b_id)
		)
		build_hbox.add_child(btn)
		_build_buttons[b_id] = btn

	# --- BOTTOM THUMB BAR ---
	var bottom_bar := HBoxContainer.new()
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_theme_constant_override("separation", 8)
	root_vbox.add_child(bottom_bar)

	var left_panel := _make_panel(Color("1b2632"), Color("576069"))
	bottom_bar.add_child(left_panel)

	var left_hbox := HBoxContainer.new()
	left_hbox.add_theme_constant_override("separation", 6)
	left_panel.add_child(left_hbox)

	_build_toggle_btn = _make_thumb_button("Build", Vector2(78, 48), Color("d4a237"))
	_style_button(_build_toggle_btn, Color("d4a237"), Color("141013"))
	_build_toggle_btn.pressed.connect(func() -> void:
		var open_next: bool = not _build_drawer.visible
		_close_all_drawers()
		_build_drawer.visible = open_next
	)
	left_hbox.add_child(_build_toggle_btn)

	_eras_toggle_btn = _make_thumb_button("Research", Vector2(100, 48), Color("4fd1b5"))
	_style_button(_eras_toggle_btn, Color("4fd1b5"), Color("141013"))
	_eras_toggle_btn.pressed.connect(func() -> void:
		var open_next: bool = not _era_tree_drawer.visible
		_close_all_drawers()
		_era_tree_drawer.visible = open_next
		if open_next:
			_refresh_era_tree_drawer()
			if _research_bubble_map != null:
				_research_bubble_map.call_deferred("center_and_fit")
	)
	left_hbox.add_child(_eras_toggle_btn)

	_miracles_toggle_btn = _make_thumb_button("Miracles", Vector2(88, 48), Color("ffdf73"))
	_style_button(_miracles_toggle_btn, Color("ffdf73"), Color("141013"))
	_miracles_toggle_btn.pressed.connect(func() -> void:
		var open_next: bool = not _miracles_drawer.visible
		_close_all_drawers()
		_miracles_drawer.visible = open_next
		if open_next:
			_refresh_miracles_drawer()
	)
	left_hbox.add_child(_miracles_toggle_btn)

	_grimoire_toggle_btn = _make_thumb_button("Grimoire", Vector2(88, 48), Color("b85cd6"))
	_grimoire_toggle_btn.pressed.connect(func() -> void:
		var open_next: bool = not _grimoire_drawer.visible
		_close_all_drawers()
		_grimoire_drawer.visible = open_next
		if open_next:
			_refresh_grimoire_drawer()
	)
	left_hbox.add_child(_grimoire_toggle_btn)

	var bot_spacer := Control.new()
	bot_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(bot_spacer)

	# Contextual Barracks / Mech Bay Popup (visible ONLY when clicking a Barracks/Mech Bay)
	_barracks_panel = _make_panel(Color("1b2632"), Color("d13b40"))
	_barracks_panel.visible = false
	bottom_bar.add_child(_barracks_panel)

	var bar_vbox := VBoxContainer.new()
	bar_vbox.add_theme_constant_override("separation", 6)
	_barracks_panel.add_child(bar_vbox)

	var bar_hdr := HBoxContainer.new()
	bar_vbox.add_child(bar_hdr)
	_barracks_title_label = _make_label("Barracks — Train Units", Color("ffdf73"), 13)
	_barracks_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_barracks_title_label.clip_text = true
	_barracks_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bar_hdr.add_child(_barracks_title_label)
	_barracks_upgrade_btn = _make_thumb_button("Upgrade", Vector2(148, 30), Color("d4a237"))
	_style_button(_barracks_upgrade_btn, Color("d4a237"), Color("141013"))
	_barracks_upgrade_btn.visible = false
	_barracks_upgrade_btn.pressed.connect(func() -> void:
		if is_instance_valid(_selected_building_ref):
			upgrade_building_requested.emit(_selected_building_ref)
	)
	bar_hdr.add_child(_barracks_upgrade_btn)
	var bar_close := _make_thumb_button("X", Vector2(34, 30), Color("576069"))
	bar_close.pressed.connect(func() -> void: update_selected_building(null))
	bar_hdr.add_child(bar_close)

	var bar_scroll := ScrollContainer.new()
	bar_scroll.custom_minimum_size = Vector2(340, 46)
	bar_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bar_vbox.add_child(bar_scroll)

	var bar_btns := HBoxContainer.new()
	bar_btns.add_theme_constant_override("separation", 5)
	bar_scroll.add_child(bar_btns)

	_barracks_melee_btn = _make_thumb_button("Train Melee", Vector2(114, 40), Color("8f2436"))
	_barracks_melee_btn.pressed.connect(func() -> void:
		if _civ_ref != null:
			var r_id: String = _civ_ref.get_frontline_unit_role()
			if is_instance_valid(_selected_building_ref) and str(_selected_building_ref.get("building_id")) == "training_grounds":
				r_id = "spearman" if _civ_ref.has_tech("stone_tools") else "clubman"
			train_unit_role_requested.emit(r_id)
	)
	bar_btns.add_child(_barracks_melee_btn)

	_barracks_ranged_btn = _make_thumb_button("Train Ranged", Vector2(114, 40), Color("284b63"))
	_barracks_ranged_btn.pressed.connect(func() -> void:
		if _civ_ref != null:
			var r_id: String = _civ_ref.get_ranged_unit_role()
			if is_instance_valid(_selected_building_ref) and str(_selected_building_ref.get("building_id")) == "training_grounds":
				r_id = "archer" if _civ_ref.has_tech("hunting") else "slingshotter"
			train_unit_role_requested.emit(r_id)
	)
	bar_btns.add_child(_barracks_ranged_btn)

	_barracks_heavy_btn = _make_thumb_button("Train Heavy", Vector2(114, 40), Color("3e7343"))
	_barracks_heavy_btn.visible = false
	_barracks_heavy_btn.pressed.connect(func() -> void:
		if _civ_ref != null:
			if _civ_ref.has_tech("robotics"):
				train_unit_role_requested.emit("mech")
			elif _civ_ref.has_tech("combustion"):
				train_unit_role_requested.emit("tank")
			else:
				train_unit_role_requested.emit("wood_shield")
	)
	bar_btns.add_child(_barracks_heavy_btn)

	for s_spec in [
		{ "role": "torchbearer", "col": Color("b55928") },
		{ "role": "shaman", "col": Color("3b7a75") },
		{ "role": "dog", "col": Color("7d5b3e") },
		{ "role": "horseman", "col": Color("284b63") },
		{ "role": "chariot", "col": Color("8a5a3b") },
		{ "role": "wagon", "col": Color("576069") },
	]:
		var sr: String = str(s_spec["role"])
		var sbtn := _make_thumb_button(sr.capitalize(), Vector2(112, 40), s_spec["col"])
		sbtn.visible = false
		sbtn.pressed.connect(func() -> void: train_unit_role_requested.emit(sr))
		bar_btns.add_child(sbtn)
		_barracks_special_btns[sr] = sbtn

	# Contextual Resource / Landmark Info Panel (visible ONLY when clicking a resource node)
	_resource_info_panel = _make_panel(Color("1b2632"), Color("4fd1b5"))
	_resource_info_panel.visible = false
	_resource_info_panel.custom_minimum_size = Vector2(280, 0)
	bottom_bar.add_child(_resource_info_panel)

	var ri_vbox := VBoxContainer.new()
	ri_vbox.add_theme_constant_override("separation", 4)
	_resource_info_panel.add_child(ri_vbox)

	var ri_hdr := HBoxContainer.new()
	ri_vbox.add_child(ri_hdr)
	_res_info_title_label = _make_label("Resource", Color("ffdf73"), 14)
	_res_info_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ri_hdr.add_child(_res_info_title_label)
	var ri_close := _make_thumb_button("X", Vector2(30, 26), Color("576069"))
	ri_close.pressed.connect(func() -> void: update_inspected_resource({}))
	ri_hdr.add_child(ri_close)

	_res_info_body_label = _make_label("", Color("f2efe9"), 12)
	_res_info_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ri_vbox.add_child(_res_info_body_label)

	# Bottom-Right Selection & Orders Panel (visible ONLY when >= 1 unit is selected)
	_selection_panel = _make_panel(Color("1b2632"), Color("d4a237"))
	_selection_panel.visible = false
	_selection_panel.custom_minimum_size = Vector2(280, 0)
	bottom_bar.add_child(_selection_panel)

	var sel_vbox := VBoxContainer.new()
	sel_vbox.add_theme_constant_override("separation", 5)
	_selection_panel.add_child(sel_vbox)

	var sel_hdr_row := HBoxContainer.new()
	sel_hdr_row.add_theme_constant_override("separation", 6)
	sel_vbox.add_child(sel_hdr_row)

	_sel_header_label = _make_label("No Units Selected", Color("ffdf73"), 13)
	_sel_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sel_header_label.clip_text = true
	_sel_header_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sel_hdr_row.add_child(_sel_header_label)

	_deselect_btn = _make_thumb_button("X", Vector2(32, 28), Color("576069"))
	_deselect_btn.tooltip_text = "Deselect"
	_deselect_btn.pressed.connect(func() -> void: deselect_requested.emit())
	sel_hdr_row.add_child(_deselect_btn)

	_sel_detail_label = _make_label("", Color("f2efe9"), 12)
	_sel_detail_label.clip_text = true
	_sel_detail_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sel_vbox.add_child(_sel_detail_label)

	_sel_stats_label = _make_label("", Color("4fd1b5"), 11)
	_sel_stats_label.visible = false
	_sel_stats_label.clip_text = true
	_sel_stats_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sel_vbox.add_child(_sel_stats_label)

	var action_hbox := HBoxContainer.new()
	action_hbox.add_theme_constant_override("separation", 6)
	sel_vbox.add_child(action_hbox)

	_auto_btn = _make_thumb_button("Return Auto", Vector2(102, 40), Color("3e7343"))
	_auto_btn.pressed.connect(func() -> void: return_auto_requested.emit())
	action_hbox.add_child(_auto_btn)

	var sel_all_btn := _make_thumb_button("Select All", Vector2(84, 40), Color("257ec4"))
	sel_all_btn.pressed.connect(func() -> void: select_all_requested.emit())
	action_hbox.add_child(sel_all_btn)

	_sel_exact_btn = _make_thumb_button("Exact", Vector2(68, 40), Color("284b63"))
	_sel_exact_btn.visible = false
	_sel_exact_btn.pressed.connect(func() -> void:
		_show_exact_stats = not _show_exact_stats
		_refresh_dynamic_labels()
	)
	action_hbox.add_child(_sel_exact_btn)

	# Contextual Radial Hold Menu overlay
	radial_menu = RadialHoldMenu.new()
	radial_menu.name = "RadialHoldMenu"
	radial_menu.action_selected.connect(_on_radial_action_selected)
	add_child(radial_menu)

	# Auto-Update Available Modal (GitHub Releases APK)
	_update_modal = _make_panel(Color("141b24"), Color("4fd1b5"))
	_update_modal.visible = false
	_update_modal.set_anchors_preset(Control.PRESET_CENTER)
	_update_modal.custom_minimum_size = Vector2(440, 210)
	_update_modal.offset_left = -220.0
	_update_modal.offset_right = 220.0
	_update_modal.offset_top = -105.0
	_update_modal.offset_bottom = 105.0
	add_child(_update_modal)

	var upd_vbox := VBoxContainer.new()
	upd_vbox.add_theme_constant_override("separation", 8)
	_update_modal.add_child(upd_vbox)

	_update_title_label = _make_label("Update Available!", Color("ffdf73"), 16)
	upd_vbox.add_child(_update_title_label)

	_update_notes_label = _make_label("A newer version of Pax Cultura is ready to install.", Color("d6dde5"), 12)
	_update_notes_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_update_notes_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	upd_vbox.add_child(_update_notes_label)

	var upd_btns := HBoxContainer.new()
	upd_btns.add_theme_constant_override("separation", 8)
	upd_vbox.add_child(upd_btns)

	var upd_dl_btn := _make_thumb_button("Download & Install", Vector2(168, 42), Color("4fd1b5"))
	_style_button(upd_dl_btn, Color("4fd1b5"), Color("141013"))
	upd_dl_btn.pressed.connect(func() -> void:
		update_download_requested.emit(_pending_apk_url, _pending_release_url)
		_update_modal.visible = false
	)
	upd_btns.add_child(upd_dl_btn)

	var upd_rel_btn := _make_thumb_button("View Release", Vector2(118, 42), Color("284b63"))
	upd_rel_btn.pressed.connect(func() -> void:
		update_download_requested.emit("", _pending_release_url)
		_update_modal.visible = false
	)
	upd_btns.add_child(upd_rel_btn)

	var upd_later_btn := _make_thumb_button("Later", Vector2(78, 42), Color("576069"))
	upd_later_btn.pressed.connect(func() -> void: _update_modal.visible = false)
	upd_btns.add_child(upd_later_btn)

	# --- MINIMAL TEXT-ONLY DISCOVERY BANNER ([Citizen Name] discovered [Invention]) ---
	_discovery_banner = _make_panel(Color("141013"), Color("ffdf73"))
	_discovery_banner.visible = false
	_discovery_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_discovery_banner.anchor_left = 0.25
	_discovery_banner.anchor_right = 0.75
	_discovery_banner.anchor_top = 0.13
	_discovery_banner.anchor_bottom = 0.13
	_discovery_banner.offset_left = 0.0
	_discovery_banner.offset_right = 0.0
	_discovery_banner.offset_top = 0.0
	_discovery_banner.offset_bottom = 34.0
	add_child(_discovery_banner)

	_discovery_title_label = _make_label("", Color("ffdf73"), 14)
	_discovery_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_discovery_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_discovery_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_discovery_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_discovery_title_label.clip_text = true
	_discovery_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_discovery_banner.add_child(_discovery_title_label)


func show_eureka_banner(tech_id: String, citizen_name: String, _trigger_desc: String = "") -> void:
	if _discovery_banner == null:
		return
	var tdef: Dictionary = EraCatalog.get_tech_def(tech_id)
	var is_idea: bool = EraCatalog.is_idea(tech_id)
	var accent: Color = Color("e68cf7") if is_idea else Color("ffdf73")
	var sb: StyleBoxFlat = _discovery_banner.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = accent
	_discovery_tech_id = tech_id
	var who: String = citizen_name if not citizen_name.is_empty() else "A citizen"
	_discovery_title_label.text = "%s discovered %s" % [who, str(tdef.get("name", tech_id))]
	_discovery_title_label.add_theme_color_override("font_color", accent)
	_discovery_banner.modulate.a = 1.0
	_discovery_banner.visible = true
	_discovery_banner_timer = 5.0


func show_invention_complete_banner(tech_id: String) -> void:
	if _discovery_banner == null:
		return
	var tdef: Dictionary = EraCatalog.get_tech_def(tech_id)
	var accent: Color = Color("a3c95b")
	var sb: StyleBoxFlat = _discovery_banner.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = accent
	_discovery_tech_id = tech_id
	_discovery_title_label.text = "%s researched!" % str(tdef.get("name", tech_id))
	_discovery_title_label.add_theme_color_override("font_color", accent)
	_discovery_banner.modulate.a = 1.0
	_discovery_banner.visible = true
	_discovery_banner_timer = 4.5


func show_update_available_modal(latest_version: String, release_notes: String, apk_url: String, release_url: String) -> void:
	_pending_apk_url = apk_url
	_pending_release_url = release_url
	var cur_v: String = str(ProjectSettings.get_setting("application/config/version", "0.6.0"))
	if _update_title_label != null:
		_update_title_label.text = "Update Available: v%s (Current: v%s)" % [latest_version, cur_v]
	if _update_notes_label != null:
		var trimmed: String = release_notes.substr(0, 260) + ("…" if release_notes.length() > 260 else "")
		_update_notes_label.text = trimmed if not trimmed.is_empty() else "Tap Download & Install to grab the latest Android APK from GitHub."
	if _update_modal != null:
		_update_modal.visible = true


func open_radial_menu(screen_pos: Vector2, world_pos: Vector2, has_selection: bool, over_workplace: bool) -> void:
	if radial_menu == null:
		return
	var slices: Array[Dictionary] = []
	if over_workplace:
		slices = [
			{ "id": "assign_best", "label": "Assign Best", "color": Color("3e7343") },
			{ "id": "open_miracles", "label": "Miracles", "color": Color("d4a237") },
			{ "id": "cancel", "label": "Cancel", "color": Color("576069") },
			{ "id": "open_build", "label": "Build", "color": Color("284b63") },
		]
	elif has_selection:
		slices = [
			{ "id": "return_auto", "label": "Auto", "color": Color("3e7343") },
			{ "id": "open_miracles", "label": "Miracles", "color": Color("d4a237") },
			{ "id": "deselect", "label": "Deselect", "color": Color("8f2436") },
			{ "id": "open_build", "label": "Build", "color": Color("284b63") },
		]
	else:
		slices = [
			{ "id": "open_build", "label": "Build", "color": Color("d4a237") },
			{ "id": "open_miracles", "label": "Miracles", "color": Color("b57a4a") },
			{ "id": "open_tech", "label": "Tech Tree", "color": Color("257ec4") },
			{ "id": "open_grimoire", "label": "Grimoire", "color": Color("7a3ba3") },
		]
	radial_menu.open_menu(screen_pos, world_pos, slices)


func _on_radial_action_selected(action_id: String, world_pos: Vector2) -> void:
	match action_id:
		"open_build":
			_close_all_drawers()
			_build_drawer.visible = true
		"open_miracles":
			_close_all_drawers()
			_miracles_drawer.visible = true
			_refresh_miracles_drawer()
		"open_tech":
			_close_all_drawers()
			_era_tree_drawer.visible = true
			_refresh_era_tree_drawer()
			if _research_bubble_map != null:
				_research_bubble_map.call_deferred("center_and_fit")
		"open_grimoire":
			_close_all_drawers()
			_grimoire_drawer.visible = true
			_refresh_grimoire_drawer()
		"return_auto":
			return_auto_requested.emit()
		"deselect":
			deselect_requested.emit()
		_:
			radial_action_requested.emit(action_id, world_pos)


func _apply_safe_area_margins() -> void:
	if _safe_margin == null:
		return
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win_size: Vector2i = DisplayServer.window_get_size()
	var vp_size: Vector2 = get_viewport().get_visible_rect().size

	var m_left: int = 12
	var m_top: int = 12
	var m_right: int = 12
	var m_bottom: int = 12

	if win_size.x > 0 and win_size.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var sx: float = vp_size.x / float(win_size.x)
		var sy: float = vp_size.y / float(win_size.y)
		m_left = clampi(roundi(float(safe.position.x) * sx), 8, 64)
		m_top = clampi(roundi(float(safe.position.y) * sy), 8, 48)
		m_right = clampi(roundi(float(win_size.x - safe.end.x) * sx), 8, 64)
		m_bottom = clampi(roundi(float(win_size.y - safe.end.y) * sy), 8, 48)

	_safe_margin.add_theme_constant_override("margin_left", m_left)
	_safe_margin.add_theme_constant_override("margin_top", m_top)
	_safe_margin.add_theme_constant_override("margin_right", m_right)
	_safe_margin.add_theme_constant_override("margin_bottom", m_bottom)


func _make_resource_pill(icon_tex: Texture2D, initial_text: String, text_col: Color, tip: String) -> Dictionary:
	var pill := PanelContainer.new()
	pill.tooltip_text = tip
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("141013")
	sb.border_color = Color("383f47")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 4
	sb.content_margin_right = 5
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pill.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	pill.add_child(hb)

	var tex_rect := TextureRect.new()
	tex_rect.texture = icon_tex
	tex_rect.custom_minimum_size = Vector2(16, 16)
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hb.add_child(tex_rect)

	var lbl := _make_label(initial_text, text_col, 12)
	hb.add_child(lbl)
	return { "panel": pill, "label": lbl }


func _make_panel(bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(bg.r, bg.g, bg.b, 0.92)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	return p


func _make_label(text_val: String, color: Color, font_size: int) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", font_size)
	return lbl


func _make_thumb_button(text_val: String, min_sz: Vector2, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = text_val
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 13)
	_style_button(btn, bg, Color("f2efe9"))
	return btn


func _style_button(btn: Button, bg: Color, fg: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = Color("141013")
	normal.set_border_width_all(2)
	normal.content_margin_left = 8
	normal.content_margin_right = 8

	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.14)

	var pressed := normal.duplicate()
	pressed.bg_color = bg.darkened(0.15)

	var disabled := normal.duplicate()
	disabled.bg_color = Color("383f47")

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color("8b939c"))
