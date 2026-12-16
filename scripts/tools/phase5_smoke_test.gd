extends Node

## Automated integration test for Phase 5:
## Verifies Tactical Pause & Speed Controls (||, 1x, 4x), Interactive Minimap jump,
## all 5 targeted Tier 2-3 Spells & Miracles (Sanctuary Ward, Meteor Strike, Mass Blink,
## Divine Smite, Radiant Avatar), Victory -> Endless Sandbox transition, and Android export_presets.cfg.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/Main.tscn")

var _gm: GameManager


func _ready() -> void:
	# Stay alive when testing Tactical Pause (get_tree().paused = true)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gm = MAIN_SCENE.instantiate()
	add_child(_gm)
	_run_checks()


func _run_checks() -> void:
	await get_tree().process_frame

	var p_civ: Civilization = _gm.player_civ
	if p_civ == null or p_civ.citizens.size() < 2:
		_fail("Player civilization missing starting citizens")
		return

	# 1. Tactical Pause & Speed Controls
	_gm.set_simulation_speed(0.0)
	if not get_tree().paused or not _gm.user_tactical_paused:
		_fail("Expected get_tree().paused=true and user_tactical_paused=true after set_simulation_speed(0.0)")
		return

	var u0: Citizen = p_civ.citizens[0]
	var pos_before: Vector2 = u0.global_position
	var move_cell: Vector2i = _find_walkable_at_distance(p_civ.home_cell, 4, 7)
	if move_cell.x >= 0:
		u0.issue_move_order(move_cell)

	await get_tree().create_timer(0.25, true, false, true).timeout
	if u0.global_position.distance_to(pos_before) > 0.01:
		_fail("Citizen moved during tactical pause: delta=%.2f" % u0.global_position.distance_to(pos_before))
		return

	_gm.set_simulation_speed(4.0)
	if get_tree().paused or not is_equal_approx(Engine.time_scale, 4.0):
		_fail("Expected paused=false and Engine.time_scale=4.0, got paused=%s scale=%.2f" % [str(get_tree().paused), Engine.time_scale])
		return
	u0.release_to_auto()

	# 2. Interactive Minimap
	if _gm.hud == null or _gm.hud.minimap == null or _gm.hud.minimap.terrain_texture == null:
		_fail("MinimapWidget or baked terrain_texture missing")
		return
	var tex_w: int = _gm.hud.minimap.terrain_texture.get_width()
	var tex_h: int = _gm.hud.minimap.terrain_texture.get_height()
	if tex_w != 128 or tex_h != 128:
		_fail("Expected 128x128 baked minimap texture, got %dx%d" % [tex_w, tex_h])
		return

	_gm.hud.minimap.jump_to_normalized(Vector2(0.25, 0.75))
	var expected_cam := Vector2(512.0, 1536.0)
	if _gm.camera.position.distance_to(expected_cam) >= 2.0:
		_fail("Minimap jump camera mismatch: got %s expected %s" % [str(_gm.camera.position), str(expected_cam)])
		return

	# 3. All 5 Targeted Tier 2-3 Spells & Miracles
	p_civ.deposit_resource("knowledge", 600)
	p_civ.deposit_resource("mana", 900)
	p_civ.deposit_resource("devotion", 900)

	var prereq_nodes: Array[String] = [
		"masonry",
		"metallurgy",
		"leyline_attunement",
		"pyromancy",
		"geomancy",
		"shrine_worship",
		"fertility_blessing",
		"sanctuary",
		"astral_mastery",
		"zealotry",
		"divine_avatar",
	]
	for nid in prereq_nodes:
		p_civ.try_unlock_node(nid)
		if not p_civ.has_unlock(nid):
			_fail("Failed to unlock prerequisite node '%s'" % nid)
			return

	p_civ.deposit_resource("mana", 400)
	p_civ.deposit_resource("devotion", 400)

	var spells_cast: int = 0

	# 3a. Sanctuary Ward (heal friendly + lingering zone)
	var worker: Citizen = p_civ.citizens[0]
	worker.hp = 35.0
	var ok_sw: bool = _gm.execute_spell(p_civ, "sanctuary_ward", worker.global_position)
	if not ok_sw or worker.hp < 85.0 or _gm.projectile_pool.active_zone_count() < 1:
		_fail("Sanctuary Ward failed: ok=%s worker_hp=%.1f zones=%d" % [str(ok_sw), worker.hp, _gm.projectile_pool.active_zone_count()])
		return
	spells_cast += 1

	# 3b. Meteor Strike (heavy AoE damage to enemy)
	if _gm.all_civs.size() < 2:
		_fail("Missing rival civilization for spell tests")
		return
	var rival0: Civilization = _gm.all_civs[1]
	var enemy1: Citizen = _gm.spawn_citizen_for_civ(rival0, "soldier")
	enemy1.max_hp = 150.0
	enemy1.hp = 150.0
	var ok_ms: bool = _gm.execute_spell(p_civ, "meteor_strike", enemy1.global_position)
	var enemy1_damaged: bool = (not is_instance_valid(enemy1)) or (enemy1.hp <= 60.0)
	if not ok_ms or not enemy1_damaged:
		var rem_hp: float = enemy1.hp if is_instance_valid(enemy1) else 0.0
		_fail("Meteor Strike failed: ok=%s remaining_hp=%.1f" % [str(ok_ms), rem_hp])
		return
	spells_cast += 1

	# 3c. Mass Blink (teleport 2 selected citizens ~10 cells away)
	var blink_cell: Vector2i = _find_walkable_at_distance(p_civ.home_cell, 8, 12)
	if blink_cell.x < 0:
		_fail("Could not find walkable cell ~10 cells from home for Mass Blink")
		return
	var blink_target: Vector2 = _gm.world_map.cell_to_world(blink_cell)
	var b1: Citizen = p_civ.citizens[0]
	var b2: Citizen = p_civ.citizens[1]
	var ok_mb: bool = _gm.execute_spell(p_civ, "mass_blink", blink_target, [b1, b2])
	if not ok_mb or b1.global_position.distance_to(blink_target) > 36.0 or b2.global_position.distance_to(blink_target) > 36.0:
		_fail("Mass Blink failed: ok=%s d1=%.1f d2=%.1f" % [
			str(ok_mb),
			b1.global_position.distance_to(blink_target),
			b2.global_position.distance_to(blink_target),
		])
		return
	spells_cast += 1

	# 3d. Divine Smite (heavy holy burst damage to enemy)
	var enemy2: Citizen = _gm.spawn_citizen_for_civ(rival0, "soldier")
	enemy2.max_hp = 150.0
	enemy2.hp = 150.0
	var ok_ds: bool = _gm.execute_spell(p_civ, "divine_smite", enemy2.global_position)
	var enemy2_damaged: bool = (not is_instance_valid(enemy2)) or (enemy2.hp <= 50.0)
	if not ok_ds or not enemy2_damaged:
		var rem_hp2: float = enemy2.hp if is_instance_valid(enemy2) else 0.0
		_fail("Divine Smite failed: ok=%s remaining_hp=%.1f" % [str(ok_ds), rem_hp2])
		return
	spells_cast += 1

	# 3e. Radiant Avatar (summon 420 HP champion near home)
	var ok_ra: bool = _gm.execute_spell(p_civ, "radiant_avatar", _gm.world_map.cell_to_world(p_civ.home_cell))
	var avatar_found: Citizen = null
	for c_var in p_civ.citizens:
		if is_instance_valid(c_var):
			var c: Citizen = c_var
			if c.role == "radiant_avatar":
				avatar_found = c
				break
	if not ok_ra or avatar_found == null or not is_equal_approx(avatar_found.max_hp, 420.0):
		var av_hp: float = avatar_found.max_hp if avatar_found != null else -1.0
		_fail("Radiant Avatar failed: ok=%s max_hp=%.1f" % [str(ok_ra), av_hp])
		return
	spells_cast += 1

	# 3f. Freed projectile target in-flight regression check
	var doomed: Citizen = _gm.spawn_citizen_for_civ(rival0, "soldier")
	var fired_ok: bool = _gm.projectile_pool.fire(doomed.global_position + Vector2(200.0, 0.0), doomed, 15.0, 100.0)
	if not fired_ok:
		_fail("Failed to fire projectile for freed-target regression test")
		return
	doomed.take_damage(9999.0, null)
	await get_tree().process_frame
	await get_tree().process_frame
	if _gm.projectile_pool.active_count() < 1:
		_fail("Expected projectile to stay in flight cleanly after target freed")
		return

	# 4. Victory -> Endless Sandbox Mode
	for civ_var in _gm.all_civs:
		var civ: Civilization = civ_var
		if civ == null or civ == p_civ:
			continue
		for b_var in civ.buildings.duplicate():
			if is_instance_valid(b_var):
				b_var.queue_free()
		civ.buildings.clear()
		for c_var in civ.citizens.duplicate():
			if is_instance_valid(c_var):
				c_var.queue_free()
		civ.citizens.clear()

	var outcome: String = _gm.check_match_outcome()
	if outcome != "victory" or _gm.match_outcome != "victory":
		_fail("Expected match_outcome='victory', got '%s'" % outcome)
		return
	_gm.continue_endless_sandbox()
	if not _gm.endless_sandbox:
		_fail("Expected endless_sandbox=true after continue_endless_sandbox()")
		return

	# 5. Android export_presets.cfg verification
	if not FileAccess.file_exists("res://export_presets.cfg"):
		_fail("Missing res://export_presets.cfg")
		return
	var cfg_text: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	if not cfg_text.contains('platform="Android"') or not cfg_text.contains("com.paxcultura.game") or not cfg_text.contains("permissions/internet=true"):
		_fail("export_presets.cfg missing required Android fields")
		return

	_gm.set_simulation_speed(1.0)
	print("PHASE5_SMOKE_TEST: PASS spells_cast=%d avatar_hp=%d minimap=ok speed_ctrl=ok victory_sandbox=ok android_preset=ok" % [
		spells_cast,
		int(avatar_found.max_hp),
	])


func _find_walkable_at_distance(origin: Vector2i, min_dist: int, max_dist: int) -> Vector2i:
	for r in range(min_dist, max_dist + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := origin + Vector2i(dx, dy)
				if _gm.world_map.is_walkable(c):
					return c
	return Vector2i(-1, -1)


func _fail(reason: String) -> void:
	_gm.set_simulation_speed(1.0)
	print("PHASE5_SMOKE_TEST: FAIL %s" % reason)
