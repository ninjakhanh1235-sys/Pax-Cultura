class_name ResearchBubbleMap
extends Control

## Interactive expanding Research Bubble Map (radial constellation UI).
## Only reveals sparked ideas (backlog), the active research project, and completed
## discoveries — un-discovered future techs never appear until sparked organically.
## Supports pan (drag), zoom (wheel or +/-), auto-fit, and tap-to-inspect / double-tap-to-research.

signal bubble_selected(tech_id: String)
signal research_requested(tech_id: String)

const CORE_RADIUS: float = 38.0
const RING_RADII: Array[float] = [118.0, 220.0, 322.0, 424.0, 526.0, 628.0, 730.0]
const HIT_RADIUS: float = 40.0
const MIN_ZOOM: float = 0.40
const MAX_ZOOM: float = 1.80
const POP_DURATION: float = 0.35

const _TECH_LAYOUT: Dictionary = {
	# Ring 0 (Stone Age — 7 Techs + 2 Ideas)
	"foraging": { "ring": 0, "deg": -155.0 },
	"domestication": { "ring": 0, "deg": -115.0 },
	"hunting": { "ring": 0, "deg": -75.0 },
	"controlled_fire": { "ring": 0, "deg": -35.0 },
	"pottery": { "ring": 0, "deg": 5.0 },
	"stone_tools": { "ring": 0, "deg": 45.0 },
	"woodcraft": { "ring": 0, "deg": 85.0 },
	"language": { "ring": 0, "deg": 130.0 },
	"burial_rites": { "ring": 0, "deg": 170.0 },
	# Ring 1 (Bronze Age — 6 Techs + 3 Ideas)
	"irrigation": { "ring": 1, "deg": -155.0 },
	"selective_breeding": { "ring": 1, "deg": -115.0 },
	"animal_training": { "ring": 1, "deg": -75.0 },
	"bronze_working": { "ring": 1, "deg": -20.0 },
	"masonry": { "ring": 1, "deg": 35.0 },
	"the_wheel": { "ring": 1, "deg": 85.0 },
	"writing": { "ring": 1, "deg": 125.0 },
	"currency": { "ring": 1, "deg": 158.0 },
	"code_of_laws": { "ring": 1, "deg": -180.0 },
	# Ring 2 (Iron Age — 6 Techs + 2 Ideas)
	"iron_plow": { "ring": 2, "deg": -150.0 },
	"chariots_and_wagons": { "ring": 2, "deg": -80.0 },
	"iron_smelting": { "ring": 2, "deg": -25.0 },
	"siegecraft": { "ring": 2, "deg": 20.0 },
	"waterwheel": { "ring": 2, "deg": 60.0 },
	"road_networks": { "ring": 2, "deg": 95.0 },
	"cartography": { "ring": 2, "deg": 135.0 },
	"philosophy": { "ring": 2, "deg": 175.0 },
	# Ring 3 (Medieval Age)
	"feudalism": { "ring": 3, "deg": -20.0 },
	"fortification": { "ring": 3, "deg": 25.0 },
	"engineering": { "ring": 3, "deg": 65.0 },
	# Ring 4 (Industrial Age)
	"gunpowder": { "ring": 4, "deg": -25.0 },
	"steam_power": { "ring": 4, "deg": 20.0 },
	"mass_production": { "ring": 4, "deg": 60.0 },
	"railways": { "ring": 4, "deg": 100.0 },
	# Ring 5 (Modern Age)
	"radio": { "ring": 5, "deg": -38.0 },
	"electricity": { "ring": 5, "deg": 20.0 },
	"combustion": { "ring": 5, "deg": 62.0 },
	"medicine": { "ring": 5, "deg": 132.0 },
	# Ring 6 (Futuristic Age)
	"orbital_networks": { "ring": 6, "deg": -20.0 },
	"plasma_weapons": { "ring": 6, "deg": 15.0 },
	"fusion": { "ring": 6, "deg": 48.0 },
	"robotics": { "ring": 6, "deg": 82.0 },
}

var selected_tech_id: String = ""

var _civ_ref: Civilization = null
var _tech_positions: Dictionary = {} # tech_id -> Vector2
var _visible_techs: Array[String] = []
var _pop_anim: Dictionary = {} # tech_id -> float (0.0 .. 1.0)
var _pan_offset: Vector2 = Vector2.ZERO
var _zoom: float = 1.0
var _anim_time: float = 0.0

# Pointer drag tracking (mouse & touch)
var _dragging: bool = false
var _pointer_down: bool = false
var _active_touch_id: int = -1
var _press_pos: Vector2 = Vector2.ZERO
var _last_pos: Vector2 = Vector2.ZERO
var _moved_px: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_positions()


func _build_positions() -> void:
	_tech_positions.clear()
	for t_id_var in _TECH_LAYOUT.keys():
		var t_id: String = str(t_id_var)
		var entry: Dictionary = _TECH_LAYOUT[t_id]
		var r_idx: int = clampi(int(entry["ring"]), 0, RING_RADII.size() - 1)
		var r: float = RING_RADII[r_idx]
		var deg: float = float(entry["deg"])
		_tech_positions[t_id] = Vector2.from_angle(deg_to_rad(deg)) * r


func refresh_for_civ(civ: Civilization) -> void:
	_civ_ref = civ
	if _tech_positions.is_empty():
		_build_positions()
	var prev_set: Dictionary = {}
	for old_id in _visible_techs:
		prev_set[old_id] = true

	_visible_techs.clear()
	if civ == null:
		queue_redraw()
		return

	var seen: Dictionary = {}
	for tid_var in civ.researched_techs.keys():
		var tid: String = str(tid_var)
		if _tech_positions.has(tid) and not seen.has(tid):
			seen[tid] = true
			_visible_techs.append(tid)
	for tid_var in civ.discovered_ideas.keys():
		var tid: String = str(tid_var)
		if _tech_positions.has(tid) and not seen.has(tid):
			seen[tid] = true
			_visible_techs.append(tid)

	for tid in _visible_techs:
		if not _pop_anim.has(tid):
			_pop_anim[tid] = 0.0 if not prev_set.has(tid) else 1.0

	if not selected_tech_id.is_empty() and not seen.has(selected_tech_id):
		selected_tech_id = ""
	queue_redraw()


func center_and_fit() -> void:
	if _tech_positions.is_empty():
		_build_positions()
	var min_pt := Vector2(-CORE_RADIUS, -CORE_RADIUS)
	var max_pt := Vector2(CORE_RADIUS, CORE_RADIUS)
	for tid in _visible_techs:
		var p: Vector2 = _tech_positions[tid]
		min_pt.x = minf(min_pt.x, p.x - 52.0)
		min_pt.y = minf(min_pt.y, p.y - 52.0)
		max_pt.x = maxf(max_pt.x, p.x + 52.0)
		max_pt.y = maxf(max_pt.y, p.y + 52.0)

	# Ensure comfortable breathing room when only Origin Core is visible
	if _visible_techs.is_empty():
		min_pt = Vector2(-145.0, -145.0)
		max_pt = Vector2(145.0, 145.0)

	_pan_offset = (min_pt + max_pt) * 0.5
	var span_w: float = maxf(180.0, max_pt.x - min_pt.x)
	var span_h: float = maxf(180.0, max_pt.y - min_pt.y)
	var vw: float = maxf(240.0, size.x)
	var vh: float = maxf(180.0, size.y)
	var fit_z: float = minf(vw / span_w, vh / span_h) * 0.90
	_zoom = clampf(fit_z, 0.55, 1.15)
	queue_redraw()


func zoom_by(factor: float) -> void:
	_zoom = clampf(_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_anim_time += delta
	for tid_var in _pop_anim.keys():
		var tid: String = str(tid_var)
		var v: float = float(_pop_anim[tid])
		if v < 1.0:
			_pop_anim[tid] = minf(1.0, v + delta / POP_DURATION)
	queue_redraw()


func _map_to_local(map_pt: Vector2) -> Vector2:
	return (map_pt - _pan_offset) * _zoom + size * 0.5


func _local_to_map(local_pt: Vector2) -> Vector2:
	return (local_pt - size * 0.5) / maxf(0.1, _zoom) + _pan_offset


func _gui_input(event: InputEvent) -> void:
	# Ignore emulated mouse events synthesized from touchscreens
	if event is InputEventMouse and event.device == -1:
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			if _active_touch_id == -1:
				_active_touch_id = st.index
				_pointer_down = true
				_dragging = false
				_press_pos = st.position
				_last_pos = st.position
				_moved_px = 0.0
				accept_event()
		elif st.index == _active_touch_id:
			if not _dragging and _moved_px < 8.0:
				_handle_tap(st.position)
			_active_touch_id = -1
			_pointer_down = false
			_dragging = false
			accept_event()
		return

	if event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		if sd.index == _active_touch_id and _pointer_down:
			_moved_px += sd.relative.length()
			if _moved_px >= 8.0:
				_dragging = true
				_pan_offset -= sd.relative / maxf(0.1, _zoom)
				queue_redraw()
			_last_pos = sd.position
			accept_event()
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(1.12)
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(1.0 / 1.12)
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pointer_down = true
				_dragging = false
				_press_pos = mb.position
				_last_pos = mb.position
				_moved_px = 0.0
			else:
				if _pointer_down and not _dragging and _moved_px < 8.0:
					_handle_tap(mb.position)
				_pointer_down = false
				_dragging = false
			accept_event()
		return

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _pointer_down and _active_touch_id == -1:
			_moved_px += mm.relative.length()
			if _moved_px >= 8.0:
				_dragging = true
				_pan_offset -= mm.relative / maxf(0.1, _zoom)
				queue_redraw()
			_last_pos = mm.position
			accept_event()


func _handle_tap(local_pos: Vector2) -> void:
	if _civ_ref == null:
		return
	var mp: Vector2 = _local_to_map(local_pos)

	# Hit-test visible tech bubbles (prefer closest)
	var hit_id: String = ""
	var best_d: float = HIT_RADIUS
	for tid in _visible_techs:
		var bp: Vector2 = _tech_positions[tid]
		var d: float = mp.distance_to(bp)
		if d <= best_d:
			best_d = d
			hit_id = tid

	if not hit_id.is_empty():
		# Second tap on an already-selected sparked idea starts/resumes research!
		if selected_tech_id == hit_id and _civ_ref.discovered_ideas.has(hit_id) and _civ_ref.active_research_id != hit_id:
			research_requested.emit(hit_id)
		else:
			selected_tech_id = hit_id
			bubble_selected.emit(hit_id)
		queue_redraw()
		return

	if mp.length() <= CORE_RADIUS + 8.0:
		selected_tech_id = ""
		bubble_selected.emit("")
		queue_redraw()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var bg_rect := Rect2(Vector2.ZERO, size)
	draw_rect(bg_rect, Color("0f1620"), true)
	draw_rect(bg_rect, Color("24384a"), false, 1.5)

	if _civ_ref == null:
		return

	# Determine highest visible ring so radar rings expand outward as discoveries grow
	var max_ring: int = 0
	for tid in _visible_techs:
		var entry: Dictionary = _TECH_LAYOUT.get(tid, {})
		max_ring = maxi(max_ring, int(entry.get("ring", 0)))
	var rings_to_draw: int = mini(RING_RADII.size(), max_ring + 2)

	var origin_scr: Vector2 = _map_to_local(Vector2.ZERO)
	for ri in range(rings_to_draw):
		var rr: float = RING_RADII[ri] * _zoom
		var ring_alpha: float = 0.22 if ri <= max_ring else 0.11
		draw_arc(origin_scr, rr, 0.0, TAU, 72, Color(0.31, 0.82, 0.71, ring_alpha), 1.2)

	# Draw connector lines BEFORE bubbles
	for tid in _visible_techs:
		var tdef: Dictionary = EraCatalog.get_tech_def(tid)
		var child_pos: Vector2 = _map_to_local(_tech_positions[tid])
		var pop: float = _ease_out(float(_pop_anim.get(tid, 1.0)))
		var is_done: bool = _civ_ref.has_tech(tid)
		var is_active: bool = (_civ_ref.active_research_id == tid)

		var line_col: Color = Color("ffdf73", 0.45 * pop)
		var line_w: float = 2.0
		if is_done:
			line_col = Color("ffdf73", 0.75 * pop)
			line_w = 2.5
		elif is_active:
			var pulse: float = 0.72 + 0.22 * sin(_anim_time * 4.5)
			line_col = Color(0.31, 0.82, 0.71, pulse * pop)
			line_w = 2.8

		var prereqs: Array = tdef.get("prereqs", [])
		if prereqs.is_empty():
			draw_line(origin_scr, child_pos, line_col, line_w, true)
		else:
			var drew_any: bool = false
			for p_var in prereqs:
				var p_id: String = str(p_var)
				if _tech_positions.has(p_id) and (_civ_ref.has_tech(p_id) or _civ_ref.discovered_ideas.has(p_id)):
					var p_pos: Vector2 = _map_to_local(_tech_positions[p_id])
					draw_line(p_pos, child_pos, line_col, line_w, true)
					drew_any = true
			if not drew_any:
				draw_line(origin_scr, child_pos, line_col, line_w, true)

	# Draw Origin Core bubble
	var cur_era_def: Dictionary = EraCatalog.get_era_def(_civ_ref.current_era)
	var era_col: Color = cur_era_def.get("tint_color", Color("4fd1b5"))
	var core_r: float = CORE_RADIUS * _zoom
	draw_circle(origin_scr, core_r + 7.0 * _zoom, Color(era_col.r, era_col.g, era_col.b, 0.14))
	draw_circle(origin_scr, core_r, Color("1b2b3d"))
	draw_arc(origin_scr, core_r, 0.0, TAU, 36, era_col, 2.5)
	if selected_tech_id.is_empty():
		draw_arc(origin_scr, core_r + 4.5 * _zoom, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.75), 1.8)

	var era_short: String = str(cur_era_def.get("name", "Stone")).replace(" Age", "")
	var core_fsize: int = maxi(9, roundi(12.0 * _zoom))
	var core_sub_fsize: int = maxi(8, roundi(10.0 * _zoom))
	draw_string(font, origin_scr + Vector2(-core_r, -2.0 * _zoom), era_short, HORIZONTAL_ALIGNMENT_CENTER, core_r * 2.0, core_fsize, Color("f2efe9"))
	var core_count: String = "%d/%d" % [_civ_ref.researched_techs.size(), _visible_techs.size()]
	draw_string(font, origin_scr + Vector2(-core_r, 12.0 * _zoom), core_count, HORIZONTAL_ALIGNMENT_CENTER, core_r * 2.0, core_sub_fsize, era_col)

	# Draw all visible tech bubbles
	for tid in _visible_techs:
		_draw_tech_bubble(font, tid)

	# Empty guidance hint right below Origin Core
	if _visible_techs.is_empty():
		var hint_w: float = minf(size.x - 24.0, 420.0)
		var hint_pos := Vector2((size.x - hint_w) * 0.5, origin_scr.y + core_r + 28.0)
		draw_string(
			font,
			hint_pos,
			"Gather, build, study, pray, or cast spells to spark your first Eureka!",
			HORIZONTAL_ALIGNMENT_CENTER,
			hint_w,
			12,
			Color("9aa5b1")
		)


func _draw_tech_bubble(font: Font, tid: String) -> void:
	var tdef: Dictionary = EraCatalog.get_tech_def(tid)
	var center: Vector2 = _map_to_local(_tech_positions[tid])
	var pop: float = _ease_out(float(_pop_anim.get(tid, 1.0)))
	var is_done: bool = _civ_ref.has_tech(tid)
	var is_active: bool = (_civ_ref.active_research_id == tid)
	var is_selected: bool = (selected_tech_id == tid)
	var prog: float = _civ_ref.get_research_progress_ratio(tid)

	var is_idea_node: bool = EraCatalog.is_idea(tid)
	var base_r: float = 35.0
	var fill_col := Color("3b2254") if is_idea_node else Color("26344a")
	var rim_col := Color("e68cf7") if is_idea_node else Color("ffdf73")
	var sub_txt: String = "IDEA" if is_idea_node else "TECH"
	var sub_col := Color("e68cf7") if is_idea_node else Color("ffdf73")

	if is_done:
		base_r = 33.0
		fill_col = Color("3a2952") if is_idea_node else Color("234a31")
		rim_col = Color("c57de8") if is_idea_node else Color("6da34d")
		sub_txt = "IDEA ✓" if is_idea_node else "TECH ✓"
		sub_col = Color("e68cf7") if is_idea_node else Color("a3c95b")
	elif is_active:
		base_r = 38.0
		fill_col = Color("4a2769") if is_idea_node else Color("1d4f6e")
		rim_col = Color("e68cf7") if is_idea_node else Color("4fd1b5")
		sub_txt = "%d%%" % roundi(prog * 100.0)
		sub_col = Color("ffdf73")
	elif prog > 0.005:
		sub_txt = "%d%%" % roundi(prog * 100.0)
		sub_col = Color("4fd1b5")

	var r: float = base_r * _zoom * pop
	if r < 2.0:
		return

	# Breathing halos for active project or sparked ideas
	if is_active:
		var halo_a: float = 0.25 + 0.12 * sin(_anim_time * 4.0)
		var h_col := Color(0.90, 0.55, 0.97, halo_a) if is_idea_node else Color(0.31, 0.82, 0.71, halo_a)
		draw_circle(center, r + 9.0 * _zoom, h_col)
	elif not is_done:
		var halo_a: float = 0.16 + 0.10 * sin(_anim_time * 2.6 + float(tid.hash() & 7))
		var h_col := Color(0.90, 0.55, 0.97, halo_a) if is_idea_node else Color(1.0, 0.87, 0.45, halo_a)
		draw_circle(center, r + 6.0 * _zoom, h_col)

	# Bubble body + rim: Ideas render as octagonal medallions, Technologies as classic circles
	if is_idea_node:
		var oct_pts := PackedVector2Array()
		for oi in range(8):
			var ang: float = (TAU * float(oi) / 8.0) + PI / 8.0
			oct_pts.append(center + Vector2(cos(ang), sin(ang)) * r)
		draw_colored_polygon(oct_pts, fill_col)
		var oct_closed := PackedVector2Array(oct_pts)
		oct_closed.append(oct_pts[0])
		draw_polyline(oct_closed, rim_col, 2.5 if is_done else 2.2, true)
	else:
		draw_circle(center, r, fill_col)
		draw_arc(center, r, 0.0, TAU, 36, rim_col, 2.5 if is_done else 2.2)

	# Radial progress arc for active project or paused idea with saved progress
	if is_active:
		var end_ang: float = -PI * 0.5 + TAU * clampf(prog, 0.02, 1.0)
		draw_arc(center, r, -PI * 0.5, end_ang, 40, Color("ffdf73"), 4.0)
	elif not is_done and prog > 0.005:
		var end_ang: float = -PI * 0.5 + TAU * clampf(prog, 0.02, 1.0)
		draw_arc(center, r, -PI * 0.5, end_ang, 36, Color("4fd1b5"), 3.0)

	# Crisp white selection ring
	if is_selected:
		draw_arc(center, r + 5.0 * _zoom, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.90), 2.0)

	# Label inside bubble (shortened nicely if long)
	var raw_name: String = str(tdef.get("name", tid))
	var label_name: String = raw_name if raw_name.length() <= 13 else raw_name.substr(0, 11) + "…"
	var fsize: int = maxi(8, roundi(10.0 * _zoom * pop))
	var sub_fsize: int = maxi(7, roundi(9.0 * _zoom * pop))
	var text_w: float = r * 2.1
	draw_string(font, center + Vector2(-text_w * 0.5, -1.0 * _zoom), label_name, HORIZONTAL_ALIGNMENT_CENTER, text_w, fsize, Color("f2efe9"))
	draw_string(font, center + Vector2(-text_w * 0.5, 11.5 * _zoom), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, text_w, sub_fsize, sub_col)


func _ease_out(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	var inv: float = 1.0 - c
	return 1.0 - inv * inv * inv
