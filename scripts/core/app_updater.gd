class_name AppUpdater
extends Node

## Lightweight GitHub Releases Auto-Update Checker for Pax Cultura (Android & Desktop).
## Queries GitHub's latest release API on startup (non-blocking) and notifies the HUD
## when a newer APK release is available, opening the direct APK download for in-place
## Android installation (requires releases to be signed with the same keystore).

signal update_available(latest_version: String, release_notes: String, apk_url: String, release_url: String)
signal up_to_date(current_version: String)
signal check_failed(reason: String)

const GITHUB_OWNER: String = "ninjakhanh1235-sys"
const GITHUB_REPO: String = "Pax-Cultura"
const LATEST_RELEASE_API: String = "https://api.github.com/repos/%s/%s/releases/latest"
const RELEASES_PAGE_URL: String = "https://github.com/%s/%s/releases"

var current_version: String = "0.6.0"
var latest_version: String = ""
var latest_notes: String = ""
var latest_apk_url: String = ""
var latest_release_url: String = ""

var _http: HTTPRequest
var _is_checking: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	current_version = str(ProjectSettings.get_setting("application/config/version", "0.6.0"))
	_http = HTTPRequest.new()
	_http.name = "UpdateHTTP"
	_http.timeout = 10.0
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)


func check_for_updates() -> void:
	if _is_checking or _http == null:
		return
	_is_checking = true
	var url: String = LATEST_RELEASE_API % [GITHUB_OWNER, GITHUB_REPO]
	var headers := PackedStringArray([
		"User-Agent: PaxCultura-Android-Updater/" + current_version,
		"Accept: application/vnd.github+json",
	])
	var err: Error = _http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_is_checking = false
		check_failed.emit("HTTP request error (%d)" % int(err))


func open_update_download(apk_url: String = "", release_url: String = "") -> void:
	var target: String = apk_url if not apk_url.is_empty() else latest_apk_url
	if target.is_empty():
		target = release_url if not release_url.is_empty() else latest_release_url
	if target.is_empty():
		target = RELEASES_PAGE_URL % [GITHUB_OWNER, GITHUB_REPO]
	OS.shell_open(target)


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_is_checking = false
	if result != HTTPRequest.RESULT_SUCCESS:
		check_failed.emit("Offline or network unavailable")
		return
	if response_code == 404:
		# No GitHub releases published yet
		up_to_date.emit(current_version)
		return
	if response_code < 200 or response_code >= 300:
		check_failed.emit("GitHub API returned HTTP %d" % response_code)
		return

	var json_text: String = body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(json_text)
	if not (parsed is Dictionary):
		check_failed.emit("Invalid release JSON")
		return

	var data: Dictionary = parsed
	var tag: String = str(data.get("tag_name", "")).strip_edges()
	var clean_latest: String = _normalize_version(tag)
	if clean_latest.is_empty():
		up_to_date.emit(current_version)
		return

	latest_version = clean_latest
	latest_notes = str(data.get("body", "")).strip_edges()
	latest_release_url = str(data.get("html_url", RELEASES_PAGE_URL % [GITHUB_OWNER, GITHUB_REPO]))
	latest_apk_url = ""

	var assets: Variant = data.get("assets", [])
	if assets is Array:
		for a_var in assets:
			if a_var is Dictionary:
				var a_name: String = str(a_var.get("name", "")).to_lower()
				if a_name.ends_with(".apk"):
					latest_apk_url = str(a_var.get("browser_download_url", ""))
					break

	if is_newer_version(clean_latest, current_version):
		update_available.emit(latest_version, latest_notes, latest_apk_url, latest_release_url)
	else:
		up_to_date.emit(current_version)


static func _normalize_version(v: String) -> String:
	var s: String = v.strip_edges()
	if s.begins_with("v") or s.begins_with("V"):
		s = s.substr(1)
	var dash_i: int = s.find("-")
	if dash_i >= 0:
		s = s.substr(0, dash_i)
	return s.strip_edges()


static func is_newer_version(candidate: String, current: String) -> bool:
	var c_parts: PackedStringArray = _normalize_version(candidate).split(".")
	var cur_parts: PackedStringArray = _normalize_version(current).split(".")
	var n: int = maxi(c_parts.size(), cur_parts.size())
	for i in range(n):
		var cv: int = int(c_parts[i]) if i < c_parts.size() else 0
		var curv: int = int(cur_parts[i]) if i < cur_parts.size() else 0
		if cv > curv:
			return true
		if cv < curv:
			return false
	return false
