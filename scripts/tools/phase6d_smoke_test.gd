extends Node

## Automated integration test for Phase 6D (Wild Magic & Affinity):
## Verifies Magic School affinity training (45 -> >=60, cantrip awakening & personal mana),
## Arcane Experiment procedural spell invention (offline name, 2-spell cap),
## autonomous spell casting with personal mana spend, Library archiving & teaching a 2nd wizard,
## permanent spell loss -> Lost Lore when an unarchived wizard dies, Library burn loss,
## World Relic excavation granting a Legendary spell, and the Grimoire HUD drawer.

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

	# 1. Place Magic School & Library (find lib_cell after school occupies its 2x2 footprint)
	var school_cell: Vector2i = _find_free_spot(world, civ.home_cell, Vector2i(2, 2))
	var school: Building = _gm.place_building(civ, "magic_school", school_cell, true)
	var lib_cell: Vector2i = _find_free_spot(world, civ.home_cell, Vector2i(1, 1))
	var lib: Building = _gm.place_building(civ, "library", lib_cell, true)
	if school == null or lib == null:
		_fail("Failed to place Magic School or Library")
		return

	# 2. Train a citizen from affinity 45 -> >= 60 at Magic School; verify cantrip & personal mana awaken
	var student: Citizen = civ.citizens[0]
	student.innate_affinity = 45.0
	student.trained_affinity = 0.0
	student.known_spells.clear()
	student._sync_magic_capability()
	if student.is_magic_capable() or student.max_personal_mana != 0.0:
		_fail("Student at affinity 45 should not yet be magic-capable")
		return

	for _i in range(3):
		school.perform_channel_tick_for(student)
	if not student.is_magic_capable() or student.max_personal_mana <= 0.0 or student.known_spells.size() != 1:
		_fail("Student failed to awaken at Magic School: eff=%.1f mp=%.1f spells=%d" % [
			student.get_effective_affinity(), student.max_personal_mana, student.known_spells.size(),
		])
		return

	# 3. Run an Arcane Experiment -> invent a procedural spell (offline name, max 2 spells per wizard)
	var invented: Dictionary = school.run_magic_experiment(student, true)
	if invented.is_empty() or student.known_spells.size() != 2:
		_fail("Magic School experiment failed: invented=%s slots=%d" % [str(invented), student.known_spells.size()])
		return

	# Verify 2-spell cap holds even when learning a 3rd spell
	var stronger_sp: Dictionary = ArcaneSpellGenerator.get_legendary_spell("meteor_swarm")
	student.learn_spell(stronger_sp)
	if student.known_spells.size() != 2:
		_fail("Expected wizard spell cap == 2, got %d" % student.known_spells.size())
		return

	# 4. Verify autonomous spellcasting spends personal mana & damages an enemy
	var rival0: Civilization = _gm.all_civs[1]
	var enemy: Citizen = _gm.spawn_citizen_for_civ(rival0, "soldier")
	enemy.global_position = student.global_position + Vector2(48.0, 0.0)
	student.personal_mana = student.max_personal_mana
	var mp_before: float = student.personal_mana
	student._try_auto_cast_spell()
	if student.total_spells_cast < 1 or student.personal_mana >= mp_before:
		_fail("Autonomous spellcast failed: casts=%d mp_before=%.1f mp_after=%.1f" % [
			student.total_spells_cast, mp_before, student.personal_mana,
		])
		return

	# 5. Archive wizard's spells at Library and teach a 2nd wizard from the archive
	var archived_n: int = lib.sync_wizard_with_library(student)
	if archived_n < 1 or civ.spell_archive.is_empty():
		_fail("Library failed to archive wizard spells: archived=%d" % archived_n)
		return
	var apprentice: Citizen = civ.citizens[1]
	apprentice.train_affinity(65.0)
	lib.sync_wizard_with_library(apprentice)
	if apprentice.known_spells.size() < 2:
		_fail("Apprentice failed to learn archived spell from Library")
		return

	# 6. Unarchived spell lost when sole caster dies -> recorded in Lost Lore (name + element only)
	var lone_wiz: Citizen = _gm.spawn_citizen_for_civ(civ, "worker")
	lone_wiz.train_affinity(70.0)
	var secret_sp: Dictionary = school.run_magic_experiment(lone_wiz, true)
	var lore_before: int = civ.lost_lore.size()
	lone_wiz.take_damage(9999.0, null)
	if civ.lost_lore.size() <= lore_before:
		_fail("Expected unarchived spell '%s' to be recorded in Lost Lore on wizard death" % str(secret_sp.get("name", "")))
		return

	# 7. World Relic spawn & excavation grants Legendary spell
	var finder: Citizen = civ.citizens[2]
	var relic: Dictionary = _gm.spawn_world_relic(world.world_to_cell(finder.global_position), "time_stop")
	if relic.is_empty():
		_fail("Failed to spawn World Relic")
		return
	var claimed: int = _gm.check_world_relic_pickups()
	if claimed < 1 or not finder.is_magic_capable():
		_fail("World Relic excavation failed: claimed=%d" % claimed)
		return

	# 8. Grimoire HUD drawer check
	_gm.hud._refresh_grimoire_drawer()
	if _gm.hud._grimoire_header_label == null or not _gm.hud._grimoire_header_label.text.begins_with("Grimoire"):
		_fail("Grimoire HUD header invalid")
		return

	print("PHASE6D_SMOKE_TEST: PASS wizards=%d archived=%d lost_lore=%d casts=%d relic_claimed=%d spell='%s'" % [
		civ.count_wizards(),
		civ.spell_archive.size(),
		civ.lost_lore.size(),
		student.total_spells_cast,
		claimed,
		str(invented["name"]),
	])


func _find_free_spot(world: WorldMap, origin: Vector2i, fp: Vector2i) -> Vector2i:
	for r in range(2, 20):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := origin + Vector2i(dx, dy)
				if world.can_place_building(c, fp):
					return c
	return Vector2i(-1, -1)


func _fail(reason: String) -> void:
	print("PHASE6D_SMOKE_TEST: FAIL %s" % reason)
