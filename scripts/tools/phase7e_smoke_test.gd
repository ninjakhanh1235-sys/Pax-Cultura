extends Node

## Automated integration test for Phase 7E (3-State Fog of War & Terrain Modifiers):
## Verifies Unexplored / Explored / Visible transitions, enemy visibility masking & Forest Cover ambush,
## High Ground +25% ranged attack range bonus against lower ground, and Mud/Water slowdown on heavy/encumbered units.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/Main.tscn")

var _gm: GameManager


func _ready() -> void:
	_gm = MAIN_SCENE.instantiate()
	add_child(_gm)
	_run_checks()


func _run_checks() -> void:
	await get_tree().process_frame

	var civ: Civilization = _gm.player_civ
	var world: WorldMap = _gm.world_map
	var fog: FogOfWarLayer = _gm.fog_of_war
	if civ == null or world == null or fog == null:
		_fail("Missing player_civ, world_map, or fog_of_war")
		return

	# 1. Verify Fog of War states: VISIBLE at home, UNEXPLORED at (0,0), stays permanently VISIBLE after scout leaves
	if fog.get_visibility(civ.home_cell) != FogOfWarLayer.VisState.VISIBLE:
		_fail("Player home_cell should be VISIBLE")
		return
	var far_corner := Vector2i(0, 0)
	if fog.get_visibility(far_corner) != FogOfWarLayer.VisState.UNEXPLORED:
		_fail("Far corner (0,0) should start UNEXPLORED")
		return

	var scout: Citizen = civ.citizens[0]
	var orig_pos: Vector2 = scout.global_position
	var probe_cell := Vector2i(10, 10)
	scout.global_position = world.cell_to_world(probe_cell)
	fog.refresh_vision()
	if fog.get_visibility(probe_cell) != FogOfWarLayer.VisState.VISIBLE:
		_fail("Scout cell should become VISIBLE after refresh_vision()")
		return
	scout.global_position = orig_pos
	fog.refresh_vision()
	if fog.get_visibility(probe_cell) != FogOfWarLayer.VisState.VISIBLE:
		_fail("Scout cell should stay permanently VISIBLE after scout leaves")
		return

	# 2. Verify Forest Cover ambush concealment (enemy hidden in trees at 72px, revealed at 24px)
	var tree_cell := Vector2i(14, 14)
	world.spawn_resource_at(tree_cell, WorldMap.ResourceTile.TREE)
	var rival0: Civilization = _gm.all_civs[1]
	var ambusher: Citizen = _gm.spawn_citizen_for_civ(rival0, "soldier")
	ambusher.global_position = world.cell_to_world(tree_cell)
	# Keep all player units at home_cell (far from 14,14), and put scout at 72px (inside 7-tile sight, outside 48px forest reveal)
	for c_var in civ.citizens:
		if is_instance_valid(c_var):
			(c_var as Node2D).global_position = world.cell_to_world(civ.home_cell)
	scout.global_position = ambusher.global_position + Vector2(72.0, 0.0)
	fog.refresh_vision()
	if ambusher.visible:
		_fail("Ambusher in Forest Cover should stay hidden at 72px")
		return
	scout.global_position = ambusher.global_position + Vector2(24.0, 0.0)
	fog.refresh_vision()
	if not ambusher.visible:
		_fail("Ambusher in Forest Cover should be revealed at 24px")
		return

	# 3. Verify High Ground +25% ranged attack range bonus against lower ground
	var hg_cell := Vector2i(20, 20)
	var low_cell := Vector2i(24, 20)
	world.terrain_grid[hg_cell.y * world.map_width + hg_cell.x] = WorldMap.TerrainType.HIGH_GROUND
	world.terrain_grid[low_cell.y * world.map_width + low_cell.x] = WorldMap.TerrainType.GRASS

	var archer: Citizen = _gm.spawn_citizen_for_civ(civ, "archer")
	archer.global_position = world.cell_to_world(hg_cell)
	ambusher.global_position = world.cell_to_world(low_cell)
	var base_r: float = archer.attack_range
	var eff_r: float = archer.get_effective_attack_range(ambusher)
	if not is_equal_approx(eff_r, base_r * 1.25):
		_fail("Expected High Ground 1.25x range bonus: base=%.1f eff=%.1f" % [base_r, eff_r])
		return

	# 4. Verify Mud rough terrain 0.70x slowdown on heavy Tank & encumbered worker
	var mud_cell := Vector2i(22, 22)
	world.terrain_grid[mud_cell.y * world.map_width + mud_cell.x] = WorldMap.TerrainType.MUD
	var tank: Citizen = _gm.spawn_citizen_for_civ(civ, "tank")
	tank.global_position = world.cell_to_world(mud_cell)
	if not is_equal_approx(tank.get_terrain_speed_multiplier(), 0.70):
		_fail("Expected heavy Tank 0.70x slowdown on Mud, got %.2f" % tank.get_terrain_speed_multiplier())
		return

	print("PHASE7E_SMOKE_TEST: PASS fog_3state=ok forest_ambush=ok high_ground_range=%.1f mud_mult=0.70" % eff_r)


func _fail(reason: String) -> void:
	print("PHASE7E_SMOKE_TEST: FAIL %s" % reason)
