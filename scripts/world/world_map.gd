class_name WorldMap
extends Node2D

## Procedural 128x128 pixel-art island built on TileMapLayers, a low-node ResourceCell
## dictionary, and Godot 4's AStarGrid2D for O(1) dynamic obstacle updates.

signal resource_depleted(cell: Vector2i, resource_key: String)

const TILE_SIZE: int = 16
const TERRAIN_BLEND_SHADER: Shader = preload("res://assets/shaders/terrain_blend.gdshader")

enum TerrainType {
	DEEP_WATER = 0,
	SHALLOW_WATER = 1,
	SAND = 2,
	GRASS = 3,
	FERTILE_SOIL = 4,
	MOUNTAIN = 5,
	HIGH_GROUND = 6,
	MUD = 7,
}

enum ResourceTile {
	TREE = 0,
	BERRY = 1,
	STONE = 2,
	ORE = 3,
	LEYLINE = 4,
	SACRED_GROVE = 5,
	OIL = 6,
}

@export var map_width: int = 128
@export var map_height: int = 128

var terrain_layer: TileMapLayer
var terrain_sprite: Sprite2D
var _terrain_data_tex: ImageTexture
var resource_layer: TileMapLayer
var entity_layer: Node2D

var astar: AStarGrid2D
var terrain_grid: PackedByteArray = PackedByteArray()
## Dictionary[Vector2i, Dictionary]: { "key": String, "tile_id": int, "amount": int, "max_amount": int }
var resources: Dictionary = {}
## Dictionary[Vector2i, Node2D]: footprints of placed buildings
var occupied_cells: Dictionary = {}
## Dictionary[Vector2i, Node2D]: O(1) tile occupancy map preventing units from stacking on the same tile
var unit_cells: Dictionary = {}
## Lightweight reference to active WildAnimal nodes (avoids per-unit get_nodes_in_group allocations)
var wild_animals_ref: Array = []
var current_seed: int = 0

var _regrowth_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_ensure_layers()


func _process(delta: float) -> void:
	_regrowth_timer += delta
	if _regrowth_timer >= 12.0:
		_regrowth_timer = 0.0
		_tick_berry_regrowth()


func _ensure_layers() -> void:
	if terrain_layer == null:
		terrain_layer = TileMapLayer.new()
		terrain_layer.name = "TerrainLayer"
		terrain_layer.tile_set = PixelAtlasFactory.build_terrain_tileset()
		terrain_layer.visible = false # Rendered seamlessly by terrain_sprite + terrain_blend.gdshader
		add_child(terrain_layer)
	if terrain_sprite == null:
		terrain_sprite = Sprite2D.new()
		terrain_sprite.name = "TerrainBlendSprite"
		terrain_sprite.centered = false
		terrain_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		terrain_sprite.z_index = -5
		var mat := ShaderMaterial.new()
		mat.shader = TERRAIN_BLEND_SHADER
		mat.set_shader_parameter("map_size", Vector2(float(map_width), float(map_height)))
		mat.set_shader_parameter("tile_size", float(TILE_SIZE))
		terrain_sprite.material = mat
		add_child(terrain_sprite)
	if resource_layer == null:
		resource_layer = TileMapLayer.new()
		resource_layer.name = "ResourceLayer"
		resource_layer.tile_set = PixelAtlasFactory.build_resource_tileset()
		add_child(resource_layer)
	if entity_layer == null:
		entity_layer = Node2D.new()
		entity_layer.name = "EntityLayer"
		entity_layer.y_sort_enabled = true
		add_child(entity_layer)


func generate_world(seed_val: int) -> void:
	_ensure_layers()
	current_seed = seed_val
	_rng.seed = seed_val

	terrain_layer.clear()
	resource_layer.clear()
	resources.clear()
	occupied_cells.clear()
	unit_cells.clear()

	terrain_grid = PackedByteArray()
	terrain_grid.resize(map_width * map_height)

	var elev_noise := FastNoiseLite.new()
	elev_noise.seed = seed_val
	elev_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	elev_noise.frequency = 0.028
	elev_noise.fractal_octaves = 4

	var moist_noise := FastNoiseLite.new()
	moist_noise.seed = seed_val + 7919
	moist_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	moist_noise.frequency = 0.045
	moist_noise.fractal_octaves = 3

	var res_noise := FastNoiseLite.new()
	res_noise.seed = seed_val + 15485
	res_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	res_noise.frequency = 0.11

	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, map_width, map_height)
	astar.cell_size = Vector2(TILE_SIZE, TILE_SIZE)
	astar.offset = Vector2(float(TILE_SIZE) * 0.5, float(TILE_SIZE) * 0.5)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()

	var center := Vector2(float(map_width) * 0.5, float(map_height) * 0.5)
	var max_radius: float = float(mini(map_width, map_height)) * 0.46

	# Sculpt 3 large, cohesive stone hill formations instead of scattered tiny mountain blobs
	var hill_centers: Array[Dictionary] = []
	var base_angle: float = _rng.randf_range(0.0, TAU)
	for hi in range(3):
		var ang: float = base_angle + float(hi) * (TAU / 3.0) + _rng.randf_range(-0.35, 0.35)
		var dist_h: float = _rng.randf_range(12.0, 26.0)
		var h_pos := center + Vector2(cos(ang), sin(ang)) * dist_h
		hill_centers.append({
			"pos": h_pos,
			"radius": _rng.randf_range(11.0, 15.5),
			"height": _rng.randf_range(0.36, 0.46),
		})

	var terrain_data_img := Image.create(map_width, map_height, false, Image.FORMAT_RGB8)
	var leyline_candidates: Array[Vector2i] = []
	var sacred_candidates: Array[Vector2i] = []

	for y in range(map_height):
		for x in range(map_width):
			var cell := Vector2i(x, y)
			var pos_f := Vector2(float(x), float(y))
			var d_norm: float = pos_f.distance_to(center) / max_radius
			var falloff: float = clampf(1.0 - pow(d_norm, 2.2), -0.6, 1.0)
			var raw_e: float = (elev_noise.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			# Keep base island elevation smooth below 0.72 so mountains form ONLY on our sculpted large hills
			var elev: float = raw_e * 0.42 + falloff * 0.48
			for h_spec in hill_centers:
				var hp: Vector2 = h_spec["pos"]
				var hr: float = float(h_spec["radius"])
				var hh: float = float(h_spec["height"])
				var hd: float = pos_f.distance_to(hp) / hr
				if hd < 1.0:
					var dome: float = pow(1.0 - hd * hd, 1.6)
					elev += dome * hh
			var moist: float = (moist_noise.get_noise_2d(float(x), float(y)) + 1.0) * 0.5

			var t: int = TerrainType.DEEP_WATER
			if elev < 0.34:
				t = TerrainType.DEEP_WATER
			elif elev < 0.41:
				t = TerrainType.SHALLOW_WATER
			elif elev < 0.465:
				t = TerrainType.SAND
			elif elev > 0.80:
				t = TerrainType.MOUNTAIN
			elif elev > 0.68:
				t = TerrainType.HIGH_GROUND
			elif moist > 0.72 and elev < 0.53:
				t = TerrainType.MUD
			elif moist > 0.55:
				t = TerrainType.FERTILE_SOIL
			else:
				t = TerrainType.GRASS

			terrain_grid[y * map_width + x] = t
			terrain_layer.set_cell(cell, 0, Vector2i(t, 0))
			terrain_data_img.set_pixel(x, y, Color(float(t) / 7.0, clampf(elev, 0.0, 1.0), clampf(moist, 0.0, 1.0), 1.0))

			if t == TerrainType.DEEP_WATER or t == TerrainType.MOUNTAIN:
				astar.set_point_solid(cell, true)
			elif t == TerrainType.SHALLOW_WATER:
				astar.set_point_weight_scale(cell, 2.2)

			# Populate natural resources on walkable land
			if t == TerrainType.GRASS or t == TerrainType.FERTILE_SOIL:
				var r_val: float = res_noise.get_noise_2d(float(x), float(y))
				if r_val > 0.24 and _rng.randf() < 0.58:
					_place_resource(cell, ResourceTile.TREE, "wood", 25)
				elif t == TerrainType.FERTILE_SOIL and r_val < -0.18 and _rng.randf() < 0.32:
					_place_resource(cell, ResourceTile.BERRY, "food", 20)
				elif elev > 0.72 and _rng.randf() < 0.22:
					if _rng.randf() < 0.35:
						_place_resource(cell, ResourceTile.ORE, "ore", 40)
					else:
						_place_resource(cell, ResourceTile.STONE, "stone", 30)
				elif elev > 0.63 and _rng.randf() < 0.035:
					_place_resource(cell, ResourceTile.STONE, "stone", 30)
				else:
					if elev > 0.60:
						leyline_candidates.append(cell)
					elif t == TerrainType.FERTILE_SOIL:
						sacred_candidates.append(cell)

	# Upload terrain data texture to the seamless pixel-art blend shader
	_terrain_data_tex = ImageTexture.create_from_image(terrain_data_img)
	if terrain_sprite != null:
		terrain_sprite.texture = _terrain_data_tex
		terrain_sprite.scale = Vector2(float(TILE_SIZE), float(TILE_SIZE))
		var smat: ShaderMaterial = terrain_sprite.material as ShaderMaterial
		if smat != null:
			smat.set_shader_parameter("terrain_data_tex", _terrain_data_tex)
			smat.set_shader_parameter("map_size", Vector2(float(map_width), float(map_height)))
			smat.set_shader_parameter("tile_size", float(TILE_SIZE))

	# Place rare Leyline Crystals (Mana), Sacred Groves (Devotion), and contested Oil Seeps
	_place_rare_nodes(leyline_candidates, 8, ResourceTile.LEYLINE, "mana", 50)
	_place_rare_nodes(sacred_candidates, 5, ResourceTile.SACRED_GROVE, "devotion", 50)
	_place_rare_nodes(leyline_candidates, 6, ResourceTile.OIL, "oil", 45)


func _place_rare_nodes(candidates: Array[Vector2i], target_count: int, tile_id: int, key: String, amount: int) -> void:
	if candidates.is_empty():
		return
	var placed: Array[Vector2i] = []
	var attempts: int = 0
	while placed.size() < target_count and attempts < target_count * 25:
		attempts += 1
		var c: Vector2i = candidates[_rng.randi_range(0, candidates.size() - 1)]
		if resources.has(c):
			continue
		var too_close: bool = false
		for p in placed:
			if p.distance_to(c) < 16.0:
				too_close = true
				break
		if not too_close:
			_place_resource(c, tile_id, key, amount)
			placed.append(c)


func _place_resource(cell: Vector2i, tile_id: int, key: String, amount: int) -> void:
	resources[cell] = {
		"key": key,
		"tile_id": tile_id,
		"amount": amount,
		"max_amount": amount,
	}
	resource_layer.set_cell(cell, 0, Vector2i(tile_id, 0))


func clear_resource_cell(cell: Vector2i) -> void:
	if resources.has(cell):
		resources.erase(cell)
	resource_layer.erase_cell(cell)


func flood_cells_to_mud(center_cell: Vector2i, radius_tiles: int = 3) -> int:
	var changed: int = 0
	var img: Image = _terrain_data_tex.get_image() if _terrain_data_tex != null else null
	var r2: int = radius_tiles * radius_tiles
	for dy in range(-radius_tiles, radius_tiles + 1):
		for dx in range(-radius_tiles, radius_tiles + 1):
			if dx * dx + dy * dy > r2:
				continue
			var cell := center_cell + Vector2i(dx, dy)
			if cell.x < 1 or cell.y < 1 or cell.x >= map_width - 1 or cell.y >= map_height - 1:
				continue
			var idx: int = cell.y * map_width + cell.x
			var cur_t: int = int(terrain_grid[idx])
			if cur_t == TerrainType.GRASS or cur_t == TerrainType.FERTILE_SOIL or cur_t == TerrainType.SAND:
				terrain_grid[idx] = TerrainType.MUD
				terrain_layer.set_cell(cell, 0, Vector2i(TerrainType.MUD, 0))
				astar.set_point_weight_scale(cell, 1.8)
				if img != null:
					var old_c: Color = img.get_pixel(cell.x, cell.y)
					img.set_pixel(cell.x, cell.y, Color(float(TerrainType.MUD) / 7.0, old_c.g, 0.95, 1.0))
				changed += 1
	if changed > 0 and img != null and _terrain_data_tex != null:
		_terrain_data_tex.update(img)
	return changed


func find_best_spawn_meadow() -> Vector2i:
	var spawns: Array[Vector2i] = find_multi_civ_spawns(1)
	return spawns[0]


func find_multi_civ_spawns(civ_count: int) -> Array[Vector2i]:
	var candidates: Array[Dictionary] = []
	var center := Vector2(float(map_width) * 0.5, float(map_height) * 0.5)

	for y in range(18, map_height - 18, 2):
		for x in range(18, map_width - 18, 2):
			var c := Vector2i(x, y)
			if not _is_flat_meadow(c, 2):
				continue
			var score: float = 40.0 - Vector2(float(x), float(y)).distance_to(center) * 0.35
			var near_wood: int = 0
			var near_food: int = 0
			var near_stone: int = 0
			for dy in range(-10, 11, 2):
				for dx in range(-10, 11, 2):
					var nc := Vector2i(x + dx, y + dy)
					if resources.has(nc):
						var r_info: Dictionary = resources[nc]
						var k: String = str(r_info["key"])
						if k == "wood": near_wood += 1
						elif k == "food": near_food += 1
						elif k == "stone": near_stone += 1
			score += minf(float(near_wood), 8.0) * 3.0
			score += minf(float(near_food), 6.0) * 4.5
			score += minf(float(near_stone), 4.0) * 2.5
			candidates.append({ "cell": c, "score": score })

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	var chosen: Array[Vector2i] = []
	var min_spacing: float = 34.0
	while chosen.size() < civ_count and min_spacing >= 14.0:
		for item in candidates:
			if chosen.size() >= civ_count:
				break
			var c: Vector2i = item["cell"]
			var ok: bool = true
			for prev in chosen:
				if prev.distance_to(c) < min_spacing:
					ok = false
					break
			if ok:
				chosen.append(c)
		min_spacing -= 6.0

	while chosen.size() < civ_count:
		var fallback := Vector2i(floori(float(map_width) * 0.5), floori(float(map_height) * 0.5))
		chosen.append(find_nearest_walkable(fallback, Vector2.ZERO, 20))

	for home in chosen:
		for dy in range(-1, 3):
			for dx in range(-1, 3):
				clear_resource_cell(home + Vector2i(dx, dy))
		_ensure_starter_resources(home)

	return chosen


func can_place_building(origin_cell: Vector2i, footprint: Vector2i) -> bool:
	for dy in range(footprint.y):
		for dx in range(footprint.x):
			var c := origin_cell + Vector2i(dx, dy)
			if not is_in_bounds(c):
				return false
			if occupied_cells.has(c):
				return false
			var t: int = get_terrain(c)
			if t != TerrainType.GRASS and t != TerrainType.FERTILE_SOIL and t != TerrainType.SAND and t != TerrainType.HIGH_GROUND:
				return false
	return true


func register_building(building: Node2D, origin_cell: Vector2i, footprint: Vector2i, walkable: bool) -> void:
	for dy in range(footprint.y):
		for dx in range(footprint.x):
			var c := origin_cell + Vector2i(dx, dy)
			clear_resource_cell(c)
			occupied_cells[c] = building
			if not walkable:
				set_cell_solid(c, true)


func unregister_building(origin_cell: Vector2i, footprint: Vector2i) -> void:
	for dy in range(footprint.y):
		for dx in range(footprint.x):
			var c := origin_cell + Vector2i(dx, dy)
			occupied_cells.erase(c)
			var t: int = get_terrain(c)
			if t != TerrainType.DEEP_WATER and t != TerrainType.MOUNTAIN:
				set_cell_solid(c, false)


func get_building_at_cell(cell: Vector2i) -> Node2D:
	if occupied_cells.has(cell):
		var b_var: Variant = occupied_cells[cell]
		if is_instance_valid(b_var) and b_var is Node2D:
			return b_var
		occupied_cells.erase(cell)
	return null


func get_unit_at_cell(cell: Vector2i) -> Node2D:
	var u: Variant = unit_cells.get(cell, null)
	if is_instance_valid(u):
		return u
	if unit_cells.has(cell):
		unit_cells.erase(cell)
	return null


func claim_unit_cell(unit: Node2D, cell: Vector2i, prev_cell: Vector2i = Vector2i(-1, -1)) -> bool:
	if prev_cell != cell and unit_cells.get(prev_cell, null) == unit:
		unit_cells.erase(prev_cell)
	var existing: Node2D = get_unit_at_cell(cell)
	if existing == null or existing == unit:
		unit_cells[cell] = unit
		return true
	return false


func release_unit_cell(unit: Node2D, cell: Vector2i) -> void:
	if unit_cells.get(cell, null) == unit:
		unit_cells.erase(cell)


func find_nearest_free_unit_cell(center: Vector2i, unit: Node2D, max_r: int = 6) -> Vector2i:
	if is_in_bounds(center) and is_walkable(center):
		var ex0: Node2D = get_unit_at_cell(center)
		if ex0 == null or ex0 == unit:
			return center
	for r in range(1, max_r + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if abs(dx) != r and abs(dy) != r:
					continue
				var c := center + Vector2i(dx, dy)
				if not is_in_bounds(c) or not is_walkable(c):
					continue
				var ex: Node2D = get_unit_at_cell(c)
				if ex == null or ex == unit:
					return c
	return Vector2i(-1, -1)


func _ensure_starter_resources(home: Vector2i) -> void:
	var needed: Array[Dictionary] = [
		{ "key": "food", "tile_id": ResourceTile.BERRY, "amount": 18, "min_count": 3 },
		{ "key": "wood", "tile_id": ResourceTile.TREE, "amount": 22, "min_count": 4 },
		{ "key": "stone", "tile_id": ResourceTile.STONE, "amount": 24, "min_count": 2 },
	]
	for spec in needed:
		var key: String = str(spec["key"])
		var tile_id: int = int(spec["tile_id"])
		var amount: int = int(spec["amount"])
		var min_c: int = int(spec["min_count"])
		var found: int = 0
		for dy in range(-10, 11):
			for dx in range(-10, 11):
				var nc := home + Vector2i(dx, dy)
				if resources.has(nc):
					var r: Dictionary = resources[nc]
					if str(r["key"]) == key:
						found += 1
		var tries: int = 0
		while found < min_c and tries < 60:
			tries += 1
			var cand := home + Vector2i(_rng.randi_range(-9, 9), _rng.randi_range(-9, 9))
			if cand.distance_to(home) < 4.5 or not is_in_bounds(cand):
				continue
			var t: int = get_terrain(cand)
			if (t == TerrainType.GRASS or t == TerrainType.FERTILE_SOIL) and not resources.has(cand):
				_place_resource(cand, tile_id, key, amount)
				found += 1


func _is_flat_meadow(center: Vector2i, radius: int) -> bool:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var c := center + Vector2i(dx, dy)
			if not is_in_bounds(c):
				return false
			var t: int = get_terrain(c)
			if t != TerrainType.GRASS and t != TerrainType.FERTILE_SOIL:
				return false
	return true


func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < map_width and cell.y < map_height


func spawn_resource_at(cell: Vector2i, tile_id: int) -> bool:
	if not is_in_bounds(cell) or resources.has(cell) or occupied_cells.has(cell):
		return false
	var key: String = "wood"
	var amount: int = 25
	match tile_id:
		ResourceTile.BERRY:
			key = "food"
			amount = 20
		ResourceTile.TREE:
			key = "wood"
			amount = 25
		ResourceTile.STONE:
			key = "stone"
			amount = 30
		ResourceTile.ORE:
			key = "ore"
			amount = 25
		ResourceTile.LEYLINE:
			key = "mana"
			amount = 40
		ResourceTile.SACRED_GROVE:
			key = "devotion"
			amount = 40
		ResourceTile.OIL:
			key = "oil"
			amount = 45
	_place_resource(cell, tile_id, key, amount)
	return true


func get_terrain(cell: Vector2i) -> int:
	if not is_in_bounds(cell):
		return TerrainType.DEEP_WATER
	return int(terrain_grid[cell.y * map_width + cell.x])


func is_high_ground(cell: Vector2i) -> bool:
	return get_terrain(cell) == TerrainType.HIGH_GROUND


func is_rough_terrain(cell: Vector2i) -> bool:
	var t: int = get_terrain(cell)
	return t == TerrainType.MUD or t == TerrainType.SHALLOW_WATER


func get_elevation_tier(cell: Vector2i) -> int:
	var t: int = get_terrain(cell)
	if t == TerrainType.HIGH_GROUND or t == TerrainType.MOUNTAIN:
		return 2
	if t == TerrainType.SHALLOW_WATER or t == TerrainType.MUD or t == TerrainType.DEEP_WATER:
		return 0
	return 1


func is_forest_cover(cell: Vector2i) -> bool:
	if resources.has(cell) and int(resources[cell]["tile_id"]) == ResourceTile.TREE:
		return true
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d in dirs:
		var nc: Vector2i = cell + d
		if resources.has(nc) and int(resources[nc]["tile_id"]) == ResourceTile.TREE:
			return true
	return false


func is_walkable(cell: Vector2i) -> bool:
	if not is_in_bounds(cell) or astar == null:
		return false
	return not astar.is_point_solid(cell)


func set_cell_solid(cell: Vector2i, solid: bool) -> void:
	if is_in_bounds(cell) and astar != null:
		astar.set_point_solid(cell, solid)


func world_to_cell(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / float(TILE_SIZE)), floori(world_pos.y / float(TILE_SIZE)))


func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2((float(cell.x) + 0.5) * float(TILE_SIZE), (float(cell.y) + 0.5) * float(TILE_SIZE))


func get_map_pixel_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(float(map_width * TILE_SIZE), float(map_height * TILE_SIZE)))


func has_resource(cell: Vector2i) -> bool:
	return resources.has(cell)


func get_resource_key(cell: Vector2i) -> String:
	if not resources.has(cell):
		return ""
	var info: Dictionary = resources[cell]
	return str(info["key"])


func find_closest_resource_near_world(world_pos: Vector2, max_dist_px: float = 14.0) -> Vector2i:
	var center_cell: Vector2i = world_to_cell(world_pos)
	if resources.has(center_cell):
		return center_cell
	var best := Vector2i(-1, -1)
	var best_d: float = max_dist_px
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var c := center_cell + Vector2i(dx, dy)
			if resources.has(c):
				var d: float = world_pos.distance_to(cell_to_world(c))
				if d <= best_d:
					best_d = d
					best = c
	return best


func find_nearest_walkable(cell: Vector2i, ref_pos: Vector2 = Vector2.ZERO, max_radius: int = 5) -> Vector2i:
	if is_walkable(cell):
		return cell
	var best := Vector2i(-1, -1)
	var best_d: float = INF
	for r in range(1, max_radius + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if abs(dx) != r and abs(dy) != r:
					continue
				var c := cell + Vector2i(dx, dy)
				if is_walkable(c):
					var d: float = cell_to_world(c).distance_squared_to(ref_pos) if ref_pos != Vector2.ZERO else float(dx * dx + dy * dy)
					if d < best_d:
						best_d = d
						best = c
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


func find_world_path(from_pos: Vector2, goal_cell: Vector2i) -> PackedVector2Array:
	if astar == null:
		return PackedVector2Array()
	var start_cell: Vector2i = find_nearest_walkable(world_to_cell(from_pos), from_pos, 3)
	if start_cell.x < 0:
		return PackedVector2Array()
	var end_cell: Vector2i = find_nearest_walkable(goal_cell, from_pos, 4)
	if end_cell.x < 0:
		return PackedVector2Array()
	if start_cell == end_cell:
		return PackedVector2Array([cell_to_world(end_cell)])
	var raw_pts: PackedVector2Array = astar.get_point_path(start_cell, end_cell)
	if raw_pts.size() <= 2:
		return raw_pts
	# Strip collinear intermediate waypoints so a straight 40-tile walk is 2 points instead of 40
	var simplified := PackedVector2Array()
	simplified.append(raw_pts[0])
	var prev_dir: Vector2 = (raw_pts[1] - raw_pts[0]).normalized()
	for i in range(1, raw_pts.size() - 1):
		var next_dir: Vector2 = (raw_pts[i + 1] - raw_pts[i]).normalized()
		if prev_dir.dot(next_dir) < 0.995:
			simplified.append(raw_pts[i])
			prev_dir = next_dir
	simplified.append(raw_pts[raw_pts.size() - 1])
	return simplified


func find_nearest_resource(origin_cell: Vector2i, resource_key: String, max_radius: int, claimed_counts: Dictionary = {}) -> Vector2i:
	var best_cell := Vector2i(-1, -1)
	var best_score: float = INF
	var min_x: int = maxi(0, origin_cell.x - max_radius)
	var max_x: int = mini(map_width - 1, origin_cell.x + max_radius)
	var min_y: int = maxi(0, origin_cell.y - max_radius)
	var max_y: int = mini(map_height - 1, origin_cell.y + max_radius)

	for cell_var in resources.keys():
		var c: Vector2i = cell_var
		if c.x < min_x or c.x > max_x or c.y < min_y or c.y > max_y:
			continue
		var info: Dictionary = resources[c]
		if str(info["key"]) != resource_key:
			continue
		var dist: float = origin_cell.distance_to(c)
		if dist > float(max_radius):
			continue
		var claims: int = int(claimed_counts.get(c, 0))
		var score: float = dist + float(claims) * 6.0
		if score < best_score:
			best_score = score
			best_cell = c
	return best_cell


func harvest_cell(cell: Vector2i, power: int = 2) -> Dictionary:
	if not resources.has(cell):
		return { "key": "", "yielded": 0, "depleted": true }
	var info: Dictionary = resources[cell]
	var key: String = str(info["key"])
	var current_amt: int = int(info["amount"])
	var yielded: int = mini(power, current_amt)
	current_amt -= yielded
	info["amount"] = current_amt
	var depleted: bool = current_amt <= 0
	if depleted:
		resources.erase(cell)
		resource_layer.erase_cell(cell)
		resource_depleted.emit(cell, key)
	else:
		resources[cell] = info
	return { "key": key, "yielded": yielded, "depleted": depleted }


func _tick_berry_regrowth() -> void:
	if resources.size() > 2600:
		return
	var berry_cells: Array[Vector2i] = []
	for cell_var in resources.keys():
		var c: Vector2i = cell_var
		var info: Dictionary = resources[c]
		if str(info["key"]) == "food":
			berry_cells.append(c)
	if berry_cells.is_empty() or berry_cells.size() > 140:
		return
	var source_cell: Vector2i = berry_cells[_rng.randi_range(0, berry_cells.size() - 1)]
	var cand: Vector2i = source_cell + Vector2i(_rng.randi_range(-2, 2), _rng.randi_range(-2, 2))
	if is_in_bounds(cand) and not resources.has(cand) and is_walkable(cand):
		var t: int = get_terrain(cand)
		if t == TerrainType.GRASS or t == TerrainType.FERTILE_SOIL:
			_place_resource(cand, ResourceTile.BERRY, "food", 20)


func sprout_fertility_flora(center: Vector2i, berry_count: int = 5, tree_count: int = 4) -> int:
	var candidates: Array[Vector2i] = []
	for dy in range(-9, 10):
		for dx in range(-9, 10):
			var d: float = sqrt(float(dx * dx + dy * dy))
			if d < 3.0 or d > 9.5:
				continue
			var c := center + Vector2i(dx, dy)
			if not is_in_bounds(c) or resources.has(c) or occupied_cells.has(c) or not is_walkable(c):
				continue
			var t: int = get_terrain(c)
			if t == TerrainType.GRASS or t == TerrainType.FERTILE_SOIL:
				candidates.append(c)
	if candidates.is_empty():
		return 0

	var sprouted: int = 0
	var berries_left: int = berry_count
	var trees_left: int = tree_count
	var attempts: int = 0
	while (berries_left > 0 or trees_left > 0) and not candidates.is_empty() and attempts < 60:
		attempts += 1
		var idx: int = _rng.randi_range(0, candidates.size() - 1)
		var cell: Vector2i = candidates[idx]
		candidates.remove_at(idx)
		if resources.has(cell) or occupied_cells.has(cell):
			continue
		if berries_left > 0:
			_place_resource(cell, ResourceTile.BERRY, "food", 24)
			berries_left -= 1
			sprouted += 1
		elif trees_left > 0:
			_place_resource(cell, ResourceTile.TREE, "wood", 25)
			trees_left -= 1
			sprouted += 1
	return sprouted
