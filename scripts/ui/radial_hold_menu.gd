class_name RadialHoldMenu
extends Control

## Contextual press-and-hold radial menu for touchscreen & desktop.
## Opens on short hold (~0.32s), highlights the slice under the dragged finger,
## executes the chosen action on release, and closes immediately.

signal action_selected(action_id: String, world_pos: Vector2)

const RING_RADIUS: float = 64.0
const DEADZONE_RADIUS: float = 20.0

var is_open: bool = false
var center_screen: Vector2 = Vector2.ZERO
var target_world: Vector2 = Vector2.ZERO
var slices: Array[Dictionary] = [] # [{ "id": String, "label": String, "color": Color }]
var hovered_index: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func open_menu(screen_pos: Vector2, world_pos: Vector2, p_slices: Array[Dictionary]) -> void:
	if p_slices.is_empty():
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var pad: float = RING_RADIUS + 34.0
	center_screen = Vector2(
		clampf(screen_pos.x, pad, maxf(pad, vp.x - pad)),
		clampf(screen_pos.y, pad, maxf(pad, vp.y - pad))
	)
	target_world = world_pos
	slices = p_slices
	hovered_index = -1
	is_open = true
	visible = true
	queue_redraw()


func update_pointer(screen_pos: Vector2) -> void:
	if not is_open or slices.is_empty():
		return
	var delta: Vector2 = screen_pos - center_screen
	if delta.length() < DEADZONE_RADIUS:
		hovered_index = -1
		queue_redraw()
		return
	# Map angle so index 0 is Top (-PI/2), going clockwise
	var angle: float = atan2(delta.y, delta.x) + PI * 0.5
	if angle < 0.0:
		angle += TAU
	var step: float = TAU / float(slices.size())
	hovered_index = int(floorf(fmod(angle + step * 0.5, TAU) / step)) % slices.size()
	queue_redraw()


func release_and_execute(screen_pos: Vector2) -> String:
	if not is_open:
		return ""
	update_pointer(screen_pos)
	var chosen_id: String = ""
	if hovered_index >= 0 and hovered_index < slices.size():
		chosen_id = str(slices[hovered_index]["id"])
	close_menu()
	if not chosen_id.is_empty() and chosen_id != "cancel":
		action_selected.emit(chosen_id, target_world)
	return chosen_id


func close_menu() -> void:
	is_open = false
	visible = false
	hovered_index = -1
	queue_redraw()


func _draw() -> void:
	if not is_open or slices.is_empty():
		return

	# Subtle dark backdrop ring
	draw_circle(center_screen, RING_RADIUS + 24.0, Color(0.08, 0.10, 0.14, 0.80))
	draw_arc(center_screen, RING_RADIUS + 24.0, 0.0, TAU, 32, Color("576069"), 2.0)
	draw_circle(center_screen, DEADZONE_RADIUS, Color(0.11, 0.15, 0.20, 0.92))
	draw_arc(center_screen, DEADZONE_RADIUS, 0.0, TAU, 16, Color("ffdf73"), 1.5)

	var font: Font = ThemeDB.fallback_font
	var step: float = TAU / float(slices.size())
	for i in range(slices.size()):
		var sl: Dictionary = slices[i]
		var ang: float = -PI * 0.5 + float(i) * step
		var pos: Vector2 = center_screen + Vector2(cos(ang), sin(ang)) * RING_RADIUS
		var is_hov: bool = (i == hovered_index)
		var base_col: Color = sl.get("color", Color("284b63"))
		var pill_w: float = 84.0
		var pill_h: float = 30.0
		var r := Rect2(pos - Vector2(pill_w * 0.5, pill_h * 0.5), Vector2(pill_w, pill_h))
		draw_rect(r, base_col.lightened(0.22) if is_hov else base_col.darkened(0.15), true)
		draw_rect(r, Color("ffdf73") if is_hov else Color("c2c7cc"), false, 2.0 if is_hov else 1.0)
		if font != null:
			var lbl: String = str(sl.get("label", ""))
			draw_string(font, pos + Vector2(-pill_w * 0.42, 4.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, pill_w * 0.84, 12, Color("f2efe9"))
