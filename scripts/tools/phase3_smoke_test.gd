extends Node

## Automated integration test for Phase 3:
## Verifies Knowledge/Mana/Devotion generation & RTS Channel orders, Open Hybrid unlocks
## across all 3 branches, all 3 emergent synergies (Magitek, Crusader Order, Mystic Theocracy),
## specialist recruitment/summoning, Pyromancer AoE splash, Priest healing aura,
## Fertility Blessing miracle, and rival AI hybrid progression.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/Main.tscn")

var _gm: GameManager


func _ready() -> void:
	_gm = MAIN_SCENE.instantiate()
	add_child(_gm)
	Engine.time_scale = 5.0
	_run_checks()


func _run_checks() -> void:
	await get_tree().process_frame

	var p_civ: Civilization = _gm.player_civ
	var world: WorldMap = _gm.world_map
	var ctrl: TouchInputController = _gm.input_controller

	# 1. Place completed Library, Arcane Obelisk, and Wayshrine + test RTS Channel order
	var lib_cell: Vector2i = _find_free_spot(world, p_civ.home_cell, Vector2i(1, 1))
	var lib: Building = _gm.place_building(p_civ, "library", lib_cell, true)
	var ob_cell: Vector2i = _find_free_spot(world, p_civ.home_cell, Vector2i(1, 1))
	var obelisk: Building = _gm.place_building(p_civ, "arcane_obelisk", ob_cell, true)
	var sh_cell: Vector2i = _find_free_spot(world, p_civ.home_cell, Vector2i(1, 1))
	var shrine: Building = _gm.place_building(p_civ, "wayshrine", sh_cell, true)
	if lib == null or obelisk == null or shrine == null:
		_fail("Failed to place Library, Arcane Obelisk, or Wayshrine")
		return

	ctrl.set_selected_citizens([p_civ.citizens[0]])
	var chan_res: String = ctrl.dispatch_context_order_at_world(lib.global_position)
	if chan_res != "channel":
		_fail("Expected context 'channel' order on Library, got '%s'" % chan_res)
		return

	# Wait 5.0 simulated seconds (~1.0s real at 5x) for passive + channeled currency generation
	await get_tree().create_timer(5.0, true, false, false).timeout

	var k_amt: int = int(p_civ.stockpiles["knowledge"])
	var m_amt: int = int(p_civ.stockpiles["mana"])
	var d_amt: int = int(p_civ.stockpiles["devotion"])
	if k_amt <= 0 or m_amt <= 0 or d_amt <= 0:
		_fail("Expected Knowledge/Mana/Devotion > 0, got K=%d M=%d D=%d" % [k_amt, m_amt, d_amt])
		return

	# 2. Unlock across all 3 branches and verify all 3 emergent hybrid synergies activate
	p_civ.deposit_resource("knowledge", 120)
	p_civ.deposit_resource("mana", 140)
	p_civ.deposit_resource("devotion", 150)
	p_civ.deposit_resource("food", 120)
	p_civ.deposit_resource("stone", 80)

	var to_unlock: Array[String] = [
		"masonry", "metallurgy",
		"leyline_attunement", "pyromancy", "geomancy",
		"shrine_worship", "fertility_blessing", "zealotry",
	]
	for n_id in to_unlock:
		if not p_civ.try_unlock_node(n_id):
			_fail("Failed to unlock node '%s'" % n_id)
			return

	if not p_civ.is_building_unlocked("stone_wall") or not p_civ.is_building_unlocked("forge"):
		_fail("Expected stone_wall and forge to unlock after Masonry & Metallurgy")
		return

	if not p_civ.has_synergy("magitek") or not p_civ.has_synergy("crusader_order") or not p_civ.has_synergy("mystic_theocracy"):
		_fail("Expected all 3 hybrid synergies active, got %s" % str(p_civ.active_synergies))
		return

	# 3. Recruit specialists & summon Magitek Runed Iron Golem
	if not p_civ.try_recruit_specialist("pyromancer", true):
		_fail("Failed to recruit Pyromancer")
		return
	if not p_civ.try_recruit_specialist("priest", true):
		_fail("Failed to recruit Priest")
		return
	if not p_civ.try_recruit_specialist("templar", true):
		_fail("Failed to recruit Templar")
		return
	if not p_civ.try_recruit_specialist("stone_golem", true):
		_fail("Failed to summon Stone Golem")
		return

	var pyro: Citizen = _find_by_role(p_civ, "pyromancer")
	var priest: Citizen = _find_by_role(p_civ, "priest")
	var templar: Citizen = _find_by_role(p_civ, "templar")
	var golem: Citizen = _find_by_role(p_civ, "stone_golem")
	if pyro == null or priest == null or templar == null or golem == null:
		_fail("Missing one or more specialist units after recruitment")
		return
	if int(roundi(golem.max_hp)) != 360:
		_fail("Expected Magitek Runed Iron Golem max_hp=360, got %.1f" % golem.max_hp)
		return
	if int(roundi(templar.max_hp)) != 250:
		_fail("Expected Crusader Order Armored Paladin max_hp=250, got %.1f" % templar.max_hp)
		return

	# 4. Test Pyromancer AoE Firebolt splash against 2 clustered rival enemies
	var rival_civ: Civilization = _gm.all_civs[1]
	var e0: Citizen = rival_civ.citizens[0]
	var e1: Citizen = rival_civ.citizens[1]
	_gm.promote_citizen_role(e0, "soldier")
	_gm.promote_citizen_role(e1, "soldier")

	var arena_pos: Vector2 = p_civ.get_drop_off_world_pos() + Vector2(64, 0)
	pyro.global_position = arena_pos
	e0.global_position = arena_pos + Vector2(64, 0)
	e1.global_position = arena_pos + Vector2(72, 6)

	ctrl.set_selected_citizens([pyro])
	ctrl.dispatch_context_order_at_world(e0.global_position)

	# 5. Test Priest Healing Aura on a wounded friendly worker
	var wounded: Citizen = _find_by_role(p_civ, "worker")
	if wounded == null:
		_fail("No worker available for Priest heal test")
		return
	priest.global_position = p_civ.get_drop_off_world_pos() + Vector2(-48, 0)
	wounded.global_position = priest.global_position + Vector2(18, 0)
	wounded.hp = 40.0

	# Grant currencies to rival AIs so CivTacticalAI unlocks nodes during the wait
	for ai_var in _gm.rival_ais:
		var ai: CivTacticalAI = ai_var
		ai.civ.deposit_resource("knowledge", 45)
		ai.civ.deposit_resource("mana", 45)
		ai.civ.deposit_resource("devotion", 45)

	await get_tree().create_timer(4.5, true, false, false).timeout

	if _gm.projectile_pool.total_aoe_hits < 2:
		_fail("Expected Pyromancer AoE splash hits >= 2, got %d" % _gm.projectile_pool.total_aoe_hits)
		return
	if not is_instance_valid(wounded) or wounded.hp <= 40.0:
		_fail("Expected Priest healing aura to heal worker above 40 HP, got %.1f" % (wounded.hp if is_instance_valid(wounded) else -1.0))
		return

	# 6. Test Fertility Blessing Miracle
	p_civ.deposit_resource("devotion", 30)
	var flora_sprouted: int = p_civ.cast_fertility_blessing(world)
	var blessing_cd: float = float(p_civ.miracle_cooldowns.get("fertility_blessing", 0.0))
	if flora_sprouted < 1 or blessing_cd <= 0.0:
		_fail("Fertility Blessing failed: flora=%d cd=%.1f" % [flora_sprouted, blessing_cd])
		return

	# 7. Verify Rival AI Hybrid Progression unlocks
	var rival_unlocks: int = 0
	for ai_var in _gm.rival_ais:
		var ai: CivTacticalAI = ai_var
		rival_unlocks += ai.civ.unlocked_nodes.size()
	if rival_unlocks < 2:
		_fail("Expected rival AIs to unlock >= 2 progression nodes, got %d" % rival_unlocks)
		return

	Engine.time_scale = 1.0
	print("PHASE3_SMOKE_TEST: PASS synergies=%d aoe_hits=%d healed_hp=%.0f flora=%d rival_unlocks=%d" % [
		p_civ.active_synergies.size(),
		_gm.projectile_pool.total_aoe_hits,
		wounded.hp,
		flora_sprouted,
		rival_unlocks,
	])


func _find_by_role(civ: Civilization, role_name: String) -> Citizen:
	for c_var in civ.citizens:
		if is_instance_valid(c_var) and str(c_var.get("role")) == role_name:
			return c_var
	return null


func _find_free_spot(world: WorldMap, near: Vector2i, fp: Vector2i) -> Vector2i:
	for r in range(3, 10):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := near + Vector2i(dx, dy)
				if world.can_place_building(c, fp):
					return c
	return Vector2i(-1, -1)


func _fail(reason: String) -> void:
	Engine.time_scale = 1.0
	print("PHASE3_SMOKE_TEST: FAIL %s" % reason)
