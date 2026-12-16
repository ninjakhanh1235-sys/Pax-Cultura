extends Node

## Automated integration test for Phase 7G (Mobile-First Controls, Radial Hold Menu & Assign Best):
## Verifies contextual RadialHoldMenu open/drag/release-to-execute, 'Assign Best' over an AncientShrine
## assigning the highest-Faith worker, and auto-hidden minimal selection panel with X deselect.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/Main.tscn")

var _gm: GameManager


func _ready() -> void:
	_gm = MAIN_SCENE.instantiate()
	add_child(_gm)
	_run_checks()


func _run_checks() -> void:
	await get_tree().process_frame

	var civ: Civilization = _gm.player_civ
	if civ == null or _gm.ancient_shrines.is_empty():
		_fail("Missing civ or ancient shrines")
		return

	# 1. Selection panel hidden when nothing is selected; visible when selecting a unit; hidden on deselect
	if _gm.hud._selection_panel.visible:
		_fail("Selection panel should be hidden when nothing is selected")
		return
	_gm.input_controller.set_selected_citizens([civ.citizens[0]])
	if not _gm.hud._selection_panel.visible:
		_fail("Selection panel should appear when a unit is selected")
		return
	_gm.input_controller.clear_selection()
	if _gm.hud._selection_panel.visible:
		_fail("Selection panel should hide on clear_selection()")
		return

	# 2. Contextual Radial Hold Menu on empty ground -> drag up to Build -> release opens Build drawer & closes radial
	var center_scr := Vector2(640.0, 360.0)
	_gm.hud.open_radial_menu(center_scr, Vector2.ZERO, false, false)
	if not _gm.hud.radial_menu.is_open:
		_fail("RadialHoldMenu failed to open")
		return
	var chosen: String = _gm.hud.radial_menu.release_and_execute(center_scr + Vector2(0.0, -56.0))
	if chosen != "open_build" or _gm.hud.radial_menu.is_open or not _gm.hud._build_drawer.visible:
		_fail("RadialHoldMenu release failed: chosen='%s' still_open=%s build_vis=%s" % [
			chosen, str(_gm.hud.radial_menu.is_open), str(_gm.hud._build_drawer.visible),
		])
		return

	# 3. Contextual Radial Hold Menu over AncientShrine -> Assign Best picks highest-Faith worker
	var shrine: AncientShrine = _gm.ancient_shrines[0]
	var devout_star: Citizen = civ.citizens[2]
	devout_star.stats["faith"] = 99.0
	_gm._on_radial_hold_opened(center_scr, shrine.global_position)
	var chosen2: String = _gm.hud.radial_menu.release_and_execute(center_scr + Vector2(0.0, -56.0))
	if chosen2 != "assign_best" or devout_star.target_building != shrine:
		_fail("Radial Assign Best failed: chosen='%s' target=%s" % [chosen2, str(devout_star.target_building)])
		return

	print("PHASE7G_SMOKE_TEST: PASS minimal_hud=ok radial_build=ok radial_assign_best=ok")


func _fail(reason: String) -> void:
	print("PHASE7G_SMOKE_TEST: FAIL %s" % reason)
