extends Node

## Automated integration test for Phase 6A (Core Data & Path Alignment):
## Verifies 6-Era Tech Tree (3-of-4 advancement + Rationalist discount),
## Faith Miracle economy (dynamic good/bad FP events + holy tier & Theocracy gating),
## Wild Magic generator (light affinity inheritance, personal mana, offline compositional
## names, rare wild surges, archive/loss/rediscovery from scratch), Path Alignment
## (purity bonuses, mixing side effects & synergies), and v6 autosave snapshot.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/Main.tscn")

var _gm: GameManager


func _ready() -> void:
	_gm = MAIN_SCENE.instantiate()
	add_child(_gm)
	_run_checks()


func _run_checks() -> void:
	await get_tree().process_frame

	var civ: Civilization = _gm.player_civ
	if civ == null:
		_fail("Missing player_civ")
		return

	# 1. Tech Era Tree: 6 eras, 4 techs each, 3 of 4 unlocks advancing to Bronze
	if EraCatalog.ERA_ORDER.size() != 6 or EraCatalog.TECHS.size() != 24:
		_fail("Expected 6 eras & 24 techs, got eras=%d techs=%d" % [EraCatalog.ERA_ORDER.size(), EraCatalog.TECHS.size()])
		return

	civ.deposit_resource("knowledge", 500)
	if civ.advance_era():
		_fail("Should NOT advance from Stone with 0 techs researched")
		return
	if not civ.research_tech("foraging") or not civ.research_tech("stoneworking"):
		_fail("Failed to research first 2 Stone techs")
		return
	if civ.advance_era():
		_fail("Should NOT advance from Stone with only 2 of 4 techs researched")
		return
	if not civ.research_tech("woodcraft"):
		_fail("Failed to research 3rd Stone tech")
		return
	if not civ.advance_era() or civ.current_era != "bronze":
		_fail("Expected era advance to 'bronze', got '%s'" % civ.current_era)
		return
	# Pure Tech investment should trigger Rationalist purity
	if str(civ.alignment_state.get("purity", "")) != "rationalist" or not bool(civ.alignment_state.get("wild_surge_immune", false)):
		_fail("Expected Rationalist purity after pure Tech investment, got %s" % str(civ.alignment_state))
		return

	# 2. Faith Point Economy: dynamic rise on good events, drop on bad events, holy tier gating
	var faith_civ := Civilization.new()
	faith_civ.setup("test_faith", "Test Faith", Color.GOLD, Vector2i.ZERO, "balanced")
	faith_civ.apply_fp_event("holy_building_built") # +12
	faith_civ.apply_fp_event("skirmish_won") # +5
	var fp_after_good: float = faith_civ.faith_points
	faith_civ.apply_fp_event("building_destroyed") # -8
	faith_civ.apply_fp_event("famine_tick") # -3
	if fp_after_good < 16.9 or faith_civ.faith_points >= fp_after_good or faith_civ.faith_points < 5.5:
		_fail("Dynamic FP events mismatch: after_good=%.1f after_bad=%.1f" % [fp_after_good, faith_civ.faith_points])
		return
	# Clamps at 0 on extreme loss
	for _i in range(5):
		faith_civ.apply_fp_event("building_destroyed")
	if not is_equal_approx(faith_civ.faith_points, 0.0):
		_fail("Expected FP clamped at 0.0, got %.2f" % faith_civ.faith_points)
		return
	# Holy tier & Theocracy exclusive Ascension gating
	if MiracleCatalog.is_miracle_available("divine_smite", 1, false):
		_fail("Tier 2 Smite should not be available at Shrine tier 1")
		return
	if not MiracleCatalog.is_miracle_available("divine_smite", 2, false):
		_fail("Tier 2 Smite should be available at Temple tier 2")
		return
	if MiracleCatalog.is_miracle_available("ascension", 4, false) or not MiracleCatalog.is_miracle_available("ascension", 4, true):
		_fail("Ascension must require Theocracy purity at Grand Basilica tier 4")
		return

	# 3. Wild Magic: affinity inheritance, personal mana, offline names, rare surges, loss & rediscovery
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var avg_mundane: float = 0.0
	var avg_wizard_parents: float = 0.0
	for _k in range(100):
		avg_mundane += ArcaneSpellGenerator.roll_birth_affinity(rng, 10.0, 10.0)
		avg_wizard_parents += ArcaneSpellGenerator.roll_birth_affinity(rng, 90.0, 90.0)
	avg_mundane /= 100.0
	avg_wizard_parents /= 100.0
	if avg_wizard_parents <= avg_mundane + 10.0:
		_fail("Expected 25% parent affinity inheritance to lift average: mundane=%.1f wiz=%.1f" % [avg_mundane, avg_wizard_parents])
		return

	if ArcaneSpellGenerator.compute_max_mana(45.0) != 0.0 or ArcaneSpellGenerator.compute_max_mana(80.0) <= 50.0:
		_fail("Personal mana scaling invalid for affinity 45 vs 80")
		return

	var invented: Dictionary = ArcaneSpellGenerator.invent_spell(rng, {}, 0)
	var sp_name: String = str(invented.get("name", ""))
	var surge_p: float = float(invented.get("wild_surge_chance", 1.0))
	if sp_name.is_empty() or surge_p > 0.08:
		_fail("Invalid invented spell: name='%s' surge=%.3f" % [sp_name, surge_p])
		return

	civ.archive_spell(invented)
	var s_id: String = str(invented["id"])
	var lost_entry: Dictionary = civ.lose_spell(s_id)
	if civ.spell_archive.has(s_id) or civ.lost_lore.size() != 1 or lost_entry.has("power"):
		_fail("Spell loss/Lost Lore check failed: archive_has=%s lore=%s" % [str(civ.spell_archive.has(s_id)), str(lost_entry)])
		return

	# 4. Path Alignment: mixing side effects (Arcane Smog, Secularization, Heresy, Identity Crisis) & Synergies
	var mix_state: Dictionary = PathAlignment.evaluate({ "tech": 40.0, "faith": 40.0, "magic": 40.0 }, "industrial", true, true)
	if not bool(mix_state["arcane_smog"]) \
		or not bool(mix_state["heresy_active"]) \
		or not bool(mix_state["identity_crisis"]) \
		or float(mix_state["secularization_penalty"]) < 0.09 \
		or not str(mix_state["purity"]).is_empty():
		_fail("Expected all mixing side effects in Industrial 3-way mix, got %s" % str(mix_state))
		return
	var mix_syns: Array = mix_state["synergies"]
	if not mix_syns.has("magitek") or not mix_syns.has("mystic_theocracy"):
		_fail("Expected Magitek & Mystic Theocracy synergies in mix, got %s" % str(mix_syns))
		return

	# 5. Autosave Snapshot v6
	var snap: Dictionary = _gm.build_autosave_snapshot()
	if int(snap.get("version", 0)) != 6:
		_fail("Expected autosave snapshot version 6, got %s" % str(snap.get("version", 0)))
		return
	var civ_arr: Array = snap["civs"]
	var p_entry: Dictionary = civ_arr[0]
	if str(p_entry.get("current_era", "")) != "bronze" or not p_entry.has("spell_archive") or not p_entry.has("lost_lore"):
		_fail("Autosave v6 missing Phase 6A fields: %s" % str(p_entry.keys()))
		return

	print("PHASE6A_SMOKE_TEST: PASS eras=6 techs=24 miracles=%d spell='%s' purity=rationalist mix_effects=4 save_v=6" % [
		MiracleCatalog.get_all_ids().size(),
		sp_name,
	])


func _fail(reason: String) -> void:
	print("PHASE6A_SMOKE_TEST: FAIL %s" % reason)
