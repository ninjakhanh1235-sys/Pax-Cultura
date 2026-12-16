extends Node

## Automated integration test for Phase 7F (Magic Lineage & Low-Chance Grimoire Spell Stealing):
## Verifies spontaneous battlefield discovery, veteran-to-novice spell pass-down,
## physical DroppedGrimoire spawn on wizard death & Library raid, and enemy pickup stealing the spell.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/Main.tscn")

var _gm: GameManager


func _ready() -> void:
	_gm = MAIN_SCENE.instantiate()
	add_child(_gm)
	_run_checks()


func _run_checks() -> void:
	await get_tree().process_frame

	var civ: Civilization = _gm.player_civ
	var rival0: Civilization = _gm.all_civs[1]
	if civ == null or rival0 == null:
		_fail("Missing civs")
		return

	# 1. Spontaneous battlefield discovery
	var veteran: Citizen = civ.citizens[0]
	var discovered: Dictionary = veteran.try_spontaneous_discovery("battlefield_danger", true)
	if discovered.is_empty() or not veteran.is_magic_capable() or veteran.known_spells.size() < 2:
		_fail("Spontaneous discovery failed: discovered=%s spells=%d" % [str(discovered), veteran.known_spells.size()])
		return

	# 2. Mage-to-novice spell pass-down
	var novice: Citizen = civ.citizens[1]
	novice.train_affinity(65.0)
	var passed: Dictionary = veteran.pass_spell_to(novice)
	if passed.is_empty() or novice.known_spells.size() < 2:
		_fail("Mage-to-novice pass-down failed")
		return

	# 3. Physical DroppedGrimoire on wizard death -> enemy raider steals it!
	var grims_before: int = _gm.dropped_grimoires.size()
	if not veteran._maybe_drop_grimoire_on_death(true) or _gm.dropped_grimoires.size() <= grims_before:
		_fail("Wizard death Grimoire drop failed")
		return
	var tome1: DroppedGrimoire = _gm.dropped_grimoires[_gm.dropped_grimoires.size() - 1]
	var raider: Citizen = rival0.citizens[0]
	tome1.global_position = raider.global_position
	var claimer: Node2D = tome1.try_claim_by_nearby_unit()
	if claimer != raider or not raider.is_magic_capable() or raider.known_spells.size() < 2:
		_fail("Enemy raider failed to claim dropped Grimoire from wizard death")
		return

	# 4. Physical DroppedGrimoire ejected from raided Library archive
	civ.archive_spell(discovered)
	var grims_before_lib: int = _gm.dropped_grimoires.size()
	civ.burn_partial_archive(veteran.global_position, true)
	if _gm.dropped_grimoires.size() <= grims_before_lib:
		_fail("Raided Library failed to drop Grimoire from archive")
		return

	print("PHASE7F_SMOKE_TEST: PASS discovery='%s' passdown=ok death_drop=ok lib_raid_drop=ok stolen_by=%s" % [
		str(discovered["name"]),
		rival0.civ_id,
	])


func _fail(reason: String) -> void:
	print("PHASE7F_SMOKE_TEST: FAIL %s" % reason)
