extends RefCounted
## Audio-only settings; never reads or writes the gameplay save slots.

const STORAGE_KEY := "cozy-home.audio.preferences.v1"
const NATIVE_PATH := "user://audio_preferences.cfg"
const VERSION := 1
const DEFAULTS := {
	"version": VERSION,
	"music_volume": 0.50,
	"sfx_volume": 0.70,
	"music_muted": false,
	"sfx_muted": false,
}
const SECTION := "audio"

var persistence_available := true
var persistence_error := ""


func load_values() -> Dictionary:
	var result: Dictionary = _read_web() if OS.has_feature("web") else _read_native()
	if result["error"] != "":
		_set_status(result["error"])
		return DEFAULTS.duplicate()
	var raw: Variant = result["value"]
	if raw == null and result.get("missing", false):
		_set_status("")
		return DEFAULTS.duplicate()
	if not _valid(raw):
		_set_status("invalid_preferences")
		return DEFAULTS.duplicate()
	_set_status("")
	# Copy only known fields. A load never writes or repairs storage.
	var values := DEFAULTS.duplicate()
	for key: String in DEFAULTS:
		values[key] = raw[key]
	return values


func save_values(values: Dictionary) -> bool:
	if not _valid(values):
		_set_status("invalid_preferences")
		return false
	var error: String = _write_web(values) if OS.has_feature("web") else _write_native(values)
	_set_status(error)
	return error == ""


func _set_status(error: String) -> void:
	persistence_error = error
	persistence_available = error.is_empty()


func _valid(values: Variant) -> bool:
	if not values is Dictionary:
		return false
	var version: Variant = values.get("version")
	if not _number(version) or float(version) != float(VERSION):
		return false
	for key: String in ["music_volume", "sfx_volume"]:
		var volume: Variant = values.get(key)
		if not _number(volume) or float(volume) < 0.0 or float(volume) > 1.0:
			return false
	return values.get("music_muted") is bool and values.get("sfx_muted") is bool


func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


func _read_native() -> Dictionary:
	var config := ConfigFile.new()
	var error := config.load(NATIVE_PATH)
	if error == ERR_FILE_NOT_FOUND:
		return {"error": "", "value": null, "missing": true}
	if error != OK:
		return {"error": "read_failed", "value": null}
	var values := {}
	for key: String in DEFAULTS:
		if not config.has_section_key(SECTION, key):
			return {"error": "invalid_preferences", "value": null}
		values[key] = config.get_value(SECTION, key)
	return {"error": "", "value": values}


func _write_native(values: Dictionary) -> String:
	var config := ConfigFile.new()
	for key: String in DEFAULTS:
		config.set_value(SECTION, key, values[key])
	return "" if config.save(NATIVE_PATH) == OK else "write_failed"


func _read_web() -> Dictionary:
	# localStorage access itself can throw (e.g. a disabled store or opaque
	# origin). Catch in JS, and do not mistake an access failure for a new user.
	var result: Variant = JavaScriptBridge.eval(
		"(function(){try{const raw=window.localStorage.getItem(" + JSON.stringify(STORAGE_KEY)
		+ ");return JSON.stringify({missing:raw===null,error:'',value:raw===null?null:JSON.parse(raw)});}"
		+ "catch(e){return JSON.stringify({error:e instanceof SyntaxError?'invalid_preferences':'read_failed',value:null});}})()",
		true
	)
	var decoded: Variant = JSON.parse_string(result) if result is String else null
	if decoded is Dictionary and decoded.has("error") and decoded.has("value"):
		return decoded
	return {"error": "read_failed", "value": null}


func _write_web(values: Dictionary) -> String:
	var result: Variant = JavaScriptBridge.eval(
		"(function(){try{window.localStorage.setItem(" + JSON.stringify(STORAGE_KEY) + ","
		+ JSON.stringify(JSON.stringify(values)) + ");return '';}catch(e){return 'write_failed';}})()",
		true
	)
	return result if result is String else "write_failed"
