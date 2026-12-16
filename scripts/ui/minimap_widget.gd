class_name MinimapWidget
extends Control

## Interactive tap-and-drag pixel minimap.
## Bakes static 128x128 terrain once per island generation into an ImageTexture,
## overlays faction buildings/units + camera viewport rect at 5 Hz, and stays live during pause.

signal minimap_jumped(world_pos: Vector2)

const TERRAIN_COLORS: Array[Color] = [
	Color("1b2632"), # DEEP_WATER
	Color("3c7899"), # SHALLOW_WATER
	Color("e8d29c"), # SAND
	Color("6da34d"), # GRASS
	Color("3e7343"), # FERTILE_SOIL
	Color("576069"), # MOUNTAIN
	Color("9ab858"), # HIGH_GROUND
	Color("523324"), # MUD
]

var world_map: WorldMap
var camera: Camera2D
var all_civs: Array = []
var terrain_texture: Texture2D = null

var _redraw_timer: float = 0.0
var _dragging: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(132, 132)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind_world(p_world: WorldMap, p_camera: Camera2D, p_all_civs: Array) -> void:
	world_map = p_world
	camera = p_camera
	all_civs = p_all_civs
	bake_terrain(world_map)


func bake_terrain(p_world: WorldMap) -> void:
	if p_world == null:
		return
	world_map = p_world
	var w: int = world_map.map_width
	var h: int = world_map.map_height
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var t: int = world_map.get_terrain(Vector2i(x, y))
			var col: Color = TERRAIN_COLORS[clampi(t, 0, TERRAIN_COLORS.size() - 1)]
			img.set_pixel(x, y, col)

	# Highlight rare Leyline Crystals & Sacred Groves on the baked map
	for cell_var in world_map.resources.keys():
		var c: Vector2i = cell_var
		var info: Dictionary = world_map.resources[c]
		var k: String = str(info["key"])
		if k == "mana":
			img.set_pixel(c.x, c.y, Color("e68cf7"))
		elif k == "devotion":
			img.set_pixel(c.x, c.y, Color("ffdf73"))

	terrain_texture = ImageTexture.create_from_image(img)
	queue_redraw()


func jump_to_normalized(uv: Vector2) -> void:
	if world_map == null:
		return
	var clamped_uv := Vector2(clampf(uv.x, 0.0, 1.0), clampf(uv.y, 0.0, 1.0))
	var map_rect: Rect2 = world_map.get_map_pixel_rect()
	var world_pos := Vector2(clamped_uv.x * map_rect.size.x, clamped_uv.y * map_rect.size.y)
	minimap_jumped.emit(world_pos)
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or world_map == null:
		return
	_redraw_timer += delta
	if _redraw_timer >= 0.20:
		_redraw_timer = 0.0
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and event.device == -1:
		return
	if event is InputEventScreenTouch:
		var ev_t: InputEventScreenTouch = event
		_dragging = ev_t.pressed
		if ev_t.pressed:
			_emit_from_local_pos(ev_t.position)
			accept_event()
	elif event is InputEventScreenDrag:
		var ev_d: InputEventScreenDrag = event
		_emit_from_local_pos(ev_d.position)
		accept_event()
	elif event is InputEventMouseButton:
		var ev_mb: InputEventMouseButton = event
		if ev_mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = ev_mb.pressed
			if ev_mb.pressed:
				_emit_from_local_pos(ev_mb.position)
				accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var ev_mm: InputEventMouseMotion = event
		_emit_from_local_pos(ev_mm.position)
		accept_event()


func _emit_from_local_pos(local_pos: Vector2) -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	jump_to_normalized(Vector2(local_pos.x / size.x, local_pos.y / size.y))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("141013"), true)
	if terrain_texture != null:
		draw_texture_rect(terrain_texture, Rect2(Vector2.ZERO, size), false)

	if world_map == null:
		return
	var map_px: Vector2 = world_map.get_map_pixel_rect().size
	if map_px.x <= 1.0 or map_px.y <= 1.0:
		return
	var sx: float = size.x / map_px.x
	var sy: float = size.y / map_px.y

	# Draw faction buildings & citizens
	for civ_var in all_civs:
		var civ: Civilization = civ_var
		if civ == null:
			continue
		var col: Color = civ.banner_color.lightened(0.18)
		for b_var in civ.buildings:
			if is_instance_valid(b_var):
				var b: Node2D = b_var
				var p := Vector2(b.global_position.x * sx, b.global_position.y * sy)
				var b_sz: float = 4.0 if str(b.get("building_id")) == "town_hall" else 2.5
				draw_rect(Rect2(p - Vector2(b_sz * 0.5, b_sz * 0.5), Vector2(b_sz, b_sz)), col, true)
		for c_var in civ.citizens:
			if is_instance_valid(c_var):
				var c: Node2D = c_var
				var p := Vector2(c.global_position.x * sx, c.global_position.y * sy)
				draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color("f2efe9") if civ.civ_id == "player" else col, true)

	# Draw current Camera2D viewport rectangle
	if camera != null:
		var vp_sz: Vector2 = get_viewport().get_visible_rect().size / maxf(0.1, camera.zoom.x)
		var top_left: Vector2 = (camera.position - vp_sz * 0.5)
		var r := Rect2(top_left.x * sx, top_left.y * sy, vp_sz.x * sx, vp_sz.y * sy)
		draw_rect(r, Color("f2efe9"), false, 1.0)

	# Crisp pixel border
	draw_rect(Rect2(Vector2.ZERO, size), Color("576069"), false, 2.0)
