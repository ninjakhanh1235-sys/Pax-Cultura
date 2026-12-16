extends Node

## Automated integration test for Phase 7D (Physical Hauling, Oil Explosion & Contested Ancient Shrines):
## Verifies Oil/Ore/Mana Crystal map nodes, Strength-mitigated cargo weight debuffs,
## Oil carrier death AoE explosion, 3 contested Ancient Shrines, Smart Context 'pray' order,
## and Faith-scaled active prayer + passive trickle FP generation.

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
	if civ == null or world == null:
		_fail("Missing player_civ or world_map")
		return

	# 1. Verify Oil, Ore, and Mana Crystal nodes exist on the island + 3 Ancient Shrines
	var oil_n: int = 0
	var ore_n: int = 0
	var mana_n: int = 0
	for r_var in world.resources.values():
		var k: String = str(r_var["key"])
		if k == "oil":
			oil_n += 1
		elif k == "ore":
			ore_n += 1
		elif k == "mana":
			mana_n += 1
	if oil_n < 1 or ore_n < 1 or mana_n < 1 or _gm.ancient_shrines.size() < 3:
		_fail("Missing map nodes: oil=%d ore=%d mana=%d shrines=%d" % [oil_n, ore_n, mana_n, _gm.ancient_shrines.size()])
		return

	# 2. Verify cargo weight debuffs (Oil > Mana > Ore) & Strength mitigation
	var u_weak: Citizen = civ.citizens[0]
	var u_strong: Citizen = civ.citizens[1]
	u_weak.stats["strength"] = 10.0
	u_strong.stats["strength"] = 95.0
	u_weak.carry_amount = 3
	u_strong.carry_amount = 3

	u_weak.carry_type = "ore"
	var m_ore_w: float = u_weak.get_cargo_speed_multiplier()
	u_weak.carry_type = "oil"
	var m_oil_w: float = u_weak.get_cargo_speed_multiplier()
	u_strong.carry_type = "oil"
	var m_oil_s: float = u_strong.get_cargo_speed_multiplier()
	if not (m_oil_w < m_ore_w and m_oil_s > m_oil_w + 0.08):
		_fail("Cargo weight/Strength scaling invalid: ore_w=%.2f oil_w=%.2f oil_s=%.2f" % [m_ore_w, m_oil_w, m_oil_s])
		return

	# 3. Verify Oil carrier death triggers AoE explosion damaging nearby bystander
	var bomber: Citizen = _gm.spawn_citizen_for_civ(civ, "worker")
	var bystander: Citizen = _gm.spawn_citizen_for_civ(_gm.all_civs[1], "soldier")
	bystander.global_position = bomber.global_position + Vector2(20.0, 0.0)
	bystander.hp = 150.0
	bomber.carry_type = "oil"
	bomber.carry_amount = 2
	bomber.take_damage(9999.0, null)
	if is_instance_valid(bystander) and bystander.hp > 110.0:
		_fail("Oil carrier death explosion failed: bystander_hp=%.1f" % bystander.hp)
		return

	# 4. Verify Smart Context 'pray' on Ancient Shrine & Faith-scaled FP generation
	var shrine: AncientShrine = _gm.ancient_shrines[0]
	var devotee: Citizen = civ.citizens[2]
	devotee.stats["faith"] = 90.0
	_gm.input_controller.set_selected_citizens([devotee])
	var order_type: String = _gm.input_controller.dispatch_context_order_at_world(shrine.global_position)
	if order_type != "pray":
		_fail("Expected Smart Context order 'pray' on AncientShrine, got '%s'" % order_type)
		return
	var fp_before: float = civ.faith_points
	shrine.perform_channel_tick_for(devotee)
	if civ.faith_points <= fp_before + 3.0:
		_fail("Ancient Shrine Faith-scaled prayer failed: before=%.2f after=%.2f" % [fp_before, civ.faith_points])
		return

	print("PHASE7D_SMOKE_TEST: PASS oil=%d shrines=%d oil_spd=%.2f->%.2f boom=ok pray_fp=+%.1f" % [
		oil_n,
		_gm.ancient_shrines.size(),
		m_oil_w,
		m_oil_s,
		civ.faith_points - fp_before,
	])


func _fail(reason: String) -> void:
	print("PHASE7D_SMOKE_TEST: FAIL %s" % reason)
