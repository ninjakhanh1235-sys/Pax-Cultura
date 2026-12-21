class_name FogOfWarLayer
extends Node2D

## Lightweight Fog of War (Unexplored -> permanently Visible once uncovered)
## backed by a single 128x128 ImageTexture updated at 4 Hz for 60 FPS mobile performance.
## Supports High Ground (+30% sight radius), Orbital Networks full-map vision,
## and Forest Cover ambush concealment (requires close 3-tile reveal).

enum VisState {
	UNEXPLORED = 0,
	EXPLORED = 1,
	VISIBLE = 2,
}

const COLOR_UNEXPLORED := Color(0.05, 0.06, 0.09, 0.92)
const COLOR_EXPLORED := Color(0.05, 0.06, 0.09, 0.48)
const COLOR_VISIBLE := Color(0.0, 0.0, 0.0, 0.0)
const FOREST_REVEAL_DIST_PX: float = 48.0 # 3 tiles

var world_map: WorldMap
var player_civ: Civilization
var all_civs: Array = []
var ancient_ruins: Array = []
var wild_animals: Array = []

var map_w: int = 128
var map_h: int = 128
var visibility_grid: PackedByteArray = PackedByteArray()

var _fog_img: Image
var _fog_tex: ImageTexture
var _fog_dirty: bool = false
var _full_vision_applied: bool = false
var _refresh_timer: float = 0.0


func _ready() -> void:
	z_index = 40
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(p_world: WorldMap, p_player: Civilization, p_all_civs: Array, p_ruins: Array = [], p_animals: Array = []) -> void:
	world_map = p_world
	player_civ = p_player
	all_civs = p_all_civs
	ancient_ruins = p_ruins
	wild_animals = p_animals
	map_w = world_map.map_width
	map_h = world_map.map_height
	visibility_grid.resize(map_w * map_h)
	visibility_grid.fill(VisState.UNEXPLORED)

	_fog_img = Image.create(map_w, map_h, false, Image.FORMAT_RGBA8)
	_fog_img.fill(COLOR_UNEXPLORED)
	_fog_tex = ImageTexture.create_from_image(_fog_img)
	_fog_dirty = false
	_full_vision_applied = false
	refresh_vision()


func get_visibility(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= map_w or cell.y >= map_h:
		return VisState.UNEXPLORED
	return int(visibility_grid[cell.y * map_w + cell.x])


func _process(delta: float) -> void:
	if world_map == null or player_civ == null:
		return
	_refresh_timer += delta
	if _refresh_timer >= 0.25:
		_refresh_timer = 0.0
		refresh_vision()


func refresh_vision() -> void:
	if world_map == null or player_civ == null or _fog_img == null:
		return

	var full_vision: bool = player_civ.has_tech("orbital_networks")

	# 1. Permanent vision: uncovered tiles stay VISIBLE even after units leave.
	# Orbital Networks reveals the entire map immediately (once, without looping every tick!).
	if full_vision and not _full_vision_applied:
		_full_vision_applied = true
		visibility_grid.fill(VisState.VISIBLE)
		_fog_img.fill(COLOR_VISIBLE)
		_fog_dirty = true

	# 2. Reveal sight circles around friendly citizens & buildings (only mutates newly uncovered pixels!)
	if not full_vision:
		for c_var in player_civ.citizens:
			if is_instance_valid(c_var) and c_var is Node2D:
				var c: Node2D = c_var
				var cell: Vector2i = world_map.world_to_cell(c.global_position)
				var r_role: String = str(c.get("role"))
				var base_r: float = 7.0
				if r_role == "scout":
					base_r = 10.5 * (1.30 if player_civ.has_tech("cartography") else 1.0)
				elif r_role == "torchbearer":
					base_r = 9.5
				elif r_role == "dog":
					base_r = 8.5
				if world_map.is_high_ground(cell):
					base_r *= 1.30
				_reveal_circle(cell, roundi(base_r))

		for b_var in player_civ.buildings:
			if is_instance_valid(b_var) and b_var is Node2D:
				var b: Node2D = b_var
				var b_id: String = str(b.get("building_id"))
				var cell: Vector2i = world_map.world_to_cell(b.global_position)
				var base_r: float = 10.0 if (b_id == "town_hall" or b_id == "watchtower" or b_id == "castle_keep") else 6.5
				if world_map.is_high_ground(cell):
					base_r *= 1.30
				_reveal_circle(cell, roundi(base_r))

	# 3. Upload fog ImageTexture ONLY when at least one new tile was uncovered
	if _fog_dirty:
		_fog_dirty = false
		_fog_tex.update(_fog_img)
		queue_redraw()

	# 4. Apply visibility masking to enemy units (visible in discovered territory; stealthed scouts require close reveal) & buildings
	for civ_var in all_civs:
		var other: Civilization = civ_var
		if other == null or other == player_civ:
			continue
		for u_var in other.citizens:
			if is_instance_valid(u_var) and u_var is Node2D:
				var u: Node2D = u_var
				var u_cell: Vector2i = world_map.world_to_cell(u.global_position)
				var vis: bool = (get_visibility(u_cell) != VisState.UNEXPLORED)
				var is_stealth_u: bool = u.has_method("is_stealthed") and bool(u.call("is_stealthed"))
				if vis and not full_vision and is_stealth_u:
					vis = _has_player_unit_near(u.global_position, FOREST_REVEAL_DIST_PX)
				u.visible = vis
				if vis and not player_civ.had_first_contact:
					player_civ.had_first_contact = true
					player_civ.record_story_eureka("first_contact", null)
		for b_var in other.buildings:
			if is_instance_valid(b_var) and b_var is Node2D:
				var b: Node2D = b_var
				var b_cell: Vector2i = world_map.world_to_cell(b.global_position)
				var st: int = get_visibility(b_cell)
				b.visible = (st != VisState.UNEXPLORED)
				if b.visible and not player_civ.had_first_contact:
					player_civ.had_first_contact = true
					player_civ.record_story_eureka("first_contact", null)

	for r_var in ancient_ruins:
		if is_instance_valid(r_var) and r_var is Node2D:
			var r_node: Node2D = r_var
			var r_cell: Vector2i = world_map.world_to_cell(r_node.global_position)
			r_node.visible = (get_visibility(r_cell) != VisState.UNEXPLORED)

	for a_var in wild_animals:
		if is_instance_valid(a_var) and a_var is Node2D:
			var a_node: Node2D = a_var
			var a_cell: Vector2i = world_map.world_to_cell(a_node.global_position)
			a_node.visible = (get_visibility(a_cell) != VisState.UNEXPLORED)


func _reveal_circle(center: Vector2i, radius: int) -> void:
	var r2: int = radius * radius
	var y0: int = maxi(0, center.y - radius)
	var y1: int = mini(map_h - 1, center.y + radius)
	var x0: int = maxi(0, center.x - radius)
	var x1: int = mini(map_w - 1, center.x + radius)
	for y in range(y0, y1 + 1):
		var dy: int = y - center.y
		var row_off: int = y * map_w
		for x in range(x0, x1 + 1):
			var dx: int = x - center.x
			if dx * dx + dy * dy <= r2:
				var idx: int = row_off + x
				if visibility_grid[idx] != VisState.VISIBLE:
					visibility_grid[idx] = VisState.VISIBLE
					_fog_img.set_pixel(x, y, COLOR_VISIBLE)
					_fog_dirty = true


func _has_player_unit_near(world_pos: Vector2, max_dist: float) -> bool:
	var max_d2: float = max_dist * max_dist
	var anti_stealth_d2: float = (max_dist * 2.0) * (max_dist * 2.0)
	for c_var in player_civ.citizens:
		if is_instance_valid(c_var) and c_var is Node2D:
			var r_role: String = str(c_var.get("role"))
			var thresh2: float = anti_stealth_d2 if (r_role == "torchbearer" or r_role == "dog") else max_d2
			if (c_var as Node2D).global_position.distance_squared_to(world_pos) <= thresh2:
				return true
	return false


func _draw() -> void:
	if _fog_tex == null or world_map == null:
		return
	var map_rect: Rect2 = world_map.get_map_pixel_rect()
	draw_texture_rect(_fog_tex, map_rect, false)
