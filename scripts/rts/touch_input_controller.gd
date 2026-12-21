class_name TouchInputController
extends Node2D

## Unified Android Touch + Desktop Mouse/Keyboard RTS Camera, Selection,
## Building Placement Ghost, and Context-Sensitive Command Controller.

signal selection_changed(selected: Array)
signal building_selected(building: Node2D)
signal resource_inspected(info: Dictionary)
signal box_mode_changed(enabled: bool)
signal placement_mode_changed(building_id: String, cell: Vector2i, valid: bool)
signal spell_targeting_changed(spell_id: String, world_pos: Vector2)
signal radial_hold_opened(screen_pos: Vector2, world_pos: Vector2)
signal radial_hold_dragged(screen_pos: Vector2)
signal radial_hold_released(screen_pos: Vector2)

const MIN_ZOOM: float = 0.6
const MAX_ZOOM: float = 4.0
const TOUCH_SELECT_RADIUS_PX: float = 16.0
const LONG_PRESS_DURATION: float = 0.32
const DOUBLE_TAP_WINDOW_SEC: float = 0.38
const DOUBLE_TAP_DRAG_WINDOW_SEC: float = 0.18
const DOUBLE_TAP_DRAG_MAX_DIST_PX: float = 48.0
const STATIONARY_THRESHOLD_PX: float = 22.0
const ANCHOR_TAP_MAX_SEC: float = 0.45
const ENABLE_RADIAL_HOLD_MENU: bool = false

var camera: Camera2D
var world_map: WorldMap
var player_civ: Civilization
var all_civs: Array = []
var ancient_shrines: Array = []
var ancient_ruins: Array = []
var wild_animals: Array = []
var request_place_building_callable: Callable
var request_cast_spell_callable: Callable
var request_cast_miracle_callable: Callable

var selected_citizens: Array = []
var selected_building: Node2D = null
var inspected_resource_cell: Vector2i = Vector2i(-1, -1)
var box_select_mode: bool = false

# Building placement ghost mode
var placement_building_id: String = ""
var placement_cell: Vector2i = Vector2i.ZERO
var placement_valid: bool = false

# Touch/Mouse Spell targeting reticle mode
var active_spell_id: String = ""
var spell_target_world: Vector2 = Vector2.ZERO

# Touch tracking
var _touches: Dictionary = {} # int -> Vector2 (current screen pos)
var _touch_starts: Dictionary = {} # int -> Vector2 (initial press screen pos)
var _touch_moved: Dictionary = {} # int -> float (cumulative moved px)
var _touch_press_times: Dictionary = {} # int -> float (press timestamp sec)
var _primary_touch_id: int = -1
var _touch_start_screen: Vector2 = Vector2.ZERO
var _touch_start_time: float = 0.0
var _last_tap_release_time: float = -10.0
var _last_tap_release_screen: Vector2 = Vector2.ZERO
var _double_tap_drag_armed: bool = false
var _touch_moved_px: float = 0.0
var _touch_box_active: bool = false
var _two_finger_box_active: bool = false
var _two_finger_pinching: bool = false
var _box_drag_touch_id: int = -1
var _anchor_used_as_modifier: bool = false
var _radial_hold_active: bool = false
var _prev_pinch_dist: float = 0.0
var _prev_pinch_mid: Vector2 = Vector2.ZERO

# Double-tap unit-type selection tracking
var _last_unit_tap_time: float = -10.0
var _last_unit_tap_role: String = ""
var _last_unit_tap_pos: Vector2 = Vector2.ZERO

# Desktop mouse tracking
var _mouse_left_down: bool = false
var _mouse_middle_down: bool = false
var _mouse_start_screen: Vector2 = Vector2.ZERO
var _mouse_box_active: bool = false

# Shared drag box & camera inertia
var _box_start_world: Vector2 = Vector2.ZERO
var _box_end_world: Vector2 = Vector2.ZERO
var _pan_velocity: Vector2 = Vector2.ZERO

## Animated command rings: { "pos": Vector2, "color": Color, "age": float, "duration": float }
var _command_rings: Array[Dictionary] = []

## Clean ground-level path overlay (z_index = -2, strictly below all units & above terrain/farms)
const GROUP_PATH_THRESHOLD: int = 5
var _path_overlay: Node2D
var _group_path_pts: PackedVector2Array = PackedVector2Array()
var _group_formation_dots: PackedVector2Array = PackedVector2Array()
var _group_path_progress: float = 0.0
var _path_overlay_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 50
	_path_overlay = Node2D.new()
	_path_overlay.name = "PathOverlay"
	_path_overlay.z_as_relative = false
	_path_overlay.z_index = -2
	_path_overlay.draw.connect(_draw_path_overlay)
	add_child(_path_overlay)


func setup(p_camera: Camera2D, p_world: WorldMap, p_civ: Civilization, p_all_civs: Array = [], p_place_cb: Callable = Callable(), p_spell_cb: Callable = Callable(), p_miracle_cb: Callable = Callable(), p_shrines: Array = [], p_ruins: Array = [], p_animals: Array = []) -> void:
	camera = p_camera
	world_map = p_world
	player_civ = p_civ
	all_civs = p_all_civs
	ancient_shrines = p_shrines
	ancient_ruins = p_ruins
	wild_animals = p_animals
	request_place_building_callable = p_place_cb
	request_cast_spell_callable = p_spell_cb
	request_cast_miracle_callable = p_miracle_cb
	cancel_building_placement()
	cancel_spell_targeting()
	clear_selection()
	center_on_town()


func _process(delta: float) -> void:
	if camera == null or world_map == null:
		return

	# Desktop WASD / Arrow camera pan
	var key_dir := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		key_dir.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		key_dir.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		key_dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		key_dir.x += 1.0
	if key_dir != Vector2.ZERO:
		camera.position += key_dir.normalized() * (340.0 / camera.zoom.x) * delta
		_pan_velocity = Vector2.ZERO
	elif _pan_velocity.length_squared() > 4.0 and _touches.is_empty() and not _mouse_middle_down:
		camera.position += _pan_velocity * delta
		_pan_velocity = _pan_velocity.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))
	else:
		_pan_velocity = Vector2.ZERO

	_clamp_camera()

	# Press-and-hold opens the Contextual Radial Hold Menu (disabled for now)
	if ENABLE_RADIAL_HOLD_MENU and placement_building_id.is_empty() and active_spell_id.is_empty() and _touches.size() == 1 and _primary_touch_id != -1 and not _touch_box_active and not _two_finger_box_active and not _anchor_used_as_modifier and not _radial_hold_active:
		var held: float = float(Time.get_ticks_msec()) * 0.001 - _touch_start_time
		if held >= LONG_PRESS_DURATION and _touch_moved_px < 10.0:
			_radial_hold_active = true
			radial_hold_opened.emit(_touch_start_screen, _screen_to_world(_touch_start_screen))
			queue_redraw()

	# Safety net: never leave a stale drag selection box on screen when no touches are active
	if (_touch_box_active or _two_finger_box_active) and _touches.is_empty():
		_touch_box_active = false
		_two_finger_box_active = false
		_double_tap_drag_armed = false
		queue_redraw()

	# Animate target command rings
	if not _command_rings.is_empty():
		var idx: int = _command_rings.size() - 1
		while idx >= 0:
			var ring: Dictionary = _command_rings[idx]
			var age: float = float(ring["age"]) + delta
			ring["age"] = age
			if age >= float(ring["duration"]):
				_command_rings.remove_at(idx)
			else:
				_command_rings[idx] = ring
			idx -= 1
		queue_redraw()
	elif _touch_box_active or _two_finger_box_active or _mouse_box_active or not placement_building_id.is_empty() or not active_spell_id.is_empty():
		queue_redraw()

	if not selected_citizens.is_empty() and _path_overlay != null:
		_path_overlay_timer += delta
		if _path_overlay_timer >= 0.05:
			_path_overlay_timer = 0.0
			var is_squad: bool = selected_citizens.size() > GROUP_PATH_THRESHOLD
			var any_moving: bool = false
			for c_var in selected_citizens:
				if is_instance_valid(c_var):
					var uc: Citizen = c_var
					if is_squad:
						if uc.control_mode == Citizen.ControlMode.MANUAL and uc.manual_order_type == "move" and uc.state == Citizen.State.MOVING and uc.path_index < uc.current_path.size():
							any_moving = true
							break
					else:
						if (uc.state == Citizen.State.MOVING or uc.state == Citizen.State.DELIVERING) and uc.path_index < uc.current_path.size():
							any_moving = true
							break
			if any_moving:
				_path_overlay.queue_redraw()
			elif not _group_path_pts.is_empty() or not is_squad:
				_group_path_pts = PackedVector2Array()
				_group_formation_dots = PackedVector2Array()
				_group_path_progress = 0.0
				_path_overlay.queue_redraw()


func _input(event: InputEvent) -> void:
	if camera == null or world_map == null or player_civ == null:
		return
	# Always catch touch/mouse releases even if the pointer ends over a HUD Control,
	# so a drag selection box can never stay stuck on screen.
	if event is InputEventScreenTouch and not event.pressed and _touches.has(event.index):
		_handle_screen_touch(event)
		return
	if event is InputEventMouseButton and event.device != -1 and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _mouse_left_down:
		_handle_mouse_button(event)
		return


func _unhandled_input(event: InputEvent) -> void:
	if camera == null or world_map == null or player_civ == null:
		return

	# Prevent double-handling emulated mouse events synthesized from Android touchscreens
	if event is InputEventMouse and event.device == -1:
		return

	if event is InputEventScreenTouch:
		_handle_screen_touch(event)
		return
	if event is InputEventScreenDrag:
		_handle_screen_drag(event)
		return
	if event is InputEventMouseButton:
		_handle_mouse_button(event)
		return
	if event is InputEventMouseMotion:
		_handle_mouse_motion(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_handle_escape_key()
		elif event.keycode == KEY_H or event.keycode == KEY_HOME:
			center_on_town()


func begin_building_placement(building_id: String) -> void:
	if not BuildingCatalog.has_building(building_id) or world_map == null:
		return
	cancel_spell_targeting()
	placement_building_id = building_id
	_touch_box_active = false
	_mouse_box_active = false
	var center_cell: Vector2i = world_map.world_to_cell(camera.position)
	var def: Dictionary = BuildingCatalog.get_def(building_id)
	var fp: Vector2i = def["size"]
	placement_cell = center_cell - Vector2i(floori(float(fp.x) * 0.5), floori(float(fp.y) * 0.5))
	_refresh_placement_validity()
	queue_redraw()


func cancel_building_placement() -> void:
	if placement_building_id.is_empty():
		return
	placement_building_id = ""
	placement_valid = false
	placement_mode_changed.emit("", Vector2i.ZERO, false)
	queue_redraw()


func begin_spell_targeting(spell_id: String) -> void:
	if not SpellCatalog.has_spell(spell_id) or camera == null:
		return
	cancel_building_placement()
	active_spell_id = spell_id
	_touch_box_active = false
	_mouse_box_active = false
	spell_target_world = camera.position
	spell_targeting_changed.emit(active_spell_id, spell_target_world)
	queue_redraw()


func begin_miracle_targeting(miracle_id: String) -> void:
	if not MiracleCatalog.has_miracle(miracle_id) or camera == null:
		return
	cancel_building_placement()
	active_spell_id = "miracle:" + miracle_id
	_touch_box_active = false
	_mouse_box_active = false
	spell_target_world = camera.position
	spell_targeting_changed.emit(active_spell_id, spell_target_world)
	queue_redraw()


func cancel_spell_targeting() -> void:
	if active_spell_id.is_empty():
		return
	active_spell_id = ""
	spell_targeting_changed.emit("", Vector2.ZERO)
	queue_redraw()


func confirm_spell_cast() -> bool:
	if active_spell_id.is_empty():
		return false
	_prune_invalid_selection()
	var s_id: String = active_spell_id
	var pos: Vector2 = spell_target_world
	if s_id.begins_with("miracle:"):
		if not request_cast_miracle_callable.is_valid():
			return false
		var m_id: String = s_id.substr(8)
		var mdef: Dictionary = MiracleCatalog.get_def(m_id)
		var mcol: Color = mdef.get("color", Color("ffdf73"))
		var ok_m: bool = bool(request_cast_miracle_callable.call(player_civ, m_id, pos))
		if ok_m:
			_spawn_command_ring(pos, mcol)
			cancel_spell_targeting()
		return ok_m
	if not request_cast_spell_callable.is_valid():
		return false
	var def: Dictionary = SpellCatalog.get_def(s_id)
	var col: Color = def.get("color", Color("ffdf73"))
	var ok: bool = bool(request_cast_spell_callable.call(player_civ, s_id, pos, selected_citizens))
	if ok:
		_spawn_command_ring(pos, col)
		cancel_spell_targeting()
	return ok


func jump_camera_to_world(world_pos: Vector2) -> void:
	if camera == null:
		return
	camera.position = world_pos
	_pan_velocity = Vector2.ZERO
	_clamp_camera()


func confirm_building_placement() -> bool:
	if placement_building_id.is_empty() or not request_place_building_callable.is_valid():
		return false
	_refresh_placement_validity()
	if not placement_valid:
		return false

	var placed_id: String = placement_building_id
	var placed_cell: Vector2i = placement_cell
	var built: Node2D = request_place_building_callable.call(player_civ, placed_id, placed_cell, false)
	if built == null:
		return false

	# Auto-assign selected workers (or nearest idle worker) to build the new blueprint
	var assigned_any: bool = false
	_prune_invalid_selection()
	for c_var in selected_citizens:
		var c: Citizen = c_var
		if c.role == "worker":
			c.issue_build_order(built)
			assigned_any = true
	if not assigned_any:
		var nearest_w: Citizen = _find_nearest_idle_worker(built.global_position)
		if nearest_w != null:
			nearest_w.issue_build_order(built)

	_spawn_command_ring(built.global_position, Color("6da34d"))
	cancel_building_placement()
	return true


func _refresh_placement_validity() -> void:
	if placement_building_id.is_empty() or world_map == null or player_civ == null:
		placement_valid = false
		return
	var def: Dictionary = BuildingCatalog.get_def(placement_building_id)
	var fp: Vector2i = def["size"]
	var cost: Dictionary = def["cost"]
	placement_valid = world_map.can_place_building(placement_cell, fp) \
		and player_civ.is_building_unlocked(placement_building_id) \
		and player_civ.can_afford(cost)
	placement_mode_changed.emit(placement_building_id, placement_cell, placement_valid)


func _update_placement_cell_from_screen(screen_pos: Vector2) -> void:
	if placement_building_id.is_empty():
		return
	var world_pos: Vector2 = _screen_to_world(screen_pos)
	var def: Dictionary = BuildingCatalog.get_def(placement_building_id)
	var fp: Vector2i = def["size"]
	var half_px := Vector2(float(fp.x - 1) * 8.0, float(fp.y - 1) * 8.0)
	var new_cell: Vector2i = world_map.world_to_cell(world_pos - half_px)
	if new_cell != placement_cell:
		placement_cell = new_cell
		_refresh_placement_validity()
		queue_redraw()


func _handle_screen_touch(ev: InputEventScreenTouch) -> void:
	if not ev.pressed and not _touches.has(ev.index):
		return
	var now_sec: float = float(Time.get_ticks_msec()) * 0.001
	if ev.pressed:
		_touches[ev.index] = ev.position
		_touch_starts[ev.index] = ev.position
		_touch_moved[ev.index] = 0.0
		_touch_press_times[ev.index] = now_sec
		_pan_velocity = Vector2.ZERO

		if _touches.size() == 1:
			_primary_touch_id = ev.index
			_touch_start_screen = ev.position
			_touch_start_time = now_sec
			_touch_moved_px = 0.0
			_radial_hold_active = false
			_two_finger_box_active = false
			_two_finger_pinching = false
			_box_drag_touch_id = -1
			_anchor_used_as_modifier = false
			if not active_spell_id.is_empty():
				spell_target_world = _screen_to_world(ev.position)
				spell_targeting_changed.emit(active_spell_id, spell_target_world)
				queue_redraw()
				return
			if not placement_building_id.is_empty():
				_update_placement_cell_from_screen(ev.position)
				return
			_touch_box_active = box_select_mode
			_double_tap_drag_armed = (not box_select_mode) \
				and (now_sec - _last_tap_release_time) <= DOUBLE_TAP_DRAG_WINDOW_SEC \
				and ev.position.distance_to(_last_tap_release_screen) <= DOUBLE_TAP_DRAG_MAX_DIST_PX
			if _touch_box_active or _double_tap_drag_armed:
				_box_start_world = _screen_to_world(ev.position)
				_box_end_world = _box_start_world
				if _touch_box_active:
					queue_redraw()
		elif _touches.size() == 2:
			# Close any open radial hold menu cleanly without firing a slice
			if _radial_hold_active:
				_radial_hold_active = false
				radial_hold_released.emit(_touch_start_screen)
			# Reset both fingers' origins & movement so prior camera pan doesn't count as 2-finger drag!
			for tid in _touches.keys():
				_touch_starts[tid] = _touches[tid]
				_touch_moved[tid] = 0.0
			_touch_box_active = false
			_double_tap_drag_armed = false
			_two_finger_box_active = false
			_two_finger_pinching = false
			_box_drag_touch_id = -1
			_anchor_used_as_modifier = true
			var pts: Array = _touches.values()
			var p0: Vector2 = pts[0]
			var p1: Vector2 = pts[1]
			_prev_pinch_dist = p0.distance_to(p1)
			_prev_pinch_mid = (p0 + p1) * 0.5
			queue_redraw()
	else:
		var was_primary: bool = (ev.index == _primary_touch_id)
		var was_box: bool = _touch_box_active
		var was_two_box: bool = _two_finger_box_active
		var was_radial: bool = _radial_hold_active
		var rel_moved: float = float(_touch_moved.get(ev.index, _touch_moved_px))
		var rel_elapsed: float = now_sec - float(_touch_press_times.get(ev.index, _touch_start_time))
		_touches.erase(ev.index)
		_touch_starts.erase(ev.index)
		_touch_moved.erase(ev.index)
		_touch_press_times.erase(ev.index)

		# Case 1: Second finger released while 1 anchor finger is still held down
		if _touches.size() == 1:
			var rem_keys: Array = _touches.keys()
			var anchor_id: int = int(rem_keys[0])
			var anchor_moved: float = float(_touch_moved.get(anchor_id, 0.0))
			var anchor_stationary: bool = anchor_moved < STATIONARY_THRESHOLD_PX

			if was_two_box and ev.index == _box_drag_touch_id:
				_box_end_world = _screen_to_world(ev.position)
				_select_in_world_rect(_make_rect(_box_start_world, _box_end_world))
				_two_finger_box_active = false
				_box_drag_touch_id = -1
				queue_redraw()
			elif not _two_finger_pinching and anchor_stationary and rel_moved < STATIONARY_THRESHOLD_PX and rel_elapsed < ANCHOR_TAP_MAX_SEC:
				# Stationary anchor finger + quick tap with second finger
				_handle_touch_tap(ev.position, true)

			_touch_box_active = false
			_double_tap_drag_armed = false
			_two_finger_box_active = false
			_two_finger_pinching = false
			_box_drag_touch_id = -1
			_anchor_used_as_modifier = true
			_primary_touch_id = anchor_id
			_touch_starts[anchor_id] = _touches[anchor_id]
			_touch_moved[anchor_id] = 0.0
			_touch_moved_px = 999.0
			queue_redraw()
			return

		# Case 2: All fingers released
		if _touches.is_empty():
			if was_two_box:
				_two_finger_box_active = false
				_box_drag_touch_id = -1
				queue_redraw()
			elif _anchor_used_as_modifier:
				# Anchor finger lifted after modifier gesture — do not trigger stray tap
				pass
			elif was_primary:
				if was_radial:
					_radial_hold_active = false
					radial_hold_released.emit(ev.position)
				elif not active_spell_id.is_empty() or not placement_building_id.is_empty():
					pass
				elif was_box:
					_box_end_world = _screen_to_world(ev.position)
					if rel_moved >= 10.0:
						_select_in_world_rect(_make_rect(_box_start_world, _box_end_world))
						_last_tap_release_time = -10.0
					else:
						_last_tap_release_time = now_sec
						_last_tap_release_screen = ev.position
						_handle_touch_tap(ev.position, false)
					_touch_box_active = false
					queue_redraw()
				elif rel_moved < STATIONARY_THRESHOLD_PX and rel_elapsed < LONG_PRESS_DURATION:
					_last_tap_release_time = now_sec
					_last_tap_release_screen = ev.position
					_handle_touch_tap(ev.position, false)

			_primary_touch_id = -1
			_radial_hold_active = false
			_touch_box_active = false
			_double_tap_drag_armed = false
			_two_finger_box_active = false
			_two_finger_pinching = false
			_box_drag_touch_id = -1
			_anchor_used_as_modifier = false


func _handle_screen_drag(ev: InputEventScreenDrag) -> void:
	_touches[ev.index] = ev.position
	# Track max displacement from initial touch point (immune to stationary finger micro-jitter)
	var start_pos: Vector2 = _touch_starts.get(ev.index, ev.position)
	var disp: float = ev.position.distance_to(start_pos)
	_touch_moved[ev.index] = maxf(float(_touch_moved.get(ev.index, 0.0)), disp)

	if _touches.size() >= 2:
		var keys: Array = _touches.keys()
		var id0: int = int(keys[0])
		var id1: int = int(keys[1])
		var p0: Vector2 = _touches[id0]
		var p1: Vector2 = _touches[id1]
		var m0: float = float(_touch_moved.get(id0, 0.0))
		var m1: float = float(_touch_moved.get(id1, 0.0))

		# Two-finger pinch-to-zoom & pan when both fingers move (keeps stationary-anchor taps clean)
		if not _two_finger_pinching:
			if m0 >= STATIONARY_THRESHOLD_PX and m1 >= STATIONARY_THRESHOLD_PX:
				_two_finger_pinching = true
				_prev_pinch_dist = p0.distance_to(p1)
				_prev_pinch_mid = (p0 + p1) * 0.5
			else:
				return

		var cur_dist: float = maxf(10.0, p0.distance_to(p1))
		var cur_mid: Vector2 = (p0 + p1) * 0.5
		if _prev_pinch_dist > 10.0:
			var factor: float = cur_dist / _prev_pinch_dist
			_zoom_around_screen_point(cur_mid, factor)
			camera.position -= (cur_mid - _prev_pinch_mid) / camera.zoom.x
			_clamp_camera()
		_prev_pinch_dist = cur_dist
		_prev_pinch_mid = cur_mid
		return

	if ev.index == _primary_touch_id:
		if _radial_hold_active:
			radial_hold_dragged.emit(ev.position)
			return
		if not active_spell_id.is_empty():
			spell_target_world = _screen_to_world(ev.position)
			spell_targeting_changed.emit(active_spell_id, spell_target_world)
			queue_redraw()
			return
		if not placement_building_id.is_empty():
			_update_placement_cell_from_screen(ev.position)
			return
		_touch_moved_px += ev.relative.length()
		if _double_tap_drag_armed and disp >= 10.0:
			_touch_box_active = true
			_double_tap_drag_armed = false
			_box_end_world = _screen_to_world(ev.position)
			queue_redraw()
		elif _touch_box_active:
			_box_end_world = _screen_to_world(ev.position)
			queue_redraw()
		elif _touch_moved_px >= 8.0 and not _anchor_used_as_modifier and not _double_tap_drag_armed:
			var world_delta: Vector2 = -ev.relative / camera.zoom.x
			camera.position += world_delta
			_pan_velocity = -ev.velocity / camera.zoom.x * 0.35
			_clamp_camera()


func _handle_touch_tap(screen_pos: Vector2, anchor_held: bool = false) -> void:
	var world_pos: Vector2 = _screen_to_world(screen_pos)
	var pick_radius: float = maxf(TOUCH_SELECT_RADIUS_PX, 22.0 / maxf(0.5, camera.zoom.x))
	var hit: Citizen = _find_citizen_at_world(world_pos, pick_radius)
	if hit != null:
		_select_citizen_on_tap(hit, world_pos, anchor_held)
		return
	if not selected_citizens.is_empty():
		# Normal tap appends to path; anchor-held tap resets path directly to the point
		dispatch_context_order_at_world(world_pos, anchor_held)
		return
	var b_hit: Node2D = _find_selectable_friendly_building(world_pos)
	if b_hit != null:
		clear_inspected_resource()
		select_building(b_hit)
	else:
		select_building(null)
		_try_inspect_resource_at_world(world_pos)


func _select_citizen_on_tap(hit: Citizen, world_pos: Vector2, additive: bool) -> void:
	var now_sec: float = float(Time.get_ticks_msec()) * 0.001
	var is_double_tap: bool = (now_sec - _last_unit_tap_time) <= DOUBLE_TAP_WINDOW_SEC \
		and _last_unit_tap_role == hit.role \
		and world_pos.distance_to(_last_unit_tap_pos) <= 36.0
	_last_unit_tap_time = now_sec
	_last_unit_tap_role = hit.role
	_last_unit_tap_pos = world_pos

	select_building(null)
	clear_inspected_resource()

	var picked: Array = []
	if is_double_tap:
		# Double-tap selects all friendly units of the same type/role
		for c_var in player_civ.citizens:
			if is_instance_valid(c_var) and str(c_var.get("role")) == hit.role:
				picked.append(c_var)
		_last_unit_tap_time = -10.0 # reset so a 3rd tap doesn't chain
	else:
		picked.append(hit)

	if additive:
		add_selected_citizens(picked)
	else:
		set_selected_citizens(picked)


func _handle_mouse_button(ev: InputEventMouseButton) -> void:
	if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
		_zoom_around_screen_point(ev.position, 1.15)
		return
	if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
		_zoom_around_screen_point(ev.position, 1.0 / 1.15)
		return
	if ev.button_index == MOUSE_BUTTON_MIDDLE:
		_mouse_middle_down = ev.pressed
		return

	if not active_spell_id.is_empty():
		if ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			spell_target_world = _screen_to_world(ev.position)
			confirm_spell_cast()
		elif ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
			cancel_spell_targeting()
		return

	if not placement_building_id.is_empty():
		if ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			_update_placement_cell_from_screen(ev.position)
			confirm_building_placement()
		elif ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
			cancel_building_placement()
		return

	if ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_mouse_left_down = true
			_mouse_start_screen = ev.position
			_mouse_box_active = false
			_box_start_world = _screen_to_world(ev.position)
			_box_end_world = _box_start_world
		else:
			if not _mouse_left_down:
				return
			if _mouse_box_active:
				_box_end_world = _screen_to_world(ev.position)
				_select_in_world_rect(_make_rect(_box_start_world, _box_end_world))
			else:
				var world_pos: Vector2 = _screen_to_world(ev.position)
				var hit: Citizen = _find_citizen_at_world(world_pos, TOUCH_SELECT_RADIUS_PX)
				if hit != null:
					_select_citizen_on_tap(hit, world_pos, ev.shift_pressed)
				else:
					var b_hit: Node2D = _find_selectable_friendly_building(world_pos)
					if b_hit != null:
						set_selected_citizens([])
						clear_inspected_resource()
						select_building(b_hit)
					else:
						set_selected_citizens([])
						select_building(null)
						_try_inspect_resource_at_world(world_pos)
			_mouse_left_down = false
			_mouse_box_active = false
			queue_redraw()
		return
	if ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
		if not selected_citizens.is_empty():
			# Right-click appends waypoint; Shift+Right-click resets path directly
			dispatch_context_order_at_world(_screen_to_world(ev.position), ev.shift_pressed)


func _handle_mouse_motion(ev: InputEventMouseMotion) -> void:
	if _mouse_middle_down:
		camera.position -= ev.relative / camera.zoom.x
		_clamp_camera()
		return
	if not active_spell_id.is_empty():
		spell_target_world = _screen_to_world(ev.position)
		queue_redraw()
		return
	if not placement_building_id.is_empty():
		_update_placement_cell_from_screen(ev.position)
		return
	if _mouse_left_down:
		if not _mouse_box_active and ev.position.distance_to(_mouse_start_screen) > 8.0:
			_mouse_box_active = true
		if _mouse_box_active:
			_box_end_world = _screen_to_world(ev.position)
			queue_redraw()


func _handle_escape_key() -> void:
	if not active_spell_id.is_empty():
		cancel_spell_targeting()
		return
	if not placement_building_id.is_empty():
		cancel_building_placement()
		return
	var any_manual: bool = false
	for c in selected_citizens:
		if is_instance_valid(c) and c.is_manual():
			any_manual = true
			break
	if any_manual:
		release_selected_to_auto()
	else:
		clear_selection()


func dispatch_context_order_at_world(world_pos: Vector2, reset_path: bool = false) -> String:
	_prune_invalid_selection()
	if selected_citizens.is_empty():
		return ""

	# 1. Context Attack: Enemy unit or enemy building
	var enemy: Node2D = _find_enemy_at_world(world_pos, 18.0)
	if enemy != null:
		for c in selected_citizens:
			c.issue_attack_order(enemy)
		_spawn_command_ring(enemy.global_position, Color("d13b40"))
		selection_changed.emit(selected_citizens)
		return "attack"

	# 2. Context Build/Repair: Friendly unfinished or damaged building
	var friendly_b: Node2D = _find_friendly_buildable_at_world(world_pos)
	if friendly_b != null:
		var any_worker: bool = false
		for c_var in selected_citizens:
			var c: Citizen = c_var
			if c.role == "worker" or c.role == "stone_golem":
				c.issue_build_order(friendly_b)
				any_worker = true
		if any_worker:
			_spawn_command_ring(friendly_b.global_position, Color("6da34d"))
			selection_changed.emit(selected_citizens)
			return "build"

	# 2b. Context Channel / Pray: Contested Ancient Shrine OR Friendly Library / School / Church / Farm
	var shrine_hit: Node2D = _find_ancient_shrine_at_world(world_pos)
	if shrine_hit != null:
		for c_var in selected_citizens:
			var c: Citizen = c_var
			c.issue_channel_order(shrine_hit)
		_spawn_command_ring(shrine_hit.global_position, Color("ffdf73"))
		selection_changed.emit(selected_citizens)
		return "pray"

	var chan_b: Node2D = _find_friendly_channelable_at_world(world_pos)
	if chan_b != null:
		var any_chan: bool = false
		for c_var in selected_citizens:
			var c: Citizen = c_var
			if c.role == "worker":
				c.issue_channel_order(chan_b)
				any_chan = true
		if any_chan:
			_spawn_command_ring(chan_b.global_position, Color("e68cf7"))
			selection_changed.emit(selected_citizens)
			return "channel"

	# 3. Context Harvest: Resource node
	var res_cell: Vector2i = world_map.find_closest_resource_near_world(world_pos, 14.0)
	if res_cell.x >= 0:
		var res_key: String = world_map.get_resource_key(res_cell)
		for c in selected_citizens:
			c.issue_harvest_order(res_cell, res_key)
		_spawn_command_ring(world_map.cell_to_world(res_cell), Color("ffdf73"))
		selection_changed.emit(selected_citizens)
		return "harvest"

	# 4. Context Move: Formation move on walkable ground
	var target_cell: Vector2i = world_map.world_to_cell(world_pos)
	var walkable_center: Vector2i = world_map.find_nearest_walkable(target_cell, world_pos, 4)
	if walkable_center.x < 0:
		return ""

	var form_cells: Array[Vector2i] = _find_formation_cells(walkable_center, selected_citizens.size())
	var shared_backbone := PackedVector2Array()
	var backbone_origin := Vector2.ZERO
	var unit_starts: Array[Vector2] = []
	unit_starts.resize(selected_citizens.size())
	for i in range(selected_citizens.size()):
		var uc: Citizen = selected_citizens[i]
		var u_start: Vector2 = uc.global_position
		if not reset_path and uc.control_mode == Citizen.ControlMode.MANUAL and uc.manual_order_type == "move" and uc.state == Citizen.State.MOVING and uc.path_index < uc.current_path.size():
			u_start = uc.current_path[uc.current_path.size() - 1]
		unit_starts[i] = u_start
		backbone_origin += u_start

	if selected_citizens.size() > 4:
		backbone_origin /= float(selected_citizens.size())
		shared_backbone = world_map.find_world_path(backbone_origin, walkable_center)

	# Assign each unit to its nearest available formation cell so paths run parallel instead of crossing
	var assigned_dests: Array[Vector2i] = []
	assigned_dests.resize(selected_citizens.size())
	var used_slots: Array[bool] = []
	used_slots.resize(form_cells.size())
	used_slots.fill(false)
	for i in range(selected_citizens.size()):
		var u_pos: Vector2 = unit_starts[i]
		var best_slot: int = -1
		var best_d_sq: float = INF
		for s in range(form_cells.size()):
			if used_slots[s]:
				continue
			var d_sq: float = u_pos.distance_squared_to(world_map.cell_to_world(form_cells[s]))
			if d_sq < best_d_sq:
				best_d_sq = d_sq
				best_slot = s
		if best_slot >= 0:
			used_slots[best_slot] = true
			assigned_dests[i] = form_cells[best_slot]
		else:
			assigned_dests[i] = form_cells[mini(i, form_cells.size() - 1)]

	var center_w: Vector2 = world_map.cell_to_world(walkable_center)
	for i in range(selected_citizens.size()):
		var c: Citizen = selected_citizens[i]
		var dest: Vector2i = assigned_dests[i]
		var dest_w: Vector2 = world_map.cell_to_world(dest)
		var pre_pts := PackedVector2Array()
		if not shared_backbone.is_empty() and unit_starts[i].distance_squared_to(backbone_origin) <= 16384.0:
			# Skip index 0 (the group centroid) so units never funnel inward into a starburst!
			# Offset intermediate obstacle-avoidance corners by this unit's formation offset when walkable.
			var form_offset: Vector2 = dest_w - center_w
			for k in range(1, shared_backbone.size() - 1):
				var shifted: Vector2 = shared_backbone[k] + form_offset
				var shifted_c: Vector2i = world_map.world_to_cell(shifted)
				if world_map.is_in_bounds(shifted_c) and world_map.is_walkable(shifted_c):
					pre_pts.append(shifted)
				else:
					pre_pts.append(shared_backbone[k])
			pre_pts.append(dest_w)
		if reset_path:
			c.issue_move_order(dest, pre_pts)
		else:
			c.append_move_waypoint(dest, pre_pts)
	# Update clean single group march line when > GROUP_PATH_THRESHOLD units are selected
	if selected_citizens.size() > GROUP_PATH_THRESHOLD:
		var seg := PackedVector2Array()
		if not shared_backbone.is_empty():
			for p in shared_backbone:
				seg.append(p)
		else:
			seg.append(backbone_origin)
			seg.append(center_w)
		if reset_path or _group_path_pts.is_empty():
			_group_path_pts = _orthogonalize_polyline(seg)
			_group_path_progress = 0.0
		else:
			var combined: PackedVector2Array = _group_path_pts.duplicate()
			var start_i: int = 1 if (seg.size() > 1 and combined[combined.size() - 1].distance_squared_to(seg[0]) < 64.0) else 0
			for k in range(start_i, seg.size()):
				combined.append(seg[k])
			_group_path_pts = _orthogonalize_polyline(combined)
		_group_formation_dots = PackedVector2Array()
		for d_cell in assigned_dests:
			_group_formation_dots.append(world_map.cell_to_world(d_cell))
		if _path_overlay != null:
			_path_overlay.queue_redraw()
	else:
		_group_path_pts = PackedVector2Array()
		_group_formation_dots = PackedVector2Array()
		_group_path_progress = 0.0
		if _path_overlay != null:
			_path_overlay.queue_redraw()

	_spawn_command_ring(world_map.cell_to_world(walkable_center), Color("ffdf73") if reset_path else Color("4fd1b5"))
	selection_changed.emit(selected_citizens)
	return "move"


func set_selected_citizens(list: Array) -> void:
	for old_c in selected_citizens:
		if is_instance_valid(old_c):
			old_c.show_individual_path = true
			old_c.set_selected(false)
	selected_citizens.clear()
	_group_path_pts = PackedVector2Array()
	_group_formation_dots = PackedVector2Array()
	_group_path_progress = 0.0
	for c in list:
		if is_instance_valid(c):
			c.set_selected(true)
			selected_citizens.append(c)
	_sync_individual_path_visibility()
	if _path_overlay != null:
		_path_overlay.queue_redraw()
	queue_redraw()
	selection_changed.emit(selected_citizens)


func add_selected_citizens(list: Array) -> void:
	_prune_invalid_selection()
	for c in list:
		if is_instance_valid(c) and not selected_citizens.has(c):
			c.set_selected(true)
			selected_citizens.append(c)
	_sync_individual_path_visibility()
	if _path_overlay != null:
		_path_overlay.queue_redraw()
	queue_redraw()
	selection_changed.emit(selected_citizens)


func _sync_individual_path_visibility() -> void:
	var show_ind: bool = selected_citizens.size() <= GROUP_PATH_THRESHOLD
	for c_var in selected_citizens:
		if is_instance_valid(c_var):
			var uc: Citizen = c_var
			if uc.show_individual_path != show_ind:
				uc.show_individual_path = show_ind
				uc.queue_redraw()


func select_all_citizens() -> void:
	if player_civ == null:
		return
	set_selected_citizens(player_civ.citizens)


func clear_selection() -> void:
	set_selected_citizens([])
	select_building(null)
	clear_inspected_resource()


func clear_inspected_resource() -> void:
	if inspected_resource_cell.x >= 0:
		inspected_resource_cell = Vector2i(-1, -1)
		queue_redraw()
	resource_inspected.emit({})


func _try_inspect_resource_at_world(world_pos: Vector2) -> bool:
	var shrine_hit: Node2D = _find_ancient_shrine_at_world(world_pos)
	if shrine_hit != null:
		inspected_resource_cell = shrine_hit.get("origin_cell")
		resource_inspected.emit({
			"key": "ancient_shrine",
			"name": "Ancient Shrine",
			"amount": -1,
			"max_amount": -1,
			"summary": "Contested landmark — nearby units trickle Faith Points; assign citizens to Pray for rapid FP.",
		})
		queue_redraw()
		return true
	for r_var in ancient_ruins:
		if is_instance_valid(r_var) and r_var is Node2D and (r_var as Node2D).visible:
			var rn: Node2D = r_var
			if rn.global_position.distance_to(world_pos) <= 22.0:
				inspected_resource_cell = rn.get("origin_cell")
				resource_inspected.emit({
					"key": "ancient_ruin",
					"name": str(rn.call("get_display_name")),
					"amount": -1,
					"max_amount": -1,
					"summary": str(rn.call("get_summary_text")),
				})
				queue_redraw()
				return true
	for a_var in wild_animals:
		if is_instance_valid(a_var) and a_var is Node2D and (a_var as Node2D).visible:
			var an: Node2D = a_var
			if an.global_position.distance_to(world_pos) <= 18.0:
				inspected_resource_cell = world_map.world_to_cell(an.global_position)
				resource_inspected.emit({
					"key": "food",
					"name": str(an.call("get_display_name")),
					"amount": int(an.get("food_reward")),
					"max_amount": int(an.get("food_reward")),
					"summary": "Territorial wildlife guarding the wilderness — hunt with selected units for +%d Food!" % int(an.get("food_reward")),
				})
				queue_redraw()
				return true
	if world_map != null:
		var cell: Vector2i = world_map.find_closest_resource_near_world(world_pos, 14.0)
		if cell.x >= 0 and world_map.resources.has(cell):
			var r: Dictionary = world_map.resources[cell]
			var rk: String = str(r["key"])
			inspected_resource_cell = cell
			resource_inspected.emit(_describe_resource(rk, int(r["amount"]), int(r["max_amount"])))
			queue_redraw()
			return true
	clear_inspected_resource()
	return false


func _describe_resource(key: String, amount: int, max_amount: int) -> Dictionary:
	match key:
		"food":
			return { "key": key, "name": "Berry Bush", "amount": amount, "max_amount": max_amount, "summary": "Foraged for Food to sustain citizens and grow population." }
		"wood":
			return { "key": key, "name": "Forest Tree", "amount": amount, "max_amount": max_amount, "summary": "Chopped for Wood to construct buildings; dense trees also provide ambush cover." }
		"stone":
			return { "key": key, "name": "Stone Outcrop", "amount": amount, "max_amount": max_amount, "summary": "Quarried for Stone to build sturdy walls, towers, and advanced structures." }
		"ore":
			return { "key": key, "name": "Ore Vein", "amount": amount, "max_amount": max_amount, "summary": "Mined for Ore (moderately heavy cargo) for Industrial, Modern & Futuristic tech." }
		"oil":
			return { "key": key, "name": "Oil Seep", "amount": amount, "max_amount": max_amount, "summary": "Volatile fuel — very heavy cargo that explodes in an AoE if the carrier dies!" }
		"mana":
			return { "key": key, "name": "Mana Crystal", "amount": amount, "max_amount": max_amount, "summary": "Radiant arcane crystal — slows carriers with a violet trail; boosts nearby Magic Academies & Obelisks." }
		"devotion":
			return { "key": key, "name": "Sacred Grove", "amount": amount, "max_amount": max_amount, "summary": "Hallowed ground — doubles Faith output of nearby Shrines, Churches & Temples." }
		_:
			return { "key": key, "name": key.capitalize(), "amount": amount, "max_amount": max_amount, "summary": "Natural island resource." }


func select_building(b: Node2D) -> void:
	if is_instance_valid(selected_building) and selected_building.has_method("set_selected"):
		selected_building.call("set_selected", false)
	selected_building = b if is_instance_valid(b) else null
	if selected_building != null and selected_building.has_method("set_selected"):
		selected_building.call("set_selected", true)
	building_selected.emit(selected_building)


func _find_ancient_shrine_at_world(world_pos: Vector2) -> Node2D:
	for s_var in ancient_shrines:
		if is_instance_valid(s_var) and s_var is Node2D:
			var s: Node2D = s_var
			if s.global_position.distance_to(world_pos) <= 28.0:
				return s
	return null


func _find_selectable_friendly_building(world_pos: Vector2) -> Node2D:
	if world_map == null or player_civ == null:
		return null
	var cell: Vector2i = world_map.world_to_cell(world_pos)
	var b: Node2D = world_map.get_building_at_cell(cell)
	if is_instance_valid(b) and b.get("civ") == player_civ and bool(b.get("is_constructed")):
		var b_id: String = str(b.get("building_id"))
		var has_upgrade: bool = b.has_method("get_upgrade_target_id") and not str(b.call("get_upgrade_target_id")).is_empty()
		if b_id == "training_grounds" or b_id == "barracks" or b_id == "mech_bay" or b_id == "town_hall" or b_id == "shed_house" or has_upgrade:
			return b
	return null


func release_selected_to_auto() -> void:
	_prune_invalid_selection()
	for c in selected_citizens:
		c.release_to_auto()
	selection_changed.emit(selected_citizens)


func set_box_select_mode(enabled: bool) -> void:
	box_select_mode = enabled
	box_mode_changed.emit(box_select_mode)


func center_on_town() -> void:
	if camera != null and player_civ != null:
		camera.position = player_civ.get_drop_off_world_pos()
		_pan_velocity = Vector2.ZERO
		_clamp_camera()


func _select_in_world_rect(rect: Rect2) -> void:
	if player_civ == null:
		return
	var found: Array = []
	for c in player_civ.citizens:
		if is_instance_valid(c) and rect.has_point(c.global_position):
			found.append(c)
	set_selected_citizens(found)


func _find_citizen_at_world(world_pos: Vector2, radius: float) -> Citizen:
	if player_civ == null:
		return null
	var best: Citizen = null
	var best_d: float = radius
	for c in player_civ.citizens:
		if not is_instance_valid(c):
			continue
		var visual_center: Vector2 = c.global_position + Vector2(0.0, -5.0)
		var d: float = minf(c.global_position.distance_to(world_pos), visual_center.distance_to(world_pos))
		if d <= best_d:
			best_d = d
			best = c
	return best


func _find_nearest_idle_worker(world_pos: Vector2) -> Citizen:
	if player_civ == null:
		return null
	var best: Citizen = null
	var best_d: float = INF
	for c_var in player_civ.citizens:
		if not is_instance_valid(c_var):
			continue
		var c: Citizen = c_var
		if c.role != "worker" or c.is_manual():
			continue
		var d: float = c.global_position.distance_to(world_pos)
		if d < best_d:
			best_d = d
			best = c
	return best


func _find_enemy_at_world(world_pos: Vector2, radius: float) -> Node2D:
	var best: Node2D = null
	var best_d: float = radius
	for civ_var in all_civs:
		var other: Civilization = civ_var
		if other == null or other == player_civ:
			continue
		for c_var in other.citizens:
			if is_instance_valid(c_var) and c_var is Node2D:
				var cn: Node2D = c_var
				var d: float = cn.global_position.distance_to(world_pos)
				if d <= best_d:
					best_d = d
					best = cn
	for a_var in wild_animals:
		if is_instance_valid(a_var) and a_var is Node2D and (a_var as Node2D).visible:
			var an: Node2D = a_var
			var d: float = an.global_position.distance_to(world_pos)
			if d <= best_d:
				best_d = d
				best = an
	if best != null:
		return best
	var cell: Vector2i = world_map.world_to_cell(world_pos)
	var b: Node2D = world_map.get_building_at_cell(cell)
	if b != null and b.get("civ") != player_civ:
		return b
	return null


func _find_friendly_buildable_at_world(world_pos: Vector2) -> Node2D:
	var cell: Vector2i = world_map.world_to_cell(world_pos)
	var b: Node2D = world_map.get_building_at_cell(cell)
	if b != null and b.get("civ") == player_civ:
		if (not bool(b.get("is_constructed"))) or (float(b.get("hp")) < float(b.get("max_hp"))):
			return b
	return null


func _find_friendly_channelable_at_world(world_pos: Vector2) -> Node2D:
	var cell: Vector2i = world_map.world_to_cell(world_pos)
	var b: Node2D = world_map.get_building_at_cell(cell)
	if b != null and b.get("civ") == player_civ and bool(b.get("is_constructed")):
		if not str(b.get("channel_currency")).is_empty():
			return b
	return null


func _find_formation_cells(center: Vector2i, count: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if world_map.is_walkable(center):
		result.append(center)
	var radius: int = 1
	while result.size() < count and radius <= 12:
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if abs(dx) != radius and abs(dy) != radius:
					continue
				var c := center + Vector2i(dx, dy)
				if world_map.is_walkable(c):
					result.append(c)
					if result.size() >= count:
						return result
		radius += 1
	if result.is_empty():
		result.append(center)
	return result


func _zoom_around_screen_point(screen_pos: Vector2, factor: float) -> void:
	var before_world: Vector2 = _screen_to_world(screen_pos)
	var new_z: float = clampf(camera.zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	camera.zoom = Vector2(new_z, new_z)
	var after_world: Vector2 = _screen_to_world(screen_pos)
	camera.position += before_world - after_world
	_clamp_camera()


func _clamp_camera() -> void:
	if camera == null or world_map == null:
		return
	var bounds: Rect2 = world_map.get_map_pixel_rect()
	camera.position.x = clampf(camera.position.x, bounds.position.x + 64.0, bounds.end.x - 64.0)
	camera.position.y = clampf(camera.position.y, bounds.position.y + 64.0, bounds.end.y - 64.0)


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen_pos


func _make_rect(a: Vector2, b: Vector2) -> Rect2:
	var top_left := Vector2(minf(a.x, b.x), minf(a.y, b.y))
	var sz := Vector2(absf(a.x - b.x), absf(a.y - b.y))
	return Rect2(top_left, sz)


func _spawn_command_ring(world_pos: Vector2, color: Color) -> void:
	_command_rings.append({
		"pos": world_pos,
		"color": color,
		"age": 0.0,
		"duration": 0.45,
	})
	queue_redraw()


func _prune_invalid_selection() -> void:
	var idx: int = selected_citizens.size() - 1
	while idx >= 0:
		if not is_instance_valid(selected_citizens[idx]):
			selected_citizens.remove_at(idx)
		idx -= 1


func _draw() -> void:
	# Targeted Spell / Miracle AoE reticle
	if not active_spell_id.is_empty():
		var sdef: Dictionary = MiracleCatalog.get_def(active_spell_id.substr(8)) if active_spell_id.begins_with("miracle:") else SpellCatalog.get_def(active_spell_id)
		var rad: float = maxf(16.0, float(sdef.get("radius", 40.0)))
		var scol: Color = sdef.get("color", Color("ffdf73"))
		draw_circle(spell_target_world, rad, Color(scol.r, scol.g, scol.b, 0.22))
		draw_arc(spell_target_world, rad, 0.0, TAU, 28, scol, 2.0)
		draw_line(spell_target_world - Vector2(8, 0), spell_target_world + Vector2(8, 0), scol, 1.5)
		draw_line(spell_target_world - Vector2(0, 8), spell_target_world + Vector2(0, 8), scol, 1.5)

	# Building placement snapped ghost preview
	if not placement_building_id.is_empty():
		var def: Dictionary = BuildingCatalog.get_def(placement_building_id)
		var fp: Vector2i = def.get("size", Vector2i(1, 1))
		var top_left := Vector2(float(placement_cell.x * WorldMap.TILE_SIZE), float(placement_cell.y * WorldMap.TILE_SIZE))
		var sz := Vector2(float(fp.x * WorldMap.TILE_SIZE), float(fp.y * WorldMap.TILE_SIZE))
		var fill_col: Color = Color(0.31, 0.82, 0.55, 0.35) if placement_valid else Color(0.82, 0.23, 0.25, 0.40)
		var border_col: Color = Color("4fd1b5") if placement_valid else Color("d13b40")
		draw_rect(Rect2(top_left, sz), fill_col, true)
		draw_rect(Rect2(top_left, sz), border_col, false, 2.0)

	# Highlight inspected resource node
	if inspected_resource_cell.x >= 0 and world_map != null:
		var r_top := Vector2(float(inspected_resource_cell.x * WorldMap.TILE_SIZE), float(inspected_resource_cell.y * WorldMap.TILE_SIZE))
		draw_rect(Rect2(r_top, Vector2(WorldMap.TILE_SIZE, WorldMap.TILE_SIZE)), Color("ffdf73"), false, 1.5)

	# Selection drag rectangle
	if _touch_box_active or _two_finger_box_active or _mouse_box_active:
		var r: Rect2 = _make_rect(_box_start_world, _box_end_world)
		draw_rect(r, Color(0.42, 0.72, 0.79, 0.22), true)
		draw_rect(r, Color("ffdf73"), false, 1.5)

	# Animated target rings for Move / Harvest / Build / Attack orders
	for ring in _command_rings:
		var pos: Vector2 = ring["pos"]
		var col: Color = ring["color"]
		var t: float = clampf(float(ring["age"]) / float(ring["duration"]), 0.0, 1.0)
		var rad: float = lerpf(10.0, 3.0, t)
		var fade_col := Color(col.r, col.g, col.b, 1.0 - t * 0.85)
		draw_rect(Rect2(pos - Vector2(rad, rad), Vector2(rad * 2.0, rad * 2.0)), fade_col, false, 1.5)


func _draw_path_overlay() -> void:
	if _path_overlay == null or selected_citizens.is_empty():
		return

	var outline_col := Color(0.08, 0.06, 0.09, 0.42)

	# Small groups (1-5 units): draw clean grid-aligned individual outlined paths underneath all units
	if selected_citizens.size() <= GROUP_PATH_THRESHOLD:
		for c_var in selected_citizens:
			if not is_instance_valid(c_var):
				continue
			var uc: Citizen = c_var
			if uc.path_index >= uc.current_path.size():
				continue
			var pts := PackedVector2Array()
			var start_g: Vector2 = _snap_to_grid_center(uc.global_position)
			var first_wp: Vector2 = _snap_to_grid_center(uc.current_path[uc.path_index])
			var lead: PackedVector2Array = _build_grid_elbow(start_g, first_wp, absf(first_wp.x - start_g.x) >= absf(first_wp.y - start_g.y))
			for p in lead:
				pts.append(p)
			for i in range(uc.path_index + 1, uc.current_path.size()):
				var wp: Vector2 = _snap_to_grid_center(uc.current_path[i])
				var prev: Vector2 = pts[pts.size() - 1]
				if absf(wp.x - prev.x) >= 1.0 and absf(wp.y - prev.y) >= 1.0:
					pts.append(Vector2(wp.x, prev.y))
				pts.append(wp)
			if pts.size() >= 2:
				var ind_col: Color = Color("ffdf73", 0.55) if uc.control_mode == Citizen.ControlMode.MANUAL else Color("6bb8c9", 0.52)
				_path_overlay.draw_polyline(pts, outline_col, 3.0, false)
				_path_overlay.draw_polyline(pts, ind_col, 1.5, false)
				var ind_dest: Vector2 = pts[pts.size() - 1]
				_path_overlay.draw_rect(Rect2(ind_dest - Vector2(2.5, 2.5), Vector2(5.0, 5.0)), outline_col, true)
				_path_overlay.draw_rect(Rect2(ind_dest - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), ind_col, true)
		return

	# Large squads (6+ units): grid-aligned unit feeder lines merge into 1 advancing orthogonal squad trunk line
	if _group_path_pts.size() < 2:
		return

	var total_len: float = _polyline_total_length(_group_path_pts)
	if total_len < 1.0:
		return

	var moving_units: Array[Citizen] = []
	var proj_sum: float = 0.0
	var min_w: float = maxf(0.0, _group_path_progress - 24.0)
	var max_w: float = _group_path_progress + 96.0
	for c_var in selected_citizens:
		if is_instance_valid(c_var):
			var uc: Citizen = c_var
			if uc.control_mode == Citizen.ControlMode.MANUAL and uc.manual_order_type == "move" and uc.state == Citizen.State.MOVING and uc.path_index < uc.current_path.size():
				var u_p: float = _project_point_on_polyline(uc.global_position, _group_path_pts, min_w, max_w)
				moving_units.append(uc)
				proj_sum += u_p

	if moving_units.is_empty():
		_group_path_pts = PackedVector2Array()
		_group_formation_dots = PackedVector2Array()
		_group_path_progress = 0.0
		return

	# Advance progress monotonically within local window so multi-turn paths never jump ahead or wiggle
	var avg_proj: float = proj_sum / float(moving_units.size())
	_group_path_progress = maxf(_group_path_progress, clampf(avg_proj, 0.0, total_len))

	# Once the squad reaches the destination, clear the path cleanly
	if _group_path_progress >= total_len - 12.0:
		_group_path_pts = PackedVector2Array()
		_group_formation_dots = PackedVector2Array()
		_group_path_progress = 0.0
		return

	# Slice exact remaining orthogonal trunk starting just ahead of the squad (never snaps off-axis!)
	var merge_dist: float = minf(_group_path_progress + 14.0, total_len)
	var trunk: PackedVector2Array = _slice_polyline_from(_group_path_pts, merge_dist)
	if trunk.size() < 2:
		return

	# Crisp outlined orthogonal squad trunk line from squad front to final destination
	var path_col := Color("ffdf73", 0.58)
	_path_overlay.draw_polyline(trunk, outline_col, 4.0, false)
	_path_overlay.draw_polyline(trunk, path_col, 2.0, false)

	# Subtle destination formation pips
	var pip_col := Color("ffdf73", 0.30)
	for dot in _group_formation_dots:
		_path_overlay.draw_rect(Rect2(dot - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), pip_col, true)

	# Crisp destination marker at the end of the squad path
	var dest: Vector2 = _group_path_pts[_group_path_pts.size() - 1]
	_path_overlay.draw_rect(Rect2(dest - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color(0.08, 0.06, 0.09, 0.55), true)
	_path_overlay.draw_rect(Rect2(dest - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color("ffdf73", 0.72), true)


func _orthogonalize_polyline(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.is_empty():
		return out
	out.append(_snap_to_grid_center(pts[0]))
	for i in range(1, pts.size()):
		var next_p: Vector2 = _snap_to_grid_center(pts[i])
		var prev_p: Vector2 = out[out.size() - 1]
		if prev_p.distance_squared_to(next_p) < 1.0:
			continue
		if absf(next_p.x - prev_p.x) >= 1.0 and absf(next_p.y - prev_p.y) >= 1.0:
			out.append(Vector2(next_p.x, prev_p.y))
		out.append(next_p)
	return out


func _snap_to_grid_center(pos: Vector2) -> Vector2:
	var ts: float = float(WorldMap.TILE_SIZE)
	return Vector2(floorf(pos.x / ts) * ts + ts * 0.5, floorf(pos.y / ts) * ts + ts * 0.5)


func _build_grid_elbow(from_pos: Vector2, to_pos: Vector2, horiz_first: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(from_pos)
	if absf(from_pos.x - to_pos.x) >= 1.0 and absf(from_pos.y - to_pos.y) >= 1.0:
		if horiz_first:
			out.append(Vector2(to_pos.x, from_pos.y))
		else:
			out.append(Vector2(from_pos.x, to_pos.y))
	out.append(to_pos)
	return out


func _polyline_total_length(pts: PackedVector2Array) -> float:
	var total: float = 0.0
	for i in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	return total


func _project_point_on_polyline(pt: Vector2, pts: PackedVector2Array, min_along: float = 0.0, max_along: float = INF) -> float:
	var best_d_sq: float = INF
	var best_along: float = min_along
	var accum: float = 0.0
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ab: Vector2 = b - a
		var len_sq: float = ab.length_squared()
		var seg_len: float = sqrt(len_sq)
		var seg_end: float = accum + seg_len
		if seg_end >= min_along and accum <= max_along:
			var t_min: float = clampf((min_along - accum) / maxf(0.0001, seg_len), 0.0, 1.0)
			var t_max: float = clampf((max_along - accum) / maxf(0.0001, seg_len), 0.0, 1.0) if max_along < INF else 1.0
			var t: float = clampf((pt - a).dot(ab) / len_sq, t_min, t_max) if len_sq > 0.0001 else t_min
			var proj: Vector2 = a + ab * t
			var d_sq: float = pt.distance_squared_to(proj)
			if d_sq < best_d_sq:
				best_d_sq = d_sq
				best_along = accum + seg_len * t
		accum = seg_end
	return best_along


func _sample_polyline_at(pts: PackedVector2Array, dist_along: float) -> Vector2:
	if pts.is_empty():
		return Vector2.ZERO
	if pts.size() == 1 or dist_along <= 0.0:
		return pts[0]
	var accum: float = 0.0
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg_len: float = a.distance_to(b)
		if accum + seg_len >= dist_along:
			var t: float = clampf((dist_along - accum) / maxf(0.0001, seg_len), 0.0, 1.0)
			return a.lerp(b, t)
		accum += seg_len
	return pts[pts.size() - 1]


func _slice_polyline_from(pts: PackedVector2Array, start_dist: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.size() < 2:
		return pts
	var accum: float = 0.0
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg_len: float = a.distance_to(b)
		if accum + seg_len >= start_dist:
			var local_t: float = clampf((start_dist - accum) / maxf(0.0001, seg_len), 0.0, 1.0)
			out.append(a.lerp(b, local_t))
			for j in range(i + 1, pts.size()):
				out.append(pts[j])
			return out
		accum += seg_len
	out.append(pts[pts.size() - 1])
	return out
