class_name SimWorkerPool
extends RefCounted

## Multi-core simulation accelerator powered by Godot's WorkerThreadPool.
## Uses a 16x16 spatial hash grid (8x8 tiles per chunk) to run O(1) enemy scans
## across all CPU cores using pure PackedArrays (100% SceneTree thread-safe).

const CHUNK_PX: float = 128.0 # 8 tiles * 16 px
const GRID_W: int = 16
const GRID_H: int = 16
const BUCKET_COUNT: int = GRID_W * GRID_H
const MAX_SCAN_RADIUS: float = 190.0
const MAX_SCAN_RADIUS_SQ: float = MAX_SCAN_RADIUS * MAX_SCAN_RADIUS

var worker_threads: int = 1
var _scan_timer: float = 0.0

# Read-only flat snapshot buffers shared safely across WorkerThreadPool threads
var _snap_units: Array[Citizen] = []
var _snap_pos: PackedVector2Array = PackedVector2Array()
var _snap_civ_idx: PackedInt32Array = PackedInt32Array()
var _snap_is_scout: PackedByteArray = PackedByteArray()
var _snap_in_forest: PackedByteArray = PackedByteArray()
var _snap_buckets: Array = [] # Array of Array[int], read-only during worker task
var _snap_results: PackedInt32Array = PackedInt32Array()
var _snap_results_d_sq: PackedFloat32Array = PackedFloat32Array()


func _init() -> void:
	worker_threads = maxi(1, OS.get_processor_count())
	_snap_buckets.resize(BUCKET_COUNT)
	for i in range(BUCKET_COUNT):
		_snap_buckets[i] = PackedInt32Array()


func tick_enemy_scans(delta: float, all_civs: Array, world_map: WorldMap) -> void:
	if world_map == null or all_civs.is_empty():
		return
	_scan_timer += delta
	if _scan_timer < 0.25:
		return
	_scan_timer = 0.0
	run_parallel_enemy_scan(all_civs, world_map)


func run_parallel_enemy_scan(all_civs: Array, world_map: WorldMap) -> void:
	_snap_units.clear()
	var total_n: int = 0
	for civ_var in all_civs:
		if civ_var != null:
			total_n += (civ_var as Civilization).citizens.size()
	if total_n == 0:
		return

	_snap_pos.resize(total_n)
	_snap_civ_idx.resize(total_n)
	_snap_is_scout.resize(total_n)
	_snap_in_forest.resize(total_n)
	_snap_results.resize(total_n)
	_snap_results_d_sq.resize(total_n)

	# Build temporary dynamic buckets, then freeze into PackedInt32Array for thread-safe reads
	var tmp_buckets: Array = []
	tmp_buckets.resize(BUCKET_COUNT)
	for b_i in range(BUCKET_COUNT):
		tmp_buckets[b_i] = []

	var idx: int = 0
	for civ_i in range(all_civs.size()):
		var civ: Civilization = all_civs[civ_i]
		if civ == null:
			continue
		for c_var in civ.citizens:
			if not is_instance_valid(c_var):
				continue
			var u: Citizen = c_var
			_snap_units.append(u)
			var p: Vector2 = u.global_position
			_snap_pos[idx] = p
			_snap_civ_idx[idx] = civ_i
			var is_sc: int = 1 if u.role == "scout" else 0
			_snap_is_scout[idx] = is_sc
			_snap_in_forest[idx] = 1 if (is_sc == 1 and world_map.is_forest_cover(world_map.world_to_cell(p))) else 0
			_snap_results[idx] = -1
			_snap_results_d_sq[idx] = INF

			var bx: int = clampi(int(p.x / CHUNK_PX), 0, GRID_W - 1)
			var by: int = clampi(int(p.y / CHUNK_PX), 0, GRID_H - 1)
			(tmp_buckets[by * GRID_W + bx] as Array).append(idx)
			idx += 1

	var actual_n: int = idx
	if actual_n == 0:
		return

	for b_i in range(BUCKET_COUNT):
		var arr: Array = tmp_buckets[b_i]
		if arr.is_empty():
			_snap_buckets[b_i] = PackedInt32Array()
		else:
			_snap_buckets[b_i] = PackedInt32Array(arr)

	# Fan out spatial nearest-enemy queries across all CPU cores
	if actual_n >= 32 and worker_threads > 1:
		var task_id: int = WorkerThreadPool.add_group_task(_worker_scan_unit, actual_n, 16, true)
		WorkerThreadPool.wait_for_group_task_completion(task_id)
	else:
		for i in range(actual_n):
			_worker_scan_unit(i)

	# Write O(1) cached nearest-enemy results back on the main thread
	for i in range(actual_n):
		var u: Citizen = _snap_units[i]
		var res_i: int = _snap_results[i]
		if res_i >= 0 and res_i < actual_n:
			u.cached_nearest_enemy = _snap_units[res_i]
			u.cached_nearest_enemy_dist_sq = _snap_results_d_sq[i]
		else:
			u.cached_nearest_enemy = null
			u.cached_nearest_enemy_dist_sq = INF


func _worker_scan_unit(i: int) -> void:
	var my_pos: Vector2 = _snap_pos[i]
	var my_civ: int = _snap_civ_idx[i]
	var bx: int = clampi(int(my_pos.x / CHUNK_PX), 0, GRID_W - 1)
	var by: int = clampi(int(my_pos.y / CHUNK_PX), 0, GRID_H - 1)

	var best_idx: int = -1
	var best_d_sq: float = MAX_SCAN_RADIUS_SQ

	var min_x: int = maxi(0, bx - 1)
	var max_x: int = mini(GRID_W - 1, bx + 1)
	var min_y: int = maxi(0, by - 1)
	var max_y: int = mini(GRID_H - 1, by + 1)

	for cy in range(min_y, max_y + 1):
		var row_off: int = cy * GRID_W
		for cx in range(min_x, max_x + 1):
			var bucket: PackedInt32Array = _snap_buckets[row_off + cx]
			for k in range(bucket.size()):
				var other_i: int = bucket[k]
				if _snap_civ_idx[other_i] == my_civ:
					continue
				var d_sq: float = my_pos.distance_squared_to(_snap_pos[other_i])
				if d_sq > best_d_sq:
					continue
				if _snap_is_scout[other_i] == 1:
					var detect_r_sq: float = 576.0 if _snap_in_forest[other_i] == 1 else 1156.0
					if d_sq > detect_r_sq:
						continue
				best_d_sq = d_sq
				best_idx = other_i

	_snap_results[i] = best_idx
	_snap_results_d_sq[i] = best_d_sq
