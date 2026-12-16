class_name AutosaveLifecycle
extends Node

## Android-friendly background lifecycle manager & JSON autosaver.
## Handles NOTIFICATION_APPLICATION_PAUSED / FOCUS_OUT / RESUMED to persist
## user://autosave.json and suspend simulation clocks when backgrounded on mobile.

const AUTOSAVE_PATH: String = "user://autosave.json"

var game_manager_ref: Node = null
var _periodic_timer: float = 0.0
var last_save_ok: bool = false


func _ready() -> void:
	# Must stay active while SceneTree is paused so RESUMED notification unpauses cleanly
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_periodic_timer += delta
	if _periodic_timer >= 45.0:
		_periodic_timer = 0.0
		trigger_autosave()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		trigger_autosave()
		if OS.has_feature("mobile") or OS.has_feature("android"):
			get_tree().paused = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		trigger_autosave()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		var user_paused: bool = false
		if game_manager_ref != null and is_instance_valid(game_manager_ref):
			user_paused = bool(game_manager_ref.get("user_tactical_paused"))
		if get_tree().paused and not user_paused:
			get_tree().paused = false


func trigger_autosave() -> bool:
	if game_manager_ref == null or not is_instance_valid(game_manager_ref):
		return false
	if not game_manager_ref.has_method("build_autosave_snapshot"):
		return false

	var snapshot: Dictionary = game_manager_ref.call("build_autosave_snapshot")
	var json_str: String = JSON.stringify(snapshot)
	var f := FileAccess.open(AUTOSAVE_PATH, FileAccess.WRITE)
	if f == null:
		last_save_ok = false
		return false
	f.store_string(json_str)
	f.close()
	last_save_ok = true
	return true
